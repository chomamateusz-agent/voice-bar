import SwiftUI
import UIKit
import VoiceBarKit

@MainActor
struct OnboardingView: View {
    @Environment(DictationCoordinator.self) private var coordinator
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Binding var settings: AppSettings
    @State private var openedAt = Date.now
    @State private var keyboardVerification: KeyboardVerification = .unverified
    @State private var microphoneAllowed = false
    @State private var requestingPermission = false
    @State private var startedSession = false
    @State private var testText = ""
    @State private var skippedSteps: Set<OnboardingStep> = []

    var body: some View {
        Form {
            Section {
                Text("Wykonaj cztery kroki, aby dyktować w innych aplikacjach. Każdy krok możesz pominąć i wrócić do niego w Ustawieniach.")
            }

            Section {
                stepStatus(.addKeyboard, title: "Dodaj klawiaturę VoiceBar")
                Text("W Ustawieniach iOS wybierz Klawiatury → Dodaj klawiaturę → VoiceBar. System nie udostępnia aplikacji listy klawiatur, więc kroki 1 i 2 potwierdzą się po włączeniu pełnego dostępu i otwarciu klawiatury VoiceBar.")
                    .foregroundStyle(.secondary)
                settingsButton
                skipButton(.addKeyboard)
            }

            Section {
                stepStatus(.enableFullAccess, title: "Włącz pełny dostęp")
                Text("Otwórz ustawienia klawiatury VoiceBar i włącz Pełny dostęp. Następnie wybierz klawiaturę VoiceBar w polu testowym poniżej lub w innej aplikacji, aby potwierdzić status.")
                    .foregroundStyle(.secondary)
                settingsButton
                skipButton(.enableFullAccess)
            }

            Section {
                stepStatus(.allowMicrophone, title: "Zezwól na mikrofon")
                if !microphoneAllowed {
                    Button("Zezwól na mikrofon") {
                        requestingPermission = true
                        Task {
                            microphoneAllowed = await AudioCapture.requestPermission()
                            requestingPermission = false
                        }
                    }
                    .disabled(requestingPermission)
                    if requestingPermission { ProgressView("Sprawdzam dostęp…") }
                    Text("Jeśli dostęp został wcześniej odrzucony, włącz mikrofon w Ustawieniach iOS.")
                        .foregroundStyle(.secondary)
                    settingsButton
                }
                skipButton(.allowMicrophone)
            }

            Section {
                stepStatus(.tryDictation, title: "Wypróbuj dyktowanie")
                Button("Rozpocznij sesję") {
                    coordinator.startSession()
                    startedSession = coordinator.isActive
                }
                .disabled(coordinator.isActive)
                Text("Dotknij pola i przytrzymaj globus, aby wybrać VoiceBar. Naciśnij mikrofon na klawiaturze, podyktuj zdanie i zatrzymaj nagrywanie. Próba wymaga klucza API i zgody na wysyłanie nagrań. Jeśli ich nie masz, zakończ konfigurację, dodaj je w Ustawieniach aplikacji i uruchom konfigurację ponownie.")
                    .foregroundStyle(.secondary)
                TextField("Tutaj pojawi się podyktowany tekst", text: $testText, axis: .vertical)
                    .lineLimit(3...6)
                skipButton(.tryDictation)
            }

            Section {
                Button(checklist.allCompleted ? "Gotowe" : "Pomiń") {
                    coordinator.settingsStore.update { $0.onboardingCompleted = true }
                    settings = coordinator.settingsStore.load()
                }
            }
        }
        .navigationTitle("Witaj w VoiceBar")
        .task {
            while !Task.isCancelled {
                refreshStatus()
                do {
                    try await Task.sleep(for: .seconds(1))
                } catch {
                    return
                }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refreshStatus() }
        }
    }

    private var testCompleted: Bool {
        startedSession && !testText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var checklist: OnboardingChecklist {
        OnboardingChecklist(
            keyboardVerification: keyboardVerification,
            microphoneAllowed: microphoneAllowed,
            testCompleted: testCompleted,
            skipped: skippedSteps
        )
    }

    private var settingsButton: some View {
        Button("Otwórz Ustawienia iOS") {
            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        }
    }

    private func stepStatus(_ step: OnboardingStep, title: String) -> some View {
        let status = checklist.state(for: step)
        return VStack(alignment: .leading) {
            Text("\(step.rawValue). \(title)").font(.headline)
            Label(statusLabel(for: status), systemImage: statusSymbol(for: status))
                .foregroundStyle(status == .done ? .green : .secondary)
        }
    }

    private func statusLabel(for status: OnboardingStepState) -> String {
        switch status {
        case .done: "Gotowe"
        case .pending: "Do zrobienia"
        case .unverified: "Niepotwierdzone"
        case .needsRecheck: "Wymaga potwierdzenia"
        case .skipped: "Pominięto"
        }
    }

    private func statusSymbol(for status: OnboardingStepState) -> String {
        switch status {
        case .done: "checkmark.circle.fill"
        case .needsRecheck: "arrow.clockwise.circle"
        case .pending, .unverified, .skipped: "circle"
        }
    }

    @ViewBuilder
    private func skipButton(_ step: OnboardingStep) -> some View {
        let status = checklist.state(for: step)
        if status != .done && status != .skipped {
            Button("Pomiń krok \(step.rawValue)") { _ = skippedSteps.insert(step) }
        }
    }

    private func refreshStatus() {
        keyboardVerification = KeyboardVerification.evaluate(
            coordinator.keyboardStatus(),
            observedSince: openedAt,
            now: .now
        )
        microphoneAllowed = AudioCapture.hasPermission
        if coordinator.isActive { startedSession = true }
    }
}

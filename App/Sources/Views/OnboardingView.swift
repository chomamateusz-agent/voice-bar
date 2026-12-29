import SwiftUI
import UIKit
import VoiceBarKit

@MainActor
struct OnboardingView: View {
    @Environment(DictationCoordinator.self) private var coordinator
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Binding var settings: AppSettings
    @State private var keyboardAdded = false
    @State private var fullAccess = false
    @State private var microphoneAllowed = false
    @State private var requestingPermission = false
    @State private var startedSession = false
    @State private var testText = ""
    @State private var skippedSteps: Set<Int> = []

    var body: some View {
        Form {
            Section {
                Text("Wykonaj cztery kroki, aby dyktować w innych aplikacjach. Każdy krok możesz pominąć i wrócić do niego w Ustawieniach.")
            }

            Section {
                stepStatus(1, title: "Dodaj klawiaturę VoiceBar", done: keyboardAdded)
                Text("W Ustawieniach iOS wybierz Klawiatury → Dodaj klawiaturę → VoiceBar.")
                    .foregroundStyle(.secondary)
                settingsButton
                skipButton(1, done: keyboardAdded)
            }

            Section {
                stepStatus(2, title: "Włącz pełny dostęp", done: fullAccess)
                Text("Otwórz ustawienia klawiatury VoiceBar i włącz Pełny dostęp. Następnie wybierz klawiaturę VoiceBar, aby odświeżyć status.")
                    .foregroundStyle(.secondary)
                settingsButton
                skipButton(2, done: fullAccess)
            }

            Section {
                stepStatus(3, title: "Zezwól na mikrofon", done: microphoneAllowed)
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
                skipButton(3, done: microphoneAllowed)
            }

            Section {
                stepStatus(4, title: "Wypróbuj dyktowanie", done: testCompleted)
                Button("Rozpocznij sesję") {
                    coordinator.startSession()
                    startedSession = coordinator.isActive
                }
                .disabled(coordinator.isActive)
                Text("Dotknij pola i przytrzymaj globus, aby wybrać VoiceBar. Naciśnij mikrofon na klawiaturze, podyktuj zdanie i zatrzymaj nagrywanie. Próba wymaga klucza API i zgody na wysyłanie nagrań. Jeśli ich nie masz, zakończ konfigurację, dodaj je w Ustawieniach aplikacji i uruchom konfigurację ponownie.")
                    .foregroundStyle(.secondary)
                TextField("Tutaj pojawi się podyktowany tekst", text: $testText, axis: .vertical)
                    .lineLimit(3...6)
                skipButton(4, done: testCompleted)
            }

            Section {
                Button(allCompleted ? "Gotowe" : "Pomiń") {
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

    private var allCompleted: Bool {
        keyboardAdded && fullAccess && microphoneAllowed && testCompleted
    }

    private var settingsButton: some View {
        Button("Otwórz Ustawienia iOS") {
            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        }
    }

    private func stepStatus(_ step: Int, title: String, done: Bool) -> some View {
        VStack(alignment: .leading) {
            Text("\(step). \(title)").font(.headline)
            Label(done ? "Gotowe" : skippedSteps.contains(step) ? "Pominięto" : "Do zrobienia",
                  systemImage: done ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(done ? .green : .secondary)
        }
    }

    @ViewBuilder
    private func skipButton(_ step: Int, done: Bool) -> some View {
        if !done && !skippedSteps.contains(step) {
            Button("Pomiń krok \(step)") { _ = skippedSteps.insert(step) }
        }
    }

    private func refreshStatus() {
        let status = coordinator.keyboardStatus()
        let keyboards = UserDefaults.standard.stringArray(forKey: "AppleKeyboards") ?? []
        keyboardAdded = keyboards.contains(AppIdentity.keyboardBundleID)
        fullAccess = keyboardAdded && status?.hasFullAccess == true
        microphoneAllowed = AudioCapture.hasPermission
        if coordinator.isActive { startedSession = true }
    }
}

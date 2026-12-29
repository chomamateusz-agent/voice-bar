import SwiftUI
import UIKit
import VoiceBarKit

@MainActor
struct HomeView: View {
    @Environment(DictationCoordinator.self) private var coordinator
    @Environment(AppRouter.self) private var router
    @Environment(\.scenePhase) private var scenePhase
    let settings: AppSettings
    @State private var testText = ""
    @State private var hasAPIKey = false

    var body: some View {
        List {
            Section {
                GroupBox("Sesja") {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        sessionStatus(at: context.date)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 8)
                    }
                }
                Button(coordinator.isActive ? "Zakończ sesję" : "Rozpocznij sesję") {
                    if coordinator.isActive {
                        coordinator.endSession()
                    } else {
                        coordinator.startSession()
                    }
                }
                Button(action: coordinator.toggleRecording) {
                    HStack(spacing: 8) {
                        Image(systemName: isRecording ? "stop.fill" : "mic.fill")
                            .accessibilityHidden(true)
                        Text(isRecording ? "Zatrzymaj nagrywanie" : "Nagraj")
                    }
                    .font(.title2)
                    .frame(maxWidth: .infinity, minHeight: 72)
                }
                .buttonStyle(.borderedProminent)
                .disabled(isTranscribing)
            }

            if !hasAPIKey {
                Section {
                    Label("Brak klucza API dla \(settings.transcriptionProvider.displayName).", systemImage: "exclamationmark.triangle")
                    Button("Dodaj klucz w Ustawieniach") { router.route = .settings }
                }
            }

            if !settings.allowsSharing(with: settings.transcriptionProvider) {
                Section {
                    Label("Brak zgody na wysyłanie nagrań do \(settings.transcriptionProvider.displayName).", systemImage: "hand.raised")
                    Button("Przejdź do zgody w Ustawieniach") { router.route = .settings }
                }
            }

            Section("Test klawiatury") {
                TextField("Dotknij i wybierz klawiaturę VoiceBar", text: $testText, axis: .vertical)
                    .lineLimit(3...8)
            }

            if let text = coordinator.lastResult?.text {
                Section("Ostatni wynik") {
                    Text(text).textSelection(.enabled)
                    Button("Kopiuj", systemImage: "doc.on.doc") { UIPasteboard.general.string = text }
                }
            }
        }
        .navigationTitle("Dyktowanie")
        .onAppear(perform: refreshKeyStatus)
        .onChange(of: settings.transcriptionProvider) { _, _ in refreshKeyStatus() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refreshKeyStatus() }
        }
    }

    @ViewBuilder
    private func sessionStatus(at now: Date) -> some View {
        switch coordinator.state {
        case .inactive:
            Label("Nieaktywna", systemImage: "mic.slash")
                .foregroundStyle(.secondary)
        case .ready(let deadline):
            Label("Gotowa — wygaśnie za \(duration(deadline.timeIntervalSince(now)))", systemImage: "checkmark.circle")
        case .recording(_, let startedAt):
            VStack(alignment: .leading, spacing: 12) {
                Label("Nagrywanie \(duration(now.timeIntervalSince(startedAt)))", systemImage: "mic.fill")
                    .monospacedDigit()
                ProgressView(value: Double(coordinator.level), total: 1)
                    .accessibilityLabel("Poziom dźwięku")
                    .accessibilityValue("\(Int(coordinator.level * 100)) procent")
            }
        case .transcribing:
            ProgressView("Przetwarzam…")
        case .error(_, let message, _):
            Label(message, systemImage: "exclamationmark.circle")
                .foregroundStyle(.red)
        }
    }

    private var isRecording: Bool {
        if case .recording = coordinator.state { return true }
        return false
    }

    private var isTranscribing: Bool {
        if case .transcribing = coordinator.state { return true }
        return false
    }

    private func duration(_ interval: TimeInterval) -> String {
        let seconds = max(0, Int(interval))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    private func refreshKeyStatus() {
        hasAPIKey = (try? coordinator.secrets.hasAPIKey(for: settings.transcriptionProvider)) ?? true
    }
}

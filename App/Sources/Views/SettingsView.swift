import SwiftUI
import VoiceBarKit

@MainActor
struct SettingsView: View {
    @Environment(DictationCoordinator.self) private var coordinator
    @Binding var settings: AppSettings

    var body: some View {
        Form {
            Section("Transkrypcja") {
                Picker("Dostawca", selection: setting(\.transcriptionProvider)) {
                    ForEach(ProviderID.allCases) { provider in
                        Text(provider.displayName).tag(provider)
                    }
                }
                Picker("Model", selection: transcriptionModel) {
                    ForEach(ModelCatalog.transcriptionModels(for: settings.transcriptionProvider)) { model in
                        Text(model.displayName).tag(model.id)
                    }
                }
                Picker("Język", selection: setting(\.language)) {
                    ForEach(TranscriptionLanguage.allCases) { language in
                        Text(language.displayName).tag(language)
                    }
                }
            }

            Section {
                ForEach(ProviderID.allCases) { provider in
                    APIKeyRow(provider: provider, sharingAllowed: sharing(with: provider))
                }
            } header: {
                Text("Dostawcy i klucze API")
            } footer: {
                Text("Nagranie dyktowania trafia bezpośrednio z telefonu do dostawcy transkrypcji, a przy włączonym ulepszaniu tekst trafia też do dostawcy AI. Dane przetwarza dostawca na swoich zasadach. Bez zgody nagrania i tekst nie są wysyłane, a zgodę możesz w każdej chwili wycofać. Test połączenia wysyła dostawcy tylko klucz API. Klucze są przechowywane wyłącznie w pęku kluczy. Zapisanie pustego pola usuwa klucz danego dostawcy.")
            }

            Section("Ulepszanie tekstu przez AI") {
                Toggle("Ulepszanie tekstu", isOn: setting(\.enhancementEnabled))
                if settings.enhancementEnabled {
                    Picker("Dostawca AI", selection: setting(\.enhancementProvider)) {
                        ForEach(ModelCatalog.enhancementProviders) { provider in
                            Text(provider.displayName).tag(provider)
                        }
                    }
                    Picker("Model AI", selection: enhancementModel) {
                        ForEach(ModelCatalog.enhancementModels(for: settings.enhancementProvider)) { model in
                            Text(model.displayName).tag(model.id)
                        }
                    }
                    if !settings.allowsSharing(with: settings.enhancementProvider) {
                        Label("Ulepszanie nie zadziała bez zgody na wysyłanie danych do \(settings.enhancementProvider.displayName).", systemImage: "exclamationmark.triangle")
                    }
                    Text("Poprawia interpunkcję i usuwa wypełniacze. W razie błędu zachowuje surową transkrypcję.")
                        .foregroundStyle(.secondary)
                }
            }

            Section("Klawiatura") {
                Picker("Wysokość", selection: setting(\.keyboardHeight)) {
                    ForEach(KeyboardHeight.allCases, id: \.self) { height in
                        Text(height == .compact ? "Niska" : "Standardowa").tag(height)
                    }
                }
                Toggle("Wibracje", isOn: setting(\.hapticsEnabled))
                Toggle("Automatyczna spacja", isOn: setting(\.autoSpace))
                Toggle("Enter po wstawieniu", isOn: setting(\.enterAfterInsertion))
            }

            Section("Sesja w tle") {
                Picker("Wygaśnięcie po bezczynności", selection: setting(\.idleTimeout)) {
                    ForEach(IdleTimeout.allCases, id: \.self) { timeout in
                        Text(timeout.displayName).tag(timeout)
                    }
                }
                .onChange(of: settings.idleTimeout) { coordinator.idleTimeoutDidChange() }
            }

            Section {
                Button("Uruchom konfigurację ponownie") {
                    coordinator.clearKeyboardStatus()
                    coordinator.settingsStore.update { $0.onboardingCompleted = false }
                    settings = coordinator.settingsStore.load()
                }
            }

            Section("O aplikacji") {
                LabeledContent("VoiceBar", value: version)
            }
        }
        .navigationTitle("Ustawienia")
    }

    private var version: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
        return "\(version) (\(build))"
    }

    private func setting<Value>(_ keyPath: WritableKeyPath<AppSettings, Value>) -> Binding<Value> {
        Binding(
            get: { settings[keyPath: keyPath] },
            set: { value in
                coordinator.settingsStore.update { $0[keyPath: keyPath] = value }
                settings = coordinator.settingsStore.load()
            }
        )
    }

    private func sharing(with provider: ProviderID) -> Binding<Bool> {
        Binding(
            get: { settings.allowsSharing(with: provider) },
            set: { allowed in
                coordinator.settingsStore.update { $0.setSharing(allowed, with: provider) }
                settings = coordinator.settingsStore.load()
            }
        )
    }

    private var transcriptionModel: Binding<String> {
        Binding(
            get: { settings.transcriptionModel(for: settings.transcriptionProvider) },
            set: { value in
                let provider = settings.transcriptionProvider
                coordinator.settingsStore.update { $0.transcriptionModels[provider] = value }
                settings = coordinator.settingsStore.load()
            }
        )
    }

    private var enhancementModel: Binding<String> {
        Binding(
            get: { settings.enhancementModel(for: settings.enhancementProvider) },
            set: { value in
                let provider = settings.enhancementProvider
                coordinator.settingsStore.update { $0.enhancementModels[provider] = value }
                settings = coordinator.settingsStore.load()
            }
        )
    }
}

@MainActor
private struct APIKeyRow: View {
    @Environment(DictationCoordinator.self) private var coordinator
    @Environment(\.scenePhase) private var scenePhase
    let provider: ProviderID
    @Binding var sharingAllowed: Bool
    @State private var draft = ""
    @State private var hasStoredKey = false
    @State private var testing = false
    @State private var connectionMessage: String?
    @State private var connectionSucceeded = false
    @State private var storageError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(provider.displayName).font(.headline)
            Label(hasStoredKey ? "Zapisany" : "Brak klucza", systemImage: hasStoredKey ? "checkmark.circle" : "key")
                .foregroundStyle(hasStoredKey ? .green : .secondary)
            Toggle("Zezwalam na wysyłanie moich nagrań i tekstu do \(provider.displayName)", isOn: $sharingAllowed)
            Link("Zasady prywatności \(provider.displayName)", destination: provider.privacyPolicyURL)
            SecureField("Klucz API — \(provider.displayName)", text: $draft)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .disabled(testing)
            Button("Zapisz") { saveKey() }
                .disabled(testing)
            Link("Pobierz klucz", destination: provider.apiKeyConsoleURL)
            Button("Testuj połączenie") {
                testing = true
                connectionMessage = nil
                storageError = nil
                Task { await testConnection() }
            }
            .disabled(testing)
            if testing { ProgressView("Testuję połączenie…") }
            if let connectionMessage {
                Text(connectionMessage)
                    .foregroundStyle(connectionSucceeded ? .green : .red)
            }
            if let storageError {
                Text(storageError).foregroundStyle(.red)
            }
        }
        .buttonStyle(.borderless)
        .padding(.vertical, 4)
        .onAppear(perform: refreshKeyStatus)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refreshKeyStatus() }
        }
        .onChange(of: draft) { _, _ in
            connectionMessage = nil
            storageError = nil
        }
    }

    private func refreshKeyStatus() {
        hasStoredKey = (try? coordinator.secrets.hasAPIKey(for: provider)) ?? hasStoredKey
    }

    private func saveKey() {
        do {
            let key = draft.trimmingCharacters(in: .whitespacesAndNewlines)
            try coordinator.secrets.setAPIKey(key.isEmpty ? nil : key, for: provider)
            draft = ""
            connectionMessage = nil
            storageError = nil
            refreshKeyStatus()
        } catch {
            storageError = "Nie udało się zapisać klucza w pęku kluczy. Spróbuj ponownie."
        }
    }

    private func testConnection() async {
        defer { testing = false }
        let typedKey = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        let key: String
        do {
            key = typedKey.isEmpty ? try coordinator.secrets.apiKey(for: provider) ?? "" : typedKey
        } catch {
            storageError = "Nie udało się odczytać klucza z pęku kluczy."
            return
        }
        guard !key.isEmpty else {
            connectionSucceeded = false
            connectionMessage = TranscriptionError.missingAPIKey(provider).userMessage
            return
        }
        let error = await DictationCoordinator.testConnection(provider: provider, apiKey: key)
        connectionSucceeded = error == nil
        connectionMessage = error?.userMessage ?? "Połączenie działa"
    }
}

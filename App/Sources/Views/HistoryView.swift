import SwiftUI
import UIKit
import VoiceBarKit

@MainActor
struct HistoryView: View {
    @Environment(DictationCoordinator.self) private var coordinator
    @Environment(\.scenePhase) private var scenePhase
    @State private var entries: [HistoryEntry] = []
    @State private var failedTake: FailedTakeMetadata?
    @State private var retrying = false
    @State private var retryText: String?
    @State private var retryError: String?
    @State private var storageError: String?
    @State private var confirmingClear = false

    var body: some View {
        List {
            if let failedTake {
                Section("Ostatnie nieudane nagranie") {
                    Text("Czas nagrania: \(failedTake.duration.formatted(.number.precision(.fractionLength(1)))) s")
                    Text("\(failedTake.provider.displayName) · \(failedTake.model)")
                        .foregroundStyle(.secondary)
                    Menu {
                        ForEach(ProviderID.allCases) { provider in
                            Menu(provider.displayName) {
                                ForEach(ModelCatalog.transcriptionModels(for: provider)) { model in
                                    Button(model.displayName) {
                                        retry(failedTake, provider: provider, model: model.id)
                                    }
                                }
                            }
                        }
                    } label: {
                        Label("Ponów z innym modelem", systemImage: "arrow.clockwise")
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(.rect)
                    }
                    .disabled(retrying)
                    Button("Usuń nagranie", systemImage: "trash", role: .destructive) { deleteFailedTake(failedTake) }
                        .listItemTint(.red)
                        .disabled(retrying)
                }
            }

            if retrying || retryText != nil || retryError != nil {
                Section("Wynik ponowienia") {
                    if retrying { ProgressView("Przetwarzam nagranie…") }
                    if let retryText {
                        Text(retryText).textSelection(.enabled)
                        Button("Kopiuj", systemImage: "doc.on.doc") { UIPasteboard.general.string = retryText }
                    }
                    if let retryError {
                        Text(retryError).foregroundStyle(.red)
                    }
                }
            }

            if let storageError {
                Section {
                    Text(storageError).foregroundStyle(.red)
                    Button("Odśwież historię", action: reload)
                }
            }

            Section("Ostatnie dyktowania") {
                if entries.isEmpty {
                    Text("Brak zapisanych dyktowań").foregroundStyle(.secondary)
                }
                ForEach(entries) { entry in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(entry.text).textSelection(.enabled)
                        Text(entry.createdAt, format: .dateTime.day().month().year().hour().minute())
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("\(entry.provider.displayName) · \(entry.model)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if entry.enhanced {
                            Label("AI", systemImage: "sparkles")
                                .font(.caption)
                                .accessibilityLabel("Tekst ulepszony przez AI")
                        }
                    }
                    .contextMenu {
                        Button("Kopiuj", systemImage: "doc.on.doc") { UIPasteboard.general.string = entry.text }
                    }
                }
                .onDelete(perform: delete)
            }
        }
        .navigationTitle("Historia")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Wyczyść", role: .destructive) { confirmingClear = true }
                    .disabled(entries.isEmpty || retrying)
            }
        }
        .confirmationDialog("Wyczyścić historię dyktowań?", isPresented: $confirmingClear, titleVisibility: .visible) {
            Button("Wyczyść historię", role: .destructive, action: clear)
            Button("Anuluj", role: .cancel) {}
        } message: {
            Text("Wszystkie zapisane dyktowania zostaną usunięte z tego urządzenia.")
        }
        .onAppear(perform: reload)
        .onChange(of: coordinator.lastResult) { _, _ in reload() }
        .onChange(of: coordinator.failedTakeRevision) { _, _ in reload() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { reload() }
        }
        .refreshable { reload() }
    }

    private func reload() {
        var errors: [String] = []
        if let history = coordinator.history {
            do {
                entries = try history.entries().sorted { $0.createdAt > $1.createdAt }
            } catch {
                errors.append("Nie udało się odczytać historii.")
            }
        } else {
            errors.append("Historia jest niedostępna na tym urządzeniu.")
        }
        if let store = coordinator.failedTakes {
            do {
                failedTake = try store.latestMetadata()
            } catch {
                failedTake = nil
                errors.append("Nie udało się odczytać ostatniego nagrania.")
            }
        } else {
            errors.append("Przechowywanie nieudanych nagrań jest niedostępne.")
        }
        storageError = errors.isEmpty ? nil : errors.joined(separator: " ")
    }

    private func delete(at offsets: IndexSet) {
        guard let history = coordinator.history else {
            storageError = "Historia jest niedostępna na tym urządzeniu."
            return
        }
        let ids = offsets.map { entries[$0].id }
        do {
            for id in ids { try history.delete(id: id) }
            reload()
        } catch {
            reload()
            storageError = "Nie udało się usunąć dyktowania. Spróbuj ponownie."
        }
    }

    private func deleteFailedTake(_ take: FailedTakeMetadata) {
        do {
            try coordinator.failedTakes?.clear(requestID: take.requestID)
            reload()
        } catch {
            reload()
            storageError = "Nie udało się usunąć nagrania. Spróbuj ponownie."
        }
    }

    private func clear() {
        guard let history = coordinator.history else {
            storageError = "Historia jest niedostępna na tym urządzeniu."
            return
        }
        do {
            try history.clear()
            retryText = nil
            reload()
        } catch {
            storageError = "Nie udało się wyczyścić historii. Spróbuj ponownie."
        }
    }

    private func retry(_ take: FailedTakeMetadata, provider: ProviderID, model: String) {
        guard !retrying else { return }
        retrying = true
        retryText = nil
        retryError = nil
        Task {
            let outcome = await coordinator.retryFailedTake(requestID: take.requestID, provider: provider, model: model)
            switch outcome {
            case .success(let text, _, _):
                retryText = text
            case .failure(let error):
                retryError = error.userMessage
            }
            retrying = false
            reload()
        }
    }
}

import Foundation
import os

public struct HistoryEntry: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public let createdAt: Date
    public let text: String
    public let rawText: String?
    public let provider: ProviderID
    public let model: String
    public let language: TranscriptionLanguage
    public let enhanced: Bool

    public init(
        id: UUID = UUID(), createdAt: Date = Date(), text: String, rawText: String? = nil,
        provider: ProviderID, model: String, language: TranscriptionLanguage, enhanced: Bool = false
    ) {
        self.id = id
        self.createdAt = createdAt
        self.text = text
        self.rawText = rawText
        self.provider = provider
        self.model = model
        self.language = language
        self.enhanced = enhanced
    }
}

public final class HistoryStore: Sendable {
    private let file: URL
    private let lock = OSAllocatedUnfairLock()

    public init(directory: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        file = directory.appending(path: "history.json", directoryHint: .notDirectory)
    }

    public func entries() throws -> [HistoryEntry] {
        try lock.withLock { try readEntries() }
    }

    public func add(_ entry: HistoryEntry) throws {
        try lock.withLock {
            var entries = try readEntries().filter { $0.id != entry.id }
            entries.insert(entry, at: 0)
            entries.sort { $0.createdAt > $1.createdAt }
            try write(Array(entries.prefix(50)))
        }
    }

    public func delete(id: UUID) throws {
        try lock.withLock { try write(readEntries().filter { $0.id != id }) }
    }

    public func clear() throws {
        try lock.withLock { try write([]) }
    }

    private func readEntries() throws -> [HistoryEntry] {
        do {
            let data = try Data(contentsOf: file)
            return try JSONDecoder().decode([HistoryEntry].self, from: data).sorted { $0.createdAt > $1.createdAt }
        } catch CocoaError.fileReadNoSuchFile {
            return []
        }
    }

    private func write(_ entries: [HistoryEntry]) throws {
        try JSONEncoder().encode(entries).write(to: file, options: .atomic)
    }
}

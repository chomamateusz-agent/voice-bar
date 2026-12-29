import Foundation
import os

public struct FailedTakeMetadata: Codable, Equatable, Sendable {
    public let requestID: UUID
    public let createdAt: Date
    public let provider: ProviderID
    public let model: String
    public let language: TranscriptionLanguage
    public let duration: TimeInterval

    public init(
        requestID: UUID, createdAt: Date = Date(), provider: ProviderID, model: String,
        language: TranscriptionLanguage, duration: TimeInterval
    ) {
        self.requestID = requestID
        self.createdAt = createdAt
        self.provider = provider
        self.model = model
        self.language = language
        self.duration = duration
    }
}

public struct FailedTake: Codable, Equatable, Sendable {
    public let audio: Data
    public let metadata: FailedTakeMetadata

    public init(audio: Data, metadata: FailedTakeMetadata) {
        self.audio = audio
        self.metadata = metadata
    }
}

public final class FailedTakeStore: Sendable {
    private let directory: URL
    private let metadataFile: URL
    private let lock = OSAllocatedUnfairLock()

    public init(directory: URL) throws {
        try FileManager.default.createBackupExcludedDirectory(at: directory)
        self.directory = directory
        metadataFile = directory.appending(path: "failed-take.json", directoryHint: .notDirectory)
    }

    public func save(audio: Data, metadata: FailedTakeMetadata) throws {
        try lock.withLock {
            if let stored = try? readMetadata(), stored.createdAt > metadata.createdAt { return }
            let audioFile = audioFile(for: metadata)
            try write(audio, to: audioFile)
            try write(JSONEncoder().encode(metadata), to: metadataFile)
            try removeFiles(except: [audioFile, metadataFile])
        }
    }

    public func latestMetadata(now: Date = Date()) throws -> FailedTakeMetadata? {
        try lock.withLock { try currentMetadata(now: now) }
    }

    public func latest(now: Date = Date()) throws -> FailedTake? {
        try lock.withLock {
            guard let metadata = try currentMetadata(now: now) else { return nil }
            return FailedTake(audio: try Data(contentsOf: audioFile(for: metadata)), metadata: metadata)
        }
    }

    public func recover(from inFlight: FailedTakeStore, now: Date = Date()) throws {
        guard let take = try inFlight.latest(now: now) else { return }
        try save(audio: take.audio, metadata: take.metadata)
        try inFlight.clear(requestID: take.metadata.requestID)
    }

    public func clear() throws {
        try lock.withLock { try removeFiles() }
    }

    public func clear(requestID: UUID) throws {
        try lock.withLock {
            guard try readMetadata()?.requestID == requestID else { return }
            try removeFiles()
        }
    }

    private func currentMetadata(now: Date) throws -> FailedTakeMetadata? {
        guard let metadata = try readMetadata() else {
            try removeFiles()
            return nil
        }
        guard now.timeIntervalSince(metadata.createdAt) <= 24 * 60 * 60 else {
            try removeFiles()
            return nil
        }
        let audioFile = audioFile(for: metadata)
        guard FileManager.default.fileExists(atPath: audioFile.path) else {
            try removeFiles()
            return nil
        }
        try removeFiles(except: [audioFile, metadataFile])
        return metadata
    }

    private func readMetadata() throws -> FailedTakeMetadata? {
        do {
            return try JSONDecoder().decode(FailedTakeMetadata.self, from: Data(contentsOf: metadataFile))
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
    }

    private func audioFile(for metadata: FailedTakeMetadata) -> URL {
        directory.appending(path: "\(metadata.requestID.uuidString).wav", directoryHint: .notDirectory)
    }

    private func write(_ data: Data, to file: URL) throws {
        var options: Data.WritingOptions = [.atomic]
        #if os(iOS)
        options.insert(.completeFileProtectionUntilFirstUserAuthentication)
        #endif
        try data.write(to: file, options: options)
    }

    private func removeFiles(except kept: [URL] = []) throws {
        let names = Set(kept.map(\.lastPathComponent))
        let manager = FileManager.default
        if !names.contains(metadataFile.lastPathComponent), manager.fileExists(atPath: metadataFile.path) {
            try manager.removeItem(at: metadataFile)
        }
        for file in try manager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        where !names.contains(file.lastPathComponent) {
            try manager.removeItem(at: file)
        }
    }
}

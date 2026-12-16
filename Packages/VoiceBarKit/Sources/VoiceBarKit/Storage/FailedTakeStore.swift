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
    private let file: URL
    private let lock = OSAllocatedUnfairLock()

    public init(directory: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        file = directory.appending(path: "failed-take.json", directoryHint: .notDirectory)
    }

    public func save(audio: Data, metadata: FailedTakeMetadata) throws {
        try lock.withLock {
            let data = try JSONEncoder().encode(FailedTake(audio: audio, metadata: metadata))
            var options: Data.WritingOptions = [.atomic]
            #if os(iOS)
            options.insert(.completeFileProtectionUntilFirstUserAuthentication)
            #endif
            try data.write(to: file, options: options)
        }
    }

    public func latest(now: Date = Date()) throws -> FailedTake? {
        try lock.withLock {
            let data: Data
            do {
                data = try Data(contentsOf: file)
            } catch CocoaError.fileReadNoSuchFile {
                return nil
            }
            let take = try JSONDecoder().decode(FailedTake.self, from: data)
            guard now.timeIntervalSince(take.metadata.createdAt) <= 24 * 60 * 60 else {
                try removeFile()
                return nil
            }
            return take
        }
    }

    public func clear() throws {
        try lock.withLock { try removeFile() }
    }

    public func clear(requestID: UUID) throws {
        try lock.withLock {
            guard let data = try? Data(contentsOf: file),
                  let take = try? JSONDecoder().decode(FailedTake.self, from: data),
                  take.metadata.requestID == requestID else { return }
            try removeFile()
        }
    }

    private func removeFile() throws {
        do {
            try FileManager.default.removeItem(at: file)
        } catch CocoaError.fileNoSuchFile {
            return
        }
    }
}

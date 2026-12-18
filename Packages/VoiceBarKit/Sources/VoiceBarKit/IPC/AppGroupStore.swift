import Foundation

public enum IPCFile: String, CaseIterable, Sendable {
    case command = "command.json"
    case snapshot = "session.json"
    case heartbeat = "heartbeat.json"
    case level = "level.json"
    case result = "result.json"
    case keyboardStatus = "keyboard.json"
    case origin = "origin.json"
}

public final class AppGroupStore: Sendable {
    public let directory: URL

    public init(directory: URL) throws {
        self.directory = directory
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    public static func shared(appGroup: String = AppIdentity.appGroup) -> AppGroupStore? {
        guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup) else {
            return nil
        }
        return try? AppGroupStore(directory: container.appending(path: "ipc", directoryHint: .isDirectory))
    }

    public func write<Value: Encodable>(_ value: Value, to file: IPCFile) throws {
        let data = try Self.encoder.encode(value)
        try data.write(to: url(for: file), options: [.atomic])
    }

    public func read<Value: Decodable>(_ type: Value.Type, from file: IPCFile) -> Value? {
        guard let data = try? Data(contentsOf: url(for: file)) else { return nil }
        return try? Self.decoder.decode(type, from: data)
    }

    public func remove(_ file: IPCFile) {
        try? FileManager.default.removeItem(at: url(for: file))
    }

    public func url(for file: IPCFile) -> URL {
        directory.appending(path: file.rawValue, directoryHint: .notDirectory)
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .millisecondsSince1970
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        return decoder
    }()
}

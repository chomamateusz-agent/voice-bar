import Foundation

public protocol TranscriptionProvider: Sendable {
    var id: ProviderID { get }
    var models: [ModelInfo] { get }
    func transcribe(audio: AudioPayload, language: TranscriptionLanguage) async throws -> Transcript
    func testConnection() async throws
}

public extension TranscriptionProvider {
    var models: [ModelInfo] { ModelCatalog.transcriptionModels(for: id) }
}

public struct ProviderConfiguration: Sendable {
    public let apiKey: String
    public let model: String
    public let session: URLSession
    public let timeout: TimeInterval

    public init(apiKey: String, model: String, session: URLSession = .shared, timeout: TimeInterval = 60) {
        self.apiKey = apiKey
        self.model = model
        self.session = session
        self.timeout = timeout
    }
}

public enum TranscriptionError: Error, Equatable, Sendable {
    case missingAPIKey(ProviderID)
    case sharingNotAllowed(ProviderID)
    case payloadTooLarge(ProviderID)
    case unauthorized(String?)
    case rateLimited(String?)
    case invalidRequest(String?)
    case server(status: Int, message: String?)
    case network(String)
    case timeout
    case cancelled
    case invalidResponse
    case emptyTranscript
    case audioUnavailable

    public var userMessage: String {
        switch self {
        case .missingAPIKey(let provider):
            "Brak klucza API dla \(provider.displayName). Dodaj go w Ustawieniach."
        case .sharingNotAllowed(let provider):
            "Brak zgody na wysyłanie danych do \(provider.displayName). Włącz ją w Ustawieniach."
        case .payloadTooLarge(let provider):
            "Nagranie jest za długie dla \(provider.displayName) (limit żądania 20 MB). Zostało zapisane w Historii — ponów je u innego dostawcy."
        case .unauthorized:
            "Klucz API został odrzucony. Sprawdź, czy jest poprawny i aktywny."
        case .rateLimited:
            "Przekroczono limit dostawcy. Spróbuj za chwilę."
        case .invalidRequest(let message):
            "Dostawca odrzucił żądanie" + (message.map { ": \($0)" } ?? ".")
        case .server(let status, _):
            "Błąd serwera dostawcy (\(status)). Spróbuj ponownie."
        case .network:
            "Brak połączenia z internetem lub z dostawcą."
        case .timeout:
            "Dostawca nie odpowiedział na czas."
        case .cancelled:
            "Anulowano."
        case .invalidResponse:
            "Nieczytelna odpowiedź dostawcy."
        case .emptyTranscript:
            "Nie rozpoznano mowy."
        case .audioUnavailable:
            "Brak nagrania do przetworzenia."
        }
    }
}

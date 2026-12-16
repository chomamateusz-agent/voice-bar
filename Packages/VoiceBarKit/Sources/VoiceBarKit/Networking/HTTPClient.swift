import Foundation

public struct HTTPResponse: Sendable {
    public let status: Int
    public let data: Data

    public var isSuccess: Bool { (200..<300).contains(status) }
}

public struct HTTPClient: Sendable {
    public let session: URLSession
    public let timeout: TimeInterval

    public init(session: URLSession, timeout: TimeInterval) {
        self.session = session
        self.timeout = timeout
    }

    public func send(_ request: URLRequest) async throws(TranscriptionError) -> HTTPResponse {
        var request = request
        request.timeoutInterval = timeout
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw TranscriptionError.invalidResponse }
            return HTTPResponse(status: http.statusCode, data: data)
        } catch let error as TranscriptionError {
            throw error
        } catch let error as URLError {
            switch error.code {
            case .timedOut: throw .timeout
            case .cancelled: throw .cancelled
            default: throw .network(error.localizedDescription)
            }
        } catch is CancellationError {
            throw .cancelled
        } catch {
            throw .network(error.localizedDescription)
        }
    }

    public func sendExpectingSuccess(
        _ request: URLRequest,
        redacting secret: String? = nil,
        errorMessage: (Data) -> String? = HTTPClient.genericErrorMessage
    ) async throws(TranscriptionError) -> Data {
        let response = try await send(request)
        guard response.isSuccess else {
            var errorData = response.data
            if let secret, !secret.isEmpty, let body = String(data: errorData, encoding: .utf8) {
                errorData = Data(body.replacingOccurrences(of: secret, with: "[ukryto]").utf8)
            }
            var message = errorMessage(errorData)
            if let secret, !secret.isEmpty {
                message = message?.replacingOccurrences(of: secret, with: "[ukryto]")
            }
            throw HTTPClient.error(for: response.status, message: message)
        }
        return response.data
    }

    public static func error(for status: Int, message: String?) -> TranscriptionError {
        switch status {
        case 401, 403: .unauthorized(message)
        case 429: .rateLimited(message)
        case 400..<500: .invalidRequest(message)
        default: .server(status: status, message: message)
        }
    }

    public static func genericErrorMessage(from data: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: data) else {
            let text = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
            return text?.isEmpty == false ? String(text!.prefix(300)) : nil
        }
        return findMessage(in: object).map { String($0.prefix(300)) }
    }

    private static func findMessage(in object: Any) -> String? {
        if let string = object as? String { return string }
        if let array = object as? [Any] {
            return array.lazy.compactMap { findMessage(in: $0) }.first
        }
        guard let dictionary = object as? [String: Any] else { return nil }
        for key in ["message", "msg", "err_msg", "error_description"] {
            if let value = dictionary[key] as? String { return value }
        }
        for key in ["error", "detail", "errors"] {
            if let nested = dictionary[key], let value = findMessage(in: nested) { return value }
        }
        return nil
    }
}

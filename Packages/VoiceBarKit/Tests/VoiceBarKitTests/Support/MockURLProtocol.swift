import Foundation
import os

struct RecordedRequest: Sendable {
    let url: URL
    let method: String
    let headers: [String: String]
    let body: Data

    func header(_ name: String) -> String? {
        headers.first { $0.key.caseInsensitiveCompare(name) == .orderedSame }?.value
    }

    var bodyString: String { String(decoding: body, as: UTF8.self) }

    var queryItems: [String: String] {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return Dictionary(items.map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { _, last in last })
    }
}

enum MockReply: Sendable {
    case response(status: Int, body: Data, headers: [String: String] = ["Content-Type": "application/json"])
    case failure(URLError.Code)

    static func json(_ status: Int, _ body: String) -> MockReply {
        .response(status: status, body: Data(body.utf8))
    }
}

final class MockServer: Sendable {
    typealias Handler = @Sendable (RecordedRequest) -> MockReply

    let id = UUID().uuidString
    private let state = OSAllocatedUnfairLock(initialState: (requests: [RecordedRequest](), handler: Handler?.none))

    init(_ handler: @escaping Handler) {
        state.withLock { $0.handler = handler }
        MockURLProtocol.register(self)
    }

    static func replying(_ reply: MockReply) -> MockServer {
        MockServer { _ in reply }
    }

    var session: URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        configuration.httpAdditionalHeaders = [MockURLProtocol.serverHeader: id]
        return URLSession(configuration: configuration)
    }

    var requests: [RecordedRequest] { state.withLock { $0.requests } }
    var lastRequest: RecordedRequest? { requests.last }

    fileprivate func handle(_ request: RecordedRequest) -> MockReply {
        let handler = state.withLock { state -> Handler? in
            state.requests.append(request)
            return state.handler
        }
        return handler?(request) ?? .failure(.badServerResponse)
    }
}

final class MockURLProtocol: URLProtocol, @unchecked Sendable {
    static let serverHeader = "X-VoiceBar-Mock-Server"
    private static let servers = OSAllocatedUnfairLock(initialState: [String: MockServer]())

    static func register(_ server: MockServer) {
        servers.withLock { $0[server.id] = server }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let serverID = request.value(forHTTPHeaderField: Self.serverHeader) ?? ""
        guard let server = Self.servers.withLock({ $0[serverID] }), let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.unsupportedURL))
            return
        }
        var headers = request.allHTTPHeaderFields ?? [:]
        headers.removeValue(forKey: Self.serverHeader)
        let recorded = RecordedRequest(url: url, method: request.httpMethod ?? "GET", headers: headers, body: Self.body(of: request))

        switch server.handle(recorded) {
        case .failure(let code):
            client?.urlProtocol(self, didFailWithError: URLError(code))
        case .response(let status, let body, let responseHeaders):
            let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: responseHeaders)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: body)
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    override func stopLoading() {}

    private static func body(of request: URLRequest) -> Data {
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { return Data() }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 16_384)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else { break }
            data.append(buffer, count: count)
        }
        return data
    }
}

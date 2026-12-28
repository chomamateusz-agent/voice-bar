import Foundation
import Testing
@testable import VoiceBarKit

private final class NullableProxy: NSObject {
    @objc var documentIdentifier: NSUUID?
}

@Suite struct NullableDocumentIdentifierTests {
    @Test func handlesNilWithoutBridgingTrap() {
        #expect(NullableDocumentIdentifier.read(from: NullableProxy()) == nil)
    }
    @Test func preservesKnownIdentifier() {
        let proxy = NullableProxy()
        let identifier = UUID()
        proxy.documentIdentifier = identifier as NSUUID
        #expect(NullableDocumentIdentifier.read(from: proxy) == identifier)
    }
    @Test func ignoresObjectsWithoutGetter() {
        #expect(NullableDocumentIdentifier.read(from: NSObject()) == nil)
    }
}

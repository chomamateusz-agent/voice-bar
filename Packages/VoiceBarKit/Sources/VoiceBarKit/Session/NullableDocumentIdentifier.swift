import Foundation

public enum NullableDocumentIdentifier {
    public static func read(from object: NSObject) -> UUID? {
        let selector = NSSelectorFromString("documentIdentifier")
        guard object.responds(to: selector),
              let identifier = object.perform(selector)?.takeUnretainedValue() as? NSUUID else { return nil }
        return identifier as UUID
    }
}

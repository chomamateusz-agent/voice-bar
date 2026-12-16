import Foundation
import os

public enum IPCNotification: String, CaseIterable, Sendable {
    case start
    case stop
    case cancel
    case state
    case level
    case result
    case keyboardStatus

    public var name: String { "\(AppIdentity.appBundleID).ipc.\(rawValue)" }
}

public final class DarwinNotifier: Sendable {
    public typealias Handler = @Sendable (IPCNotification) -> Void

    public final class Observation: Sendable {
        fileprivate let notifier: DarwinNotifier
        fileprivate let token: UUID

        fileprivate init(notifier: DarwinNotifier, token: UUID) {
            self.notifier = notifier
            self.token = token
        }

        public func cancel() {
            notifier.remove(token)
        }

        deinit {
            notifier.remove(token)
        }
    }

    public static let shared = DarwinNotifier()

    private let observers = OSAllocatedUnfairLock(initialState: [IPCNotification: [UUID: Handler]]())

    private init() {}

    public func post(_ notification: IPCNotification) {
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            CFNotificationName(notification.name as CFString),
            nil,
            nil,
            true
        )
    }

    public func observe(_ notifications: [IPCNotification], handler: @escaping Handler) -> Observation {
        let token = UUID()
        observers.withLock { state in
            for notification in notifications {
                if state[notification, default: [:]].isEmpty { addSystemObserver(for: notification) }
                state[notification, default: [:]][token] = handler
            }
        }
        return Observation(notifier: self, token: token)
    }

    fileprivate func remove(_ token: UUID) {
        observers.withLock { state in
            for notification in Array(state.keys) where state[notification]?.removeValue(forKey: token) != nil {
                guard state[notification]?.isEmpty == true else { continue }
                state[notification] = nil
                removeSystemObserver(for: notification)
            }
        }
    }

    fileprivate func deliver(_ name: String) {
        guard let notification = IPCNotification.allCases.first(where: { $0.name == name }) else { return }
        let handlers = observers.withLock { Array(($0[notification] ?? [:]).values) }
        for handler in handlers {
            handler(notification)
        }
    }

    private func removeSystemObserver(for notification: IPCNotification) {
        CFNotificationCenterRemoveObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            Unmanaged.passUnretained(self).toOpaque(),
            CFNotificationName(notification.name as CFString),
            nil
        )
    }

    private func addSystemObserver(for notification: IPCNotification) {
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            Unmanaged.passUnretained(self).toOpaque(),
            { _, observer, name, _, _ in
                guard let observer, let name else { return }
                let notifier = Unmanaged<DarwinNotifier>.fromOpaque(observer).takeUnretainedValue()
                notifier.deliver(name.rawValue as String)
            },
            notification.name as CFString,
            nil,
            .deliverImmediately
        )
    }
}

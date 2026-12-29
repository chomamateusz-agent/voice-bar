import UIKit
import VoiceBarKit

final class KeyboardViewController: UIInputViewController {
    private static let lastInsertedKey = "lastInsertedRequestID"

    private let bar = KeyboardBarView()
    private let basicBar = BasicInputBarView()
    private var heightConstraint: NSLayoutConstraint?
    private var ipc: KeyboardIPCClient?
    private var observation: DarwinNotifier.Observation?
    private var ticker: Timer?
    private var settings = AppSettings()
    private var undo = InsertionUndo()
    private var needsResync = false
    private var machine = KeyboardDictationMachine(
        lastInsertedRequestID: UserDefaults.standard.string(forKey: KeyboardViewController.lastInsertedKey).flatMap(UUID.init)
    )

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        for subview in [bar, basicBar] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(subview)
            NSLayoutConstraint.activate([
                subview.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                subview.trailingAnchor.constraint(equalTo: view.trailingAnchor),
                subview.topAnchor.constraint(equalTo: view.topAnchor),
                subview.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            ])
        }
        let height = view.heightAnchor.constraint(equalToConstant: CGFloat(KeyboardHeight.normal.pointHeight))
        height.priority = .defaultHigh + 1
        height.isActive = true
        heightConstraint = height
        wireActions()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        connect()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        handle(.disappeared(at: .now))
        disconnect()
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        bar.showsGlobeKey = needsInputModeSwitchKey
        basicBar.apply(layout)
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        bar.applyReturnKeyType(textDocumentProxy.returnKeyType)
        basicBar.applyReturnKeyType(textDocumentProxy.returnKeyType)
    }

    private var layout: KeyboardLayout {
        KeyboardLayout(hasFullAccess: hasFullAccess, needsInputModeSwitchKey: needsInputModeSwitchKey)
    }

    private func connect() {
        if hasFullAccess {
            settings = SettingsStore().load()
            ipc = AppGroupStore.shared().map { KeyboardIPCClient(store: $0) }
        } else {
            settings = AppSettings()
            ipc = nil
        }
        heightConstraint?.constant = CGFloat(settings.keyboardHeight.pointHeight)
        bar.isHidden = !layout.allowsDictation
        basicBar.isHidden = layout.allowsDictation
        basicBar.apply(layout)
        bar.applyReturnKeyType(textDocumentProxy.returnKeyType)
        basicBar.applyReturnKeyType(textDocumentProxy.returnKeyType)

        guard let ipc else { return render() }
        try? ipc.reportStatus(KeyboardStatus(hasFullAccess: true, lastSeen: .now))
        observation = DarwinNotifier.shared.observe([.state, .level, .result]) { [weak self] notification in
            DispatchQueue.main.async { self?.received(notification) }
        }
        ticker = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        received(.state)
        received(.result)
    }

    private func disconnect() {
        observation = nil
        ticker?.invalidate()
        ticker = nil
    }

    private func wireActions() {
        bar.onMic = { [weak self] in self?.handle(.micTapped(newRequestID: UUID(), at: .now)) }
        bar.onCancel = { [weak self] in self?.handle(.cancelTapped(at: .now)) }
        bar.onStatusTapped = { [weak self] in self?.handle(.errorDismissed) }
        bar.onBackspace = { [weak self] in self?.press(.backspace) }
        bar.onReturn = { [weak self] in self?.press(.returnKey) }
        bar.onUndo = { [weak self] in self?.undoLastInsertion() }
        for globe in [bar.globeButton, basicBar.globeButton] {
            globe.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
        }
        bar.onNextKeyboard = { [weak self] in self?.advanceToNextInputMode() }
        basicBar.onKey = { [weak self] key in self?.press(key) }
        basicBar.onOpenApp = { [weak self] in
            self?.openHostApp(URL(string: "\(AppIdentity.urlScheme)://settings")!)
        }
    }

    private func press(_ key: KeyboardKey) {
        switch key.textAction {
        case .insert(let text)?: textDocumentProxy.insertText(text)
        case .deleteBackward?: textDocumentProxy.deleteBackward()
        case nil: return
        }
        undo.clear()
    }

    private func received(_ notification: IPCNotification) {
        guard let ipc else { return }
        let now = Date.now
        switch notification {
        case .state:
            if let result = ipc.result() { handle(.resultArrived(result)) }
            guard let snapshot = ipc.snapshot() else { break }
            handle(.snapshotChanged(snapshot, hostAlive: ipc.isHostAlive(at: now), at: now))
        case .level:
            if let level = ipc.level(), level.requestID == machine.state.requestID {
                bar.level = level.level
            }
        case .result:
            if let result = ipc.result() { handle(.resultArrived(result)) }
        default:
            break
        }
    }

    private func tick() {
        let now = Date.now
        handle(.tick(at: now, hostAlive: ipc?.isHostAlive(at: now) ?? false))
        guard needsResync else { return }
        needsResync = false
        received(.state)
    }

    private func handle(_ event: KeyboardDictationEvent) {
        if let ipc { machine.origin = ipc.origin() }
        let awaitedDocumentID = machine.awaitsDocumentID
        let previousDocumentID = machine.documentID
        machine.documentID = currentDocumentID
        if awaitedDocumentID, let documentID = machine.documentID, documentID != previousDocumentID { needsResync = true }
        let effects = machine.handle(event)
        for effect in effects { perform(effect) }
        render()
    }

    private var currentDocumentID: UUID? {
        (textDocumentProxy as? NSObject).flatMap(NullableDocumentIdentifier.read)
    }

    private func perform(_ effect: KeyboardDictationEffect) {
        switch effect {
        case .send(let command):
            try? ipc?.send(command)
            if command.kind == .start { haptic(.medium) }
        case .openHostApp(let requestID):
            var components = URLComponents()
            components.scheme = AppIdentity.urlScheme
            components.host = "record"
            components.queryItems = [URLQueryItem(name: "request", value: requestID.uuidString)]
            if let url = components.url { openHostApp(url) }
        case .insert(let text, let requestID):
            UserDefaults.standard.set(requestID.uuidString, forKey: Self.lastInsertedKey)
            insert(text)
            haptic(.light)
        case .recordOrigin(let origin):
            try? ipc?.record(origin)
        case .discardResult(let requestID):
            ipc?.discardResult(for: requestID)
        }
    }

    private func insert(_ transcript: String) {
        var text = TextInsertion.prepare(transcript, after: textDocumentProxy.documentContextBeforeInput, autoSpace: settings.autoSpace)
        if settings.enterAfterInsertion { text += "\n" }
        let documentID = currentDocumentID
        textDocumentProxy.insertText(text)
        undo.record(text, in: documentID)
    }

    private func undoLastInsertion() {
        guard let count = undo.undo(contextBefore: textDocumentProxy.documentContextBeforeInput, in: currentDocumentID) else { return }
        for _ in 0..<count { textDocumentProxy.deleteBackward() }
        haptic(.light)
    }

    private func render() {
        bar.render(machine.state, now: .now, canUndo: undo.canUndo)
    }

    private func haptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        guard settings.hapticsEnabled, hasFullAccess else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    private func openHostApp(_ url: URL) {
        let selector = NSSelectorFromString("openURL:options:completionHandler:")
        var responder: UIResponder? = self
        while let current = responder {
            if let application = current as? UIApplication,
               let method = class_getInstanceMethod(type(of: application), selector) {
                typealias OpenURL = @convention(c) (NSObject, Selector, NSURL, NSDictionary, (@convention(block) (Bool) -> Void)?) -> Void
                let open = unsafeBitCast(method_getImplementation(method), to: OpenURL.self)
                open(application, selector, url as NSURL, NSDictionary(), nil)
                return
            }
            responder = current.next
        }
    }
}

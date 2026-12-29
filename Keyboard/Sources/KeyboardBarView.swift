import UIKit
import VoiceBarKit

final class KeyboardBarView: UIView {
    var onMic: (() -> Void)?
    var onCancel: (() -> Void)?
    var onStatusTapped: (() -> Void)?
    var onBackspace: (() -> Void)?
    var onReturn: (() -> Void)?
    var onUndo: (() -> Void)?
    var onNextKeyboard: (() -> Void)?

    let globeButton = KeyboardBarView.keyButton(symbol: "globe", label: "Następna klawiatura")
    private let nextKeyboardButton = KeyboardBarView.keyButton(symbol: "keyboard", title: "Klawiatura", label: "Klawiatura")
    private let undoButton = KeyboardBarView.keyButton(symbol: "arrow.uturn.backward", label: "Cofnij wstawienie")
    private let backspaceButton = RepeatingButton(configuration: KeyboardBarView.keyConfiguration(symbol: "delete.left"))
    private let returnButton = KeyboardBarView.keyButton(symbol: "return", label: "Enter")
    private let micButton = MicButton()
    private let cancelButton = KeyboardBarView.keyButton(symbol: "xmark", label: "Anuluj")
    private let statusLabel = UILabel()
    private let levelMeter = UIProgressView(progressViewStyle: .bar)
    private var recordingStartedAt: Date?

    var showsGlobeKey = false {
        didSet { globeButton.isHidden = !showsGlobeKey }
    }

    var level: Float = 0 {
        didSet { levelMeter.setProgress(level, animated: true) }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        build()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func applyReturnKeyType(_ type: UIReturnKeyType?) {
        returnButton.configuration?.image = UIImage(systemName: Self.returnSymbol(for: type))
    }

    static func returnSymbol(for type: UIReturnKeyType?) -> String {
        switch type {
        case .search, .google, .yahoo: "magnifyingglass"
        case .send: "paperplane"
        case .go, .join, .route, .next, .continue: "arrow.right"
        default: "return"
        }
    }

    func render(_ state: KeyboardDictationState, now: Date, canUndo: Bool) {
        undoButton.isEnabled = canUndo
        micButton.render(state)
        cancelButton.isHidden = state.requestID == nil
        levelMeter.isHidden = true
        statusLabel.textColor = .secondaryLabel

        switch state {
        case .idle:
            recordingStartedAt = nil
            statusLabel.text = "Dotknij, aby dyktować"
        case .connecting:
            statusLabel.text = "Łączenie z VoiceBar…"
        case .recording(_, let startedAt):
            recordingStartedAt = startedAt
            levelMeter.isHidden = false
            statusLabel.textColor = .label
            statusLabel.text = Self.elapsed(from: startedAt, to: now)
        case .transcribing:
            statusLabel.text = "Przetwarzam…"
        case .error(let message):
            statusLabel.textColor = .systemRed
            statusLabel.text = message
        }
        micButton.accessibilityValue = statusLabel.text
    }

    static func elapsed(from start: Date, to now: Date) -> String {
        let seconds = max(0, Int(now.timeIntervalSince(start)))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    private func build() {
        statusLabel.font = .preferredFont(forTextStyle: .caption2)
        statusLabel.adjustsFontForContentSizeCategory = true
        statusLabel.numberOfLines = 2
        statusLabel.isUserInteractionEnabled = true
        statusLabel.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(statusTapped)))
        statusLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        levelMeter.progressTintColor = .systemRed
        levelMeter.trackTintColor = .tertiarySystemFill

        let statusStack = UIStackView(arrangedSubviews: [statusLabel, levelMeter])
        statusStack.axis = .vertical
        statusStack.spacing = 4

        nextKeyboardButton.configuration?.imagePlacement = .top
        nextKeyboardButton.setContentCompressionResistancePriority(.required, for: .horizontal)

        let micControls = UIStackView(arrangedSubviews: [micButton, cancelButton])
        micControls.spacing = 4
        micControls.alignment = .center

        let center = UIStackView(arrangedSubviews: [micControls, statusStack])
        center.axis = .vertical
        center.alignment = .center
        center.spacing = 4

        let leading = UIStackView(arrangedSubviews: [globeButton, nextKeyboardButton, undoButton])
        let trailing = UIStackView(arrangedSubviews: [backspaceButton, returnButton])
        for side in [leading, trailing] {
            side.axis = .horizontal
            side.spacing = 4
            side.alignment = .center
        }

        let row = UIStackView(arrangedSubviews: [leading, center, trailing])
        row.axis = .horizontal
        row.alignment = .center
        row.distribution = .equalCentering
        row.spacing = 8
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: layoutMarginsGuide.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: layoutMarginsGuide.trailingAnchor),
            row.centerYAnchor.constraint(equalTo: centerYAnchor),
            center.widthAnchor.constraint(lessThanOrEqualTo: row.widthAnchor, multiplier: 0.55),
            levelMeter.widthAnchor.constraint(equalToConstant: 64),
        ])

        globeButton.isHidden = true
        backspaceButton.accessibilityLabel = "Usuń"
        micButton.addAction(UIAction { [weak self] _ in self?.onMic?() }, for: .touchUpInside)
        cancelButton.addAction(UIAction { [weak self] _ in self?.onCancel?() }, for: .touchUpInside)
        undoButton.addAction(UIAction { [weak self] _ in self?.onUndo?() }, for: .touchUpInside)
        returnButton.addAction(UIAction { [weak self] _ in self?.onReturn?() }, for: .touchUpInside)
        nextKeyboardButton.addAction(UIAction { [weak self] _ in self?.onNextKeyboard?() }, for: .touchUpInside)
        backspaceButton.onRepeat = { [weak self] in self?.onBackspace?() }
    }

    @objc private func statusTapped() {
        onStatusTapped?()
    }

    static func keyConfiguration(symbol: String, title: String? = nil) -> UIButton.Configuration {
        var configuration = UIButton.Configuration.gray()
        configuration.image = UIImage(systemName: symbol)
        configuration.title = title
        configuration.imagePadding = 4
        configuration.cornerStyle = .medium
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 10, bottom: 10, trailing: 10)
        configuration.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(textStyle: .body)
        configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var attributes = attributes
            attributes.font = .preferredFont(forTextStyle: .footnote)
            return attributes
        }
        return configuration
    }

    static func keyButton(symbol: String, title: String? = nil, label: String) -> UIButton {
        let button = UIButton(configuration: keyConfiguration(symbol: symbol, title: title))
        button.accessibilityLabel = label
        return button
    }
}

final class MicButton: UIButton {
    private let spinner = UIActivityIndicatorView(style: .medium)
    private static let diameter: CGFloat = 48

    init() {
        super.init(frame: .zero)
        var configuration = UIButton.Configuration.filled()
        configuration.cornerStyle = .capsule
        configuration.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(pointSize: 22, weight: .semibold)
        self.configuration = configuration
        accessibilityLabel = "Dyktuj"
        translatesAutoresizingMaskIntoConstraints = false
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.color = .white
        spinner.isUserInteractionEnabled = false
        addSubview(spinner)
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: Self.diameter),
            heightAnchor.constraint(equalToConstant: Self.diameter),
            spinner.centerXAnchor.constraint(equalTo: centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func render(_ state: KeyboardDictationState) {
        var symbol: String? = "mic.fill"
        var color = UIColor.tintColor
        var busy = false
        switch state {
        case .idle: break
        case .connecting, .transcribing:
            symbol = nil
            busy = true
        case .recording:
            symbol = "stop.fill"
            color = .systemRed
        case .error:
            symbol = "mic.badge.xmark"
            color = .systemOrange
        }
        configuration?.image = symbol.flatMap { UIImage(systemName: $0) }
        configuration?.baseBackgroundColor = color
        isEnabled = !isTranscribing(state)
        busy ? spinner.startAnimating() : spinner.stopAnimating()
        accessibilityLabel = if case .recording = state { "Zakończ dyktowanie" } else { "Dyktuj" }
    }

    private func isTranscribing(_ state: KeyboardDictationState) -> Bool {
        if case .transcribing = state { return true }
        return false
    }
}

final class RepeatingButton: UIButton {
    var onRepeat: (() -> Void)?
    private var timer: Timer?

    init(configuration: UIButton.Configuration) {
        super.init(frame: .zero)
        self.configuration = configuration
        addAction(UIAction { [weak self] _ in self?.begin() }, for: .touchDown)
        for event: UIControl.Event in [.touchUpInside, .touchUpOutside, .touchDragExit, .touchCancel] {
            addAction(UIAction { [weak self] _ in self?.end() }, for: event)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow == nil { end() }
    }

    override func accessibilityActivate() -> Bool {
        onRepeat?()
        return true
    }

    private func begin() {
        onRepeat?()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.timer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in
                    MainActor.assumeIsolated { self?.onRepeat?() }
                }
            }
        }
    }

    private func end() {
        timer?.invalidate()
        timer = nil
    }
}

final class BasicInputBarView: UIView {
    var onKey: ((KeyboardKey) -> Void)?
    var onOpenApp: (() -> Void)?
    let globeButton = KeyboardBarView.keyButton(symbol: "globe", label: "Następna klawiatura")
    private let spaceButton = KeyboardBarView.keyButton(symbol: "space", label: "Spacja")
    private let backspaceButton = RepeatingButton(configuration: KeyboardBarView.keyConfiguration(symbol: "delete.left"))
    private let returnButton = KeyboardBarView.keyButton(symbol: "return", label: "Enter")
    private let banner = UIStackView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        build()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func apply(_ layout: KeyboardLayout) {
        globeButton.isHidden = !layout.basicKeys.contains(.nextKeyboard)
        banner.isHidden = !layout.showsFullAccessBanner
    }

    func applyReturnKeyType(_ type: UIReturnKeyType?) {
        returnButton.configuration?.image = UIImage(systemName: KeyboardBarView.returnSymbol(for: type))
    }

    private func build() {
        let label = UILabel()
        label.text = "Włącz „Pełny dostęp” do dyktowania."
        label.font = .preferredFont(forTextStyle: .caption2)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = .secondaryLabel
        label.numberOfLines = 2
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        var openConfiguration = UIButton.Configuration.tinted()
        openConfiguration.title = "Otwórz VoiceBar"
        openConfiguration.cornerStyle = .capsule
        openConfiguration.buttonSize = .mini
        let openButton = UIButton(configuration: openConfiguration)
        openButton.setContentHuggingPriority(.required, for: .horizontal)
        openButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        openButton.addAction(UIAction { [weak self] _ in self?.onOpenApp?() }, for: .touchUpInside)

        banner.addArrangedSubview(label)
        banner.addArrangedSubview(openButton)
        banner.axis = .horizontal
        banner.alignment = .center
        banner.spacing = 8

        for button in [globeButton, backspaceButton, returnButton] {
            button.setContentHuggingPriority(.required, for: .horizontal)
            button.setContentCompressionResistancePriority(.required, for: .horizontal)
        }
        spaceButton.setContentHuggingPriority(.defaultLow, for: .horizontal)
        backspaceButton.accessibilityLabel = "Usuń"
        let keys = UIStackView(arrangedSubviews: [globeButton, spaceButton, backspaceButton, returnButton])
        keys.axis = .horizontal
        keys.spacing = 6

        let column = UIStackView(arrangedSubviews: [banner, keys])
        column.axis = .vertical
        column.spacing = 6
        column.translatesAutoresizingMaskIntoConstraints = false
        addSubview(column)
        NSLayoutConstraint.activate([
            column.leadingAnchor.constraint(equalTo: layoutMarginsGuide.leadingAnchor),
            column.trailingAnchor.constraint(equalTo: layoutMarginsGuide.trailingAnchor),
            column.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])

        globeButton.isHidden = true
        spaceButton.addAction(UIAction { [weak self] _ in self?.onKey?(.space) }, for: .touchUpInside)
        returnButton.addAction(UIAction { [weak self] _ in self?.onKey?(.returnKey) }, for: .touchUpInside)
        backspaceButton.onRepeat = { [weak self] in self?.onKey?(.backspace) }
    }
}

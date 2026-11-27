import AppKit

/// What a longer operation reports while it runs on another thread.
final class OperationProgress: @unchecked Sendable {
    private let lock = NSLock()
    private var currentMessage = ""
    private var cancelled = false

    /// What the operation does right now, e.g. “Copying 2 of 5 to “Projekte”…”.
    var message: String {
        lock.withLock { currentMessage }
    }

    /// `true` once the user clicked Cancel.
    var isCancelled: Bool {
        lock.withLock { cancelled }
    }

    func report(_ message: String) {
        lock.withLock { currentMessage = message }
    }

    func cancel() {
        lock.withLock { cancelled = true }
    }
}

/// Runs a longer operation, such as copying to a network share, on another thread while the
/// helper keeps handling events. If it takes longer than half a second, a ``ProgressPanel``
/// shows what it does and offers to cancel.
enum BackgroundWork {
    @MainActor static func run<T: Sendable>(title: String, _ work: @escaping @Sendable (OperationProgress) throws -> T) throws -> T {
        let progress = OperationProgress()
        let outcome = Outcome<T>()
        Thread.detachNewThread {
            outcome.finish(Result { try work(progress) })
        }

        let application = NSApplication.shared
        application.setActivationPolicy(.accessory)
        let start = Date()
        var panel: ProgressPanel?
        while !outcome.isFinished {
            if panel == nil, Date().timeIntervalSince(start) > 0.5 {
                panel = ProgressPanel(title: title, progress: progress)
                panel?.show()
            }
            panel?.update()
            if let event = application.nextEvent(matching: .any, until: Date().addingTimeInterval(0.05), inMode: .default, dequeue: true) {
                application.sendEvent(event)
            }
        }
        panel?.close()
        return try outcome.get()
    }
}

/// The result of work on another thread.
private final class Outcome<T: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var result: Result<T, Error>?

    var isFinished: Bool {
        lock.withLock { result != nil }
    }

    func finish(_ result: Result<T, Error>) {
        lock.withLock { self.result = result }
    }

    func get() throws -> T {
        guard let result = lock.withLock({ result }) else { throw TransferError.cancelled }
        return try result.get()
    }
}

/// A small floating panel with a message, a progress bar and a Cancel button. It doesn't take
/// the focus from Finder.
@MainActor final class ProgressPanel: NSObject {
    private let window: NSPanel
    private let messageField = NSTextField(labelWithString: "")
    private let progress: OperationProgress

    init(title: String, progress: OperationProgress) {
        self.progress = progress
        window = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 400, height: 110), styleMask: [.titled, .nonactivatingPanel], backing: .buffered, defer: false)
        super.init()
        window.title = title
        window.isFloatingPanel = true
        window.level = .floating
        window.hidesOnDeactivate = false

        messageField.lineBreakMode = .byTruncatingMiddle
        messageField.stringValue = progress.message
        let indicator = NSProgressIndicator()
        indicator.style = .bar
        indicator.isIndeterminate = true
        indicator.startAnimation(nil)
        let button = NSButton(title: String(localized: "Cancel", comment: "Button that closes a dialog or stops an operation"), target: self, action: #selector(cancel))

        let content = NSView()
        for view in [messageField, indicator, button] {
            view.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(view)
        }
        NSLayoutConstraint.activate([
            content.widthAnchor.constraint(equalToConstant: 400),
            messageField.topAnchor.constraint(equalTo: content.topAnchor, constant: 16),
            messageField.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            messageField.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            indicator.topAnchor.constraint(equalTo: messageField.bottomAnchor, constant: 10),
            indicator.leadingAnchor.constraint(equalTo: messageField.leadingAnchor),
            indicator.trailingAnchor.constraint(equalTo: messageField.trailingAnchor),
            button.topAnchor.constraint(equalTo: indicator.bottomAnchor, constant: 12),
            button.trailingAnchor.constraint(equalTo: messageField.trailingAnchor),
            button.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -16),
        ])
        window.contentView = content
    }

    func show() {
        window.center()
        window.orderFrontRegardless()
    }

    func update() {
        if !progress.isCancelled, messageField.stringValue != progress.message {
            messageField.stringValue = progress.message
        }
    }

    func close() {
        window.close()
    }

    @objc private func cancel() {
        progress.cancel()
        messageField.stringValue = String(localized: "Stopping after the current item…", comment: "Progress message after the user clicked Cancel")
    }

    /// The panel's content, for checking its layout.
    var contentView: NSView? {
        window.contentView
    }
}

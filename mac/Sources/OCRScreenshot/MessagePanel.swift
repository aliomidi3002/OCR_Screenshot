import AppKit

/// Works with the first click, although another app is in front.
private final class PanelButton: NSButton {
    override func acceptsFirstMouse(for _: NSEvent?) -> Bool { true }
}

/// A short message near the bottom of the screen, with at most one button. It never takes the keyboard, so ⌘V goes where
/// you were typing.
final class MessagePanel {
    private let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
    private let title = NSTextField(labelWithString: "")
    private let detail = NSTextField(wrappingLabelWithString: "")
    private let button = PanelButton(title: "", target: nil, action: nil)
    private var pressed: (() -> Void)?
    private var hide: DispatchWorkItem?

    init() {
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        let background = NSVisualEffectView()
        background.material = .hudWindow
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 14
        background.layer?.masksToBounds = true
        panel.contentView = background

        title.font = .systemFont(ofSize: 14, weight: .semibold)
        detail.font = .systemFont(ofSize: 13)
        detail.textColor = .labelColor
        detail.maximumNumberOfLines = 4
        detail.cell?.truncatesLastVisibleLine = true
        detail.preferredMaxLayoutWidth = 360
        let stack = NSStackView(views: [title, detail, button])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 4
        stack.setCustomSpacing(10, after: detail)
        button.bezelStyle = .rounded
        button.controlSize = .large
        button.target = self
        button.action = #selector(press)
        stack.translatesAutoresizingMaskIntoConstraints = false
        background.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: background.topAnchor, constant: 14),
            stack.bottomAnchor.constraint(equalTo: background.bottomAnchor, constant: -14),
            stack.leadingAnchor.constraint(equalTo: background.leadingAnchor, constant: 18),
            stack.trailingAnchor.constraint(equalTo: background.trailingAnchor, constant: -18),
            detail.widthAnchor.constraint(lessThanOrEqualToConstant: 360),
        ])
    }

    func show(_ heading: String, _ text: String, seconds: Double = 2.5, button name: String? = nil, pressed: (() -> Void)? = nil) {
        hide?.cancel()
        button.title = name ?? ""
        button.isHidden = name == nil
        self.pressed = pressed
        panel.ignoresMouseEvents = name == nil
        title.stringValue = heading
        detail.stringValue = String(text.prefix(400))
        panel.contentView?.layoutSubtreeIfNeeded()
        let size = panel.contentView?.fittingSize ?? .zero
        // on the screen with the pointer, where the screenshot was just taken
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        guard let area = screen?.visibleFrame else { return }
        panel.setFrame(NSRect(x: area.midX - size.width / 2, y: area.minY + 60, width: size.width, height: size.height), display: true)
        panel.alphaValue = 1
        panel.orderFrontRegardless()
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [.announcement: heading, .priority: NSAccessibilityPriorityLevel.high.rawValue])
        close(after: seconds)
    }

    @objc private func press() { pressed?() }

    private func close(after seconds: Double) {
        let work = DispatchWorkItem { [weak self, panel] in
            // don't disappear under the pointer
            if !panel.ignoresMouseEvents, panel.frame.contains(NSEvent.mouseLocation) { self?.close(after: 1); return }
            panel.ignoresMouseEvents = true
            NSAnimationContext.runAnimationGroup({ $0.duration = 0.25; panel.animator().alphaValue = 0 }, completionHandler: { if panel.alphaValue == 0 { panel.orderOut(nil) } })
        }
        hide = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }
}

import Cocoa

/// A small dark capsule shown under the menu bar icon while the mouse is over it.
@MainActor
final class HoverLabelController {
    private let panel: NSPanel
    private let capsule = NSView()
    private let dot = NSView()
    private let label = NSTextField(labelWithString: "")
    private let detailLabel = NSTextField(labelWithString: "")
    private var showTimer: Timer?

    init() {
        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 30),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .popUpMenu
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]

        capsule.wantsLayer = true
        capsule.layer?.backgroundColor = NSColor(srgbRed: 0.16, green: 0.16, blue: 0.18, alpha: 0.97).cgColor
        capsule.layer?.borderColor = NSColor(white: 1, alpha: 0.14).cgColor
        capsule.layer?.borderWidth = 1
        dot.wantsLayer = true
        dot.layer?.cornerRadius = 4
        label.font = NSFont.systemFont(ofSize: 13, weight: .medium)
        label.textColor = .white
        label.lineBreakMode = .byTruncatingTail
        detailLabel.font = NSFont.systemFont(ofSize: 12)
        detailLabel.textColor = NSColor(white: 1, alpha: 0.72)
        detailLabel.lineBreakMode = .byTruncatingTail
        capsule.addSubview(dot)
        capsule.addSubview(label)
        capsule.addSubview(detailLabel)
        panel.contentView = capsule
    }

    var isVisible: Bool { panel.isVisible }

    /// Shows the label under `anchor` (the status item button) after a short hover delay.
    func scheduleShow(_ status: HoverStatus, under anchor: NSView) {
        showTimer?.invalidate()
        showTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: false) { [weak self, weak anchor] _ in
            MainActor.assumeIsolated {
                guard let self, let anchor else { return }
                self.show(status, under: anchor)
            }
        }
    }

    func show(_ status: HoverStatus, under anchor: NSView) {
        update(status)
        guard let window = anchor.window else { return }
        let anchorRect = window.convertToScreen(anchor.convert(anchor.bounds, to: nil))
        let size = panel.frame.size
        var origin = NSPoint(x: anchorRect.midX - size.width / 2, y: anchorRect.minY - size.height - 6)
        if let screen = window.screen ?? NSScreen.main {
            let visible = screen.visibleFrame
            origin.x = min(max(origin.x, visible.minX + 6), visible.maxX - size.width - 6)
        }
        panel.setFrameOrigin(origin)
        panel.orderFrontRegardless()
    }

    /// Refreshes the text in place while visible.
    func update(_ status: HoverStatus) {
        label.stringValue = status.title
        detailLabel.stringValue = status.detail ?? ""
        detailLabel.isHidden = status.detail == nil
        dot.layer?.backgroundColor = status.dotColor.cgColor
        let twoLines = status.detail != nil
        let height: CGFloat = twoLines ? 46 : 30
        let textWidth = ceil(max(
            label.intrinsicContentSize.width,
            twoLines ? detailLabel.intrinsicContentSize.width : 0
        ))
        let width = textWidth + 46
        let origin = panel.frame.origin
        let oldWidth = panel.frame.width
        let oldHeight = panel.frame.height
        // Keep the top edge and the horizontal center where they are.
        panel.setFrame(
            NSRect(x: origin.x + (oldWidth - width) / 2, y: origin.y + oldHeight - height,
                   width: width, height: height),
            display: true
        )
        capsule.frame = NSRect(x: 0, y: 0, width: width, height: height)
        capsule.layer?.cornerRadius = twoLines ? 14 : height / 2
        if twoLines {
            label.frame = NSRect(x: 30, y: 24, width: textWidth + 4, height: 17)
            detailLabel.frame = NSRect(x: 30, y: 7, width: textWidth + 4, height: 16)
            dot.frame = NSRect(x: 14, y: 28.5, width: 8, height: 8)
        } else {
            label.frame = NSRect(x: 30, y: (height - 17) / 2, width: textWidth + 4, height: 17)
            dot.frame = NSRect(x: 14, y: (height - 8) / 2, width: 8, height: 8)
        }
    }

    func hide() {
        showTimer?.invalidate()
        showTimer = nil
        panel.orderOut(nil)
    }
}

/// Receives mouse enter/exit events for the status item button.
final class HoverTracker: NSResponder {
    var onEnter: (() -> Void)?
    var onExit: (() -> Void)?

    override func mouseEntered(with event: NSEvent) { onEnter?() }
    override func mouseExited(with event: NSEvent) { onExit?() }
}

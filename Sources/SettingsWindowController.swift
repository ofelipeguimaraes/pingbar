import Cocoa

/// What the Status tab shows. Built by the app delegate from live data.
struct StatusSnapshot {
    var headline: HoverStatus
    var trend: String
    var stats: String
    var loss: String
    var interfaces: [String]?   // nil when hidden in settings
    var dns: String
}

/// Everything the settings window needs from the app.
@MainActor
struct SettingsActions {
    var snapshot: () -> StatusSnapshot
    var appearanceChanged: () -> Void
    var languageChanged: () -> Void
    var networkSaved: () -> Void
    var dnsOptions: () -> [(title: String, address: String?)]
    var currentDNS: () -> String
    var applyDNS: (String?) -> Void
    var quit: () -> Void
}

/// Settings window with toolbar tabs: Status, Appearance, Network, DNS, About.
@MainActor
final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private let tabs = NSTabViewController()
    private let statusTab: StatusViewController
    var onClose: (() -> Void)?

    init(actions: SettingsActions, selectTab index: Int = 0) {
        statusTab = StatusViewController(actions: actions)
        let appearance = AppearanceViewController(actions: actions)
        let form = PreferencesViewController()
        form.onSave = actions.networkSaved
        form.title = L10n.text(.tabNetwork)
        let network = ScrollingViewController(content: form, maxHeight: 520)
        let dns = DNSViewController(actions: actions)
        let about = AboutViewController()

        tabs.tabStyle = .toolbar
        tabs.transitionOptions = [.allowUserInteraction]
        let items: [(NSViewController, L10n.Key, String)] = [
            (statusTab, .tabStatus, "gauge.with.dots.needle.67percent"),
            (appearance, .tabAppearance, "paintbrush"),
            (network, .tabNetwork, "network"),
            (dns, .tabDNS, "server.rack"),
            (about, .tabAbout, "info.circle"),
        ]
        for (controller, key, symbol) in items {
            Self.fitPreferredSize(controller)
            let item = NSTabViewItem(viewController: controller)
            item.label = L10n.text(key)
            item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: item.label)
            tabs.addTabViewItem(item)
        }
        tabs.selectedTabViewItemIndex = min(max(0, index), items.count - 1)

        let window = NSWindow(contentViewController: tabs)
        window.styleMask = [.titled, .closable]
        window.toolbarStyle = .preference
        window.title = tabs.tabViewItems[tabs.selectedTabViewItemIndex].label
        super.init(window: window)
        window.delegate = self
        window.center()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    var selectedTab: Int { tabs.selectedTabViewItemIndex }

    /// Lets the window take each tab's own height when switching tabs.
    private static func fitPreferredSize(_ controller: NSViewController) {
        guard !(controller is ScrollingViewController) else { return }
        let view = controller.view
        view.layoutSubtreeIfNeeded()
        controller.preferredContentSize = view.fittingSize
    }

    func refreshStatus() { statusTab.refresh() }

    func windowWillClose(_ notification: Notification) { onClose?() }
}

// MARK: - Shared layout helpers

@MainActor
private enum Layout {
    static let width: CGFloat = 560

    static func label(_ text: String, size: CGFloat = 13, weight: NSFont.Weight = .regular,
                      color: NSColor = .labelColor) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: text)
        field.font = NSFont.systemFont(ofSize: size, weight: weight)
        field.textColor = color
        field.preferredMaxLayoutWidth = width - 60
        return field
    }

    static func stack(_ views: [NSView], spacing: CGFloat = 10) -> NSStackView {
        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = spacing
        stack.edgeInsets = NSEdgeInsets(top: 24, left: 30, bottom: 24, right: 30)
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }

    static func host(_ stack: NSStackView) -> NSView {
        let view = NSView()
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stack.topAnchor.constraint(equalTo: view.topAnchor),
            stack.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            view.widthAnchor.constraint(equalToConstant: width),
        ])
        return view
    }

    static func row(_ title: String, _ control: NSView) -> NSStackView {
        let caption = NSTextField(labelWithString: title)
        caption.alignment = .right
        caption.font = NSFont.systemFont(ofSize: 13)
        caption.widthAnchor.constraint(equalToConstant: 190).isActive = true
        let row = NSStackView(views: [caption, control])
        row.orientation = .horizontal
        row.spacing = 12
        row.alignment = .firstBaseline
        return row
    }

    static func separator() -> NSBox {
        let box = NSBox()
        box.boxType = .separator
        box.widthAnchor.constraint(equalToConstant: width - 60).isActive = true
        return box
    }
}

// MARK: - Status

@MainActor
final class StatusViewController: NSViewController {
    private let actions: SettingsActions
    private let dot = NSView()
    private let headline = Layout.label("", size: 15, weight: .semibold)
    private let trend = Layout.label("")
    private let stats = Layout.label("", size: 12, color: .secondaryLabelColor)
    private let loss = Layout.label("", size: 12, color: .secondaryLabelColor)
    private let interfacesTitle = Layout.label(L10n.text(.statusInterfaces), size: 12, weight: .semibold,
                                               color: .secondaryLabelColor)
    private let interfaces = Layout.label("", size: 12)
    private let dnsTitle = Layout.label(L10n.text(.statusCurrentDNS), size: 12, weight: .semibold,
                                        color: .secondaryLabelColor)
    private let dns = Layout.label("", size: 12)

    init(actions: SettingsActions) {
        self.actions = actions
        super.init(nibName: nil, bundle: nil)
        title = L10n.text(.tabStatus)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func loadView() {
        trend.font = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
        dot.wantsLayer = true
        dot.layer?.cornerRadius = 5
        dot.widthAnchor.constraint(equalToConstant: 10).isActive = true
        dot.heightAnchor.constraint(equalToConstant: 10).isActive = true
        let headlineRow = NSStackView(views: [dot, headline])
        headlineRow.spacing = 8
        headlineRow.alignment = .centerY

        let quit = NSButton(title: L10n.text(.statusQuit), target: self, action: #selector(quitClicked))
        quit.bezelStyle = .rounded
        quit.image = NSImage(systemSymbolName: "power", accessibilityDescription: nil)
        quit.imagePosition = .imageLeading

        let stack = Layout.stack([
            headlineRow, trend, stats, loss, Layout.separator(),
            interfacesTitle, interfaces, dnsTitle, dns, Layout.separator(), quit,
        ])
        stack.setCustomSpacing(14, after: headlineRow)
        view = Layout.host(stack)
        refresh()
    }

    func refresh() {
        guard isViewLoaded else { return }
        let snapshot = actions.snapshot()
        headline.stringValue = snapshot.headline.text
        dot.layer?.backgroundColor = snapshot.headline.dotColor.cgColor
        trend.stringValue = snapshot.trend
        trend.isHidden = snapshot.trend.isEmpty
        stats.stringValue = snapshot.stats
        stats.isHidden = snapshot.stats.isEmpty
        loss.stringValue = snapshot.loss
        loss.isHidden = snapshot.loss.isEmpty
        interfaces.stringValue = snapshot.interfaces?.joined(separator: "\n") ?? ""
        interfacesTitle.isHidden = snapshot.interfaces == nil
        interfaces.isHidden = snapshot.interfaces == nil
        dns.stringValue = snapshot.dns
    }

    @objc private func quitClicked() { actions.quit() }
}

// MARK: - Appearance

@MainActor
final class AppearanceViewController: NSViewController {
    private let actions: SettingsActions
    let iconPopup = NSPopUpButton()
    let colorsPopup = NSPopUpButton()
    let languagePopup = NSPopUpButton()

    init(actions: SettingsActions) {
        self.actions = actions
        super.init(nibName: nil, bundle: nil)
        title = L10n.text(.tabAppearance)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func loadView() {
        fill(iconPopup, [
            (IconStyle.dial.rawValue, L10n.text(.appearanceIconDial)),
            (IconStyle.classic.rawValue, L10n.text(.appearanceIconClassic)),
        ], selected: IconStyle.current.rawValue, action: #selector(iconChanged))
        fill(colorsPopup, [
            (DialColors.mono.rawValue, L10n.text(.appearanceColorMono)),
            (DialColors.progress.rawValue, L10n.text(.appearanceColorProgress)),
            (DialColors.full.rawValue, L10n.text(.appearanceColorFull)),
        ], selected: DialColors.current.rawValue, action: #selector(colorsChanged))
        fill(languagePopup, [
            (AppLanguage.system.rawValue, L10n.text(.appearanceLanguageSystem)),
            (AppLanguage.english.rawValue, "English"),
            (AppLanguage.portuguese.rawValue, "Português (Brasil)"),
        ], selected: AppLanguage.current.rawValue, action: #selector(languageChanged))
        colorsPopup.isEnabled = IconStyle.current == .dial

        let hint = Layout.label(L10n.text(.appearanceHint), size: 12, color: .secondaryLabelColor)
        let stack = Layout.stack([
            Layout.row(L10n.text(.appearanceIconStyle), iconPopup),
            Layout.row(L10n.text(.appearanceDialColors), colorsPopup),
            Layout.separator(),
            Layout.row(L10n.text(.appearanceLanguage), languagePopup),
            Layout.separator(),
            hint,
        ], spacing: 14)
        view = Layout.host(stack)
    }

    private func fill(_ popup: NSPopUpButton, _ options: [(String, String)], selected: String, action: Selector) {
        popup.removeAllItems()
        for (value, title) in options {
            popup.addItem(withTitle: title)
            popup.lastItem?.representedObject = value
        }
        if let index = options.firstIndex(where: { $0.0 == selected }) { popup.selectItem(at: index) }
        popup.target = self
        popup.action = action
        popup.widthAnchor.constraint(greaterThanOrEqualToConstant: 240).isActive = true
    }

    private func value(_ popup: NSPopUpButton) -> String {
        popup.selectedItem?.representedObject as? String ?? ""
    }

    @objc func iconChanged() {
        UserDefaults.standard.set(value(iconPopup), forKey: UserDefaultsKey.iconStyle)
        colorsPopup.isEnabled = IconStyle.current == .dial
        actions.appearanceChanged()
    }

    @objc func colorsChanged() {
        UserDefaults.standard.set(value(colorsPopup), forKey: UserDefaultsKey.dialColors)
        actions.appearanceChanged()
    }

    @objc func languageChanged() {
        UserDefaults.standard.set(value(languagePopup), forKey: UserDefaultsKey.appLanguage)
        actions.languageChanged()
    }
}

// MARK: - DNS

@MainActor
final class DNSViewController: NSViewController {
    private let actions: SettingsActions
    private let current = Layout.label("", size: 12, color: .secondaryLabelColor)
    private var options: [(title: String, address: String?)] = []

    init(actions: SettingsActions) {
        self.actions = actions
        super.init(nibName: nil, bundle: nil)
        title = L10n.text(.tabDNS)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func loadView() {
        options = actions.dnsOptions()
        var views: [NSView] = [Layout.label(L10n.text(.dnsIntro), size: 12, color: .secondaryLabelColor), current]
        for (index, option) in options.enumerated() {
            let button = NSButton(title: option.title, target: self, action: #selector(choose(_:)))
            button.bezelStyle = .rounded
            button.tag = index
            button.widthAnchor.constraint(equalToConstant: 320).isActive = true
            views.append(button)
        }
        view = Layout.host(Layout.stack(views, spacing: 8))
        refreshCurrent()
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        refreshCurrent()
    }

    private func refreshCurrent() {
        current.stringValue = L10n.format(.dnsCurrent, actions.currentDNS())
    }

    @objc private func choose(_ sender: NSButton) {
        guard options.indices.contains(sender.tag) else { return }
        actions.applyDNS(options[sender.tag].address)
        refreshCurrent()
    }
}

// MARK: - About

@MainActor
final class AboutViewController: NSViewController {
    override init(nibName: NSNib.Name?, bundle: Bundle?) {
        super.init(nibName: nil, bundle: nil)
        title = L10n.text(.tabAbout)
    }

    convenience init() { self.init(nibName: nil, bundle: nil) }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func loadView() {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
        let name = Layout.label("PingBar \(version)", size: 15, weight: .semibold)
        let text = Layout.label(L10n.text(.aboutText), size: 12, color: .secondaryLabelColor)
        view = Layout.host(Layout.stack([name, text], spacing: 8))
    }
}

// MARK: - Scrolling container

/// Hosts a tall form in a scroll view so the window never grows past the screen.
@MainActor
final class ScrollingViewController: NSViewController {
    private let content: NSViewController
    private let maxHeight: CGFloat

    init(content: NSViewController, maxHeight: CGFloat) {
        self.content = content
        self.maxHeight = maxHeight
        super.init(nibName: nil, bundle: nil)
        title = content.title
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func loadView() {
        addChild(content)
        let inner = content.view
        inner.layoutSubtreeIfNeeded()
        let size = inner.fittingSize
        let width = max(Layout.width, size.width)

        let document = FlippedView(frame: NSRect(x: 0, y: 0, width: width, height: size.height))
        inner.translatesAutoresizingMaskIntoConstraints = false
        document.addSubview(inner)
        NSLayoutConstraint.activate([
            inner.topAnchor.constraint(equalTo: document.topAnchor),
            inner.centerXAnchor.constraint(equalTo: document.centerXAnchor),
        ])

        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.documentView = document
        view = scroll
        preferredContentSize = NSSize(width: width, height: min(size.height, maxHeight))
    }
}

private final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

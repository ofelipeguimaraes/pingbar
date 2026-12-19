import Cocoa
import SwiftUI

/// What the Settings window needs from the app.
struct SettingsActions {
    var snapshot: () -> StatusSnapshot
    var appearanceChanged: () -> Void
    var languageChanged: () -> Void
    var networkSaved: () -> Void
    var dnsOptions: () -> [(title: String, address: String?)]
    var currentDNS: () -> String
    var readResolvers: () -> [String]
    var applyDNS: (String?) -> Void
    var quit: () -> Void
}

/// The Settings window: toolbar tabs, each one a SwiftUI pane sized to its content.
@MainActor
final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private let tabs = NSTabViewController()
    private let statusModel = StatusModel()
    private let actions: SettingsActions
    var onClose: (() -> Void)?

    init(actions: SettingsActions, selectTab index: Int = 0) {
        self.actions = actions
        statusModel.snapshot = actions.snapshot()
        let network = NetworkSettingsModel(onSaved: actions.networkSaved)
        let dns = DNSModel(options: actions.dnsOptions(), apply: actions.applyDNS,
                           readResolvers: actions.readResolvers)

        let items: [(AnyView, L10n.Key, String)] = [
            (AnyView(StatusView(model: statusModel, quit: actions.quit)), .tabStatus, "gauge.with.dots.needle.67percent"),
            (AnyView(AppearanceView(appearanceChanged: actions.appearanceChanged,
                                    languageChanged: actions.languageChanged)), .tabAppearance, "paintbrush"),
            (AnyView(NetworkView(model: network)), .tabNetwork, "network"),
            (AnyView(DNSView(model: dns, currentSummary: actions.currentDNS)), .tabDNS, "server.rack"),
            (AnyView(AboutView()), .tabAbout, "info.circle"),
        ]
        tabs.tabStyle = .toolbar
        tabs.transitionOptions = [.allowUserInteraction]
        for (view, key, symbol) in items {
            let host = NSHostingController(rootView: view)
            host.sizingOptions = [.preferredContentSize]
            host.title = L10n.text(key)   // NSTabViewController uses it as the window title
            let item = NSTabViewItem(viewController: host)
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

    func refreshStatus() {
        guard window?.isVisible == true else { return }
        statusModel.snapshot = actions.snapshot()
    }

    func windowWillClose(_ notification: Notification) { onClose?() }
}

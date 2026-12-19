import Cocoa
import Foundation
import Security

@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    private var pingManager: PingManager!
    private var settingsWindow: SettingsWindowController?
    private var settingsMenuItem: NSMenuItem?
    private var dnsRevertedForOutage = false
    private var customDNSBeforeCaptive: String?
    private var latestLatencyMs: Int?
    private var latestPingStatus: PingManager.PingStatus = .bad
    private var hasPingResult = false
    private let hoverLabel = HoverLabelController()
    private let hoverTracker = HoverTracker()
    private var isHovering = false

    nonisolated public override init() {
        super.init()
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        SettingsMigration.migrateFromOriginalIfNeeded()
        pingManager = PingManager()
        statusItem = NSStatusBar.system.statusItem(
            withLength: NSStatusItem.variableLength
        )
        setupStatusButton()
        renderIcon()
        buildMenu()
        configurePingCallbacks()
        pingManager.start()
        registerSleepWakeObservers()
        LaunchAgentManager.setLaunchAtLogin(
            enabled: UserDefaults.standard.bool(forKey: UserDefaultsKey.launchAtLogin)
        )
    }

    public func menuWillOpen(_ menu: NSMenu) {
        hoverLabel.hide()
    }

    // MARK: - Settings window

    @objc private func showSettings(_ sender: Any?) {
        openSettings(tab: settingsWindow?.selectedTab ?? 0)
    }

    private func openSettings(tab: Int) {
        if settingsWindow == nil {
            let controller = SettingsWindowController(actions: settingsActions(), selectTab: tab)
            controller.onClose = { [weak self] in self?.settingsWindow = nil }
            settingsWindow = controller
        }
        settingsWindow?.showWindow(nil)
        settingsWindow?.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func settingsActions() -> SettingsActions {
        SettingsActions(
            snapshot: { [unowned self] in self.statusSnapshot() },
            appearanceChanged: { [unowned self] in self.renderIcon() },
            languageChanged: { [unowned self] in self.languageDidChange() },
            networkSaved: { [unowned self] in
                self.pingManager.reloadSettingsFromDefaults()
                self.renderIcon()
                LaunchAgentManager.setLaunchAtLogin(
                    enabled: UserDefaults.standard.bool(forKey: UserDefaultsKey.launchAtLogin)
                )
            },
            dnsOptions: { [unowned self] in self.dnsOptions() },
            currentDNS: { [unowned self] in
                self.currentDNSSummary(from: NetworkUtilities.currentDNSResolvers())
            },
            applyDNS: { [unowned self] address in self.applyDNS(address) },
            quit: { NSApplication.shared.terminate(nil) }
        )
    }

    /// Rebuilds every localized piece of UI after the language setting changes.
    private func languageDidChange() {
        settingsMenuItem?.title = L10n.text(.menuSettings)
        renderIcon()
        guard let window = settingsWindow else { return }
        let tab = window.selectedTab
        let frame = window.window?.frame
        window.onClose = nil
        window.close()
        settingsWindow = nil
        openSettings(tab: tab)
        if let frame { settingsWindow?.window?.setFrameTopLeftPoint(NSPoint(x: frame.minX, y: frame.maxY)) }
    }

    @objc private func systemWillSleep(_ notification: Notification) {
        pingManager.stop()
    }

    @objc private func systemDidWake(_ notification: Notification) {
        pingManager.start()
    }

    // MARK: - DNS

    private func applyDNS(_ address: String?) {
        guard let iface = NetworkUtilities.defaultInterface(),
              let service = NetworkUtilities.networkServiceName(for: iface)
        else { return }
        let dnsArg = address ?? "Empty"
        if dnsArg != "Empty" {
            UserDefaults.standard.set(dnsArg, forKey: UserDefaultsKey.lastCustomDNS)
        } else {
            UserDefaults.standard.removeObject(forKey: UserDefaultsKey.lastCustomDNS)
        }
        let status = DNSManager.setDNS(service: service, dnsArg: dnsArg)
        if !status.success {
            let alert = NSAlert()
            alert.messageText = L10n.text(.dnsFailed)
            alert.informativeText = status.message
            alert.runModal()
        }
    }

    func dnsOptions() -> [(title: String, address: String?)] {
        var options: [(title: String, address: String?)] = [
            ("Cloudflare (1.1.1.1)", "1.1.1.1"),
            ("Google (8.8.8.8)", "8.8.8.8"),
            ("Quad9 (9.9.9.9)", "9.9.9.9"),
            ("114DNS (114.114.114.114)", "114.114.114.114"),
        ]
        if let custom = DNSManager.getCustomDNSIP() {
            options.append(("\(DNSManager.displayName(for: custom)) (\(custom))", custom))
        }
        options.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        options.insert(("dnscrypt-proxy (127.0.0.1)", "127.0.0.1"), at: 0)
        options.insert((L10n.text(.dnsSystemDefault), nil), at: 0)
        return options
    }

    // MARK: - Icon and hover label

    private func setupStatusButton() {
        guard let button = statusItem?.button else { return }
        button.imagePosition = .imageOnly
        button.toolTip = nil
        hoverTracker.onEnter = { [weak self] in
            MainActor.assumeIsolated { self?.mouseEnteredIcon() }
        }
        hoverTracker.onExit = { [weak self] in
            MainActor.assumeIsolated { self?.mouseExitedIcon() }
        }
        button.addTrackingArea(NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: hoverTracker,
            userInfo: nil
        ))
    }

    private func mouseEnteredIcon() {
        guard let button = statusItem?.button else { return }
        isHovering = true
        hoverLabel.scheduleShow(hoverStatus(), under: button)
    }

    private func mouseExitedIcon() {
        isHovering = false
        hoverLabel.hide()
    }

    private func renderIcon() {
        guard let button = statusItem?.button else { return }
        button.attributedTitle = NSAttributedString(string: "")
        switch IconStyle.current {
        case .classic:
            button.image = StatusIconRenderer.render(
                latencyMs: latestLatencyMs,
                lossLevel: pingManager.lossTracker.level,
                pingStatus: latestPingStatus,
                hasEnoughLossSamples: pingManager.lossTracker.hasEnoughSamples
            )
        case .dial:
            button.image = DialIconRenderer.render(
                .init(
                    latencyMs: latestLatencyMs,
                    pingStatus: hasPingResult ? latestPingStatus : .good,
                    lossLevel: pingManager.lossTracker.level,
                    hasEnoughLossSamples: pingManager.lossTracker.hasEnoughSamples
                ),
                colors: DialColors.current
            )
        }
        button.setAccessibilityLabel(hoverStatus().text)
        if hoverLabel.isVisible { hoverLabel.update(hoverStatus()) }
    }

    private func hoverStatus() -> HoverStatus {
        let offlineSeconds = pingManager.offlineSince.map { Int(Date().timeIntervalSince($0)) } ?? 0
        return HoverStatus.make(.init(
            latencyMs: latestLatencyMs,
            pingStatus: hasPingResult ? latestPingStatus : nil,
            lossPercent: pingManager.lossTracker.lossPercent,
            hasEnoughLossSamples: pingManager.lossTracker.hasEnoughSamples,
            offlineSeconds: offlineSeconds
        ))
    }

    // MARK: - Status tab text

    private func statusSnapshot() -> StatusSnapshot {
        let pings = pingManager.recentPings
        let tracker = pingManager.lossTracker
        let interfaces: [String]? = shouldShowNetworkInterfaces()
            ? NetworkUtilities.localInterfaceAddresses().map { "\($0.0): \($0.1)" }
            : nil
        return StatusSnapshot(
            headline: hoverStatus(),
            trend: graphTitle(for: pings),
            stats: statsTitle(for: pings),
            loss: packetLossTitle(
                lossPercent: tracker.lossPercent,
                active: pingManager.packetLossMode == .active,
                sampleCount: tracker.sampleCount,
                windowSize: pingManager.packetLossWindowSize,
                hasEnoughSamples: tracker.hasEnoughSamples
            ),
            interfaces: interfaces.map { $0.isEmpty ? [L10n.text(.statusNoInterfaces)] : $0 },
            dns: currentDNSSummary(from: NetworkUtilities.currentDNSResolvers())
        )
    }

    func shouldShowNetworkInterfaces() -> Bool {
        return UserDefaults.standard.showNetworkInterfaces
    }

    func currentDNSSummary(from resolvers: [String], language: AppLanguage = AppLanguage.resolved()) -> String {
        guard !resolvers.isEmpty else {
            return L10n.text(.statusUnavailable, language: language)
        }
        let names = resolvers.map(DNSManager.displayName(for:))
        let maxShown = 2
        if names.count > maxShown {
            let shown = names.prefix(maxShown).joined(separator: ", ")
            return "\(shown) " + L10n.format(.statusMore, names.count - maxShown, language: language)
        }
        return names.joined(separator: ", ")
    }

    func graphTitle(for pings: [Int], language: AppLanguage = AppLanguage.resolved()) -> String {
        guard !pings.isEmpty else { return "" }
        let spark = SparklineRenderer.renderSparkline(pings: pings)
        return "\(L10n.text(.statusTrend, language: language))  \(spark)"
    }

    func statsTitle(for pings: [Int], language: AppLanguage = AppLanguage.resolved()) -> String {
        guard !pings.isEmpty else { return "" }
        let avg = pings.reduce(0, +) / pings.count
        let sorted = pings.sorted()
        let minPing = sorted.first ?? 0
        let maxPing = sorted.last ?? 0
        let median: Int
        if sorted.count.isMultiple(of: 2) {
            let upperMiddle = sorted.count / 2
            median = (sorted[upperMiddle - 1] + sorted[upperMiddle]) / 2
        } else {
            median = sorted[sorted.count / 2]
        }
        return L10n.format(.statusStats, avg, median, minPing, maxPing, language: language)
    }

    func packetLossTitle(
        lossPercent: Double,
        active: Bool,
        sampleCount: Int,
        windowSize: Int,
        hasEnoughSamples: Bool,
        language: AppLanguage = AppLanguage.resolved()
    ) -> String {
        guard hasEnoughSamples || sampleCount > 0 else { return "" }
        let mode = L10n.text(active ? .statusModeActive : .statusModePassive, language: language)
        if hasEnoughSamples {
            return L10n.format(
                .statusLoss, L10n.percent(lossPercent, language: language), mode, sampleCount, windowSize,
                language: language
            )
        }
        return L10n.format(.statusLossCollecting, mode, sampleCount, windowSize, language: language)
    }
}

extension AppDelegate {
    private func buildMenu() {
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false

        let settingsItem = NSMenuItem(
            title: L10n.text(.menuSettings),
            action: #selector(showSettings),
            keyEquivalent: ","
        )
        settingsItem.target = self
        settingsItem.image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: nil)
        menu.addItem(settingsItem)

        statusItem?.menu = menu
        settingsMenuItem = settingsItem
    }

    private func configurePingCallbacks() {
        pingManager.onPingResult = { [weak self] result in
            guard let self else { return }
            self.hasPingResult = true
            self.latestPingStatus = result.status
            self.latestLatencyMs = result.latencyMs
            self.handleDNSRevert(for: result.status)
            self.renderIcon()
            self.settingsWindow?.refreshStatus()
        }
        pingManager.onPacketLossUpdated = { [weak self] in
            guard let self else { return }
            self.renderIcon()
            self.settingsWindow?.refreshStatus()
        }
    }

    private func handleDNSRevert(for status: PingManager.PingStatus) {
        let revertDNS = UserDefaults.standard.bool(
            forKey: UserDefaultsKey.revertDNSOnCaptivePortal
        )
        let restoreDNS = UserDefaults.standard.bool(
            forKey: UserDefaultsKey.restoreCustomDNSAfterCaptive
        )
        switch status {
        case .good, .warning:
            guard dnsRevertedForOutage,
                  restoreDNS,
                  let custom = customDNSBeforeCaptive,
                  custom != "Empty"
            else {
                dnsRevertedForOutage = false
                return
            }
            guard let iface = NetworkUtilities.defaultInterface(),
                  let service = NetworkUtilities.networkServiceName(
                      for: iface
                  )
            else { return }
            _ = DNSManager.setDNS(service: service, dnsArg: custom)
            dnsRevertedForOutage = false
            customDNSBeforeCaptive = nil
        case .bad:
            guard revertDNS, !dnsRevertedForOutage else { return }
            guard let iface = NetworkUtilities.defaultInterface(),
                  let service = NetworkUtilities.networkServiceName(
                      for: iface
                  )
            else { return }
            let lastCustom = UserDefaults.standard.string(
                forKey: UserDefaultsKey.lastCustomDNS
            )
            customDNSBeforeCaptive = (lastCustom != "Empty")
                ? lastCustom : nil
            _ = DNSManager.setDNS(service: service, dnsArg: "Empty")
            dnsRevertedForOutage = true
        case .captivePortal:
            break
        }
    }

    private func registerSleepWakeObservers() {
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(
            self,
            selector: #selector(systemWillSleep),
            name: NSWorkspace.willSleepNotification,
            object: nil
        )
        center.addObserver(
            self,
            selector: #selector(systemDidWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
    }
}

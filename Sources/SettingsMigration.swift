import Foundation

/// Copies settings from the original PingBar the first time this fork runs,
/// since the fork uses its own bundle identifier (and so its own defaults domain).
enum SettingsMigration {
    static let originalDomain = "com.example.PingBar"

    static let keys = [
        UserDefaultsKey.pingHost, UserDefaultsKey.pingInterval, UserDefaultsKey.highPingThreshold,
        UserDefaultsKey.customDNSServer, UserDefaultsKey.revertDNSOnCaptivePortal,
        UserDefaultsKey.restoreCustomDNSAfterCaptive, UserDefaultsKey.launchAtLogin,
        UserDefaultsKey.showNetworkInterfaces, UserDefaultsKey.lastCustomDNS,
        UserDefaultsKey.packetLossMode, UserDefaultsKey.packetLossWindowSize,
        UserDefaultsKey.packetLossWarningThreshold, UserDefaultsKey.packetLossBadThreshold,
        UserDefaultsKey.packetLossProbeInterval, UserDefaultsKey.packetLossBurstSize,
    ]

    @discardableResult
    static func migrateFromOriginalIfNeeded(
        target: UserDefaults = .standard,
        source: UserDefaults? = nil,
        bundleIdentifier: String? = Bundle.main.bundleIdentifier
    ) -> Int {
        guard bundleIdentifier != originalDomain,
              !target.bool(forKey: UserDefaultsKey.migratedFromOriginal),
              let source = source ?? UserDefaults(suiteName: originalDomain)
        else { return 0 }
        var copied = 0
        for key in keys where target.object(forKey: key) == nil {
            if let value = source.object(forKey: key) {
                target.set(value, forKey: key)
                copied += 1
            }
        }
        target.set(true, forKey: UserDefaultsKey.migratedFromOriginal)
        return copied
    }
}

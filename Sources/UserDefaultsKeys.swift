import Foundation

enum UserDefaultsKey {
    // Existing keys
    static let pingHost = "PingHost"
    static let pingTargets = "PingTargets"
    static let pingInterval = "PingInterval"
    static let highPingThreshold = "HighPingThreshold"
    static let customDNSServer = "CustomDNSServer"
    static let revertDNSOnCaptivePortal = "RevertDNSOnCaptivePortal"
    static let restoreCustomDNSAfterCaptive = "RestoreCustomDNSAfterCaptive"
    static let launchAtLogin = "LaunchAtLogin"
    static let showNetworkInterfaces = "ShowNetworkInterfaces"
    static let lastCustomDNS = "LastCustomDNS"

    // Packet loss keys
    static let packetLossMode = "PacketLossMode"
    static let packetLossWindowSize = "PacketLossWindowSize"
    static let packetLossWarningThreshold = "PacketLossWarningThreshold"
    static let packetLossBadThreshold = "PacketLossBadThreshold"
    static let packetLossProbeInterval = "PacketLossProbeInterval"
    static let packetLossBurstSize = "PacketLossBurstSize"

    // Fork: appearance and language
    static let iconStyle = "IconStyle"
    static let dialColors = "DialColors"
    static let appLanguage = "AppLanguage"
    static let migratedFromOriginal = "MigratedFromOriginalPingBar"
}

extension UserDefaults {
    var showNetworkInterfaces: Bool {
        if object(forKey: UserDefaultsKey.showNetworkInterfaces) == nil {
            return true
        }
        return bool(forKey: UserDefaultsKey.showNetworkInterfaces)
    }
}

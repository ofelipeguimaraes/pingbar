import Combine
import Foundation

/// Average, median, lowest and highest of the recent latencies.
struct PingStats: Equatable {
    let average: Int
    let median: Int
    let min: Int
    let max: Int

    init(average: Int, median: Int, min: Int, max: Int) {
        self.average = average
        self.median = median
        self.min = min
        self.max = max
    }

    init?(_ pings: [Int]) {
        guard !pings.isEmpty else { return nil }
        let sorted = pings.sorted()
        average = pings.reduce(0, +) / pings.count
        min = sorted.first ?? 0
        max = sorted.last ?? 0
        if sorted.count.isMultiple(of: 2) {
            let upper = sorted.count / 2
            median = (sorted[upper - 1] + sorted[upper]) / 2
        } else {
            median = sorted[sorted.count / 2]
        }
    }
}

/// Live data for the Status tab.
struct StatusSnapshot {
    var headline: HoverStatus
    var icon: DialIconRenderer.Input
    var pings: [Int?]
    var webHistory: [Int?]
    var destinations: [PingManager.Destination]
    var webTargets: [WebTarget]
    var web: WebRound
    var lossPercent: Double
    var lossSamples: Int
    var lostPackets: Int
    var interfaces: [(name: String, address: String)]?   // nil when hidden in settings
    var dnsServers: String

    static let empty = StatusSnapshot(
        headline: HoverStatus(title: "", detail: nil, dotColor: .systemGray),
        icon: .init(latencyMs: nil, pingStatus: .good, lossLevel: .good, hasEnoughLossSamples: false),
        pings: [], webHistory: [], destinations: [], webTargets: [], web: WebRound(),
        lossPercent: 0, lossSamples: 0, lostPackets: 0, interfaces: nil, dnsServers: ""
    )
}

@MainActor
final class StatusModel: ObservableObject {
    @Published var snapshot: StatusSnapshot = .empty
}

/// Ping and packet loss settings as edited in the Network tab.
struct NetworkSettings: Equatable {
    var interval: Double
    var host: String
    var pingTargets: String
    var highPing: Int
    var activeLoss: Bool
    var probeInterval: Double
    var burstSize: Int
    var windowSize: Int
    var warnThreshold: Double
    var badThreshold: Double

    enum Problem: Equatable {
        case host, targets, thresholds
    }

    static func load(from defaults: UserDefaults = .standard) -> NetworkSettings {
        func double(_ key: String, _ fallback: Double) -> Double {
            let value = defaults.double(forKey: key)
            return value > 0 ? value : fallback
        }
        func int(_ key: String, _ fallback: Int) -> Int {
            let value = defaults.integer(forKey: key)
            return value > 0 ? value : fallback
        }
        return NetworkSettings(
            interval: double(UserDefaultsKey.pingInterval, 5),
            host: defaults.string(forKey: UserDefaultsKey.pingHost) ?? "https://www.google.com",
            pingTargets: defaults.string(forKey: UserDefaultsKey.pingTargets) ?? "",
            highPing: int(UserDefaultsKey.highPingThreshold, 200),
            activeLoss: defaults.string(forKey: UserDefaultsKey.packetLossMode) == PingManager.PacketLossMode.active.rawValue,
            probeInterval: double(UserDefaultsKey.packetLossProbeInterval, 30),
            burstSize: int(UserDefaultsKey.packetLossBurstSize, 5),
            windowSize: int(UserDefaultsKey.packetLossWindowSize, 50),
            warnThreshold: double(UserDefaultsKey.packetLossWarningThreshold, 3),
            badThreshold: double(UserDefaultsKey.packetLossBadThreshold, 10)
        )
    }

    /// "www.google.com" for "https://www.google.com".
    var hostName: String { URL(string: host)?.host ?? host }

    var problems: [Problem] {
        var found: [Problem] = []
        let trimmed = host.trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = URL(string: trimmed), let scheme = url.scheme, ["http", "https"].contains(scheme),
           url.host != nil {
        } else {
            found.append(.host)
        }
        if !pingTargets.trimmingCharacters(in: .whitespaces).isEmpty, ProbeTarget.custom(pingTargets) == nil {
            found.append(.targets)
        }
        if badThreshold <= warnThreshold { found.append(.thresholds) }
        return found
    }

    /// Writes the settings, clamped to the ranges PingManager accepts. Returns false when invalid.
    @discardableResult
    func save(to defaults: UserDefaults = .standard) -> Bool {
        guard problems.isEmpty else { return false }
        defaults.set(max(1, interval), forKey: UserDefaultsKey.pingInterval)
        defaults.set(host.trimmingCharacters(in: .whitespacesAndNewlines), forKey: UserDefaultsKey.pingHost)
        defaults.set(pingTargets.trimmingCharacters(in: .whitespaces), forKey: UserDefaultsKey.pingTargets)
        defaults.set(max(1, highPing), forKey: UserDefaultsKey.highPingThreshold)
        defaults.set(
            (activeLoss ? PingManager.PacketLossMode.active : .passive).rawValue,
            forKey: UserDefaultsKey.packetLossMode
        )
        defaults.set(max(1, probeInterval), forKey: UserDefaultsKey.packetLossProbeInterval)
        defaults.set(Swift.max(1, Swift.min(burstSize, 100)), forKey: UserDefaultsKey.packetLossBurstSize)
        defaults.set(Swift.max(10, Swift.min(windowSize, 500)), forKey: UserDefaultsKey.packetLossWindowSize)
        defaults.set(max(0.1, warnThreshold), forKey: UserDefaultsKey.packetLossWarningThreshold)
        defaults.set(badThreshold, forKey: UserDefaultsKey.packetLossBadThreshold)
        return true
    }
}

/// Saves the Network tab automatically, shortly after the last edit.
@MainActor
final class NetworkSettingsModel: ObservableObject {
    @Published var values: NetworkSettings
    @Published private(set) var problems: [NetworkSettings.Problem] = []
    private var cancellable: AnyCancellable?

    init(defaults: UserDefaults = .standard, onSaved: @escaping () -> Void) {
        values = NetworkSettings.load(from: defaults)
        cancellable = $values
            .dropFirst()
            .removeDuplicates()
            .debounce(for: .milliseconds(600), scheduler: RunLoop.main)
            .sink { [weak self] values in
                guard let self else { return }
                self.problems = values.problems
                if values.save(to: defaults) { onSaved() }
            }
    }
}

/// Validates the custom DNS field: an IPv4 address, optionally followed by a name.
enum CustomDNSValidator {
    static func isValid(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return true }
        let address = trimmed.components(separatedBy: " ")[0]
        let parts = address.components(separatedBy: ".")
        guard parts.count == 4 else { return false }
        return parts.allSatisfy { Int($0).map { (0...255).contains($0) } ?? false }
    }
}

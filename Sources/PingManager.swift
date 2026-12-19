import Foundation
import Network

@MainActor
final class PingManager {
    enum PingStatus {
        case good, warning, limited, reachableWithoutPing, bad, captivePortal
    }

    enum PacketLossMode: String {
        case passive, active
    }

    struct PingResult {
        let status: PingStatus
        let latencyMs: Int?
        let typicalMs: Int?
    }

    struct Destination {
        let target: ProbeTarget
        let history: [Int?]
        var latestMs: Int? { history.last ?? nil }
        let sent: Int
        let lost: Int
        let jitterMs: Int?
    }

    private struct Round {
        let time: ContinuousClock.Instant
        let latency: [ProbeTarget.ID: Double]
    }

    private struct LossSample {
        let targetID: ProbeTarget.ID
        let replied: Bool
    }

    private var timer: Timer?
    private var activeTimer: Timer?
    private var webTimer: Timer?
    private var pathMonitor: NWPathMonitor?
    private var path: NWPath?
    private var pingTask: Task<Void, Never>?
    private var burstTask: Task<Void, Never>?
    private var webTask: Task<Void, Never>?
    private var generation = 0
    private var interval = 5.0
    private var activeInterval = 30.0
    private var burstSize = 5
    private var highPingThresholdValue = 200
    private var customTargets: [ProbeTarget]?
    private var configuredWebsite = URL(string: "https://www.google.com")!
    private var rounds: [Round] = []
    private var lossSamples: [LossSample] = []
    private var consecutiveMisses = 0
    private var latestStatus: PingStatus?
    private var webIssue: WebIssue?
    private var consecutiveWebIssues = 0

    enum WebIssue: Equatable {
        case slow, unavailable
    }

    var onPingResult: ((PingResult) -> Void)?
    var onReset: (() -> Void)?
    var onDetailsUpdated: (() -> Void)?

    private(set) var offlineSince: Date?
    private(set) var packetLossMode: PacketLossMode = .passive
    private(set) var packetLossWindowSize = 50
    let lossTracker = LossTracker()
    private(set) var pingHistory: [Int?] = []
    private(set) var webHistory: [Int?] = []
    private(set) var web = WebRound()
    private(set) var confirmedWebIssue: WebIssue?

    var highPingThreshold: Int {
        get { highPingThresholdValue }
        set {
            highPingThresholdValue = max(1, newValue)
            UserDefaults.standard.set(highPingThresholdValue, forKey: UserDefaultsKey.highPingThreshold)
        }
    }

    var currentHost: String { configuredWebsite.host ?? configuredWebsite.absoluteString }
    var currentWebsite: WebTarget { WebTarget(name: currentHost, url: configuredWebsite) }
    var recentPings: [Int] { pingHistory.compactMap { $0 } }
    var lossCount: Int { lossSamples.filter { !$0.replied }.count }

    var destinations: [Destination] {
        targets.map { target in
            let samples = lossSamples.filter { $0.targetID == target.id }
            let values = recentRounds.map { $0.latency[target.id] }
            let deltas = zip(values, values.dropFirst()).compactMap { previous, current -> Double? in
                guard let previous, let current else { return nil }
                return abs(current - previous)
            }
            let jitter = deltas.count >= 4 ? Self.median(deltas) : nil
            return Destination(target: target, history: rounds.map { milliseconds($0.latency[target.id]) },
                               sent: samples.count, lost: samples.filter { !$0.replied }.count,
                               jitterMs: milliseconds(jitter))
        }
    }

    var hasBroadInstability: Bool {
        let targets = destinations
        let elevatedJitter = targets.filter { ($0.jitterMs ?? 0) >= 40 }.count
        let repeatedLoss = targets.filter {
            $0.sent >= 10 && $0.lost >= 2 && Double($0.lost) / Double($0.sent) >= 0.05
        }.count
        return elevatedJitter >= 2 || repeatedLoss >= 2
    }

    private var recentRounds: [Round] {
        let time = ContinuousClock.now
        return rounds.filter { $0.time.duration(to: time) <= .seconds(max(30, interval * 3)) }
    }

    private var targets: [ProbeTarget] {
        if let customTargets { return customTargets }
        if let path, !path.supportsIPv4, path.supportsIPv6 { return ProbeTarget.ipv6 }
        return ProbeTarget.ipv4
    }

    init() {
        reloadSettingsFromDefaults(restartIfRunning: false)
    }

    func updateSettings(host: String, interval: TimeInterval) {
        UserDefaults.standard.set(host, forKey: UserDefaultsKey.pingHost)
        UserDefaults.standard.set(interval, forKey: UserDefaultsKey.pingInterval)
        reloadSettingsFromDefaults()
    }

    func reloadSettingsFromDefaults(restartIfRunning: Bool = true) {
        let settings = NetworkSettings.load()
        if let url = URL(string: settings.host), ["http", "https"].contains(url.scheme), url.host != nil {
            configuredWebsite = url
        }
        customTargets = ProbeTarget.custom(settings.pingTargets)
        interval = max(1, settings.interval)
        highPingThresholdValue = max(1, settings.highPing)
        let previousMode = packetLossMode
        packetLossMode = settings.activeLoss ? .active : .passive
        activeInterval = max(1, settings.probeInterval)
        burstSize = min(100, max(1, settings.burstSize))
        packetLossWindowSize = min(500, max(10, settings.windowSize))
        lossTracker.updateConfiguration(.init(windowSize: packetLossWindowSize,
                                              warningThreshold: settings.warnThreshold,
                                              badThreshold: settings.badThreshold))
        if previousMode != packetLossMode {
            lossTracker.reset()
            lossSamples.removeAll()
            onDetailsUpdated?()
        }
        if restartIfRunning, pathMonitor != nil { start() }
    }

    func start() {
        stop()
        reset()
        let monitor = NWPathMonitor()
        pathMonitor = monitor
        monitor.pathUpdateHandler = { [weak self, weak monitor] path in
            Task { @MainActor in
                guard let self, let monitor, self.pathMonitor === monitor, self.path != path else { return }
                self.reset()
                self.path = path
                self.ping()
                self.measureWeb()
                if self.packetLossMode == .active { self.runActiveBurst() }
            }
        }
        monitor.start(queue: DispatchQueue.global(qos: .utility))
        timer = schedule(interval) { $0.ping() }
        webTimer = schedule(30) { $0.measureWeb() }
        if packetLossMode == .active { activeTimer = schedule(activeInterval) { $0.runActiveBurst() } }
    }

    func stop() {
        timer?.invalidate()
        activeTimer?.invalidate()
        webTimer?.invalidate()
        pathMonitor?.cancel()
        pathMonitor = nil
        path = nil
        cancelProbes()
    }

    private func schedule(_ interval: TimeInterval, action: @escaping @MainActor (PingManager) -> Void) -> Timer {
        Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.pathMonitor != nil else { return }
                action(self)
            }
        }
    }

    private func cancelProbes() {
        generation += 1
        pingTask?.cancel()
        burstTask?.cancel()
        webTask?.cancel()
        pingTask = nil
        burstTask = nil
        webTask = nil
    }

    private func reset() {
        cancelProbes()
        rounds.removeAll()
        lossSamples.removeAll()
        pingHistory.removeAll()
        webHistory.removeAll()
        lossTracker.reset()
        offlineSince = nil
        latestStatus = nil
        consecutiveMisses = 0
        web = WebRound()
        webIssue = nil
        consecutiveWebIssues = 0
        confirmedWebIssue = nil
        onReset?()
    }

    private func ping() {
        guard path != nil, pingTask == nil else { return }
        if path?.status == .unsatisfied {
            if offlineSince == nil { offlineSince = Date() }
            latestStatus = .bad
            appendPing(nil)
            onPingResult?(PingResult(status: .bad, latencyMs: nil, typicalMs: nil))
            return
        }
        let generation = self.generation
        let targets = self.targets
        pingTask = Task { [weak self] in
            let reports = await Self.echoes(targets, count: 1)
            guard let self, !Task.isCancelled, self.generation == generation else { return }
            let latency = reports.compactMapValues(\.latency)
            let time = ContinuousClock.now
            rounds.append(Round(time: time, latency: latency))
            if rounds.count > 120 { rounds.removeFirst() }

            let value = Self.quorum(Array(latency.values))
            appendPing(milliseconds(value))

            var status: PingStatus
            if latency.isEmpty {
                consecutiveMisses += 1
                if consecutiveMisses >= 2 {
                    let check = await WebProbe.round(samples: 1)
                    guard !Task.isCancelled, self.generation == generation else { return }
                    if check.hasResponse {
                        status = .reachableWithoutPing
                    } else {
                        status = await WebProbe.captivePortal() ? .captivePortal : .bad
                        guard !Task.isCancelled, self.generation == generation else { return }
                    }
                } else {
                    status = .limited
                }
            } else {
                consecutiveMisses = 0
                status = value == nil ? .limited : .good
            }

            if status == .bad {
                if offlineSince == nil { offlineSince = Date() }
            } else {
                offlineSince = nil
            }

            if status == .captivePortal, latestStatus != .captivePortal {
                lossTracker.reset()
                lossSamples.removeAll()
            }
            latestStatus = status
            if packetLossMode == .passive, status != .captivePortal { recordLoss(reports, targets: targets) }

            let recent = recentRounds
            let typical = targets.compactMap { target -> Double? in
                let observations = recent.compactMap { $0.latency[target.id] }
                return observations.count >= 3 ? Self.median(observations) : nil
            }
            let typicalMs = milliseconds(Self.quorum(typical))
            if status == .good, let typicalMs, typicalMs >= highPingThreshold { status = .warning }
            pingTask = nil
            onPingResult?(PingResult(status: status, latencyMs: milliseconds(value), typicalMs: typicalMs))
        }
    }

    private func runActiveBurst() {
        guard path?.status == .satisfied, burstTask == nil, latestStatus != .captivePortal else { return }
        let generation = self.generation
        let targets = self.targets
        let count = burstSize
        burstTask = Task { [weak self] in
            let reports = await Self.echoes(targets, count: count)
            guard let self, !Task.isCancelled, self.generation == generation else { return }
            burstTask = nil
            guard latestStatus != .captivePortal else { return }
            recordLoss(reports, targets: targets)
            onDetailsUpdated?()
        }
    }

    private static func echoes(_ targets: [ProbeTarget], count: Int) async -> [String: EchoResult] {
        await withTaskGroup(of: (String, EchoResult).self) { group in
            for target in targets { group.addTask { (target.id, await EchoProbe.run(target, count: count)) } }
            var reports: [String: EchoResult] = [:]
            for await (id, report) in group { reports[id] = report }
            return reports
        }
    }

    private func recordLoss(_ reports: [String: EchoResult], targets: [ProbeTarget]) {
        let rounds = reports.values.map(\.sent).max() ?? 0
        for index in 0..<rounds {
            for target in targets {
                guard let report = reports[target.id], index < report.sent else { continue }
                let success = report.replies.contains(index)
                lossSamples.append(LossSample(targetID: target.id, replied: success))
                lossTracker.record(success: success)
            }
        }
        if lossSamples.count > packetLossWindowSize { lossSamples.removeFirst(lossSamples.count - packetLossWindowSize) }
    }

    private func measureWeb() {
        guard path?.status == .satisfied, webTask == nil else { return }
        let generation = self.generation
        let webTargets = self.webTargets
        webTask = Task { [weak self] in
            let round = await WebProbe.round(targets: webTargets)
            guard let self, !Task.isCancelled, self.generation == generation else { return }
            web = round
            webHistory.append(milliseconds(round.referenceMilliseconds))
            if webHistory.count > 120 { webHistory.removeFirst() }

            let issue: WebIssue?
            if round.grade == .slow {
                issue = .slow
            } else {
                issue = round.hasResponse ? nil : .unavailable
            }
            consecutiveWebIssues = issue == webIssue ? consecutiveWebIssues + 1 : 1
            webIssue = issue
            confirmedWebIssue = consecutiveWebIssues >= 2 ? issue : nil
            webTask = nil
            onDetailsUpdated?()
        }
    }

    var webTargets: [WebTarget] {
        let references = WebTarget.references
        return references.contains { $0.id == currentWebsite.id } ? references : references + [currentWebsite]
    }

    private func appendPing(_ milliseconds: Int?) {
        pingHistory.append(milliseconds)
        if pingHistory.count > 120 { pingHistory.removeFirst() }
    }

    private func milliseconds(_ value: Double?) -> Int? { value.map { Int($0.rounded()) } }

    private static func quorum(_ values: [Double]) -> Double? {
        let sorted = values.sorted()
        return sorted.count >= 2 ? sorted[sorted.count - 2] : nil
    }

    private static func median(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let middle = sorted.count / 2
        if sorted.count.isMultiple(of: 2) { return (sorted[middle - 1] + sorted[middle]) / 2 }
        return sorted[middle]
    }
}

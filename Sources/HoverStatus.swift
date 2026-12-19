import Cocoa

/// The menu bar summary uses the recent connection grade and observed packet loss.
struct HoverStatus: Equatable {
    let title: String
    let detail: String?
    let dotColor: NSColor

    var text: String { [title, detail].compactMap { $0 }.joined(separator: " · ") }

    struct Input {
        var latencyMs: Int?
        var pingStatus: PingManager.PingStatus?
        var lossPercent: Double
        var lossSampleCount: Int
        var offlineSeconds: Int
        var highLatencyThreshold: Int = 200
        var broadInstability = false
        var webIssue: PingManager.WebIssue?
        var webMilliseconds: Int?
    }

    static func make(_ input: Input, language: AppLanguage = AppLanguage.resolved()) -> HoverStatus {
        func t(_ key: L10n.Key) -> String { L10n.text(key, language: language) }

        let loss: String?
        if input.lossSampleCount == 0 {
            loss = nil
        } else if input.lossPercent == 0 {
            loss = t(.hoverNoLoss)
        } else {
            loss = L10n.format(.hoverLosing, L10n.percent(input.lossPercent, language: language), language: language)
        }

        switch input.pingStatus {
        case nil:
            return HoverStatus(title: t(.hoverChecking), detail: nil, dotColor: .systemGray)
        case .captivePortal:
            return HoverStatus(title: t(.hoverCaptive), detail: t(.hoverCaptiveDetail), dotColor: .systemPurple)
        case .bad:
            return HoverStatus(
                title: t(.hoverOffline),
                detail: L10n.format(.hoverOfflineDetail, max(0, input.offlineSeconds), language: language),
                dotColor: .systemGray
            )
        case .limited:
            return HoverStatus(title: t(.hoverUnstable), detail: loss, dotColor: .systemOrange)
        case .reachableWithoutPing:
            return HoverStatus(title: t(.hoverPingUnavailable), detail: t(.hoverWebReachable), dotColor: .systemGray)
        case .good, .warning:
            guard let ms = input.latencyMs else {
                return HoverStatus(title: t(.hoverChecking), detail: loss, dotColor: .systemGray)
            }
            if ms >= input.highLatencyThreshold {
                let severeLatency = Double(ms) >= max(350, Double(input.highLatencyThreshold) * 1.75)
                let corroborated = input.broadInstability || input.webIssue != nil
                let severe = severeLatency && corroborated
                return HoverStatus(
                    title: "\(t(severe ? .hoverVerySlow : .hoverSlow)) · \(ms) ms",
                    detail: loss,
                    dotColor: severe ? .systemRed : .systemOrange
                )
            }
            if input.broadInstability {
                return HoverStatus(title: "\(t(.hoverUnstable)) · \(ms) ms", detail: loss, dotColor: .systemOrange)
            }
            if input.webIssue == .slow, let webMs = input.webMilliseconds {
                return HoverStatus(title: "\(t(.hoverSlowWeb)) · \(webMs) ms", detail: loss, dotColor: .systemOrange)
            }
            if input.webIssue == .unavailable {
                return HoverStatus(title: t(.hoverWebUnavailable), detail: loss, dotColor: .systemOrange)
            }
            let speed: L10n.Key = ms < 50 ? .hoverFast : .hoverGood
            return HoverStatus(title: "\(t(speed)) · \(ms) ms", detail: loss, dotColor: .systemGreen)
        }
    }
}

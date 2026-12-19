import Cocoa

/// What the hover label says: a short title line, an optional detail line, and the dot color.
/// Every sentence states something measured, never a guess.
struct HoverStatus: Equatable {
    let title: String
    let detail: String?
    let dotColor: NSColor

    /// Both lines in one string, for accessibility and the Status tab.
    var text: String { [title, detail].compactMap { $0 }.joined(separator: " · ") }

    struct Input {
        var latencyMs: Int?
        var pingStatus: PingManager.PingStatus?   // nil before the first result
        var lossPercent: Double
        var lossSampleCount: Int
        var offlineSeconds: Int
    }

    static func make(_ input: Input, language: AppLanguage = AppLanguage.resolved()) -> HoverStatus {
        func t(_ key: L10n.Key) -> String { L10n.text(key, language: language) }

        guard let status = input.pingStatus else {
            return HoverStatus(title: t(.hoverChecking), detail: nil, dotColor: .systemGray)
        }
        switch status {
        case .captivePortal:
            return HoverStatus(title: t(.hoverCaptive), detail: t(.hoverCaptiveDetail), dotColor: .systemPurple)
        case .bad:
            return HoverStatus(
                title: t(.hoverOffline),
                detail: L10n.format(.hoverOfflineDetail, max(0, input.offlineSeconds), language: language),
                dotColor: .systemGray
            )
        case .good, .warning:
            let ms = input.latencyMs ?? 0
            let speed: L10n.Key
            switch ms {
            case ..<50: speed = .hoverFast
            case 50..<100: speed = .hoverGood
            case 100..<200: speed = .hoverSlow
            default: speed = .hoverVerySlow
            }
            let detail: String?
            if input.lossSampleCount == 0 {
                detail = nil
            } else if input.lossPercent < 0.05 {
                detail = L10n.format(.hoverNoLoss, input.lossSampleCount, language: language)
            } else {
                detail = L10n.format(
                    .hoverLosing, L10n.percent(input.lossPercent, language: language), input.lossSampleCount,
                    language: language
                )
            }
            return HoverStatus(
                title: "\(t(speed)) · \(ms) ms",
                detail: detail,
                dotColor: DialIconRenderer.latencyColor(ms)
            )
        }
    }
}

import Cocoa

/// Plain-language sentence shown in the hover label, plus the color of its dot.
struct HoverStatus: Equatable {
    let text: String
    let dotColor: NSColor

    struct Input {
        var latencyMs: Int?
        var pingStatus: PingManager.PingStatus?   // nil before the first result
        var lossPercent: Double
        var hasEnoughLossSamples: Bool
        var offlineSeconds: Int
    }

    static func make(_ input: Input, language: AppLanguage = AppLanguage.resolved()) -> HoverStatus {
        func t(_ key: L10n.Key) -> String { L10n.text(key, language: language) }

        guard let status = input.pingStatus else {
            return HoverStatus(text: t(.hoverChecking), dotColor: .systemGray)
        }
        switch status {
        case .captivePortal:
            return HoverStatus(text: t(.hoverCaptive), dotColor: .systemPurple)
        case .bad:
            return HoverStatus(
                text: L10n.format(.hoverOffline, max(0, input.offlineSeconds), language: language),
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
            let loss: String
            if !input.hasEnoughLossSamples {
                loss = t(.hoverMeasuringLoss)
            } else if input.lossPercent < 0.05 {
                loss = t(.hoverNoLoss)
            } else {
                loss = L10n.format(.hoverLosing, L10n.percent(input.lossPercent, language: language), language: language)
            }
            return HoverStatus(
                text: "\(t(speed)) · \(ms) ms · \(loss)",
                dotColor: DialIconRenderer.latencyColor(ms)
            )
        }
    }
}

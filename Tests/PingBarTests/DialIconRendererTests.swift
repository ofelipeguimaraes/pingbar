import XCTest
@testable import PingBarLib

final class DialIconRendererTests: XCTestCase {
    private func input(
        _ ms: Int?, _ status: PingManager.PingStatus = .good,
        loss: LossTracker.LossLevel = .good, enough: Bool = true
    ) -> DialIconRenderer.Input {
        .init(latencyMs: ms, pingStatus: status, lossLevel: loss, hasEnoughLossSamples: enough)
    }

    func testRendersEveryCombination() {
        let statuses: [PingManager.PingStatus] = [.good, .warning, .bad, .captivePortal]
        let levels: [LossTracker.LossLevel] = [.good, .warning, .bad]
        for colors in DialColors.allCases {
            for status in statuses {
                for level in levels {
                    let image = DialIconRenderer.render(
                        input(status == .bad ? nil : 120, status, loss: level), colors: colors)
                    XCTAssertEqual(image.size, DialIconRenderer.imageSize)
                    XCTAssertNotNil(image.cgImage(forProposedRect: nil, context: nil, hints: nil))
                }
            }
        }
    }

    func testMonoIsTemplateAndColorModesAreNot() {
        XCTAssertTrue(DialIconRenderer.render(input(40), colors: .mono).isTemplate)
        XCTAssertFalse(DialIconRenderer.render(input(40), colors: .progress).isTemplate)
        XCTAssertFalse(DialIconRenderer.render(input(40), colors: .full).isTemplate)
    }

    func testNeedleMovesLeftAsLatencyGrows() {
        let values = [10, 32, 80, 164, 312, 900].map { DialIconRenderer.needleValue(latencyMs: $0) }
        for (a, b) in zip(values, values.dropFirst()) { XCTAssertGreaterThanOrEqual(a, b) }
        XCTAssertGreaterThan(values.first!, 0.9)
        XCTAssertLessThan(values.last!, 0.1)
    }

    func testLossWarningOnlyWithEnoughSamplesAndALossProblem() {
        XCTAssertFalse(DialIconRenderer.showsLossWarning(input(40, loss: .good)))
        XCTAssertTrue(DialIconRenderer.showsLossWarning(input(40, loss: .warning)))
        XCTAssertTrue(DialIconRenderer.showsLossWarning(input(40, loss: .bad)))
        XCTAssertFalse(DialIconRenderer.showsLossWarning(input(40, loss: .bad, enough: false)))
        XCTAssertFalse(DialIconRenderer.showsLossWarning(input(nil, .bad, loss: .bad)))
    }

    func testDefaultsAreDialAndMono() {
        UserDefaults.standard.removeObject(forKey: UserDefaultsKey.iconStyle)
        UserDefaults.standard.removeObject(forKey: UserDefaultsKey.dialColors)
        XCTAssertEqual(IconStyle.current, .dial)
        XCTAssertEqual(DialColors.current, .mono)
    }
}

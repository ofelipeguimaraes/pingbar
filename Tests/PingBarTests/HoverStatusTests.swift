import XCTest
@testable import PingBarLib

final class HoverStatusTests: XCTestCase {
    private func make(
        _ ms: Int?, _ status: PingManager.PingStatus?, loss: Double = 0, enough: Bool = true,
        offline: Int = 0, _ language: AppLanguage
    ) -> String {
        HoverStatus.make(
            .init(latencyMs: ms, pingStatus: status, lossPercent: loss,
                  hasEnoughLossSamples: enough, offlineSeconds: offline),
            language: language
        ).text
    }

    func testSlowWithoutLoss() {
        XCTAssertEqual(make(164, .good, .english), "Slow connection · 164 ms · no packet loss")
        XCTAssertEqual(make(164, .good, .portuguese), "Conexão lenta · 164 ms · sem perda de pacotes")
    }

    func testFastWithLoss() {
        XCTAssertEqual(make(45, .good, loss: 5, .english), "Fast connection · 45 ms · losing 5.0% of packets")
        XCTAssertEqual(make(45, .good, loss: 5, .portuguese), "Conexão rápida · 45 ms · perdendo 5,0% dos pacotes")
    }

    func testVerySlowAndMeasuring() {
        XCTAssertEqual(make(312, .warning, enough: false, .english), "Very slow connection · 312 ms · measuring packet loss")
    }

    func testOfflineCaptiveAndChecking() {
        XCTAssertEqual(make(nil, .bad, offline: 42, .portuguese), "Sem internet · sem resposta há 42 s")
        XCTAssertEqual(make(nil, .captivePortal, .english), "Wi-Fi login page detected · sign in to browse")
        XCTAssertEqual(make(nil, nil, .portuguese), "Verificando a conexão…")
    }
}

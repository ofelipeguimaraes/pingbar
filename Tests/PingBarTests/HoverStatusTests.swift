import XCTest
@testable import PingBarLib

final class HoverStatusTests: XCTestCase {
    private func make(
        _ ms: Int?, _ status: PingManager.PingStatus?, loss: Double = 0, samples: Int = 20,
        offline: Int = 0, _ language: AppLanguage
    ) -> HoverStatus {
        HoverStatus.make(
            .init(latencyMs: ms, pingStatus: status, lossPercent: loss,
                  lossSampleCount: samples, offlineSeconds: offline),
            language: language
        )
    }

    func testModerateLatencyWithoutLossUsesNormalLabel() {
        let status = make(164, .good, .portuguese)
        XCTAssertEqual(status.title, "Conexão normal · 164 ms")
        XCTAssertEqual(status.detail, "Sem perda observada")
        XCTAssertEqual(make(164, .good, .english).detail, "No loss observed")
    }

    func testLossIsReportedFromTheSamplesSoFar() {
        let status = make(45, .good, loss: 12.5, samples: 8, .english)
        XCTAssertEqual(status.title, "Fast connection · 45 ms")
        XCTAssertEqual(status.detail, "12.5% packet loss")
        XCTAssertEqual(make(45, .good, loss: 5, samples: 40, .portuguese).detail,
                       "5,0% de perda")
    }

    func testNeverDescribesAGuess() {
        for language in [AppLanguage.english, .portuguese] {
            for samples in [0, 1, 9, 50] {
                let text = make(312, .warning, samples: samples, language).text.lowercased()
                XCTAssertFalse(text.contains("measur"), text)
                XCTAssertFalse(text.contains("medindo"), text)
            }
        }
        XCTAssertNil(make(312, .warning, samples: 0, .english).detail)
    }

    func testSustainedWebDelayWithGoodPingUsesWebTime() {
        let hover = HoverStatus.make(
            .init(latencyMs: 25, pingStatus: .good, lossPercent: 2.2, lossSampleCount: 90,
                  offlineSeconds: 0, webIssue: .slow, webMilliseconds: 885),
            language: .portuguese
        )
        XCTAssertEqual(hover.title, "Navegação lenta · 885 ms")
        XCTAssertEqual(hover.detail, "2,2% de perda")
    }

    func testHighLatencyAloneDoesNotTriggerTheStrongestWarning() {
        XCTAssertEqual(make(386, .warning, .portuguese).title, "Conexão lenta · 386 ms")
        let hover = HoverStatus.make(
            .init(latencyMs: 386, pingStatus: .warning, lossPercent: 6, lossSampleCount: 90,
                  offlineSeconds: 0, broadInstability: true),
            language: .portuguese
        )
        XCTAssertEqual(hover.title, "Conexão muito lenta · 386 ms")
    }

    func testOfflineCaptiveAndChecking() {
        let offline = make(nil, .bad, offline: 42, .portuguese)
        XCTAssertEqual(offline.title, "Sem internet")
        XCTAssertEqual(offline.detail, "Sem resposta há 42 s")
        XCTAssertEqual(make(nil, .captivePortal, .english).text, "Wi-Fi login page detected · Sign in to browse")
        XCTAssertEqual(make(nil, nil, .portuguese).text, "Verificando a conexão…")
    }
}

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

    func testSlowWithoutLossUsesTwoLines() {
        let status = make(164, .good, .portuguese)
        XCTAssertEqual(status.title, "Conexão lenta · 164 ms")
        XCTAssertEqual(status.detail, "Nenhum pacote perdido (últimos 20)")
        XCTAssertEqual(make(164, .good, .english).detail, "No packets lost (last 20)")
    }

    func testLossIsReportedFromTheSamplesSoFar() {
        let status = make(45, .good, loss: 12.5, samples: 8, .english)
        XCTAssertEqual(status.title, "Fast connection · 45 ms")
        XCTAssertEqual(status.detail, "Losing 12.5% of packets (last 8)")
        XCTAssertEqual(make(45, .good, loss: 5, samples: 40, .portuguese).detail,
                       "Perdendo 5,0% dos pacotes (últimos 40)")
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

    func testOfflineCaptiveAndChecking() {
        let offline = make(nil, .bad, offline: 42, .portuguese)
        XCTAssertEqual(offline.title, "Sem internet")
        XCTAssertEqual(offline.detail, "Sem resposta há 42 s")
        XCTAssertEqual(make(nil, .captivePortal, .english).text, "Wi-Fi login page detected · Sign in to browse")
        XCTAssertEqual(make(nil, nil, .portuguese).text, "Verificando a conexão…")
    }
}

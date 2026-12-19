import XCTest
@testable import PingBarLib

@MainActor
final class AppDelegateTests: XCTestCase {
    override func setUp() {
        super.setUp()
        UserDefaults.standard.removeObject(forKey: UserDefaultsKey.showNetworkInterfaces)
        UserDefaults.standard.removeObject(forKey: UserDefaultsKey.customDNSServer)
    }

    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: UserDefaultsKey.showNetworkInterfaces)
        UserDefaults.standard.removeObject(forKey: UserDefaultsKey.customDNSServer)
        super.tearDown()
    }

    func testShowNetworkInterfacesDefaultsToTrueWhenUnset() {
        let appDelegate = AppDelegate()

        XCTAssertTrue(appDelegate.shouldShowNetworkInterfaces())
    }

    func testShowNetworkInterfacesUsesStoredValue() {
        UserDefaults.standard.set(false, forKey: UserDefaultsKey.showNetworkInterfaces)
        let appDelegate = AppDelegate()

        XCTAssertFalse(appDelegate.shouldShowNetworkInterfaces())
    }

    func testCurrentDNSSummaryUsesDisplayNames() {
        let appDelegate = AppDelegate()

        XCTAssertEqual(
            appDelegate.currentDNSSummary(from: ["1.1.1.1", "8.8.8.8"], language: .english),
            "Cloudflare, Google"
        )
    }

    func testCurrentDNSSummaryHandlesMissingResolvers() {
        let appDelegate = AppDelegate()

        XCTAssertEqual(appDelegate.currentDNSSummary(from: [], language: .english), "Unavailable")
        XCTAssertEqual(appDelegate.currentDNSSummary(from: [], language: .portuguese), "Indisponível")
    }

    func testCurrentDNSSummaryCapsLongResolverLists() {
        let appDelegate = AppDelegate()

        XCTAssertEqual(
            appDelegate.currentDNSSummary(from: ["1.1.1.1", "8.8.8.8", "9.9.9.9", "192.168.1.1"], language: .english),
            "Cloudflare, Google +2 more"
        )
    }

    func testGraphTitleUsesDedicatedTrendLine() {
        let appDelegate = AppDelegate()
        let pings = [10, 50, 100, 75]

        XCTAssertEqual(
            appDelegate.graphTitle(for: pings, language: .english),
            "Trend  \(SparklineRenderer.renderSparkline(pings: pings))"
        )
    }

    func testStatsTitleFormatsAvgMedianMinMaxForOddCount() {
        let appDelegate = AppDelegate()

        XCTAssertEqual(
            appDelegate.statsTitle(for: [10, 50, 100, 75, 20], language: .english),
            "avg 51 ms · median 50 ms · min 10 ms · max 100 ms"
        )
    }

    func testStatsTitleFormatsMedianForEvenCount() {
        let appDelegate = AppDelegate()

        XCTAssertEqual(
            appDelegate.statsTitle(for: [10, 20, 40, 100], language: .portuguese),
            "média 42 ms · mediana 30 ms · mín 10 ms · máx 100 ms"
        )
    }

    func testPacketLossTitleUsesSimplifiedReadableFormat() {
        let appDelegate = AppDelegate()

        XCTAssertEqual(
            appDelegate.packetLossTitle(
                lossPercent: 31.6,
                active: false,
                sampleCount: 19,
                windowSize: 50,
                hasEnoughSamples: true,
                language: .english
            ),
            "Packet loss 31.6% · passive · 19/50 samples"
        )
    }

    func testPacketLossTitleUsesCollectingStateFormat() {
        let appDelegate = AppDelegate()

        XCTAssertEqual(
            appDelegate.packetLossTitle(
                lossPercent: 0,
                active: true,
                sampleCount: 1,
                windowSize: 50,
                hasEnoughSamples: false,
                language: .portuguese
            ),
            "Perda de pacotes: medindo · ativo · 1/50 amostras"
        )
    }
}

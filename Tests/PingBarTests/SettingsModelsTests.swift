import XCTest
@testable import PingBarLib

final class SettingsModelsTests: XCTestCase {
    func testPingStatsOddAndEvenCounts() {
        XCTAssertEqual(PingStats([10, 50, 100, 75, 20]), PingStats(average: 51, median: 50, min: 10, max: 100))
        XCTAssertEqual(PingStats([10, 20, 40, 100])?.median, 30)
        XCTAssertNil(PingStats([]))
    }

    private func defaults() -> UserDefaults {
        let name = "PingBarTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    func testNetworkSettingsDefaultsAndRoundTrip() {
        let store = defaults()
        var settings = NetworkSettings.load(from: store)
        XCTAssertEqual(settings.interval, 5)
        XCTAssertEqual(settings.host, "https://www.google.com")
        XCTAssertEqual(settings.hostName, "www.google.com")
        XCTAssertFalse(settings.activeLoss)
        settings.interval = 10
        settings.activeLoss = true
        settings.windowSize = 9999
        XCTAssertTrue(settings.save(to: store))
        let reloaded = NetworkSettings.load(from: store)
        XCTAssertEqual(reloaded.interval, 10)
        XCTAssertTrue(reloaded.activeLoss)
        XCTAssertEqual(reloaded.windowSize, 500)
    }

    func testInvalidNetworkSettingsAreNotSaved() {
        let store = defaults()
        var settings = NetworkSettings.load(from: store)
        settings.host = "google"
        settings.badThreshold = 1
        XCTAssertEqual(settings.problems, [.host, .thresholds])
        XCTAssertFalse(settings.save(to: store))
        XCTAssertNil(store.string(forKey: UserDefaultsKey.pingHost))
    }

    func testCustomDNSValidator() {
        XCTAssertTrue(CustomDNSValidator.isValid(""))
        XCTAssertTrue(CustomDNSValidator.isValid("192.168.1.1 Home router"))
        XCTAssertFalse(CustomDNSValidator.isValid("300.1.1.1"))
        XCTAssertFalse(CustomDNSValidator.isValid("dns.google"))
    }
}

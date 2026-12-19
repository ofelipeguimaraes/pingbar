import XCTest
@testable import PingBarLib

final class SettingsMigrationTests: XCTestCase {
    private var source: UserDefaults!
    private var target: UserDefaults!

    override func setUp() {
        super.setUp()
        source = UserDefaults(suiteName: "pingbar.tests.source")!
        target = UserDefaults(suiteName: "pingbar.tests.target")!
        source.removePersistentDomain(forName: "pingbar.tests.source")
        target.removePersistentDomain(forName: "pingbar.tests.target")
    }

    func testCopiesOriginalSettingsOnce() {
        source.set("https://example.com", forKey: UserDefaultsKey.pingHost)
        source.set(true, forKey: UserDefaultsKey.launchAtLogin)

        let copied = SettingsMigration.migrateFromOriginalIfNeeded(
            target: target, source: source, bundleIdentifier: "net.felipeguimaraes.pingbar")

        XCTAssertEqual(copied, 2)
        XCTAssertEqual(target.string(forKey: UserDefaultsKey.pingHost), "https://example.com")
        XCTAssertTrue(target.bool(forKey: UserDefaultsKey.launchAtLogin))

        source.set("https://changed.example", forKey: UserDefaultsKey.pingHost)
        XCTAssertEqual(SettingsMigration.migrateFromOriginalIfNeeded(
            target: target, source: source, bundleIdentifier: "net.felipeguimaraes.pingbar"), 0)
        XCTAssertEqual(target.string(forKey: UserDefaultsKey.pingHost), "https://example.com")
    }

    func testKeepsExistingValuesAndSkipsTheOriginalApp() {
        source.set(9.0, forKey: UserDefaultsKey.pingInterval)
        target.set(3.0, forKey: UserDefaultsKey.pingInterval)
        SettingsMigration.migrateFromOriginalIfNeeded(
            target: target, source: source, bundleIdentifier: "net.felipeguimaraes.pingbar")
        XCTAssertEqual(target.double(forKey: UserDefaultsKey.pingInterval), 3.0)

        let fresh = UserDefaults(suiteName: "pingbar.tests.fresh")!
        fresh.removePersistentDomain(forName: "pingbar.tests.fresh")
        XCTAssertEqual(SettingsMigration.migrateFromOriginalIfNeeded(
            target: fresh, source: source, bundleIdentifier: SettingsMigration.originalDomain), 0)
    }
}

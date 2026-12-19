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

        XCTAssertTrue(UserDefaults.standard.showNetworkInterfaces)
    }

    func testShowNetworkInterfacesUsesStoredValue() {
        UserDefaults.standard.set(false, forKey: UserDefaultsKey.showNetworkInterfaces)
        let appDelegate = AppDelegate()

        XCTAssertFalse(UserDefaults.standard.showNetworkInterfaces)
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
}

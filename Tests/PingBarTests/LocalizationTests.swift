import XCTest
@testable import PingBarLib

final class LocalizationTests: XCTestCase {
    func testEveryKeyHasEnglishAndPortuguese() {
        for key in L10n.Key.allCases {
            XCTAssertNotNil(L10n.english[key], "Missing English text for \(key)")
            XCTAssertNotNil(L10n.portuguese[key], "Missing Portuguese text for \(key)")
        }
    }

    func testFormatPlaceholdersMatchBetweenLanguages() {
        let pattern = try! NSRegularExpression(pattern: "%[@d%]")
        func placeholders(_ s: String) -> [String] {
            pattern.matches(in: s, range: NSRange(s.startIndex..., in: s)).map {
                String(s[Range($0.range, in: s)!])
            }
        }
        for key in L10n.Key.allCases {
            XCTAssertEqual(
                placeholders(L10n.english[key] ?? ""),
                placeholders(L10n.portuguese[key] ?? ""),
                "Placeholders differ for \(key)"
            )
        }
    }

    func testSystemLanguageResolvesFromPreferredLanguages() {
        XCTAssertEqual(AppLanguage.resolved(setting: .system, preferredLanguages: ["pt-BR", "en"]), .portuguese)
        XCTAssertEqual(AppLanguage.resolved(setting: .system, preferredLanguages: ["en-US"]), .english)
        XCTAssertEqual(AppLanguage.resolved(setting: .system, preferredLanguages: []), .english)
        XCTAssertEqual(AppLanguage.resolved(setting: .english, preferredLanguages: ["pt-BR"]), .english)
    }

    func testPercentUsesDecimalCommaInPortuguese() {
        XCTAssertEqual(L10n.percent(5.4, language: .portuguese), "5,4")
        XCTAssertEqual(L10n.percent(5.4, language: .english), "5.4")
    }

    func testSystemDefaultColorTitle() {
        XCTAssertEqual(L10n.text(.appearanceColorMono, language: .english), "System default")
        XCTAssertEqual(L10n.text(.appearanceColorMono, language: .portuguese), "Padrão do sistema")
    }
}

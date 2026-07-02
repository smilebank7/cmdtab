import XCTest
@testable import CmdTabCore

final class HotKeyMappingTests: XCTestCase {
    func testDefaultActivationAvoidsSystemCommandTabAndMapsToCarbonValues() throws {
        XCTAssertEqual(SettingsStore.defaults.activationChord, .defaultActivation)
        XCTAssertNotEqual(SettingsStore.defaults.activationChord, .commandTab)

        let keyCode = try CarbonHotKeyService.keyCode(for: SettingsStore.defaults.activationChord.key)
        let modifiers = try CarbonHotKeyService.carbonModifiers(for: SettingsStore.defaults.activationChord.modifiers)

        XCTAssertGreaterThanOrEqual(keyCode, 0)
        XCTAssertNotEqual(modifiers, 0)
    }

    func testUnsupportedKeyAndModifierThrow() {
        XCTAssertThrowsError(try CarbonHotKeyService.keyCode(for: "NotAKey"))
        XCTAssertThrowsError(try CarbonHotKeyService.carbonModifiers(for: ["Hyper"]))
    }
}

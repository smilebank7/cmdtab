import XCTest
@testable import CmdTabCore

final class SettingsStoreTests: XCTestCase {
    func testDefaultsMatchInitialSkeletonContract() {
        let defaults = SettingsStore.defaults

        XCTAssertEqual(defaults.activationChord, .defaultActivation)
        XCTAssertTrue(defaults.showPreviews)
        XCTAssertFalse(defaults.includeMinimizedWindows)
        XCTAssertEqual(defaults.orderingMode, .frontToBack)
        XCTAssertTrue(defaults.diagnosticsEnabled)
        XCTAssertEqual(SettingsStore(), defaults)
    }

    func testDictionaryRepresentationUsesStableKeys() {
        let settings = SettingsStore(
            activationChord: CmdTabKeyChord(key: "Space", modifiers: ["Command", "Option"]),
            showPreviews: false,
            includeMinimizedWindows: true,
            orderingMode: .applicationThenTitle,
            diagnosticsEnabled: false
        )

        XCTAssertEqual(settings.dictionaryRepresentation["activationKey"], "Space")
        XCTAssertEqual(settings.dictionaryRepresentation["activationModifiers"], "Command,Option")
        XCTAssertEqual(settings.dictionaryRepresentation["showPreviews"], "false")
        XCTAssertEqual(settings.dictionaryRepresentation["includeMinimizedWindows"], "true")
        XCTAssertEqual(settings.dictionaryRepresentation["orderingMode"], "applicationThenTitle")
        XCTAssertEqual(settings.dictionaryRepresentation["diagnosticsEnabled"], "false")
    }

    func testMigratingReadsKnownValues() {
        let migrated = SettingsStore.migrating([
            "activationKey": "Space",
            "activationModifiers": "Command, Option",
            "showPreviews": "no",
            "includeMinimizedWindows": "yes",
            "orderingMode": "applicationThenTitle",
            "diagnosticsEnabled": "off",
        ])

        XCTAssertEqual(migrated.activationChord, CmdTabKeyChord(key: "Space", modifiers: ["Command", "Option"]))
        XCTAssertFalse(migrated.showPreviews)
        XCTAssertTrue(migrated.includeMinimizedWindows)
        XCTAssertEqual(migrated.orderingMode, .applicationThenTitle)
        XCTAssertFalse(migrated.diagnosticsEnabled)
    }

    func testMigratingIgnoresUnknownOrEmptyValues() {
        let migrated = SettingsStore.migrating([
            "activationKey": "   ",
            "activationModifiers": "Shift",
            "showPreviews": "maybe",
            "includeMinimizedWindows": "unknown",
            "orderingMode": "lastFocused",
            "diagnosticsEnabled": "sometimes",
        ])

        XCTAssertEqual(migrated, .defaults)
    }

    func testApplyingUpdatesRoundTripsThroughMigrationRules() {
        let settings = SettingsStore.defaults.applying([
            "activationKey": "Grave",
            "activationModifiers": "Command,Control",
            "includeMinimizedWindows": "true",
        ])

        XCTAssertEqual(settings.activationChord, CmdTabKeyChord(key: "Grave", modifiers: ["Command", "Control"]))
        XCTAssertTrue(settings.showPreviews)
        XCTAssertTrue(settings.includeMinimizedWindows)
        XCTAssertEqual(settings.orderingMode, .frontToBack)
        XCTAssertTrue(settings.diagnosticsEnabled)
    }

    func testValidationRejectsReservedAndUnsupportedActivationChords() {
        XCTAssertTrue(SettingsStore.defaults.isValidForRegistration)
        XCTAssertEqual(SettingsStore(activationChord: .commandTab).validationIssues, [.reservedActivationChord])
        XCTAssertEqual(
            SettingsStore(activationChord: CmdTabKeyChord(key: "Tab", modifiers: ["Command", "Shift"])).validationIssues,
            [.reservedActivationChord]
        )
        XCTAssertEqual(
            SettingsStore(activationChord: CmdTabKeyChord(key: "F19", modifiers: ["Command"])).validationIssues,
            [.unsupportedActivationKey]
        )
        XCTAssertEqual(
            SettingsStore(activationChord: CmdTabKeyChord(key: "Space", modifiers: ["Hyper"])).validationIssues,
            [.unsupportedActivationModifier]
        )
    }

    func testEnvironmentConfigurationOverridesDefaultsWhenValidAndFallsBackWhenUnsafe() {
        let configured = SettingsStore.fromEnvironment([
            "CMDTAB_ACTIVATION_KEY": "Grave",
            "CMDTAB_ACTIVATION_MODIFIERS": "Command,Control",
            "CMDTAB_SHOW_PREVIEWS": "false",
            "CMDTAB_INCLUDE_MINIMIZED_WINDOWS": "true",
            "CMDTAB_ORDERING_MODE": "applicationThenTitle",
        ])

        XCTAssertEqual(configured.activationChord, CmdTabKeyChord(key: "Grave", modifiers: ["Command", "Control"]))
        XCTAssertFalse(configured.showPreviews)
        XCTAssertTrue(configured.includeMinimizedWindows)
        XCTAssertEqual(configured.orderingMode, .applicationThenTitle)

        let unsafe = SettingsStore.fromEnvironment([
            "CMDTAB_ACTIVATION_KEY": "Tab",
            "CMDTAB_ACTIVATION_MODIFIERS": "Command",
        ])
        XCTAssertEqual(unsafe, .defaults)
    }
}

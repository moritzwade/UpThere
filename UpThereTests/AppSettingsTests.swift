import Foundation
import Testing

@testable import UpThere

@MainActor
struct AppSettingsTests {

    // MARK: - Defaults

    @Test
    func testDefaultSearchRadius() {
        let settings = AppSettings.ephemeral()
        #expect(settings.searchRadius == .twoHundred)
    }

    @Test
    func testDefaultRefreshOption() {
        let settings = AppSettings.ephemeral()
        #expect(settings.refreshOption == .often)
    }

    @Test
    func testDefaultMapStyle() {
        let settings = AppSettings.ephemeral()
        #expect(settings.mapStyle == .standard)
    }

    @Test
    func testDefaultCredentialsEmpty() {
        let settings = AppSettings.ephemeral()
        #expect(settings.customClientId.isEmpty)
        #expect(settings.customClientSecret.isEmpty)
        #expect(!settings.hasCustomCredentials)
    }

    // MARK: - Effective Refresh Interval

    @Test
    func testEffectiveRefreshInterval_presets() {
        let settings = AppSettings.ephemeral()

        settings.refreshOption = .often
        #expect(settings.effectiveRefreshInterval == 5)

        settings.refreshOption = .medium
        #expect(settings.effectiveRefreshInterval == 30)

        settings.refreshOption = .seldom
        #expect(settings.effectiveRefreshInterval == 60)
    }

    @Test
    func testEffectiveRefreshInterval_manual() {
        let settings = AppSettings.ephemeral()
        settings.refreshOption = .manual
        #expect(settings.effectiveRefreshInterval == nil)
    }

    @Test
    func testEffectiveRefreshInterval_custom() {
        let settings = AppSettings.ephemeral()
        settings.refreshOption = .custom
        settings.customRefreshSeconds = 15
        #expect(settings.effectiveRefreshInterval == 15)
    }

    @Test
    func testEffectiveRefreshInterval_custom_minimum() {
        let settings = AppSettings.ephemeral()
        settings.refreshOption = .custom
        settings.customRefreshSeconds = 0.5
        #expect(settings.effectiveRefreshInterval == 1)
    }

    // MARK: - Persistence

    /// Storage shared by two `AppSettings` instances to simulate an app restart
    private func withStorage(_ body: (UserDefaults, InMemorySecretStore) -> Void) {
        let suiteName = "upthere.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        body(defaults, InMemorySecretStore())
    }

    @Test
    func testSettingsPersistAcrossInstances() {
        withStorage { defaults, secrets in
            let settings = AppSettings(defaults: defaults, secrets: secrets)
            settings.searchRadius = .fiveHundred
            settings.refreshOption = .custom
            settings.customRefreshSeconds = 42
            settings.mapStyle = .hybrid
            settings.altitudeUnit = .feet
            settings.speedUnit = .knots

            let fresh = AppSettings(defaults: defaults, secrets: secrets)
            #expect(fresh.searchRadius == .fiveHundred)
            #expect(fresh.refreshOption == .custom)
            #expect(fresh.customRefreshSeconds == 42)
            #expect(fresh.mapStyle == .hybrid)
            #expect(fresh.altitudeUnit == .feet)
            #expect(fresh.speedUnit == .knots)
        }
    }

    @Test
    func testCredentialsAreStoredOnlyInSecretStore() {
        withStorage { defaults, secrets in
            let settings = AppSettings(defaults: defaults, secrets: secrets)
            settings.customClientId = "my-id"
            settings.customClientSecret = "my-secret"
            settings.aviationStackApiKey = "my-key"

            for key in ["upthere.customClientId", "upthere.customClientSecret", "upthere.aviationStackApiKey"] {
                #expect(defaults.object(forKey: key) == nil)
                #expect(secrets.string(forKey: key) != nil)
            }

            let fresh = AppSettings(defaults: defaults, secrets: secrets)
            #expect(fresh.customClientId == "my-id")
            #expect(fresh.customClientSecret == "my-secret")
            #expect(fresh.aviationStackApiKey == "my-key")
            #expect(fresh.hasCustomCredentials)
        }
    }

    @Test
    func testClearingCredentialsRemovesThem() {
        withStorage { defaults, secrets in
            let settings = AppSettings(defaults: defaults, secrets: secrets)
            settings.customClientSecret = "my-secret"
            settings.customClientSecret = ""
            #expect(secrets.string(forKey: "upthere.customClientSecret") == nil)
        }
    }

    // MARK: - Migration

    @Test
    func testLegacyCredentialsAreMigrated() {
        withStorage { defaults, secrets in
            defaults.set("old-secret", forKey: "upthere.customClientSecret")

            let settings = AppSettings(defaults: defaults, secrets: secrets)

            #expect(settings.customClientSecret == "old-secret")
            #expect(secrets.string(forKey: "upthere.customClientSecret") == "old-secret")
            #expect(defaults.object(forKey: "upthere.customClientSecret") == nil)
        }
    }

    @Test
    func testLegacyCredentialsAreKeptWhenSecretStoreFails() {
        struct FailingSecretStore: SecretStore {
            func string(forKey key: String) -> String? { nil }
            func set(_ value: String, forKey key: String) -> Bool { false }
        }
        withStorage { defaults, _ in
            defaults.set("old-secret", forKey: "upthere.customClientSecret")

            let settings = AppSettings(defaults: defaults, secrets: FailingSecretStore())

            #expect(settings.customClientSecret == "old-secret")
            #expect(defaults.string(forKey: "upthere.customClientSecret") == "old-secret")
        }
    }

    // MARK: - Test Isolation

    @Test
    func testSharedSettingsAreIsolatedInTests() {
        #expect(AppEnvironment.isRunningTests)

        let key = "upthere.mapStyle"
        let realValue = UserDefaults.standard.string(forKey: key)
        let original = AppSettings.shared.mapStyle
        defer { AppSettings.shared.mapStyle = original }

        AppSettings.shared.mapStyle = original == .hybrid ? .satellite : .hybrid
        #expect(UserDefaults.standard.string(forKey: key) == realValue)
    }

    // MARK: - Enum Cases

    @Test
    func testSearchRadiusCases() {
        #expect(SearchRadius.allCases.count == 4)
        #expect(SearchRadius.fifty.displayName == "50 km")
        #expect(SearchRadius.oneHundred.displayName == "100 km")
        #expect(SearchRadius.twoHundred.displayName == "200 km")
        #expect(SearchRadius.fiveHundred.displayName == "500 km")
    }

    @Test
    func testRefreshIntervalOptionCases() {
        #expect(RefreshIntervalOption.allCases.count == 5)
        #expect(RefreshIntervalOption.often.presetSeconds == 5)
        #expect(RefreshIntervalOption.medium.presetSeconds == 30)
        #expect(RefreshIntervalOption.seldom.presetSeconds == 60)
        #expect(RefreshIntervalOption.manual.presetSeconds == nil)
        #expect(RefreshIntervalOption.custom.presetSeconds == nil)
    }

    @Test
    func testAppMapStyleCases() {
        #expect(AppMapStyle.allCases.count == 3)
        #expect(AppMapStyle.standard.displayName == "Standard")
        #expect(AppMapStyle.satellite.displayName == "Satellite")
        #expect(AppMapStyle.hybrid.displayName == "Hybrid")
    }

    // MARK: - Unit Preference Defaults

    @Test
    func testDefaultAltitudeUnit() {
        let settings = AppSettings.ephemeral()
        #expect(settings.altitudeUnit == .meters)
    }

    @Test
    func testDefaultSpeedUnit() {
        let settings = AppSettings.ephemeral()
        #expect(settings.speedUnit == .kmh)
    }

    // MARK: - Unit Enum Cases

    @Test
    func testAltitudeUnitCases() {
        #expect(AltitudeUnit.allCases.count == 2)
        #expect(AltitudeUnit.meters.displayName == "Meters (m)")
        #expect(AltitudeUnit.feet.displayName == "Feet (ft)")
        #expect(AltitudeUnit.meters.symbol == "m")
        #expect(AltitudeUnit.feet.symbol == "ft")
    }

    @Test
    func testSpeedUnitCases() {
        #expect(SpeedUnit.allCases.count == 2)
        #expect(SpeedUnit.kmh.displayName == "km/h")
        #expect(SpeedUnit.knots.displayName == "Knots (kt)")
        #expect(SpeedUnit.kmh.symbol == "km/h")
        #expect(SpeedUnit.knots.symbol == "kt")
    }
}

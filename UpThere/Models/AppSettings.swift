import Foundation
import Observation
import MapKit
import SwiftUI

// MARK: - Refresh Interval Options

/// User-selectable refresh interval presets
enum RefreshIntervalOption: String, CaseIterable, Identifiable {
    case often
    case medium
    case seldom
    case manual
    case custom

    var id: String { rawValue }

    /// The fixed interval in seconds for preset options, or nil for manual/custom
    var presetSeconds: TimeInterval? {
        switch self {
        case .often: 5
        case .medium: 30
        case .seldom: 60
        case .manual: nil
        case .custom: nil
        }
    }

    /// Display label shown in the settings picker
    var displayName: String {
        switch self {
        case .often: "Often (5 s)"
        case .medium: "Medium (30 s)"
        case .seldom: "Seldom (60 s)"
        case .manual: "Manual"
        case .custom: "Custom"
        }
    }
}

// MARK: - Map Style

/// Map display style options
enum AppMapStyle: String, CaseIterable, Identifiable {
    case standard
    case satellite
    case hybrid

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .standard: "Standard"
        case .satellite: "Satellite"
        case .hybrid: "Hybrid"
        }
    }

    var mapStyle: MapStyle {
        switch self {
        case .standard: .standard
        case .satellite: .imagery
        case .hybrid: .hybrid
        }
    }
}

// MARK: - Search Radius Options

/// Search radius options in kilometers
enum SearchRadius: Double, CaseIterable, Identifiable {
    case fifty = 50
    case oneHundred = 100
    case twoHundred = 200
    case fiveHundred = 500

    var id: Double { rawValue }

    var displayName: String {
        switch self {
        case .fifty: "50 km"
        case .oneHundred: "100 km"
        case .twoHundred: "200 km"
        case .fiveHundred: "500 km"
        }
    }
}

// MARK: - Unit Preferences

/// Altitude display unit
enum AltitudeUnit: String, CaseIterable, Identifiable {
    case meters
    case feet

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .meters: "Meters (m)"
        case .feet: "Feet (ft)"
        }
    }

    var symbol: String {
        switch self {
        case .meters: "m"
        case .feet: "ft"
        }
    }
}

/// Speed display unit
enum SpeedUnit: String, CaseIterable, Identifiable {
    case kmh
    case knots

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .kmh: "km/h"
        case .knots: "Knots (kt)"
        }
    }

    var symbol: String {
        switch self {
        case .kmh: "km/h"
        case .knots: "kt"
        }
    }
}

// MARK: - AppSettings

/// Application-wide settings persisted via UserDefaults, with credentials in the Keychain
@Observable
@MainActor
final class AppSettings {

    // MARK: - Shared Instance

    /// The app's settings. Uses throwaway storage while running tests, so tests can't change real settings.
    static let shared = AppEnvironment.isRunningTests
        ? AppSettings.ephemeral()
        : AppSettings(defaults: .standard, secrets: KeychainSecretStore())

    // MARK: - Public Properties

    var searchRadius: SearchRadius {
        didSet {
            defaults.set(self.searchRadius.rawValue, forKey: Keys.searchRadius)
            AppLogger.viewModel.debug("Settings: search radius changed to \(self.searchRadius.displayName, privacy: .public)")
        }
    }

    var refreshOption: RefreshIntervalOption {
        didSet {
            defaults.set(self.refreshOption.rawValue, forKey: Keys.refreshOption)
            AppLogger.viewModel.debug("Settings: refresh option changed to \(self.refreshOption.displayName, privacy: .public)")
        }
    }

    var customRefreshSeconds: Double {
        didSet {
            defaults.set(self.customRefreshSeconds, forKey: Keys.customRefreshSeconds)
        }
    }

    var mapStyle: AppMapStyle {
        didSet {
            defaults.set(self.mapStyle.rawValue, forKey: Keys.mapStyle)
            AppLogger.viewModel.debug("Settings: map style changed to \(self.mapStyle.displayName, privacy: .public)")
        }
    }

    var customClientId: String {
        didSet {
            secrets.set(self.customClientId, forKey: Keys.customClientId)
        }
    }

    var customClientSecret: String {
        didSet {
            secrets.set(self.customClientSecret, forKey: Keys.customClientSecret)
        }
    }

    var altitudeUnit: AltitudeUnit {
        didSet {
            defaults.set(self.altitudeUnit.rawValue, forKey: Keys.altitudeUnit)
        }
    }

    var speedUnit: SpeedUnit {
        didSet {
            defaults.set(self.speedUnit.rawValue, forKey: Keys.speedUnit)
        }
    }

    var aviationStackApiKey: String {
        didSet {
            secrets.set(self.aviationStackApiKey, forKey: Keys.aviationStackApiKey)
        }
    }

    // MARK: - Computed Helpers

    /// The effective refresh interval, or nil when in manual mode
    var effectiveRefreshInterval: TimeInterval? {
        switch refreshOption {
        case .manual:
            return nil
        case .custom:
            return max(customRefreshSeconds, 1)
        case .often, .medium, .seldom:
            return refreshOption.presetSeconds
        }
    }

    /// Whether custom API credentials are configured in settings
    var hasCustomCredentials: Bool {
        !customClientId.isEmpty && !customClientSecret.isEmpty
    }

    /// Whether an AviationStack API key is configured (settings or env var)
    var hasAviationStackKey: Bool {
        !aviationStackApiKey.isEmpty || AviationStackConfig.default.isConfigured
    }

    /// Resolve the AviationStack API key with priority: settings → env var
    var resolvedAviationStackKey: String? {
        if !aviationStackApiKey.isEmpty { return aviationStackApiKey }
        return AviationStackConfig.default.apiKey
    }

    // MARK: - Private

    private enum Keys {
        static let searchRadius = "upthere.searchRadius"
        static let refreshOption = "upthere.refreshOption"
        static let customRefreshSeconds = "upthere.customRefreshSeconds"
        static let mapStyle = "upthere.mapStyle"
        static let customClientId = "upthere.customClientId"
        static let customClientSecret = "upthere.customClientSecret"
        static let altitudeUnit = "upthere.altitudeUnit"
        static let speedUnit = "upthere.speedUnit"
        static let aviationStackApiKey = "upthere.aviationStackApiKey"
    }

    private let defaults: UserDefaults
    private let secrets: any SecretStore

    /// Load settings from the given storage
    init(defaults: UserDefaults, secrets: any SecretStore) {
        self.defaults = defaults
        self.secrets = secrets

        let storedRadius = defaults.double(forKey: Keys.searchRadius)
        self.searchRadius = SearchRadius(rawValue: storedRadius) ?? .twoHundred

        if let raw = defaults.string(forKey: Keys.refreshOption),
           let option = RefreshIntervalOption(rawValue: raw) {
            self.refreshOption = option
        } else {
            self.refreshOption = .often
        }

        let storedCustomSeconds = defaults.double(forKey: Keys.customRefreshSeconds)
        self.customRefreshSeconds = storedCustomSeconds > 0 ? storedCustomSeconds : 10

        if let raw = defaults.string(forKey: Keys.mapStyle),
           let style = AppMapStyle(rawValue: raw) {
            self.mapStyle = style
        } else {
            self.mapStyle = .standard
        }

        self.customClientId = Self.loadSecret(forKey: Keys.customClientId, from: secrets, migratingFrom: defaults)
        self.customClientSecret = Self.loadSecret(forKey: Keys.customClientSecret, from: secrets, migratingFrom: defaults)

        if let raw = defaults.string(forKey: Keys.altitudeUnit),
           let unit = AltitudeUnit(rawValue: raw) {
            self.altitudeUnit = unit
        } else {
            self.altitudeUnit = .meters
        }

        if let raw = defaults.string(forKey: Keys.speedUnit),
           let unit = SpeedUnit(rawValue: raw) {
            self.speedUnit = unit
        } else {
            self.speedUnit = .kmh
        }

        self.aviationStackApiKey = Self.loadSecret(forKey: Keys.aviationStackApiKey, from: secrets, migratingFrom: defaults)
    }

    /// Load a secret, moving a value saved in UserDefaults by earlier versions to the secret store.
    /// The old value is only removed once the secret store holds one.
    private static func loadSecret(
        forKey key: String,
        from secrets: any SecretStore,
        migratingFrom defaults: UserDefaults
    ) -> String {
        let legacyValue = defaults.string(forKey: key)

        if let secret = secrets.string(forKey: key) {
            if legacyValue != nil { defaults.removeObject(forKey: key) }
            return secret
        }

        guard let legacyValue, !legacyValue.isEmpty else { return "" }
        if secrets.set(legacyValue, forKey: key) {
            defaults.removeObject(forKey: key)
            AppLogger.viewModel.info("Settings: moved \(key, privacy: .public) to the Keychain")
        }
        return legacyValue
    }

    // MARK: - Test Helpers

    /// Create settings backed by empty storage that is never shared with the app
    static func ephemeral() -> AppSettings {
        let suiteName = "upthere.ephemeral.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return AppSettings(defaults: defaults, secrets: InMemorySecretStore())
    }
}

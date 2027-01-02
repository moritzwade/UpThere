import Foundation
import os

/// Flights from one successful request
struct CachedFlights: Codable, Equatable {
    /// Older flights say nothing about what is in the air now
    static let maximumAge: TimeInterval = 60 * 60
    
    let date: Date
    let flights: [Flight]
    
    /// Also false for a date in the future, which happens when the clock was changed
    static func isUsable(date: Date, now: Date) -> Bool {
        (0...maximumAge).contains(now.timeIntervalSince(date))
    }
}

/// Keeps the last loaded flights in a file, so that they are available after a restart.
/// The location of the user is not stored.
actor FlightCache {
    /// Nil while running tests, so that tests can't change the real cache
    static let shared: FlightCache? = AppEnvironment.isRunningTests
        ? nil
        : FlightCache(file: URL.cachesDirectory.appending(path: "flights.json"))
    
    /// Flights are loaded every few seconds, but do not have to be written that often
    private let minimumInterval: TimeInterval
    private let file: URL
    private var lastSave: Date?
    
    init(file: URL, minimumInterval: TimeInterval = 30) {
        self.file = file
        self.minimumInterval = minimumInterval
    }
    
    func save(_ cached: CachedFlights) {
        if let lastSave, (0..<minimumInterval).contains(cached.date.timeIntervalSince(lastSave)) { return }
        do {
            try JSONEncoder().encode(cached).write(to: file, options: .atomic)
            lastSave = cached.date
            AppLogger.flightCache.debug("Saved \(cached.flights.count, privacy: .public) flights")
        } catch {
            AppLogger.flightCache.error("Saving flights failed: \(error.localizedDescription, privacy: .public)")
        }
    }
    
    /// The stored flights, or nil if there are none or they are too old
    func load(now: Date) -> CachedFlights? {
        guard FileManager.default.fileExists(atPath: file.path) else {
            AppLogger.flightCache.info("No stored flights")
            return nil
        }
        do {
            let cached = try JSONDecoder().decode(CachedFlights.self, from: Data(contentsOf: file))
            let age = Int(now.timeIntervalSince(cached.date))
            guard CachedFlights.isUsable(date: cached.date, now: now) else {
                AppLogger.flightCache.info("Stored flights are not used, age: \(age, privacy: .public) s")
                return nil
            }
            AppLogger.flightCache.info("Loaded \(cached.flights.count, privacy: .public) stored flights, age: \(age, privacy: .public) s")
            return cached
        } catch {
            AppLogger.flightCache.error("Reading stored flights failed: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }
}

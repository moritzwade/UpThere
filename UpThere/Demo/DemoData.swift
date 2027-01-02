#if DEBUG
import CoreLocation
import Foundation

/// Synthetic flights around a fixed, public location.
/// Addresses, callsigns and positions are made up.
enum DemoData {
    /// An airport, not the location of a person
    static let location = CLLocation(latitude: 50.03, longitude: 8.57)
    
    struct Aircraft {
        let icao24: String
        let callsign: String
        let country: String
        /// Position at the start, relative to `location`
        let eastKm: Double
        let northKm: Double
        /// Meters, or nil if the aircraft does not report it
        let altitude: Double?
        /// Meters per second
        let speed: Double
        let track: Double
        let verticalRate: Double
        var onGround = false
    }
    
    static let aircraft: [Aircraft] = [
        Aircraft(icao24: "demo01", callsign: "DLH1AB", country: "Germany", eastKm: -18, northKm: 22, altitude: 11_280, speed: 245, track: 75, verticalRate: 0),
        Aircraft(icao24: "demo02", callsign: "RYR2CD", country: "Ireland", eastKm: 30, northKm: 12, altitude: 9_000, speed: 220, track: 200, verticalRate: 0),
        Aircraft(icao24: "demo03", callsign: "AFR3EF", country: "France", eastKm: -35, northKm: -20, altitude: 6_100, speed: 190, track: 40, verticalRate: 8),
        Aircraft(icao24: "demo04", callsign: "BAW4GH", country: "United Kingdom", eastKm: 15, northKm: -28, altitude: 3_050, speed: 140, track: 320, verticalRate: -6),
        Aircraft(icao24: "demo05", callsign: "DLH5IJ", country: "Germany", eastKm: 8, northKm: 5, altitude: 750, speed: 78, track: 250, verticalRate: -4),
        Aircraft(icao24: "demo06", callsign: "DEMO6", country: "Germany", eastKm: -8, northKm: -9, altitude: 350, speed: 55, track: 130, verticalRate: 0),
        Aircraft(icao24: "demo07", callsign: "KLM7KL", country: "Kingdom of the Netherlands", eastKm: 48, northKm: 38, altitude: 12_200, speed: 250, track: 290, verticalRate: 0),
        Aircraft(icao24: "demo08", callsign: "UAE8MN", country: "United Arab Emirates", eastKm: -50, northKm: 45, altitude: nil, speed: 230, track: 120, verticalRate: 0),
        Aircraft(icao24: "demo09", callsign: "SWR9OP", country: "Switzerland", eastKm: 1, northKm: 1, altitude: 0, speed: 4, track: 70, verticalRate: 0, onGround: true)
    ]
    
    /// Position after the given time on a straight course
    static func position(
        of aircraft: Aircraft,
        after elapsed: TimeInterval,
        around origin: CLLocationCoordinate2D = location.coordinate
    ) -> CLLocationCoordinate2D {
        let distanceKm = aircraft.speed * elapsed / 1000
        let radians = aircraft.track * .pi / 180
        let northKm = aircraft.northKm + cos(radians) * distanceKm
        let eastKm = aircraft.eastKm + sin(radians) * distanceKm
        return CLLocationCoordinate2D(
            latitude: origin.latitude + northKm / 111,
            longitude: origin.longitude + eastKm / (111 * cos(origin.latitude * .pi / 180))
        )
    }
    
    /// Response of `/states/all`
    static func states(
        at now: Date,
        since start: Date,
        without hidden: String? = nil,
        around origin: CLLocationCoordinate2D = location.coordinate
    ) -> [String: Any] {
        let elapsed = now.timeIntervalSince(start)
        let time = Int(now.timeIntervalSince1970)
        let states: [[Any]] = aircraft.filter { $0.icao24 != hidden }.map { item in
            let position = position(of: item, after: elapsed, around: origin)
            let altitude: Any = item.altitude.map { max($0 + item.verticalRate * elapsed, 0) } ?? NSNull()
            return [
                item.icao24, item.callsign, item.country, time, time,
                position.longitude, position.latitude, altitude, item.onGround,
                item.speed, item.track, item.verticalRate, NSNull(), altitude, NSNull(), false, 0
            ]
        }
        return ["time": time, "states": states]
    }
    
    /// Response of `/tracks/all`: the last 20 minutes
    static func track(
        icao24: String,
        at now: Date,
        since start: Date,
        around origin: CLLocationCoordinate2D = location.coordinate
    ) -> [String: Any]? {
        guard let item = aircraft.first(where: { $0.icao24 == icao24 }) else { return nil }
        let elapsed = now.timeIntervalSince(start)
        let path: [[Any]] = stride(from: -1200.0, through: 0, by: 60).map { offset in
            let position = position(of: item, after: elapsed + offset, around: origin)
            return [
                now.timeIntervalSince1970 + offset, position.latitude, position.longitude,
                item.altitude ?? NSNull(), item.track, item.onGround
            ]
        }
        return ["icao24": icao24, "callsign": item.callsign, "path": path]
    }
}
#endif

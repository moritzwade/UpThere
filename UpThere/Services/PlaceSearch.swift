import Foundation
import MapKit
import os

/// A place that was found, before it is saved
struct PlaceResult: Identifiable, Equatable {
    let id = UUID()
    let name: String
    /// Helps to tell places with the same name apart
    let detail: String?
    let latitude: Double
    let longitude: Double
}

/// Search by name, replaceable in the demo mode and in tests
protocol PlaceSearching: Sendable {
    func places(matching text: String) async throws -> [PlaceResult]
}

/// Uses Apple Maps. The search text is sent to Apple, the location of the user is not added to it.
struct MapPlaceSearch: PlaceSearching {
    @MainActor
    func places(matching text: String) async throws -> [PlaceResult] {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = text
        request.resultTypes = [.address, .pointOfInterest]
        do {
            let response = try await MKLocalSearch(request: request).start()
            AppLogger.places.info("Place search found \(response.mapItems.count, privacy: .public) places")
            return response.mapItems.map { item in
                PlaceResult(
                    name: item.name ?? item.placemark.title ?? text,
                    detail: item.placemark.title,
                    latitude: item.placemark.coordinate.latitude,
                    longitude: item.placemark.coordinate.longitude
                )
            }
        } catch let error as MKError where error.code == .placemarkNotFound {
            AppLogger.places.info("Place search found nothing")
            return []
        } catch {
            let error = error as NSError
            AppLogger.places.error("Place search failed: \(error.domain, privacy: .public) \(error.code, privacy: .public)")
            throw error
        }
    }
}

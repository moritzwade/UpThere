---
id: SYSREQ-002
title: Location Services
priority: high
type: feature
status: implemented
tags: [core, location, gps, permissions]
scenarios:
  - id: SC-002-01
    name: Request location permission
    given: User has not yet granted location permission
    when: The app starts and attempts to track the user
    then: A system location permission dialog is presented
  - id: SC-002-02
    name: Use GPS location when authorized
    given: User has granted location permission
    when: Location updates are started
    then: The user's current GPS location is available for flight queries
  - id: SC-002-03
    name: Load no flights without a location
    given: User has denied location permission, or the location cannot be determined
    when: A flight refresh is triggered
    then: No request is sent, and the app explains that the location is missing and offers the system settings
  - id: SC-002-04
    name: Auto-start location on authorization grant
    given: User grants location permission after initially denying it
    when: The authorization status changes to authorized
    then: Location updates are automatically started
  - id: SC-002-05
    name: Stop location updates on tracking stop
    given: Location updates are active
    when: The user stops flight tracking (app goes to background)
    then: Location updates are stopped to conserve battery
---

# SYSREQ-002: Location Services

## Description

The application uses CoreLocation to determine the user's geographic position for flight tracking queries. Location permission is requested automatically. Without a location no flights are loaded, and the app says why.

## Source Files

- `UpThere/Services/LocationService.swift` — CoreLocation wrapper

## Acceptance Criteria

1. LocationService is an `@Observable` `@MainActor` class conforming to `LocationProviding`, so that tests can replace it
2. Location permission is requested using the platform-appropriate method:
   - macOS: `requestAlwaysAuthorization()`
   - iOS: `requestWhenInUseAuthorization()`
3. Location accuracy and distance filter are set to `kCLLocationAccuracyHundredMeters`
4. The current location is available as `var currentLocation: CLLocation?`
5. Authorization status is available as `var authorizationStatus: CLAuthorizationStatus`
6. Location errors are available as `var locationError: Error?`
7. Location updates start automatically when authorization is granted
8. Location updates stop when `stopUpdating()` is called
9. There is no fallback location

## Authorization Handling

| Platform | Authorization Method | Authorized States |
|----------|---------------------|-------------------|
| macOS | `requestAlwaysAuthorization()` | `.authorizedAlways` |
| iOS | `requestWhenInUseAuthorization()` | `.authorizedWhenInUse` or `.authorizedAlways` |

The `CLAuthorizationStatus.isAuthorized` computed property handles platform-specific checks.

## Missing Location

Without a location the app shows one of these states (`TrackingStatus`) and keeps waiting, so flights load as soon as the location is known:

| State | Condition |
|-------|-----------|
| Finding location | Permission not answered yet, or access granted less than 10 seconds ago |
| No location access | Access denied or restricted |
| Location not found | Access granted, but no location within 10 seconds |

The last two offer a button to the system settings.

## Edge Cases

- Location permission is requested automatically if not granted when `startUpdating()` is called
- Authorization changes are handled via `locationManagerDidChangeAuthorization`
- Location failures are logged but do not crash the app
- The `locationError` property is cleared when a new location update succeeds

---
id: SYSREQ-004
title: Auto-Refresh
priority: medium
type: feature
status: implemented
tags: [core, refresh, background, timer]
scenarios:
  - id: SC-004-01
    name: Start auto-refresh on tracking start
    given: User has started flight tracking
    when: The tracking session begins
    then: Flights are automatically refreshed at the configured interval
  - id: SC-004-02
    name: Default refresh interval is 5 seconds
    given: No custom refresh interval is configured and OpenSky credentials are set
    when: Auto-refresh is active
    then: Flights are fetched every 5 seconds
  - id: SC-004-03
    name: Stop auto-refresh on tracking stop
    given: Auto-refresh is active
    when: The user stops flight tracking
    then: The auto-refresh loop is cancelled and no further requests are made
  - id: SC-004-04
    name: Fetch as soon as the location is known
    given: User has just started flight tracking
    when: The location becomes known, access is denied, or no location arrives within 10 seconds
    then: Flights are fetched before the first interval wait
  - id: SC-004-05
    name: Skip refresh if already loading
    given: A flight fetch is currently in progress
    when: The auto-refresh timer fires
    then: The new refresh is skipped until the current fetch completes
  - id: SC-004-06
    name: Limit refresh rate without credentials
    given: No OpenSky credentials are configured
    when: The configured interval is shorter than 10 seconds
    then: Flights are refreshed every 10 seconds
  - id: SC-004-07
    name: Pause while rate limited
    given: OpenSky has answered with 429
    when: A refresh is triggered before the retry time has passed
    then: No request is sent and the rate limit error is shown
---

# SYSREQ-004: Auto-Refresh

## Description

The application automatically refreshes flight data at a configurable interval. The auto-refresh loop starts when tracking begins and stops cleanly when tracking ends. The first fetch waits for the location, so that it loads the right area. Periodic fetches follow.

## Source Files

- `UpThere/ViewModels/UpThereViewModel.swift` — Auto-refresh loop management

## Acceptance Criteria

1. Auto-refresh is started by `startTracking()` and stopped by `stopTracking()`
2. Default refresh interval is 5 seconds, or 10 seconds without OpenSky credentials (the resolution of anonymous data)
3. The refresh interval is configurable in the settings (see SYSREQ-008)
4. The first flight fetch is performed as soon as the location is known, also in manual mode. If access is denied, or no location arrives within 10 seconds after access was granted, the default location is used (see SYSREQ-002). No flights are fetched before that
5. The auto-refresh uses a cancellable `Task` loop with `Task.sleep`
6. The refresh task is properly cancelled when `stopTracking()` is called
7. Concurrent refreshes are prevented (guard `!isLoading` in `refreshFlights()`)
8. The `lastUpdateTime` is updated on each successful refresh
9. After a 429 response, `FlightService` sends no flight requests until the time given in `X-Rate-Limit-Retry-After-Seconds` has passed (60 seconds if missing)

## Auto-Refresh Loop Implementation

```swift
refreshTask = Task { [weak self] in
    while !Task.isCancelled, let interval = self.autoRefreshInterval {
        try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
        if !Task.isCancelled {
            await self.refreshFlights()
        }
    }
}
```

The loop checks `Task.isCancelled` both before sleeping and after waking to ensure clean cancellation.

## Lifecycle

```
[startTracking()]
  → startUpdatingLocation()
  → waitForLocation() → startAutoRefresh() → fetch → sleep(interval) → fetch → sleep(interval) → ...

[stopTracking()]
  → cancel waiting → stopAutoRefresh() → cancel task → stopUpdatingLocation()
```

## Edge Cases

- `stopAutoRefresh()` calls `stopAutoRefresh()` first to prevent duplicate tasks
- The refresh loop uses `[weak self]` to avoid retain cycles
- If a fetch is already in progress (`isLoading == true`), the auto-refresh is effectively skipped
- Task cancellation is checked after sleep to avoid unnecessary fetches during shutdown

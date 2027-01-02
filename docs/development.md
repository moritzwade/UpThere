# Development

How to run the app from the command line, and how to log. The rules are in
[AGENTS.md](../AGENTS.md).

## Run in the simulator

Pick a simulator that is shut down (`xcrun simctl list devices available`) and use its UDID everywhere:

```bash
xcodebuild -project UpThere.xcodeproj -scheme UpThere \
  -destination 'platform=iOS Simulator,id=<UDID>' \
  -derivedDataPath .build/xcode build

xcrun simctl bootstatus <UDID> -b
xcrun simctl install <UDID> .build/xcode/Build/Products/Debug-iphonesimulator/UpThere.app
xcrun simctl privacy <UDID> grant location com.moritzwade.upthere
xcrun simctl location <UDID> set 50.03,8.57
xcrun simctl launch --terminate-running-process <UDID> com.moritzwade.upthere
xcrun simctl io <UDID> screenshot /tmp/upthere.png
xcrun simctl shutdown <UDID>
```

To show synthetic flights around a fixed location instead, without network, account or
location access, add `-demo` to the launch command:

```bash
xcrun simctl launch --terminate-running-process <UDID> com.moritzwade.upthere -demo
```

`-demoScreen list`, `selected`, `selectedInList`, `details`, `lost` or `settings` opens that screen on
launch, and `-upthere.mapStyle satellite` sets a setting by its storage key.

On the Mac: `open -n <path>/UpThere.app --args -demo YES -demoScreen selected`. Without `YES`,
macOS takes the last argument for a file to open and shows no window. The stored settings are neither read nor
changed. This only exists in debug builds.

- `booted` is ambiguous as soon as two simulators are running, so always use the UDID.
- Use a simulated location in screenshots, never a real one.

## Logging

`AppLogger` (`UpThere/Services/Logger.swift`) wraps Apple's `os.Logger`. Subsystem:
`com.moritzwade.upthere`. Categories: `FlightService`, `LocationService`, `ViewModel`.

### Usage
```swift
AppLogger.flightService.info("Fetched \(flights.count, privacy: .public) flights")
AppLogger.viewModel.info("Starting flight tracking")
AppLogger.locationService.error("Location update failed: \(error.localizedDescription, privacy: .public)")
```

Never log the user's coordinates, the bounding box or a URL that contains it, not even as
`.private`. Log the path, the radius or the accuracy instead. The response text of a failed
flight request can repeat the bounding box, so it is `.private`.

When a request fails, Apple's own `com.apple.CFNetwork` log can contain the full URL with the
bounding box. Filter by the subsystem `com.moritzwade.upthere` before sharing a log.

### Log Level Guide
| Level | Use Case |
|-------|----------|
| `debug` | Verbose: request paths, search radius, location accuracy, counts, token expiry |
| `info` | Key events: tracking start/stop, flights fetched, auth granted |
| `warning` | Recoverable: token refresh, rate limits, missing location, unauthorized state |
| `error` | Failures: network errors, auth failures, location failures, parsing errors |

### Viewing Logs
```bash
# All logs
log stream --predicate 'subsystem == "com.moritzwade.upthere"' --level debug

# Errors only
log stream --predicate 'subsystem == "com.moritzwade.upthere" && level == 16' --level error

# By component
log stream --predicate 'subsystem == "com.moritzwade.upthere" && category == "FlightService"' --level debug
```

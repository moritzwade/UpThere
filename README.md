# UpThere

Real-time airplane flight tracker for macOS and iOS.

## Features

- Live flight tracking on an interactive map
- Flight details: altitude, speed, heading, coordinates
- Shows the last known flights with their age while the data source is not reachable
- Saved places, to see the flights around an airport or another city
- Favorite callsigns and aircraft, marked on the map and in the list
- Share a flight with a link to its position
- Automatic refresh every 5 seconds, or every 10 seconds without an OpenSky account
- Adaptive UI: split view on iPad, tab view on iPhone

## Setup

### 1. OpenSky Account (optional)

For higher rate limits, create a free account at [opensky-network.org](https://opensky-network.org/) and create an API client:

1. Log in to your OpenSky account
2. Go to Account page
3. Create a new API client to get `client_id` and `client_secret`

Set environment variables:

```bash
export OPENSKY_CLIENT_ID="your_client_id"
export OPENSKY_CLIENT_SECRET="your_client_secret"
```

**Or add to Xcode scheme:**
1. Open project in Xcode
2. Product → Scheme → Edit Scheme
3. Select Run → Arguments tab
4. Add Environment Variables:
   - `OPENSKY_CLIENT_ID` = your_client_id
   - `OPENSKY_CLIENT_SECRET` = your_client_secret

### 2. Build

```bash
# Regenerate Xcode project
xcodegen generate

# macOS
xcodebuild -project UpThere.xcodeproj -target UpThereMac -configuration Debug build

# iOS (requires simulator)
xcodebuild -project UpThere.xcodeproj -target UpThere -sdk iphonesimulator -configuration Debug build
```

### 3. Run

```bash
# macOS
open build/Debug/UpThere.app
```

## Development

Run `scripts/check-local.sh` before every push. It runs all tests for iOS and macOS.
Rules for contributors and AI agents are in [AGENTS.md](AGENTS.md), and commands for the
simulator and logs in [docs/development.md](docs/development.md). Reasons behind the
behavior and limits of the APIs are in [docs/behavior.md](docs/behavior.md).

## Runtime Requirements

- macOS 14.0+ or iOS 17.0+
- Location services enabled, or a saved place
- OpenSky Network account (free, optional)

## Data Source

Uses the [OpenSky Network API](https://opensky-network.org/) for real-time flight data.

## Debugging

The app uses structured logging via Apple's `os.Logger` framework. All logs use the subsystem `com.moritzwade.upthere` with per-component categories: `FlightService`, `FlightCache`, `Favorites`, `Places`, `LocationService`, and `ViewModel`.

### Viewing Logs

**Console.app:** Filter by subsystem `com.moritzwade.upthere`.

**Command line:**

```bash
# Stream all logs
log stream --predicate 'subsystem == "com.moritzwade.upthere"' --level debug

# Only errors
log stream --predicate 'subsystem == "com.moritzwade.upthere" && level == 16' --level error

# Only FlightService logs
log stream --predicate 'subsystem == "com.moritzwade.upthere" && category == "FlightService"' --level debug
```

### Log Levels

| Level | Use Case |
|-------|----------|
| `debug` | Verbose: request paths, location accuracy, refresh counts |
| `info` | Key events: tracking start/stop, flights fetched, auth granted |
| `warning` | Recoverable issues: token refresh, rate limits, missing location |
| `error` | Failures: network errors, auth failures, location failures |

### Adding New Log Statements

Use the centralized `AppLogger` enum:

```swift
AppLogger.flightService.debug("Building request URL")
AppLogger.viewModel.info("Tracking started")
AppLogger.locationService.error("Location failed", error: someError)
```

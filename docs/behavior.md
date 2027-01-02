# Behavior and limits

Reasons and API limits that are not obvious from the code. What the app does in detail is
described by the code and its tests.

## Location

- Flights are only loaded around the user, or around a saved place that the user has chosen.
  Nothing is requested before the location is known, and there is no fallback location, because it would show flights from the wrong area.
- The app keeps waiting for the location, so flights load as soon as access is granted. After
  10 seconds with access but without a location, it says so. The time the user takes to answer
  the permission dialog does not count.
- Panning or zooming the map sends no request.
- Switching the place removes all flights at once, and a response for the previous place is
  discarded, so that no flight looks as if it was somewhere else.
- Places are stored in `UserDefaults` and never logged. Searching for one sends the search text to
  Apple Maps.

## OpenSky

- `/states/all` works without an account. Anonymous data has a resolution of 10 seconds, so the
  app refreshes at most every 10 seconds without credentials. Shorter intervals would only use
  up the daily limit.
- After a 429 response, no flight request is sent until the time in
  `X-Rate-Limit-Retry-After-Seconds` has passed, or for 60 seconds if it is missing.
- An access token is treated as expired 60 seconds early. After a 401 response it is renewed and
  the request is repeated once.
- States with fewer than 17 values, or without address, callsign or country, are skipped.
- `/tracks/all?icao24=…&time=0` returns the track of the current flight. 404 means that there is
  no track.

## Trails

- Trails of all flights are collected on the device from the normal refreshes and keep the last
  5 minutes, so they cost no extra requests.
- Only selecting a flight loads its complete track. If that fails or returns nothing usable, the
  collected trail is shown.

## Errors

- Error messages say in plain words what is wrong. The technical reason is only in the log.
- An error stays visible until a refresh succeeds, so that it does not flicker with every retry.
- When a refresh fails, the flights that are already loaded stay visible, marked with their age.
  After a restart they come from a file. After one hour they are removed.
- The file with the last flights is in the caches folder and is written at most every 30 seconds.
  It does not contain the location of the user. Instead, only the stored flights within the
  search radius of the current location are shown.
- A selected flight that is missing in new results stays selected with its last values, and the
  details say when it was last received. Gaps in the reception are common.

## Settings and credentials

- Preferences are stored in `UserDefaults`, credentials in the Keychain. Values from the settings
  win over the environment variables `OPENSKY_CLIENT_ID`, `OPENSKY_CLIENT_SECRET` and
  `AVIATIONSTACK_API_KEY`.
- Credentials that an earlier version stored in `UserDefaults` are moved to the Keychain. If the
  Keychain rejects one, the old value is kept and the move is tried again on the next launch.
- `FlightService` gets `ResolvedCredentials`, a plain struct, because `AppSettings` is bound to
  the main actor.
- Without an AviationStack key there is no route. The airline comes from the local
  `AirlineDatabase`.

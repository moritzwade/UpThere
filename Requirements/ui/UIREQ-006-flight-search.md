---
id: UIREQ-006
title: Flight Search
priority: medium
type: feature
status: implemented
tags: [ui, search, list, map]
scenarios:
  - id: SC-UIREQ-006-01
    name: Search by callsign
    given: Flights have been fetched
    when: User enters part of a callsign in the search field
    then: The list and the map only show flights whose callsign contains the text
  - id: SC-UIREQ-006-02
    name: Search by airline name
    given: Flights of an airline in the local airline database have been fetched
    when: User enters part of the airline name
    then: The list and the map only show flights of matching airlines
  - id: SC-UIREQ-006-03
    name: No matching flights
    given: Flights have been fetched
    when: User enters a text that matches no flight
    then: The list shows a "No Results" message
  - id: SC-UIREQ-006-04
    name: Clear search
    given: A search is active
    when: User clears the search field
    then: All flights are shown again
---

# UIREQ-006: Flight Search

## Description

Users can filter the loaded flights by callsign or airline name. The same search applies to the list and the map.

## Source Files

- `UpThere/Models/Flight.swift` — `matches(searchText:)` and `airlineName`
- `UpThere/ViewModels/UpThereViewModel.swift` — `searchText`, `filteredFlights`, `filteredTrails`
- `UpThere/Views/ContentView.swift` — Search fields
- `UpThere/Views/FlightListView.swift` — Filtered list and "No Results" state
- `UpThere/Views/FlightMapView.swift` — Filtered annotations and trails

## Acceptance Criteria

1. The search field is available in the sidebar (split view) and on both tabs (tab view)
2. Matching ignores case and diacritics
3. Spaces are ignored when comparing callsigns ("DLH 441" finds "DLH441")
4. Airline names come from the local `AirlineDatabase`; no API request is made
5. The list title shows the number of matching flights
6. The search text is kept when flights are refreshed

## Edge Cases

- A search text of only spaces shows all flights
- Airlines missing from the local database can only be found by callsign
- Only flights within the search radius can be found

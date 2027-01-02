#!/usr/bin/env bash
#
# ui-tests.sh: run the UI tests in a simulator, with synthetic flights.
#
# They run locally only, not in CI, because macOS runners are scarce.
# SIMULATOR=<UDID> picks the simulator, otherwise an iPhone that is shut down is used.

set -euo pipefail
cd "$(dirname "$0")/.."

SIMULATOR="${SIMULATOR:-$(xcrun simctl list devices available --json | python3 -c '
import json, re, sys
found = []
for runtime, devices in json.load(sys.stdin)["devices"].items():
    match = re.search(r"SimRuntime\.iOS-([\d-]+)$", runtime)
    for device in devices if match else []:
        if device["name"].startswith("iPhone") and device["state"] == "Shutdown":
            found.append(([int(n) for n in match[1].split("-")], device["udid"]))
print(max(found)[1] if found else "")')}"
if [[ -z "$SIMULATOR" ]]; then
    echo "error: no iPhone simulator is shut down, set SIMULATOR=<UDID>" >&2
    exit 1
fi

xcodegen generate --quiet
xcodebuild test -quiet -project UpThere.xcodeproj -scheme UpThereUITests \
    -destination "platform=iOS Simulator,id=$SIMULATOR" \
    -derivedDataPath .build/ui-tests CODE_SIGNING_ALLOWED=NO
echo "ok      ui-tests"

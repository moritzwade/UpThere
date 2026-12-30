#!/usr/bin/env bash
#
# check-local.sh: run all checks on this machine before pushing.
#
# The checks run in parallel and all of them always finish; the exit code is
# non-zero if any failed. A check that takes longer than CHECK_TIMEOUT seconds
# (default 1200) is stopped and counts as failed. Logs: .build/check/<name>.log.

set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

TIMEOUT="${CHECK_TIMEOUT:-1200}"
OUT="$PWD/.build/check"
mkdir -p "$OUT"
NAMES=()
PIDS=()

limited() {
    "$@" &
    local pid=$! waited=0
    while kill -0 "$pid" 2>/dev/null; do
        if ((waited >= TIMEOUT)); then
            echo "error: stopped after $TIMEOUT seconds"
            pkill -P "$pid" 2>/dev/null
            kill "$pid" 2>/dev/null
            wait "$pid" 2>/dev/null
            return 124
        fi
        sleep 1
        waited=$((waited + 1))
    done
    wait "$pid"
}

# start <name> <command…>
start() {
    local name="$1"
    shift
    limited "$@" > "$OUT/$name.log" 2>&1 &
    NAMES+=("$name")
    PIDS+=("$!")
}

# --- Checks of this project: one `start` line each -------------------------
if ! xcodegen generate > "$OUT/xcodegen.log" 2>&1; then
    echo "error: xcodegen failed or is not installed (brew install xcodegen)" >&2
    exit 1
fi

# SIMULATOR=<UDID> picks the simulator. Otherwise use an iPhone that is shut down,
# with the newest iOS, so that simulators of other agents are left alone.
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

# Separate derived data: parallel builds must not share one.
start tests-ios xcodebuild test -project UpThere.xcodeproj -scheme UpThere \
    -destination "platform=iOS Simulator,id=$SIMULATOR" \
    -derivedDataPath "$OUT/derived-ios" CODE_SIGNING_ALLOWED=NO
start tests-macos xcodebuild test -project UpThere.xcodeproj -scheme UpThereMac \
    -destination 'platform=macOS' \
    -derivedDataPath "$OUT/derived-macos" CODE_SIGNING_ALLOWED=NO
# ---------------------------------------------------------------------------

if [[ ${#NAMES[@]} -eq 0 ]]; then
    echo "error: no checks are defined in $0" >&2
    exit 1
fi

status=0
for i in "${!PIDS[@]}"; do
    if wait "${PIDS[$i]}"; then
        echo "ok      ${NAMES[$i]}"
    else
        status=1
        echo "FAILED  ${NAMES[$i]}  (.build/check/${NAMES[$i]}.log)"
        tail -n 15 "$OUT/${NAMES[$i]}.log" | sed 's/^/        /'
    fi
done
exit "$status"

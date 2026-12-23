#!/usr/bin/env bash
set -euo pipefail

# Launch the Garmin Connect IQ Simulator (if not already running) and push/run a .prg via monkeydo.
# Usage:
#   ./scripts/sim.sh <prg_file> [device_id] [monkeydo_args...]
# Examples:
#   ./scripts/sim.sh bin/QiblaPoint_fr965.prg fr965
#   ./scripts/sim.sh bin/QiblaPoint_fr965_test.prg fr965 -t
# Environment overrides:
#   CONNECTIQ_SDK   Path to Connect IQ SDK directory (containing bin/monkeydo)

if [[ $# -lt 1 ]]; then
    echo "Usage: $0 <prg_file> [device_id] [monkeydo_args...]" >&2
    exit 1
fi

PRG_FILE="$1"
DEVICE="${2:-fr965}"
shift
if [[ $# -ge 1 ]]; then
    shift
fi

if [[ ! -f "$PRG_FILE" ]]; then
    echo "ERROR: Built .prg not found at '${PRG_FILE}'." >&2
    exit 1
fi

find_sdk_bin() {
    if [[ -n "${CONNECTIQ_SDK:-}" && -x "${CONNECTIQ_SDK}/bin/monkeydo" ]]; then
        echo "${CONNECTIQ_SDK}/bin"
        return
    fi
    if command -v monkeydo >/dev/null 2>&1; then
        dirname "$(command -v monkeydo)"
        return
    fi
    local latest_sdk=""
    if [[ -d "${HOME}/.Garmin/ConnectIQ/Sdks" ]]; then
        latest_sdk="$(ls -d "${HOME}/.Garmin/ConnectIQ/Sdks"/connectiq-sdk-* 2>/dev/null | sort -V | tail -n 1 || true)"
    elif [[ -d "${HOME}/Library/Application Support/Garmin/ConnectIQ/Sdks" ]]; then
        latest_sdk="$(ls -d "${HOME}/Library/Application Support/Garmin/ConnectIQ/Sdks"/connectiq-sdk-* 2>/dev/null | sort -V | tail -n 1 || true)"
    fi
    if [[ -n "$latest_sdk" && -x "${latest_sdk}/bin/monkeydo" ]]; then
        echo "${latest_sdk}/bin"
        return
    fi
    echo ""
}

SDK_BIN="$(find_sdk_bin)"
if [[ -z "$SDK_BIN" ]]; then
    echo "ERROR: monkeydo not found. Install the Garmin Connect IQ SDK or set CONNECTIQ_SDK." >&2
    exit 1
fi

is_sim_running() {
    if [[ "$(uname)" == "Darwin" ]]; then
        pgrep -f "ConnectIQ.app" >/dev/null 2>&1
    else
        pgrep -x simulator >/dev/null 2>&1
    fi
}

wait_for_sim() {
    local attempts=30
    while [[ $attempts -gt 0 ]]; do
        if is_sim_running; then
            # Simulator listens on TCP port 1234 (or 1235-1238) once ready for monkeydo
            if command -v ss >/dev/null 2>&1; then
                if ss -tln 2>/dev/null | grep -qE ':(123[4-8])\b'; then
                    return 0
                fi
            elif command -v lsof >/dev/null 2>&1; then
                if lsof -iTCP:1234-1238 -sTCP:LISTEN >/dev/null 2>&1; then
                    return 0
                fi
            else
                sleep 2
                return 0
            fi
        fi
        sleep 0.5
        attempts=$((attempts - 1))
    done
    return 1
}

if ! is_sim_running; then
    echo "Starting Garmin Connect IQ Simulator (${SDK_BIN}/connectiq)..."
    nohup "${SDK_BIN}/connectiq" >/dev/null 2>&1 &
    if ! wait_for_sim; then
        echo "WARNING: Simulator did not report listening port within timeout; attempting monkeydo anyway..." >&2
    fi
fi

echo "Running ${SDK_BIN}/monkeydo ${PRG_FILE} ${DEVICE} $*"

IS_TEST=false
for arg in "$@"; do
    if [[ "$arg" == "-t" ]]; then
        IS_TEST=true
        break
    fi
done

if [[ "$IS_TEST" == "true" ]]; then
    TMP_LOG="$(mktemp)"
    trap 'rm -f "$TMP_LOG"' EXIT
    set +e
    "${SDK_BIN}/monkeydo" "$PRG_FILE" "$DEVICE" "$@" 2>&1 | tee "$TMP_LOG"
    MONKEYDO_EXIT=${PIPESTATUS[0]}
    set -e

    # Connect IQ SDK's monkeydo -t can return exit code 1 even when all tests pass.
    # Determine pass/fail authoritatively from the test runner summary.
    if grep -qE '^PASSED \(passed=[1-9][0-9]*, failed=0, errors=0\)' "$TMP_LOG"; then
        exit 0
    fi
    if [[ $MONKEYDO_EXIT -eq 0 ]]; then
        exit 1
    fi
    exit "$MONKEYDO_EXIT"
else
    "${SDK_BIN}/monkeydo" "$PRG_FILE" "$DEVICE" "$@"
fi

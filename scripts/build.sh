#!/usr/bin/env bash
set -euo pipefail

# Build QiblaPoint .prg for a single Garmin device (default: fr965)
# Usage:
#   ./scripts/build.sh [device_id] [--release] [--test]
# Environment overrides:
#   CONNECTIQ_SDK   Path to Connect IQ SDK directory (containing bin/monkeyc)
#   DEVELOPER_KEY   Path to PKCS#8 DER developer signing key

DEVICE="${1:-fr965}"
RELEASE_FLAG=""
TEST_FLAG=""
OPT_FLAG="-O 2"
OUT_SUFFIX=""

for arg in "$@"; do
    case "$arg" in
        --release)
            RELEASE_FLAG="-r"
            OUT_SUFFIX="_release"
            ;;
        --test)
            TEST_FLAG="-t"
            OPT_FLAG=""
            OUT_SUFFIX="_test"
            ;;
    esac
done

find_monkeyc() {
    if [[ -n "${CONNECTIQ_SDK:-}" && -x "${CONNECTIQ_SDK}/bin/monkeyc" ]]; then
        echo "${CONNECTIQ_SDK}/bin/monkeyc"
        return
    fi
    if command -v monkeyc >/dev/null 2>&1; then
        command -v monkeyc
        return
    fi
    local latest_sdk=""
    if [[ -d "${HOME}/.Garmin/ConnectIQ/Sdks" ]]; then
        latest_sdk="$(ls -d "${HOME}/.Garmin/ConnectIQ/Sdks"/connectiq-sdk-* 2>/dev/null | sort -V | tail -n 1 || true)"
    elif [[ -d "${HOME}/Library/Application Support/Garmin/ConnectIQ/Sdks" ]]; then
        latest_sdk="$(ls -d "${HOME}/Library/Application Support/Garmin/ConnectIQ/Sdks"/connectiq-sdk-* 2>/dev/null | sort -V | tail -n 1 || true)"
    fi
    if [[ -n "$latest_sdk" && -x "${latest_sdk}/bin/monkeyc" ]]; then
        echo "${latest_sdk}/bin/monkeyc"
        return
    fi
    echo ""
}

MONKEYC="$(find_monkeyc)"
if [[ -z "$MONKEYC" ]]; then
    echo "ERROR: monkeyc not found. Install the Garmin Connect IQ SDK or set CONNECTIQ_SDK." >&2
    exit 1
fi

DEV_KEY="${DEVELOPER_KEY:-}"
if [[ -z "$DEV_KEY" ]]; then
    for candidate in "./developer_key.der" "${HOME}/.Garmin/developer_key.der" "${HOME}/.Garmin/keys/developer_key.der"; do
        if [[ -f "$candidate" ]]; then
            DEV_KEY="$candidate"
            break
        fi
    done
fi

if [[ -z "$DEV_KEY" || ! -f "$DEV_KEY" ]]; then
    echo "ERROR: Developer signing key not found." >&2
    echo "Generate one with: make keygen  (or set DEVELOPER_KEY=/path/to/developer_key.der)" >&2
    exit 1
fi

mkdir -p bin
OUT_FILE="bin/QiblaPoint_${DEVICE}${OUT_SUFFIX}.prg"

echo "Building ${OUT_FILE} using ${MONKEYC}..."
# shellcheck disable=SC2086
"$MONKEYC" \
    -o "$OUT_FILE" \
    -f monkey.jungle \
    -y "$DEV_KEY" \
    -d "$DEVICE" \
    -l 3 -w $RELEASE_FLAG $TEST_FLAG $OPT_FLAG

ls -lh "$OUT_FILE"

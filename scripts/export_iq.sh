#!/usr/bin/env bash
set -euo pipefail

# Export a signed multi-device .iq package ready for Garmin Connect IQ Store upload.
# Usage:
#   ./scripts/export_iq.sh [output_path]
# Environment overrides:
#   CONNECTIQ_SDK   Path to Connect IQ SDK directory
#   DEVELOPER_KEY   Path to permanent PKCS#8 DER signing key (KEEP SAFE!)

OUT_FILE="${1:-bin/QiblaPoint.iq}"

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
    echo "Run 'make keygen' or set DEVELOPER_KEY=/path/to/developer_key.der" >&2
    exit 1
fi

mkdir -p "$(dirname "$OUT_FILE")"

echo "Exporting multi-device Connect IQ Store package: ${OUT_FILE}..."
"$MONKEYC" \
    -e \
    -r \
    -o "$OUT_FILE" \
    -f monkey.jungle \
    -y "$DEV_KEY" \
    -l 3 -w -O 2

ls -lh "$OUT_FILE"
echo "Ready for upload to https://apps.garmin.com/developer/upload"

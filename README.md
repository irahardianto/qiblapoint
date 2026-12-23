<p align="center">
  <img src="store/hero_1440x720.png" alt="QiblaPoint — Instant, offline Qibla direction for Garmin watches" width="100%" />
</p>

<h1 align="center">QiblaPoint</h1>

<p align="center">
  <strong>Instant, 100% offline Qibla compass with haptic lock &amp; on-demand companion prayer times for Garmin Connect IQ watches.</strong>
</p>

<p align="center">
  <a href="https://github.com/irahardianto/qiblapoint/actions/workflows/ci.yml"><img src="https://github.com/irahardianto/qiblapoint/actions/workflows/ci.yml/badge.svg" alt="CI Status" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-10b981.svg" alt="MIT License" /></a>
  <img src="https://img.shields.io/badge/Connect%20IQ-API%203.2%2B-0f172a.svg" alt="Connect IQ API 3.2+" />
  <img src="https://img.shields.io/badge/devices-97%20Garmin%20models-e8b931.svg" alt="97 Garmin Models" />
  <a href="https://irahardianto.github.io/qiblapoint/privacy-policy.html"><img src="https://img.shields.io/badge/privacy-100%25%20offline-10b981.svg" alt="100% Offline Privacy Policy" /></a>
</p>

---

## Why QiblaPoint?

**QiblaPoint** is a minimalist, high-contrast Qibla compass built for everyday prayer on Garmin AMOLED and MIP watches. Unlike apps that run background services, drain battery, or request internet access and personal profile data, QiblaPoint runs **entirely offline** and declares **only** the two permissions strictly required: `Positioning` (GPS) and `Sensor` (onboard compass).

### Highlights

- **Qibla First, Prayer Times as a Bonus** — Opens straight into a crisp, uncluttered Qibla compass. Swipe or press `UP`/`DOWN` to view full telemetry (Page 2) or today's 5 daily prayer times (Page 3).
- **Instant Indoor Startup** — Caches your last valid GPS fix locally in `Application.Storage`, so QiblaPoint points immediately inside mosques, hotels, offices, and airports before satellites lock.
- **Smooth, Precision Compass** — Circular low-pass filtering eliminates needle jitter and `0°`/`360°` wrap-around flicker, paired with a live gold turn-guide arc showing which way to rotate your wrist.
- **Visual & Haptic Lock** — Within `±2°` of the Qibla (with `±3.5°` release hysteresis), the dial transitions from gold to emerald green and triggers a gentle vibration tap (toggleable in Menu).
- **Offline On-Demand Prayer Times** — Calculates Fajr, Dhuhr, Asr, Maghrib, and Isha strictly on demand using your watch clock and cached coordinates with zero background tasks. Supports 6 global methods (**MWL**, **ISNA**, **Egypt**, **Umm al-Qura**, **Karachi**, **KEMENAG / MUIS**), **Standard** and **Hanafi** Asr, high-latitude fallback, and automatic 12h/24h formatting.
- **Battery-Smart GPS** — Automatically powers down the GPS radio as soon as a usable fix is acquired (or after a 90-second indoor timeout).
- **Zero-Battery Glance Widget** — Shows Qibla bearing, distance to Makkah, and next upcoming prayer in your watch Glance carousel using zero GPS or compass power.
- **Graceful Edge-Case Handling** — Detects when you are inside Masjid al-Haram (within 0.5 km of the Kaaba) and automatically falls back to True-North Bearing Mode if a compass reading is unavailable.

---

## Screenshots

| Aligned Lock | Turn Guide | Details & Telemetry | Prayer Times | Glance Widget |
| :---: | :---: | :---: | :---: | :---: |
| ![Aligned](store/screenshots/01_aligned.png) | ![Guiding](store/screenshots/02_guiding.png) | ![Details](store/screenshots/03_details.png) | ![Prayers](store/screenshots/05_prayers.png) | ![Glance](store/screenshots/04_glance.png) |

---

## Watch Controls

| Action | 5-Button Watch (`fr965`, `fenix`, etc.) | Touchscreen Watch (`venu`, `vivoactive`, etc.) |
| :--- | :--- | :--- |
| **Switch pages** (Compass / Details / Prayers) | `UP` / `DOWN` | Swipe Up / Down |
| **Refresh GPS** (on Compass / Details) | `START` / `SELECT` | Tap screen |
| **Configure Prayer Method & Asr** (on Prayers) | `START` / `SELECT` | Tap screen |
| **Open Settings Menu** | Hold `UP` (`MENU`) | Hold / Menu button |

---

## Privacy & Minimal Permissions

QiblaPoint collects **zero personal data** and makes **zero network requests**.

- **Declared permissions in [`manifest.xml`](manifest.xml):** `Positioning` and `Sensor` only (enforced automatically by CI).
- **Never requested:** `Communications`, `UserProfile`, `Background`, analytics, ads, or third-party SDKs.
- **Live Privacy Policy:** [https://irahardianto.github.io/qiblapoint/privacy-policy.html](https://irahardianto.github.io/qiblapoint/privacy-policy.html) (source: [`docs/privacy-policy.html`](docs/privacy-policy.html)).

---

## Supported Devices

QiblaPoint targets **`minApiLevel="3.2.0"`** across **97 color Garmin watch models** — including Forerunner (`fr970`, `fr965`, `fr955`, `fr265`, `fr255`, `fr165`, ...), fēnix (`6`–`9` & Solar/Pro), epix, Enduro, Venu (`1`–`4`, `Sq 2`, `X1`), vívoactive (`4`–`6`), Instinct AMOLED, MARQ, Approach, Descent, and D2.

See the full compatibility table in [`docs/DEVICE_MATRIX.md`](docs/DEVICE_MATRIX.md).

---

## Development & Building

### Prerequisites

1. **Garmin Connect IQ SDK** (`9.x` or compatible) via the [Connect IQ SDK Manager](https://developer.garmin.com/connect-iq/sdk/).
2. **Python 3** (for mathematical verification and secret scanning) and **OpenSSL** (for generating a local signing key).
3. *(Optional)* **VS Code** with the official Garmin **Monkey C** extension (`garmin.monkey-c`).

### Quick Start

```bash
# 1. Clone the repository and enable the local pre-commit secret guard
git clone https://github.com/irahardianto/qiblapoint.git
cd qiblapoint
make install-hooks

# 2. Generate a local 4096-bit RSA developer signing key (stored OUTSIDE the repo at ~/.Garmin/developer_key.der)
make keygen

# 3. Verify spherical trigonometry & astronomical prayer math (no SDK required)
make test-math

# 4. Run Monkey C unit & integration tests in the Connect IQ Simulator
make test DEVICE=fr965

# 5. Build and launch interactively in the Connect IQ Simulator
make sim DEVICE=fr965
```

### Common Make Targets

| Command | Description |
| :--- | :--- |
| `make install-hooks` | Activate `.githooks/pre-commit` to block secrets/keys before every commit |
| `make check-secrets` | Scan all tracked files for signing keys, `.env` files, tokens, and secrets |
| `make keygen` | Generate a 4096-bit RSA PKCS#8 DER key at `~/.Garmin/developer_key.der` |
| `make build DEVICE=fr965` | Compile a debug `.prg` with strict type checking (`-l 3 -w`) |
| `make release DEVICE=fr965` | Compile an optimized sideload-ready release `.prg` |
| `make sim DEVICE=fr965` | Build and launch in the Connect IQ Simulator |
| `make test DEVICE=fr965` | Run all 24 Monkey C unit & integration tests in the Simulator |
| `make test-matrix` | Run the full test suite across representative watch geometries (`fr965`, `fenix7`, `vivoactive4s`, `venusq2`) |
| `make test-math` | Run independent Python geodesy & astronomical prayer-time checks |
| `make export` | Build signed multi-device store bundle at `bin/QiblaPoint.iq` |
| `make clean` | Remove build outputs in `bin/` |

For sideloading and Garmin Connect IQ Store publishing steps, see [`docs/SUBMISSION_GUIDE.md`](docs/SUBMISSION_GUIDE.md).

---

## Architecture

```text
source/
├── QiblaPointApp.mc        # AppBase entry point (lazy foreground init; zero-power Glance)
├── QiblaState.mc           # GPS lifecycle, circular compass smoothing, hysteresis, prayer cache
├── QiblaMath.mc            # Pure spherical-trigonometry bearing, Haversine distance, formatting
├── PrayerMath.mc           # Pure astronomical prayer-time solver (6 methods + Standard/Hanafi)
├── QiblaStorage.mc         # Offline local persistence (Application.Storage)
├── QiblaUi.mc              # Resolution-independent vector helpers & AMOLED/MIP color tokens
├── QiblaCompassView.mc     # Page 1: Live Qibla compass dial, turn-guide arc & alignment lock
├── QiblaDetailsView.mc     # Page 2: Exact bearing, distance, heading, coordinates & fix telemetry
├── QiblaPrayerTimesView.mc # Page 3: Today's 5 daily prayer times & next-prayer countdown
├── QiblaGlanceView.mc      # Ultra-lightweight Glance carousel widget with auto-marquee
├── QiblaDelegate.mc        # Unified 5-button & touchscreen navigation delegate
└── QiblaMenuDelegate.mc    # Native Menu2 settings drawer (GPS refresh, haptic, prayer method/Asr)

tests/
├── QiblaMathTest.mc        # Spherical geodesy, cardinal directions, Kaaba & antipode edge cases
├── PrayerMathTest.mc       # Astronomical verification across latitudes, dates, and schools
├── QiblaStateTest.mc       # Deterministic state-machine, smoothing, hysteresis & timeout tests
├── QiblaStorageTest.mc     # On-watch local storage round-trip tests
└── QiblaIntegrationTest.mc # End-to-end view & lifecycle integration tests
```

---

## Security & Secret Protection

Your Garmin Connect IQ **developer signing key** (`developer_key.der`) is permanently tied to your store listing and must **never** be committed to git. This repository enforces multiple layers of protection:

1. **Out-of-tree key storage:** `make keygen` writes your signing key to `~/.Garmin/developer_key.der` (`chmod 600`), outside the repository.
2. **Hardened `.gitignore`:** Blocks `*.der`, `*.pem`, `*.key`, `*.p12`, `*.pfx`, `*.jks`, `.env*`, credentials files, and signed `.iq`/`.prg` binaries.
3. **Local pre-commit hook (`.githooks/pre-commit`):** Enabled via `make install-hooks`, running [`scripts/check_secrets.py`](scripts/check_secrets.py) against staged git blobs on every commit — blocking forbidden filenames, PEM blocks, cloud/API tokens, hardcoded credentials, and even renamed binary DER private keys.
4. **CI secret & permission guard:** [`.github/workflows/ci.yml`](.github/workflows/ci.yml) runs `scripts/check_secrets.py --all`, verifies minimal permissions in `manifest.xml`, and compiles with a throwaway ephemeral signing key generated per run and removed immediately after build.
5. **GitHub Secret Scanning & Push Protection:** Enabled on the GitHub repository to reject accidental token pushes at the remote.

---

## License

Released under the [MIT License](LICENSE). Copyright &copy; 2026 Ichsan Rahardianto.

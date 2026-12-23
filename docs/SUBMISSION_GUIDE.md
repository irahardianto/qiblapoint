# Garmin Connect IQ Store Submission Guide — QiblaPoint

Everything you need to build, test on your **Garmin Forerunner 965**, and publish **QiblaPoint** to the official Garmin Connect IQ Store.

---

## 1. Prerequisites & Developer Setup

### A. Garmin Developer Account
1. Go to [developer.garmin.com/connect-iq](https://developer.garmin.com/connect-iq/) and sign in with your Garmin account.
2. Accept the Connect IQ Developer Agreement.

### B. Install Connect IQ SDK Manager & VS Code Extension
1. Download the **Garmin Connect IQ SDK Manager** from [developer.garmin.com/connect-iq/sdk](https://developer.garmin.com/connect-iq/sdk/).
   - **Linux note:** If your distro no longer ships `webkit2gtk-4.0`, use the community AppImage wrapper (`pcolby/connectiq-sdk-manager`) or `connect-iq-sdk-manager-cli` (`go install github.com/lindell/connect-iq-sdk-manager-cli@latest`).
2. Inside the SDK Manager:
   - Download the latest **Connect IQ SDK** (e.g. `9.3.1` or newer).
   - Download the **Device** profiles (at minimum `Forerunner 965`, or click **Download All** before exporting the multi-device `.iq` store package).
3. Install **Visual Studio Code** + the official **Monkey C** extension by Garmin (`garmin.monkey-c`).

### C. Generate & Back Up Your Permanent Developer Signing Key
Every Connect IQ app must be signed with a **4096-bit RSA PKCS#8 DER** private key.

```bash
make keygen
```

This creates `~/.Garmin/developer_key.der` (with `chmod 600`).

> **CRITICAL:** Back up `developer_key.der` in your password manager or encrypted cloud backup!
> Garmin ties your Connect IQ Store listing to the public key of this file. **If you lose it, you can never publish updates to your existing app listing.** Never commit this key to git (it is already in `.gitignore`).

---

## 2. Verify Math, Unit Tests & Simulator

### A. Run the Independent Geodesy Verification
```bash
make test-math
```

### B. Run Monkey C Unit Tests in the Simulator
Compile and execute all 5 Monkey C test suites (`tests/QiblaMathTest.mc`, `tests/QiblaStateTest.mc`, `tests/QiblaStorageTest.mc`, `tests/QiblaIntegrationTest.mc`, and `tests/PrayerMathTest.mc`) — `make test` automatically locates the Connect IQ SDK, launches the simulator if needed, and runs `monkeydo -t`:
```bash
make test DEVICE=fr965
```
All 23 tests should print `PASS` and the runner should end with `PASSED (passed=23, failed=0, errors=0)`.

### C. Interactive Simulator Verification (FR965 + Other Watches)
1. Build and launch on `fr965`:
   ```bash
   make sim DEVICE=fr965
   ```
2. In the Simulator menu, test all real-world scenarios:
   - **GPS Simulation:** `Simulation > Activity Data` or `Simulation > Fit Data > Simulate Data` (or `Simulation > GPS` -> set a known city like Jakarta `-6.2088, 106.8456` or New York `40.7128, -74.0060`). Verify the Qibla bearing (`295°` for Jakarta, `58°` for NYC).
   - **Compass Rotation:** `Simulation > Sensor Data` -> drag the **Heading** slider across `0°–360°`. Verify smooth rotation, gold turn-guide arc, and emerald alignment lock + vibration within `±2°` (released beyond `±3.5°`).
   - **Glance Preview:** `Settings > Glance View` -> verify `"QIBLAPOINT · 295 WNW / 7,920 km"` renders cleanly.
   - **Details Screen:** Press `UP` or `DOWN` (or swipe) -> verify exact bearing, distance, coordinates, GPS status, and calibration tip.
   - **Menu:** Hold `UP` (Menu) -> test `Refresh GPS`, `Vibrate on Align` toggle, and `Details & Tips`.
   - **Additional Screen Shapes:** Test on `fenix7` (260×260 MIP), `fr165` (390×390 AMOLED), and `venusq2` (320×360 Rectangle) to confirm responsive scaling.

---

## 3. Sideload onto Your Forerunner 965 (Real-Hardware Test!)

Before uploading to the public store, test the release binary directly on your **Garmin Forerunner 965**:

```bash
make release DEVICE=fr965
```

1. Connect your Forerunner 965 to your computer via USB.
   - *Note (Linux/macOS):* The FR965 uses MTP (`Garmin Forerunner 965`). On Linux, mount via your file manager (Nautilus/Dolphin) or `gio`/`jmtpfs`; on macOS, use **OpenMTP** or **Android File Transfer**.
2. Copy `bin/QiblaPoint_fr965_release.prg` into `Internal Storage/GARMIN/Apps/` (you can rename it `QiblaPoint.prg`).
3. Safely eject your watch.
4. Open the **Apps / Activities** list on your FR965 -> launch **QiblaPoint** (and add **QiblaPoint** to your Glance widget carousel to verify Glance mode!).
5. Walk outdoors once to confirm GPS auto-locks and turns off GPS automatically, then step indoors and reopen **QiblaPoint** to confirm instant cached startup!

---

## 4. Host Your Privacy Policy URL (Free via GitHub Pages)

Because QiblaPoint declares the `Positioning` permission, Garmin requires a public **Privacy Policy URL** during store submission. We already created a clean, responsive page at [`docs/privacy-policy.html`](privacy-policy.html).

1. Push this repository to GitHub.
2. Open your repo **Settings -> Pages**.
3. Under **Build and deployment -> Source**, select **Deploy from a branch**, pick `main` and folder `/docs`, and click **Save**.
4. Your live Privacy Policy URL will be:
   `https://<your-github-username>.github.io/<repo-name>/privacy-policy.html`

---

## 5. Export the Multi-Device `.iq` Store Package

Make sure all target device profiles in `manifest.xml` are downloaded in Garmin SDK Manager (or open the project in VS Code -> `Monkey C: Edit Products` to prune/add any newly launched Garmin watch!).

Then export the release `.iq` bundle:

```bash
make export
```
*(Or in VS Code Command Palette: `Monkey C: Export Project` -> select `bin/QiblaPoint.iq`.)*

Verify `bin/QiblaPoint.iq` was generated with zero errors.

---

## 6. Upload to the Garmin Connect IQ Store

1. Visit **[apps.garmin.com/developer/upload](https://apps.garmin.com/developer/upload)** and sign in.
2. Upload **`bin/QiblaPoint.iq`**.
3. Once Garmin validates the `.iq` manifest and binaries, fill out the store listing using [`store/STORE_LISTING.md`](../store/STORE_LISTING.md):
   - **App Name:** `QiblaPoint`
   - **Category:** `Navigation` (or `Tools & Utilities`)
   - **Description & What's New:** Copy-paste from `store/STORE_LISTING.md`
   - **Privacy Policy URL:** Paste your live GitHub Pages URL from Step 4
4. Upload Store Graphics:
   - **App Icon (500×500):** `store/app_icon_500x500.png`
   - **Hero Image (1440×720):** `store/hero_1440x720.png`
   - **Screenshots:** Upload `store/screenshots/01_aligned.png`, `02_guiding.png`, `03_details.png`, `04_glance.png` *(or replace/supplement with real screenshots captured from the Connect IQ Simulator via `File > Save Screenshot` — all pre-generated screenshots are under 30 KB, well under Garmin's ~150 KB size limit)*.
5. Click **Submit for Approval**.

---

## 7. Garmin App Review Checklist (Pass on First Try!)

- [x] Unique 32-hex UUID in `manifest.xml` (`c4e8a9b27f314d609a5c2e8f1b73d409`)
- [x] Strictly minimal permissions (`Positioning` + `Sensor` only — no unjustified permissions)
- [x] Zero Garmin trademark misuse in app name (`QiblaPoint` does not claim Garmin endorsement)
- [x] Compiled with strict `-l 3 -w -r -O 2` (zero crashes, zero null dereferences, GPS auto-off prevents battery drain)
- [x] 500×500 sRGB App Icon with ≥ 10px safe padding (`store/app_icon_500x500.png`)
- [x] 1440×720 sRGB Hero Banner (`store/hero_1440x720.png`)
- [x] Lightweight screenshots (< 150 KB each) matching actual watch UI
- [x] Live Privacy Policy URL hosted before clicking Submit

### Review Timeline & Post-Launch Updates
- While pending review (typically 1–3 business days), you can preview and install the store build on your own Forerunner 965 directly via the Connect IQ mobile app.
- Whenever Garmin launches a brand-new watch model, simply download the new device in SDK Manager, add its `<iq:product id="..."/>` in `manifest.xml` (or via VS Code `Monkey C: Edit Products`), run `make export`, and upload the updated `.iq` package using the **same `developer_key.der`**.

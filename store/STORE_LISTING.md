# Garmin Connect IQ Store Listing Copy — QiblaPoint

Copy-paste ready metadata for uploading **QiblaPoint** at [apps.garmin.com/developer/upload](https://apps.garmin.com/developer/upload).

---

## App Details

- **App Name**: `QiblaPoint`
- **Category**: `Navigation` *(or `Tools & Utilities`)*
- **Pricing**: `Free`
- **Language**: `English`
- **Keywords / Tags**: `qiblapoint, qibla, kibla, kiblat, prayer, prayer times, salah, sholat, adhan, islam, muslim, compass, makkah, mecca, kaaba, direction, offline`

---

## Short Description (Tagline)

Instant, offline Qibla direction with haptic lock & companion prayer times.

---

## Full Description (Copy-Paste Ready)

**QiblaPoint** is a minimalist, precision Qibla compass with on-demand companion prayer times built for everyday prayer on Garmin AMOLED and MIP watches—engineered to point you straight to the Qibla with speed and clarity.

Unlike cluttered or unreliable apps that run background services, drain battery, or request internet access and personal profile data, **QiblaPoint** works **100% offline** and requests **only** the two permissions strictly required: GPS location and the onboard compass sensor.

### Key Features
- **Qibla First, Prayer Times as a Bonus**: Opens straight to a crisp, uncluttered Qibla compass—with your next prayer (`Next: Asr 15:16`) shown on the Glance widget and Details screen, plus a dedicated 3rd page with today's 5 daily prayer times.
- **Instant Indoor Startup**: Locally caches your last GPS fix on your watch so QiblaPoint opens and points to the Qibla immediately inside mosques, hotels, offices, and airports—even before satellites lock.
- **Smooth, Precision Compass**: Circular low-pass filtering eliminates needle jitter and 0°/360° wrap-around flicker. A live turn-guide arc shows which way to rotate your wrist.
- **Visual & Haptic Lock**: When you face within ±2° of the Qibla, the dial shifts from gold to emerald green and gives a gentle vibration tap (toggleable in Menu).
- **Offline On-Demand Prayer Times**: Computes Fajr, Dhuhr, Asr, Maghrib, and Isha strictly on demand using your watch clock and cached coordinates—with zero background tasks or battery drain. Supports 6 calculation methods (**MWL**, **ISNA**, **Egypt**, **Umm al-Qura**, **Karachi**, **KEMENAG / MUIS**), **Standard** and **Hanafi** Asr, high-latitude fallback, and automatic 12h/24h watch format.
- **Battery-Smart GPS**: Automatically powers down the GPS radio the moment a usable satellite fix is acquired (and stops automatically after 90 seconds indoors).
- **Zero-Battery Glance View**: Quickly view your Qibla bearing, distance to Makkah, and next prayer from your watch's Glance carousel with zero GPS, sensor, or background drain.
- **Details & Calibration Screen**: Check exact bearing, distance to Makkah (km or mi matching your watch settings), next prayer, GPS coordinates, fix age, and compass calibration reminders.
- **At-Kaaba & Fallback Support**: Gracefully detects when you are in Masjid al-Haram, and falls back to True-North bearing mode if a compass sensor is temporarily unavailable.

### Simple Controls
- **SELECT / Tap**: Refresh GPS location
- **UP / DOWN / Swipe**: Switch between Compass, Details, and Prayer Times
- **MENU (Hold UP)**: Refresh GPS, open Prayer Times / Details, toggle Vibrate on Align, choose Prayer Method (MWL, ISNA, Egypt, Umm al-Qura, Karachi, KEMENAG/MUIS), toggle Hanafi Asr

### Privacy & Minimal Permissions
QiblaPoint is completely offline and collects zero data:
- **GPS Location (`Positioning`)**: Used solely on-watch to calculate the great-circle Qibla bearing, distance to the Kaaba, and today's prayer times.
- **Sensor Data (`Sensor`)**: Used solely to read the watch's onboard compass heading while the app is open.
- **No Internet (`Communications`)**: Your location never leaves your watch.
- **No User Profile, No Background Drain, No Ads, No Analytics.**

### Compass Accuracy Tip
Hold your watch flat and away from strong magnets, metal tables, or magnetic watch bands. If the needle drifts, move your wrist slowly in a figure-8 motion to recalibrate your Garmin compass.

---

## What's New (v1.1.0)

- Added companion offline **Prayer Times** (Fajr, Dhuhr, Asr, Maghrib, Isha) calculated strictly on demand using the watch clock and cached coordinates — zero background drain!
- Glance widget and Details screen now show the next upcoming prayer (`Next: Asr 15:16`) alongside Qibla bearing & distance
- New 3rd page with today's 5 daily prayer times, active next-prayer highlight, and live countdown
- Added Menu settings for 6 global calculation methods (MWL, ISNA, Egypt, Umm al-Qura, Karachi, KEMENAG / MUIS) and Standard vs Hanafi Asr
- Permissions remain strictly `Positioning` + `Sensor` only (100% offline, zero background services)

---

## Store Assets Checklist

| Asset | File in Repo | Dimensions | Status |
| :--- | :--- | :--- | :--- |
| App Icon | [`store/app_icon_500x500.png`](app_icon_500x500.png) | 500 × 500 px (sRGB, 16px padding) | Ready |
| Hero Image | [`store/hero_1440x720.png`](hero_1440x720.png) | 1440 × 720 px (sRGB) | Ready |
| Screenshot 1 (Aligned) | [`store/screenshots/01_aligned.png`](screenshots/01_aligned.png) | 454 × 454 px | Ready |
| Screenshot 2 (Guiding) | [`store/screenshots/02_guiding.png`](screenshots/02_guiding.png) | 454 × 454 px | Ready |
| Screenshot 3 (Details) | [`store/screenshots/03_details.png`](screenshots/03_details.png) | 454 × 454 px | Ready |
| Screenshot 4 (Glance) | [`store/screenshots/04_glance.png`](screenshots/04_glance.png) | 454 × 150 px | Ready |
| Screenshot 5 (Prayers) | [`store/screenshots/05_prayers.png`](screenshots/05_prayers.png) | 454 × 454 px | Ready |
| Privacy Policy URL | [`docs/privacy-policy.html`](../docs/privacy-policy.html) | GitHub Pages ready | Host before upload |

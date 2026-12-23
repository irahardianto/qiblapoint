# Privacy Policy for QiblaPoint

**Effective Date:** December 2026  
**Application:** QiblaPoint (Garmin Connect IQ Watch App)

## Summary

**QiblaPoint does not collect, store externally, share, sell, or transmit any personal data.**  
The application operates **100% offline** on your Garmin watch and does not request network or internet permissions.

## Permissions Used & Why

QiblaPoint requests only the two permissions strictly necessary to point toward the Qibla:

1. **GPS Location (`Positioning`)**
   - **Purpose:** Used exclusively on your watch to compute the great-circle bearing and distance from your current coordinates to the Kaaba in Makkah (`21.422487° N, 39.826206° E`), as well as on-demand daily prayer times when you open the app or view the Glance widget.
   - **Local Storage:** Your most recent valid latitude, longitude, fix timestamp, and calculation preferences are saved locally in your watch's private on-device application storage (`Application.Storage`) so the app can open instantaneously indoors.
   - **Transmission:** None. Your coordinates never leave your watch.

2. **Sensor Data (`Sensor`)**
   - **Purpose:** Used exclusively while the app is open to read your watch's onboard compass/magnetometer heading so the Qibla pointer tracks your orientation in real time.
   - **Scope:** QiblaPoint does not access heart rate, health metrics, ANT+ accessories, or historical sensor logs.

## Data We Do Not Collect

- No network or internet communication (`Communications` permission is not requested)
- No personal profile data (`UserProfile` permission is not requested)
- No background location tracking (`Background` permission is not requested)
- No analytics, crash telemetry, cookies, or third-party SDKs

## Deleting Local Data

All locally cached coordinates and preferences are stored solely inside Garmin's sandboxed app storage on your watch and are permanently removed automatically when you uninstall QiblaPoint from your device.

## Contact

If you have any questions about this privacy policy, please open an issue on the project repository or contact the developer via the Garmin Connect IQ Store "Contact Developer" link.

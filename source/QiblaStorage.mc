import Toybox.Application.Storage;
import Toybox.Lang;

//! Strictly local, offline on-watch persistence using Application.Storage.
//! Caches the last valid GPS coordinates so QiblaPoint works instantaneously
//! indoors (mosques, hotels, offices) and remembers user preferences.
(:glance)
module QiblaStorage {

    const KEY_LAT as String = "q_lat";
    const KEY_LON as String = "q_lon";
    const KEY_TIMESTAMP as String = "q_ts";
    const KEY_HAPTIC as String = "q_haptic";
    const KEY_PRAYER_METHOD as String = "q_pmeth";
    const KEY_ASR_METHOD as String = "q_asr";

    //! Save the latest valid GPS coordinates and UNIX timestamp locally on-watch.
    public function saveLocation(latDeg as Double, lonDeg as Double, timestampSec as Number) as Void {
        try {
            Storage.setValue(KEY_LAT, latDeg);
            Storage.setValue(KEY_LON, lonDeg);
            Storage.setValue(KEY_TIMESTAMP, timestampSec);
        } catch (ex) {
            // Ignore storage errors silently rather than crashing the UI
        }
    }

    //! Load the last cached GPS fix as a Dictionary {:lat, :lon, :ts}, or null if unavailable.
    public function loadLocation() as Dictionary? {
        try {
            var latVal = Storage.getValue(KEY_LAT);
            var lonVal = Storage.getValue(KEY_LON);
            if ((latVal instanceof Double || latVal instanceof Float) &&
                (lonVal instanceof Double || lonVal instanceof Float)) {
                var lat = (latVal as Numeric).toDouble();
                var lon = (lonVal as Numeric).toDouble();
                if (QiblaMath.isValidCoordinate(lat, lon)) {
                    var tsVal = Storage.getValue(KEY_TIMESTAMP);
                    var ts = (tsVal instanceof Number) ? (tsVal as Number) : null;
                    return {
                        :lat => lat,
                        :lon => lon,
                        :ts => ts
                    };
                }
            }
        } catch (ex) {
            // Defensively fall back to uncached state
        }
        return null;
    }

    //! Whether alignment vibration feedback is enabled (defaults to true).
    public function isHapticEnabled() as Boolean {
        try {
            var val = Storage.getValue(KEY_HAPTIC);
            if (val instanceof Boolean) {
                return val as Boolean;
            }
        } catch (ex) {
        }
        return true;
    }

    //! Persist haptic alignment feedback preference.
    public function setHapticEnabled(enabled as Boolean) as Void {
        try {
            Storage.setValue(KEY_HAPTIC, enabled);
        } catch (ex) {
        }
    }

    //! Selected Islamic prayer time calculation method (defaults to MWL).
    public function getPrayerMethod() as Number {
        try {
            var val = Storage.getValue(KEY_PRAYER_METHOD);
            if (val instanceof Number) {
                var id = val as Number;
                if (id >= 0 && id < PrayerMath.METHOD_COUNT) {
                    return id;
                }
            }
        } catch (ex) {
        }
        return PrayerMath.METHOD_MWL;
    }

    //! Persist selected prayer time calculation method locally on-watch.
    public function setPrayerMethod(methodId as Number) as Void {
        if (methodId < 0 || methodId >= PrayerMath.METHOD_COUNT) {
            return;
        }
        try {
            Storage.setValue(KEY_PRAYER_METHOD, methodId);
        } catch (ex) {
        }
    }

    //! Selected Asr juristic method (defaults to Standard Shafi'i/Maliki/Hanbali).
    public function getAsrMethod() as Number {
        try {
            var val = Storage.getValue(KEY_ASR_METHOD);
            if (val instanceof Number) {
                var m = val as Number;
                if (m == PrayerMath.ASR_STANDARD || m == PrayerMath.ASR_HANAFI) {
                    return m;
                }
            }
        } catch (ex) {
        }
        return PrayerMath.ASR_STANDARD;
    }

    //! Persist selected Asr juristic method locally on-watch.
    public function setAsrMethod(asrMethod as Number) as Void {
        if (asrMethod != PrayerMath.ASR_STANDARD && asrMethod != PrayerMath.ASR_HANAFI) {
            return;
        }
        try {
            Storage.setValue(KEY_ASR_METHOD, asrMethod);
        } catch (ex) {
        }
    }
}

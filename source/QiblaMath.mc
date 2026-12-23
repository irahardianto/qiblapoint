import Toybox.Lang;
import Toybox.Math;

//! Pure spherical-trigonometry and formatting utilities for QiblaPoint.
//! Annotated (:glance) so both the main app and the lightweight Glance view
//! can compute bearing and distance without duplicating logic.
(:glance)
module QiblaMath {

    //! WGS-84 coordinates of the Kaaba, Masjid al-Haram, Makkah
    const KAABA_LAT_DEG as Double = 21.422487d;
    const KAABA_LON_DEG as Double = 39.826206d;

    //! Mean Earth radius (IUGG) in kilometers
    const EARTH_RADIUS_KM as Double = 6371.0088d;
    const KM_TO_MILES as Double = 0.62137119d;

    //! Radius within which the user is considered at the Kaaba
    const AT_KAABA_RADIUS_KM as Double = 0.5d;

    //! Full-precision pi (Toybox Math.PI is only a 32-bit Float)
    const PI_D as Double = 3.141592653589793d;
    const DEG_TO_RAD as Double = PI_D / 180.0d;
    const RAD_TO_DEG as Double = 180.0d / PI_D;

    //! Normalize any angle in degrees into [0.0, 360.0).
    public function normalizeDegrees(deg as Double) as Double {
        var result = deg - (360.0d * Math.floor(deg / 360.0d));
        if (result < 0.0d) {
            result += 360.0d;
        }
        if (result >= 360.0d) {
            result -= 360.0d;
        }
        return result;
    }

    //! Compute shortest signed angular difference from currentDeg to targetDeg
    //! in degrees within [-180.0, +180.0].
    //! Positive = turn clockwise (right); Negative = turn counter-clockwise (left).
    public function shortestAngleDelta(targetDeg as Double, currentDeg as Double) as Double {
        var diff = normalizeDegrees(targetDeg - currentDeg);
        if (diff > 180.0d) {
            diff -= 360.0d;
        }
        return diff;
    }

    //! Compute initial great-circle bearing (forward azimuth) from (latDeg, lonDeg)
    //! to the Kaaba, in degrees clockwise from True North [0.0, 360.0).
    public function computeQiblaBearing(latDeg as Double, lonDeg as Double) as Double {
        var lat1 = latDeg * DEG_TO_RAD;
        var lat2 = KAABA_LAT_DEG * DEG_TO_RAD;
        var dLon = (KAABA_LON_DEG - lonDeg) * DEG_TO_RAD;

        var cosLat2 = Math.cos(lat2);
        var y = Math.sin(dLon) * cosLat2;
        var x = Math.cos(lat1) * Math.sin(lat2) - Math.sin(lat1) * cosLat2 * Math.cos(dLon);

        // Guard against exact Kaaba or exact antipode singularity
        if ((x * x + y * y) < 1.0e-15d) {
            return 0.0d;
        }

        var bearingRad = Math.atan2(y, x).toDouble();
        return normalizeDegrees(bearingRad * RAD_TO_DEG);
    }

    //! Compute great-circle Haversine distance from (latDeg, lonDeg) to the Kaaba in km.
    public function computeDistanceKm(latDeg as Double, lonDeg as Double) as Double {
        var lat1 = latDeg * DEG_TO_RAD;
        var lat2 = KAABA_LAT_DEG * DEG_TO_RAD;
        var dLat = (KAABA_LAT_DEG - latDeg) * DEG_TO_RAD;
        var dLon = (KAABA_LON_DEG - lonDeg) * DEG_TO_RAD;

        var sinHalfLat = Math.sin(dLat / 2.0d);
        var sinHalfLon = Math.sin(dLon / 2.0d);

        var a = (sinHalfLat * sinHalfLat) +
            (Math.cos(lat1) * Math.cos(lat2) * sinHalfLon * sinHalfLon);

        if (a < 0.0d) {
            a = 0.0d;
        } else if (a > 1.0d) {
            a = 1.0d;
        }

        var c = 2.0d * Math.atan2(Math.sqrt(a), Math.sqrt(1.0d - a)).toDouble();
        return EARTH_RADIUS_KM * c;
    }

    //! Convert bearing [0, 360) to 16-point compass direction (e.g. "WNW").
    public function bearingToCardinal(deg as Double) as String {
        var norm = normalizeDegrees(deg);
        var idx = Math.floor((norm + 11.25d) / 22.5d).toNumber() % 16;
        if (idx < 0) {
            idx += 16;
        }
        var labels = [
            "N", "NNE", "NE", "ENE",
            "E", "ESE", "SE", "SSE",
            "S", "SSW", "SW", "WSW",
            "W", "WNW", "NW", "NNW"
        ] as Array<String>;
        return labels[idx];
    }

    //! Format a bearing to 0.1 deg precision, wrapping values that round up to 360.0
    //! back to "0.0" (e.g. 359.97 -> "0.0", 295.152 -> "295.2").
    public function formatBearingTenths(deg as Double) as String {
        var tenths = Math.round(normalizeDegrees(deg) * 10.0d).toNumber() % 3600;
        return (tenths / 10).toString() + "." + (tenths % 10).toString();
    }

    //! Format an integer with thousands separator commas (e.g. 7920 -> "7,920").
    public function formatWithCommas(val as Number) as String {
        var neg = val < 0;
        var n = neg ? -val : val;
        var s = n.toString();
        var len = s.length();
        if (len <= 3) {
            return neg ? ("-" + s) : s;
        }
        var out = "";
        var firstGroup = len % 3;
        if (firstGroup == 0) {
            firstGroup = 3;
        }
        out = s.substring(0, firstGroup) as String;
        var pos = firstGroup;
        while (pos < len) {
            out += "," + (s.substring(pos, pos + 3) as String);
            pos += 3;
        }
        return neg ? ("-" + out) : out;
    }

    //! Format distance to Kaaba respecting the watch's metric/statute unit setting.
    public function formatDistance(distanceKm as Double, useStatute as Boolean) as String {
        if (useStatute) {
            var miles = distanceKm * KM_TO_MILES;
            if (miles < 10.0d) {
                return miles.format("%.1f") + " mi";
            }
            return formatWithCommas(Math.round(miles).toNumber()) + " mi";
        }
        if (distanceKm < 1.0d) {
            var meters = Math.round(distanceKm * 1000.0d).toNumber();
            return meters.toString() + " m";
        }
        if (distanceKm < 10.0d) {
            return distanceKm.format("%.1f") + " km";
        }
        return formatWithCommas(Math.round(distanceKm).toNumber()) + " km";
    }

    //! Format a latitude or longitude in compact 3-decimal ASCII (e.g. "6.333 S").
    public function formatCoordinate(deg as Double, isLat as Boolean) as String {
        var hemi = "";
        if (isLat) {
            hemi = (deg >= 0.0d) ? "N" : "S";
        } else {
            hemi = (deg >= 0.0d) ? "E" : "W";
        }
        var absVal = (deg < 0.0d) ? -deg : deg;
        return absVal.format("%.3f") + " " + hemi;
    }

    //! Format elapsed age of a cached GPS fix.
    public function formatAge(timestampSec as Number?, nowSec as Number) as String {
        if (timestampSec == null) {
            return "Cached";
        }
        var diff = nowSec - timestampSec;
        if (diff < 60) {
            return "Just now";
        }
        if (diff < 3600) {
            return (diff / 60).toString() + "m ago";
        }
        if (diff < 86400) {
            return (diff / 3600).toString() + "h ago";
        }
        return (diff / 86400).toString() + "d ago";
    }

    //! Validate coordinate pair is within valid geographic bounds.
    public function isValidCoordinate(latDeg as Double, lonDeg as Double) as Boolean {
        // NaN fails every ordered comparison, so it must be rejected explicitly
        if (latDeg != latDeg || lonDeg != lonDeg) {
            return false;
        }
        if (latDeg < -90.0d || latDeg > 90.0d) {
            return false;
        }
        if (lonDeg < -180.0d || lonDeg > 180.0d) {
            return false;
        }
        // Reject exact (0, 0) null-island sentinel occasionally emitted by uninitialized GPS
        if (latDeg == 0.0d && lonDeg == 0.0d) {
            return false;
        }
        return true;
    }
}

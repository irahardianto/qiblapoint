import Toybox.Lang;
import Toybox.Math;
import Toybox.Time;
import Toybox.Time.Gregorian;

//! Pure astronomical Islamic prayer time calculations and formatting utilities.
//! Annotated (:glance) so both the main app and the lightweight Glance view
//! compute prayer times strictly on demand using the watch clock and cached
//! coordinates — with zero background services and zero network access.
(:glance)
module PrayerMath {

    // Prayer indices into the 5-element daily schedule array
    const PRAYER_FAJR as Number = 0;
    const PRAYER_DHUHR as Number = 1;
    const PRAYER_ASR as Number = 2;
    const PRAYER_MAGHRIB as Number = 3;
    const PRAYER_ISHA as Number = 4;
    const PRAYER_COUNT as Number = 5;

    // Sentinel for uncomputable polar twilight/sun events (never collides with valid minutes)
    const INVALID_TIME as Number = -9999;

    // Calculation Method IDs
    const METHOD_MWL as Number = 0;       // Muslim World League (18 / 17)
    const METHOD_ISNA as Number = 1;      // ISNA North America (15 / 15)
    const METHOD_EGYPT as Number = 2;     // Egyptian General Authority (19.5 / 17.5)
    const METHOD_MAKKAH as Number = 3;    // Umm al-Qura, Makkah (18.5 / +90m)
    const METHOD_KARACHI as Number = 4;   // Univ. of Islamic Sciences, Karachi (18 / 18)
    const METHOD_KEMENAG as Number = 5;   // KEMENAG / MUIS SE Asia (20 / 18)
    const METHOD_COUNT as Number = 6;

    // Asr Juristic Methods
    const ASR_STANDARD as Number = 0;     // Shafi'i, Maliki, Hanbali (1x shadow)
    const ASR_HANAFI as Number = 1;       // Hanafi (2x shadow)

    // Standard atmospheric refraction + solar semi-diameter angle for sunrise/sunset
    const SUNRISE_ALT_DEG as Double = -0.8333d;
    const HIGH_LAT_THRESHOLD_DEG as Double = 48.0d;

    //! Return human-readable English name for a prayer index [0..4].
    public function getPrayerName(idx as Number) as String {
        if (idx == PRAYER_FAJR) {
            return "Fajr";
        } else if (idx == PRAYER_DHUHR) {
            return "Dhuhr";
        } else if (idx == PRAYER_ASR) {
            return "Asr";
        } else if (idx == PRAYER_MAGHRIB) {
            return "Maghrib";
        } else if (idx == PRAYER_ISHA) {
            return "Isha";
        }
        return "";
    }

    //! Return compact badge label for the active calculation method.
    public function getMethodShortName(methodId as Number) as String {
        if (methodId == METHOD_ISNA) {
            return "ISNA";
        } else if (methodId == METHOD_EGYPT) {
            return "Egypt";
        } else if (methodId == METHOD_MAKKAH) {
            return "Umm al-Qura";
        } else if (methodId == METHOD_KARACHI) {
            return "Karachi";
        } else if (methodId == METHOD_KEMENAG) {
            return "KEMENAG";
        }
        return "MWL";
    }

    //! Return compact display label for the active Asr juristic school.
    public function getAsrShortName(asrMethod as Number) as String {
        if (asrMethod == ASR_HANAFI) {
            return "Hanafi";
        }
        return "Shafi'i";
    }

    //! Compute Julian Date at 00:00 UTC for a Gregorian calendar date.
    public function julianDate(year as Number, month as Number, day as Number) as Double {
        var y = year;
        var m = month;
        if (m <= 2) {
            y -= 1;
            m += 12;
        }
        var a = Math.floor(y.toDouble() / 100.0d).toDouble();
        var b = 2.0d - a + Math.floor(a / 4.0d).toDouble();
        return Math.floor(365.25d * (y + 4716).toDouble()).toDouble() +
            Math.floor(30.6001d * (m + 1).toDouble()).toDouble() +
            day.toDouble() + b - 1524.5d;
    }

    //! Compute the 5 daily prayer times [Fajr, Dhuhr, Asr, Maghrib, Isha]
    //! in minutes since local midnight for the given Gregorian calendar date.
    public function computePrayerTimesForDate(
        latDeg as Double,
        lonDeg as Double,
        year as Number,
        month as Number,
        day as Number,
        tzOffsetSec as Number,
        methodId as Number,
        asrMethod as Number
    ) as Array<Number> {
        var jd = julianDate(year, month, day);
        return computePrayerTimesForJd(latDeg, lonDeg, jd, tzOffsetSec, methodId, asrMethod);
    }

    //! Compute the 5 daily prayer times for a given Julian Date (00:00 UTC).
    //! Returned minutes preserve chronological ordering (e.g. post-midnight Isha >= 1440);
    //! uncomputable polar events return INVALID_TIME.
    public function computePrayerTimesForJd(
        latDeg as Double,
        lonDeg as Double,
        jdUtc as Double,
        tzOffsetSec as Number,
        methodId as Number,
        asrMethod as Number
    ) as Array<Number> {
        var fajrAngle = getFajrAngle(methodId);
        var ishaAngle = getIshaAngle(methodId);
        var ishaFixedMin = getIshaFixedMinutes(methodId);
        var shadowFactor = (asrMethod == ASR_HANAFI) ? 2.0d : 1.0d;

        var tzHours = tzOffsetSec.toDouble() / 3600.0d;
        var rawShift = tzHours - (lonDeg / 15.0d);

        // Adjust base solar day across the International Date Line (e.g. UTC+14 at -157 deg)
        var dayShift = Math.round(rawShift / 24.0d).toDouble();
        var shift = rawShift - (dayShift * 24.0d);
        var jd0 = jdUtc - (lonDeg / 360.0d) - dayShift;

        // Initial fractional-day guesses (in solar days)
        var tFajr = 5.0d / 24.0d;
        var tRise = 6.0d / 24.0d;
        var tDhuhr = 12.0d / 24.0d;
        var tAsr = 13.0d / 24.0d;
        var tSet = 18.0d / 24.0d;
        var tIsha = 18.0d / 24.0d;

        var fajr = null;
        var rise = null;
        var dhuhr = 12.0d;
        var asr = null;
        var sunset = null;
        var isha = null;

        // 2-pass iterative solar refinement (~1 minute accuracy globally)
        for (var pass = 0; pass < 2; pass += 1) {
            fajr = computeSunAngleTime(jd0, latDeg, -fajrAngle, tFajr, false);
            rise = computeSunAngleTime(jd0, latDeg, SUNRISE_ALT_DEG, tRise, false);
            dhuhr = computeMidDay(jd0, tDhuhr);
            asr = computeAsrTime(jd0, latDeg, shadowFactor, tAsr);
            sunset = computeSunAngleTime(jd0, latDeg, SUNRISE_ALT_DEG, tSet, true);
            if (ishaFixedMin <= 0.0d) {
                isha = computeSunAngleTime(jd0, latDeg, -ishaAngle, tIsha, true);
            } else {
                isha = null;
            }

            if (fajr != null) {
                tFajr = (fajr as Double) / 24.0d;
            }
            if (rise != null) {
                tRise = (rise as Double) / 24.0d;
            }
            tDhuhr = dhuhr / 24.0d;
            if (asr != null) {
                tAsr = (asr as Double) / 24.0d;
            }
            if (sunset != null) {
                tSet = (sunset as Double) / 24.0d;
            }
            if (isha != null) {
                tIsha = (isha as Double) / 24.0d;
            }
        }

        // Convert local solar hours to local wall-clock hours
        if (fajr != null) {
            fajr = (fajr as Double) + shift;
        }
        if (rise != null) {
            rise = (rise as Double) + shift;
        }
        dhuhr = dhuhr + shift;
        if (asr != null) {
            asr = (asr as Double) + shift;
        }
        if (sunset != null) {
            sunset = (sunset as Double) + shift;
        }
        if (isha != null) {
            isha = (isha as Double) + shift;
        }

        // Fixed interval Isha (Umm al-Qura: 90 minutes after Maghrib)
        if (ishaFixedMin > 0.0d && sunset != null) {
            isha = (sunset as Double) + (ishaFixedMin / 60.0d);
        }

        // High-latitude Angle-Based rule (prevents missing twilight above ~48 deg N/S)
        if (rise != null && sunset != null) {
            var riseH = rise as Double;
            var setH = sunset as Double;
            var nightH = fixHour(riseH - setH);
            var absLat = (latDeg < 0.0d) ? -latDeg : latDeg;

            var fajrPortion = (fajrAngle / 60.0d) * nightH;
            if (fajr == null || (absLat > HIGH_LAT_THRESHOLD_DEG && (riseH - (fajr as Double)) > fajrPortion)) {
                fajr = riseH - fajrPortion;
            }

            if (ishaFixedMin <= 0.0d) {
                var ishaPortion = (ishaAngle / 60.0d) * nightH;
                if (isha == null || (absLat > HIGH_LAT_THRESHOLD_DEG && ((isha as Double) - setH) > ishaPortion)) {
                    isha = setH + ishaPortion;
                }
            }
        }

        return [
            hoursToMinutes(fajr),
            hoursToMinutes(dhuhr),
            hoursToMinutes(asr),
            hoursToMinutes(sunset),
            hoursToMinutes(isha)
        ] as Array<Number>;
    }

    //! Determine the next upcoming prayer from a precomputed daily schedule.
    //! Returns a 4-element array: [prayerIndex, targetMinutes, minutesUntil, isTomorrow].
    //! If all 5 prayers for today have passed, computes tomorrow's Fajr on demand.
    public function findNextPrayerFromToday(
        todayTimes as Array<Number>,
        nowMin as Number,
        latDeg as Double,
        lonDeg as Double,
        todayJdUtc as Double,
        tzOffsetSec as Number,
        methodId as Number,
        asrMethod as Number
    ) as Array<Number> {
        for (var i = 0; i < PRAYER_COUNT; i += 1) {
            var t = todayTimes[i];
            if (t != INVALID_TIME && t >= nowMin) {
                return [i, t, t - nowMin, 0] as Array<Number>;
            }
        }

        // All of today's prayers have passed -> compute tomorrow's Fajr
        var tmrwTimes = computePrayerTimesForJd(
            latDeg,
            lonDeg,
            todayJdUtc + 1.0d,
            tzOffsetSec,
            methodId,
            asrMethod
        );
        var tmrwFajr = tmrwTimes[PRAYER_FAJR];
        if (tmrwFajr != INVALID_TIME) {
            var minsUntil = (1440 - nowMin) + tmrwFajr;
            if (minsUntil < 0) {
                minsUntil = 0;
            }
            return [PRAYER_FAJR, tmrwFajr, minsUntil, 1] as Array<Number>;
        }

        // Polar fallback: find first valid prayer tomorrow (e.g. Dhuhr)
        for (var j = 1; j < PRAYER_COUNT; j += 1) {
            var tt = tmrwTimes[j];
            if (tt != INVALID_TIME) {
                var diff = (1440 - nowMin) + tt;
                if (diff < 0) {
                    diff = 0;
                }
                return [j, tt, diff, 1] as Array<Number>;
            }
        }

        return [INVALID_TIME, INVALID_TIME, 0, 0] as Array<Number>;
    }

    //! Convenience one-shot helper for Glance rendering: computes today's times
    //! and the next upcoming prayer directly from a Moment and watch TZ offset.
    public function computeNextPrayerNow(
        latDeg as Double,
        lonDeg as Double,
        nowMoment as Time.Moment,
        tzOffsetSec as Number,
        methodId as Number,
        asrMethod as Number
    ) as Array<Number> {
        var info = Gregorian.info(nowMoment, Time.FORMAT_SHORT);
        var monthVal = info.month;
        var month = (monthVal instanceof Number) ? (monthVal as Number) : 1;
        var todayJd = julianDate(info.year, month, info.day);
        var nowMin = (info.hour * 60) + info.min;

        var todayTimes = computePrayerTimesForJd(
            latDeg,
            lonDeg,
            todayJd,
            tzOffsetSec,
            methodId,
            asrMethod
        );

        return findNextPrayerFromToday(
            todayTimes,
            nowMin,
            latDeg,
            lonDeg,
            todayJd,
            tzOffsetSec,
            methodId,
            asrMethod
        );
    }

    //! Format minutes since midnight into "HH:MM" (24h) or "H:MM AM/PM" / "H:MMa/p" (12h).
    public function formatClockTime(
        totalMinutes as Number,
        is24Hour as Boolean,
        compact as Boolean
    ) as String {
        if (totalMinutes == INVALID_TIME) {
            return "--:--";
        }
        var m = totalMinutes % 1440;
        if (m < 0) {
            m += 1440;
        }
        var h = m / 60;
        var mins = m % 60;
        var minStr = mins.format("%02d");

        if (is24Hour) {
            return h.format("%02d") + ":" + minStr;
        }

        var isPm = (h >= 12);
        var h12 = h % 12;
        if (h12 == 0) {
            h12 = 12;
        }
        var suffix = compact ? (isPm ? "p" : "a") : (isPm ? " PM" : " AM");
        return h12.toString() + ":" + minStr + suffix;
    }

    //! Format countdown duration until the next prayer (e.g. "in 1h 12m", "in 42m", "Now").
    public function formatCountdown(minutesUntil as Number) as String {
        if (minutesUntil <= 0) {
            return "Now";
        }
        var hrs = minutesUntil / 60;
        var mins = minutesUntil % 60;
        if (hrs == 0) {
            return "in " + mins.toString() + "m";
        }
        if (mins == 0) {
            return "in " + hrs.toString() + "h";
        }
        return "in " + hrs.toString() + "h " + mins.toString() + "m";
    }

    //! Format companion summary line (e.g. "Next: Asr 15:18").
    public function formatNextSummary(
        nextInfo as Array<Number>,
        is24Hour as Boolean,
        compact as Boolean
    ) as String {
        var idx = nextInfo[0];
        if (idx == INVALID_TIME) {
            return "";
        }
        return "Next: " + getPrayerName(idx) + " " + formatClockTime(nextInfo[1], is24Hour, compact);
    }

    // ---- Internal Astronomical Helpers ----

    function getFajrAngle(methodId as Number) as Double {
        if (methodId == METHOD_ISNA) {
            return 15.0d;
        } else if (methodId == METHOD_EGYPT) {
            return 19.5d;
        } else if (methodId == METHOD_MAKKAH) {
            return 18.5d;
        } else if (methodId == METHOD_KARACHI) {
            return 18.0d;
        } else if (methodId == METHOD_KEMENAG) {
            return 20.0d;
        }
        return 18.0d; // MWL default
    }

    function getIshaAngle(methodId as Number) as Double {
        if (methodId == METHOD_ISNA) {
            return 15.0d;
        } else if (methodId == METHOD_EGYPT) {
            return 17.5d;
        } else if (methodId == METHOD_KARACHI || methodId == METHOD_KEMENAG) {
            return 18.0d;
        }
        return 17.0d; // MWL default
    }

    function getIshaFixedMinutes(methodId as Number) as Double {
        if (methodId == METHOD_MAKKAH) {
            return 90.0d;
        }
        return 0.0d;
    }

    function fixAngle(deg as Double) as Double {
        var res = deg - (360.0d * Math.floor(deg / 360.0d).toDouble());
        if (res < 0.0d) {
            res += 360.0d;
        }
        return res;
    }

    function fixHour(hr as Double) as Double {
        var res = hr - (24.0d * Math.floor(hr / 24.0d).toDouble());
        if (res < 0.0d) {
            res += 24.0d;
        }
        return res;
    }

    //! Compute [solarDeclinationDeg, equationOfTimeHours] at Julian Date jd (USNO algorithm).
    function computeSunPosition(jd as Double) as Array<Double> {
        var d = jd - 2451545.0d;
        var g = fixAngle(357.529d + 0.98560028d * d);
        var q = fixAngle(280.459d + 0.98564736d * d);
        var gRad = g * QiblaMath.DEG_TO_RAD;

        var lon = fixAngle(
            q + 1.915d * Math.sin(gRad).toDouble() + 0.020d * Math.sin(2.0d * gRad).toDouble()
        );
        var e = 23.439d - 0.00000036d * d;

        var lonRad = lon * QiblaMath.DEG_TO_RAD;
        var eRad = e * QiblaMath.DEG_TO_RAD;

        var sinLon = Math.sin(lonRad).toDouble();
        var cosLon = Math.cos(lonRad).toDouble();
        var sinE = Math.sin(eRad).toDouble();
        var cosE = Math.cos(eRad).toDouble();

        var ra = Math.atan2(cosE * sinLon, cosLon).toDouble() * QiblaMath.RAD_TO_DEG / 15.0d;
        var eqt = (q / 15.0d) - fixHour(ra);
        while (eqt > 12.0d) {
            eqt -= 24.0d;
        }
        while (eqt < -12.0d) {
            eqt += 24.0d;
        }

        var sinDecl = sinE * sinLon;
        if (sinDecl > 1.0d) {
            sinDecl = 1.0d;
        } else if (sinDecl < -1.0d) {
            sinDecl = -1.0d;
        }
        var decl = Math.asin(sinDecl).toDouble() * QiblaMath.RAD_TO_DEG;

        return [decl, eqt] as Array<Double>;
    }

    function computeMidDay(jd0 as Double, fracDay as Double) as Double {
        var sun = computeSunPosition(jd0 + fracDay);
        return fixHour(12.0d - sun[1]);
    }

    function computeSunAngleTime(
        jd0 as Double,
        latDeg as Double,
        altDeg as Double,
        fracDay as Double,
        isAfternoon as Boolean
    ) as Double? {
        var sun = computeSunPosition(jd0 + fracDay);
        var declDeg = sun[0];
        var midDay = fixHour(12.0d - sun[1]);

        var latRad = latDeg * QiblaMath.DEG_TO_RAD;
        var declRad = declDeg * QiblaMath.DEG_TO_RAD;
        var altRad = altDeg * QiblaMath.DEG_TO_RAD;

        var denom = Math.cos(latRad).toDouble() * Math.cos(declRad).toDouble();
        if (denom > -1.0e-12d && denom < 1.0e-12d) {
            return null;
        }

        var cosH = (Math.sin(altRad).toDouble() -
            (Math.sin(latRad).toDouble() * Math.sin(declRad).toDouble())) / denom;
        if (cosH < -1.0d || cosH > 1.0d) {
            return null;
        }

        var hourAngle = Math.acos(cosH).toDouble() * QiblaMath.RAD_TO_DEG / 15.0d;
        return isAfternoon ? (midDay + hourAngle) : (midDay - hourAngle);
    }

    function computeAsrTime(
        jd0 as Double,
        latDeg as Double,
        shadowFactor as Double,
        fracDay as Double
    ) as Double? {
        var sun = computeSunPosition(jd0 + fracDay);
        var declDeg = sun[0];
        var midDay = fixHour(12.0d - sun[1]);

        var diffDeg = latDeg - declDeg;
        if (diffDeg < 0.0d) {
            diffDeg = -diffDeg;
        }
        var tanDiff = Math.tan(diffDeg * QiblaMath.DEG_TO_RAD).toDouble();
        var altRad = Math.atan2(1.0d, shadowFactor + tanDiff).toDouble();

        var latRad = latDeg * QiblaMath.DEG_TO_RAD;
        var declRad = declDeg * QiblaMath.DEG_TO_RAD;
        var denom = Math.cos(latRad).toDouble() * Math.cos(declRad).toDouble();
        if (denom > -1.0e-12d && denom < 1.0e-12d) {
            return null;
        }

        var cosH = (Math.sin(altRad).toDouble() -
            (Math.sin(latRad).toDouble() * Math.sin(declRad).toDouble())) / denom;
        if (cosH < -1.0d || cosH > 1.0d) {
            return null;
        }

        var hourAngle = Math.acos(cosH).toDouble() * QiblaMath.RAD_TO_DEG / 15.0d;
        return midDay + hourAngle;
    }

    function hoursToMinutes(hours as Double?) as Number {
        if (hours == null) {
            return INVALID_TIME;
        }
        return Math.round((hours as Double) * 60.0d).toNumber();
    }
}

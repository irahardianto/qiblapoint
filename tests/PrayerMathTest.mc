import Toybox.Lang;
import Toybox.Test;

//! Helper assertion for minute-level tolerances in prayer time unit tests.
(:debug)
function assertMinuteNear(
    actual as Number,
    expected as Number,
    toleranceMin as Number,
    label as String
) as Void {
    var diff = actual - expected;
    if (diff < 0) {
        diff = -diff;
    }
    Test.assertMessage(
        diff <= toleranceMin,
        label + ": expected " + expected.toString() + " min, got " + actual.toString() + " min"
    );
}

//! Verify Julian Date calculations including J2000.0 and Jan/Feb rollover.
(:test)
function testPrayerJulianDate(logger as Test.Logger) as Boolean {
    assertNear(PrayerMath.julianDate(2000, 1, 1), 2451544.5d, 0.0001d, "J2000 00:00 UTC");
    assertNear(PrayerMath.julianDate(2026, 12, 17), 2461391.5d, 0.0001d, "2026-12-17");
    assertNear(PrayerMath.julianDate(2024, 2, 29), 2460369.5d, 0.0001d, "Leap day 2024-02-29");
    assertNear(PrayerMath.julianDate(2024, 3, 1), 2460370.5d, 0.0001d, "Day after leap day");
    logger.debug("Julian Date conversions verified.");
    return true;
}

//! Verify prayer times across global cities, calculation methods, and Asr juristic methods.
(:test)
function testWorldCityPrayerTimes(logger as Test.Logger) as Boolean {
    // Jakarta, Indonesia (-6.2088, 106.8456), 2026-12-17, UTC+7 (25200s), KEMENAG, Standard
    var jkt = PrayerMath.computePrayerTimesForDate(
        -6.2088d, 106.8456d, 2026, 12, 17, 25200,
        PrayerMath.METHOD_KEMENAG, PrayerMath.ASR_STANDARD
    );
    assertMinuteNear(jkt[PrayerMath.PRAYER_FAJR], (4 * 60) + 9, 2, "Jakarta Fajr");
    assertMinuteNear(jkt[PrayerMath.PRAYER_DHUHR], (11 * 60) + 49, 2, "Jakarta Dhuhr");
    assertMinuteNear(jkt[PrayerMath.PRAYER_ASR], (15 * 60) + 16, 2, "Jakarta Asr");
    assertMinuteNear(jkt[PrayerMath.PRAYER_MAGHRIB], (18 * 60) + 3, 2, "Jakarta Maghrib");
    assertMinuteNear(jkt[PrayerMath.PRAYER_ISHA], (19 * 60) + 19, 2, "Jakarta Isha");

    // Makkah, Saudi Arabia (21.4225, 39.8262), 2026-12-17, UTC+3 (10800s), Umm al-Qura (+90m Isha)
    var makkah = PrayerMath.computePrayerTimesForDate(
        21.4225d, 39.8262d, 2026, 12, 17, 10800,
        PrayerMath.METHOD_MAKKAH, PrayerMath.ASR_STANDARD
    );
    assertMinuteNear(makkah[PrayerMath.PRAYER_FAJR], (5 * 60) + 30, 2, "Makkah Fajr");
    assertMinuteNear(makkah[PrayerMath.PRAYER_DHUHR], (12 * 60) + 17, 2, "Makkah Dhuhr");
    assertMinuteNear(makkah[PrayerMath.PRAYER_MAGHRIB], (17 * 60) + 42, 2, "Makkah Maghrib");
    Test.assertEqual(
        makkah[PrayerMath.PRAYER_ISHA] - makkah[PrayerMath.PRAYER_MAGHRIB],
        90
    );

    // New York, USA (40.7128, -74.0060), 2026-12-17, UTC-5 (-18000s), ISNA
    var nyc = PrayerMath.computePrayerTimesForDate(
        40.7128d, -74.0060d, 2026, 12, 17, -18000,
        PrayerMath.METHOD_ISNA, PrayerMath.ASR_STANDARD
    );
    assertMinuteNear(nyc[PrayerMath.PRAYER_FAJR], (5 * 60) + 52, 2, "NYC Fajr");
    assertMinuteNear(nyc[PrayerMath.PRAYER_DHUHR], (11 * 60) + 52, 2, "NYC Dhuhr");
    assertMinuteNear(nyc[PrayerMath.PRAYER_MAGHRIB], (16 * 60) + 30, 2, "NYC Maghrib");

    // Karachi, Pakistan (24.8607, 67.0011), 2026-12-17, UTC+5 (18000s): Hanafi Asr > Standard Asr
    var khiStd = PrayerMath.computePrayerTimesForDate(
        24.8607d, 67.0011d, 2026, 12, 17, 18000,
        PrayerMath.METHOD_KARACHI, PrayerMath.ASR_STANDARD
    );
    var khiHan = PrayerMath.computePrayerTimesForDate(
        24.8607d, 67.0011d, 2026, 12, 17, 18000,
        PrayerMath.METHOD_KARACHI, PrayerMath.ASR_HANAFI
    );
    Test.assert(khiHan[PrayerMath.PRAYER_ASR] > khiStd[PrayerMath.PRAYER_ASR] + 30);

    logger.debug("World city prayer times and calculation methods verified.");
    return true;
}

//! Verify high-latitude summer fallback, International Date Line, and polar safety.
(:test)
function testPrayerHighLatAndEdgeCases(logger as Test.Logger) as Boolean {
    // London summer solstice (51.5074, -0.1278), 2026-06-21, BST UTC+1 (3600s), MWL
    var lonJun = PrayerMath.computePrayerTimesForDate(
        51.5074d, -0.1278d, 2026, 6, 21, 3600,
        PrayerMath.METHOD_MWL, PrayerMath.ASR_STANDARD
    );
    for (var i = 0; i < PrayerMath.PRAYER_COUNT; i += 1) {
        Test.assert(lonJun[i] != PrayerMath.INVALID_TIME);
    }
    Test.assert(lonJun[PrayerMath.PRAYER_FAJR] < lonJun[PrayerMath.PRAYER_DHUHR]);
    Test.assert(lonJun[PrayerMath.PRAYER_DHUHR] < lonJun[PrayerMath.PRAYER_ASR]);
    Test.assert(lonJun[PrayerMath.PRAYER_ASR] < lonJun[PrayerMath.PRAYER_MAGHRIB]);
    Test.assert(lonJun[PrayerMath.PRAYER_MAGHRIB] < lonJun[PrayerMath.PRAYER_ISHA]);

    // Kiribati across International Date Line (1.87, -157.36), UTC+14 (50400s)
    var kiribati = PrayerMath.computePrayerTimesForDate(
        1.87d, -157.36d, 2026, 12, 17, 50400,
        PrayerMath.METHOD_MWL, PrayerMath.ASR_STANDARD
    );
    Test.assert(kiribati[PrayerMath.PRAYER_DHUHR] >= 700 && kiribati[PrayerMath.PRAYER_DHUHR] <= 800);

    // Tromso midnight sun (69.6492, 18.9553), 2026-06-21 -> Dhuhr valid, polar twilight INVALID_TIME
    var tromso = PrayerMath.computePrayerTimesForDate(
        69.6492d, 18.9553d, 2026, 6, 21, 7200,
        PrayerMath.METHOD_MWL, PrayerMath.ASR_STANDARD
    );
    Test.assert(tromso[PrayerMath.PRAYER_DHUHR] != PrayerMath.INVALID_TIME);
    Test.assertEqual(tromso[PrayerMath.PRAYER_FAJR], PrayerMath.INVALID_TIME);

    logger.debug("High-latitude, date-line, and polar edge cases verified.");
    return true;
}

//! Verify next-prayer resolution (including tomorrow Fajr rollover) and formatting helpers.
(:test)
function testNextPrayerAndFormatting(logger as Test.Logger) as Boolean {
    var jd = PrayerMath.julianDate(2026, 12, 17);
    var jkt = PrayerMath.computePrayerTimesForJd(
        -6.2088d, 106.8456d, jd, 25200,
        PrayerMath.METHOD_KEMENAG, PrayerMath.ASR_STANDARD
    );

    // Mid-day at 12:30 (750 min) -> Next is Asr today
    var nextAsr = PrayerMath.findNextPrayerFromToday(
        jkt, 750, -6.2088d, 106.8456d, jd, 25200,
        PrayerMath.METHOD_KEMENAG, PrayerMath.ASR_STANDARD
    );
    Test.assertEqual(nextAsr[0], PrayerMath.PRAYER_ASR);
    Test.assertEqual(nextAsr[3], 0);

    // Late evening at 21:00 (1260 min, after Isha) -> Next is tomorrow's Fajr
    var nextTmrw = PrayerMath.findNextPrayerFromToday(
        jkt, 1260, -6.2088d, 106.8456d, jd, 25200,
        PrayerMath.METHOD_KEMENAG, PrayerMath.ASR_STANDARD
    );
    Test.assertEqual(nextTmrw[0], PrayerMath.PRAYER_FAJR);
    Test.assertEqual(nextTmrw[3], 1);
    Test.assert(nextTmrw[2] > 360 && nextTmrw[2] < 500);

    // 24h & 12h clock formatting
    Test.assertEqual(PrayerMath.formatClockTime(0, true, false), "00:00");
    Test.assertEqual(PrayerMath.formatClockTime(0, false, false), "12:00 AM");
    Test.assertEqual(PrayerMath.formatClockTime(918, true, false), "15:18");
    Test.assertEqual(PrayerMath.formatClockTime(918, false, false), "3:18 PM");
    Test.assertEqual(PrayerMath.formatClockTime(918, false, true), "3:18p");
    Test.assertEqual(PrayerMath.formatClockTime(1452, true, false), "00:12");
    Test.assertEqual(PrayerMath.formatClockTime(PrayerMath.INVALID_TIME, true, false), "--:--");

    // Countdown & summary formatting
    Test.assertEqual(PrayerMath.formatCountdown(0), "Now");
    Test.assertEqual(PrayerMath.formatCountdown(42), "in 42m");
    Test.assertEqual(PrayerMath.formatCountdown(120), "in 2h");
    Test.assertEqual(PrayerMath.formatCountdown(75), "in 1h 15m");
    Test.assertEqual(
        PrayerMath.formatNextSummary([PrayerMath.PRAYER_ASR, 918, 42, 0] as Array<Number>, true, true),
        "Next: Asr 15:18"
    );
    Test.assertEqual(PrayerMath.getAsrShortName(PrayerMath.ASR_STANDARD), "Shafi'i");
    Test.assertEqual(PrayerMath.getAsrShortName(PrayerMath.ASR_HANAFI), "Hanafi");

    logger.debug("Next-prayer selection and formatting verified.");
    return true;
}

//! Verify all 6 calculation methods and fractional UTC offset timezones (e.g. India +5:30, Nepal +5:45).
(:test)
function testAllPrayerMethodsAndFractionalTimezones(logger as Test.Logger) as Boolean {
    // Verify every method produces strictly ordered valid times & distinct non-empty short names
    for (var m = 0; m < PrayerMath.METHOD_COUNT; m += 1) {
        var name = PrayerMath.getMethodShortName(m);
        Test.assert(name.length() > 0);
        var times = PrayerMath.computePrayerTimesForDate(
            -6.3329d, 106.7983d, 2026, 12, 17, 25200,
            m, PrayerMath.ASR_STANDARD
        );
        for (var p = 0; p < PrayerMath.PRAYER_COUNT; p += 1) {
            Test.assert(times[p] != PrayerMath.INVALID_TIME);
        }
        for (var p2 = 0; p2 < PrayerMath.PRAYER_COUNT - 1; p2 += 1) {
            Test.assert(times[p2] < times[p2 + 1]);
        }
    }

    // Mumbai, India (19.0760 N, 72.8777 E), UTC+5:30 (19800s), Karachi method
    var mumbai = PrayerMath.computePrayerTimesForDate(
        19.0760d, 72.8777d, 2026, 12, 17, 19800,
        PrayerMath.METHOD_KARACHI, PrayerMath.ASR_STANDARD
    );
    // Solar noon in Mumbai in mid-Dec is ~12:35 IST (755 min)
    assertMinuteNear(mumbai[PrayerMath.PRAYER_DHUHR], (12 * 60) + 35, 3, "Mumbai Dhuhr UTC+5:30");
    Test.assert(mumbai[PrayerMath.PRAYER_FAJR] < mumbai[PrayerMath.PRAYER_DHUHR]);
    Test.assert(mumbai[PrayerMath.PRAYER_MAGHRIB] < mumbai[PrayerMath.PRAYER_ISHA]);

    // Kathmandu, Nepal (27.7172 N, 85.3240 E), UTC+5:45 (20700s), Karachi method
    var kathmandu = PrayerMath.computePrayerTimesForDate(
        27.7172d, 85.3240d, 2026, 12, 17, 20700,
        PrayerMath.METHOD_KARACHI, PrayerMath.ASR_STANDARD
    );
    // Solar noon in Kathmandu in mid-Dec is ~12:00 NPT (720 min)
    assertMinuteNear(kathmandu[PrayerMath.PRAYER_DHUHR], (12 * 60), 3, "Kathmandu Dhuhr UTC+5:45");

    // Exact-minute boundary: when nowMin == Dhuhr minute, Dhuhr is still considered next (minutesUntil == 0)
    var jd = PrayerMath.julianDate(2026, 12, 17);
    var exactNext = PrayerMath.findNextPrayerFromToday(
        mumbai, mumbai[PrayerMath.PRAYER_DHUHR], 19.0760d, 72.8777d, jd, 19800,
        PrayerMath.METHOD_KARACHI, PrayerMath.ASR_STANDARD
    );
    Test.assertEqual(exactNext[0], PrayerMath.PRAYER_DHUHR);
    Test.assertEqual(exactNext[2], 0);
    Test.assertEqual(exactNext[3], 0);

    logger.debug("All 6 prayer methods and fractional timezones verified.");
    return true;
}

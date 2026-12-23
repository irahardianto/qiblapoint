import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Position;
import Toybox.Test;

//! Deterministic unit tests for QiblaState's compass smoothing, 0/360 wrap-around,
//! alignment hysteresis, staleness fallback, GPS timeout, and prayer cache invalidation.

(:debug)
function degToRadFloat(deg as Double) as Float {
    return (deg * QiblaMath.DEG_TO_RAD).toFloat();
}

//! Verify circular low-pass smoothing handles 359 <-> 1 deg wrap-around without
//! spinning through 180 deg, and recovers cleanly from an exact 180 deg reversal.
(:test)
function testStateHeadingSmoothingAndWrapAround(logger as Test.Logger) as Boolean {
    var st = new QiblaState();
    Test.assert(st.ingestCoordinates(-6.3329d, 106.7983d, 1000, true));

    // Initial heading snaps immediately without lag
    st.ingestHeadingRad(degToRadFloat(359.0d), 1000);
    Test.assert(st.hasCompass);
    assertNear(st.headingDeg, 359.0d, 0.2d, "Initial snap 359 deg");

    // Cross North to 1 deg: smoothed heading must stay near 0/360, never near 180
    st.ingestHeadingRad(degToRadFloat(1.0d), 1100);
    var distFromNorth = QiblaMath.shortestAngleDelta(0.0d, st.headingDeg);
    if (distFromNorth < 0.0d) {
        distFromNorth = -distFromNorth;
    }
    Test.assertMessage(distFromNorth <= 2.0d, "Expected smooth heading near North, got " + st.headingDeg.format("%.2f"));

    // Repeated 1 deg samples converge closely to 1 deg
    for (var i = 0; i < 15; i += 1) {
        st.ingestHeadingRad(degToRadFloat(1.0d), 1200 + (i * 100));
    }
    assertNear(st.headingDeg, 1.0d, 0.3d, "Converged to 1 deg");

    // Sudden 180 deg flip must remain finite and converge toward 181 deg
    for (var j = 0; j < 20; j += 1) {
        st.ingestHeadingRad(degToRadFloat(181.0d), 3000 + (j * 100));
    }
    assertNear(st.headingDeg, 181.0d, 1.0d, "Recovered after 180 flip");

    logger.debug("Circular heading smoothing and wrap-around verified.");
    return true;
}

//! Verify alignment hysteresis (enter <= 2 deg, exit > 3.5 deg) and 300ms sustained hold
//! before triggering a single haptic tap, with clean re-arming after exiting alignment.
(:test)
function testStateAlignmentHysteresisAndHold(logger as Test.Logger) as Boolean {
    var st = new QiblaState();
    st.hapticEnabled = false; // Avoid hardware vibrate while still verifying trigger logic
    Test.assert(st.ingestCoordinates(-6.3329d, 106.7983d, 1000, true));
    var target = st.qiblaBearingDeg; // ~295.2 deg

    // Outside enter threshold (2.5 deg off): NOT aligned
    st.ingestHeadingRad(degToRadFloat(target - 2.5d), 1000);
    Test.assert(!st.isAligned);
    Test.assertEqual(st.hapticTriggerCount, 0);

    // Step inside enter threshold (1.5 deg off -> settle smooth filter directly)
    var fresh = new QiblaState();
    fresh.hapticEnabled = false;
    fresh.ingestCoordinates(-6.3329d, 106.7983d, 1000, true);
    var t0 = 5000;
    var trig0 = fresh.ingestHeadingRad(degToRadFloat(target - 1.5d), t0);
    Test.assert(fresh.isAligned);
    Test.assert(!trig0);
    Test.assertEqual(fresh.hapticTriggerCount, 0);

    // Still under 300ms hold at t0 + 200ms -> no haptic yet
    var trigEarly = fresh.ingestHeadingRad(degToRadFloat(target - 1.5d), t0 + 200);
    Test.assert(fresh.isAligned);
    Test.assert(!trigEarly);
    Test.assertEqual(fresh.hapticTriggerCount, 0);

    // Sustain >= 300ms at t0 + 350ms -> triggers exactly once
    var trigLock = fresh.ingestHeadingRad(degToRadFloat(target - 1.5d), t0 + 350);
    Test.assert(fresh.isAligned);
    Test.assert(trigLock);
    Test.assertEqual(fresh.hapticTriggerCount, 1);

    // Staying aligned at t0 + 600ms must NOT double-buzz
    var trigRepeat = fresh.ingestHeadingRad(degToRadFloat(target - 1.0d), t0 + 600);
    Test.assert(fresh.isAligned);
    Test.assert(!trigRepeat);
    Test.assertEqual(fresh.hapticTriggerCount, 1);

    // Drift to 3.0 deg (between 2 deg enter and 3.5 deg exit) -> stays aligned via hysteresis
    for (var k = 0; k < 25; k += 1) {
        fresh.ingestHeadingRad(degToRadFloat(target - 3.0d), t0 + 700 + (k * 50));
    }
    Test.assert(fresh.isAligned);

    // Drift past 5 deg exit threshold (e.g. 8 deg off) -> exits alignment
    for (var m = 0; m < 25; m += 1) {
        fresh.ingestHeadingRad(degToRadFloat(target - 8.0d), t0 + 2500 + (m * 50));
    }
    Test.assert(!fresh.isAligned);

    // Re-entering alignment and holding >= 300ms re-arms and triggers a 2nd haptic event
    var tReenter = t0 + 5000;
    for (var n = 0; n < 30; n += 1) {
        fresh.ingestHeadingRad(degToRadFloat(target), tReenter + (n * 50));
    }
    Test.assert(fresh.isAligned);
    Test.assertEqual(fresh.hapticTriggerCount, 2);

    logger.debug("Alignment hysteresis and sustained-hold haptic trigger verified.");
    return true;
}

//! Verify compass drops safely to Bearing Mode (hasCompass=false) after COMPASS_STALE_MS
//! of null readings and clears alignment state.
(:test)
function testStateCompassStalenessFallback(logger as Test.Logger) as Boolean {
    var st = new QiblaState();
    st.hapticEnabled = false;
    st.ingestCoordinates(-6.3329d, 106.7983d, 1000, true);

    st.ingestHeadingRad(degToRadFloat(st.qiblaBearingDeg), 1000);
    Test.assert(st.hasCompass);
    Test.assert(st.isAligned);

    // Brief null dropout (< 2500ms) keeps compass live
    st.ingestHeadingRad(null, 3000);
    Test.assert(st.hasCompass);

    // Prolonged null (> 2500ms) falls back to Bearing Mode and clears alignment
    st.ingestHeadingRad(null, 3600);
    Test.assert(!st.hasCompass);
    Test.assert(!st.isAligned);
    assertNear(st.relativeDeltaDeg, 0.0d, 0.001d, "Delta reset in Bearing Mode");

    logger.debug("Compass staleness fallback to Bearing Mode verified.");
    return true;
}

//! Verify coordinate validation, at-Kaaba reset, GPS timeout, and prayer schedule
//! cache invalidation across method, Asr school, date, and coordinate changes.
(:test)
function testStateCoordinatesCacheAndGpsTimeout(logger as Test.Logger) as Boolean {
    var origMethod = QiblaStorage.getPrayerMethod();
    var origAsr = QiblaStorage.getAsrMethod();

    var st = new QiblaState();

    // Invalid coordinates rejected cleanly
    Test.assert(!st.ingestCoordinates(0.0d, 0.0d, 1000, true));
    Test.assert(!st.ingestCoordinates(95.0d, 10.0d, 1000, true));
    Test.assert(!st.hasLocation);
    Test.assert(st.getPrayerTimesForDate(2026, 12, 17, 25200) == null);

    // Valid Jakarta fix populates Qibla & computes prayer schedule
    Test.assert(st.ingestCoordinates(-6.2088d, 106.8456d, 1000, true));
    Test.assert(st.hasLocation);
    Test.assert(!st.atKaaba);
    assertNear(st.qiblaBearingDeg, 295.15d, 0.2d, "State Jakarta bearing");

    st.setPrayerMethod(PrayerMath.METHOD_MWL);
    st.setAsrMethod(PrayerMath.ASR_STANDARD);
    var mwlTimes = st.getPrayerTimesForDate(2026, 12, 17, 25200);
    Test.assert(mwlTimes != null);

    // Switching to KEMENAG (20 deg Fajr vs 18 deg MWL) must invalidate cache & shift Fajr earlier
    st.setPrayerMethod(PrayerMath.METHOD_KEMENAG);
    var kemTimes = st.getPrayerTimesForDate(2026, 12, 17, 25200);
    Test.assert(kemTimes != null);
    Test.assert((kemTimes as Array<Number>)[PrayerMath.PRAYER_FAJR] < (mwlTimes as Array<Number>)[PrayerMath.PRAYER_FAJR]);

    // Switching to Hanafi must invalidate cache & push Asr significantly later
    st.setAsrMethod(PrayerMath.ASR_HANAFI);
    var hanTimes = st.getPrayerTimesForDate(2026, 12, 17, 25200);
    Test.assert(hanTimes != null);
    Test.assert((hanTimes as Array<Number>)[PrayerMath.PRAYER_ASR] > (kemTimes as Array<Number>)[PrayerMath.PRAYER_ASR] + 30);

    // Invalid method / Asr values must be ignored without corrupting state
    st.setPrayerMethod(-5);
    st.setPrayerMethod(99);
    Test.assertEqual(st.prayerMethod, PrayerMath.METHOD_KEMENAG);
    st.setAsrMethod(99);
    Test.assertEqual(st.asrMethod, PrayerMath.ASR_HANAFI);

    // Switching location while aligned (Jakarta 295 deg -> London 119 deg) must
    // immediately clear stale alignment and recompute relativeDeltaDeg on the same call
    st.hapticEnabled = false;
    st.ingestHeadingRad(degToRadFloat(295.15d), 1000);
    Test.assert(st.isAligned);
    Test.assert(st.ingestCoordinates(51.5074d, -0.1278d, 1500, true));
    Test.assert(!st.isAligned);
    assertNear(st.qiblaBearingDeg, 118.99d, 0.2d, "Updated London bearing");
    Test.assert(st.relativeDeltaDeg > 100.0d || st.relativeDeltaDeg < -100.0d);

    // Moving to Kaaba resets atKaaba=true and clears alignment
    st.ingestHeadingRad(degToRadFloat(118.99d), 1600);
    Test.assert(st.ingestCoordinates(QiblaMath.KAABA_LAT_DEG, QiblaMath.KAABA_LON_DEG, 2000, true));
    Test.assert(st.atKaaba);
    Test.assert(!st.isAligned);

    // GPS timeout transitions cleanly from GPS_SEARCHING -> GPS_TIMEOUT after 90s
    var gpsSt = new QiblaState();
    gpsSt.beginGpsSearch(10000, false);
    Test.assertEqual(gpsSt.gpsState, gpsSt.GPS_SEARCHING);
    Test.assert(!gpsSt.checkGpsTimeout(99999));
    Test.assertEqual(gpsSt.gpsState, gpsSt.GPS_SEARCHING);
    Test.assert(gpsSt.checkGpsTimeout(100000));
    Test.assertEqual(gpsSt.gpsState, gpsSt.GPS_TIMEOUT);

    // Restore user storage preferences
    QiblaStorage.setPrayerMethod(origMethod);
    QiblaStorage.setAsrMethod(origAsr);

    logger.debug("State coordinate validation, cache invalidation, and GPS timeout verified.");
    return true;
}

//! Snapshot the cached location so GPS tests leave zero storage side effects.
(:debug)
function snapshotLocation() as Dictionary? {
    return QiblaStorage.loadLocation();
}

(:debug)
function restoreLocation(prevLoc as Dictionary?) as Void {
    if (prevLoc != null) {
        var pl = prevLoc as Dictionary;
        var ts = (pl[:ts] instanceof Number) ? (pl[:ts] as Number) : 0;
        QiblaStorage.saveLocation(pl[:lat] as Double, pl[:lon] as Double, ts);
    } else {
        Storage.deleteValue(QiblaStorage.KEY_LAT);
        Storage.deleteValue(QiblaStorage.KEY_LON);
        Storage.deleteValue(QiblaStorage.KEY_TIMESTAMP);
    }
}

//! Regression: the watch's LAST_KNOWN system fix has an unknown age and must never be
//! stamped "now" (that previously suppressed the GPS refresh, so a traveller could get
//! the Qibla of their previous city labelled "Just now"). Also verifies the start-up
//! GPS refresh policy for missing, unknown-age, stale, fresh, and future-dated fixes.
(:test)
function testStateSystemFixAndGpsRefreshPolicy(logger as Test.Logger) as Boolean {
    var prevLoc = snapshotLocation();
    Storage.deleteValue(QiblaStorage.KEY_LAT);
    Storage.deleteValue(QiblaStorage.KEY_LON);
    Storage.deleteValue(QiblaStorage.KEY_TIMESTAMP);
    var nowSec = 1797490000;

    // No location at all -> GPS required
    var st = new QiblaState();
    Test.assert(st.needsGpsRefresh(nowSec));

    // Unavailable / invalid system fixes are ignored
    Test.assert(!st.ingestSystemFix(51.5074d, -0.1278d, Position.QUALITY_NOT_AVAILABLE, nowSec));
    Test.assert(!st.ingestSystemFix(0.0d, 0.0d, Position.QUALITY_GOOD, nowSec));
    Test.assert(!st.hasLocation);

    // LAST_KNOWN system fix: used for instant display, but with unknown age (null timestamp),
    // not live, not persisted, and GPS refresh is still required
    Test.assert(st.ingestSystemFix(51.5074d, -0.1278d, Position.QUALITY_LAST_KNOWN, nowSec));
    Test.assert(st.hasLocation);
    Test.assert(!st.isLiveFix);
    Test.assert(st.fixTimestampSec == null);
    Test.assertEqual(st.gpsState, st.GPS_IDLE);
    assertNear(st.qiblaBearingDeg, 118.987d, 0.01d, "Last-known London bearing");
    Test.assert(QiblaStorage.loadLocation() == null);
    Test.assert(st.needsGpsRefresh(nowSec));

    // A cached app fix wins over a LAST_KNOWN system fix
    var cachedSt = new QiblaState();
    Test.assert(cachedSt.ingestCoordinates(-6.2088d, 106.8456d, nowSec - 60, false));
    Test.assert(!cachedSt.ingestSystemFix(51.5074d, -0.1278d, Position.QUALITY_LAST_KNOWN, nowSec));
    assertNear(cachedSt.latDeg, -6.2088d, 0.0001d, "Cached lat kept");
    Test.assert(!cachedSt.needsGpsRefresh(nowSec));                         // 60 s old -> fresh
    Test.assert(cachedSt.needsGpsRefresh(nowSec + cachedSt.CACHE_STALE_SEC)); // > 15 min -> stale
    Test.assert(cachedSt.needsGpsRefresh(nowSec - 3600));                   // future-dated -> stale

    // A GOOD system fix overrides the cache, is live, persisted, and locks GPS state
    Test.assert(cachedSt.ingestSystemFix(51.5074d, -0.1278d, Position.QUALITY_GOOD, nowSec));
    Test.assert(cachedSt.isLiveFix);
    Test.assertEqual(cachedSt.fixTimestampSec as Number, nowSec);
    Test.assertEqual(cachedSt.gpsState, cachedSt.GPS_LOCKED);
    Test.assert(!cachedSt.needsGpsRefresh(nowSec + 100000));
    var saved = QiblaStorage.loadLocation();
    Test.assert(saved != null);
    assertNear((saved as Dictionary)[:lat] as Double, 51.5074d, 0.0001d, "Persisted live lat");

    restoreLocation(prevLoc);
    logger.debug("System last-known fix handling and GPS refresh policy verified.");
    return true;
}

//! Verify live GPS callback handling: LAST_KNOWN samples are ignored, POOR fixes update the
//! Qibla but keep searching, and USABLE/GOOD fixes lock and power down the GPS radio.
(:test)
function testStateLiveGpsFixHandling(logger as Test.Logger) as Boolean {
    var prevLoc = snapshotLocation();
    var nowSec = 1797490000;

    var st = new QiblaState();
    st.beginGpsSearch(1000, false);

    Test.assert(!st.applyGpsFix(40.7128d, -74.0060d, Position.QUALITY_LAST_KNOWN, nowSec));
    Test.assert(!st.applyGpsFix(40.7128d, -74.0060d, Position.QUALITY_NOT_AVAILABLE, nowSec));
    Test.assert(!st.applyGpsFix(95.0d, -74.0060d, Position.QUALITY_GOOD, nowSec));
    Test.assert(!st.hasLocation);
    Test.assertEqual(st.gpsState, st.GPS_SEARCHING);

    // POOR fix: applied (not live), GPS keeps searching for a better lock
    Test.assert(st.applyGpsFix(40.7128d, -74.0060d, Position.QUALITY_POOR, nowSec));
    Test.assert(st.hasLocation);
    Test.assert(!st.isLiveFix);
    Test.assertEqual(st.gpsState, st.GPS_SEARCHING);
    assertNear(st.qiblaBearingDeg, 58.482d, 0.01d, "Poor-fix NYC bearing");

    // GOOD fix: live lock, GPS radio stopped (no later timeout transition)
    Test.assert(st.applyGpsFix(40.7130d, -74.0062d, Position.QUALITY_GOOD, nowSec + 5));
    Test.assert(st.isLiveFix);
    Test.assertEqual(st.gpsState, st.GPS_LOCKED);
    Test.assert(!st.checkGpsTimeout(1000 + st.GPS_TIMEOUT_MS + 1));
    Test.assertEqual(st.gpsState, st.GPS_LOCKED);

    restoreLocation(prevLoc);
    logger.debug("Live GPS fix quality handling verified.");
    return true;
}

//! Verify the compass screen geometry end-to-end: bezel rotation, pointer angle, and the
//! turn-guide arc stay mutually consistent so the pointer always sits on the Qibla azimuth
//! of the rotating dial, and LEFT/RIGHT guidance matches the turn that reduces the error.
(:test)
function testStateCompassScreenGeometry(logger as Test.Logger) as Boolean {
    // Bearing Mode (no compass): North-up dial, pointer at absolute Qibla bearing
    var bm = new QiblaState();
    bm.ingestCoordinates(-6.2088d, 106.8456d, 1000, true);
    assertNear(bm.getDialRotationDeg(), 0.0d, 0.0001d, "Bearing mode dial");
    assertNear(bm.getPointerScreenDeg(), bm.qiblaBearingDeg, 0.0001d, "Bearing mode pointer");

    var headings = [0.0d, 45.0d, 90.0d, 115.152d, 180.0d, 255.0d, 270.0d, 295.152d, 330.0d, 359.0d] as Array<Double>;
    for (var i = 0; i < headings.size(); i += 1) {
        var h = headings[i];
        var st = new QiblaState();
        st.hapticEnabled = false;
        st.ingestCoordinates(-6.2088d, 106.8456d, 1000, true); // Qibla 295.152 deg
        st.ingestHeadingRad(degToRadFloat(h), 1000);            // first sample snaps (no lag)

        // Dial North caret sits at screen angle -heading
        assertNear(QiblaMath.shortestAngleDelta(st.getDialRotationDeg(), -h), 0.0d, 0.01d, "Dial rotation");

        // Pointer == Qibla azimuth on the rotated dial, expressed as shortest turn [-180, 180]
        var pointer = st.getPointerScreenDeg();
        Test.assert(pointer >= -180.0d && pointer <= 180.0d);
        assertNear(
            QiblaMath.shortestAngleDelta(st.qiblaBearingDeg + st.getDialRotationDeg(), pointer),
            0.0d, 0.01d, "Pointer locked to dial azimuth"
        );

        // Turning by the pointer angle lands exactly on the Qibla
        assertNear(
            QiblaMath.shortestAngleDelta(st.qiblaBearingDeg, st.headingDeg + pointer),
            0.0d, 0.01d, "Turn by delta reaches Qibla"
        );

        // drawArc end angle (0=3 o'clock, CCW+) points at the same screen spot as the pointer
        var deltaInt = Math.round(pointer).toNumber();
        var arcEnd = QiblaCompassView.turnArcEndDeg(deltaInt);
        Test.assert(arcEnd >= 0 && arcEnd < 360);
        assertNear(
            QiblaMath.shortestAngleDelta(arcEnd.toDouble(), 90.0d - deltaInt.toDouble()),
            0.0d, 0.0001d, "Arc end under pointer"
        );
    }

    // Explicit guidance directions for Jakarta (Qibla 295.152)
    var g = new QiblaState();
    g.hapticEnabled = false;
    g.ingestCoordinates(-6.2088d, 106.8456d, 1000, true);
    g.ingestHeadingRad(degToRadFloat(255.0d), 1000);
    assertNear(g.relativeDeltaDeg, 40.152d, 0.01d, "Facing WSW -> turn RIGHT");
    var g2 = new QiblaState();
    g2.hapticEnabled = false;
    g2.ingestCoordinates(-6.2088d, 106.8456d, 1000, true);
    g2.ingestHeadingRad(degToRadFloat(330.0d), 1000);
    assertNear(g2.relativeDeltaDeg, -34.848d, 0.01d, "Facing NNW -> turn LEFT");

    // drawArc end-angle conversion table
    Test.assertEqual(QiblaCompassView.turnArcEndDeg(0), 90);
    Test.assertEqual(QiblaCompassView.turnArcEndDeg(40), 50);
    Test.assertEqual(QiblaCompassView.turnArcEndDeg(-35), 125);
    Test.assertEqual(QiblaCompassView.turnArcEndDeg(90), 0);
    Test.assertEqual(QiblaCompassView.turnArcEndDeg(180), 270);
    Test.assertEqual(QiblaCompassView.turnArcEndDeg(-180), 270);

    logger.debug("Compass dial / pointer / turn-arc geometry verified.");
    return true;
}

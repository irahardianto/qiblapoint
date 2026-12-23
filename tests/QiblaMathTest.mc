import Toybox.Lang;
import Toybox.Math;
import Toybox.Test;

//! Helper assertion for floating-point tolerances inside test/debug builds.
(:debug)
function assertNear(
    actual as Double,
    expected as Double,
    tolerance as Double,
    label as String
) as Void {
    var diff = actual - expected;
    if (diff < 0.0d) {
        diff = -diff;
    }
    Test.assertMessage(
        diff <= tolerance,
        label + ": expected " + expected.format("%.4f") +
        ", got " + actual.format("%.4f")
    );
}

//! Verify Qibla bearings for major cities around the world against reference geodesy.
//! Expected values are great-circle (spherical) azimuths computed independently with a
//! 3D-vector tangent-plane method (see scripts/verify_math.py); the WGS-84 ellipsoidal
//! geodesic differs by at most ~0.2 deg for these cities, far below compass accuracy.
(:test)
function testWorldCityBearings(logger as Test.Logger) as Boolean {
    // Jakarta, Indonesia (-6.2088, 106.8456) -> 295.152 deg (WNW)
    var jakarta = QiblaMath.computeQiblaBearing(-6.2088d, 106.8456d);
    assertNear(jakarta, 295.152d, 0.01d, "Jakarta bearing");
    Test.assertEqual(QiblaMath.bearingToCardinal(jakarta), "WNW");

    // New York, USA (40.7128, -74.0060) -> 58.482 deg (ENE)
    var nyc = QiblaMath.computeQiblaBearing(40.7128d, -74.0060d);
    assertNear(nyc, 58.482d, 0.01d, "New York bearing");
    Test.assertEqual(QiblaMath.bearingToCardinal(nyc), "ENE");

    // London, UK (51.5074, -0.1278) -> 118.987 deg (ESE)
    var london = QiblaMath.computeQiblaBearing(51.5074d, -0.1278d);
    assertNear(london, 118.987d, 0.01d, "London bearing");
    Test.assertEqual(QiblaMath.bearingToCardinal(london), "ESE");

    // Tokyo, Japan (35.6762, 139.6503) -> 292.999 deg (WNW)
    var tokyo = QiblaMath.computeQiblaBearing(35.6762d, 139.6503d);
    assertNear(tokyo, 292.999d, 0.01d, "Tokyo bearing");
    Test.assertEqual(QiblaMath.bearingToCardinal(tokyo), "WNW");

    // Sydney, Australia (-33.8688, 151.2093) -> 277.500 deg (W)
    var sydney = QiblaMath.computeQiblaBearing(-33.8688d, 151.2093d);
    assertNear(sydney, 277.500d, 0.01d, "Sydney bearing");
    Test.assertEqual(QiblaMath.bearingToCardinal(sydney), "W");

    // Cairo, Egypt (30.0444, 31.2357) -> 136.137 deg (SE)
    var cairo = QiblaMath.computeQiblaBearing(30.0444d, 31.2357d);
    assertNear(cairo, 136.137d, 0.01d, "Cairo bearing");
    Test.assertEqual(QiblaMath.bearingToCardinal(cairo), "SE");

    // Los Angeles, USA (34.0522, -118.2437) -> 23.857 deg (NNE)
    var la = QiblaMath.computeQiblaBearing(34.0522d, -118.2437d);
    assertNear(la, 23.857d, 0.01d, "Los Angeles bearing");
    Test.assertEqual(QiblaMath.bearingToCardinal(la), "NNE");

    // Northern great circles bend over the pole: Anchorage faces almost due North (350.883),
    // Honolulu NNW (336.886), Tromso SSE (154.280); Medina faces almost due South (176.235)
    assertNear(QiblaMath.computeQiblaBearing(61.2181d, -149.9003d), 350.883d, 0.01d, "Anchorage bearing");
    assertNear(QiblaMath.computeQiblaBearing(21.3069d, -157.8583d), 336.886d, 0.01d, "Honolulu bearing");
    assertNear(QiblaMath.computeQiblaBearing(69.6492d, 18.9553d), 154.280d, 0.01d, "Tromso bearing");
    assertNear(QiblaMath.computeQiblaBearing(24.4672d, 39.6111d), 176.235d, 0.01d, "Medina bearing");

    logger.debug("All 11 world Qibla bearings verified within 0.01 deg of independent reference.");
    return true;
}

//! Verify Haversine distances and at-Kaaba / antipode edge cases.
(:test)
function testDistancesAndEdgeCases(logger as Test.Logger) as Boolean {
    // Great-circle distances on the IUGG mean sphere (R = 6371.0088 km), independent reference
    assertNear(QiblaMath.computeDistanceKm(-6.2088d, 106.8456d), 7920.1d, 1.0d, "Jakarta distance");
    assertNear(QiblaMath.computeDistanceKm(51.5074d, -0.1278d), 4793.8d, 1.0d, "London distance");
    assertNear(QiblaMath.computeDistanceKm(34.0522d, -118.2437d), 13424.3d, 1.0d, "Los Angeles distance");

    // Exact Kaaba coordinates -> distance ~0 (< AT_KAABA_RADIUS_KM), no NaN
    var dKaaba = QiblaMath.computeDistanceKm(QiblaMath.KAABA_LAT_DEG, QiblaMath.KAABA_LON_DEG);
    assertNear(dKaaba, 0.0d, 0.01d, "At Kaaba distance");
    Test.assert(dKaaba < QiblaMath.AT_KAABA_RADIUS_KM);
    var bKaaba = QiblaMath.computeQiblaBearing(QiblaMath.KAABA_LAT_DEG, QiblaMath.KAABA_LON_DEG);
    assertNear(bKaaba, 0.0d, 0.01d, "At Kaaba bearing fallback");

    // ~300 m due North of the Kaaba: still inside at-Kaaba radius, bearing points due South
    var dNear = QiblaMath.computeDistanceKm(QiblaMath.KAABA_LAT_DEG + 0.0027d, QiblaMath.KAABA_LON_DEG);
    Test.assert(dNear > 0.25d && dNear < QiblaMath.AT_KAABA_RADIUS_KM);
    assertNear(
        QiblaMath.computeQiblaBearing(QiblaMath.KAABA_LAT_DEG + 0.0027d, QiblaMath.KAABA_LON_DEG),
        180.0d, 0.01d, "Just north of Kaaba bearing"
    );

    // Exact antipode of Kaaba (-21.422487, -140.173794) -> pi * R = 20,015.1 km, no NaN
    var dAnti = QiblaMath.computeDistanceKm(-QiblaMath.KAABA_LAT_DEG, QiblaMath.KAABA_LON_DEG - 180.0d);
    assertNear(dAnti, 20015.1d, 1.0d, "Antipode distance");
    var bAnti = QiblaMath.computeQiblaBearing(-QiblaMath.KAABA_LAT_DEG, QiblaMath.KAABA_LON_DEG - 180.0d);
    Test.assert(bAnti >= 0.0d && bAnti < 360.0d);

    logger.debug("Distances, at-Kaaba, and antipode edge cases verified.");
    return true;
}

//! Verify angle normalization and shortest signed delta across 0/360 wrap-around.
(:test)
function testAngleWrapAround(logger as Test.Logger) as Boolean {
    assertNear(QiblaMath.normalizeDegrees(-10.0d), 350.0d, 0.001d, "Norm -10");
    assertNear(QiblaMath.normalizeDegrees(725.5d), 5.5d, 0.001d, "Norm 725.5");
    assertNear(QiblaMath.normalizeDegrees(360.0d), 0.0d, 0.001d, "Norm 360");
    assertNear(QiblaMath.normalizeDegrees(-725.5d), 354.5d, 0.001d, "Norm -725.5");

    // Qibla 10 deg, heading 350 deg -> turn +20 deg RIGHT
    assertNear(QiblaMath.shortestAngleDelta(10.0d, 350.0d), 20.0d, 0.001d, "Wrap right");

    // Qibla 350 deg, heading 10 deg -> turn -20 deg LEFT
    assertNear(QiblaMath.shortestAngleDelta(350.0d, 10.0d), -20.0d, 0.001d, "Wrap left");

    // Qibla 295 deg, heading 0 deg -> turn -65 deg LEFT
    assertNear(QiblaMath.shortestAngleDelta(295.0d, 0.0d), -65.0d, 0.001d, "Jakarta from N");

    // Facing exactly away resolves deterministically to +180 (never -180 / out of range)
    assertNear(QiblaMath.shortestAngleDelta(295.0d, 115.0d), 180.0d, 0.001d, "Exact reversal");
    assertNear(QiblaMath.shortestAngleDelta(0.0d, 180.0d), 180.0d, 0.001d, "Exact reversal N");
    // Just past reversal flips to the shorter LEFT turn
    assertNear(QiblaMath.shortestAngleDelta(295.0d, 114.0d), -179.0d, 0.001d, "Past reversal");

    // 16-point cardinal sector boundaries (each sector is +/-11.25 deg)
    Test.assertEqual(QiblaMath.bearingToCardinal(11.24d), "N");
    Test.assertEqual(QiblaMath.bearingToCardinal(11.25d), "NNE");
    Test.assertEqual(QiblaMath.bearingToCardinal(348.75d), "N");
    Test.assertEqual(QiblaMath.bearingToCardinal(348.74d), "NNW");
    Test.assertEqual(QiblaMath.bearingToCardinal(-90.0d), "W");

    // 0.1-deg bearing formatting wraps 359.95+ back to 0.0 instead of showing "360.0"
    Test.assertEqual(QiblaMath.formatBearingTenths(295.152d), "295.2");
    Test.assertEqual(QiblaMath.formatBearingTenths(23.857d), "23.9");
    Test.assertEqual(QiblaMath.formatBearingTenths(5.0d), "5.0");
    Test.assertEqual(QiblaMath.formatBearingTenths(359.97d), "0.0");
    Test.assertEqual(QiblaMath.formatBearingTenths(359.94d), "359.9");

    logger.debug("Angle wrap-around verified.");
    return true;
}

//! Verify coordinate validation and 100% of formatting branches (metric/statute, N/S/E/W, ages).
(:test)
function testFormattingAndValidation(logger as Test.Logger) as Boolean {
    Test.assert(!QiblaMath.isValidCoordinate(0.0d, 0.0d));
    Test.assert(!QiblaMath.isValidCoordinate(95.0d, 10.0d));
    Test.assert(!QiblaMath.isValidCoordinate(10.0d, 185.0d));
    Test.assert(QiblaMath.isValidCoordinate(-6.2088d, 106.8456d));

    // NaN coordinates (e.g. corrupted sensor/storage values) must never be accepted
    var nan = Math.sqrt(-1.0d).toDouble();
    if (nan != nan) {
        Test.assert(!QiblaMath.isValidCoordinate(nan, 106.8456d));
        Test.assert(!QiblaMath.isValidCoordinate(-6.2088d, nan));
    }

    Test.assertEqual(QiblaMath.formatWithCommas(7920), "7,920");
    Test.assertEqual(QiblaMath.formatWithCommas(420), "420");
    Test.assertEqual(QiblaMath.formatWithCommas(-12345), "-12,345");

    // Metric distance tiers (<1km, 1..10km, >=10km)
    Test.assertEqual(QiblaMath.formatDistance(0.75d, false), "750 m");
    Test.assertEqual(QiblaMath.formatDistance(4.25d, false), "4.2 km");
    Test.assertEqual(QiblaMath.formatDistance(7920.4d, false), "7,920 km");

    // Statute distance tiers (<10mi, >=10mi)
    Test.assertEqual(QiblaMath.formatDistance(5.0d, true), "3.1 mi");
    Test.assertEqual(QiblaMath.formatDistance(10000.0d, true), "6,214 mi");

    // Coordinates across all 4 hemispheres
    Test.assertEqual(QiblaMath.formatCoordinate(-6.3329d, true), "6.333 S");
    Test.assertEqual(QiblaMath.formatCoordinate(21.4225d, true), "21.422 N");
    Test.assertEqual(QiblaMath.formatCoordinate(106.7983d, false), "106.798 E");
    Test.assertEqual(QiblaMath.formatCoordinate(-74.0060d, false), "74.006 W");

    // Age formatting across all 5 tiers
    Test.assertEqual(QiblaMath.formatAge(null, 1000), "Cached");
    Test.assertEqual(QiblaMath.formatAge(1000, 1030), "Just now");
    Test.assertEqual(QiblaMath.formatAge(1000, 1900), "15m ago");
    Test.assertEqual(QiblaMath.formatAge(1000, 8200), "2h ago");
    Test.assertEqual(QiblaMath.formatAge(1000, 173800), "2d ago");

    logger.debug("Formatting and coordinate validation verified.");
    return true;
}

//! Verify circular bezel chord math used to guarantee zero text clipping on round screens.
(:test)
function testSafeChordWidthGeometry(logger as Test.Logger) as Boolean {
    // At center (dy=0), chord equals full inset diameter: 2 * (100 - 10) = 180
    Test.assertEqual(QiblaUi.safeChordWidth(100, 0, 10), 180);

    // At 3-4-5 triangle offset: rSafe = 100, dy = 60 -> halfChord = 80 -> chord = 160
    Test.assertEqual(QiblaUi.safeChordWidth(110, 60, 10), 160);
    Test.assertEqual(QiblaUi.safeChordWidth(110, -60, 10), 160);

    // At or beyond safe radius -> returns 0 cleanly without NaN
    Test.assertEqual(QiblaUi.safeChordWidth(100, 90, 10), 0);
    Test.assertEqual(QiblaUi.safeChordWidth(100, 120, 10), 0);
    Test.assertEqual(QiblaUi.safeChordWidth(10, 0, 20), 0);

    // Rotated geometry rounds to the nearest pixel (toNumber() would floor 2.74 -> 2)
    Test.assertEqual(QiblaUi.roundPx(2.74d), 3);
    Test.assertEqual(QiblaUi.roundPx(2.49d), 2);
    Test.assertEqual(QiblaUi.roundPx(-2.74d), -3);
    Test.assertEqual(QiblaUi.roundPx(227), 227);

    // South Jakarta cross-check: great-circle 295.202 deg (WGS-84 ellipsoidal geodesic is 295.074)
    var sJkt = QiblaMath.computeQiblaBearing(-6.3329d, 106.7983d);
    assertNear(sJkt, 295.202d, 0.01d, "South Jakarta bearing");

    logger.debug("Circular chord geometry verified.");
    return true;
}

//! Verify the on-watch trig pipeline runs in 64-bit Double precision end-to-end (Math.PI is
//! only a 32-bit Float, so QiblaMath uses its own Double pi). References computed in Python
//! (IEEE double) with two independent methods agreeing to 1e-7 deg.
(:test)
function testQiblaDoublePrecision(logger as Test.Logger) as Boolean {
    assertNear(QiblaMath.DEG_TO_RAD * QiblaMath.RAD_TO_DEG, 1.0d, 1.0e-12d, "Deg/rad roundtrip");
    assertNear(QiblaMath.DEG_TO_RAD * 180.0d, 3.141592653589793d, 1.0e-12d, "Double pi");

    assertNear(QiblaMath.computeQiblaBearing(-6.2088d, 106.8456d), 295.1517245d, 1.0e-5d, "Jakarta precise");
    assertNear(QiblaMath.computeQiblaBearing(40.7128d, -74.0060d), 58.4817060d, 1.0e-5d, "NYC precise");
    assertNear(QiblaMath.computeQiblaBearing(61.2181d, -149.9003d), 350.8830504d, 1.0e-5d, "Anchorage precise");
    assertNear(QiblaMath.computeDistanceKm(-6.2088d, 106.8456d), 7920.13680d, 1.0e-3d, "Jakarta km precise");

    logger.debug("Qibla math verified at double precision.");
    return true;
}

import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.Test;

//! Unit tests for QiblaStorage persistence roundtrips and invalid/corrupt value guards.
(:test)
function testStorageRoundtripAndGuards(logger as Test.Logger) as Boolean {
    // Snapshot existing simulator storage so tests leave zero side effects
    var prevLoc = QiblaStorage.loadLocation();
    var prevHaptic = QiblaStorage.isHapticEnabled();
    var prevMethod = QiblaStorage.getPrayerMethod();
    var prevAsr = QiblaStorage.getAsrMethod();

    // 1. Coordinates roundtrip
    QiblaStorage.saveLocation(-6.3329d, 106.7983d, 1797490000);
    var loaded = QiblaStorage.loadLocation();
    Test.assert(loaded != null);
    var dict = loaded as Dictionary;
    assertNear(dict[:lat] as Double, -6.3329d, 0.0001d, "Stored lat");
    assertNear(dict[:lon] as Double, 106.7983d, 0.0001d, "Stored lon");
    Test.assertEqual(dict[:ts] as Number, 1797490000);

    // Corrupt null-island (0, 0) in storage must be rejected cleanly
    Storage.setValue(QiblaStorage.KEY_LAT, 0.0d);
    Storage.setValue(QiblaStorage.KEY_LON, 0.0d);
    Test.assert(QiblaStorage.loadLocation() == null);

    // 2. Haptic preference roundtrip
    QiblaStorage.setHapticEnabled(false);
    Test.assert(!QiblaStorage.isHapticEnabled());
    QiblaStorage.setHapticEnabled(true);
    Test.assert(QiblaStorage.isHapticEnabled());

    // 3. Prayer calculation method roundtrip & out-of-range rejection
    for (var m = 0; m < PrayerMath.METHOD_COUNT; m += 1) {
        QiblaStorage.setPrayerMethod(m);
        Test.assertEqual(QiblaStorage.getPrayerMethod(), m);
    }
    var beforeInvalid = QiblaStorage.getPrayerMethod();
    QiblaStorage.setPrayerMethod(-1);
    QiblaStorage.setPrayerMethod(99);
    Test.assertEqual(QiblaStorage.getPrayerMethod(), beforeInvalid);

    // Corrupt out-of-range storage value falls back safely to MWL
    Storage.setValue(QiblaStorage.KEY_PRAYER_METHOD, 999);
    Test.assertEqual(QiblaStorage.getPrayerMethod(), PrayerMath.METHOD_MWL);

    // 4. Asr school roundtrip & invalid value guard
    QiblaStorage.setAsrMethod(PrayerMath.ASR_HANAFI);
    Test.assertEqual(QiblaStorage.getAsrMethod(), PrayerMath.ASR_HANAFI);
    QiblaStorage.setAsrMethod(PrayerMath.ASR_STANDARD);
    Test.assertEqual(QiblaStorage.getAsrMethod(), PrayerMath.ASR_STANDARD);
    QiblaStorage.setAsrMethod(42);
    Test.assertEqual(QiblaStorage.getAsrMethod(), PrayerMath.ASR_STANDARD);

    // Restore original storage state
    if (prevLoc != null) {
        var pl = prevLoc as Dictionary;
        var ts = (pl[:ts] instanceof Number) ? (pl[:ts] as Number) : 0;
        QiblaStorage.saveLocation(pl[:lat] as Double, pl[:lon] as Double, ts);
    } else {
        Storage.deleteValue(QiblaStorage.KEY_LAT);
        Storage.deleteValue(QiblaStorage.KEY_LON);
        Storage.deleteValue(QiblaStorage.KEY_TIMESTAMP);
    }
    QiblaStorage.setHapticEnabled(prevHaptic);
    QiblaStorage.setPrayerMethod(prevMethod);
    QiblaStorage.setAsrMethod(prevAsr);

    logger.debug("Storage roundtrips and corrupt-value guards verified.");
    return true;
}

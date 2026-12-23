import Toybox.Attention;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Position;
import Toybox.Sensor;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Timer;
import Toybox.WatchUi;

//! Central controller managing GPS acquisition (with auto-stop on lock and indoor
//! timeout), circular-smoothed magnetometer heading, alignment hysteresis,
//! and lazy on-demand foreground prayer time caching.
//!
//! Core state transitions (`ingestCoordinates`, `ingestHeadingRad`, `checkGpsTimeout`,
//! `getPrayerTimesForDate`) are pure with respect to injected inputs/timestamps so the
//! entire state machine can be unit-tested deterministically.
class QiblaState {

    // GPS lifecycle states
    public const GPS_IDLE as Number = 0;
    public const GPS_SEARCHING as Number = 1;
    public const GPS_LOCKED as Number = 2;
    public const GPS_TIMEOUT as Number = 3;

    // Power & UX tuning constants (public so tests assert against single source of truth)
    public const CACHE_STALE_SEC as Number = 900;        // Auto-refresh if cache > 15 min old
    public const GPS_TIMEOUT_MS as Number = 90000;       // Stop GPS radio after 90s indoors
    public const FAST_POLL_MS as Number = 100;           // 10 Hz smooth compass while viewing
    public const SLOW_POLL_MS as Number = 1000;          // 1 Hz low-power on details/prayers/menu
    public const COMPASS_STALE_MS as Number = 2500;      // Fallback to Bearing Mode if null > 2.5s
    public const HEADING_ALPHA as Double = 0.28d;        // Circular low-pass responsiveness
    public const ALIGN_ENTER_DEG as Double = 2.0d;       // Aligned threshold (±2°)
    public const ALIGN_EXIT_DEG as Double = 3.5d;        // Hysteresis release (±3.5°)
    public const ALIGN_HOLD_MS as Number = 300;          // Sustain 300ms before buzzing

    // Location & computed Qibla values
    public var hasLocation as Boolean = false;
    public var isLiveFix as Boolean = false;
    public var latDeg as Double = 0.0d;
    public var lonDeg as Double = 0.0d;
    public var fixTimestampSec as Number? = null;
    public var qiblaBearingDeg as Double = 0.0d;
    public var distanceKm as Double = 0.0d;
    public var atKaaba as Boolean = false;
    public var gpsState as Number = GPS_IDLE;

    // Live compass, alignment & user preferences
    public var hasCompass as Boolean = false;
    public var headingDeg as Double = 0.0d;
    public var relativeDeltaDeg as Double = 0.0d;
    public var isAligned as Boolean = false;
    public var hapticEnabled as Boolean = true;
    public var hapticTriggerCount as Number = 0;
    public var prayerMethod as Number = PrayerMath.METHOD_MWL;
    public var asrMethod as Number = PrayerMath.ASR_STANDARD;
    public var animTick as Number = 0;

    // Internal smoothing & lifecycle fields
    private var _smoothSin as Double = 0.0d;
    private var _smoothCos as Double = 0.0d;
    private var _filterInitialized as Boolean = false;
    private var _lastCompassMs as Number = 0;
    private var _alignedSinceMs as Number = 0;
    private var _buzzedForCurrentLock as Boolean = false;
    private var _gpsStartMs as Number = 0;
    private var _gpsActive as Boolean = false;
    private var _sensorListenerActive as Boolean = false;
    private var _running as Boolean = false;
    private var _fastMode as Boolean = true;
    private var _timer as Timer.Timer? = null;

    // Lazy foreground-only prayer schedule cache (computed only when requested)
    private var _cachedPrayerTimes as Array<Number>? = null;
    private var _cachedPrayerYear as Number = -1;
    private var _cachedPrayerMonth as Number = -1;
    private var _cachedPrayerDay as Number = -1;
    private var _cachedPrayerTz as Number = 0;
    private var _cachedPrayerJd as Double = 0.0d;
    private var _cachedPrayerLat as Double = 0.0d;
    private var _cachedPrayerLon as Double = 0.0d;
    private var _cachedPrayerMethod as Number = -1;
    private var _cachedAsrMethod as Number = -1;

    public function initialize() {
        hapticEnabled = QiblaStorage.isHapticEnabled();
        prayerMethod = QiblaStorage.getPrayerMethod();
        asrMethod = QiblaStorage.getAsrMethod();
    }

    //! Start location loading, smart GPS refresh, active sensor listener, and compass polling.
    public function start() as Void {
        if (_running) {
            return;
        }
        _running = true;
        hapticEnabled = QiblaStorage.isHapticEnabled();
        prayerMethod = QiblaStorage.getPrayerMethod();
        asrMethod = QiblaStorage.getAsrMethod();

        // 1. Instant start from local cached coordinates (works immediately indoors)
        var cached = QiblaStorage.loadLocation();
        if (cached != null) {
            var lat = cached[:lat] as Double;
            var lon = cached[:lon] as Double;
            var ts = cached[:ts] as Number?;
            ingestCoordinates(lat, lon, ts, false);
        }

        // 2. Also inspect the watch's last-known system GPS fix (zero power cost)
        var lastInfo = Position.getInfo();
        if (lastInfo != null && lastInfo.accuracy != Position.QUALITY_NOT_AVAILABLE) {
            var lastPos = lastInfo.position;
            if (lastPos != null) {
                var deg = lastPos.toDegrees();
                ingestSystemFix(deg[0].toDouble(), deg[1].toDouble(), lastInfo.accuracy, Time.now().value());
            }
        }

        // 3. Only activate GPS radio if we have no fix or cached fix is stale (> 15 min)
        if (needsGpsRefresh(Time.now().value())) {
            requestGpsRefresh();
        }

        // Keep onboard magnetometer hardware awake on devices that sleep it in non-activity apps
        startSensorListener();

        // Sample compass immediately so first frame already has real orientation
        sampleCompassNow();
        startTimer(_fastMode ? FAST_POLL_MS : SLOW_POLL_MS);
    }

    //! Cleanly shut down GPS radio, sensor listener, and periodic timer to ensure zero battery drain.
    public function stop() as Void {
        _running = false;
        stopTimer();
        stopSensorListener();
        stopGps();
    }

    //! Switch between smooth 10 Hz compass mode and 1 Hz low-power details/prayers/menu mode.
    public function setFastMode(fast as Boolean) as Void {
        if (_fastMode == fast) {
            return;
        }
        _fastMode = fast;
        if (_running) {
            startTimer(_fastMode ? FAST_POLL_MS : SLOW_POLL_MS);
        }
    }

    //! Screen rotation (degrees clockwise from 12 o'clock) applied to the compass bezel so
    //! its North caret points to true North. N-up (0) in Bearing Mode without a compass.
    public function getDialRotationDeg() as Double {
        return hasCompass ? -headingDeg : 0.0d;
    }

    //! Screen angle (degrees clockwise from 12 o'clock) of the Qibla pointer. Always equals
    //! qiblaBearingDeg + getDialRotationDeg() (mod 360), so the pointer stays locked to the
    //! Qibla azimuth on the rotating bezel; in [-180, 180] when a compass is live.
    public function getPointerScreenDeg() as Double {
        return hasCompass ? relativeDeltaDeg : qiblaBearingDeg;
    }

    //! Decide whether start() must power up GPS: no location, a fix of unknown age,
    //! a fix older than CACHE_STALE_SEC, or a future-dated fix (watch clock moved back).
    public function needsGpsRefresh(nowSec as Number) as Boolean {
        if (!hasLocation) {
            return true;
        }
        if (isLiveFix) {
            return false;
        }
        if (fixTimestampSec == null) {
            return true;
        }
        var ageSec = nowSec - (fixTimestampSec as Number);
        return (ageSec < 0 || ageSec > CACHE_STALE_SEC);
    }

    //! Manually trigger a fresh GPS satellite fix (auto-disables on lock or 90s timeout).
    public function requestGpsRefresh() as Void {
        if (!_running) {
            return;
        }
        beginGpsSearch(System.getTimer(), true);
        WatchUi.requestUpdate();
    }

    //! Deterministic helper to start GPS search tracking (used by requestGpsRefresh and unit tests).
    public function beginGpsSearch(nowMs as Number, enableHardware as Boolean) as Void {
        gpsState = GPS_SEARCHING;
        _gpsStartMs = nowMs;
        _gpsActive = true;
        if (enableHardware) {
            try {
                Position.enableLocationEvents(Position.LOCATION_CONTINUOUS, method(:onPosition));
            } catch (ex) {
                _gpsActive = false;
                gpsState = GPS_TIMEOUT;
            }
        }
    }

    //! Enforce indoor GPS safety timeout; returns true if timeout expired and GPS was stopped.
    public function checkGpsTimeout(nowMs as Number) as Boolean {
        if (_gpsActive && (nowMs - _gpsStartMs) >= GPS_TIMEOUT_MS) {
            stopGps();
            gpsState = isLiveFix ? GPS_LOCKED : GPS_TIMEOUT;
            return true;
        }
        return false;
    }

    //! Toggle haptic vibration feedback when aligned with Qibla.
    public function setHapticEnabled(enabled as Boolean) as Void {
        hapticEnabled = enabled;
        QiblaStorage.setHapticEnabled(enabled);
    }

    //! Update prayer time calculation method and invalidate cached schedule.
    public function setPrayerMethod(methodId as Number) as Void {
        if (methodId < 0 || methodId >= PrayerMath.METHOD_COUNT) {
            return;
        }
        prayerMethod = methodId;
        QiblaStorage.setPrayerMethod(methodId);
        _cachedPrayerTimes = null;
        WatchUi.requestUpdate();
    }

    //! Update Asr juristic method (Standard vs Hanafi) and invalidate cached schedule.
    public function setAsrMethod(method as Number) as Void {
        if (method != PrayerMath.ASR_STANDARD && method != PrayerMath.ASR_HANAFI) {
            return;
        }
        asrMethod = method;
        QiblaStorage.setAsrMethod(method);
        _cachedPrayerTimes = null;
        WatchUi.requestUpdate();
    }

    //! Validate and apply coordinates, recomputing Qibla bearing/distance and invalidating prayer cache.
    //! Returns true if accepted, false if coordinates are invalid.
    public function ingestCoordinates(
        lat as Double,
        lon as Double,
        timestampSec as Number?,
        live as Boolean
    ) as Boolean {
        if (!QiblaMath.isValidCoordinate(lat, lon)) {
            return false;
        }
        latDeg = lat;
        lonDeg = lon;
        fixTimestampSec = timestampSec;
        hasLocation = true;
        isLiveFix = live;
        distanceKm = QiblaMath.computeDistanceKm(lat, lon);
        atKaaba = (distanceKm < QiblaMath.AT_KAABA_RADIUS_KM);
        qiblaBearingDeg = atKaaba ? 0.0d : QiblaMath.computeQiblaBearing(lat, lon);
        _cachedPrayerTimes = null;
        if (atKaaba) {
            relativeDeltaDeg = 0.0d;
            resetAlignment();
        } else if (hasCompass) {
            updateAlignmentState(System.getTimer());
        }
        return true;
    }

    //! Apply the watch's system position (`Position.getInfo()`) at app start.
    //! Only USABLE/GOOD fixes are trusted as live; LAST_KNOWN/POOR fixes have an unknown
    //! age, so they are ingested with a null timestamp (never stamped "now") which keeps
    //! the stale-cache rule in `start()` requesting a fresh GPS fix (e.g. after travel).
    //! Returns true if the coordinates were applied.
    public function ingestSystemFix(
        lat as Double,
        lon as Double,
        accuracy as Position.Quality,
        nowSec as Number
    ) as Boolean {
        if (accuracy == Position.QUALITY_NOT_AVAILABLE || !QiblaMath.isValidCoordinate(lat, lon)) {
            return false;
        }
        var isFresh = (accuracy == Position.QUALITY_USABLE || accuracy == Position.QUALITY_GOOD);
        if (hasLocation && !isFresh) {
            return false;
        }
        ingestCoordinates(lat, lon, isFresh ? nowSec : null, isFresh);
        if (isFresh) {
            QiblaStorage.saveLocation(lat, lon, nowSec);
            gpsState = GPS_LOCKED;
        }
        return true;
    }

    //! Apply a live GPS callback fix. LAST_KNOWN samples carry no new information and are
    //! ignored so an old position is never persisted with a fresh timestamp. A USABLE/GOOD
    //! fix immediately powers down the GPS radio. Returns true if the fix was applied.
    public function applyGpsFix(
        lat as Double,
        lon as Double,
        accuracy as Position.Quality,
        nowSec as Number
    ) as Boolean {
        if (accuracy == Position.QUALITY_NOT_AVAILABLE || accuracy == Position.QUALITY_LAST_KNOWN) {
            return false;
        }
        var isGoodFix = (accuracy == Position.QUALITY_USABLE || accuracy == Position.QUALITY_GOOD);
        if (!ingestCoordinates(lat, lon, nowSec, isGoodFix)) {
            return false;
        }
        QiblaStorage.saveLocation(lat, lon, nowSec);

        // Immediately turn OFF GPS radio as soon as we get a usable/good fix!
        if (isGoodFix) {
            stopGps();
            gpsState = GPS_LOCKED;
        }
        return true;
    }

    //! Feed a raw true-north heading sample in radians (or null if temporarily unavailable)
    //! at timestamp `nowMs`. Applies circular low-pass smoothing, staleness fallback, and
    //! alignment hysteresis. Returns true if an alignment haptic event triggered on this step.
    public function ingestHeadingRad(rawHeadingRad as Float?, nowMs as Number) as Boolean {
        if (rawHeadingRad != null) {
            var hRad = (rawHeadingRad as Float).toDouble();
            var sinH = Math.sin(hRad).toDouble();
            var cosH = Math.cos(hRad).toDouble();

            if (!_filterInitialized) {
                _smoothSin = sinH;
                _smoothCos = cosH;
                _filterInitialized = true;
            } else {
                _smoothSin += HEADING_ALPHA * (sinH - _smoothSin);
                _smoothCos += HEADING_ALPHA * (cosH - _smoothCos);

                // Re-snap cleanly if opposite-angle average approaches zero vector
                var magSq = (_smoothSin * _smoothSin) + (_smoothCos * _smoothCos);
                if (magSq < 0.01d) {
                    _smoothSin = sinH;
                    _smoothCos = cosH;
                }
            }

            var smoothRad = Math.atan2(_smoothSin, _smoothCos).toDouble();
            headingDeg = QiblaMath.normalizeDegrees(smoothRad * QiblaMath.RAD_TO_DEG);
            hasCompass = true;
            _lastCompassMs = nowMs;
        } else if (hasCompass && (nowMs - _lastCompassMs) > COMPASS_STALE_MS) {
            hasCompass = false;
            _filterInitialized = false;
            resetAlignment();
        }

        return updateAlignmentState(nowMs);
    }

    //! Lazily compute (or return cached) 5 daily prayer times [Fajr..Isha] for a specific
    //! calendar date and timezone offset (seconds). Deterministic for unit/integration tests.
    public function getPrayerTimesForDate(
        year as Number,
        month as Number,
        day as Number,
        tzSec as Number
    ) as Array<Number>? {
        if (!hasLocation) {
            return null;
        }

        var needsCalc = (_cachedPrayerTimes == null) ||
            (_cachedPrayerYear != year) ||
            (_cachedPrayerMonth != month) ||
            (_cachedPrayerDay != day) ||
            (_cachedPrayerTz != tzSec) ||
            (_cachedPrayerLat != latDeg) ||
            (_cachedPrayerLon != lonDeg) ||
            (_cachedPrayerMethod != prayerMethod) ||
            (_cachedAsrMethod != asrMethod);

        if (needsCalc) {
            var jd = PrayerMath.julianDate(year, month, day);
            _cachedPrayerTimes = PrayerMath.computePrayerTimesForJd(
                latDeg,
                lonDeg,
                jd,
                tzSec,
                prayerMethod,
                asrMethod
            );
            _cachedPrayerYear = year;
            _cachedPrayerMonth = month;
            _cachedPrayerDay = day;
            _cachedPrayerTz = tzSec;
            _cachedPrayerJd = jd;
            _cachedPrayerLat = latDeg;
            _cachedPrayerLon = lonDeg;
            _cachedPrayerMethod = prayerMethod;
            _cachedAsrMethod = asrMethod;
        }

        return _cachedPrayerTimes;
    }

    //! Lazily compute (or return cached) today's 5 daily prayer times [Fajr..Isha]
    //! in minutes since local midnight. Runs strictly on demand in the foreground.
    public function getTodayPrayerTimes() as Array<Number>? {
        if (!hasLocation) {
            return null;
        }
        var nowMoment = Time.now();
        var info = Gregorian.info(nowMoment, Time.FORMAT_SHORT);
        var monthVal = info.month;
        var month = (monthVal instanceof Number) ? (monthVal as Number) : 1;
        var clockTime = System.getClockTime();
        return getPrayerTimesForDate(info.year, month, info.day, clockTime.timeZoneOffset);
    }

    //! Compute next upcoming prayer [prayerIdx, targetMin, minutesUntil, isTomorrow]
    //! on demand from today's cached schedule and the current watch clock.
    public function getNextPrayerInfo() as Array<Number>? {
        var todayTimes = getTodayPrayerTimes();
        if (todayTimes == null) {
            return null;
        }
        var clockTime = System.getClockTime();
        var nowMin = (clockTime.hour * 60) + clockTime.min;
        return PrayerMath.findNextPrayerFromToday(
            todayTimes,
            nowMin,
            latDeg,
            lonDeg,
            _cachedPrayerJd,
            _cachedPrayerTz,
            prayerMethod,
            asrMethod
        );
    }

    //! Position callback invoked by Toybox.Position when a GPS update arrives.
    public function onPosition(info as Position.Info) as Void {
        if (info.position == null) {
            return;
        }

        var deg = (info.position as Position.Location).toDegrees();
        if (applyGpsFix(deg[0].toDouble(), deg[1].toDouble(), info.accuracy, Time.now().value())) {
            WatchUi.requestUpdate();
        }
    }

    //! Periodic tick callback for compass sampling, alignment detection, and GPS timeout.
    public function onTimerTick() as Void {
        animTick = (animTick + 1) % 3600;
        checkGpsTimeout(System.getTimer());
        sampleCompassNow();
        WatchUi.requestUpdate();
    }

    //! Low-power 1 Hz keep-alive callback for magnetometer hardware on FR965/Fenix devices.
    public function onSensorData(data as Sensor.SensorData) as Void {
        // Intentionally lightweight: registering the listener keeps the onboard
        // magnetometer active so Sensor.getInfo().heading never freezes after glance launch.
    }

    //! Read current onboard magnetometer compass heading and feed it into the
    //! smoothing/alignment state machine.
    private function sampleCompassNow() as Void {
        var rawHeadingRad = readCompassHeadingRad();
        ingestHeadingRad(rawHeadingRad, System.getTimer());
    }

    //! Only the magnetometer-backed Sensor heading is trusted. Activity/Position headings are
    //! deliberately NOT used: on watches without a compass they report GPS course-over-ground
    //! (direction of travel, frozen when standing still), which does not tell which way the
    //! watch is pointing. Without a compass heading the UI falls back to N-up Bearing Mode.
    private function readCompassHeadingRad() as Float? {
        var sensorInfo = Sensor.getInfo();
        if (sensorInfo != null && sensorInfo.heading != null) {
            return sensorInfo.heading;
        }
        return null;
    }

    //! Compute relative turn delta and handle alignment hysteresis + gentle haptic tap.
    private function updateAlignmentState(nowMs as Number) as Boolean {
        if (!hasLocation || !hasCompass || atKaaba) {
            relativeDeltaDeg = 0.0d;
            resetAlignment();
            return false;
        }

        relativeDeltaDeg = QiblaMath.shortestAngleDelta(qiblaBearingDeg, headingDeg);
        var absDelta = (relativeDeltaDeg < 0.0d) ? -relativeDeltaDeg : relativeDeltaDeg;

        if (!isAligned) {
            if (absDelta <= ALIGN_ENTER_DEG) {
                isAligned = true;
                _alignedSinceMs = nowMs;
                _buzzedForCurrentLock = false;
            }
        } else {
            if (absDelta > ALIGN_EXIT_DEG) {
                resetAlignment();
            } else if (!_buzzedForCurrentLock && (nowMs - _alignedSinceMs) >= ALIGN_HOLD_MS) {
                _buzzedForCurrentLock = true;
                hapticTriggerCount += 1;
                triggerAlignHaptic();
                return true;
            }
        }
        return false;
    }

    private function startSensorListener() as Void {
        if (_sensorListenerActive || !(Sensor has :registerSensorDataListener)) {
            return;
        }
        try {
            Sensor.registerSensorDataListener(method(:onSensorData), {
                :period => 1,
                :magnetometer => {
                    :enabled => true,
                    :sampleRate => 1
                }
            });
            _sensorListenerActive = true;
        } catch (ex) {
            // Gracefully ignore on API 3.2.0 or devices without raw magnetometer listener
            _sensorListenerActive = false;
        }
    }

    private function stopSensorListener() as Void {
        if (_sensorListenerActive && (Sensor has :unregisterSensorDataListener)) {
            try {
                Sensor.unregisterSensorDataListener();
            } catch (ex) {
            }
        }
        _sensorListenerActive = false;
    }

    private function resetAlignment() as Void {
        isAligned = false;
        _alignedSinceMs = 0;
        _buzzedForCurrentLock = false;
    }

    //! Trigger a single crisp haptic tap when the watch locks onto the Qibla.
    private function triggerAlignHaptic() as Void {
        if (!hapticEnabled) {
            return;
        }
        if (Attention has :vibrate) {
            try {
                Attention.vibrate([new Attention.VibeProfile(60, 120)]);
            } catch (ex) {
                // Ignore on devices where vibration is restricted or disabled
            }
        }
    }

    private function stopGps() as Void {
        if (_gpsActive) {
            _gpsActive = false;
            try {
                Position.enableLocationEvents(Position.LOCATION_DISABLE, null);
            } catch (ex) {
            }
        }
    }

    private function startTimer(intervalMs as Number) as Void {
        stopTimer();
        _timer = new Timer.Timer();
        (_timer as Timer.Timer).start(method(:onTimerTick), intervalMs, true);
    }

    private function stopTimer() as Void {
        if (_timer != null) {
            (_timer as Timer.Timer).stop();
            _timer = null;
        }
    }
}

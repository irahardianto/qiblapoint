import Toybox.Application.Storage;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Test;
import Toybox.WatchUi;

//! Integration & Visual-Bounds Tests executed inside the live Garmin Connect IQ Simulator VM.
//! Exercises real device fonts, screen dimensions, BufferedBitmap rendering across every
//! UI state, circular bezel chord fitting, and end-to-end Storage -> State -> View flows.

//! Helper to allocate a real device Graphics.Dc compatible with API 3.2.0 through 5.2.0+.
(:debug, :typecheck(false))
function allocateTestBitmap(width as Number, height as Number) as Graphics.BufferedBitmap {
    if (Graphics has :createBufferedBitmap) {
        var ref = Graphics.createBufferedBitmap({
            :width => width,
            :height => height
        });
        return ref.get() as Graphics.BufferedBitmap;
    }
    return new Graphics.BufferedBitmap({
        :width => width,
        :height => height
    });
}

//! End-to-end integration: Storage -> QiblaState hydration -> Method/Asr switching -> Glance render.
(:test)
function testIntegrationStorageStateAndGlanceFlow(logger as Test.Logger) as Boolean {
    var prevLoc = QiblaStorage.loadLocation();
    var prevMethod = QiblaStorage.getPrayerMethod();
    var prevAsr = QiblaStorage.getAsrMethod();

    // Persist South Jakarta location + KEMENAG + Hanafi in local Storage
    QiblaStorage.saveLocation(-6.3329d, 106.7983d, 1797490000);
    QiblaStorage.setPrayerMethod(PrayerMath.METHOD_KEMENAG);
    QiblaStorage.setAsrMethod(PrayerMath.ASR_HANAFI);

    // Fresh QiblaState must hydrate saved preferences immediately
    var st = new QiblaState();
    Test.assertEqual(st.prayerMethod, PrayerMath.METHOD_KEMENAG);
    Test.assertEqual(st.asrMethod, PrayerMath.ASR_HANAFI);

    // Glance view tests run on all Glance-capable devices (API 3.2+ watches supporting WatchUi.GlanceView)
    if (WatchUi has :GlanceView) {
        var glance = new QiblaGlanceView();
        var settings = System.getDeviceSettings();
        var gw = (settings.screenWidth > 260) ? 260 : settings.screenWidth;

        var tallBmp = allocateTestBitmap(gw, 96);
        glance.onUpdate(tallBmp.getDc());
        tallBmp = null;

        var compactBmp = allocateTestBitmap(gw, 54);
        glance.onUpdate(compactBmp.getDc());
        compactBmp = null;

        // Also render Glance in uncached state
        Storage.deleteValue(QiblaStorage.KEY_LAT);
        Storage.deleteValue(QiblaStorage.KEY_LON);
        glance.onShow();
        var emptyBmp = allocateTestBitmap(gw, 80);
        glance.onUpdate(emptyBmp.getDc());
        emptyBmp = null;
        glance.onHide();
        Test.assert(!glance.isScrollTimerRunning());
    }

    // Restore original storage
    if (prevLoc != null) {
        var pl = prevLoc as Dictionary;
        var ts = (pl[:ts] instanceof Number) ? (pl[:ts] as Number) : 0;
        QiblaStorage.saveLocation(pl[:lat] as Double, pl[:lon] as Double, ts);
    } else {
        Storage.deleteValue(QiblaStorage.KEY_LAT);
        Storage.deleteValue(QiblaStorage.KEY_LON);
        Storage.deleteValue(QiblaStorage.KEY_TIMESTAMP);
    }
    QiblaStorage.setPrayerMethod(prevMethod);
    QiblaStorage.setAsrMethod(prevAsr);

    logger.debug("End-to-end Storage -> State -> Glance integration verified.");
    return true;
}

//! Integration test for Glance horizontal ping-pong marquee scrolling:
//! verifies overflow detection on narrow canvases (3-line, compact 2-line,
//! At-Kaaba, and uncached fallback), quiet dwell pauses, full forward-and-back
//! scroll cycle with clipped rendering, mid-scroll overflow clamping, direct
//! onScrollTick() guards, hide/re-show lifecycle, and zero-timer behavior
//! when content fits.
(:test)
function testIntegrationGlanceMarqueeScrolling(logger as Test.Logger) as Boolean {
    if (!(WatchUi has :GlanceView)) {
        logger.debug("Device does not support GlanceView; skipping Glance scroll test.");
        return true;
    }

    var prevLoc = QiblaStorage.loadLocation();
    var prevMethod = QiblaStorage.getPrayerMethod();
    var prevAsr = QiblaStorage.getAsrMethod();

    QiblaStorage.saveLocation(-6.3329d, 106.7983d, 1797490000);
    QiblaStorage.setPrayerMethod(PrayerMath.METHOD_KEMENAG);
    QiblaStorage.setAsrMethod(PrayerMath.ASR_STANDARD);

    var glance = new QiblaGlanceView();
    glance.onShow();

    // 1. Narrow Glance canvas (guarantees overflow on every supported watch font scale)
    var narrowBmp = allocateTestBitmap(110, 96);
    var narrowDc = narrowBmp.getDc();
    glance.onUpdate(narrowDc);

    var maxOv = glance.getMaxOverflow();
    Test.assertMessage(maxOv > 0, "Expected horizontal overflow on 110px Glance canvas");
    Test.assertEqual(glance.getScrollOffset(), 0);
    Test.assert(glance.isScrollTimerRunning());

    // Initial dwell ticks must produce zero offset movement (zero redundant redraws)
    Test.assert(!glance.advanceScroll());
    Test.assertEqual(glance.getScrollOffset(), 0);

    // Advance until scroll reaches full maxOverflow (forward pass)
    var reachedEnd = false;
    var sawMid = false;
    for (var step = 0; step < 300; step += 1) {
        var moved = glance.advanceScroll();
        var off = glance.getScrollOffset();
        Test.assert(off >= 0 && off <= maxOv);
        if (moved && off > 0 && off < maxOv && !sawMid) {
            sawMid = true;
            glance.onUpdate(narrowDc);
            // Exercise direct onScrollTick() callback path while visible
            glance.onScrollTick();
            Test.assert(glance.getScrollOffset() >= off);
        }
        if (glance.getScrollOffset() == maxOv) {
            reachedEnd = true;
            glance.onUpdate(narrowDc);
            break;
        }
    }
    Test.assertMessage(reachedEnd, "Glance marquee failed to reach maxOverflow=" + maxOv.toString());

    // Immediately after hitting maxOverflow, end dwell holds without moving
    Test.assert(!glance.advanceScroll());
    Test.assertEqual(glance.getScrollOffset(), maxOv);

    // Mid-scroll overflow clamping: widening canvas slightly while scrolled must clamp offset
    var midBmp = allocateTestBitmap(130, 96);
    glance.onUpdate(midBmp.getDc());
    var clampedOv = glance.getMaxOverflow();
    Test.assert(clampedOv < maxOv);
    Test.assert(glance.getScrollOffset() <= clampedOv);
    midBmp = null;

    // Return to narrow canvas and verify reverse ping-pong returns cleanly back to 0
    glance.onUpdate(narrowDc);
    var returnedStart = false;
    for (var back = 0; back < 300; back += 1) {
        glance.advanceScroll();
        var offBack = glance.getScrollOffset();
        Test.assert(offBack >= 0 && offBack <= maxOv);
        if (offBack == 0) {
            returnedStart = true;
            glance.onUpdate(narrowDc);
            break;
        }
    }
    Test.assertMessage(returnedStart, "Glance marquee failed to return to offset 0");
    narrowBmp = null;

    // 2. Compact 2-line Glance fallback (short height) also detects overflow & scrolls cleanly
    var compactBmp = allocateTestBitmap(110, 54);
    glance.onUpdate(compactBmp.getDc());
    Test.assert(glance.getMaxOverflow() > 0);
    Test.assert(glance.isScrollTimerRunning());
    compactBmp = null;

    // 3. At-the-Kaaba location updates cached summary cleanly and resets scroll
    QiblaStorage.saveLocation(QiblaMath.KAABA_LAT_DEG, QiblaMath.KAABA_LON_DEG, 1797490100);
    glance.onShow();
    var kaabaBmp = allocateTestBitmap(110, 54);
    glance.onUpdate(kaabaBmp.getDc());
    Test.assertEqual(glance.getScrollOffset(), 0);
    kaabaBmp = null;

    // 4. Uncached narrow Glance renders Qibla-only 2-line fallback cleanly
    Storage.deleteValue(QiblaStorage.KEY_LAT);
    Storage.deleteValue(QiblaStorage.KEY_LON);
    glance.onShow();
    var uncachedBmp = allocateTestBitmap(110, 80);
    glance.onUpdate(uncachedBmp.getDc());
    Test.assertEqual(glance.getScrollOffset(), 0);
    uncachedBmp = null;

    // Restore Jakarta location for wide-canvas and hide/re-show checks
    QiblaStorage.saveLocation(-6.3329d, 106.7983d, 1797490000);
    glance.onShow();

    // 5. Wide canvas where all lines fit must stop timer and report zero overflow
    var settings = System.getDeviceSettings();
    var wideW = (settings.screenWidth >= 340) ? settings.screenWidth : 340;
    var wideBmp = allocateTestBitmap(wideW, 96);
    glance.onUpdate(wideBmp.getDc());
    Test.assertEqual(glance.getMaxOverflow(), 0);
    Test.assertEqual(glance.getScrollOffset(), 0);
    Test.assert(!glance.isScrollTimerRunning());
    Test.assert(!glance.advanceScroll());
    wideBmp = null;

    // 6. Hide -> tick-while-hidden -> re-show lifecycle
    var cycleBmp = allocateTestBitmap(110, 96);
    var cycleDc = cycleBmp.getDc();
    glance.onUpdate(cycleDc);
    Test.assert(glance.isScrollTimerRunning());
    Test.assert(glance.getMaxOverflow() > 0);

    glance.onHide();
    Test.assert(!glance.isScrollTimerRunning());
    Test.assertEqual(glance.getScrollOffset(), 0);
    Test.assertEqual(glance.getMaxOverflow(), 0);

    // Calling onScrollTick() while hidden must remain a safe no-op
    glance.onScrollTick();
    Test.assert(!glance.isScrollTimerRunning());
    Test.assertEqual(glance.getScrollOffset(), 0);

    // Re-showing restarts marquee timer cleanly from offset 0
    glance.onShow();
    glance.onUpdate(cycleDc);
    Test.assert(glance.isScrollTimerRunning());
    Test.assertEqual(glance.getScrollOffset(), 0);

    // Final teardown
    glance.onHide();
    Test.assert(!glance.isScrollTimerRunning());
    cycleBmp = null;

    // Restore original storage
    if (prevLoc != null) {
        var pl = prevLoc as Dictionary;
        var ts = (pl[:ts] instanceof Number) ? (pl[:ts] as Number) : 0;
        QiblaStorage.saveLocation(pl[:lat] as Double, pl[:lon] as Double, ts);
    } else {
        Storage.deleteValue(QiblaStorage.KEY_LAT);
        Storage.deleteValue(QiblaStorage.KEY_LON);
        Storage.deleteValue(QiblaStorage.KEY_TIMESTAMP);
    }
    QiblaStorage.setPrayerMethod(prevMethod);
    QiblaStorage.setAsrMethod(prevAsr);

    logger.debug("Glance ping-pong marquee scrolling & timer lifecycle verified (maxOv=" + maxOv.toString() + "px).");
    return true;
}

//! Render all 3 main views (Compass, Qibla Info, Prayer Times) onto a real device-sized
//! BufferedBitmap across every application state to guarantee zero runtime crashes.
(:test)
function testIntegrationAllViewsRenderAcrossStates(logger as Test.Logger) as Boolean {
    var settings = System.getDeviceSettings();
    var w = settings.screenWidth;
    var h = settings.screenHeight;
    var bmp = allocateTestBitmap(w, h);
    var dc = bmp.getDc();

    var st = new QiblaState();
    st.hapticEnabled = false;
    var compassView = new QiblaCompassView(st);
    var detailsView = new QiblaDetailsView(st);
    var prayersView = new QiblaPrayerTimesView(st);

    // State 1: No GPS fix yet (Searching)
    st.beginGpsSearch(1000, false);
    compassView.onUpdate(dc);
    detailsView.onUpdate(dc);
    prayersView.onUpdate(dc);

    // State 2: GPS Timeout with no cached fix
    st.checkGpsTimeout(100000);
    Test.assertEqual(st.gpsState, st.GPS_TIMEOUT);
    compassView.onUpdate(dc);

    // State 3: Valid location, Bearing Mode (no compass heading)
    Test.assert(st.ingestCoordinates(-6.3329d, 106.7983d, 1797490000, true));
    compassView.onUpdate(dc);
    detailsView.onUpdate(dc);
    prayersView.onUpdate(dc);

    // State 4: Guiding LEFT (heading 330 deg -> turn left 35 deg to 295 deg)
    st.ingestHeadingRad(degToRadFloat(330.0d), 2000);
    Test.assert(st.hasCompass);
    Test.assert(!st.isAligned);
    compassView.onUpdate(dc);
    detailsView.onUpdate(dc);

    // State 5: Guiding RIGHT (heading 255 deg -> turn right 40 deg to 295 deg)
    for (var i = 0; i < 25; i += 1) {
        st.ingestHeadingRad(degToRadFloat(255.0d), 2100 + (i * 50));
    }
    compassView.onUpdate(dc);

    // State 6: Aligned lock (heading matches Qibla)
    for (var j = 0; j < 30; j += 1) {
        st.ingestHeadingRad(degToRadFloat(st.qiblaBearingDeg), 4000 + (j * 50));
    }
    Test.assert(st.isAligned);
    compassView.onUpdate(dc);
    detailsView.onUpdate(dc);
    prayersView.onUpdate(dc);

    // State 7: At the Kaaba (< 0.5 km)
    Test.assert(st.ingestCoordinates(QiblaMath.KAABA_LAT_DEG, QiblaMath.KAABA_LON_DEG, 1797490100, true));
    Test.assert(st.atKaaba);
    compassView.onUpdate(dc);
    detailsView.onUpdate(dc);

    // State 8: Polar latitude (Tromso 69.65 N) -> verify prayer & details render cleanly
    Test.assert(st.ingestCoordinates(69.6492d, 18.9553d, 1797490200, true));
    prayersView.onUpdate(dc);
    detailsView.onUpdate(dc);

    bmp = null;
    logger.debug("All 3 views rendered cleanly across 8 states at " + w.toString() + "x" + h.toString() + ".");
    return true;
}

//! Real-device typography & circular bezel bounds integration test:
//! Uses the target device's actual system fonts to guarantee zero ring overlap
//! in the Compass medallion and zero bezel clipping on Qibla Info & Prayer Times.
(:test)
function testIntegrationTypographyAndCircularBounds(logger as Test.Logger) as Boolean {
    var settings = System.getDeviceSettings();
    var w = settings.screenWidth;
    var h = settings.screenHeight;
    var r = ((w < h) ? w : h) / 2;
    var cy = h / 2;

    // Small bitmap is sufficient to query genuine device font metrics via dc
    var bmp = allocateTestBitmap(64, 64);
    var dc = bmp.getDc();

    // 1. Compass center medallion fit assertions
    var rMed = (r * 0.46d).toNumber();
    var penArc = (r * 0.022d).toNumber();
    if (penArc < 3) {
        penArc = 3;
    }
    var degR = (r >= 170) ? 4 : 3;
    var degGap = (r >= 170) ? 4 : 2;
    var degTotalW = degGap + (degR * 2);

    var bearingFont = QiblaCompassView.selectMedallionFont(dc, "295", rMed, degTotalW);
    var numW = dc.getTextWidthInPixels("295", bearingFont) + degTotalW;
    var numH = dc.getFontHeight(bearingFont);
    var xtinyH = dc.getFontHeight(Graphics.FONT_XTINY);

    // Bearing digits + degree ring must stay well inside the medallion diameter
    Test.assertMessage(
        numW <= (rMed * 1.45d).toNumber(),
        "Medallion bearing width overflow: " + numW.toString() + " > " + (rMed * 1.45d).toNumber().toString()
    );
    Test.assertMessage(
        numH <= (rMed * 0.62d).toNumber(),
        "Medallion bearing height overflow: " + numH.toString() + " > " + (rMed * 0.62d).toNumber().toString()
    );

    // Top & bottom medallion labels must fit strictly inside the circular chord at labelOffset
    var labelOffset = (numH / 2) + (xtinyH / 2) + ((r >= 170) ? 3 : 1);
    var maxOffset = rMed - (xtinyH / 2) - penArc - 10;
    if (labelOffset > maxOffset) {
        labelOffset = maxOffset;
    }
    var medChord = QiblaUi.safeChordWidth(rMed, labelOffset, penArc + 4);
    var medPairs = [
        ["QIBLA", "QIBLA"],
        ["ALIGNED", "LOCK"],
        ["BEARING", "QIBLA"],
        ["HDG 295", "295"],
        ["< 180 L", "< 180"],
        ["180 R >", "180 >"]
    ] as Array<Array<String> >;
    for (var i = 0; i < medPairs.size(); i += 1) {
        var fitted = QiblaCompassView.fitMedallionLabel(dc, medPairs[i][0], medPairs[i][1], medChord);
        var lw = dc.getTextWidthInPixels(fitted, Graphics.FONT_XTINY);
        Test.assertMessage(
            lw <= medChord,
            "Medallion label '" + fitted + "' (" + lw.toString() + "px) exceeds chord (" + medChord.toString() + "px)"
        );
    }

    // 2. Round-screen bezel chord assertions for Info & Prayer Times headers, footers & card corners
    if (settings.screenShape == System.SCREEN_SHAPE_ROUND) {
        var infoHeaderY = (h * 0.11d).toNumber();
        var infoHeaderChord = QiblaUi.safeChordWidth(r, cy - infoHeaderY, 6);
        var infoHeaderW = dc.getTextWidthInPixels("QIBLA INFO", Graphics.FONT_XTINY);
        Test.assertMessage(
            infoHeaderW <= infoHeaderChord,
            "QIBLA INFO clipped: " + infoHeaderW.toString() + " > " + infoHeaderChord.toString()
        );

        var prayerHeaderY = (h * 0.105d).toNumber();
        var prayerHeaderChord = QiblaUi.safeChordWidth(r, cy - prayerHeaderY, 6);
        var prayerHeaderW = dc.getTextWidthInPixels("PRAYER TIMES", Graphics.FONT_XTINY);
        Test.assertMessage(
            prayerHeaderW <= prayerHeaderChord,
            "PRAYER TIMES clipped: " + prayerHeaderW.toString() + " > " + prayerHeaderChord.toString()
        );

        var footerY = (h * 0.865d).toNumber();
        var footerChord = QiblaUi.safeChordWidth(r, footerY - cy, 6);
        var footerW = dc.getTextWidthInPixels("START: Refresh GPS", Graphics.FONT_XTINY);
        Test.assertMessage(
            footerW <= footerChord,
            "Details footer clipped: " + footerW.toString() + " > " + footerChord.toString()
        );

        // Info telemetry card bottom edge (0.775h) must stay strictly inside round bezel chord
        var cardW = (r * 0.72d).toNumber() * 2;
        var cardBotChord = QiblaUi.safeChordWidth(r, (h * 0.775d).toNumber() - cy, 4);
        Test.assertMessage(
            cardW <= cardBotChord,
            "Details card width (" + cardW.toString() + ") exceeds bottom chord (" + cardBotChord.toString() + ")"
        );

        // Compact coordinates inside the card must fit within card width
        var coordW = dc.getTextWidthInPixels("6.333 S, 106.798 E", Graphics.FONT_XTINY);
        Test.assertMessage(
            coordW <= cardW,
            "Details coords (" + coordW.toString() + ") exceed card width (" + cardW.toString() + ")"
        );
    }

    // 3. Prayer Times 5-row vertical spacing must never overlap
    var rowStep = (h * 0.112d).toNumber();
    Test.assertMessage(
        xtinyH <= rowStep,
        "Prayer row font height (" + xtinyH.toString() + ") exceeds rowStep (" + rowStep.toString() + ")"
    );

    bmp = null;
    logger.debug("Device typography & circular bounds verified for " + w.toString() + "x" + h.toString() + ".");
    return true;
}

//! Integration test for 3-page navigation wrap-around, Compass exit behavior,
//! and all Prayer Method / Asr School menu symbol resolvers.
(:test)
function testIntegrationNavigationAndMenuResolvers(logger as Test.Logger) as Boolean {
    // Forward 3-page wrap: Compass(0) -> Details(1) -> Prayers(2) -> Compass(0)
    Test.assertEqual(QiblaPages.nextPage(QiblaPages.COMPASS), QiblaPages.DETAILS);
    Test.assertEqual(QiblaPages.nextPage(QiblaPages.DETAILS), QiblaPages.PRAYERS);
    Test.assertEqual(QiblaPages.nextPage(QiblaPages.PRAYERS), QiblaPages.COMPASS);

    // Reverse 3-page wrap: Compass(0) -> Prayers(2) -> Details(1) -> Compass(0)
    Test.assertEqual(QiblaPages.prevPage(QiblaPages.COMPASS), QiblaPages.PRAYERS);
    Test.assertEqual(QiblaPages.prevPage(QiblaPages.PRAYERS), QiblaPages.DETAILS);
    Test.assertEqual(QiblaPages.prevPage(QiblaPages.DETAILS), QiblaPages.COMPASS);

    // Delegate onBack on Compass returns false so watch exits app cleanly
    var st = new QiblaState();
    var compassDelegate = new QiblaDelegate(st, QiblaPages.COMPASS);
    Test.assert(!compassDelegate.onBack());

    // All 6 Prayer Calculation Method menu symbols resolve accurately
    Test.assertEqual(QiblaMethodMenuDelegate.resolveMethodId(:method_mwl), PrayerMath.METHOD_MWL);
    Test.assertEqual(QiblaMethodMenuDelegate.resolveMethodId(:method_isna), PrayerMath.METHOD_ISNA);
    Test.assertEqual(QiblaMethodMenuDelegate.resolveMethodId(:method_egypt), PrayerMath.METHOD_EGYPT);
    Test.assertEqual(QiblaMethodMenuDelegate.resolveMethodId(:method_makkah), PrayerMath.METHOD_MAKKAH);
    Test.assertEqual(QiblaMethodMenuDelegate.resolveMethodId(:method_karachi), PrayerMath.METHOD_KARACHI);
    Test.assertEqual(QiblaMethodMenuDelegate.resolveMethodId(:method_kemenag), PrayerMath.METHOD_KEMENAG);
    Test.assertEqual(QiblaMethodMenuDelegate.resolveMethodId(:unknown), PrayerMath.METHOD_MWL);

    // Both Asr School menu symbols resolve accurately
    Test.assertEqual(QiblaAsrMenuDelegate.resolveAsrMethod(:asr_standard), PrayerMath.ASR_STANDARD);
    Test.assertEqual(QiblaAsrMenuDelegate.resolveAsrMethod(:asr_hanafi), PrayerMath.ASR_HANAFI);
    Test.assertEqual(QiblaAsrMenuDelegate.resolveAsrMethod(:unknown), PrayerMath.ASR_STANDARD);

    logger.debug("Navigation wrap-around and menu ID resolvers verified.");
    return true;
}

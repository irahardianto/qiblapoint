import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

//! Ultra-lightweight widget-loop Glance view.
//! Uses zero GPS and zero sensor battery — reads only the cached location from
//! local storage and computes Qibla bearing, distance, and the next upcoming
//! prayer time strictly on demand using the watch clock.
//! Supports smooth horizontal ping-pong marquee scrolling whenever a rendered
//! line (such as a long next-prayer label on narrow Glance canvases) exceeds
//! the available text width, with zero timer overhead when all lines fit.
(:glance)
class QiblaGlanceView extends WatchUi.GlanceView {

    // Horizontal marquee timing (100ms ticks; zero redraws during start/end dwell pauses)
    private const SCROLL_TICK_MS as Number = 100;
    private const PAUSE_START_TICKS as Number = 10; // ~1.0s initial dwell
    private const PAUSE_END_TICKS as Number = 12;   // ~1.2s end dwell

    private var _hasCached as Boolean = false;
    private var _qiblaLine as String = "Open to locate";
    private var _compactHeader as String = "QIBLAPOINT";
    private var _prayerLine as String = "";
    private var _lastCalcMin as Number = -1;

    private var _isVisible as Boolean = false;
    private var _scrollTimer as Timer.Timer? = null;
    private var _scrollOffset as Number = 0;
    private var _scrollDir as Number = 1;
    private var _pauseTicks as Number = 0;
    private var _maxOverflow as Number = 0;
    private var _scrollStepPx as Number = 2;

    public function initialize() {
        GlanceView.initialize();
        resetScroll();
        refreshCachedSummary();
    }

    public function onShow() as Void {
        _isVisible = true;
        _lastCalcMin = -1;
        resetScroll();
        refreshCachedSummary();
    }

    public function onHide() as Void {
        _isVisible = false;
        _maxOverflow = 0;
        stopScrollTimer();
        resetScroll();
    }

    public function getScrollOffset() as Number {
        return _scrollOffset;
    }

    public function getMaxOverflow() as Number {
        return _maxOverflow;
    }

    public function isScrollTimerRunning() as Boolean {
        return (_scrollTimer != null);
    }

    //! Advance horizontal ping-pong scroll state by one tick.
    //! Returns true only when the pixel offset changes (dwell ticks emit zero redraws).
    public function advanceScroll() as Boolean {
        if (_maxOverflow <= 0) {
            return false;
        }
        if (_pauseTicks > 0) {
            _pauseTicks -= 1;
            return false;
        }

        var prev = _scrollOffset;
        if (_scrollDir > 0) {
            _scrollOffset += _scrollStepPx;
            if (_scrollOffset >= _maxOverflow) {
                _scrollOffset = _maxOverflow;
                _scrollDir = -1;
                _pauseTicks = PAUSE_END_TICKS;
            }
        } else {
            _scrollOffset -= _scrollStepPx;
            if (_scrollOffset <= 0) {
                _scrollOffset = 0;
                _scrollDir = 1;
                _pauseTicks = PAUSE_START_TICKS;
            }
        }
        return (_scrollOffset != prev);
    }

    public function onScrollTick() as Void {
        if (!_isVisible || _maxOverflow <= 0) {
            stopScrollTimer();
            return;
        }
        if (advanceScroll()) {
            WatchUi.requestUpdate();
        }
    }

    private function resetScroll() as Void {
        _scrollOffset = 0;
        _scrollDir = 1;
        _pauseTicks = PAUSE_START_TICKS;
    }

    private function ensureScrollTimer() as Void {
        if (_scrollTimer != null) {
            return;
        }
        try {
            var timer = new Timer.Timer();
            timer.start(method(:onScrollTick), SCROLL_TICK_MS, true);
            _scrollTimer = timer;
        } catch (ex) {
            _scrollTimer = null;
        }
    }

    private function stopScrollTimer() as Void {
        if (_scrollTimer != null) {
            (_scrollTimer as Timer.Timer).stop();
            _scrollTimer = null;
        }
    }

    private function syncScrollState(maxOverflow as Number, availableW as Number) as Void {
        _maxOverflow = maxOverflow;
        _scrollStepPx = (availableW >= 200) ? 3 : 2;
        if (_maxOverflow <= 0) {
            resetScroll();
            stopScrollTimer();
            return;
        }
        if (_scrollOffset > _maxOverflow) {
            _scrollOffset = _maxOverflow;
        }
        if (_isVisible) {
            ensureScrollTimer();
        }
    }

    private function refreshCachedSummary() as Void {
        var clockTime = System.getClockTime();
        var nowMin = (clockTime.hour * 60) + clockTime.min;
        _lastCalcMin = nowMin;

        var prevQibla = _qiblaLine;
        var prevHeader = _compactHeader;
        var prevPrayer = _prayerLine;

        var cached = QiblaStorage.loadLocation();
        if (cached == null) {
            _hasCached = false;
            _qiblaLine = "Open to locate";
            _compactHeader = "QIBLAPOINT";
            _prayerLine = "";
        } else {
            var lat = cached[:lat] as Double;
            var lon = cached[:lon] as Double;
            var distKm = QiblaMath.computeDistanceKm(lat, lon);
            var settings = System.getDeviceSettings();
            var useStatute = (settings.distanceUnits == System.UNIT_STATUTE);

            _hasCached = true;
            if (distKm < QiblaMath.AT_KAABA_RADIUS_KM) {
                _qiblaLine = "At the Kaaba";
                _compactHeader = "AT KAABA";
            } else {
                var bearing = QiblaMath.computeQiblaBearing(lat, lon);
                var bearingInt = Math.round(bearing).toNumber() % 360;
                var cardinal = QiblaMath.bearingToCardinal(bearing);
                var distStr = QiblaMath.formatDistance(distKm, useStatute);
                _qiblaLine = bearingInt.toString() + " " + cardinal + " / " + distStr;
                _compactHeader = "QIBLA " + bearingInt.toString() + " " + cardinal;
            }

            // Compute next prayer on demand using watch clock & cached coordinates
            var nextInfo = PrayerMath.computeNextPrayerNow(
                lat,
                lon,
                Time.now(),
                clockTime.timeZoneOffset,
                QiblaStorage.getPrayerMethod(),
                QiblaStorage.getAsrMethod()
            );
            _prayerLine = PrayerMath.formatNextSummary(nextInfo, settings.is24Hour, true);
        }

        if (!prevQibla.equals(_qiblaLine) ||
            !prevHeader.equals(_compactHeader) ||
            !prevPrayer.equals(_prayerLine)) {
            resetScroll();
        }
    }

    //! Draw a single left-aligned Glance text line inside [x .. x + maxW].
    //! When the rendered string exceeds `maxW`, clips horizontally so the left
    //! emblem is never overwritten and shifts left by the clamped scroll offset.
    //! Returns the line's horizontal overflow in pixels (0 when it fits).
    private function drawScrollableLine(
        dc as Dc,
        text as String,
        font as Graphics.FontDefinition,
        color as Number,
        x as Number,
        y as Number,
        maxW as Number,
        canvasH as Number
    ) as Number {
        var textW = dc.getTextWidthInPixels(text, font);
        var overflow = textW - maxW;
        if (overflow <= 0 || !(dc has :setClip)) {
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.drawText(
                x,
                y,
                font,
                text,
                Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER
            );
            return 0;
        }

        var offset = (_scrollOffset > overflow) ? overflow : _scrollOffset;

        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.setClip(x, 0, maxW, canvasH);
        dc.drawText(
            x - offset,
            y,
            font,
            text,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER
        );
        dc.clearClip();
        return overflow;
    }

    public function onUpdate(dc as Dc) as Void {
        var clockTime = System.getClockTime();
        var nowMin = (clockTime.hour * 60) + clockTime.min;
        if (nowMin != _lastCalcMin) {
            refreshCachedSummary();
        }

        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }

        var w = dc.getWidth();
        var h = dc.getHeight();
        var cy = h / 2;

        dc.setColor(QiblaUi.COLOR_BG, QiblaUi.COLOR_BG);
        dc.clear();

        // Compact Kaaba emblem on the left
        var iconSize = (h * 0.42d).toNumber();
        if (iconSize < 18) {
            iconSize = 18;
        } else if (iconSize > 34) {
            iconSize = 34;
        }
        var half = iconSize / 2;
        var ix = 6;
        QiblaUi.drawKaabaEmblem(
            dc,
            ix + half,
            cy,
            half,
            _hasCached ? QiblaUi.COLOR_EMERALD : QiblaUi.COLOR_GOLD,
            false
        );

        var rightPad = (w >= 240) ? 8 : ((w >= 160) ? 6 : 4);
        var textX = ix + iconSize + 10;
        if ((w - textX - rightPad) < 40) {
            textX = ix + iconSize + 6;
        }
        var availableW = w - textX - rightPad;
        if (availableW < 1) {
            availableW = 1;
        }

        var maxOverflow = 0;

        if (!_hasCached || _prayerLine.length() == 0) {
            // 2-line Qibla-only layout (uncached or polar edge case)
            var ov1 = drawScrollableLine(
                dc,
                "QIBLAPOINT",
                Graphics.FONT_XTINY,
                QiblaUi.COLOR_GOLD,
                textX,
                (h * 0.30d).toNumber(),
                availableW,
                h
            );
            if (ov1 > maxOverflow) {
                maxOverflow = ov1;
            }

            var fallbackFont = QiblaUi.pickFittingFont(
                dc,
                _qiblaLine,
                [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontDefinition>,
                availableW,
                (h * 0.45d).toNumber(),
                0
            );
            var ov2 = drawScrollableLine(
                dc,
                _qiblaLine,
                fallbackFont,
                _hasCached ? QiblaUi.COLOR_TEXT_WHITE : QiblaUi.COLOR_TEXT_MUTED,
                textX,
                (h * 0.68d).toNumber(),
                availableW,
                h
            );
            if (ov2 > maxOverflow) {
                maxOverflow = ov2;
            }

            syncScrollState(maxOverflow, availableW);
            return;
        }

        var xtinyH = dc.getFontHeight(Graphics.FONT_XTINY);
        var tinyH = dc.getFontHeight(Graphics.FONT_TINY);

        if (h >= (xtinyH * 3) + 2) {
            // 3-line layout: Title -> Qibla bearing/distance -> Companion Next Prayer
            var qiblaFont = (h >= ((xtinyH * 2) + tinyH + 4) &&
                dc.getTextWidthInPixels(_qiblaLine, Graphics.FONT_TINY) <= availableW)
                ? Graphics.FONT_TINY
                : Graphics.FONT_XTINY;

            var ovTitle = drawScrollableLine(
                dc,
                "QIBLAPOINT",
                Graphics.FONT_XTINY,
                QiblaUi.COLOR_GOLD,
                textX,
                (h * 0.19d).toNumber(),
                availableW,
                h
            );
            if (ovTitle > maxOverflow) {
                maxOverflow = ovTitle;
            }

            var ovQibla = drawScrollableLine(
                dc,
                _qiblaLine,
                qiblaFont,
                QiblaUi.COLOR_TEXT_WHITE,
                textX,
                (h * 0.50d).toNumber(),
                availableW,
                h
            );
            if (ovQibla > maxOverflow) {
                maxOverflow = ovQibla;
            }

            var ovPrayer = drawScrollableLine(
                dc,
                _prayerLine,
                Graphics.FONT_XTINY,
                QiblaUi.COLOR_EMERALD_BRIGHT,
                textX,
                (h * 0.81d).toNumber(),
                availableW,
                h
            );
            if (ovPrayer > maxOverflow) {
                maxOverflow = ovPrayer;
            }
        } else {
            // Compact 2-line fallback for ultra-short Glance heights
            var ovHeader = drawScrollableLine(
                dc,
                _compactHeader,
                Graphics.FONT_XTINY,
                QiblaUi.COLOR_GOLD,
                textX,
                (h * 0.30d).toNumber(),
                availableW,
                h
            );
            if (ovHeader > maxOverflow) {
                maxOverflow = ovHeader;
            }

            var prayerFont = ((xtinyH + tinyH + 2) <= h &&
                dc.getTextWidthInPixels(_prayerLine, Graphics.FONT_TINY) <= availableW)
                ? Graphics.FONT_TINY
                : Graphics.FONT_XTINY;
            var ovCompactPrayer = drawScrollableLine(
                dc,
                _prayerLine,
                prayerFont,
                QiblaUi.COLOR_TEXT_WHITE,
                textX,
                (h * 0.68d).toNumber(),
                availableW,
                h
            );
            if (ovCompactPrayer > maxOverflow) {
                maxOverflow = ovCompactPrayer;
            }
        }

        syncScrollState(maxOverflow, availableW);
    }
}

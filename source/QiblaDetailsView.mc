import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

//! Secondary Qibla Info & Telemetry screen (Page 2 of 3).
//! Displays exact Qibla bearing, distance to Makkah, live watch compass heading,
//! next prayer summary, GPS fix status, and compact coordinates within safe round margins.
class QiblaDetailsView extends WatchUi.View {

    private var _state as QiblaState;

    public function initialize(state as QiblaState) {
        View.initialize();
        _state = state;
    }

    public function onShow() as Void {
        _state.setFastMode(false);
    }

    public function onUpdate(dc as Dc) as Void {
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }

        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var cy = h / 2;
        var r = ((w < h) ? w : h) / 2;

        dc.setColor(QiblaUi.COLOR_BG, QiblaUi.COLOR_BG);
        dc.clear();

        // Compact safe top header (guaranteed never to clip against round bezel)
        dc.setColor(QiblaUi.COLOR_GOLD, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            cx,
            (h * 0.11d).toNumber(),
            Graphics.FONT_XTINY,
            "QIBLA INFO",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );

        // Subtle Garmin-native 2 o'clock START action indicator arc
        QiblaUi.drawStartHintArc(dc, cx, cy, r, QiblaUi.COLOR_GOLD);

        if (!_state.hasLocation) {
            dc.setColor(QiblaUi.COLOR_TEXT_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(
                cx,
                (h * 0.44d).toNumber(),
                Graphics.FONT_SMALL,
                "Waiting for GPS",
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
            );

            dc.setColor(QiblaUi.COLOR_TEXT_MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(
                cx,
                (h * 0.58d).toNumber(),
                Graphics.FONT_XTINY,
                "Move outdoors / window",
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
            );

            dc.setColor(QiblaUi.COLOR_TEXT_MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(
                cx,
                (h * 0.86d).toNumber(),
                Graphics.FONT_XTINY,
                "START: Retry GPS",
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
            );

            QiblaUi.drawPageDots(dc, cx, cy, r, 1);
            return;
        }

        var settings = System.getDeviceSettings();
        var useStatute = (settings.distanceUnits == System.UNIT_STATUTE);

        // Hero Bearing line with crisp vector degree circle (e.g. "295.2° WNW")
        var heroY = (h * 0.225d).toNumber();
        if (_state.atKaaba) {
            dc.setColor(QiblaUi.COLOR_EMERALD_BRIGHT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(
                cx,
                heroY,
                Graphics.FONT_SMALL,
                "At the Kaaba",
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
            );
        } else {
            drawHeroBearing(dc, cx, heroY, r);
        }

        // Distance subtitle
        var distStr = QiblaMath.formatDistance(_state.distanceKm, useStatute) + " to Makkah";
        dc.setColor(QiblaUi.COLOR_EMERALD_BRIGHT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            cx,
            (h * 0.315d).toNumber(),
            Graphics.FONT_XTINY,
            distStr,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );

        // Structured dark telemetry card within safe circular chord
        var cardHalfW = (r * 0.72d).toNumber();
        var cardX = cx - cardHalfW;
        var cardW = cardHalfW * 2;
        var cardTop = (h * 0.38d).toNumber();
        var cardH = (h * 0.395d).toNumber();
        var cardRadius = (r >= 170) ? 14 : 8;

        dc.setColor(QiblaUi.COLOR_CARD_BG, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(cardX, cardTop, cardW, cardH, cardRadius);
        dc.setColor(QiblaUi.COLOR_CARD_BORDER, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawRoundedRectangle(cardX, cardTop, cardW, cardH, cardRadius);

        var padX = (r >= 170) ? 16 : 9;
        var leftX = cardX + padX;
        var rightX = cardX + cardW - padX;
        var rowH = cardH / 4;

        // Subtle horizontal dividers between the 4 diagnostic rows
        dc.setColor(QiblaUi.COLOR_DIVIDER, Graphics.COLOR_TRANSPARENT);
        for (var d = 1; d < 4; d += 1) {
            var lineY = cardTop + (d * rowH);
            dc.drawLine(cardX + padX, lineY, cardX + cardW - padX, lineY);
        }

        // Row 1: Live Watch Compass Heading (for instant cross-check vs native compass/phone)
        var compVal = "No Compass";
        var compColor = QiblaUi.COLOR_TEXT_MUTED;
        if (_state.hasCompass) {
            var hdgInt = Math.round(_state.headingDeg).toNumber() % 360;
            compVal = hdgInt.toString() + " " + QiblaMath.bearingToCardinal(_state.headingDeg);
            compColor = QiblaUi.COLOR_TEXT_WHITE;
        }
        drawCardRow(dc, leftX, rightX, cardTop + (rowH / 2), "Compass", compVal, compColor);

        // Row 2: Next Upcoming Prayer summary
        var nextVal = "--:--";
        var nextInfo = _state.getNextPrayerInfo();
        if (nextInfo != null && nextInfo[0] != PrayerMath.INVALID_TIME) {
            nextVal = PrayerMath.getPrayerName(nextInfo[0]) + " " +
                PrayerMath.formatClockTime(nextInfo[1], settings.is24Hour, (w < 280));
        }
        drawCardRow(dc, leftX, rightX, cardTop + rowH + (rowH / 2), "Next", nextVal, QiblaUi.COLOR_GOLD);

        // Row 3: GPS Status
        var gpsVal = "";
        var gpsColor = QiblaUi.COLOR_GOLD;
        if (_state.gpsState == _state.GPS_SEARCHING) {
            gpsVal = "Updating...";
            gpsColor = QiblaUi.COLOR_GPS_SEARCH;
        } else if (_state.isLiveFix) {
            gpsVal = "Live Lock";
            gpsColor = QiblaUi.COLOR_EMERALD_BRIGHT;
        } else {
            gpsVal = QiblaMath.formatAge(_state.fixTimestampSec, Time.now().value());
            gpsColor = QiblaUi.COLOR_GOLD;
        }
        drawCardRow(dc, leftX, rightX, cardTop + (rowH * 2) + (rowH / 2), "GPS", gpsVal, gpsColor);

        // Row 4: Compact Coordinates
        var coordStr = QiblaMath.formatCoordinate(_state.latDeg, true) + ", " +
            QiblaMath.formatCoordinate(_state.lonDeg, false);
        dc.setColor(QiblaUi.COLOR_TEXT_SOFT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            cx,
            cardTop + (rowH * 3) + (rowH / 2),
            Graphics.FONT_XTINY,
            coordStr,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );

        // Bottom safe contextual footer
        dc.setColor(QiblaUi.COLOR_TEXT_MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            cx,
            (h * 0.865d).toNumber(),
            Graphics.FONT_XTINY,
            "START: Refresh GPS",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );

        // Page indicator (Page 2 of 3)
        QiblaUi.drawPageDots(dc, cx, cy, r, 1);
    }

    //! Draw hero Qibla bearing with optical vector degree circle ("295.2° WNW").
    private function drawHeroBearing(dc as Dc, cx as Number, y as Number, r as Number) as Void {
        var degStr = QiblaMath.formatBearingTenths(_state.qiblaBearingDeg);
        var cardStr = " " + QiblaMath.bearingToCardinal(_state.qiblaBearingDeg);
        var maxW = (r * 1.42d).toNumber();
        var degR = (r >= 170) ? 4 : 3;
        var degSpace = (degR * 2) + 4;
        var font = QiblaUi.pickFittingFont(
            dc,
            degStr + cardStr,
            [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontDefinition>,
            maxW,
            (r * 0.30d).toNumber(),
            degSpace
        );

        var wDeg = dc.getTextWidthInPixels(degStr, font);
        var wCard = dc.getTextWidthInPixels(cardStr, font);
        var totalW = wDeg + degSpace + wCard;
        var startX = cx - (totalW / 2);
        var fontH = dc.getFontHeight(font);

        dc.setColor(QiblaUi.COLOR_TEXT_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            startX,
            y,
            font,
            degStr,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER
        );

        dc.setPenWidth((r >= 170) ? 2 : 1);
        dc.drawCircle(startX + wDeg + degR + 2, y - (fontH / 4), degR);

        dc.setColor(QiblaUi.COLOR_GOLD, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            startX + wDeg + degSpace,
            y,
            font,
            cardStr,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    //! Draw a clean 2-column key/value row inside the diagnostics card.
    private function drawCardRow(
        dc as Dc,
        leftX as Number,
        rightX as Number,
        rowY as Number,
        label as String,
        value as String,
        valueColor as Number
    ) as Void {
        dc.setColor(QiblaUi.COLOR_TEXT_MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            leftX,
            rowY,
            Graphics.FONT_XTINY,
            label,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER
        );

        dc.setColor(valueColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            rightX,
            rowY,
            Graphics.FONT_XTINY,
            value,
            Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }
}

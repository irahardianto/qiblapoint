import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! Companion Prayer Times screen (Page 3 of 3).
//! Displays today's 5 daily prayer times calculated strictly on demand in the
//! foreground, with a prominent bottom schedule chip and 2 o'clock START hint
//! so users can change Calculation Method & Asr School in a single tap or press.
class QiblaPrayerTimesView extends WatchUi.View {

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

        // Compact safe top header (never clips against round bezel)
        dc.setColor(QiblaUi.COLOR_GOLD, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            cx,
            (h * 0.105d).toNumber(),
            Graphics.FONT_XTINY,
            "PRAYER TIMES",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );

        // Garmin-native 2 o'clock gold arc indicating START/TAP opens Prayer Schedule settings
        QiblaUi.drawStartHintArc(dc, cx, cy, r, QiblaUi.COLOR_GOLD);

        var todayTimes = _state.getTodayPrayerTimes();
        var nextInfo = _state.getNextPrayerInfo();

        if (todayTimes == null) {
            var lineHalf = (r * 0.52d).toNumber();
            dc.setColor(QiblaUi.COLOR_CARD_BORDER, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(1);
            dc.drawLine(cx - lineHalf, (h * 0.195d).toNumber(), cx + lineHalf, (h * 0.195d).toNumber());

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
                (h * 0.57d).toNumber(),
                Graphics.FONT_XTINY,
                "Needs location for times",
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
            );

            drawScheduleChip(dc, cx, cy, (h * 0.875d).toNumber(), r);
            QiblaUi.drawPageDots(dc, cx, cy, r, 2);
            return;
        }

        var settings = System.getDeviceSettings();
        var is24Hour = settings.is24Hour;
        var compact12h = (w < 260);
        var clockTime = System.getClockTime();
        var nowMin = (clockTime.hour * 60) + clockTime.min;

        var nextIdx = PrayerMath.INVALID_TIME;
        var isTomorrow = false;
        var subtitle = "";
        if (nextInfo != null && nextInfo[0] != PrayerMath.INVALID_TIME) {
            nextIdx = nextInfo[0];
            isTomorrow = (nextInfo[3] == 1);
            var nextName = PrayerMath.getPrayerName(nextIdx);
            var countdown = PrayerMath.formatCountdown(nextInfo[2]);
            subtitle = nextName + " " + countdown;
        }

        // Next prayer countdown subtitle
        if (subtitle.length() > 0) {
            dc.setColor(QiblaUi.COLOR_EMERALD_BRIGHT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(
                cx,
                (h * 0.185d).toNumber(),
                Graphics.FONT_XTINY,
                subtitle,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
            );
        }

        // Subtle separator hairline
        var sepHalf = (r * 0.56d).toNumber();
        dc.setColor(QiblaUi.COLOR_CARD_BORDER, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawLine(cx - sepHalf, (h * 0.232d).toNumber(), cx + sepHalf, (h * 0.232d).toNumber());

        // 5 daily prayer rows cleanly spaced in [0.295h .. 0.743h]
        var firstRowY = h * 0.295d;
        var rowStep = h * 0.112d;
        var tinyH = dc.getFontHeight(Graphics.FONT_TINY);
        var rowFont = (r >= 165 && (tinyH + 8) <= rowStep) ? Graphics.FONT_TINY : Graphics.FONT_XTINY;

        var colHalf = (r * 0.63d).toNumber();
        var leftX = cx - colHalf;
        var rightX = cx + colHalf;
        var pillPadX = (r >= 170) ? 12 : 6;
        var pillH = (rowStep * 0.88d).toNumber();
        var pillRadius = (r >= 170) ? 10 : 5;
        var dotR = (r >= 170) ? 4 : 3;

        for (var i = 0; i < PrayerMath.PRAYER_COUNT; i += 1) {
            var rowY = (firstRowY + (i.toDouble() * rowStep)).toNumber();
            var tMin = todayTimes[i];
            var isNextToday = (!isTomorrow && i == nextIdx);
            var isPast = isTomorrow || (tMin != PrayerMath.INVALID_TIME && tMin < nowMin);

            if (isNextToday) {
                var boxX = leftX - pillPadX;
                var boxY = rowY - (pillH / 2);
                var boxW = (colHalf * 2) + (pillPadX * 2);

                dc.setColor(QiblaUi.COLOR_ROW_ACTIVE_BG, Graphics.COLOR_TRANSPARENT);
                dc.fillRoundedRectangle(boxX, boxY, boxW, pillH, pillRadius);
                dc.setColor(QiblaUi.COLOR_EMERALD_DARK, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(1);
                dc.drawRoundedRectangle(boxX, boxY, boxW, pillH, pillRadius);

                dc.setColor(QiblaUi.COLOR_EMERALD_BRIGHT, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(leftX + dotR, rowY, dotR);
            }

            var nameColor = isNextToday
                ? QiblaUi.COLOR_EMERALD_BRIGHT
                : (isPast ? QiblaUi.COLOR_TEXT_MUTED : QiblaUi.COLOR_TEXT_SOFT);
            var timeColor = isNextToday
                ? QiblaUi.COLOR_TEXT_WHITE
                : (isPast ? QiblaUi.COLOR_TEXT_MUTED : QiblaUi.COLOR_TEXT_WHITE);

            var nameX = isNextToday ? (leftX + (dotR * 2) + 6) : leftX;
            dc.setColor(nameColor, Graphics.COLOR_TRANSPARENT);
            dc.drawText(
                nameX,
                rowY,
                rowFont,
                PrayerMath.getPrayerName(i),
                Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER
            );

            var timeStr = PrayerMath.formatClockTime(tMin, is24Hour, compact12h);
            dc.setColor(timeColor, Graphics.COLOR_TRANSPARENT);
            dc.drawText(
                rightX,
                rowY,
                rowFont,
                timeStr,
                Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER
            );
        }

        // Interactive schedule selector chip (pressing START or tapping opens Calc Method & Asr School)
        drawScheduleChip(dc, cx, cy, (h * 0.875d).toNumber(), r);

        // Page indicator (Page 3 of 3)
        QiblaUi.drawPageDots(dc, cx, cy, r, 2);
    }

    //! Draw a sleek, clearly tappable bottom schedule chip ("KEMENAG / Shafi'i >")
    //! sized safely inside the lower circular bezel chord.
    private function drawScheduleChip(dc as Dc, cx as Number, cy as Number, chipY as Number, r as Number) as Void {
        var methodShort = PrayerMath.getMethodShortName(_state.prayerMethod);
        var asrShort = PrayerMath.getAsrShortName(_state.asrMethod);
        var label = methodShort + " / " + asrShort;

        var padX = (r >= 170) ? 14 : 8;
        var chevW = (r >= 170) ? 7 : 5;
        var chevGap = (r >= 170) ? 7 : 4;
        var chordW = QiblaUi.safeChordWidth(r, chipY - cy, 8);
        var maxChipW = (chordW > 0) ? chordW : (r * 1.24d).toNumber();

        var textW = dc.getTextWidthInPixels(label, Graphics.FONT_XTINY);
        if ((textW + (padX * 2) + chevGap + chevW) > maxChipW) {
            label = methodShort;
            textW = dc.getTextWidthInPixels(label, Graphics.FONT_XTINY);
        }

        var fontH = dc.getFontHeight(Graphics.FONT_XTINY);
        var chipW = textW + (padX * 2) + chevGap + chevW;
        var chipH = fontH + ((r >= 170) ? 10 : 6);
        var chipX = cx - (chipW / 2);
        var chipTop = chipY - (chipH / 2);
        var chipRadius = chipH / 2;

        dc.setColor(QiblaUi.COLOR_CHIP_BG, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(chipX, chipTop, chipW, chipH, chipRadius);
        dc.setColor(QiblaUi.COLOR_CHIP_BORDER, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawRoundedRectangle(chipX, chipTop, chipW, chipH, chipRadius);

        var textX = chipX + padX;
        dc.setColor(QiblaUi.COLOR_GOLD, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            textX,
            chipY,
            Graphics.FONT_XTINY,
            label,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER
        );

        // Crisp vector ">" chevron indicating this schedule can be changed via START/TAP
        var cxLeft = textX + textW + chevGap;
        var cxTip = cxLeft + chevW;
        var halfChevH = (r >= 170) ? 5 : 3;
        dc.setPenWidth(2);
        dc.drawLine(cxLeft, chipY - halfChevH, cxTip, chipY);
        dc.drawLine(cxTip, chipY, cxLeft, chipY + halfChevH);
    }
}

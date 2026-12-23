import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

//! Primary Qibla Compass screen (Page 1 of 3).
//! Renders clean, resolution-independent horological vector graphics on OLED black
//! with dynamic font fitting so text never collides with the center ring.
class QiblaCompassView extends WatchUi.View {

    private var _state as QiblaState;

    public function initialize(state as QiblaState) {
        View.initialize();
        _state = state;
    }

    public function onShow() as Void {
        _state.setFastMode(true);
        _state.start();
    }

    public function onHide() as Void {
        // Reduce timer frequency while Details, Prayer Times, or Menu2 is pushed over us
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

        // Pure black OLED canvas
        dc.setColor(QiblaUi.COLOR_BG, QiblaUi.COLOR_BG);
        dc.clear();

        if (!_state.hasLocation) {
            drawSearchingScreen(dc, cx, cy, r);
            QiblaUi.drawPageDots(dc, cx, cy, r, 0);
            return;
        }

        if (_state.atKaaba) {
            drawAtKaabaScreen(dc, cx, cy, r);
            QiblaUi.drawPageDots(dc, cx, cy, r, 0);
            return;
        }

        var aligned = _state.isAligned;
        var dialRotationDeg = _state.getDialRotationDeg();
        var pointerAngleDeg = _state.getPointerScreenDeg();

        // 1. Rotating outer compass bezel (36 crisp ticks + crimson North caret + N/E/S/W)
        drawCompassDial(dc, cx, cy, r, dialRotationDeg);

        // 2. Fixed 12 o'clock lubber chevron
        drawTopLubber(dc, cx, cy, r, aligned);

        // 3. Qibla split-bevel pointer + stylized Kaaba emblem on the azimuth track
        drawQiblaPointer(dc, cx, cy, r, pointerAngleDeg, aligned);
        drawKaabaMarker(dc, cx, cy, r, pointerAngleDeg, aligned);

        // 4. Proportionally fitted center medallion + turn-guide arc + crisp telemetry
        drawCenterMedallion(dc, cx, cy, r, aligned);

        // 5. Subtle left-edge page indicator (Page 1 of 3)
        QiblaUi.drawPageDots(dc, cx, cy, r, 0);
    }

    //! Select the largest crisp bearing font guaranteed to fit comfortably inside a medallion of radius rMed.
    public static function selectMedallionFont(
        dc as Dc,
        text as String,
        rMed as Number,
        extraW as Number
    ) as Graphics.FontDefinition {
        var maxW = (rMed * 1.32d).toNumber();
        var maxH = (rMed * 0.54d).toNumber();
        var candidates = [
            Graphics.FONT_NUMBER_MILD,
            Graphics.FONT_LARGE,
            Graphics.FONT_MEDIUM,
            Graphics.FONT_SMALL,
            Graphics.FONT_TINY,
            Graphics.FONT_XTINY
        ] as Array<Graphics.FontDefinition>;
        return QiblaUi.pickFittingFont(dc, text, candidates, maxW, maxH, extraW);
    }

    //! Convert a signed turn delta (degrees clockwise from 12 o'clock) into the Dc.drawArc
    //! end angle in [0, 360) (drawArc uses 0 = 3 o'clock, 90 = 12 o'clock, counter-clockwise
    //! positive). The arc therefore always ends exactly under the Qibla pointer.
    public static function turnArcEndDeg(deltaInt as Number) as Number {
        var endDeg = (90 - deltaInt) % 360;
        if (endDeg < 0) {
            endDeg += 360;
        }
        return endDeg;
    }

    //! Return `primary` if it fits comfortably inside the circular medallion chord width,
    //! otherwise fall back to `compact` so text never touches the perimeter ring.
    public static function fitMedallionLabel(
        dc as Dc,
        primary as String,
        compact as String,
        chordW as Number
    ) as String {
        if (dc.getTextWidthInPixels(primary, Graphics.FONT_XTINY) <= chordW) {
            return primary;
        }
        return compact;
    }

    //! Draw the rotating compass bezel with 36 precision ticks, crimson North caret, and cardinals.
    private function drawCompassDial(
        dc as Dc,
        cx as Number,
        cy as Number,
        r as Number,
        rotationDeg as Double
    ) as Void {
        var rOuter = r * 0.96d;
        var rCardinalTick = r * 0.865d;
        var rMidTick = r * 0.895d;
        var rMinorTick = r * 0.922d;
        var rCardinal = r * 0.765d;

        // Subtle outer track hairline
        dc.setColor(QiblaUi.COLOR_RING_DIM, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawCircle(cx, cy, rOuter.toNumber());

        // 36 ticks every 10 degrees
        for (var i = 0; i < 36; i += 1) {
            if (i == 0) {
                continue; // North gets a dedicated crimson triangle
            }
            var angleDeg = (i * 10.0d) + rotationDeg;
            var rad = angleDeg * QiblaMath.DEG_TO_RAD;
            var sinA = Math.sin(rad);
            var cosA = Math.cos(rad);

            var isCardinal = ((i % 9) == 0);
            var isMid = ((i % 3) == 0);
            var rIn = isCardinal ? rCardinalTick : (isMid ? rMidTick : rMinorTick);
            var tickColor = isCardinal
                ? QiblaUi.COLOR_TICK_MAJOR
                : (isMid ? QiblaUi.COLOR_TICK_MID : QiblaUi.COLOR_TICK_MINOR);

            dc.setColor(tickColor, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(isCardinal ? 2 : 1);
            dc.drawLine(
                QiblaUi.roundPx(cx + sinA * rIn),
                QiblaUi.roundPx(cy - cosA * rIn),
                QiblaUi.roundPx(cx + sinA * rOuter),
                QiblaUi.roundPx(cy - cosA * rOuter)
            );
        }

        // Crimson North indicator triangle on the rotating dial
        var nRad = rotationDeg * QiblaMath.DEG_TO_RAD;
        var sinN = Math.sin(nRad);
        var cosN = Math.cos(nRad);
        var perpX = cosN;
        var perpY = sinN;
        var triHalf = r * 0.036d;
        var rTriOut = r * 0.968d;
        var rTriIn = r * 0.868d;
        var northPoly = [
            [QiblaUi.roundPx(cx + sinN * rTriOut), QiblaUi.roundPx(cy - cosN * rTriOut)],
            [QiblaUi.roundPx(cx + sinN * rTriIn - perpX * triHalf), QiblaUi.roundPx(cy - cosN * rTriIn - perpY * triHalf)],
            [QiblaUi.roundPx(cx + sinN * rTriIn + perpX * triHalf), QiblaUi.roundPx(cy - cosN * rTriIn + perpY * triHalf)]
        ] as Array<[Numeric, Numeric]>;
        dc.setColor(QiblaUi.COLOR_NORTH, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(northPoly);

        // Cardinal letters N, E, S, W
        var cardinals = ["N", "E", "S", "W"] as Array<String>;
        for (var c = 0; c < 4; c += 1) {
            var cRad = ((c * 90.0d) + rotationDeg) * QiblaMath.DEG_TO_RAD;
            var tx = QiblaUi.roundPx(cx + Math.sin(cRad) * rCardinal);
            var ty = QiblaUi.roundPx(cy - Math.cos(cRad) * rCardinal);
            dc.setColor((c == 0) ? QiblaUi.COLOR_NORTH : QiblaUi.COLOR_CARDINAL, Graphics.COLOR_TRANSPARENT);
            dc.drawText(
                tx,
                ty,
                Graphics.FONT_XTINY,
                cardinals[c],
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
            );
        }
    }

    //! Draw the fixed 12 o'clock lubber chevron at the top of the watch face.
    private function drawTopLubber(
        dc as Dc,
        cx as Number,
        cy as Number,
        r as Number,
        aligned as Boolean
    ) as Void {
        var topY = cy - (r * 0.995d).toNumber();
        var tipY = cy - (r * 0.922d).toNumber();
        var halfW = (r * 0.048d).toNumber();
        if (halfW < 5) {
            halfW = 5;
        }
        var poly = [
            [cx, tipY],
            [cx - halfW, topY],
            [cx + halfW, topY]
        ] as Array<[Numeric, Numeric]>;

        dc.setColor(aligned ? QiblaUi.COLOR_EMERALD_BRIGHT : QiblaUi.COLOR_TEXT_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(poly);
    }

    //! Draw a sleek split-bevel geometric Qibla pointer in the clean annulus [0.51r .. 0.69r].
    private function drawQiblaPointer(
        dc as Dc,
        cx as Number,
        cy as Number,
        r as Number,
        angleDeg as Double,
        aligned as Boolean
    ) as Void {
        var rad = angleDeg * QiblaMath.DEG_TO_RAD;
        var sinA = Math.sin(rad);
        var cosA = Math.cos(rad);
        var px = cosA;
        var py = sinA;

        var rTip = r * 0.69d;
        var rBase = r * 0.51d;
        var rNotch = r * 0.55d;
        var wingW = r * 0.072d;

        var tipX = QiblaUi.roundPx(cx + sinA * rTip);
        var tipY = QiblaUi.roundPx(cy - cosA * rTip);
        var notchX = QiblaUi.roundPx(cx + sinA * rNotch);
        var notchY = QiblaUi.roundPx(cy - cosA * rNotch);
        var leftX = QiblaUi.roundPx(cx + sinA * rBase - px * wingW);
        var leftY = QiblaUi.roundPx(cy - cosA * rBase - py * wingW);
        var rightX = QiblaUi.roundPx(cx + sinA * rBase + px * wingW);
        var rightY = QiblaUi.roundPx(cy - cosA * rBase + py * wingW);

        var leftHalf = [[tipX, tipY], [leftX, leftY], [notchX, notchY]] as Array<[Numeric, Numeric]>;
        var rightHalf = [[tipX, tipY], [notchX, notchY], [rightX, rightY]] as Array<[Numeric, Numeric]>;

        dc.setColor(aligned ? QiblaUi.COLOR_EMERALD_BRIGHT : QiblaUi.COLOR_GOLD, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(leftHalf);
        dc.setColor(aligned ? QiblaUi.COLOR_EMERALD_DARK : QiblaUi.COLOR_GOLD_DARK, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(rightHalf);
    }

    //! Draw a crisp miniature Kaaba emblem on the outer azimuth track at the Qibla bearing.
    private function drawKaabaMarker(
        dc as Dc,
        cx as Number,
        cy as Number,
        r as Number,
        angleDeg as Double,
        aligned as Boolean
    ) as Void {
        var rad = angleDeg * QiblaMath.DEG_TO_RAD;
        var rMarker = r * 0.855d;
        var mx = QiblaUi.roundPx(cx + Math.sin(rad) * rMarker);
        var my = QiblaUi.roundPx(cy - Math.cos(rad) * rMarker);

        var half = (r * 0.052d).toNumber();
        if (half < 6) {
            half = 6;
        } else if (half > 13) {
            half = 13;
        }
        QiblaUi.drawKaabaEmblem(
            dc,
            mx,
            my,
            half,
            aligned ? QiblaUi.COLOR_EMERALD_BRIGHT : QiblaUi.COLOR_GOLD,
            true
        );
    }

    //! Draw the proportionally fitted central medallion with turn-guide arc and non-overlapping text.
    private function drawCenterMedallion(
        dc as Dc,
        cx as Number,
        cy as Number,
        r as Number,
        aligned as Boolean
    ) as Void {
        var rMed = (r * 0.46d).toNumber();
        var penArc = (r * 0.022d).toNumber();
        if (penArc < 3) {
            penArc = 3;
        }

        // Subtle tinted center interior gives crisp depth without clutter
        dc.setColor(
            aligned ? QiblaUi.COLOR_MEDALLION_ALIGNED : QiblaUi.COLOR_MEDALLION_BG,
            Graphics.COLOR_TRANSPARENT
        );
        dc.fillCircle(cx, cy, rMed);

        // Base subtle perimeter ring
        dc.setColor(QiblaUi.COLOR_RING_DIM, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawCircle(cx, cy, rMed);

        // Perimeter alignment glow or directional turn-guide arc
        if (aligned) {
            dc.setColor(QiblaUi.COLOR_EMERALD, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(penArc + 1);
            dc.drawCircle(cx, cy, rMed);
        } else if (_state.hasCompass) {
            var deltaInt = Math.round(_state.relativeDeltaDeg).toNumber();
            if (deltaInt != 0) {
                var endDeg = turnArcEndDeg(deltaInt);
                if (endDeg != 90) {
                    dc.setColor(QiblaUi.COLOR_GOLD, Graphics.COLOR_TRANSPARENT);
                    dc.setPenWidth(penArc);
                    var arcDir = (deltaInt > 0)
                        ? Graphics.ARC_CLOCKWISE
                        : Graphics.ARC_COUNTER_CLOCKWISE;
                    dc.drawArc(cx, cy, rMed, arcDir, 90, endDeg);
                }
            }
        }

        // Pick the largest bearing font guaranteed to fit comfortably inside the medallion
        var bearingInt = Math.round(_state.qiblaBearingDeg).toNumber() % 360;
        var bearingStr = bearingInt.toString();
        var degR = (r >= 170) ? 4 : 3;
        var degGap = (r >= 170) ? 4 : 2;
        var degTotalW = degGap + (degR * 2);

        var numFont = selectMedallionFont(dc, bearingStr, rMed, degTotalW);
        var numW = dc.getTextWidthInPixels(bearingStr, numFont);
        var numH = dc.getFontHeight(numFont);
        var xtinyH = dc.getFontHeight(Graphics.FONT_XTINY);

        // Balanced vertical rhythm with generous clearance from the circular ring
        var labelOffset = (numH / 2) + (xtinyH / 2) + ((r >= 170) ? 3 : 1);
        var maxOffset = rMed - (xtinyH / 2) - penArc - 10;
        if (labelOffset > maxOffset) {
            labelOffset = maxOffset;
        }
        var topY = cy - labelOffset;
        var botY = cy + labelOffset;
        var medChord = QiblaUi.safeChordWidth(rMed, labelOffset, penArc + 4);

        // Row 1: Compact status header guaranteed to stay inside the circular chord
        var headerText = aligned
            ? fitMedallionLabel(dc, "ALIGNED", "LOCK", medChord)
            : (_state.hasCompass ? "QIBLA" : fitMedallionLabel(dc, "BEARING", "QIBLA", medChord));
        var headerColor = aligned ? QiblaUi.COLOR_EMERALD_BRIGHT : QiblaUi.COLOR_GOLD;

        dc.setColor(headerColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            cx,
            topY,
            Graphics.FONT_XTINY,
            headerText,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );

        // Row 2: Optically centered Qibla bearing + crisp vector degree ring
        var totalNumW = numW + degTotalW;
        var numCenterX = cx - (degTotalW / 2);

        dc.setColor(aligned ? QiblaUi.COLOR_EMERALD_BRIGHT : QiblaUi.COLOR_TEXT_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            numCenterX,
            cy,
            numFont,
            bearingStr,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );

        var degCx = cx + (totalNumW / 2) - degR;
        var degCy = cy - (numH / 4);
        dc.setPenWidth((r >= 170) ? 2 : 1);
        dc.drawCircle(degCx, degCy, degR);

        // Row 3: Compact turn guidance or live heading verification guaranteed to fit chord.
        // While aligned, any residual >= 1 deg is still shown so the user can fine-tune to
        // dead-center instead of stopping at the edge of the alignment window.
        var subText = "";
        var subColor = QiblaUi.COLOR_TEXT_SOFT;
        if (_state.hasCompass) {
            var deltaAbs = Math.round(
                (_state.relativeDeltaDeg < 0.0d) ? -_state.relativeDeltaDeg : _state.relativeDeltaDeg
            ).toNumber();
            if (aligned && deltaAbs == 0) {
                var hdgInt = Math.round(_state.headingDeg).toNumber() % 360;
                subText = fitMedallionLabel(dc, "HDG " + hdgInt.toString(), hdgInt.toString(), medChord);
            } else if (_state.relativeDeltaDeg < 0.0d) {
                subText = fitMedallionLabel(dc, "< " + deltaAbs.toString() + " L", "< " + deltaAbs.toString(), medChord);
            } else {
                subText = fitMedallionLabel(dc, deltaAbs.toString() + " R >", deltaAbs.toString() + " >", medChord);
            }
            subColor = aligned ? QiblaUi.COLOR_EMERALD_BRIGHT : QiblaUi.COLOR_TEXT_SOFT;
        } else {
            var card = QiblaMath.bearingToCardinal(_state.qiblaBearingDeg);
            subText = fitMedallionLabel(dc, card + " N-UP", card, medChord);
            subColor = QiblaUi.COLOR_GOLD;
        }

        dc.setColor(subColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            cx,
            botY,
            Graphics.FONT_XTINY,
            subText,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );

        // Unobtrusive breathing cyan GPS dot at bottom of medallion ONLY while acquiring GPS
        if (_state.gpsState == _state.GPS_SEARCHING) {
            var pulseOn = ((_state.animTick / 4) % 2 == 0);
            var gpsDotR = (r >= 170) ? 3 : 2;
            var gpsDotY = cy + rMed - penArc - gpsDotR - 4;
            if (gpsDotY > botY + (xtinyH / 2) + gpsDotR) {
                dc.setColor(pulseOn ? QiblaUi.COLOR_GPS_SEARCH : QiblaUi.COLOR_RING_DIM, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(cx, gpsDotY, gpsDotR);
            }
        }
    }

    //! Friendly animated GPS acquisition screen when no cached or live fix exists yet.
    private function drawSearchingScreen(dc as Dc, cx as Number, cy as Number, r as Number) as Void {
        var phase = (_state.animTick % 24) / 24.0d;
        var pulseR1 = (r * (0.28d + (0.58d * phase))).toNumber();
        var pulseR2 = (r * (0.28d + (0.58d * ((phase + 0.5d) - Math.floor(phase + 0.5d))))).toNumber();

        dc.setPenWidth(2);
        dc.setColor(QiblaUi.COLOR_RING_DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, (r * 0.88d).toNumber());
        dc.drawCircle(cx, cy, pulseR2);
        dc.setColor(
            (_state.gpsState == _state.GPS_TIMEOUT) ? QiblaUi.COLOR_GOLD_DARK : QiblaUi.COLOR_GPS_SEARCH,
            Graphics.COLOR_TRANSPARENT
        );
        dc.drawCircle(cx, cy, pulseR1);

        var kaabaY = cy - (r * 0.24d).toNumber();
        var half = (r * 0.11d).toNumber();
        if (half < 12) {
            half = 12;
        }
        QiblaUi.drawKaabaEmblem(dc, cx, kaabaY, half, QiblaUi.COLOR_GOLD, false);

        var title = (_state.gpsState == _state.GPS_TIMEOUT) ? "No GPS Fix" : "Locating GPS...";
        var hint = (_state.gpsState == _state.GPS_TIMEOUT)
            ? "Press START to retry"
            : "Move near window";

        dc.setColor(QiblaUi.COLOR_TEXT_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            cx,
            cy + (r * 0.12d).toNumber(),
            Graphics.FONT_SMALL,
            title,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );

        dc.setColor(QiblaUi.COLOR_TEXT_MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            cx,
            cy + (r * 0.30d).toNumber(),
            Graphics.FONT_XTINY,
            hint,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    //! Special graceful screen when user is within Masjid al-Haram (< 0.5 km from Kaaba).
    private function drawAtKaabaScreen(dc as Dc, cx as Number, cy as Number, r as Number) as Void {
        dc.setColor(QiblaUi.COLOR_EMERALD, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(4);
        dc.drawCircle(cx, cy, (r * 0.86d).toNumber());

        dc.setColor(QiblaUi.COLOR_GOLD, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawCircle(cx, cy, (r * 0.78d).toNumber());

        var kaabaY = cy - (r * 0.22d).toNumber();
        var half = (r * 0.13d).toNumber();
        QiblaUi.drawKaabaEmblem(dc, cx, kaabaY, half, QiblaUi.COLOR_GOLD, false);

        dc.setColor(QiblaUi.COLOR_EMERALD_BRIGHT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            cx,
            cy + (r * 0.12d).toNumber(),
            Graphics.FONT_SMALL,
            "AT THE KAABA",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );

        dc.setColor(QiblaUi.COLOR_TEXT_MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            cx,
            cy + (r * 0.30d).toNumber(),
            Graphics.FONT_XTINY,
            "Makkah Al-Mukarramah",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }
}

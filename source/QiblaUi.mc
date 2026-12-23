import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

//! Shared UI design tokens, geometric bounds helpers, and reusable vector
//! primitives for all QiblaPoint views (Compass, Info, Prayer Times, Glance).
//! Annotated (:glance) to avoid duplicating color constants and Kaaba icon drawing.
(:glance)
module QiblaUi {

    // Unified Islamic minimalist high-contrast palette (AMOLED + 64-color MIP friendly)
    const COLOR_BG as Number = 0x000000;
    const COLOR_CARD_BG as Number = 0x0B1218;
    const COLOR_CARD_BORDER as Number = 0x1E2B36;
    const COLOR_DIVIDER as Number = 0x17222B;
    const COLOR_MEDALLION_BG as Number = 0x0A0F14;
    const COLOR_MEDALLION_ALIGNED as Number = 0x061E16;
    const COLOR_RING_DIM as Number = 0x22303C;
    const COLOR_TICK_MINOR as Number = 0x3A4B58;
    const COLOR_TICK_MID as Number = 0x6E8090;
    const COLOR_TICK_MAJOR as Number = 0xA8B8C6;
    const COLOR_CARDINAL as Number = 0x94A3B8;
    const COLOR_NORTH as Number = 0xEF4444;
    const COLOR_GOLD as Number = 0xE8B931;
    const COLOR_GOLD_DARK as Number = 0x9A7418;
    const COLOR_EMERALD as Number = 0x10B981;
    const COLOR_EMERALD_BRIGHT as Number = 0x34D399;
    const COLOR_EMERALD_DARK as Number = 0x059669;
    const COLOR_ROW_ACTIVE_BG as Number = 0x07241B;
    const COLOR_CHIP_BG as Number = 0x161207;
    const COLOR_CHIP_BORDER as Number = 0x7A5E14;
    const COLOR_GPS_SEARCH as Number = 0x38BDF8;
    const COLOR_TEXT_WHITE as Number = 0xFFFFFF;
    const COLOR_TEXT_SOFT as Number = 0xCBD5E1;
    const COLOR_TEXT_MUTED as Number = 0x7F91A3;
    const COLOR_KAABA_FILL as Number = 0x111827;

    //! Round a sub-pixel coordinate to the nearest integer pixel. Plain `toNumber()`
    //! truncates, which floors every rotated vertex and skews angled geometry.
    public function roundPx(v as Numeric) as Number {
        return Math.round(v.toDouble()).toNumber();
    }

    //! Compute the usable horizontal chord width inside a circular bezel or ring
    //! of radius `radius` at vertical distance `dy` from center, inset by `margin`.
    //! Returns 0 when `|dy|` reaches or exceeds `radius - margin`.
    public function safeChordWidth(radius as Number, dy as Number, margin as Number) as Number {
        var rSafe = (radius - margin).toDouble();
        if (rSafe <= 0.0d) {
            return 0;
        }
        var absDy = ((dy < 0) ? -dy : dy).toDouble();
        if (absDy >= rSafe) {
            return 0;
        }
        var halfChord = Math.sqrt((rSafe * rSafe) - (absDy * absDy)).toDouble();
        return (2.0d * halfChord).toNumber();
    }

    //! Dynamically select the largest font from `candidates` whose rendered width
    //! (plus `extraW`) and height fit within `(maxW, maxH)`. Falls back to the last entry.
    public function pickFittingFont(
        dc as Dc,
        text as String,
        candidates as Array<Graphics.FontDefinition>,
        maxW as Number,
        maxH as Number,
        extraW as Number
    ) as Graphics.FontDefinition {
        var count = candidates.size();
        for (var i = 0; i < count; i += 1) {
            var f = candidates[i];
            var tw = dc.getTextWidthInPixels(text, f) + extraW;
            var th = dc.getFontHeight(f);
            if (tw <= maxW && th <= maxH) {
                return f;
            }
        }
        return candidates[count - 1];
    }

    //! Draw the stylized Kaaba emblem centered at (cx, cy) with half-size `half`.
    public function drawKaabaEmblem(
        dc as Dc,
        cx as Number,
        cy as Number,
        half as Number,
        borderColor as Number,
        withHalo as Boolean
    ) as Void {
        var size = half * 2;
        if (withHalo) {
            dc.setColor(COLOR_BG, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(cx, cy, half + 4);
        }

        dc.setColor(COLOR_KAABA_FILL, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(cx - half + 1, cy - half + 1, size - 2, size - 2);

        dc.setColor(borderColor, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawRectangle(cx - half, cy - half, size, size);

        var bandH = size / 5;
        if (bandH < 2) {
            bandH = 2;
        }
        dc.setColor(COLOR_GOLD, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(cx - half + 1, cy - half + (size / 4), size - 2, bandH);
    }

    //! Draw subtle three-dot page indicator along the left edge (Garmin native convention).
    public function drawPageDots(
        dc as Dc,
        cx as Number,
        cy as Number,
        r as Number,
        activePage as Number
    ) as Void {
        var dotX = cx - (r * 0.955d).toNumber();
        var step = (r >= 170) ? 14 : 10;
        var dotR = (r >= 170) ? 3 : 2;
        for (var p = 0; p < 3; p += 1) {
            var py = cy + ((p - 1) * step);
            dc.setColor(
                (p == activePage) ? COLOR_TEXT_WHITE : COLOR_TICK_MINOR,
                Graphics.COLOR_TRANSPARENT
            );
            dc.fillCircle(dotX, py, dotR);
        }
    }

    //! Draw a subtle Garmin-native 2 o'clock bezel arc indicating START button action.
    public function drawStartHintArc(
        dc as Dc,
        cx as Number,
        cy as Number,
        r as Number,
        color as Number
    ) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth((r >= 170) ? 4 : 3);
        dc.drawArc(cx, cy, r - 3, Graphics.ARC_COUNTER_CLOCKWISE, 24, 38);
    }
}

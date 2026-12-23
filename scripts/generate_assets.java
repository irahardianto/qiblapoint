import java.awt.*;
import java.awt.geom.*;
import java.awt.image.BufferedImage;
import java.io.File;
import javax.imageio.ImageIO;

/**
 * Generates publication-ready Garmin Connect IQ Store assets for QiblaPoint:
 *  - store/app_icon_500x500.png        (500x500 sRGB, >=10px safe padding)
 *  - store/hero_1440x720.png           (1440x720 sRGB store hero banner)
 *  - store/screenshots/01_aligned.png  (454x454 FR965 Compass - Aligned)
 *  - store/screenshots/02_guiding.png  (454x454 FR965 Compass - Guiding)
 *  - store/screenshots/03_details.png  (454x454 FR965 Details & Next Prayer)
 *  - store/screenshots/04_glance.png   (454x150 FR965 Glance Preview)
 *  - store/screenshots/05_prayers.png  (454x454 FR965 Companion Prayer Times)
 *
 * Run: java scripts/generate_assets.java
 */
public class generate_assets {

    static final Color BG_BLACK      = new Color(0x00, 0x00, 0x00);
    static final Color BG_DEEP       = new Color(0x0A, 0x14, 0x12);
    static final Color RING_DIM      = new Color(0x2A, 0x36, 0x3F);
    static final Color TICK_MINOR    = new Color(0x3D, 0x4C, 0x56);
    static final Color TICK_MAJOR    = new Color(0x8B, 0x9A, 0xA6);
    static final Color CARDINAL      = new Color(0x94, 0xA3, 0xB8);
    static final Color NORTH_RED     = new Color(0xEF, 0x44, 0x44);
    static final Color GOLD          = new Color(0xE8, 0xB9, 0x31);
    static final Color GOLD_DARK     = new Color(0xA8, 0x80, 0x1A);
    static final Color EMERALD       = new Color(0x10, 0xB9, 0x81);
    static final Color EMERALD_BR    = new Color(0x34, 0xD3, 0x99);
    static final Color EMERALD_DARK  = new Color(0x05, 0x96, 0x69);
    static final Color ROW_ACTIVE_BG = new Color(0x0A, 0x29, 0x1F);
    static final Color TEXT_WHITE    = new Color(0xFF, 0xFF, 0xFF);
    static final Color TEXT_SOFT     = new Color(0xCB, 0xD5, 0xE1);
    static final Color TEXT_MUTED    = new Color(0x94, 0xA3, 0xB8);
    static final Color KAABA_FILL    = new Color(0x11, 0x18, 0x27);

    public static void main(String[] args) throws Exception {
        new File("store/screenshots").mkdirs();

        renderAppIcon("store/app_icon_500x500.png");
        renderHeroBanner("store/hero_1440x720.png");
        renderCompassScreenshot("store/screenshots/01_aligned.png", 295.0, 295.0, true);
        renderCompassScreenshot("store/screenshots/02_guiding.png", 295.0, 263.0, false);
        renderDetailsScreenshot("store/screenshots/03_details.png");
        renderGlanceScreenshot("store/screenshots/04_glance.png");
        renderPrayerTimesScreenshot("store/screenshots/05_prayers.png");

        System.out.println("Generated all store assets successfully.");
    }

    static Graphics2D prepGraphics(BufferedImage img) {
        Graphics2D g = img.createGraphics();
        g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
        g.setRenderingHint(RenderingHints.KEY_TEXT_ANTIALIASING, RenderingHints.VALUE_TEXT_ANTIALIAS_ON);
        g.setRenderingHint(RenderingHints.KEY_RENDERING, RenderingHints.VALUE_RENDER_QUALITY);
        g.setRenderingHint(RenderingHints.KEY_STROKE_CONTROL, RenderingHints.VALUE_STROKE_PURE);
        return g;
    }

    static void drawCenteredText(Graphics2D g, String text, double cx, double cy, Font font, Color color) {
        g.setFont(font);
        g.setColor(color);
        FontMetrics fm = g.getFontMetrics();
        int x = (int) Math.round(cx - fm.stringWidth(text) / 2.0);
        int y = (int) Math.round(cy + (fm.getAscent() - fm.getDescent()) / 2.0);
        g.drawString(text, x, y);
    }

    static void renderAppIcon(String outPath) throws Exception {
        int s = 500;
        BufferedImage img = new BufferedImage(s, s, BufferedImage.TYPE_INT_ARGB);
        Graphics2D g = prepGraphics(img);

        // Rounded-square dark emerald/obsidian base with >=16px safe padding
        int pad = 16;
        int box = s - pad * 2;
        RadialGradientPaint bgGrad = new RadialGradientPaint(
            new Point2D.Double(250, 210), 260f,
            new float[]{0f, 1f},
            new Color[]{new Color(0x0E, 0x29, 0x22), new Color(0x05, 0x0B, 0x0A)}
        );
        g.setPaint(bgGrad);
        g.fill(new RoundRectangle2D.Double(pad, pad, box, box, 110, 110));

        // Subtle outer border
        g.setColor(new Color(0x1E, 0x3F, 0x36));
        g.setStroke(new BasicStroke(4f));
        g.draw(new RoundRectangle2D.Double(pad + 2, pad + 2, box - 4, box - 4, 108, 108));

        double cx = 250, cy = 250;

        // Outer luminous emerald compass ring
        g.setColor(EMERALD);
        g.setStroke(new BasicStroke(12f));
        g.draw(new Ellipse2D.Double(cx - 178, cy - 178, 356, 356));

        // Inner fine gold-tinted compass track
        g.setColor(new Color(0x1E, 0x45, 0x3B));
        g.setStroke(new BasicStroke(3f));
        g.draw(new Ellipse2D.Double(cx - 146, cy - 146, 292, 292));

        // 12 precision ticks
        for (int i = 0; i < 12; i++) {
            double rad = Math.toRadians(i * 30.0);
            double r1 = (i % 3 == 0) ? 148 : 158;
            double r2 = 170;
            g.setColor(i == 0 ? GOLD : (i % 3 == 0 ? TICK_MAJOR : TICK_MINOR));
            g.setStroke(new BasicStroke(i % 3 == 0 ? 5f : 3f, BasicStroke.CAP_ROUND, BasicStroke.JOIN_ROUND));
            g.draw(new Line2D.Double(
                cx + Math.sin(rad) * r1, cy - Math.cos(rad) * r1,
                cx + Math.sin(rad) * r2, cy - Math.cos(rad) * r2
            ));
        }

        // Split-bevel emerald Qibla chevron pointing North/Up
        Path2D leftArrow = new Path2D.Double();
        leftArrow.moveTo(cx, 108);
        leftArrow.lineTo(cx - 46, 186);
        leftArrow.lineTo(cx, 166);
        leftArrow.closePath();
        g.setColor(EMERALD_BR);
        g.fill(leftArrow);

        Path2D rightArrow = new Path2D.Double();
        rightArrow.moveTo(cx, 108);
        rightArrow.lineTo(cx, 166);
        rightArrow.lineTo(cx + 46, 186);
        rightArrow.closePath();
        g.setColor(EMERALD_DARK);
        g.fill(rightArrow);

        // Stylized Kaaba cube centered below chevron
        double kx = cx - 64, ky = 204, kw = 128, kh = 128;
        g.setColor(KAABA_FILL);
        g.fill(new RoundRectangle2D.Double(kx, ky, kw, kh, 14, 14));

        // Gold Kiswah band
        g.setColor(GOLD);
        g.fill(new Rectangle2D.Double(kx + 4, ky + 30, kw - 8, 18));

        // Gold Kaaba door accent
        g.fill(new RoundRectangle2D.Double(kx + 74, ky + 66, 20, 42, 4, 4));

        // Crisp Gold outer frame
        g.setStroke(new BasicStroke(7f));
        g.draw(new RoundRectangle2D.Double(kx, ky, kw, kh, 14, 14));

        g.dispose();
        ImageIO.write(img, "PNG", new File(outPath));
    }

    static void drawWatchCompassFace(Graphics2D g, double cx, double cy, double r,
                                     double qiblaBearing, double heading, boolean aligned) {
        Shape prevClip = g.getClip();
        g.clip(new Ellipse2D.Double(cx - r, cy - r, r * 2, r * 2));

        g.setColor(BG_BLACK);
        g.fill(new Ellipse2D.Double(cx - r, cy - r, r * 2, r * 2));

        double rot = -heading;
        double delta = qiblaBearing - heading;
        while (delta > 180) delta -= 360;
        while (delta < -180) delta += 360;

        // Outer hairline
        g.setColor(RING_DIM);
        g.setStroke(new BasicStroke(1.5f));
        g.draw(new Ellipse2D.Double(cx - r * 0.96, cy - r * 0.96, r * 1.92, r * 1.92));

        // 24 ticks
        for (int i = 1; i < 24; i++) {
            double rad = Math.toRadians(i * 15.0 + rot);
            boolean major = (i % 3 == 0);
            double rIn = r * (major ? 0.88 : 0.91);
            double rOut = r * 0.96;
            g.setColor(major ? TICK_MAJOR : TICK_MINOR);
            g.setStroke(new BasicStroke(major ? 2.2f : 1.2f));
            g.draw(new Line2D.Double(
                cx + Math.sin(rad) * rIn, cy - Math.cos(rad) * rIn,
                cx + Math.sin(rad) * rOut, cy - Math.cos(rad) * rOut
            ));
        }

        // Crimson North triangle
        double nRad = Math.toRadians(rot);
        double sinN = Math.sin(nRad), cosN = Math.cos(nRad);
        double triHalf = r * 0.035;
        Path2D northTri = new Path2D.Double();
        northTri.moveTo(cx + sinN * r * 0.965, cy - cosN * r * 0.965);
        northTri.lineTo(cx + sinN * r * 0.875 - cosN * triHalf, cy - cosN * r * 0.875 - sinN * triHalf);
        northTri.lineTo(cx + sinN * r * 0.875 + cosN * triHalf, cy - cosN * r * 0.875 + sinN * triHalf);
        northTri.closePath();
        g.setColor(NORTH_RED);
        g.fill(northTri);

        // Cardinals
        String[] cards = {"N", "E", "S", "W"};
        Font cardFont = new Font("SansSerif", Font.BOLD, (int) Math.round(r * 0.095));
        for (int c = 0; c < 4; c++) {
            double cRad = Math.toRadians(c * 90.0 + rot);
            drawCenteredText(g, cards[c],
                cx + Math.sin(cRad) * r * 0.77,
                cy - Math.cos(cRad) * r * 0.77,
                cardFont, c == 0 ? NORTH_RED : CARDINAL);
        }

        // Fixed 12 o'clock lubber chevron
        Path2D lubber = new Path2D.Double();
        lubber.moveTo(cx, cy - r * 0.915);
        lubber.lineTo(cx - r * 0.052, cy - r * 0.995);
        lubber.lineTo(cx + r * 0.052, cy - r * 0.995);
        lubber.closePath();
        g.setColor(aligned ? EMERALD_BR : TEXT_WHITE);
        g.fill(lubber);

        // Split-bevel Qibla pointer
        double pRad = Math.toRadians(delta);
        double sinP = Math.sin(pRad), cosP = Math.cos(pRad);
        double wing = r * 0.082;
        double tipX = cx + sinP * r * 0.68, tipY = cy - cosP * r * 0.68;
        double notchX = cx + sinP * r * 0.50, notchY = cy - cosP * r * 0.50;
        double leftX = cx + sinP * r * 0.45 - cosP * wing, leftY = cy - cosP * r * 0.45 - sinP * wing;
        double rightX = cx + sinP * r * 0.45 + cosP * wing, rightY = cy - cosP * r * 0.45 + sinP * wing;

        Path2D pLeft = new Path2D.Double();
        pLeft.moveTo(tipX, tipY); pLeft.lineTo(leftX, leftY); pLeft.lineTo(notchX, notchY); pLeft.closePath();
        g.setColor(aligned ? EMERALD_BR : GOLD);
        g.fill(pLeft);

        Path2D pRight = new Path2D.Double();
        pRight.moveTo(tipX, tipY); pRight.lineTo(notchX, notchY); pRight.lineTo(rightX, rightY); pRight.closePath();
        g.setColor(aligned ? EMERALD_DARK : GOLD_DARK);
        g.fill(pRight);

        // Miniature Kaaba marker on outer track
        double mx = cx + sinP * r * 0.825, my = cy - cosP * r * 0.825;
        double kh = r * 0.058;
        g.setColor(BG_BLACK);
        g.fill(new Ellipse2D.Double(mx - kh - 4, my - kh - 4, (kh + 4) * 2, (kh + 4) * 2));
        g.setColor(KAABA_FILL);
        g.fill(new Rectangle2D.Double(mx - kh, my - kh, kh * 2, kh * 2));
        g.setColor(GOLD);
        g.fill(new Rectangle2D.Double(mx - kh + 1, my - kh * 0.5, kh * 2 - 2, kh * 0.36));
        g.setColor(aligned ? EMERALD_BR : GOLD);
        g.setStroke(new BasicStroke(2.2f));
        g.draw(new Rectangle2D.Double(mx - kh, my - kh, kh * 2, kh * 2));

        // Center medallion
        double rMed = r * 0.41;
        g.setColor(BG_BLACK);
        g.fill(new Ellipse2D.Double(cx - rMed, cy - rMed, rMed * 2, rMed * 2));
        g.setColor(RING_DIM);
        g.setStroke(new BasicStroke(2.2f));
        g.draw(new Ellipse2D.Double(cx - rMed, cy - rMed, rMed * 2, rMed * 2));

        if (aligned) {
            g.setColor(EMERALD);
            g.setStroke(new BasicStroke((float) (r * 0.028)));
            g.draw(new Ellipse2D.Double(cx - rMed, cy - rMed, rMed * 2, rMed * 2));
        } else if (Math.abs(delta) > 2) {
            g.setColor(GOLD);
            g.setStroke(new BasicStroke((float) (r * 0.024), BasicStroke.CAP_ROUND, BasicStroke.JOIN_ROUND));
            g.draw(new Arc2D.Double(cx - rMed, cy - rMed, rMed * 2, rMed * 2, 90, -delta, Arc2D.OPEN));
        }

        // Top row: GPS dot + ALIGNED/QIBLA
        Font smallFont = new Font("SansSerif", Font.BOLD, (int) Math.round(r * 0.088));
        String header = aligned ? "ALIGNED" : "QIBLA";
        g.setFont(smallFont);
        int hw = g.getFontMetrics().stringWidth(header);
        double dotR = r * 0.022;
        double totalW = dotR * 2 + 7 + hw;
        double topY = cy - r * 0.22;
        g.setColor(EMERALD);
        g.fill(new Ellipse2D.Double(cx - totalW / 2, topY - dotR, dotR * 2, dotR * 2));
        g.setColor(aligned ? EMERALD_BR : GOLD);
        FontMetrics fmH = g.getFontMetrics();
        g.drawString(header, (int) Math.round(cx - totalW / 2 + dotR * 2 + 7),
            (int) Math.round(topY + (fmH.getAscent() - fmH.getDescent()) / 2.0));

        // Center bearing number + vector degree ring
        Font numFont = new Font("SansSerif", Font.BOLD, (int) Math.round(r * 0.28));
        String numStr = String.valueOf((int) Math.round(qiblaBearing));
        g.setFont(numFont);
        FontMetrics fmN = g.getFontMetrics();
        int nw = fmN.stringWidth(numStr);
        double numX = cx - r * 0.025;
        double numY = cy;
        drawCenteredText(g, numStr, numX, numY, numFont, aligned ? EMERALD_BR : TEXT_WHITE);
        double degR = r * 0.024;
        g.setColor(aligned ? EMERALD_BR : TEXT_WHITE);
        g.setStroke(new BasicStroke(2.2f));
        g.draw(new Ellipse2D.Double(numX + nw / 2.0 + 4, numY - r * 0.11, degR * 2, degR * 2));

        // Bottom row
        String sub = aligned ? "FACING" : (delta < 0 ? "< " + (int) Math.round(-delta) + " L" : (int) Math.round(delta) + " R >");
        drawCenteredText(g, sub, cx, cy + r * 0.22, smallFont, aligned ? EMERALD_BR : TEXT_MUTED);

        // Left page dots (3 pages, page 0 active)
        drawPageDots(g, cx, cy, r, 0);

        g.setClip(prevClip);
    }

    static void drawPageDots(Graphics2D g, double cx, double cy, double r, int activePage) {
        double dotX = cx - r * 0.94;
        double step = 14.0;
        for (int p = 0; p < 3; p++) {
            double py = cy + (p - 1) * step;
            g.setColor(p == activePage ? TEXT_WHITE : TICK_MINOR);
            g.fill(new Ellipse2D.Double(dotX - 3, py - 3, 6, 6));
        }
    }

    static void renderHeroBanner(String outPath) throws Exception {
        int w = 1440, h = 720;
        BufferedImage img = new BufferedImage(w, h, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = prepGraphics(img);

        // Rich obsidian-to-emerald atmospheric gradient
        RadialGradientPaint bg = new RadialGradientPaint(
            new Point2D.Double(1040, 360), 760f,
            new float[]{0f, 0.55f, 1f},
            new Color[]{new Color(0x0B, 0x2F, 0x26), new Color(0x07, 0x13, 0x11), new Color(0x03, 0x06, 0x06)}
        );
        g.setPaint(bg);
        g.fillRect(0, 0, w, h);

        // Subtle geometric compass watermarks in background
        g.setColor(new Color(0x10, 0xB9, 0x81, 18));
        g.setStroke(new BasicStroke(2f));
        g.draw(new Ellipse2D.Double(1040 - 340, 360 - 340, 680, 680));
        g.draw(new Ellipse2D.Double(1040 - 410, 360 - 410, 820, 820));

        // Left typography column
        int leftX = 96;

        // Pill badge
        g.setColor(new Color(0x10, 0xB9, 0x81, 35));
        g.fill(new RoundRectangle2D.Double(leftX, 130, 290, 42, 21, 21));
        g.setColor(EMERALD);
        g.setStroke(new BasicStroke(1.5f));
        g.draw(new RoundRectangle2D.Double(leftX, 130, 290, 42, 21, 21));
        drawCenteredText(g, "GARMIN CONNECT IQ", leftX + 145, 151, new Font("SansSerif", Font.BOLD, 18), EMERALD_BR);

        // Main Title
        g.setFont(new Font("SansSerif", Font.BOLD, 92));
        g.setColor(TEXT_WHITE);
        g.drawString("QiblaPoint", leftX, 275);

        // Subtitle (Official Tagline)
        g.setFont(new Font("SansSerif", Font.PLAIN, 32));
        g.setColor(new Color(0xCB, 0xD5, 0xE1));
        g.drawString("Instant, offline Qibla direction", leftX, 340);
        g.drawString("with haptic lock & prayer times.", leftX, 384);

        // Feature chips
        String[] chips = {
            "100% Offline  -  Zero Background Drain",
            "GPS + Compass Permissions Only",
            "Indoor Cache, Haptic Lock & Daily Prayers"
        };
        int chipY = 456;
        for (String chip : chips) {
            g.setColor(EMERALD);
            g.fill(new Ellipse2D.Double(leftX + 4, chipY - 12, 10, 10));
            g.setFont(new Font("SansSerif", Font.BOLD, 22));
            g.setColor(GOLD);
            g.drawString(chip, leftX + 28, chipY);
            chipY += 46;
        }

        // Right side: Realistic Forerunner 965 titanium bezel + live QiblaPoint watch screen
        double wx = 1040, wy = 360, wr = 248;

        // Watch lugs hint
        g.setColor(new Color(0x1A, 0x1F, 0x24));
        g.fill(new RoundRectangle2D.Double(wx - 92, wy - wr - 58, 184, 90, 24, 24));
        g.fill(new RoundRectangle2D.Double(wx - 92, wy + wr - 32, 184, 90, 24, 24));

        // Titanium metallic outer bezel
        GradientPaint bezelGrad = new GradientPaint(
            (float) (wx - wr), (float) (wy - wr), new Color(0x47, 0x55, 0x69),
            (float) (wx + wr), (float) (wy + wr), new Color(0x1E, 0x29, 0x3B)
        );
        g.setPaint(bezelGrad);
        g.fill(new Ellipse2D.Double(wx - wr - 22, wy - wr - 22, (wr + 22) * 2, (wr + 22) * 2));

        // Inner dark bezel ring
        g.setColor(new Color(0x0B, 0x0E, 0x11));
        g.fill(new Ellipse2D.Double(wx - wr - 8, wy - wr - 8, (wr + 8) * 2, (wr + 8) * 2));

        // Live aligned QiblaPoint watch screen
        drawWatchCompassFace(g, wx, wy, wr, 295.0, 295.0, true);

        g.dispose();
        ImageIO.write(img, "PNG", new File(outPath));
    }

    static void renderCompassScreenshot(String outPath, double qibla, double heading, boolean aligned) throws Exception {
        int s = 454;
        BufferedImage img = new BufferedImage(s, s, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = prepGraphics(img);
        g.setColor(BG_BLACK);
        g.fillRect(0, 0, s, s);
        drawWatchCompassFace(g, s / 2.0, s / 2.0, s / 2.0, qibla, heading, aligned);
        g.dispose();
        ImageIO.write(img, "PNG", new File(outPath));
    }

    static void renderDetailsScreenshot(String outPath) throws Exception {
        int s = 454;
        BufferedImage img = new BufferedImage(s, s, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = prepGraphics(img);
        g.setColor(BG_BLACK);
        g.fillRect(0, 0, s, s);
        g.clip(new Ellipse2D.Double(0, 0, s, s));

        double cx = s / 2.0, cy = s / 2.0, r = s / 2.0;
        drawCenteredText(g, "QiblaPoint Details", cx, s * 0.13, new Font("SansSerif", Font.BOLD, 25), GOLD);
        g.setColor(RING_DIM);
        g.setStroke(new BasicStroke(1.5f));
        g.draw(new Line2D.Double(cx - r * 0.56, s * 0.205, cx + r * 0.56, s * 0.205));

        drawCenteredText(g, "295.1 deg WNW", cx, s * 0.295, new Font("SansSerif", Font.BOLD, 32), TEXT_WHITE);
        drawCenteredText(g, "7,920 km to Makkah", cx, s * 0.405, new Font("SansSerif", Font.BOLD, 24), EMERALD);
        drawCenteredText(g, "Next: Asr 15:16", cx, s * 0.515, new Font("SansSerif", Font.BOLD, 23), GOLD);
        drawCenteredText(g, "6.2088 S, 106.8456 E", cx, s * 0.625, new Font("SansSerif", Font.PLAIN, 20), TEXT_MUTED);
        drawCenteredText(g, "GPS: Live Lock", cx, s * 0.725, new Font("SansSerif", Font.BOLD, 20), EMERALD);
        drawCenteredText(g, "Hold flat / Fig-8 to cal", cx, s * 0.83, new Font("SansSerif", Font.PLAIN, 19), TEXT_MUTED);

        drawPageDots(g, cx, cy, r, 1);

        g.dispose();
        ImageIO.write(img, "PNG", new File(outPath));
    }

    static void renderGlanceScreenshot(String outPath) throws Exception {
        int w = 454, h = 150;
        BufferedImage img = new BufferedImage(w, h, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = prepGraphics(img);
        g.setColor(BG_BLACK);
        g.fillRect(0, 0, w, h);

        int iconSize = 58;
        int ix = 28, iy = (h - iconSize) / 2;
        g.setColor(KAABA_FILL);
        g.fillRect(ix, iy, iconSize, iconSize);
        g.setColor(GOLD);
        g.fillRect(ix + 2, iy + 14, iconSize - 4, 10);
        g.setColor(EMERALD);
        g.setStroke(new BasicStroke(3f));
        g.drawRect(ix, iy, iconSize, iconSize);

        int tx = ix + iconSize + 20;
        g.setFont(new Font("SansSerif", Font.BOLD, 20));
        g.setColor(GOLD);
        g.drawString("QIBLAPOINT", tx, 38);

        g.setFont(new Font("SansSerif", Font.BOLD, 28));
        g.setColor(TEXT_WHITE);
        g.drawString("295 WNW / 7,920 km", tx, 84);

        g.setFont(new Font("SansSerif", Font.BOLD, 22));
        g.setColor(EMERALD_BR);
        g.drawString("Next: Asr 15:16", tx, 126);

        g.dispose();
        ImageIO.write(img, "PNG", new File(outPath));
    }

    static void renderPrayerTimesScreenshot(String outPath) throws Exception {
        int s = 454;
        BufferedImage img = new BufferedImage(s, s, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = prepGraphics(img);
        g.setColor(BG_BLACK);
        g.fillRect(0, 0, s, s);
        g.clip(new Ellipse2D.Double(0, 0, s, s));

        double cx = s / 2.0, cy = s / 2.0, r = s / 2.0;
        drawCenteredText(g, "Prayer Times", cx, s * 0.115, new Font("SansSerif", Font.BOLD, 26), GOLD);
        drawCenteredText(g, "Asr in 1h 12m", cx, s * 0.205, new Font("SansSerif", Font.BOLD, 21), EMERALD_BR);

        g.setColor(RING_DIM);
        g.setStroke(new BasicStroke(1.5f));
        g.draw(new Line2D.Double(cx - r * 0.56, s * 0.268, cx + r * 0.56, s * 0.268));

        String[] names = {"Fajr", "Dhuhr", "Asr", "Maghrib", "Isha"};
        String[] times = {"04:09", "11:49", "15:16", "18:03", "19:19"};
        int activeIdx = 2;

        double colHalf = r * 0.63;
        double leftX = cx - colHalf;
        double rightX = cx + colHalf;
        double pillPadX = 14.0;
        double pillH = s * 0.094;
        Font rowFont = new Font("SansSerif", Font.BOLD, 24);
        g.setFont(rowFont);
        FontMetrics fm = g.getFontMetrics();

        for (int i = 0; i < 5; i++) {
            double rowY = s * (0.345 + i * 0.106);
            boolean isNext = (i == activeIdx);
            boolean isPast = (i < activeIdx);

            if (isNext) {
                RoundRectangle2D pill = new RoundRectangle2D.Double(
                    leftX - pillPadX, rowY - pillH / 2.0,
                    colHalf * 2.0 + pillPadX * 2.0, pillH, 16, 16
                );
                g.setColor(ROW_ACTIVE_BG);
                g.fill(pill);
                g.setColor(EMERALD_DARK);
                g.setStroke(new BasicStroke(1.6f));
                g.draw(pill);

                g.setColor(EMERALD_BR);
                g.fill(new Ellipse2D.Double(leftX, rowY - 4, 8, 8));
            }

            Color nameCol = isNext ? EMERALD_BR : (isPast ? TEXT_MUTED : TEXT_SOFT);
            Color timeCol = isNext ? TEXT_WHITE : (isPast ? TEXT_MUTED : TEXT_WHITE);
            double textY = rowY + (fm.getAscent() - fm.getDescent()) / 2.0;

            g.setFont(rowFont);
            g.setColor(nameCol);
            g.drawString(names[i], (int) Math.round(isNext ? leftX + 15 : leftX), (int) Math.round(textY));

            g.setColor(timeCol);
            int tw = fm.stringWidth(times[i]);
            g.drawString(times[i], (int) Math.round(rightX - tw), (int) Math.round(textY));
        }

        drawCenteredText(g, "KEMENAG", cx, s * 0.89, new Font("SansSerif", Font.PLAIN, 19), TEXT_MUTED);
        drawPageDots(g, cx, cy, r, 2);

        g.dispose();
        ImageIO.write(img, "PNG", new File(outPath));
    }
}

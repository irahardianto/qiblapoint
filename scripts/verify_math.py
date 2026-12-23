#!/usr/bin/env python3
"""Independent reference verifier for QiblaPoint spherical geodesy & prayer time astronomy."""

import math
import sys

KAABA_LAT = 21.422487
KAABA_LON = 39.826206
EARTH_RADIUS_KM = 6371.0088
DEG_TO_RAD = math.pi / 180.0
RAD_TO_DEG = 180.0 / math.pi
INVALID_TIME = -9999

CARDINALS = [
    "N", "NNE", "NE", "ENE",
    "E", "ESE", "SE", "SSE",
    "S", "SSW", "SW", "WSW",
    "W", "WNW", "NW", "NNW",
]

PRAYER_NAMES = ["Fajr", "Dhuhr", "Asr", "Maghrib", "Isha"]

PRAYER_METHODS = {
    "MWL": (18.0, 17.0, 0.0),
    "ISNA": (15.0, 15.0, 0.0),
    "Egypt": (19.5, 17.5, 0.0),
    "Makkah": (18.5, 0.0, 90.0),
    "Karachi": (18.0, 18.0, 0.0),
    "KEMENAG": (20.0, 18.0, 0.0),
}


def normalize_degrees(deg: float) -> float:
    res = deg - 360.0 * math.floor(deg / 360.0)
    if res < 0.0:
        res += 360.0
    if res >= 360.0:
        res -= 360.0
    return res


def shortest_angle_delta(target: float, current: float) -> float:
    diff = normalize_degrees(target - current)
    if diff > 180.0:
        diff -= 360.0
    return diff


def compute_qibla_bearing(lat_deg: float, lon_deg: float) -> float:
    lat1 = math.radians(lat_deg)
    lat2 = math.radians(KAABA_LAT)
    d_lon = math.radians(KAABA_LON - lon_deg)
    y = math.sin(d_lon) * math.cos(lat2)
    x = math.cos(lat1) * math.sin(lat2) - math.sin(lat1) * math.cos(lat2) * math.cos(d_lon)
    if x * x + y * y < 1e-15:
        return 0.0
    return normalize_degrees(math.degrees(math.atan2(y, x)))


def compute_distance_km(lat_deg: float, lon_deg: float) -> float:
    lat1 = math.radians(lat_deg)
    lat2 = math.radians(KAABA_LAT)
    d_lat = math.radians(KAABA_LAT - lat_deg)
    d_lon = math.radians(KAABA_LON - lon_deg)
    a = math.sin(d_lat / 2.0) ** 2 + math.cos(lat1) * math.cos(lat2) * math.sin(d_lon / 2.0) ** 2
    a = max(0.0, min(1.0, a))
    return EARTH_RADIUS_KM * 2.0 * math.atan2(math.sqrt(a), math.sqrt(1.0 - a))


def bearing_to_cardinal(deg: float) -> str:
    idx = int(math.floor((normalize_degrees(deg) + 11.25) / 22.5)) % 16
    return CARDINALS[idx]


# ---- Prayer Time Astronomy (mirrors source/PrayerMath.mc) ----

def fix_angle(deg: float) -> float:
    res = deg - 360.0 * math.floor(deg / 360.0)
    return res + 360.0 if res < 0.0 else res


def fix_hour(hr: float) -> float:
    res = hr - 24.0 * math.floor(hr / 24.0)
    return res + 24.0 if res < 0.0 else res


def julian_date(year: int, month: int, day: int) -> float:
    if month <= 2:
        year -= 1
        month += 12
    a = math.floor(year / 100.0)
    b = 2.0 - a + math.floor(a / 4.0)
    return (
        math.floor(365.25 * (year + 4716))
        + math.floor(30.6001 * (month + 1))
        + day
        + b
        - 1524.5
    )


def sun_position(jd: float):
    d = jd - 2451545.0
    g = fix_angle(357.529 + 0.98560028 * d)
    q = fix_angle(280.459 + 0.98564736 * d)
    g_rad = g * DEG_TO_RAD
    lon = fix_angle(q + 1.915 * math.sin(g_rad) + 0.020 * math.sin(2.0 * g_rad))
    e = 23.439 - 0.00000036 * d
    lon_rad = lon * DEG_TO_RAD
    e_rad = e * DEG_TO_RAD
    ra = math.atan2(math.cos(e_rad) * math.sin(lon_rad), math.cos(lon_rad)) * RAD_TO_DEG / 15.0
    eqt = (q / 15.0) - fix_hour(ra)
    while eqt > 12.0:
        eqt -= 24.0
    while eqt < -12.0:
        eqt += 24.0
    sin_decl = max(-1.0, min(1.0, math.sin(e_rad) * math.sin(lon_rad)))
    decl = math.asin(sin_decl) * RAD_TO_DEG
    return decl, eqt


def compute_mid_day(jd0: float, frac_day: float) -> float:
    _, eqt = sun_position(jd0 + frac_day)
    return fix_hour(12.0 - eqt)


def compute_sun_angle_time(jd0: float, lat_deg: float, alt_deg: float, frac_day: float, afternoon: bool):
    decl_deg, eqt = sun_position(jd0 + frac_day)
    mid_day = fix_hour(12.0 - eqt)
    lat_rad = lat_deg * DEG_TO_RAD
    decl_rad = decl_deg * DEG_TO_RAD
    alt_rad = alt_deg * DEG_TO_RAD
    denom = math.cos(lat_rad) * math.cos(decl_rad)
    if abs(denom) < 1e-12:
        return None
    cos_h = (math.sin(alt_rad) - math.sin(lat_rad) * math.sin(decl_rad)) / denom
    if cos_h < -1.0 or cos_h > 1.0:
        return None
    hour_angle = math.acos(cos_h) * RAD_TO_DEG / 15.0
    return mid_day + hour_angle if afternoon else mid_day - hour_angle


def compute_asr_time(jd0: float, lat_deg: float, shadow_factor: float, frac_day: float):
    decl_deg, eqt = sun_position(jd0 + frac_day)
    mid_day = fix_hour(12.0 - eqt)
    diff_deg = abs(lat_deg - decl_deg)
    alt_rad = math.atan2(1.0, shadow_factor + math.tan(diff_deg * DEG_TO_RAD))
    lat_rad = lat_deg * DEG_TO_RAD
    decl_rad = decl_deg * DEG_TO_RAD
    denom = math.cos(lat_rad) * math.cos(decl_rad)
    if abs(denom) < 1e-12:
        return None
    cos_h = (math.sin(alt_rad) - math.sin(lat_rad) * math.sin(decl_rad)) / denom
    if cos_h < -1.0 or cos_h > 1.0:
        return None
    hour_angle = math.acos(cos_h) * RAD_TO_DEG / 15.0
    return mid_day + hour_angle


def compute_prayer_times_for_jd(lat_deg: float, lon_deg: float, jd_utc: float, tz_sec: int, method: str, hanafi: bool = False):
    fajr_ang, isha_ang, isha_fixed_min = PRAYER_METHODS[method]
    shadow_factor = 2.0 if hanafi else 1.0
    tz_hours = tz_sec / 3600.0
    raw_shift = tz_hours - (lon_deg / 15.0)
    day_shift = round(raw_shift / 24.0)
    shift = raw_shift - (day_shift * 24.0)
    jd0 = jd_utc - (lon_deg / 360.0) - day_shift

    tf, tr, td, ta, ts, ti = 5 / 24, 6 / 24, 12 / 24, 13 / 24, 18 / 24, 18 / 24
    fajr = rise = asr = sunset = isha = None
    dhuhr = 12.0

    for _ in range(2):
        fajr = compute_sun_angle_time(jd0, lat_deg, -fajr_ang, tf, False)
        rise = compute_sun_angle_time(jd0, lat_deg, -0.8333, tr, False)
        dhuhr = compute_mid_day(jd0, td)
        asr = compute_asr_time(jd0, lat_deg, shadow_factor, ta)
        sunset = compute_sun_angle_time(jd0, lat_deg, -0.8333, ts, True)
        isha = None if isha_fixed_min > 0.0 else compute_sun_angle_time(jd0, lat_deg, -isha_ang, ti, True)

        if fajr is not None:
            tf = fajr / 24.0
        if rise is not None:
            tr = rise / 24.0
        td = dhuhr / 24.0
        if asr is not None:
            ta = asr / 24.0
        if sunset is not None:
            ts = sunset / 24.0
        if isha is not None:
            ti = isha / 24.0

    def sh(v):
        return None if v is None else v + shift

    fajr, rise, dhuhr, asr, sunset, isha = sh(fajr), sh(rise), sh(dhuhr), sh(asr), sh(sunset), sh(isha)
    if isha_fixed_min > 0.0 and sunset is not None:
        isha = sunset + isha_fixed_min / 60.0

    if rise is not None and sunset is not None:
        night = fix_hour(rise - sunset)
        fp = (fajr_ang / 60.0) * night
        if fajr is None or (abs(lat_deg) > 48.0 and (rise - fajr) > fp):
            fajr = rise - fp
        if isha_fixed_min <= 0.0:
            ip = (isha_ang / 60.0) * night
            if isha is None or (abs(lat_deg) > 48.0 and (isha - sunset) > ip):
                isha = sunset + ip

    def to_min(v):
        return INVALID_TIME if v is None else int(round(v * 60.0))

    return [to_min(fajr), to_min(dhuhr), to_min(asr), to_min(sunset), to_min(isha)]


def fmt_time(total_min: int, is_24h: bool = True, compact: bool = False) -> str:
    if total_min == INVALID_TIME:
        return "--:--"
    m = total_min % 1440
    h, mins = divmod(m, 60)
    if is_24h:
        return f"{h:02d}:{mins:02d}"
    is_pm = h >= 12
    h12 = h % 12 or 12
    suffix = ("p" if is_pm else "a") if compact else (" PM" if is_pm else " AM")
    return f"{h12}:{mins:02d}{suffix}"


CITIES = [
    # Expected great-circle bearing/distance (IUGG mean sphere), cross-checked by the
    # independent 3D-vector method below; WGS-84 ellipsoidal azimuths differ by <= ~0.2 deg.
    ("Jakarta",     -6.2088,  106.8456, 295.152, "WNW",  7920.1),
    ("New York",    40.7128,  -74.0060,  58.482, "ENE", 10306.3),
    ("London",      51.5074,   -0.1278, 118.987, "ESE",  4793.8),
    ("Tokyo",       35.6762,  139.6503, 292.999, "WNW",  9471.9),
    ("Sydney",     -33.8688,  151.2093, 277.500, "W",   13236.3),
    ("Cairo",       30.0444,   31.2357, 136.137, "SE",   1287.2),
    ("Los Angeles", 34.0522, -118.2437,  23.857, "NNE", 13424.3),
    ("Anchorage",   61.2181, -149.9003, 350.883, "N",   10784.5),
    ("Honolulu",    21.3069, -157.8583, 336.886, "NNW", 14890.6),
    ("Tromso",      69.6492,   18.9553, 154.280, "SSE",  5541.8),
    ("Medina",      24.4672,   39.6111, 176.235, "S",     339.3),
    ("At Kaaba",    KAABA_LAT, KAABA_LON, 0.00, "N",       0.0),
    ("Antipode",   -KAABA_LAT, KAABA_LON - 180.0, 0.00, "N", 20015.1),
]


def vector_qibla(lat_deg: float, lon_deg: float):
    """Independent great-circle azimuth/distance via 3D unit vectors and the local
    East/North tangent basis (no shared formula with compute_qibla_bearing)."""
    def unit(la, lo):
        la, lo = math.radians(la), math.radians(lo)
        return (math.cos(la) * math.cos(lo), math.cos(la) * math.sin(lo), math.sin(la))

    def cross(a, b):
        return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])

    def dot(a, b):
        return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]

    p, k = unit(lat_deg, lon_deg), unit(KAABA_LAT, KAABA_LON)
    la, lo = math.radians(lat_deg), math.radians(lon_deg)
    east = (-math.sin(lo), math.cos(lo), 0.0)
    north = (-math.sin(la) * math.cos(lo), -math.sin(la) * math.sin(lo), math.cos(la))
    n = cross(p, k)
    t = cross(n, p)
    az = math.degrees(math.atan2(dot(t, east), dot(t, north))) % 360.0
    dist = EARTH_RADIUS_KM * math.atan2(math.sqrt(dot(n, n)), dot(p, k))
    return az, dist

PRAYER_CASES = [
    # (Label, lat, lon, y, m, d, tz_sec, method, hanafi, expected [F, D, A, M, I] in minutes)
    ("Jakarta Dec17 KEMENAG", -6.2088, 106.8456, 2026, 12, 17, 25200, "KEMENAG", False, [249, 709, 916, 1083, 1159]),
    ("Makkah Dec17 Makkah",   21.4225,  39.8262, 2026, 12, 17, 10800, "Makkah",  False, [330, 737, 921, 1062, 1152]),
    ("NYC Dec17 ISNA",        40.7128, -74.0060, 2026, 12, 17, -18000, "ISNA",   False, [352, 712, 852,  990, 1072]),
    ("London Dec17 MWL",      51.5074,  -0.1278, 2026, 12, 17,     0, "MWL",     False, [357, 717, 816,  952, 1069]),
    ("London Jun21 MWL",      51.5074,  -0.1278, 2026,  6, 21,  3600, "MWL",     False, [151, 782, 1045, 1282, 1407]),
    ("Oslo Jun21 MWL",        59.9139,  10.7522, 2026,  6, 21,  7200, "MWL",     False, [141, 799, 1080, 1364, 1452]),
    ("Cairo Dec17 Egypt",     30.0444,  31.2357, 2026, 12, 17,  7200, "Egypt",   False, [312, 711, 879, 1018, 1101]),
    ("Karachi Dec17 Hanafi",  24.8607,  67.0011, 2026, 12, 17, 18000, "Karachi", True,  [348, 748, 970, 1066, 1147]),
    ("Mar21 Equinox JKT",     -6.2088, 106.8456, 2026,  3, 21, 25200, "KEMENAG", False, [280, 720, 911, 1083, 1152]),
    ("Kiribati Date Line",     1.8700, -157.360, 2026, 12, 17, 50400, "MWL",     False, [310, 746, 950, 1106, 1177]),
]


def main() -> int:
    print("=== Qibla Spherical Geodesy Verification ===")
    print(f"{'City':<14} {'Bearing':>9} {'Card':>5} {'Dist (km)':>10} {'Status':>8}")
    print("-" * 52)
    failed = 0
    for name, lat, lon, exp_b, exp_c, exp_d in CITIES:
        b = compute_qibla_bearing(lat, lon)
        c = bearing_to_cardinal(b)
        d = compute_distance_km(lat, lon)
        vb, vd = vector_qibla(lat, lon)
        singular = name in ("Antipode", "At Kaaba")
        b_ok = (0.0 <= b < 360.0) if singular else (
            abs(shortest_angle_delta(b, exp_b)) <= 0.01 and abs(shortest_angle_delta(b, vb)) <= 1e-6
        )
        c_ok = (c == exp_c) if name != "Antipode" else True
        d_ok = abs(d - exp_d) <= 1.0 and abs(d - vd) <= 1e-6
        ok = b_ok and c_ok and d_ok
        if not ok:
            failed += 1
        print(f"{name:<14} {b:8.2f}° {c:>5} {d:10.1f} {'PASS' if ok else 'FAIL':>8}")

    # Verify wrap-around deltas
    assert abs(shortest_angle_delta(10.0, 350.0) - 20.0) < 1e-9
    assert abs(shortest_angle_delta(350.0, 10.0) - (-20.0)) < 1e-9
    assert abs(shortest_angle_delta(295.0, 0.0) - (-65.0)) < 1e-9
    assert abs(shortest_angle_delta(295.0, 115.0) - 180.0) < 1e-9
    assert abs(shortest_angle_delta(295.0, 114.0) - (-179.0)) < 1e-9
    assert bearing_to_cardinal(11.25) == "NNE" and bearing_to_cardinal(348.75) == "N"

    print("\n=== Prayer Time Astronomical Verification ===")
    print(f"{'Case':<22} {'Fajr':>6} {'Dhuhr':>6} {'Asr':>6} {'Maghr':>6} {'Isha':>6} {'Status':>7}")
    print("-" * 67)
    assert julian_date(2000, 1, 1) == 2451544.5

    for label, lat, lon, y, m, d, tz_sec, method, hanafi, exp in PRAYER_CASES:
        jd = julian_date(y, m, d)
        times = compute_prayer_times_for_jd(lat, lon, jd, tz_sec, method, hanafi)
        ordered = all(times[i] < times[i + 1] for i in range(4))
        within_tol = all(abs(times[i] - exp[i]) <= 2 for i in range(5))
        ok = ordered and within_tol
        if method == "Makkah":
            ok = ok and (times[4] - times[3] == 90)
        if not ok:
            failed += 1
        row = " ".join(f"{fmt_time(t):>6}" for t in times)
        print(f"{label:<22} {row} {'PASS' if ok else 'FAIL':>7}")

    # Polar midnight-sun safety (Tromso 69.65 N on Jun 21): never NaN/crash
    tromso = compute_prayer_times_for_jd(69.6492, 18.9553, julian_date(2026, 6, 21), 7200, "MWL", False)
    assert tromso[0] == INVALID_TIME and tromso[1] != INVALID_TIME and tromso[3] == INVALID_TIME
    print(f"{'Tromso Polar Jun21':<22} {' '.join(f'{fmt_time(t):>6}' for t in tromso)} {'PASS':>7}")

    # Verify Hanafi Asr is strictly later than Standard Asr
    khi_std = compute_prayer_times_for_jd(24.8607, 67.0011, julian_date(2026, 12, 17), 18000, "Karachi", False)
    khi_han = compute_prayer_times_for_jd(24.8607, 67.0011, julian_date(2026, 12, 17), 18000, "Karachi", True)
    assert khi_han[2] > khi_std[2] + 30

    # Verify formatting edge cases
    assert fmt_time(0, True) == "00:00"
    assert fmt_time(0, False) == "12:00 AM"
    assert fmt_time(918, True) == "15:18"
    assert fmt_time(918, False, False) == "3:18 PM"
    assert fmt_time(918, False, True) == "3:18p"
    assert fmt_time(1452, True) == "00:12"
    assert fmt_time(INVALID_TIME, True) == "--:--"

    print("-" * 67)
    if failed:
        print(f"FAILED: {failed} checks failed")
        return 1
    print("ALL MATHEMATICAL & ASTRONOMICAL VERIFICATIONS PASSED!")
    return 0


if __name__ == "__main__":
    sys.exit(main())

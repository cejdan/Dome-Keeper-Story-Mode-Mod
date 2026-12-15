"""The ascent (#482, quota/scene_ascent.gd): up the beam, clinging to the
last crate, from over the dome into the hauler's bay, where the scanner
prices the keeper.

  asc_sky     640 x 1400   night over the planet, the dome far below at the
                           bottom (x 0.5 of the climb)
  asc_cloud   640 x 90     a band of thin cloud, lit from below (tiles)
  asc_belly   640 x 300    the hauler's belly from below, the hatch in it
  asc_bay     640 x 360    the bay inside: the dock, the scanner's arch, the
                           panel, the belt out to the right

Run from the Dome Keeper folder: ../tools/art-venv/Scripts/python.exe art/tools/quota/ascent.py"""
from qkit import *

HATCH = (320, 0, 90)           # the hatch in asc_belly: middle x, y, width
DOCK = (320, 330)              # the bay's floor under the crate (scene_ascent.gd)
PANEL = (500, 150, 124, 70)    # the scanner's screen: x, y, w, h


def paint_sky(rng):
    w, h = 640, 1400
    C = Canvas(w, h)
    yy, xx = np.mgrid[0:h, 0:w]
    SKY = ramp("020208", "04040c", "070814", "0b0b1c", "120f28", "1d1536", "2e1d48", "452659", "6a3a70")
    v = np.clip((yy / h) ** 2.2 * 0.95 + (fbm(h, w, 60, 140, rng, 3) - 0.5) * 0.12, 0, 1)
    C.paint(np.ones((h, w), bool), v, SKY)
    for i in range(700):
        x, y = int(rng.integers(0, w)), int(rng.integers(0, int(h * 0.85)))
        b = rng.random()
        C.px(x, y, "ffecd6" if b > 0.9 else ("bfd7e7" if b > 0.6 else "46505e"))
        if b > 0.97:
            for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                C.px(x + d[0], y + d[1], "343c48")
    # the ground: rock pillars and the plain, the planet's purples
    LAND = ramp("07050c", "0d0916", "150d22", "1e1230", "2a183e", "3a2050")
    ground = np.zeros((h, w), bool)
    base = h - 70 + (fbm(1, w, 1, 40, rng, 3)[0] * 30).astype(int)
    for x in range(w):
        ground[base[x]:, x] = True
    for px, pw, ph in ((70, 40, 190), (150, 22, 120), (470, 56, 230), (560, 30, 140), (612, 26, 100)):
        m = poly_mask(w, h, [(px - pw / 2, h), (px - pw * 0.4, h - ph), (px - pw * 0.1, h - ph - 12), (px + pw * 0.3, h - ph + 6), (px + pw / 2, h)])
        ground |= m
    gv = np.clip(0.35 - (yy - (h - 260)) / 900.0 + (fbm(h, w, 8, 8, rng, 3) - 0.5) * 0.3 + (xx < 320) * 0.04, 0, 1)
    C.flat(outline_of(ground), "050309")
    C.paint(ground, gv, LAND)
    # the dome, far below, its glass catching the beam
    dx, dy = 320, h - 74
    dome = ellipse_mask(w, h, dx, dy, 15, 11) & (yy <= dy)
    C.flat(outline_of(dome), "050309")
    C.paint(dome, np.clip(0.5 + (dy - yy) / 30.0 + 0 * xx, 0, 1), GLASS)
    C.rect(dx - 15, dy, 31, 2, "343c48")
    C.light(dx - 8, dy - 6, 0.0, HUE_COLD, 16, 6, halo=10, power=0.7)
    # the run's searchlight pools fading on the plain
    for sx in (200, 440):
        C.light(sx - 6, h - 68, 0.0, HUE_SODIUM, 12, 1, halo=8, power=0.35)
    return C


def paint_cloud(rng):
    w, h = 640, 90
    C = Canvas(w, h)
    yy, xx = np.mgrid[0:h, 0:w]
    n = fbm(h, w, 10, 50, rng, 4, wrap=True)
    shape = np.exp(-((yy - 45) / 24.0) ** 2)
    m = (n * shape) > 0.33
    CL = ramp("0d0a1a", "151028", "201636", "2e1d48", "452659", "6a3a70")
    v = np.clip((yy - 20) / 60.0 * 0.7 + (n - 0.5) * 0.6, 0, 1)
    C.paint(m, v, CL)
    C.a[m] = 1
    return C


def glow_area(C, value, when, hue):
    m = (value > C.li) & (value > 0.015)
    C.li[m] = value[m]
    C.lo[m] = when
    C.lh[m] = hue


def paint_belly(rng):
    """The hull edge-on: its thickness, the hatch through it (open), and
    under it the floods shining down into the night."""
    w, h = 640, 200
    C = Canvas(w, h)
    yy, xx = np.mgrid[0:h, 0:w]
    hx, hy, hw = HATCH
    top, bot = 0, 64                      # the hull's thickness in the picture
    hull = (yy >= top) & (yy < bot)
    v = 0.3 - (yy - top) / 200.0 + (fbm(h, w, 4, 40, rng, 3) - 0.5) * 0.1 - grime(h, w, rng, 0.15)
    for sx in range(0, w, 40):
        v[:, sx] -= 0.08
    v[bot - 1, :] -= 0.15
    v[bot - 3, :] += 0.08
    C.paint(hull, np.clip(v, 0, 1), METAL)
    # ribs inside the hull, seen through the cut
    for ry in (16, 34, 50):
        C.rect(0, ry, w, 2, "151a22")
    # the hatch: a shaft through the hull, its doors slid into the hull each side
    hole = hull & (np.abs(xx - hx) < hw / 2)
    C.flat(hole, "0b0d12")
    C.a[hole] = 0
    for side in (-1, 1):
        x0 = hx + side * (hw / 2) + (0 if side > 0 else -40)
        door = rect_mask(w, h, x0, bot - 10, 40, 8)
        C.flat(outline_of(door), "05070c")
        C.paint(door, np.full((h, w), 0.5), METAL)
        C.flat(door & (((xx + yy) // 4) % 2 == 0), "d9951f")
    # under the hull: lamp housings and their light down into the dark
    for i in range(-6, 7):
        fx = hx + i * 50 + (8 if i % 2 else 0)
        if abs(fx - hx) < hw / 2 + 16 or fx < 4 or fx > w - 4:
            continue
        C.rect(fx - 4, bot, 8, 3, "1d232d")
        C.rect(fx - 3, bot + 3, 6, 1, "ffd46a")
        C.light(fx - 3, bot + 3, 0.0, HUE_SODIUM, 6, 1, halo=8, power=1.0)
        u = (yy - bot - 4) / 130.0
        half = 3 + u * 26
        inside = (u >= 0) & (u <= 1) & (np.abs(xx - fx) <= half)
        val = np.where(inside, 0.2 * np.clip(1 - u, 0, 1) ** 1.4 * (1 - (np.abs(xx - fx) / np.maximum(half, 1)) ** 2), 0)
        glow_area(C, np.floor(val * 20 + bayer(h, w) * 0.9) / 20.0, 0.0, HUE_SODIUM)
    for bx in (30, 610):
        C.rect(bx, bot, 2, 2, "ff4030")
        C.light(bx, bot, 0.05, HUE_RED, 2, 2, halo=6)
    # the hatch's light spilling down
    u = (yy - bot) / 150.0
    inside = (u >= 0) & (u <= 1) & (np.abs(xx - hx) <= hw / 2 + u * 30)
    glow_area(C, np.floor(np.where(inside, 0.3 * (1 - u) ** 1.2, 0) * 20 + bayer(h, w) * 0.9) / 20.0, 0.0, HUE_SODIUM)
    return C


def paint_bay(rng):
    w, h = 640, 360
    C = Canvas(w, h)
    yy, xx = np.mgrid[0:h, 0:w]
    dx, dy = DOCK
    gr = grime(h, w, rng, 0.2)
    v = 0.2 - gr * 0.6 + (fbm(h, w, 6, 30, rng, 3) - 0.5) * 0.08 + np.clip(1 - np.hypot(xx - dx, yy - 200) / 340.0, 0, 1) * 0.18
    for sx in range(0, w, 48):
        v[:, sx] -= 0.05
    for sy in range(20, h, 40):
        v[sy, :] -= 0.05
    # the hall behind: dark, hazier and lighter toward the floor
    v = 0.05 + (yy / h) * 0.16 + (fbm(h, w, 30, 60, rng, 3) - 0.5) * 0.05
    C.paint(np.ones((h, w), bool), np.clip(v, 0, 1), METAL)
    HAZE = np.clip((yy - 40) / 300.0, 0, 1)
    # far racks of containers, shelf on shelf into the dark
    CARGO = [BRAND, RUST, TEAL, METAL]
    for sy in range(46, 316, 9):
        C.rect(0, sy + 7, w, 1, "151a22")
        x = int(rng.integers(-6, 0))
        while x < w:
            cw = int(rng.integers(8, 15))
            if rng.random() < 0.85:
                ramp_ = CARGO[int(rng.integers(0, 4))]
                val = 0.06 + HAZE[sy, 0] * 0.13 + rng.random() * 0.04
                C.paint(rect_mask(w, h, x, sy + 1, cw - 1, 6), np.full((h, w), val), ramp_ if rng.random() < 0.35 else METAL)
            x += cw
        for lx in range(int(rng.integers(0, 40)), w, int(rng.integers(36, 60))):
            C.px(lx, sy + 7, "ffd46a")
            C.light(lx, sy + 7, float(rng.random()) * 0.6, HUE_SODIUM, 1, 1, halo=2, power=0.35)
    # mid stacks: towers of big containers either side of the dock
    for tx0, tx1 in ((0, 228), (412, 640)):
        x = tx0 + int(rng.integers(0, 8))
        while x < tx1 - 20:
            cw = int(rng.integers(30, 46))
            top = int(rng.integers(120, 250))
            y = 340
            while y - 14 > top:
                ramp_ = CARGO[int(rng.integers(0, 3))]
                m = rect_mask(w, h, x, y - 14, cw - 2, 13)
                C.flat(outline_of(m), "07080d")
                cv = 0.08 + rng.random() * 0.07 + (yy - top) / 1200.0 - grime(h, w, rng, 0.0, streak=False) * 0 + ((xx - x) % 4 == 0) * -0.06 + ((yy - (y - 14)) < 2) * 0.08
                C.paint(m, np.clip(cv, 0, 1), ramp_)
                if rng.random() < 0.3:
                    text3(C, "HM", x + 4, y - 10, "1d232d")
                y -= 14
            x += cw + int(rng.integers(2, 12))
    # girders up through it all, hazard paint at their feet
    for gx in (14, 212, 418, 616):
        g = rect_mask(w, h, gx, 0, 12, 341)
        C.flat(outline_of(g), "05070c")
        C.paint(g, np.clip(0.42 - (np.abs(xx - gx - 6) < 2) * 0.12 + ((yy % 24) == 0) * 0.1 + 0 * yy, 0, 1), METAL)
        C.flat(g & (yy > 318) & (((xx + yy) // 4) % 2 == 0), "f2b632")
        C.flat(g & (yy > 318) & (((xx + yy) // 4) % 2 == 1), "151a22")
    # the gantry overhead, a trolley over the dock and its empty claw
    gb = rect_mask(w, h, 0, 34, w, 12)
    C.flat(outline_of(gb), "05070c")
    C.paint(gb, np.clip(0.38 + ((xx % 16) < 2) * -0.12 + (yy == 35) * 0.2 + 0 * yy, 0, 1), METAL)
    tr = rect_mask(w, h, dx - 14, 44, 28, 10)
    C.flat(outline_of(tr), "05070c")
    C.paint(tr, np.full((h, w), 0.5), METAL)
    C.rect(dx - 1, 54, 2, 50, "1d232d")
    for side in (-1, 1):
        C.line((dx, 104), (dx + side * 10, 112), "343c48")
        C.line((dx + side * 10, 112), (dx + side * 7, 120), "343c48")
    C.rect(dx - 5, 102, 10, 4, "46505e")
    # haze under the lamps, light pools on the floor
    for lx in (dx - 120, dx, dx + 120):
        u = (yy - 22) / 318.0
        half = 4 + u * 60
        inside = (u >= 0) & (u <= 1) & (np.abs(xx - lx) <= half)
        val = np.where(inside, 0.09 * np.clip(1 - np.abs(xx - lx) / np.maximum(half, 1), 0, 1) * (0.4 + u), 0)
        glow_area(C, np.floor(val * 24 + bayer(h, w) * 0.9) / 24.0, 0.0 if lx == dx else 0.3, HUE_SODIUM)
    # the floor, the hatch in it (closing under the crate is the scene's)
    fl = yy >= dy + 10
    C.paint(fl, np.clip(0.3 - (yy - dy) / 80.0 - ((xx % 6) == 0) * 0.05, 0, 1), METAL)
    C.rect(0, dy + 10, w, 1, "76828f")
    C.flat((np.abs(xx - dx) < 53) & (yy >= dy + 10) & (yy < dy + 14) & (((xx + yy) // 4) % 2 == 0), "f2b632")
    # the hatch in the floor: open (the hull's shaft under it is asc_belly's)
    C.a[(np.abs(xx - dx) < HATCH[2] / 2) & (yy >= dy + 10)] = 0
    # the scanner's arch over the dock
    arch = (np.abs(xx - dx) < 80) & (np.abs(xx - dx) > 68) & (yy > 140) & (yy <= dy + 10)
    arch |= (np.abs(xx - dx) < 80) & (yy > 130) & (yy <= 142)
    C.flat(outline_of(arch), "05070c")
    C.paint(arch, np.clip(0.55 - (yy - 130) / 600.0 - gr * 0.5 + (np.abs(xx - dx) > 74) * 0.1, 0, 1), METAL)
    C.flat(arch & (yy > 132) & (yy < 140) & (((xx + yy) // 4) % 2 == 0), "f2b632")
    for ax in (dx - 74, dx + 73):
        for ay in range(150, dy, 14):
            C.rect(ax, ay, 2, 2, "ff4030")
            C.light(ax, ay, 0.2, HUE_RED, 2, 2, halo=3, power=0.5)
    text3(C, "SCANNER", dx - text3_w("SCANNER") // 2, 120, "a8721c")
    # clamps on the floor each side of the dock
    for cx in (dx - 46, dx + 34):
        C.paint(rect_mask(w, h, cx, dy, 12, 10), np.full((h, w), 0.45), METAL)
    # the panel
    px, py, pw, ph = PANEL
    pm = rect_mask(w, h, px - 4, py - 4, pw + 8, ph + 8)
    C.flat(outline_of(pm), "05070c")
    C.paint(pm, np.full((h, w), 0.4), METAL)
    C.flat(rect_mask(w, h, px, py, pw, ph), "0b0606")
    C.li[rect_mask(w, h, px - 4, py - 4, pw + 8, ph + 8)] = 0
    C.rect(px + pw // 2 - 1, py + ph + 4, 2, dy + 10 - py - ph - 4, "1d232d")
    # the belt out to the right
    C.paint(rect_mask(w, h, dx + 60, dy - 4, w - dx - 60, 14), np.clip(0.35 - (yy - dy + 4) / 30.0 + 0 * xx, 0, 1), METAL)
    for x in range(dx + 64, w, 12):
        C.flat(ellipse_mask(w, h, x + 3, dy + 4, 3, 3), "283746")
    C.rect(w - 50, dy - 54, 50, 50, "07080d")
    C.li[dy - 54:dy - 4, w - 50:] = 0
    text3(C, "TO HOLD", w - 46, dy - 64, "a8721c")
    text3(C, "BAY 2", 30, 40, "46505e")
    # the lamps up in the dark, light down on the dock
    for lx in (dx - 120, dx, dx + 120):
        C.rect(lx - 5, 18, 10, 3, "1d232d")
        C.rect(lx - 3, 21, 6, 1, "ffe6b0")
        C.light(lx - 3, 21, 0.0 if lx == dx else 0.3, HUE_SODIUM, 6, 1, halo=8, power=1.0)
    return C


if __name__ == "__main__":
    rng = np.random.default_rng(2031)
    sky = paint_sky(rng)
    sky.save("asc_sky")
    cloud = paint_cloud(rng)
    cloud.save("asc_cloud", lights=False)
    belly = paint_belly(rng)
    belly.save("asc_belly")
    bay = paint_bay(rng)
    bay.save("asc_bay")
    print(qpreview([(sky, 0, -1040)], 640, 360, "pv_asc_low", 2))
    print(qpreview([(sky, 0, -400), (cloud, 0, 120)], 640, 360, "pv_asc_mid", 2))
    print(qpreview([(sky, 0, -100), (bay, 0, -260), (belly, 0, 100)], 640, 360, "pv_asc_belly", 2))
    print(qpreview([(bay, 0, 0)], 640, 360, "pv_asc_bay", 2))

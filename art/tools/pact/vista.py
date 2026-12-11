"""The city by the lake: the picture the flight comes out of the clouds to,
and the one the Long Song lights. 960 x 620. (#478)"""
import sys
import numpy as np
from scipy import ndimage as nd
from kit import *
from parts import *

W, H = 960, 620
WATER = 505            # where the lake starts
TX = 500               # the great willow's middle
# Houses left of those first drawn: a little air between them (the user's call,
# twice). The dropped ones are still dealt (DEALT, onto a spare canvas), so the
# rest of the picture stays where it was.
DEALT = 0.83
KEEP = 0.66


def wake(x, y):
    """Lights wake from the great tree's foot outward, then up it."""
    return np.clip(0.05 + abs(x - TX) / 620.0 + max(0, (WATER - y)) / 900.0, 0, 1)


def sky(rng):
    C = Canvas(W, H, "060714")
    yy, xx = np.mgrid[0:H, 0:W]
    v = np.clip((yy / 500.0) ** 1.35, 0, 1) * 0.80
    v += np.exp(-(((xx - 590) / 330.0) ** 2 + ((yy - 250) / 190.0) ** 2)) * 0.16
    # long thin clouds, brushed sideways like the game's own skies
    n = fbm(H, W, 16, 190, rng, 5)
    n2 = fbm(H, W, 9, 120, rng, 4)
    slope = fbm(H, W, 90, 260, rng, 2)
    band = np.clip((n - 0.50) * 4.2, 0, 1) * np.clip((yy - 60) / 260.0, 0, 1)
    band2 = np.clip((n2 - 0.54) * 5, 0, 1) * np.clip((yy - 200) / 200.0, 0, 1)
    v += band * 0.11 + band2 * 0.09 + (slope - 0.5) * 0.08
    C.paint(np.ones((H, W), bool), np.clip(v, 0, 1), SKY, 1.0)
    # the river of stars
    riv = np.exp(-((yy - (40 + xx * 0.22 + 20 * np.sin(xx / 90.0))) / 46.0) ** 2) * fbm(H, W, 26, 40, rng, 4)
    m = (riv > 0.36 + bayer(H, W) * 0.22)
    C.rgb[m] = C.rgb[m] * 0.55 + np.array(hexc("48669e")) * 0.34
    # stars, in the light map so they twinkle
    for _ in range(760):
        x, y = rng.integers(W), int(rng.random() ** 1.5 * 430)
        p = rng.random() ** 2.2 * (1 - y / 520.0)
        near = np.exp(-((y - (40 + x * 0.22)) / 60.0) ** 2)
        if rng.random() > 0.55 + 0.45 * near:
            continue
        C.light(x, y, rng.random(), 1.0 if rng.random() < 0.35 else 0.02, halo=0, power=0.22 + 0.6 * p)
    for _ in range(16):
        x, y = rng.integers(W), rng.integers(260)
        C.light(x, y, rng.random(), 1.0 if rng.random() < 0.5 else 0.0, halo=4, power=0.95)
    return C


def far(rng):
    """Giants far off in the haze, with other cities' lamps in them."""
    C = Canvas(W, H)
    for k, (cols, base, amp, n, rr) in enumerate([(ramp("3b2061", "42245f", "4a2766"), 452, 26, 7, 15), (ramp("2a1c4e", "301f55", "3b2560"), 476, 18, 6, 21)]):
        F = Field(W, H)
        tips = []
        xs = np.linspace(20, W - 20, n) + rng.normal(0, 34, n)
        for x in xs:
            if abs(x - TX) < 110 and k == 1:
                continue
            r = rr * rng.uniform(0.6, 1.25)
            top = base - rng.uniform(150, 260) * (0.8 + 0.2 * k)
            pts = [(x + rng.normal(0, 5) * i / 4, base + 30 + (top - base - 30) * i / 5.0) for i in range(6)]
            F.stroke(pts, [r * (1.9 if i == 0 else 1.25 if i == 1 else 1 - 0.07 * i) for i in range(6)])
            for s in (-1, 1, 0.3, -0.4):
                grow(F, rng, pts[-1], -np.pi / 2 + s * rng.uniform(0.5, 0.95), rng.uniform(34, 60), r * 0.55, 2, tips, up=0.05, spread=0.75)
        m = F.mask | below(ridge_line(W, base, amp, 130, rng), H)
        s, _ = mass_shade(m, round_px=9)
        yy = np.mgrid[0:H, 0:W][0]
        C.paint(m, np.clip(s * 0.5 + (yy - base + 160) / 420.0, 0, 1), cols, 0.8)
        strands(C, rng, tips, 260, 14, 52, lambda x, y: 0.55 + 0.4 * rng.random(), hue=lambda x, y: 0.9 if x < 300 else 0.1, col=cols[0], beads=12, halo=2, power=0.55)
        for x in xs:
            for _ in range(5):
                C.light(x + rng.normal(0, rr * 0.4), base - rng.uniform(5, 120), 0.5 + 0.45 * rng.random(), rng.choice([0.0, 0.1, 0.6]), halo=3, power=0.7)
    return C


def tree(rng):
    """The great willow. Returns its canvas and its limb points."""
    C = Canvas(W, H)
    F = Field(W, H)
    tips = []
    # the trunk: a braid of huge roots and stems
    base = WATER - 8
    for i, (dx, r, lean, ztop) in enumerate([(-46, 25, 0.30, 0), (-18, 31, 0.10, 8), (16, 33, -0.06, 10), (48, 26, -0.28, 2), (2, 26, 0.02, 16)]):
        x = TX + dx
        pts = []
        for j in range(13):
            t = j / 12.0
            yv = base + 6 - t * 190
            xv = x + dx * 0.9 * (1 - t) ** 3 + lean * 60 * t - dx * 0.45 * t + np.sin(t * 5 + i * 1.7) * 7
            pts.append((xv, yv))
        rads = [r * (1.75 * (1 - j / 12.0) ** 5 + 0.92 - 0.24 * j / 12.0) for j in range(13)]
        F.stroke(pts, rads, ztop)
        top = pts[-1]
        for s, L, rr in [(-0.95 + i * 0.36, 100, 0.62), (-0.45 + i * 0.28, 84, 0.52)]:
            grow(F, rng, top, -np.pi / 2 + s, L * rng.uniform(0.85, 1.15), r * rr, 4, tips, wig=0.42, up=-0.10, spread=0.72, shrink=0.74, z=ztop - 6)
    # roots into the water and over the bank
    for s in np.linspace(-1, 1, 15):
        p = (TX + s * 62, base - 16 + abs(s) * 6)
        limb(F, rng, p, np.pi / 2 - s * 1.18, rng.uniform(40, 96) * (0.6 + abs(s) * 0.7), rng.uniform(7, 13), 2, 0.5, z=6)
    v = bark(F, rng, (0.55, -0.55, 0.55), streak=0.30)
    yy, xx = np.mgrid[0:H, 0:W]
    v *= 0.80 + 0.30 * np.clip((yy - 250) / 250.0, 0, 1)
    # the moon stands behind its right shoulder: rim light there
    edge = F.mask & ~np.roll(F.mask, 1, 1)[:, :] | F.mask & ~np.roll(F.mask, -1, 1)
    F.mask &= yy < WATER + 2
    C.paint(F.mask, v, BARK, 0.9)
    rim = F.mask & ~nd.shift(F.mask, (0, -1), order=0) & (yy < 440)
    C.rgb[rim] = hexc("8c4a6b")
    rim2 = F.mask & ~nd.shift(F.mask, (1, 0), order=0) & (yy < 400)
    C.rgb[rim2] = hexc("6e3a6b")
    # doors and windows up the trunk, in a spiral of steps
    for i in range(120):
        t = i / 120.0
        a = t * 2 * np.pi * 3.4
        if np.cos(a) < -0.12:
            continue
        x = TX + np.sin(a) * (66 - 26 * t)
        y = base - 12 - t * 172
        xi, yi = int(x), int(y)
        if not (0 <= xi < W and F.mask[yi, xi]):
            continue
        C.rect(x - 2, y + 3, 5, 1, "#5e3038")
        C.rect(x - 2, y + 4, 4, 1, "#0a0816")
        if i % 4 == 0:
            C.rect(x - 2, y - 5, 5, 7, "#160f22")
            C.light(x - 1, y - 4, wake(x, y), 0.0, w=3, h=5, halo=9)
        elif i % 4 == 2 and i % 3 != 0:
            C.light(x, y, wake(x, y), 0.12, halo=4, power=0.8)
    return C, F, tips


MOON_AT = (672, 168)
MOON_R = 108


def curtains(rng, tips, n, width=26.0, clear=True, min_y=0):
    """Picks n hanging places on thin limbs and gathers strands round them,
    leaving gaps; keeps the moon and the trunk in view."""
    thin = [t for t in tips if t[2] < 4.5 and t[1] > min_y]
    cs = []
    for _ in range(4000):
        t = thin[rng.integers(len(thin))]
        if clear and np.hypot(t[0] - MOON_AT[0], t[1] - MOON_AT[1]) < MOON_R * 0.95:
            continue
        if clear and abs(t[0] - TX) < 58:
            continue
        if all(abs(t[0] - c[0]) > width * 1.15 for c in cs):
            cs.append(t)
        if len(cs) >= n:
            break
    return [t for t in thin if any(abs(t[0] - c[0]) < width * 0.5 and abs(t[1] - c[1]) < 60 for c in cs)]


def bridge(C, rng, a, b, sag, when):
    n = int(abs(b[0] - a[0]))
    for i in range(n + 1):
        t = i / max(1, n)
        x = a[0] + (b[0] - a[0]) * t
        y = a[1] + (b[1] - a[1]) * t + sag * 4 * t * (1 - t)
        C.px(x, y, "#5e3038" if i % 3 else "#3e2133")
        C.px(x, y + 1, "#1a1028")
        C.px(x, y - 5, "#3e2133")
        if i % 6 == 0:
            for k in range(1, 5):
                C.px(x, y - k, "#2a1830")
        if i % 17 == 8:
            lantern(C, x, y + 5, when(x, y), 0.0, cord=3, size=1, halo=7)


def thin_out(spots, keep, gap):
    """Drops the most crowded until `keep` (0..1) of them are left; `gap(a, b)`
    is how far apart two stand. The picture reads better with air between."""
    spots = list(spots)
    for _ in range(int(round(len(spots) * (1 - keep)))):
        near = [sum(sorted(gap(a, b) for j, b in enumerate(spots) if j != i)[:2]) for i, a in enumerate(spots)]
        spots.pop(int(np.argmin(near)))
    return spots


def hung_houses(C, rng, tips, n, lo, hi, size, when):
    """Pod houses on long cords under the great limbs."""
    thick = [t for t in tips if 2.0 < t[2] < 9 and lo < t[1] < hi and abs(t[0] - TX) > 62 and np.hypot(t[0] - MOON_AT[0], t[1] - MOON_AT[1]) > MOON_R]
    used = []
    for _ in range(3000):
        if len(used) >= n or not thick:
            break
        t = thick[rng.integers(len(thick))]
        L = rng.uniform(16, 62)
        x, y = t[0], t[1] + L
        r = rng.uniform(*size)
        if y > WATER - 95 or any(abs(x - u[0]) < (r + u[2]) * 1.5 and abs(y - u[1]) < (r + u[2]) * 2.2 for u in used):
            continue
        used.append((x, y, r, L, t[1]))
    gap = lambda a, b: np.hypot(a[0] - b[0], a[1] - b[1])
    left = thin_out(used, KEEP, gap)
    real, spare = C, Canvas(W, H)
    for x, y, r, L, ty in thin_out(used, DEALT, gap):
        C = real if (x, y, r, L, ty) in left else spare
        for i in range(int(L)):
            C.px(x, ty + i, "#3e2133")
        pod(C, rng, x, y + r, r, r * rng.uniform(1.0, 1.35), when(x, y), rng.choice([0, 0, 0, 0.12, 0.45, 0.8]), halo=12)
        # its little landing, and a lamp under it
        C.rect(x - r * 0.9, y + r * 2.2, r * 1.8, 1, "#5e3038")
        lantern(C, x - 0.5, y + r * 2.2 + 5, when(x, y), 0.0, cord=4, size=1, halo=6)


def city(rng, F, gtips):
    """Terraces and gourd houses round the willow's foot, and two lesser
    trees beside it with more of the city up them."""
    C = Canvas(W, H)
    yy, xx = np.mgrid[0:H, 0:W]
    # lesser trees
    G = Field(W, H)
    tips = []
    for x, r, top in [(232, 17, 318), (318, 11, 372), (742, 19, 300), (668, 11, 382), (842, 13, 356), (140, 12, 372)]:
        pts = [(x + np.sin(j * 0.9 + x) * 5, WATER + 4 + (top - WATER) * j / 8.0) for j in range(9)]
        G.stroke(pts, [r * (1.9 if j == 0 else 1.35 if j == 1 else 1.05 - 0.05 * j) for j in range(9)])
        for s in (-0.9, -0.3, 0.35, 0.95):
            grow(G, rng, pts[-1], -np.pi / 2 + s, rng.uniform(34, 52) * r / 15, r * 0.6, 2 if x > TX else 3, tips, up=-0.08, spread=0.7)
    v = bark(G, rng, (0.5, -0.5, 0.6), streak=0.26)
    G.mask &= yy < WATER + 2
    C.paint(G.mask, v * 0.9, BARK, 0.9)
    rim = G.mask & ~nd.shift(G.mask, (0, -1), order=0) & (yy < 470)
    C.rgb[rim] = hexc("58305f")
    strands(C, rng, curtains(rng, tips, 12, 24), 170, 22, 78, wake, hue=lambda x, y: 0.72 if x < TX else 0.55, col="#1f1638", col2="#33214c", beads=9, halo=3, ground=lambda x: WATER - 14, power=0.8)
    real, spare = C, Canvas(W, H)
    # ring platforms with rails and pods up the lesser trees
    for x, r, top in [(232, 17, 318), (742, 19, 300), (842, 13, 356), (140, 12, 372)]:
        for lv, y in enumerate(np.arange(WATER - 46, top + 8, -34)):
            C = spare if lv == {232: 2, 742: 3, 842: 1, 140: 2}[x] else real
            w = r * rng.uniform(1.9, 2.7)
            C.rect(x - w, y, w * 2, 2, "#5e3038")
            C.rect(x - w, y + 2, w * 2, 2, "#1a1028")
            for k in range(int(w * 2 / 4)):
                C.rect(x - w + k * 4, y - 3, 1, 3, "#3e2133")
            C.rect(x - w, y - 4, w * 2, 1, "#4b2936")
            for s in (-1, 1):
                if rng.random() < 0.8:
                    pod(C, rng, x + s * w * 0.95, y - 5 - 5, rng.uniform(5, 7.5), rng.uniform(6, 8), wake(x, y), rng.choice([0, 0, 0.15, 0.5]), halo=9)
                lantern(C, x + s * (w + 2) - 1, y + 7, wake(x, y), 0.0, cord=5, size=1, halo=7)
            C.light(x - 1, y - 12, wake(x, y), 0.0, w=3, h=5, halo=8)
    C = real
    # balconies round the great trunk, hung houses, bridges between the trees
    for y, w in [(WATER - 104, 74), (WATER - 138, 66), (WATER - 172, 60)]:
        C.rect(TX - w, y, w * 2, 2, "#86483f")
        C.rect(TX - w, y + 2, w * 2, 3, "#1a1028")
        for k in range(int(w * 2 / 5)):
            C.rect(TX - w + k * 5, y - 4, 1, 4, "#3e2133")
        C.rect(TX - w, y - 5, w * 2, 1, "#5e3038")
        for k in range(5):
            xk = TX - w * 0.86 + k * w * 0.43
            if abs(xk - TX) > 8:
                pod(C if (k, y) not in ((3, WATER - 104), (0, WATER - 138), (4, WATER - 172)) else spare, rng, xk, y - 7, rng.uniform(5, 8), rng.uniform(6, 9), wake(xk, y), rng.choice([0, 0, 0.15, 0.45]), halo=10)
        for s in (-1, -0.5, 0.5, 1):
            lantern(C, TX + s * w, y + 10, wake(TX, y), 0.0, cord=6, size=2, halo=9)
        C.rect(TX - 4, y - 12, 8, 12, "#160f22")
        C.light(TX - 3, y - 11, wake(TX, y), 0.0, w=6, h=10, halo=12)
    hung_houses(C, rng, gtips, 30, 190, 400, (6, 11), wake)
    bridge(C, rng, (266, WATER - 114), (TX - 66, WATER - 138), 14, wake)
    bridge(C, rng, (704, WATER - 148), (TX + 66, WATER - 138), 13, wake)
    bridge(C, rng, (266, WATER - 46), (TX - 74, WATER - 104), 12, wake)
    bridge(C, rng, (778, WATER - 80), (818, WATER - 80), 4, wake)
    bridge(C, rng, (168, WATER - 80), (198, WATER - 80), 4, wake)
    # the mound: terraces of packed earth and root
    line = WATER - 10 - 66 * np.exp(-((np.arange(W) - TX) / 165.0) ** 2) - 14 * np.exp(-((np.arange(W) - 745) / 80.0) ** 2) - 12 * np.exp(-((np.arange(W) - 232) / 90.0) ** 2)
    line += ridge_line(W, 0, 3, 24, rng)
    line = np.round(line / 5) * 5
    m = below(line, H) & (yy < WATER + 3)
    tex = fbm(H, W, 5, 26, rng, 4)
    s, _ = mass_shade(m, (0.3, -0.8, 0.5), 10, tex, 5)
    C.paint(m, s * 0.62 + (tex - 0.5) * 0.3, STONE, 0.9)
    top = m & ~np.roll(m, 1, 0)
    C.rgb[top] = hexc("5c3a68")
    # houses, back rows first
    spots = []
    for row, (dy, size, n) in enumerate([(-4, 5.5, 34), (10, 7.0, 34), (28, 9.0, 30), (50, 11.5, 22)]):
        for _ in range(n):
            x = TX + rng.normal(0, 190) if rng.random() < 0.7 else rng.uniform(90, 880)
            if 50 < x < W - 50:
                spots.append((row, x, dy, size * rng.uniform(0.7, 1.35)))
    gap = lambda a, b: abs(a[1] - b[1]) / (a[3] + b[3]) + abs(a[0] - b[0]) * 0.8
    left = thin_out(spots, KEEP, gap)
    spots = thin_out(spots, DEALT, gap)
    spots.sort(key=lambda q: (q[0], rng.random()))
    for row, x, dy, size in spots:
        C = real if (row, x, dy, size) in left else spare
        g = line[int(x)] + 1 + max(0, dy) * 0.9
        if g > WATER - 1:
            g = WATER - 1
        tall = rng.random() < 0.28
        y = g - size * (1.0 if not tall else 1.9)
        if tall:   # on stilts
            for sx in (-0.5, 0.5):
                C.line((x + sx * size, y + size * 0.6), (x + sx * size * 1.3, g), "#1a1028")
        pod(C, rng, x, y, size, size * rng.uniform(0.95, 1.25), wake(x, y), rng.choice([0, 0, 0, 0.1, 0.22, 0.5]), halo=10)
    C = real
    # string lights between things
    for _ in range(21):
        x0 = rng.uniform(170, 780)
        x1 = x0 + rng.uniform(36, 90)
        y0 = line[int(x0)] - rng.uniform(16, 56)
        y1 = line[int(min(W - 1, x1))] - rng.uniform(16, 56)
        sag = rng.uniform(7, 16)
        n = int(x1 - x0)
        for i in range(n):
            t = i / n
            y = y0 + (y1 - y0) * t + sag * 4 * t * (1 - t)
            C.px(x0 + i, y, "#1a1028")
            if i % 7 == 3:
                C.light(x0 + i, y + 1, wake(x0, y), rng.choice([0.0, 0.0, 0.2, 0.6]), halo=4, power=0.9)
    # jetties with lamps over the water
    for x in (300, 392, 610, 700):
        w = rng.uniform(18, 30)
        C.rect(x - w / 2, WATER + 2, w, 2, "#5e3038")
        C.rect(x - w / 2, WATER + 4, w, 1, "#0a0816")
        for k in range(0, int(w), 6):
            C.rect(x - w / 2 + k, WATER + 4, 1, 6, "#160f22")
        C.rect(x + w / 2 - 2, WATER - 8, 1, 10, "#3e2133")
        C.light(x + w / 2 - 2, WATER - 10, wake(x, WATER), 0.0, w=2, h=2, halo=9)
    return C, tips


def frame(rng):
    """Dark roots and leaves close to the eye, left and right."""
    C = Canvas(W, H)
    F = Field(W, H)
    tips = []
    for side in (0, 1):
        x = 34 if side == 0 else W - 30
        s = 1 if side == 0 else -1
        pts = [(x - s * 40 + s * 46 * np.sin(j / 9.0 * 2.2), H + 20 - j * 74) for j in range(10)]
        F.stroke(pts, [46 - j * 2.6 for j in range(10)])
        for j in (4, 5, 6, 7, 8):
            grow(F, rng, pts[j], -np.pi / 2 + s * rng.uniform(0.7, 1.4), rng.uniform(70, 120), 13, 2, tips, up=-0.12, wig=0.5, spread=0.8)
    yy, xx = np.mgrid[0:H, 0:W]
    bank = H - 8 - 34 * np.exp(-(np.arange(W) / 190.0) ** 2) - 40 * np.exp(-((W - np.arange(W)) / 210.0) ** 2) + ridge_line(W, 0, 5, 30, rng)
    m = F.mask | below(bank, H)
    v = bark(F, rng, (0.5, -0.4, 0.5), streak=0.3)
    C.paint(m, v * 0.75, NEAR, 0.9)
    # nothing shows past the trunks at the picture's sides
    for y in range(H):
        r = np.nonzero(m[y, :130])[0]
        if r.size:
            C.rgb[y, :r[0]], C.a[y, :r[0]] = hexc("03040c"), 1
        r = np.nonzero(m[y, W - 130:])[0]
        if r.size:
            C.rgb[y, W - 130 + r[-1]:], C.a[y, W - 130 + r[-1]:] = hexc("03040c"), 1
    edge = m & (~nd.shift(m, (0, -1), order=0) | ~nd.shift(m, (0, 1), order=0)) & F.mask
    inner = np.where(xx < W / 2, ~nd.shift(m, (0, -1), order=0), ~nd.shift(m, (0, 1), order=0))
    C.rgb[m & inner & (yy < H - 40)] = hexc("2d1b4b")
    # reeds
    for _ in range(300):
        x = rng.uniform(0, 210) if rng.random() < 0.5 else W - rng.uniform(0, 230)
        y = bank[int(min(W - 1, x))] + 4
        L = rng.uniform(8, 30)
        lean = rng.normal(0, 5)
        for i in range(int(L)):
            t = i / L
            C.px(x + lean * t * t, y - i, NEAR[2] if rng.random() < 0.8 else NEAR[4])
        if rng.random() < 0.25:
            C.light(x + lean, y - L, 0.2 + 0.5 * rng.random(), 1.0, halo=4, power=0.8)
    strands(C, rng, tips, 120, 30, 110, lambda x, y: 0.1 + 0.3 * rng.random(), hue=lambda x, y: 1.0, col="#060714", beads=14, halo=4, power=0.7)
    return C


def build(only=None):
    rng = np.random.default_rng(4781)
    s = sky(rng)
    moon = disc_moon(MOON_R, np.random.default_rng(7))
    f = far(np.random.default_rng(12))
    t, F, tips = tree(np.random.default_rng(31))
    back = Canvas(W, H)
    r2 = np.random.default_rng(55)
    hue = lambda x, y: 0.95 if (x - TX) < -120 else (0.5 if x > TX + 150 else 0.78)
    strands(back, r2, curtains(r2, tips, 15, 20), 260, 40, 170, wake, hue=hue, col="#1a1335", col2="#2d1f4c", beads=9, halo=3, ground=lambda x: WATER - 20, power=0.75)
    c, ctips = city(np.random.default_rng(90), F, tips)
    front = Canvas(W, H)
    r3 = np.random.default_rng(77)
    strands(front, r3, curtains(r3, tips, 11, 18, min_y=120), 170, 50, 170, wake, hue=lambda x, y: 0.0 if (int(x) // 40) % 3 else 0.62, col="#33214c", col2="#58305f", beads=7, halo=4, ground=lambda x: WATER - 34, power=1.0)
    fr = frame(np.random.default_rng(5))
    return {"sky": s, "moon": moon, "far": f, "back": back, "tree": t, "city": c, "front": front, "frame": fr}


if __name__ == "__main__":
    L = build()
    for k, c in L.items():
        c.save("vista_" + k)
    order = [(L["sky"], 0, 0), (L["moon"], MOON_AT[0] - MOON_R - 2, MOON_AT[1] - MOON_R - 2), (L["far"], 0, 0), (L["back"], 0, 0), (L["tree"], 0, 0), (L["city"], 0, 0), (L["front"], 0, 0), (L["frame"], 0, 0)]
    # the lake, roughly as the shader will show it
    k = Canvas(W, H)
    k.rect(0, WATER + 3, W, H, "#141030")
    order.insert(7, (k, 0, 0))
    preview(order, W, H, sys.argv[1], 1 if len(sys.argv) < 3 else int(sys.argv[2]))
    preview([(c, x - 170, y - 180) for c, x, y in order], 640, 360, sys.argv[1].replace(".png", "_shot.png"), 2)

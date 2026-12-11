"""The pictures after the song. (#478)
  deep      640 x 1500   roots, rock, the mine's dark, the cavern (the chains: pact/scene_song.gd)
  deep_eye  5 x 260x150  the great eye, open to shut (rows)
  globe     512 x 256    the planet, unwrapped (seamless in x), with its cities
  halcyon   the company's beacon, a small satellite
  pod       the next digger's dome pod
  home_*    the village, months later: a house of the old dome's glass"""
import sys
import numpy as np
from scipy import ndimage as nd
from kit import *
from parts import *
from walk import house, fold

ROCK = [ramp("17162d", "231a42", "33214c", "4a2a57", "6a3a62"), ramp("100e24", "1a1435", "291b45", "3b2454", "55305f"),
        ramp("0b0a1e", "130f2a", "1d1538", "2c1c46", "452650"), ramp("070714", "0d0b20", "150f2c", "24143a", "3d1c3f")]


def deep():
    W, H = 640, 1500
    rng = np.random.default_rng(404)
    C = Canvas(W, H)
    yy, xx = np.mgrid[0:H, 0:W]
    tex = fbm(H, W, 12, 34, rng, 5)
    crack = np.abs(fbm(H, W, 60, 70, rng, 4) - 0.5)
    bound = [0, 330, 700, 1030, H]
    wob = (fbm(H, W, 120, 120, rng, 3) - 0.5) * 90
    k = np.zeros((H, W), int)
    for i in (1, 2, 3):
        k[(yy + wob) > bound[i]] = i
    for i in range(4):
        m = k == i
        v = 0.42 + (tex - 0.5) * 1.15
        v[crack < 0.012] -= 0.22
        C.paint(m, np.clip(v, 0, 1), ROCK[i], 0.9)
    for i in (1, 2, 3):
        e = (k == i) & (nd.shift(k, (1, 0), order=0, mode="nearest") == i - 1)
        C.rgb[e] = hexc("6e3a6b")
    # a cut of old diggings: a shaft and galleries a miner left, one lamp on
    def room(x, y, w, h):
        C.rect(x, y, w, h, "#05060f")
        C.rect(x, y, w, 2, "#0b0a1e")
        C.rect(x, y + h, w, 1, "#6e3a6b")
    sx = 438
    for y in range(0, 620, 20):
        room(sx + 3 * np.sin(y / 60.0), y, 20, 20)
    for y, x0, x1 in ((150, 300, 440), (290, 455, 580), (430, 330, 440), (600, 440, 560)):
        room(x0, y, x1 - x0, 20)
        for x in range(x0 + 10, x1 - 8, 34):
            C.rect(x, y, 2, 20, "#5e3038")
            C.rect(x - 3, y, 8, 2, "#86483f")
    # ores left where they are
    for _ in range(120):
        x, y = rng.integers(20, W - 20), rng.integers(80, 1020)
        if C.rgb[y, x].sum() < 60:
            continue
        hue = [0.0, 0.5, 1.0][min(2, int(y / 345))]
        for _ in range(5):
            a, b = x + rng.integers(-5, 6), y + rng.integers(-4, 5)
            C.rect(a, b, 2, 2, ["#b45a40", "#bd647d", "#48669e"][int(hue * 2)])
        C.light(x, y, y / H, hue, halo=5, power=0.55)
    # bones of something very old
    for i in range(9):
        a0 = np.array([110 + i * 13.0, 560.0])
        for j in range(40):
            t = j / 40
            C.rect(a0[0] + 10 * np.sin(t * 2.4), a0[1] + t * (38 + 14 * np.sin(i / 8 * np.pi)), 2, 1, "#8c5a72" if t < 0.7 else "#5c3a68")
    C.rect(102, 556, 126, 4, "#8c5a72")
    C.rect(102, 559, 126, 1, "#5c3a68")
    # the great willow's roots, all the way to the cavern: the song's road
    F = Field(W, H)
    for x, r, L in ((170, 15, 420), (250, 22, 620), (320, 30, 1235), (392, 18, 560), (90, 10, 300), (520, 12, 380)):
        p = np.array([x, -12.0])
        ang = np.pi / 2
        pts, rads = [p.copy()], [r]
        n = int(L / 8)
        for i in range(n):
            ang = np.pi / 2 + 0.55 * np.sin(i * 0.10 + x) * (1 if x != 320 else 0.6)
            p = p + 8 * np.array([np.cos(ang), np.sin(ang)])
            pts.append(p.copy())
            rads.append(max(1.2, r * (1 - (i + 1) / n) ** 0.8))
            if i % 9 == 5 and rads[-1] > 2:
                s = rng.choice([-1, 1])
                limb(F, rng, p, np.pi / 2 - s * 0.9, rng.uniform(50, 120), rads[-1] * 0.55, 0.9, 0.5, z=-3)
        F.stroke(pts, rads)
        for i, q in enumerate(pts):
            if rads[i] > 0 and q[1] > 0:
                C.light(0, 0, 0, 0, halo=0, power=0)
                F.r[0, 0] = 1
        for i in range(0, len(pts) - 1):
            for t in (0.0, 0.5):
                q = pts[i] * (1 - t) + pts[i + 1] * t
                if q[1] > 2:
                    off = np.sin((i + t) * 0.22 + x) * rads[i] * 0.4
                    C_l.append((q[0] + off, q[1], rads[i]))
    v = bark(F, rng, (-0.4, -0.5, 0.6), streak=0.34)
    C.paint(F.mask, v * 0.9, BARK, 0.9)
    for x, y, r in C_l:
        C.light(x, y, y / H, 0.08, halo=int(5 + r * 0.45), power=0.9)
    # the cavern and the thing in it
    cav = ((xx - 320) / 285.0) ** 2 + ((yy - 1290) / 176.0) ** 2 + (tex - 0.5) * 0.45 < 1
    d = nd.distance_transform_edt(cav)
    C.paint(cav, np.clip(d / 170.0, 0, 1), ramp("130f2a", "0d0b20", "090818", "05060f"), 1.0)
    C.rgb[cav & (d < 2)] = hexc("6e3a6b")
    F2 = Field(W, H)
    F2.blob(320, 1332, 172, 96, 0)
    for i in range(12):
        s = -1 if i < 6 else 1
        j = i % 6
        x0 = 320 + s * (60 + j * 20)
        pts = [(x0 + s * t * (40 + j * 26) + 12 * np.sin(t * 5 + i), 1360 - j * 12 - np.sin(t * 2.6) * (80 - j * 12) + t * 60) for t in np.linspace(0, 1, 16)]
        F2.stroke(pts, [15 - 13 * t for t in np.linspace(0, 1, 16)], z=20 - j)
    s = F2.shade((-0.2, -0.7, 0.6), 1.6)
    n = fbm(H, W, 9, 14, rng, 4)
    C.paint(F2.mask & cav, np.clip(s * 0.62 + (n - 0.5) * 0.35, 0, 1), ramp("0a0816", "15102a", "241640", "3b2061", "58254b", "8c3f67"), 0.95)
    return C


C_l = []


def eye():
    """Five frames, wide open to shut, stacked."""
    w, h = 260, 150
    rng = np.random.default_rng(8)
    C = Canvas(w, h * 6)
    yy, xx = np.mgrid[0:h, 0:w]
    tex = fbm(h, w, 8, 14, rng, 4)
    veins = np.abs(fbm(h, w, 16, 22, rng, 4) - 0.5)
    for f in range(6):
        o = [1.0, 0.80, 0.56, 0.32, 0.12, 0.0][f]
        nx, ny = (xx - 130) / 112.0, (yy - 78) / 60.0
        lid_t = -np.sqrt(np.clip(1 - nx ** 2, 0, 1)) * (o * 1.0) + 0.16 * (1 - o)
        lid_b = np.sqrt(np.clip(1 - nx ** 2, 0, 1)) * (0.25 + 0.6 * o) * (1 if o > 0 else 0.6)
        whole = nx ** 2 + ny ** 2 < 1.06
        opening = (np.abs(nx) < 1) & (ny > lid_t) & (ny < lid_b) if o > 0 else np.zeros_like(whole)
        P = Canvas(w, h)
        v = 0.55 - ny * 0.4 - np.abs(nx) * 0.2 + (tex - 0.5) * 0.5
        fold_ = np.sin((ny - lid_t) * 13)
        v += fold_ * 0.08
        P.paint(whole, np.clip(v, 0, 1), ramp("0a0816", "15102a", "241640", "3b2061", "58254b", "8c3f67"), 0.9)
        P.flat(whole & ~nd.binary_erosion(whole, iterations=2), "#05060f")
        r = np.hypot(nx * 1.12, ny * 0.62)
        b = np.clip(1.0 - r * 0.75 + (tex - 0.5) * 0.18, 0, 1)
        P.paint(opening, b, ramp("3d1c3f", "8c3f67", "bd647d", "e2929d", "f7dce2"), 0.9)
        P.flat(opening & (veins < 0.018) & (r > 0.42), "#a8324a")
        ir = np.hypot(nx * 112, (ny * 60 + 2))
        ang = np.arctan2(ny * 60, nx * 112)
        iris = opening & (ir < 44)
        iv = np.clip(0.9 - ir / 60 + 0.22 * np.sin(ang * 23 + tex * 8), 0, 1)
        P.paint(iris, iv, ramp("3e1020", "8c2a30", "d0562e", "f09a3e", "ffdda6"), 0.9)
        P.flat(opening & (ir >= 43) & (ir < 46), "#3e1020")
        pup = opening & ((nx * 112 / (9 + 3 * f)) ** 2 + ((ny * 60 + 2) / 33) ** 2 < 1)
        P.flat(pup, "#05060f")
        P.flat(opening & (np.hypot(nx * 112 + 16, ny * 60 + 18) < 6), "#fff4e0")
        edge = whole & ~opening & nd.binary_dilation(opening, iterations=2)
        P.flat(edge, "#c97a72")
        if o == 0:
            ln = np.abs(ny - 0.18 - 0.30 * (1 - nx ** 2)) < 0.035
            P.flat(ln & (np.abs(nx) < 0.97), "#05060f")
            ln2 = np.abs(ny - 0.18 - 0.30 * (1 - nx ** 2) + 0.06) < 0.018
            P.flat(ln2 & (np.abs(nx) < 0.95), "#c97a72")
        C.over(P, 0, h * f)
    return C


def globe():
    W, H = 512, 256
    rng = np.random.default_rng(2024)
    C = Canvas(W, H)
    yy, xx = np.mgrid[0:H, 0:W]
    n = fbm(H, W, 46, 84, rng, 6, wrap=True)
    n2 = fbm(H, W, 14, 26, rng, 4, wrap=True)
    sea0 = n < 0.5
    # the caps: one clean edge each, open sea all round them, so no land sticks
    # out of the ice
    lon = np.arange(W) / W * 2 * np.pi
    edge = 106 + 3.0 * np.sin(lon * 3 + 0.6) + 2.0 * np.sin(lon * 7 + 2.1) + 1.2 * np.sin(lon * 13 + 4.0)
    lat = np.abs(yy - 128)
    ice = lat > edge
    sea = sea0 | (lat > edge - 15 + (n2 - 0.5) * 10)
    C.paint(sea, np.clip(0.2 + (np.minimum(n, 0.5) - 0.3) * 2.0 + (n2 - 0.5) * 0.3, 0, 1), ramp("1e244f", "2b3266", "3b3f7c", "48669e"), 0.9)
    C.paint(~sea, np.clip((n - 0.5) * 3.2 + (n2 - 0.5) * 0.9 + 0.3, 0, 1), ramp("3b2061", "58254b", "8c3f67", "b45a60", "e2929d", "f7c9b0"), 0.9)
    C.rgb[~sea & (nd.binary_dilation(sea))] = hexc("e8914d")
    C.paint(ice, np.clip(0.6 + (n2 - 0.5), 0, 1), ramp("8c5a9a", "bfb0dc", "eef0ff"), 0.9)
    # cities: clusters, joined by threads of road
    cities = []
    t = 0
    while len(cities) < 150 and t < 9000:
        t += 1
        x, y = rng.integers(0, W), rng.integers(30, H - 30)
        if not sea0[y, x]:
            cities.append((x, y))
    cities = [(x, y) for x, y in cities if not sea[y, x]]
    c0 = (256, 120)
    def wh(x, y):
        dx = min(abs(x - c0[0]), W - abs(x - c0[0]))
        return np.clip(np.hypot(dx, y - c0[1]) / 270.0, 0, 1)
    for x, y in cities:
        for _ in range(int(rng.integers(3, 16))):
            a, b = int(x + rng.normal(0, 4)) % W, int(y + rng.normal(0, 3))
            C.light(a, b, wh(a, b), rng.choice([0.0, 0.0, 0.0, 0.14, 0.5, 0.95]), halo=2, power=rng.uniform(0.5, 1.0))
        C.light(x, y, wh(x, y), 0.0, w=2, h=2, halo=5, power=1.0)
        o = sorted(cities, key=lambda q: abs(q[0] - x) + abs(q[1] - y))[1:3]
        for q in o:
            L = int(np.hypot(q[0] - x, q[1] - y))
            if 4 < L < 46:
                for i in range(0, L, 2):
                    a, b = x + (q[0] - x) * i / L, y + (q[1] - y) * i / L
                    C.light(a, b, wh(a, b), 0.05, halo=0, power=0.45)
    # the first city, the biggest light of all
    for _ in range(70):
        a, b = c0[0] + rng.normal(0, 6), c0[1] + rng.normal(0, 4)
        C.light(a, b, 0.0, rng.choice([0, 0, 0.1, 0.5]), halo=3, power=1.0)
    return C


def halcyon():
    """The company's beacon: a drum, two solar wings, a dish, a red lamp."""
    C = Canvas(96, 48)
    for s in (0, 1):
        x = 4 if s == 0 else 60
        C.rect(x, 16, 32, 14, "#0f1124")
        for i in range(4):
            for j in range(2):
                C.rect(x + 1 + i * 8, 17 + j * 7, 7, 5, "#1e244f")
                C.rect(x + 1 + i * 8, 17 + j * 7, 7, 1, "#48669e")
                C.px(x + 2 + i * 8, 18 + j * 7, "#bfd7e7")
    C.rect(36, 22, 24, 2, "#6b6f86")
    C.rect(40, 12, 16, 24, "#8a8fa6")
    C.rect(40, 12, 4, 24, "#c9cede")
    C.rect(52, 12, 4, 24, "#4a4d66")
    C.rect(40, 20, 16, 4, "#b45a40")
    C.rect(40, 20, 16, 1, "#e8914d")
    C.rect(42, 9, 12, 3, "#4a4d66")
    for j in range(5):
        C.rect(44 - j, 8 - j, 8 + 2 * j, 1, "#c9cede" if j > 2 else "#8a8fa6")
    C.rect(47, 1, 2, 3, "#6b6f86")
    C.rect(45, 36, 6, 4, "#4a4d66")
    C.rect(46, 40, 4, 5, "#6b6f86")
    C.light(47, 45, 0, 0.35, w=2, h=2, halo=7, power=1.0)
    return C


def pod_ship():
    """The dome pod the next digger rides down, nose to the right-down."""
    C = Canvas(40, 40)
    yy, xx = np.mgrid[0:40, 0:40]
    q = np.hypot(xx - 20, yy - 20)
    C.paint((q < 11) & (yy < 22), np.clip(0.9 - (xx - 12) / 22.0, 0, 1), ramp("1e244f", "48669e", "bfd7e7", "f4fbff"))
    C.rect(8, 22, 24, 6, "#8a8fa6")
    C.rect(8, 22, 24, 1, "#e6e9f2")
    C.rect(8, 26, 24, 2, "#4a4d66")
    C.rect(11, 28, 18, 3, "#b45a40")
    C.rect(14, 31, 4, 3, "#4a4d66")
    C.rect(22, 31, 4, 3, "#4a4d66")
    C.light(18, 18, 0, 0.0, w=4, h=4, halo=8, power=0.8)
    return C


DAWN = ramp("2b3266", "3b3f7c", "58488c", "7c5596", "a8649a", "cf7c98", "eb9c92", "f7be98", "ffdda6", "ffeec6")
GROUND_Y = 284


def home():
    rng = np.random.default_rng(1999)
    W, H = 900, 360
    yy, xx = np.mgrid[0:H, 0:W]
    S = Canvas(W, H)
    n = fbm(H, W, 11, 170, rng, 5)
    v = (yy / 290.0) ** 1.15 * 0.92 + np.clip((n - 0.52) * 4, 0, 1) * 0.13 * np.clip(yy / 120.0, 0.3, 1)
    S.paint(np.ones((H, W), bool), np.clip(v, 0, 1), DAWN, 1.0)
    q = np.hypot(xx - 640, yy - 262)
    for r, c in ((46, "#fff4e0"),):
        S.flat(q < r, c)
    for _ in range(70):
        S.light(rng.integers(W), int(rng.random() ** 1.6 * 120), rng.random(), 1.0 if rng.random() < 0.5 else 0.0, halo=0 if rng.random() < 0.85 else 3, power=0.7)
    # far hills with giants on them, lamps still burning
    A = Canvas(W, H)
    for k, (cols, base, r0) in enumerate([(ramp("a8649a", "bd7299", "d4879a"), 248, 9), (ramp("6a4585", "7d4f8c", "97608f"), 264, 15)]):
        F = Field(W, H)
        tips = []
        for x in np.arange(30 + 60 * k, W, 150 - 10 * k) + rng.normal(0, 26, len(np.arange(30 + 60 * k, W, 150 - 10 * k))):
            if k == 1 and 330 < x < 560:
                continue
            r = r0 * rng.uniform(0.7, 1.2)
            top = base - r * rng.uniform(7, 9)
            F.stroke([(x, base + 20), (x + 3, (top + base) / 2), (x, top)], [r * 1.4, r, r * 0.8])
            for s in (-1.1, -0.4, 0.4, 1.1):
                grow(F, rng, (x, top), -np.pi / 2 + s, r * 3.2, r * 0.55, 2, tips, up=-0.1, spread=0.7)
        m = F.mask | below(ridge_line(W, base + 8, 10, 160, rng), H)
        s, _ = mass_shade(m, (0.6, -0.5, 0.5), 8)
        A.paint(m, np.clip(s * 0.8 + 0.1, 0, 1), cols, 0.9)
        strands(A, rng, tips, 170, 8, 34, lambda x, y: rng.random(), hue=lambda x, y: rng.choice([0, 0.1, 0.5]), col="#7d4f8c" if k else "#b06c98", beads=9, halo=3, power=0.7)
    # the ground, grown over: grass, flowers, the roots of a young willow
    G = Canvas(W, H)
    line = ridge_line(W, GROUND_Y, 3, 90, rng)
    line[380:560] = GROUND_Y
    m = below(line, H)
    t = fbm(H, W, 10, 30, rng, 4)
    G.paint(m, np.clip(0.75 - (yy - line[None, :]) / 50.0 + (t - 0.5) * 0.7, 0, 1), ramp("120c24", "1f1536", "30204a", "4a2a57", "6a3a62"), 0.9)
    GR = ["#274a3f", "#35634a", "#4f8254", "#7aa85e", "#b4cc74"]
    def grass(C, x, y, L, lean, tone):
        for i in range(int(L)):
            u = i / L
            C.px(x + lean * u * u, y - i, GR[min(4, int(tone + u * 2.2))])
    # a young willow growing beside and over the dome
    F = Field(W, H)
    tips = []
    pts = [(560 + 10 * np.sin(j * 0.6), GROUND_Y + 6 - j * 18) for j in range(9)]
    F.stroke(pts, [17, 13, 11, 10, 9, 8.4, 7.6, 7, 6])
    for s in (-1.5, -1.0, -0.4, 0.25, 0.9, 1.5):
        grow(F, rng, pts[-1], -np.pi / 2 + s, 46, 5.4, 2, tips, up=-0.05, spread=0.6)
    for s in (-1, 1):
        F.stroke([(560, GROUND_Y - 2), (560 + s * 24, GROUND_Y + 3), (560 + s * 50, GROUND_Y + 10)], [10, 6, 2])
    vv = bark(F, rng, (0.6, -0.5, 0.5), streak=0.3)
    G.paint(F.mask, np.clip(vv, 0, 1), ramp("1d1434", "33214c", "553058", "83475f", "b96e64", "f0ab80"), 0.9)
    # the dome itself: glass gone green, cracked, a tree's shadow in it
    cx, r = 450, 60
    nx, ny = (xx - cx) / r, (yy - GROUND_Y + 2) / r
    q = nx ** 2 + ny ** 2
    glass = (q < 1) & (ny <= 0)
    g = np.clip(0.35 + nx * 0.25 - ny * 0.25 + (fbm(H, W, 20, 30, rng, 3) - 0.5) * 0.4, 0, 1)
    G.paint(glass, g, ramp("2b3a5c", "3a5570", "557a82", "86a892", "c8d6a4", "f4ecc0"), 0.9)
    ring = (q < 1) & (q > 0.925) & (ny <= 0)
    G.paint(ring, np.clip(0.5 + nx * 0.5, 0, 1), ramp("4a3a58", "7a5568", "b4786a", "f0b07e"))
    for a in (-0.62, -0.22, 0.22, 0.62):          # ribs
        for j in range(62):
            y = -j / 61.0
            x = a * np.sqrt(max(0, 1 - y * y))
            G.rect(cx + x * r - 1, GROUND_Y - 2 + y * r, 2, 1, "#7a5568" if a < 0.2 else "#b4786a")
    G.rect(cx - r - 6, GROUND_Y - 6, r * 2 + 12, 8, "#5a4460")
    G.rect(cx - r - 6, GROUND_Y - 6, r * 2 + 12, 2, "#b4786a")
    for x in range(cx - r, cx + r, 15):
        G.rect(x, GROUND_Y - 3, 8, 3, "#33244a")
    for a, b in (((34, -42), (22, -30)), ((22, -30), (28, -20)), ((22, -30), (12, -27))):
        G.line((cx + a[0], GROUND_Y + a[1]), (cx + b[0], GROUND_Y + b[1]), "#c8d6a4")
    G.light(cx - 14, GROUND_Y - 15, 0.1, 0.0, w=9, h=9, halo=34, power=0.8)
    G.li[GROUND_Y - 15:GROUND_Y - 6, cx - 10] = 0.45
    # no laser any more: a chimney, a shingled cap and a porch, as their own houses have
    for j in range(17):
        G.rect(cx + 22, GROUND_Y - 76 + j, 8, 1, ["#5e3038", "#86483f", "#86483f", "#5e3038"][j % 4])
        G.rect(cx + 27, GROUND_Y - 76 + j, 3, 1, "#b96e64")
    G.rect(cx + 20, GROUND_Y - 78, 12, 3, "#4a2a3a")
    for j in range(11):
        w = 9 + j * 3.1
        for x in range(int(-w), int(w)):
            edge = (x + (j // 3) * 3) % 6 == 0 or j % 3 == 2
            c = "#3d2030" if edge else ["#5e3038", "#86483f", "#b45a40", "#e8914d"][min(3, max(0, int((x / w + 1) * 1.9)))]
            G.px(cx - 2 + x, GROUND_Y - 68 + j, c)
    G.rect(cx - 5, GROUND_Y - 71, 6, 3, "#5e3038")
    G.rect(cx - r - 14, GROUND_Y - 5, r * 2 + 28, 3, "#86483f")
    G.rect(cx - r - 14, GROUND_Y - 5, r * 2 + 28, 1, "#f0ab80")
    for x in range(cx - r - 12, cx + r + 14, 13):
        G.rect(x, GROUND_Y - 2, 2, 6, "#5e3038")
    # vines over the glass, flowers on them
    for k in range(17):
        a = rng.uniform(-2.9, -0.25)
        x, y = cx + np.cos(a) * r, GROUND_Y + np.sin(a) * r * 0.97
        L = rng.uniform(14, 52)
        for i in range(int(L)):
            yv = y + i
            if yv > GROUND_Y - 4:
                break
            xv = x + 3 * np.sin(i * 0.18 + k)
            G.px(xv, yv, GR[1 + (i + k) % 2])
            if i % 4 == 1:
                G.rect(xv + (1 if i % 8 == 1 else -2), yv, 2, 2, GR[2 + (k + i) % 3])
            if rng.random() < 0.07:
                c = rng.choice(["#ffdda6", "#f0a0b8", "#f7dce2"])
                G.rect(xv - 1, yv - 1, 3, 3, c)
                G.px(xv, yv, "#e8914d")
    strands(G, rng, tips, 150, 22, 92, lambda x, y: rng.random(), hue=lambda x, y: rng.choice([0.0, 0.1]), col="#4f8254", col2="#7aa85e", beads=10, halo=4, power=0.7, ground=lambda x: GROUND_Y - 4)
    # the neighbours' gourd houses
    import walk
    house(G, np.random.default_rng(3), 318, GROUND_Y + 1, 31, 29, 0.2, 0.0, side=1, stilts=5)
    house(G, np.random.default_rng(6), 236, GROUND_Y + 1, 22, 21, 0.3, 0.1, side=-1, stilts=5)
    house(G, np.random.default_rng(9), 690, GROUND_Y + 1, 27, 26, 0.4, 0.1, side=-1, stilts=5)
    house(G, np.random.default_rng(12), 790, GROUND_Y + 1, 33, 31, 0.5, 0.0, side=1, stilts=5)
    for _ in range(1500):
        x = rng.uniform(0, W)
        grass(G, x, line[int(x)] + rng.uniform(0, 5), rng.uniform(3, 10), rng.normal(0, 2.5), rng.uniform(0, 2.4))
    for _ in range(150):
        x = rng.uniform(0, W)
        y = line[int(x)] - rng.uniform(1, 8)
        c = rng.choice(["#ffdda6", "#f0a0b8", "#f7dce2", "#e8914d", "#bfb0dc"])
        G.rect(x, y, 2, 2, c)
    # grass close to the eye
    N = Canvas(W, H)
    for _ in range(900):
        x = rng.uniform(0, W)
        L = rng.uniform(10, 34) * (0.6 + 0.6 * abs(np.sin(x / 130.0)))
        lean = rng.normal(2, 6)
        for i in range(int(L)):
            u = i / L
            N.rect(x + lean * u * u, H - i, 2 if u < 0.4 else 1, 1, ["#0f1f26", "#16302e", "#204539"][min(2, int(u * 3))])
    for _ in range(34):
        x = rng.uniform(0, W)
        y = H - rng.uniform(16, 36)
        N.rect(x - 1, y - 1, 4, 4, rng.choice(["#a8506f", "#cf7c98", "#e8a24d"]))
        N.rect(x, y, 2, 2, "#ffdda6")
    return S, A, G, N


if __name__ == "__main__":
    P = sys.argv[1]
    D, E, GL, HA, PO = deep(), eye(), globe(), halcyon(), pod_ship()
    D.save("deep"); E.save("deep_eye"); GL.save("globe"); HA.save("halcyon"); PO.save("pod")
    S, A, G, N = home()
    S.save("home_sky"); A.save("home_far"); G.save("home_near"); N.save("home_grass")
    preview([(D, 0, 0)], 640, 1500, P + "deep.png", 1)
    preview([(E, 0, 0)], 260, 900, P + "eye.png", 1)
    preview([(GL, 0, 0)], 512, 256, P + "globe.png", 2)
    preview([(S, -130, 0), (A, -130, 0), (G, -130, 0), (N, -130, 0)], 640, 360, P + "home.png", 2)

"""Things the pact's pictures are built from: the great willow trees, the
hanging pod houses, bells, rocks, skies. (#478)"""
import numpy as np
from scipy import ndimage as nd
from kit import *

# Ramps, from the game's own palette (palette_1_1), dark to light.
SKY = ramp("060714", "0c0e1b", "0f1124", "17162d", "201a3c", "2d1b4b", "3b2061", "512852", "6e3a6b", "8c3f67", "bd647d")
MOON = ramp("522a5c", "6e3a6b", "8c3f67", "a8506f", "bd647d", "e2929d", "f0b7a6", "ffdda6")
FAR = ramp("231b45", "2a1f50", "33245a", "3f2a66")
MID = ramp("130f2a", "1a1435", "231a42", "30204f", "45295f", "6e3a6b")
BARK = ramp("05060f", "0a0a1a", "100e24", "181330", "231a40", "352352", "58305f", "8c4a6b", "c97a72")
STONE = ramp("05060f", "0a0a1a", "110f26", "1a1533", "271d45", "3b2a58", "5c3a68", "8c5a72")
POD = ramp("0a0816", "160f22", "261629", "3e2133", "5e3038", "86483f", "b45a40", "e8914d")
NEAR = ramp("010208", "03040c", "060714", "0b0a1e", "121129")


def limb(F, rng, p, ang, length, r0, r1, wig=0.35, z=0.0, v0=0.0, up=0.0, step=5.0):
    """One wandering limb. Returns its points and radii."""
    pts, rads = [np.array(p, float)], [r0]
    n = max(2, int(length / step))
    bend = rng.normal(0, wig * 0.4)
    for i in range(n):
        t = (i + 1) / n
        bend = bend * 0.86 + rng.normal(0, wig * 0.16)
        ang += bend * 0.35 + up * (-np.pi / 2 - ang) * 0.03
        pts.append(pts[-1] + step * np.array([np.cos(ang), np.sin(ang)]))
        rads.append(r0 + (r1 - r0) * t ** 0.85)
    F.stroke(pts, rads, z, v0)
    return pts, rads, ang


def grow(F, rng, p, ang, length, r, depth, tips, wig=0.35, up=0.15, z=0.0, spread=0.6, shrink=0.72, minr=0.9):
    r1 = max(minr, r * (0.58 if depth > 0 else 0.25))
    pts, rads, a = limb(F, rng, p, ang, length, r, r1, wig, z, up=up)
    for i in range(len(pts)):
        tips.append((pts[i][0], pts[i][1], rads[i], depth, i / len(pts)))
    if depth <= 0:
        return
    kids = 2 if rng.random() < 0.72 else 3
    for k in range(kids):
        s = (k - (kids - 1) / 2) * spread + rng.normal(0, 0.16)
        grow(F, rng, pts[-1], a + s, length * shrink * rng.uniform(0.8, 1.15), r1 * rng.uniform(0.8, 1.0), depth - 1, tips, wig * 1.1, up, z - 1, spread, shrink, minr)
    # a side branch partway
    if rng.random() < 0.8:
        j = int(len(pts) * rng.uniform(0.35, 0.8))
        side = rng.choice([-1, 1])
        grow(F, rng, pts[j], a + side * rng.uniform(0.6, 1.1), length * 0.62, rads[j] * 0.5, depth - 1, tips, wig * 1.2, up, z - 2, spread, shrink, minr)


def bark(F, rng, light, rim=0.35, streak=0.22, scale=1.0):
    """Lit bark for a Field: long twisting ridges, a moonlit rim."""
    s = F.shade(light, 1.2)
    h, w = F.h, F.w
    # ridges that run along the limb and wander across it
    n = fbm(h, w, 14, 5, rng, 3)
    ridge = np.sin(F.u * F.r * 1.15 / scale + n * 9.0 + F.v * 0.02)
    ridge2 = np.sin(F.u * F.r * 0.45 / scale + n * 5.0 - F.v * 0.015)
    big = np.clip(F.r / 10.0, 0, 1)
    v = s * 0.62 + (ridge * 0.6 + ridge2 * 0.4) * streak * big * (0.35 + s)
    v += (fbm(h, w, 30, 30, rng, 3) - 0.5) * 0.18
    return np.clip(v, 0, 1)


def strands(C, rng, tips, count, lo, hi, when, hue=lambda x, y: 0.0, col="#2a1c40", beads=7.0, halo=4, ground=None, pick=None, power=1.0, col2=None):
    """Willow strands hanging from limb points, with beads of light on them."""
    cand = [t for t in tips if t[2] < 5.0] if pick is None else [t for t in tips if pick(t)]
    for _ in range(count):
        t = cand[rng.integers(len(cand))]
        x, y = t[0] + rng.uniform(-2, 2), t[1]
        L = rng.uniform(lo, hi) * (0.6 + 0.8 * rng.random())
        if ground is not None:
            L = min(L, ground(x) - y - rng.uniform(6, 30))
        if L < 8:
            continue
        sway = rng.uniform(-3, 3)
        b = rng.uniform(2, beads)
        c = col if col2 is None or rng.random() < 0.6 else col2
        for i in range(int(L)):
            u = i / L
            xx = x + sway * np.sin(u * 2.2)
            C.px(xx, y + i, c)
            if u > 0.12 and rng.random() < 0.10:
                C.px(xx + rng.choice([-1, 1]), y + i, c)
            b -= 1
            if b <= 0:
                b = rng.uniform(beads * 0.6, beads * 1.7)
                if rng.random() < 0.35 + 0.5 * u:
                    C.light(xx, y + i, when(xx, y + i), hue(xx, y + i), halo=halo if rng.random() < 0.5 else halo - 1, power=power * rng.uniform(0.55, 1.0))
        C.light(x + sway * np.sin(2.2), y + L, when(x, y + L), hue(x, y + L), w=1, h=2, halo=halo + 1, power=power)


def pod(C, rng, x, y, rx, ry, when, hue=0.0, cord=0, light=(-0.5, -0.5, 0.6), cols=POD, win=None, cap=True, halo=9):
    """A gourd house: round, ribbed, a roof cap, glowing round windows.
    (x, y) is its middle."""
    w, h = int(rx * 2 + 8), int(ry * 2.4 + 10)
    ox, oy = int(x - w / 2), int(y - ry * 1.3 - 4)
    yy, xx = np.mgrid[0:h, 0:w]
    cx, cy = x - ox, y - oy
    nx = (xx + 0.5 - cx) / rx
    ny = (yy + 0.5 - cy) / ry
    # pear: narrower at the top
    k = 1.0 - 0.30 * np.clip(-ny, 0, 1) ** 1.5
    q = (nx / k) ** 2 + ny ** 2
    m = q <= 1
    nz = np.sqrt(np.clip(1 - q, 0, 1))
    l = np.array(light) / np.linalg.norm(light)
    v = np.clip(nx * l[0] + ny * l[1] + nz * l[2], 0, 1) * 0.75
    ribs = np.cos(np.arcsin(np.clip(nx / k, -1, 1)) * 6)
    v += ribs * 0.07
    P = Canvas(w, h)
    P.paint(m, np.clip(v, 0, 1), cols)
    P.flat(m & ~nd.binary_erosion(m), cols[1])
    if cord:
        for i in range(int(cord)):
            C.px(x, oy + 4 - i, cols[2])
    if cap:
        # a little thatched cap with an overhanging brim
        cw = rx * 0.95
        ch = max(3, ry * 0.62)
        for i in range(int(ch)):
            hw = cw * ((i + 1) / ch) ** 0.75
            yv = cy - ry - ch * 0.35 + i
            for xv in range(int(cx - hw), int(cx + hw) + 1):
                tone = 2 if (xv + int(i * 0.7)) % 3 == 0 else (3 if xv < cx - hw * 0.3 else 1)
                if i == int(ch) - 1:
                    tone = 4 if xv < cx else 2
                P.px(xv, yv, cols[tone])
    C.over(P, ox, oy)
    # windows
    n = win if win is not None else max(1, int(rx / 4))
    if rx < 4:
        C.light(x, y, when, hue, w=1, h=2, halo=halo - 3)
        return
    r = max(1.0, min(rx, ry) * 0.24)
    for i in range(n):
        t = (i - (n - 1) / 2)
        wx = x + t * rx * (1.25 / max(1, n)) * 1.0
        wy = y + ry * (0.12 + 0.10 * abs(t))
        s = int(round(r * 2))
        C.light(wx - s / 2, wy - s / 2, when + rng.uniform(-0.01, 0.015), hue, w=s, h=s, halo=halo)
        # a window cross bar
        if s >= 4:
            for j in range(s):
                xi, yi = int(round(wx - s / 2)) + s // 2, int(round(wy - s / 2)) + j
                if 0 <= yi < C.h and 0 <= xi < C.w:
                    C.li[yi, xi] = 0.45


def lantern(C, x, y, when, hue=0.0, cord=6, size=2, halo=10, col="#2a1830"):
    for i in range(int(cord)):
        C.px(x + size / 2, y - i - 1, col)
    C.rect(x - 1, y - 1, size + 2, 1, "#5e3038")
    C.rect(x - 1, y + size + 1, size + 2, 1, "#3e2133")
    C.light(x, y, when, hue, w=size, h=size + 1, halo=halo)


def disc_moon(r, rng, light=(-0.35, -0.55, 0.75)):
    s = int(r * 2 + 4)
    C = Canvas(s, s)
    yy, xx = np.mgrid[0:s, 0:s]
    nx, ny = (xx + 0.5 - s / 2) / r, (yy + 0.5 - s / 2) / r
    q = nx ** 2 + ny ** 2
    m = q <= 1
    v = 0.60 - ny * 0.26 - nx * 0.10
    v += (fbm(s, s, r * 0.5, r * 0.6, rng, 5) - 0.5) * 0.85 * (1 - 0.4 * q)
    for _ in range(26):   # craters
        a, d = rng.uniform(0, 6.28), np.sqrt(rng.random()) * 0.86
        cr = rng.uniform(0.03, 0.13) * r
        cx, cy = s / 2 + np.cos(a) * d * r, s / 2 + np.sin(a) * d * r
        dd = np.hypot(xx - cx, (yy - cy))
        v[dd < cr] -= 0.09
        e = (dd >= cr) & (dd < cr + 1.3)
        v[e & (yy > cy)] += 0.10
    v -= np.clip(q - 0.72, 0, 1) * 0.6
    C.paint(m, np.clip(v, 0, 1), MOON, 0.9)
    return C


def ridge_line(w, base, amp, sx, rng, octaves=4, wrap=False, sharp=0.0):
    n = fbm(1, w, 4, sx, rng, octaves, wrap)[0]
    n = (n - n.mean()) / (np.abs(n - n.mean()).max() + 1e-6)
    if sharp:
        n = np.sign(n) * np.abs(n) ** (1 - sharp)
    return base + n * amp


def below(line, h):
    yy = np.arange(h)[:, None]
    return yy >= line[None, :]

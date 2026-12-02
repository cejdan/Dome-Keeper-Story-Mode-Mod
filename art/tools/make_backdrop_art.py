"""The deep-cave backdrop behind the lava ocean (#391, End game 2.0 map #363).

Writes, into mods-unpacked/flantor-StoryMode/art/backdrop/:
  far.png    the deepest layer, opaque: the far cave's dark, its lava-lit haze,
             far columns and stalactites, the far lava sea at the horizon, lava
             falls and glowing pockets. Its alpha is a flag, not a cover:
             255 plain, 128 a pocket that pulses, 64 a lava fall that runs.
  mid.png    the giant tentacles far back and the mid stalactites (alpha).
  near.png   the near stalactite fringe under the ocean's ceiling and the low
             rocky shore over the near lava (alpha).
and art/preview/backdrop.png (the layers composed over a strip of lava, 3x).

Every layer is W px wide and repeats seamlessly; endgame/cave_backdrop.gdshader
draws them (fixed to the world, no parallax since #414) behind the play area, over the
ocean's air band: the 4 tile rows between its rock ceiling and the lava.
Rows (texture y): the ocean's ceiling bottom is BT, the far horizon HZ, the
near lava's surface LL. The ship in its coil (endgame/ship.gd, far back) sits
over SHIP_X; the near layer keeps the air round it clear.

Real colours (the backdrop is never palette-swapped), pixel for pixel in world px.
Run from the Dome Keeper folder:  python art/tools/make_backdrop_art.py
"""
import math, os, random
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "mods-unpacked", "flantor-StoryMode", "art", "backdrop")
PREVIEW = os.path.join(ROOT, "art", "preview", "backdrop.png")

W, H = 1024, 224
BT = 48                 # the ocean ceiling's bottom (the air band's top)
LL = BT + 96            # the near lava's surface (4 rows of 24 px under it)
HZ = BT + 62            # the far lava sea's horizon
SHIP_X = 512            # the far ship's middle (endgame/ship.gd puts it over this)
SHIP_CLEAR = (SHIP_X - 70, SHIP_X + 70)

FLAG_PLAIN, FLAG_POCKET, FLAG_FALL = 255, 128, 64


def hexc(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


# ---------------------------------------------------------------- noise (x periodic over W)

def _h(ix, iy, salt=0):
    n = (ix * 374761393 + iy * 668265263 + salt * 2147483647) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def vnoise(x, y, period, salt=0):
    ix, iy = math.floor(x), math.floor(y)
    fx, fy = x - ix, y - iy
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    i0, i1 = ix % period, (ix + 1) % period
    a, b = _h(i0, iy, salt), _h(i1, iy, salt)
    c, d = _h(i0, iy + 1, salt), _h(i1, iy + 1, salt)
    return a + (b - a) * fx + (c - a) * fy + (a - b - c + d) * fx * fy


def fbm(x, y, scale, salt=0):
    """Periodic over W in x; `scale` px per lattice cell (W must divide by it)."""
    p = W // scale
    u, v = x / scale, y / scale
    return (0.55 * vnoise(u, v, p, salt) + 0.3 * vnoise(u * 2, v * 2, p * 2, salt + 7)
            + 0.15 * vnoise(u * 4, v * 4, p * 4, salt + 13))


BAYER = [[0.0, 0.5], [0.75, 0.25]]


def ramp(cols, v, x, y, dither=0.5):
    f = v * (len(cols) - 1) + (BAYER[y & 1][x & 1] - 0.375) * dither
    return cols[max(0, min(len(cols) - 1, int(round(f))))]


def wrap_dx(x, cx):
    """x - cx, the short way round the period."""
    d = (x - cx) % W
    return d - W if d > W / 2 else d


def sd_seg(px, py, ax, ay, bx, by, ra, rb):
    pax, pay, bax, bay = px - ax, py - ay, bx - ax, by - ay
    h = max(0.0, min(1.0, (pax * bax + pay * bay) / (bax * bax + bay * bay or 1)))
    return math.hypot(pax - bax * h, pay - bay * h) - (ra + (rb - ra) * h)


def catmull(pts, steps):
    out = []
    for i in range(len(pts) - 1):
        p0, p1, p2, p3 = pts[max(0, i - 1)], pts[i], pts[i + 1], pts[min(len(pts) - 1, i + 2)]
        for k in range(steps):
            t = k / steps
            t2, t3 = t * t, t * t * t
            out.append(tuple(0.5 * ((2 * p1[j]) + (-p0[j] + p2[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t2 +
                                    (-p0[j] + 3 * p1[j] - 3 * p2[j] + p3[j]) * t3) for j in (0, 1)))
    out.append(pts[-1])
    return out


# ---------------------------------------------------------------- colours

# The far dark: blue-black up under the ceiling, warming to the far sea's glow.
VOID = [hexc(c) for c in ("04060d", "070a16", "0b0d1e", "120f26", "1b1029", "2a1228", "3f1524", "5c1c1c")]
HAZE = hexc("1d1230")            # what far things fade toward
FAR_ROCK = [hexc(c) for c in ("080b17", "0d1124", "141631", "1e1a3a")]
FAR_RIM = hexc("5a2420")
STAL = [hexc(c) for c in ("070d1a", "10203c", "1c3358", "2c4a78", "4a6c9e")]   # the chamber's stalactites
EDGE = hexc("03060c")
TEN = [hexc(c) for c in ("1b1030", "2f1b52", "513085", "7450b0", "a582e0")]   # Velle's purples
TEN_EDGE = hexc("0a0514")
LAVA = [hexc(c) for c in ("3a0d0a", "9c1d0a", "e8430e", "ff8a1c", "ffd23e")]   # lava/lava_field.gd COL_*
RIM_HOT = hexc("ff8a1c")
RIM_WARM = hexc("8a3020")


def blank(opaque=False):
    return Image.new("RGBA", (W, H), (0, 0, 0, 255 if opaque else 0))


# ---------------------------------------------------------------- far

def far_layer(rnd):
    img = blank(True)
    px = img.load()
    # The dark, warming toward the horizon, with slow drifting haze in it.
    for y in range(H):
        for x in range(W):
            if y < HZ:
                t = max(0.0, (y - (BT - 40)) / (HZ - (BT - 40)))
                v = t ** 1.8 * 0.92
                v += (fbm(x, y * 3.0, 64, 3) - 0.5) * 0.22 * (0.3 + t)
                v += (fbm(x, y * 1.0, 128, 5) - 0.5) * 0.10
                px[x, y] = ramp(VOID, max(0.0, min(1.0, v)), x, y, 0.8) + (FLAG_PLAIN,)
            else:
                px[x, y] = far_sea(x, y) + (FLAG_PLAIN,)
    # Far columns: where the far ceiling meets the far sea, hazy hourglass pillars.
    cols = []
    for i in range(5):
        cx = (i + 0.15 + rnd.random() * 0.7) * W / 5
        cols.append((cx, rnd.uniform(9, 16), rnd.uniform(0.35, 0.6), rnd.randrange(1000)))
    for cx, hw, waist_y, seed in cols:
        for y in range(0, HZ + 2):
            u = max(0.0, min(1.0, (y - BT + 8) / (HZ - BT + 8)))
            pinch = 1.0 - 0.45 * math.exp(-((u - waist_y) ** 2) / 0.03)
            r = hw * pinch * (0.6 + 1.3 * (1 - u) ** 3 + 1.1 * u ** 3) + (fbm(cx * 3, y, 16, seed) - 0.5) * 4
            for xx in range(int(cx - r - 2), int(cx + r + 3)):
                x = xx % W
                d = abs(wrap_dx(x + 0.5, cx)) - r
                if d > 0:
                    continue
                side = wrap_dx(x + 0.5, cx) / max(r, 1)
                v = 0.35 + 0.35 * (-side) + 0.25 * u
                c = ramp(FAR_ROCK, max(0, min(1, v)), x, y)
                if d > -1.2 and u > 0.55:
                    c = mix(c, FAR_RIM, 0.6 * (u - 0.55) / 0.45)
                c = mix(c, HAZE, 0.25)
                px[x, y] = c + (FLAG_PLAIN,)
    # Far stalactites: many, thin, from the far ceiling down into the band.
    for i in range(46):
        sx = rnd.uniform(0, W)
        ln = rnd.uniform(8, 44) * (1.25 if rnd.random() < 0.2 else 1.0)
        hw = rnd.uniform(2.0, 6.5)
        top = BT - rnd.uniform(4, 30)
        shade = rnd.uniform(0.0, 0.45)
        stalactite(px, sx, top, ln, hw, FAR_ROCK, shade, EDGE, rnd.randrange(1000), haze=0.45, rim=FAR_RIM)
    # Far stalagmites standing in the far sea.
    for i in range(14):
        sx = rnd.uniform(0, W)
        hgt = rnd.uniform(4, 16)
        hw = rnd.uniform(3, 9)
        for y in range(int(HZ - hgt) - 1, HZ + 3):
            u = min(1.0, (HZ + 2 - y) / (hgt + 2))
            r = hw * (1 - u) ** 0.8 + 0.5
            for xx in range(int(sx - r - 1), int(sx + r + 2)):
                x = xx % W
                if abs(wrap_dx(x + 0.5, sx)) > r:
                    continue
                c = ramp(FAR_ROCK, 0.25 + 0.4 * (1 - u), x, y)
                if y >= HZ - 1:
                    c = mix(c, LAVA[2], 0.5)
                px[x, y] = mix(c, HAZE, 0.2) + (FLAG_PLAIN,)
    # Glowing pockets in the far ceiling and columns, and lava falls from some.
    for i in range(16):
        cx = rnd.uniform(0, W)
        cy = rnd.uniform(BT - 18, BT + 30)
        r = rnd.uniform(1.2, 2.6)
        pocket(px, cx, cy, r, halo=r * 3.0)
    for i in range(4):
        cx = (i + 0.3 + rnd.random() * 0.4) * W / 4
        cy = rnd.uniform(BT - 10, BT + 16)
        pocket(px, cx, cy, 2.2, halo=7)
        w = 1 if rnd.random() < 0.5 else 2
        for y in range(int(cy) + 2, HZ):
            wob = int(round(math.sin(y * 0.15 + i) * 0.6))
            for k in range(w):
                x = int(cx + wob + k) % W
                t = (y - cy) / (HZ - cy)
                px[x, y] = mix(LAVA[3], LAVA[2], t * 0.7) + (FLAG_FALL,)
        # The splash where it meets the sea.
        for dy in range(-3, 2):
            for dx in range(-5, 6):
                if dx * dx / 25 + dy * dy / 9 <= 1:
                    x = int(cx + dx) % W
                    px[x, HZ + dy] = mix(px[x, HZ + dy][:3], LAVA[4], 0.6) + (FLAG_POCKET,)
    return img


def far_sea(x, y):
    """The far lava sea under the horizon: a bright line, then a dark, crusted
    surface with glinting streaks that get a little hotter nearer in."""
    d = y - HZ
    if d == 0:
        return LAVA[4] if (x // 3) % 7 else LAVA[3]
    if d == 1:
        return LAVA[3] if (x // 2) % 5 else LAVA[2]
    k = min(1.0, d / 30.0)
    base = ramp([VOID[5], VOID[6], mix(VOID[7], LAVA[1], 0.4)], 0.75 - 0.5 * k + (fbm(x, d * 4.0, 64, 17) - 0.5) * 0.5, x, y, 0.8)
    streak = fbm(x, d * 9.0, 32, 21 + d)
    if streak > 0.74 - 0.06 * k:
        return mix(LAVA[2], base, 0.35) if streak < 0.82 else LAVA[3]
    if streak > 0.66 - 0.04 * k:
        return mix(LAVA[1], base, 0.4)
    return base


def stalactite(px, sx, top, ln, hw, cols, shade, edge, seed, haze=0.0, rim=None, flag=FLAG_PLAIN, outline=False):
    for y in range(int(top), int(top + ln) + 2):
        if y < 0 or y >= H:
            continue
        u = (y - top) / ln
        if u > 1:
            continue
        lean = math.sin(seed) * 3 * u * u
        r = hw * max(0.0, 1 - u) ** 0.9 + 0.4 + (fbm(sx * 5, y, 16, seed) - 0.5) * 1.6 * (1 - u)
        cx = sx + lean
        for xx in range(int(cx - r - 2), int(cx + r + 3)):
            x = xx % W
            dx = wrap_dx(x + 0.5, cx)
            d = abs(dx) - r
            if d > 0:
                continue
            side = dx / max(r, 0.8)
            v = shade + 0.45 * (-side * 0.5 + 0.5) * (0.6 + 0.4 * (1 - u))
            if abs(fbm(x * 2, y, 32, seed + 3) - 0.5) < 0.02:
                v -= 0.25
            c = ramp(cols, max(0.0, min(1.0, v)), x, y)
            if outline and d > -1.0:
                c = edge
            elif rim is not None and u > 0.7 and d > -1.6:
                c = mix(c, rim, 0.7)
            if haze:
                c = mix(c, HAZE, haze)
            px[x, y] = c + ((flag,) if flag is not None else ())


def pocket(px, cx, cy, r, halo):
    for dy in range(-int(halo) - 1, int(halo) + 2):
        for dx in range(-int(halo) - 1, int(halo) + 2):
            y = int(cy) + dy
            if y < 0 or y >= H:
                continue
            x = int(cx + dx) % W
            d = math.hypot(dx, dy * 1.3)
            if d <= r:
                c = LAVA[4] if d < r * 0.5 else LAVA[3]
                px[x, y] = c + (FLAG_POCKET,)
            elif d <= halo:
                t = (1 - (d - r) / (halo - r)) ** 2 * 0.55
                if (BAYER[y & 1][x & 1]) < t * 1.6:
                    old = px[x, y]
                    px[x, y] = mix(old[:3], LAVA[2], t) + (old[3],)


# ---------------------------------------------------------------- mid: the tentacles far back

HAZED_TEN = [mix(c, HAZE, 0.5) for c in TEN]
HAZED_EDGE = mix(TEN_EDGE, HAZE, 0.2)


def tentacle(img, ctrl, r0, r1, seed, sucker_side=1, eye_at=None):
    """A giant tentacle from its root (ctrl[0], at the horizon) up out of the top."""
    pts = catmull(ctrl, 40)
    s = [0.0]
    for i in range(1, len(pts)):
        s.append(s[-1] + math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]))
    total = s[-1]
    best = {}
    for i in range(len(pts) - 1):
        ax, ay = pts[i]
        bx, by = pts[i + 1]
        u = s[i] / total
        r = r0 + (r1 - r0) * u
        tx, ty = bx - ax, by - ay
        tl = math.hypot(tx, ty) or 1
        nx, ny = -ty / tl, tx / tl
        for yy in range(int(min(ay, by) - r - 3), int(max(ay, by) + r + 4)):
            if yy < 0 or yy >= H:
                continue
            for xx in range(int(min(ax, bx) - r - 3), int(max(ax, bx) + r + 4)):
                d = sd_seg(xx + 0.5, yy + 0.5, ax, ay, bx, by, r, r)
                key = (xx % W, yy)
                if d < 0.5 and (key not in best or d < best[key][0]):
                    across = (xx + 0.5 - ax) * nx + (yy + 0.5 - ay) * ny
                    best[key] = (d, s[i], across / r, r, nx, ny)
    px = img.load()
    for (x, y), (d, sv, v, r, nx, ny) in best.items():
        if y > HZ + 1:
            continue
        v = max(-1.0, min(1.0, v))
        # The sucker row: bumps on one side's outline.
        sp = max(5.0, r * 0.8)
        sk = round(sv / sp)
        if v * sucker_side > 0.55 and abs(sv - sk * sp) < 1.6 and d > -1.5:
            px[x, y] = HAZED_EDGE + (255,)
            continue
        if d > -1.0:
            c = HAZED_EDGE
        else:
            tube = math.sqrt(max(0.0, 1 - v * v))
            # Lit from the top left, warmed from below by the sea.
            lam = max(0.0, (-0.45 * nx * v - 0.78 * ny * v) * 0.8 + 0.55 * tube)
            crease = 0.14 if (sv + 0.5 * r * (1 - tube)) % max(7.0, r * 0.9) < 1.0 and abs(v) < 0.8 else 0.0
            val = -0.02 + 0.15 * tube + 0.55 * lam - crease
            c = ramp(HAZED_TEN, max(0.0, min(1.0, val)), x, y, 0.4)
            if v * sucker_side > 0.35 and abs(sv - sk * sp) < 1.2:
                c = mix(HAZED_TEN[3], HAZE, 0.2)
            # The sea's light on its underside, strongest near the root.
            low = (ny * v) if ny * v > 0 else 0.0
            heat = max(0.0, 1.0 - (HZ - y) / 60.0)
            if low > 0.55 and heat > 0:
                c = mix(c, RIM_WARM, min(0.8, heat * (low - 0.4) * 1.6))
        if HZ - 2 <= y <= HZ + 1:
            c = mix(c, LAVA[3], 0.7)
        px[x, y] = c + (255,)
    # One sleepy eye, now and then lit (the shader pulses lava colours).
    if eye_at is not None:
        i = min(len(pts) - 2, int(eye_at * len(pts)))
        ex, ey = pts[i]
        for dy in range(-3, 4):
            for dx in range(-4, 5):
                rr = dx * dx / 16 + dy * dy / 6.5
                if rr > 1:
                    continue
                x, y = int(ex + dx) % W, int(ey + dy)
                if rr > 0.62:
                    px[x, y] = HAZED_EDGE + (255,)
                elif abs(dx) <= 1 and abs(dy) <= 1:
                    px[x, y] = (LAVA[4] if dx == 0 and dy == 0 else LAVA[3]) + (255,)
                else:
                    px[x, y] = mix(hexc("e9e2ff"), HAZE, 0.35) + (255,)
        for dx in range(-4, 5):
            if abs(dx) <= 1:
                px[int(ex + dx) % W, int(ey)] = (20, 6, 10, 255)


def mid_layer(rnd):
    img = blank()
    px = img.load()
    # Mid stalactites first, the tentacles in front of them.
    for i in range(12):
        sx = (i + rnd.uniform(0.1, 0.9)) * W / 12
        ln = rnd.uniform(14, 40)
        hw = rnd.uniform(4, 10)
        stalactite(px, sx, BT - rnd.uniform(6, 14), ln, hw, STAL[:4], rnd.uniform(0.05, 0.3), EDGE,
                   rnd.randrange(1000), haze=0.32, rim=RIM_WARM, flag=255, outline=True)
        if rnd.random() < 0.45:
            pocket(px, sx + rnd.uniform(-2, 2), BT + rnd.uniform(-2, ln * 0.4), 1.4, halo=4)
    # Three giant tentacles a period, rooted in the far sea, rising out of view.
    lean = [1, -1, 1]
    xs = [140, 470, 790]
    for i, x0 in enumerate(xs):
        x0 += rnd.uniform(-30, 30)
        L = lean[i] * rnd.uniform(0.6, 1.0)
        ctrl = [(x0, HZ + 3), (x0 + 10 * L, HZ - 22), (x0 + 30 * L, HZ - 46), (x0 + 22 * L, HZ - 68),
                (x0 - 6 * L, HZ - 92), (x0 - 2 * L, HZ - 130)]
        tentacle(img, ctrl, rnd.uniform(15, 19), rnd.uniform(9, 11), i, sucker_side=-lean[i],
                 eye_at=rnd.uniform(0.25, 0.4))
    # A thinner one, coiling over itself, behind the ship's spot.
    x0 = SHIP_X + 150
    ctrl = [(x0, HZ + 3), (x0 - 12, HZ - 28), (x0 + 8, HZ - 52), (x0 + 26, HZ - 50), (x0 + 22, HZ - 34),
            (x0 + 6, HZ - 40), (x0 + 2, HZ - 70), (x0 + 10, HZ - 120)]
    tentacle(img, ctrl, 9, 6, 7, sucker_side=1)
    return img


# ---------------------------------------------------------------- near: fringe and shore

NEAR_ROCK = [mix(c, HAZE, 0.18) for c in STAL[:4]]


def near_layer(rnd):
    img = blank()
    px = img.load()
    # The fringe under the ceiling: short, dark, rim-lit stalactites; shorter
    # still over the ship's spot.
    x = 0.0
    seed = 0
    while x < W:
        hw = rnd.uniform(3, 9)
        clear = SHIP_CLEAR[0] - 20 < x < SHIP_CLEAR[1] + 20
        ln = rnd.uniform(4, 9) if clear else rnd.uniform(5, 22) * (1.6 if rnd.random() < 0.15 else 1.0)
        stalactite(px, x, BT - 6, ln + 6, hw, NEAR_ROCK, rnd.uniform(0.0, 0.25), EDGE, seed,
                   rim=RIM_WARM, flag=255, outline=True)
        x += hw * rnd.uniform(1.3, 2.6)
        seed += 1
    # The shore over the near lava: a low ragged line of rocks, faded out
    # below the lava's surface (seen only once the ocean is drained, #370).
    for xx in range(W):
        top = LL - 5 - 7 * fbm(xx, 0, 64, 91) - 8 * max(0.0, fbm(xx, 3, 16, 93) - 0.45) * 2.2
        if (xx % 97) < 6:
            top -= 4 * math.sin((xx % 97) / 6 * math.pi)
        top = int(round(top))
        for y in range(top, H):
            a = 1.0 if y < LL + 6 else max(0.0, 1.0 - (y - LL - 6) / 34.0)
            if a <= 0:
                break
            d = y - top
            v = 0.26 - 0.03 * d + (fbm(xx * 2, y * 2, 32, 95) - 0.5) * 0.25
            c = ramp(NEAR_ROCK, max(0.0, min(1.0, v)), xx, y)
            if d == 0:
                c = EDGE
            elif d <= 2:
                c = mix(ramp(NEAR_ROCK, 0.45, xx, y), RIM_HOT, 0.3 if d == 1 else 0.1)
            if a < 1.0 and BAYER[y & 1][xx & 1] >= a:
                continue
            px[xx, y] = c + (255,)
    for i in range(6):
        cx = rnd.uniform(0, W)
        if SHIP_CLEAR[0] < cx < SHIP_CLEAR[1]:
            continue
        pocket(px, cx, LL - rnd.uniform(1, 4), 1.2, halo=3)
    return img


# ---------------------------------------------------------------- out

def compose(layers, x0=0):
    base = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    far = layers[0].copy()
    far.putalpha(255)
    base.alpha_composite(far)
    base.alpha_composite(layers[1])
    base.alpha_composite(layers[2])
    px = base.load()
    for y in range(LL, H):
        for x in range(W):
            px[x, y] = (LAVA[3] if y == LL else LAVA[2]) + (255,)
    for y in range(0, BT):
        for x in range(W):
            px[x, y] = (12, 14, 22, 255)
    return base


def main():
    os.makedirs(OUT, exist_ok=True)
    rnd = random.Random(391)
    far = far_layer(random.Random(rnd.randrange(1 << 30)))
    mid = mid_layer(random.Random(rnd.randrange(1 << 30)))
    near = near_layer(random.Random(rnd.randrange(1 << 30)))
    far.save(os.path.join(OUT, "far.png"))
    mid.save(os.path.join(OUT, "mid.png"))
    near.save(os.path.join(OUT, "near.png"))
    prev = compose([far, mid, near])
    prev = prev.resize((W * 2, H * 2), Image.NEAREST)
    os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)
    prev.save(PREVIEW)
    print("wrote", OUT, "and", PREVIEW)


if __name__ == "__main__":
    main()

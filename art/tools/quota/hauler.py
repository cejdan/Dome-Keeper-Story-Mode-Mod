"""The collection hauler (#482): Halcyon's bulk ore ship, seen from below at
night, so big it fills the sky over the dome from edge to edge. It comes down
over the dome (quota/collect.gd); its lights wake from the middle out as it
comes; its beam comes out of the lens at BAY.

  hauler    1000 x 360   the ship
  hauler_l               its lights: hundreds of windows (sodium), floods
                         under the belly, beacons (red, blinking), the
                         thrusters and the lens (cold)

Run from the Dome Keeper folder: ../tools/art-venv/Scripts/python.exe art/tools/quota/hauler.py"""
from qkit import *

W, H = 1000, 360
MID = 500
BAY = (500, 330)          # the lens's middle (quota/collect.gd BAY)
LAMPS = [(386, 298), (614, 298)]
THRUST = [(170, 334), (830, 334)]
PANEL = (500, 296)


def wake_of(x, y=0):
    """Lights come on from the middle out (the shader's wave)."""
    return min(1.0, abs(x - MID) / 520.0 + y / 4000.0)


def plates(v, mask, xs, ys, dark=0.2, hi=0.05):
    for sx in xs:
        v[:, sx] -= dark * mask[:, sx]
        if sx + 1 < v.shape[1]:
            v[:, sx + 1] += hi * mask[:, sx + 1]
    for sy in ys:
        v[sy, :] -= dark * mask[sy, :]
        if sy - 1 >= 0:
            v[sy - 1, :] += hi * mask[sy - 1, :]
    return v


CRATE_RAMPS = None


def crate_ramp(k):
    return [ramp("2e1d0a", "4a3010", "6b4512", "8a5c18", "a8721c"), RUST, TEAL, METAL[2:8]][k]


def paint(rng):
    C = Canvas(W, H)
    yy, xx = np.mgrid[0:H, 0:W]

    # ---- shapes --------------------------------------------------------------------------
    side = poly_mask(W, H, [(72, 100), (900, 100), (918, 84), (984, 92), (996, 150), (990, 214), (960, 232),
                            (40, 214), (8, 176), (22, 150)])
    belly = poly_mask(W, H, [(40, 213), (960, 231), (900, 266), (104, 262)])
    deck_boxes = []
    x = 110
    while x < 660:
        bw = int(rng.integers(46, 74))
        bw = min(bw, 664 - x)
        bh = int(rng.choice([24, 32, 38]))
        deck_boxes.append((x, 100 - bh, bw - 2, bh, int(rng.integers(0, 4))))
        if rng.random() < 0.4:
            bh2 = int(rng.choice([18, 24]))
            deck_boxes.append((x + 3, 100 - bh - bh2, bw - 8, bh2, int(rng.integers(0, 4))))
        x += bw
    bridge = poly_mask(W, H, [(700, 100), (706, 52), (720, 40), (800, 40), (812, 52), (818, 100)])
    bridge |= rect_mask(W, H, 726, 22, 64, 20)
    mast = rect_mask(W, H, 752, 0, 3, 24) | rect_mask(W, H, 742, 6, 24, 2) | rect_mask(W, H, 776, 8, 2, 16)
    stacks = rect_mask(W, H, 846, 46, 16, 40) | rect_mask(W, H, 870, 56, 14, 30) | rect_mask(W, H, 842, 42, 24, 5)
    dish = ellipse_mask(W, H, 668, 66, 18, 7) & (yy < 68)
    dish |= rect_mask(W, H, 667, 66, 2, 34)
    # under the belly
    nac = np.zeros((H, W), bool)
    for cx in (170, 830):
        nac |= poly_mask(W, H, [(cx - 50, 240), (cx + 50, 244), (cx + 44, 306), (cx + 30, 318), (cx - 30, 318), (cx - 44, 306)])
        nac |= poly_mask(W, H, [(cx - 22, 318), (cx + 22, 318), (cx + 30, 332), (cx - 30, 332)])
    gond = poly_mask(W, H, [(432, 262), (568, 262), (556, 300), (536, 322), (464, 322), (444, 300)])
    lens = ellipse_mask(W, H, BAY[0], BAY[1] - 2, 26, 7)
    arms = np.zeros((H, W), bool)
    for lx, ly in LAMPS:
        arms |= poly_mask(W, H, [(lx - 3, 262), (lx + 3, 262), (lx + 3, ly - 6), (lx - 3, ly - 6)])
        arms |= ellipse_mask(W, H, lx, ly, 12, 7)
    cont = []
    for x0, x1 in ((236, 420), (580, 764)):
        x = x0
        while x < x1:
            bw = int(rng.integers(36, 52))
            bw = min(bw, x1 - x)
            if bw < 20:
                break
            top = 262 + (2 if x < 500 else 4)
            cont.append((x, top + 4, bw - 3, int(rng.choice([22, 28, 30])), int(rng.integers(0, 4))))
            x += bw
    clamps = np.zeros((H, W), bool)
    for c in cont:
        clamps |= rect_mask(W, H, c[0] + 4, c[1] - 5, 3, 6) | rect_mask(W, H, c[0] + c[2] - 7, c[1] - 5, 3, 6)
    hooks = np.zeros((H, W), bool)
    for hx in (300, 700):
        hooks |= rect_mask(W, H, hx, 262, 1, 52)
        hooks |= rect_mask(W, H, hx - 2, 314, 5, 3) | rect_mask(W, H, hx + 2, 317, 1, 4)

    solid = side | belly | bridge | mast | stacks | dish | nac | gond | arms | clamps | hooks
    for b in deck_boxes:
        solid |= rect_mask(W, H, b[0], b[1], b[2], b[3])
    for c in cont:
        solid |= rect_mask(W, H, c[0], c[1], c[2], c[3])
    C.flat(outline_of(solid), "04050a")

    tex = fbm(H, W, 5, 50, rng, 3)
    gr = grime(H, W, rng, 0.24)

    # ---- the deck: containers, the bridge, stacks --------------------------------------------
    for (x, y, w, h, k) in deck_boxes:
        m = rect_mask(W, H, x, y, w, h)
        v = 0.55 - (yy - y) / max(1, h) * 0.35 - gr * 1.2 + tex * 0.1
        for rx in range(x + 3, x + w - 2, 4):
            v[:, rx] -= 0.16
        v[y, :] += 0.25
        C.paint(m, np.clip(v, 0, 1), crate_ramp(k))
    for part, roof in ((bridge, 40), (stacks, 46), (dish, 60)):
        s = lit(part, (-0.6, -0.8, 0.4), 6.0)
        v = s * 0.6 + 0.12 - gr - np.clip((yy - roof) / 120.0, 0, 0.3)
        C.paint(part, np.clip(v, 0, 1), METAL)
    C.paint(mast, np.full((H, W), 0.25), METAL)
    for sx, sy, sw in ((846, 46, 16), (870, 56, 14)):
        C.rect(sx, sy, sw, 1, "3a240a")

    # ---- the side: plates, moonlight on top, Halcyon's name -----------------------------------
    s = lit(side, (-0.25, -1.0, 0.4), 30.0, tex, 1.2)
    v = s * 0.5 + 0.12 - np.clip((yy - 140) / 80.0, 0, 0.5) - gr
    v = plates(v, side, range(96, 990, 52), (124, 150, 188), 0.2, 0.06)
    v[side & (yy < 104)] += 0.18          # the moon on the deck's edge
    C.paint(side, np.clip(v, 0, 1), METAL)
    stripe = side & (yy >= 196) & (yy <= 203) & (xx > 30) & (xx < 980)
    C.paint(stripe, np.clip(0.75 - gr * 1.4 - (np.abs(xx - MID) / 1400.0), 0, 1), BRAND)
    C.flat(side & (yy == 204) & (xx > 30) & (xx < 980), "5a3a10")
    chev = side & (yy >= 196) & (yy <= 203) & (xx < 120) & (((xx + yy) // 4) % 2 == 0)
    C.flat(chev, "151a22")
    name = "HALCYON MINERALS"
    k = 3
    nx = MID - text5_w(name, k) // 2
    text5(C, name, nx + 1, 150, "1d232d", k)
    nm = Canvas(W, H)
    text5(nm, name, nx, 149, "ffffff", k)
    letters = nm.a > 0
    C.paint(letters, np.clip(0.85 - gr * 1.6 - (yy - 149) / 60.0, 0, 1), BRAND)
    sub = "COLLECTION VESSEL HM-01    REG 0001-4416"
    text3(C, sub, MID - text3_w(sub) // 2, 178, "a8721c")
    cx, cy = 92, 166
    sun = ellipse_mask(W, H, cx, cy, 10, 10)
    rays = np.zeros((H, W), bool)
    for a in range(12):
        ang = a * np.pi / 6
        for r in range(12, 17):
            rays[int(cy + np.sin(ang) * r), int(cx + np.cos(ang) * r)] = True
    C.paint(sun | rays, np.clip(0.6 - gr * 1.5, 0, 1), BRAND)
    C.flat(ellipse_mask(W, H, cx, cy, 5, 5), "a8721c")

    # ---- the belly: dark, seams running in toward the middle, floods ----------------------------
    v = 0.30 - (yy - 213) / 60.0 * 0.18 - gr * 0.8 + tex * 0.06
    for i in range(-11, 12):
        x_top = MID + i * 44
        for y in range(212, 268):
            u = (y - 212) / 54.0
            x = int(round(x_top + (MID - x_top) * u * 0.08))
            if 0 <= x < W and belly[y, x]:
                v[y, x] -= 0.12
    for sy in (226, 240, 252):
        v[sy, :] -= 0.1
    floods = []
    for i in range(-10, 11):
        fx = MID + i * 42 + (8 if i % 2 else 0)
        fy = 256 if abs(i) < 9 else 246
        if belly[fy - 4, fx] and abs(fx - MID) > 30:
            floods.append((fx, fy))
            d = np.hypot((xx - fx) / 1.6, yy - fy)
            v += np.clip(1 - d / 26.0, 0, 1) ** 2 * 0.32
    C.paint(belly, np.clip(v, 0, 1), METAL)

    # ---- what hangs under it ----------------------------------------------------------------
    for (x, y, w, h, kk) in cont:
        m = rect_mask(W, H, x, y, w, h)
        v = 0.42 - (yy - y) / max(1, h) * 0.3 - gr * 1.3
        for rx in range(x + 3, x + w - 2, 4):
            v[:, rx] -= 0.14
        v[y + h - 1, :] += 0.18
        C.paint(m, np.clip(v, 0, 1), crate_ramp(kk))
    C.paint(clamps | hooks, np.full((H, W), 0.4), METAL)
    s = lit(nac, (-0.4, -0.9, 0.5), 14.0, tex, 1.0)
    v = s * 0.55 + 0.1 - gr - np.clip((yy - 250) / 120.0, 0, 0.25)
    v = plates(v, nac, (150, 190, 810, 850), (270, 296), 0.18, 0.05)
    for tx, ty in THRUST:
        d = np.hypot(xx - tx, (yy - ty) * 1.4)
        v += np.clip(1 - d / 40.0, 0, 1) * 0.25 * nac
    C.paint(nac, np.clip(v, 0, 1), METAL)
    for tx, ty in THRUST:
        C.paint(poly_mask(W, H, [(tx - 26, ty - 2), (tx + 26, ty - 2), (tx + 22, ty + 1), (tx - 22, ty + 1)]), np.full((H, W), 0.7), GLASS)
        band = nac & (yy >= 282) & (yy <= 288) & (np.abs(xx - tx) < 50)
        C.flat(band & (((xx + yy) // 4) % 2 == 0), "d9951f")
        C.flat(band & (((xx + yy) // 4) % 2 == 1), "151a22")
        lab = "HM-01"
        text3(C, lab, tx - text3_w(lab) // 2, 300, "a8721c")
    s = lit(gond, (-0.3, -0.9, 0.5), 12.0)
    v = s * 0.5 + 0.18 - gr * 0.8
    v = plates(v, gond, (470, 530), (280,), 0.16, 0.05)
    C.paint(gond, np.clip(v, 0, 1), METAL)
    gband = gond & (yy >= 268) & (yy <= 272)
    C.flat(gband & (((xx + yy) // 4) % 2 == 0), "f2b632")
    C.flat(gband & (((xx + yy) // 4) % 2 == 1), "151a22")
    C.flat(rect_mask(W, H, PANEL[0] - 32, PANEL[1] - 13, 64, 26), "0b0d12")
    C.flat(edge_of(rect_mask(W, H, PANEL[0] - 32, PANEL[1] - 13, 64, 26)), "343c48")
    lv = 0.4 + 0.5 * np.clip(1 - np.hypot((xx - BAY[0]) / 26.0, (yy - BAY[1] + 2) / 7.0), 0, 1)
    C.paint(lens, lv, GLASS)
    C.flat(edge_of(lens), "151a22")
    C.paint(arms, np.clip(lit(arms, (-0.3, -0.9, 0.5), 5.0) * 0.6 + 0.15, 0, 1), METAL)

    # ---- lights ---------------------------------------------------------------------------
    for row_y, step, gap in ((112, 7, 0.16), (132, 9, 0.3), (188, 6, 0.2), (220, 11, 0.5)):
        for x in range(36, 990, step):
            y = row_y if row_y < 200 else int(213 + (x / 1000.0) * 16)
            if not side[min(H - 1, y), x] and not belly[min(H - 1, y), x]:
                continue
            if letters[max(0, y - 3):y + 4, max(0, x - 3):x + 5].any():
                continue
            if rng.random() < gap:
                continue
            C.rect(x, y, 2, 1, "6b4512")
            C.light(x, y, wake_of(x, y), HUE_SODIUM, 2, 1, halo=2, power=rng.uniform(0.5, 0.85))
    for x in range(712, 806, 3):
        C.rect(x, 58, 2, 3, "6b4512")
        C.light(x, 58, wake_of(x) * 0.9, HUE_COLD, 2, 3, halo=3, power=0.8)
    for x in range(730, 786, 5):
        C.light(x, 28, wake_of(x), HUE_SODIUM, 2, 2, halo=2, power=0.6)
    for (x, y, w, h, kk) in deck_boxes[::3]:
        C.light(x + w // 2, y - 2, wake_of(x), HUE_SODIUM, 1, 1, halo=6, power=0.7)
    for fx, fy in floods:
        C.rect(fx - 2, fy, 4, 2, "ffd46a")
        C.light(fx - 2, fy, wake_of(fx, fy), HUE_SODIUM, 4, 2, halo=10, power=1.0)
    for bx, by in ((10, 176), (994, 150), (752, 0), (170, 306), (830, 306), (440, 263), (560, 263)):
        C.rect(bx - 1, by - 1, 2, 2, "ff4030")
        C.light(bx - 1, by - 1, 0.05, HUE_RED, 2, 2, halo=6, power=1.0)
    for tx, ty in THRUST:
        C.light(tx - 22, ty - 2, 0.02, HUE_COLD, 44, 3, halo=8, power=0.9)
    for lx, ly in LAMPS:
        C.rect(lx - 8, ly + 4, 16, 2, "fff4d0")
        C.light(lx - 8, ly + 4, 0.1, HUE_SODIUM, 16, 2, halo=6, power=1.0)
    C.light(BAY[0] - 20, BAY[1] - 3, 0.98, HUE_COLD, 40, 4, halo=14, power=1.0)
    return C


if __name__ == "__main__":
    rng = np.random.default_rng(482)
    C = paint(rng)
    C.save("hauler")
    print(qpreview([(C, 0, 0)], W, H, "hauler", 2, bg=(10, 12, 24)))

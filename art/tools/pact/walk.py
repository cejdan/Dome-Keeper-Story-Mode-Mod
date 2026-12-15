"""The walk through the city: a long limb road with the places the emissary
shows the keeper. Layers, back to front:
  walk_far   1280 x 360, seamless   giants in the haze         (scroll 0.12)
  walk_mid   2048 x 360, seamless   the city among the trees   (scroll 0.4)
  walk_main  3300 x 420             the road and its places    (1)
  walk_front 2048 x 360, seamless   leaves close to the eye    (1.5)
Places on the road (x, px): data/pact.gd PLACES. (#478)"""
import json
import sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from kit import *
from parts import *

H = 360
GY = 292           # the road's surface
MW, MH = 3300, 420
GATE, BELLS, MARKET, WALL, NEST, WELL = 330, 720, 1200, 1700, 2230, 2850
RUNES = "mods-unpacked/flantor-StoryMode/art/runes/"
# Carved under the wall of names' helmet shelf, in runes (two or three lines):
# the community artist who drew the translators and the bones (#476), and a
# tester. Three lines raise the shelf 8 px to make room.
DEDICATION = ("SPECIAL THANKS TO", "THE CLEAN DUDE -- KAMIKAZE")

_rm = json.load(open(RUNES + "runes.json"))
_ri = np.array(Image.open(RUNES + "runes.png").convert("RGBA"))


def runes(C, text, x, y, when, hue=0.0, power=1.0, halo=2, gap=1):
    """Writes text in the creatures' runes, as light."""
    cw, ch = _rm["cell"]
    for c in text.lower():
        if c in _rm["letters"]:
            i = _rm["letters"][c]["cell"]
            g = _ri[0:ch, i * cw:(i + 1) * cw, 3] > 0
            for yy, xx in zip(*np.nonzero(g)):
                C.light(x + xx, y + yy, when, hue, halo=halo, power=power)
        x += cw + gap
    return x


def rune_width(text, gap=1):
    return len(text) * (_rm["cell"][0] + gap)


def wrap_canvas(C):
    """Folds the overhang of a wider canvas back so it tiles."""
    return C


def far():
    W = 1280
    rng = np.random.default_rng(201)
    C = Canvas(W + 400, H)
    cols = [ramp("3b2061", "42245f", "4d2a66", "5a3069"), ramp("281a4a", "2f1f53", "3a255e", "472c66")]
    for k in (0, 1):
        F = Field(W + 400, H)
        tips = []
        base = [250, 286][k]
        for x in np.arange(60, W + 340, [176, 236][k]) + rng.normal(0, 22, len(np.arange(60, W + 340, [176, 236][k]))):
            r = [15, 24][k] * rng.uniform(0.7, 1.25)
            top = rng.uniform(30, 110)
            pts = [(x + np.sin(j + x) * 5, base + 40 + (top - base - 40) * j / 6.0) for j in range(7)]
            F.stroke(pts, [r * (1.8 if j == 0 else 1.3 if j == 1 else 1.05 - 0.05 * j) for j in range(7)])
            for s in (-1.0, -0.4, 0.4, 1.0):
                grow(F, rng, pts[-1], -np.pi / 2 + s, rng.uniform(40, 66), r * 0.6, 2, tips, up=-0.06, spread=0.75)
        n = C.w
        m = F.mask | below(ridge_line(n, base + 22, 14, 120, rng), H)
        s, _ = mass_shade(m, round_px=10)
        yy = np.mgrid[0:H, 0:n][0]
        C.paint(m, np.clip(s * 0.55 + yy / 700.0, 0, 1), cols[k], 0.8)
        strands(C, rng, tips, 240, 16, 70, lambda x, y: rng.random(), hue=lambda x, y: rng.choice([0.0, 0.1, 0.6, 0.95]), col="#231a42", beads=11, halo=2, power=0.5)
        for _ in range(130):
            x, y = rng.uniform(0, n), rng.uniform(120, base + 20)
            if C.a[int(y), int(x)] > 0:
                C.light(x, y, rng.random(), rng.choice([0.0, 0.0, 0.15, 0.6]), w=1, h=2, halo=4, power=0.75)
    return fold(C, W)


def fold(C, W):
    """The strip past W goes over the start, so the layer repeats."""
    R = Canvas(W, C.h)
    R.rgb[:] = C.rgb[:, :W]
    R.a[:] = C.a[:, :W]
    R.li[:], R.lo[:], R.lh[:] = C.li[:, :W], C.lo[:, :W], C.lh[:, :W]
    e = C.w - W
    # a soft hand-over: the overhang wins on a ragged diagonal near x = 0
    yy, xx = np.mgrid[0:C.h, 0:e]
    keep = (xx < e * 0.5 + 18 * np.sin(yy / 23.0))
    o = C.a[:, W:] > 0
    s = R.a[:, :e] > 0
    take = keep & (o | s)
    for d, k in ((R.rgb, C.rgb), (R.a, C.a), (R.li, C.li), (R.lo, C.lo), (R.lh, C.lh)):
        d[:, :e][take] = k[:, W:][take]
    return R


def mid():
    W = 2048
    rng = np.random.default_rng(331)
    n = W + 420
    C = Canvas(n, H)
    F = Field(n, H)
    tips = []
    trunks = []
    for x in np.arange(70, n - 30, 208):
        x += rng.normal(0, 26)
        r = rng.uniform(17, 30)
        top = rng.uniform(-30, 70)
        pts = [(x + np.sin(j * 0.8 + x) * 7, H + 10 + (top - H - 10) * j / 9.0) for j in range(10)]
        F.stroke(pts, [r * (1.5 if j == 0 else 1.2 if j == 1 else 1.0 - 0.03 * j) for j in range(10)])
        trunks.append((x, r))
        for j in (6, 7, 9):
            s = rng.choice([-1, 1])
            grow(F, rng, pts[j], -np.pi / 2 + s * rng.uniform(0.7, 1.2), rng.uniform(60, 96), r * 0.5, 2, tips, up=-0.1, spread=0.7)
    v = bark(F, rng, (0.5, -0.55, 0.55), streak=0.28)
    C.paint(F.mask, v * 0.82, BARK, 0.9)
    rim = F.mask & ~nd.shift(F.mask, (0, -1), order=0)
    C.rgb[rim] = hexc("352352")
    strands(C, rng, curtains(rng, tips, int(n / 130), 24), int(n / 8), 30, 150, lambda x, y: rng.random(), hue=lambda x, y: [0.0, 0.62, 0.95][int(x / 170) % 3], col="#1f1638", col2="#33214c", beads=8, halo=3, power=0.8)
    # platforms, houses, bridges
    ends = []
    for x, r in trunks:
        for y in np.arange(rng.uniform(262, 285), 90, -rng.uniform(44, 56)):
            if rng.random() < 0.2:
                continue
            w = r * rng.uniform(1.7, 2.3)
            C.rect(x - w, y, w * 2, 2, "#5e3038")
            C.rect(x - w, y + 2, w * 2, 3, "#130f2a")
            for k in range(int(w * 2 / 5)):
                C.rect(x - w + k * 5, y - 4, 1, 4, "#3e2133")
            C.rect(x - w, y - 5, w * 2, 1, "#4b2936")
            for s in (-1, 1):
                if rng.random() < 0.75:
                    rx = rng.uniform(8, 14)
                    pod(C, rng, x + s * w * 0.9, y - rx, rx, rx * rng.uniform(1.0, 1.25), rng.random(), rng.choice([0, 0, 0, 0.15, 0.5]), halo=12)
                lantern(C, x + s * (w + 3), y + 9, rng.random(), 0.0, cord=6, size=2, halo=9)
            C.rect(x - 4, y - 14, 8, 14, "#160f22")
            C.light(x - 3, y - 13, rng.random(), 0.0, w=6, h=12, halo=12)
            ends.append((x, y, w))
    for i in range(len(ends)):
        a = ends[i]
        near = [b for b in ends if 120 < b[0] - a[0] < 300 and abs(b[1] - a[1]) < 46]
        if near and rng.random() < 0.6:
            b = near[rng.integers(len(near))]
            bridge(C, rng, (a[0] + a[2], a[1]), (b[0] - b[2], b[1]), rng.uniform(8, 16), lambda x, y: rng.random())
    for _ in range(26):
        t = tips[rng.integers(len(tips))]
        L = rng.uniform(20, 90)
        x, y = t[0], t[1] + L
        if 40 < y < 230:
            for i in range(int(L)):
                C.px(x, t[1] + i, "#2a1830")
            rx = rng.uniform(7, 13)
            pod(C, rng, x, y + rx, rx, rx * 1.25, rng.random(), rng.choice([0, 0, 0.12, 0.5, 0.85]), halo=13)
    # haze that pushes it back
    yy = np.mgrid[0:H, 0:n][0]
    m = C.a > 0
    hz = np.array(hexc("2d1b4b"), float)
    k = 0.26 + 0.12 * (yy / H)
    C.rgb[m] = (C.rgb * (1 - k[..., None]) + hz * k[..., None])[m]
    return fold(C, W)


def house(C, rng, x, g, rx, ry, when, hue=0.0, side=1, stilts=8, door=True):
    """A gourd house near the eye, standing on the road at (x, g)."""
    cy = g - stilts - ry
    w, h = int(rx * 2 + 40), int(ry * 2 + 70)
    ox, oy = int(x - w / 2), int(cy - ry - 44)
    yy, xx = np.mgrid[0:h, 0:w]
    nx = (xx + 0.5 - (x - ox)) / rx
    ny = (yy + 0.5 - (cy - oy)) / ry
    k = 1.0 - 0.34 * np.clip(-ny, 0, 1) ** 1.6
    q = (nx / k) ** 2 + ny ** 2
    m = q <= 1
    nz = np.sqrt(np.clip(1 - q, 0, 1))
    ang = np.arcsin(np.clip(nx / k, -1, 1))
    rib = np.cos(ang * 9)
    tex = fbm(h, w, 4, 14, rng, 3)
    v = np.clip(nx * -0.42 + ny * -0.30 + nz * 0.62, 0, 1) * 0.58 + rib * 0.055 + (tex - 0.5) * 0.16
    seam = np.abs(ny - 0.18) < 0.02
    P = Canvas(w, h)
    P.paint(m, np.clip(v, 0, 1), POD, 0.9)
    P.flat(m & seam, "#261629")
    P.flat(m & ~nd.binary_erosion(m), "#0a0816")
    # stilts: bent roots under it
    for s in (-0.62, -0.22, 0.22, 0.62):
        for i in range(int(stilts + ry * 0.4)):
            t = i / (stilts + ry * 0.4)
            C.rect(x + s * rx * (1 + 0.25 * t * t), g - stilts - ry * 0.4 + i, 3, 1, "#160f22" if s > 0 else "#261629")
    # thatch
    ch = ry * 0.62
    for i in range(int(ch)):
        t = (i + 1) / ch
        hw = rx * 1.06 * t ** 0.62
        yv = cy - oy - ry - ch * 0.36 + i
        for xv in range(int(x - ox - hw), int(x - ox + hw) + 1):
            f = (xv - (x - ox)) / max(1.0, hw)
            n = ((xv * 7 + int(i / 3) * 5) % 9) / 9.0
            tone = np.clip(0.52 - f * 0.34 + (n - 0.5) * 0.45 + (0.2 if i % 5 == 0 else 0), 0, 0.99)
            P.px(xv, yv, POD[int(tone * 6)])
            if i >= int(ch) - 2 and (xv * 5) % 7 < 3:
                P.px(xv, yv + 2, POD[1])
                P.px(xv, yv + 1, POD[3])
    # a crooked chimney
    if rng.random() < 0.7:
        cx = x - ox + side * rx * 0.45
        P.rect(cx, cy - oy - ry - ch * 0.15 - 12, 5, 14, "#3e2133")
        P.rect(cx, cy - oy - ry - ch * 0.15 - 12, 2, 14, "#5e3038")
        P.rect(cx - 1, cy - oy - ry - ch * 0.15 - 13, 7, 2, "#261629")
    C.over(P, ox, oy)
    if door:
        dx = x - side * rx * 0.12
        dh = ry * 0.86
        dw = max(9, rx * 0.36)
        dy = g - stilts - dh - 1
        C.rect(dx - dw / 2 - 2, dy - 2, dw + 4, dh + 3, "#160f22")
        C.rect(dx - dw / 2 - 1, dy - 1, dw + 2, 1, "#86483f")
        C.rect(dx - dw / 2, dy, dw, dh, "#5e3038")
        C.light(dx - dw / 2, dy, when, hue, w=int(dw), h=int(dh), halo=20)
        # curtain folds dull the doorway
        for j in range(int(dw)):
            if j % 4 in (0, 3):
                xi = int(round(dx - dw / 2)) + j
                y0, y1 = int(round(dy)), int(round(dy + dh))
                C.li[y0:y1, xi] = 0.62
        C.rect(dx - dw / 2 - 3, g - stilts, dw + 6, 2, "#86483f")
        for j in range(int(stilts / 3)):
            C.rect(dx - dw / 2 - 1, g - stilts + 3 + j * 3, dw + 2, 1, "#5e3038")
    for s, yk, rr in ((side * 0.56, -0.05, 0.20), (-side * 0.62, -0.02, 0.16)):
        r = max(2.5, rx * rr * 0.8)
        wx, wy = x + s * rx * 0.95, cy + yk * ry
        R = int(r) + 2
        for j in range(-R, R + 1):
            for i in range(-R, R + 1):
                d = np.hypot(i, j)
                if d <= r + 1.5:
                    C.px(wx + i, wy + j, "#160f22" if d > r else "#5e3038")
        y_, x_ = int(round(wy)), int(round(wx))
        C.light(x_ - int(r * 0.7), y_ - int(r * 0.7), when, hue, w=int(r * 1.4) + 1, h=int(r * 1.4) + 1, halo=15)
        C.li[y_, x_ - int(r):x_ + int(r) + 1] = 0.5
        C.li[y_ - int(r):y_ + int(r) + 1, x_] = 0.5
    lantern(C, x + side * (rx + 5), cy + ry * 0.05, when, hue, cord=int(ry * 0.5), size=3, halo=14)


def road(C, rng):
    """The great limb the road is laid on, and its boards and rails."""
    F = Field(MW, MH)
    pts = [(x, GY + 33 + 3 * np.sin(x / 150.0)) for x in range(-40, MW + 60, 40)]
    F.stroke(pts, [31 + 4 * np.sin(x / 210.0) for x in range(len(pts))])
    for _ in range(40):
        x = rng.uniform(0, MW)
        limb(F, rng, (x, GY + 38), rng.choice([0.35, np.pi - 0.35]) + rng.normal(0, 0.2), rng.uniform(80, 200), rng.uniform(6, 13), 3, 0.3, z=20, up=-0.02)
    tips = []
    for _ in range(26):
        x = rng.uniform(0, MW)
        grow(F, rng, (x, GY + 58), np.pi / 2 + rng.normal(0, 0.5), rng.uniform(24, 44), 5, 1, tips, up=-0.3)
    yy = np.mgrid[0:MH, 0:MW][0]
    v = bark(F, rng, (0.1, -0.8, 0.5), streak=0.34)
    m = F.mask & (yy > GY + 3)
    C.paint(m, v * 0.85, BARK, 0.9)
    strands(C, rng, [(rng.uniform(0, MW), GY + 60, 1, 0, 0) for _ in range(160)], 230, 20, 64, lambda x, y: x / MW, hue=lambda x, y: 0.95, col="#1f1638", beads=9, halo=3, power=0.7, pick=lambda t: True)
    x = 0
    while x < MW:
        w = int(rng.integers(9, 19))
        tone = rng.choice(["#86483f", "#7a4340", "#8f5044", "#6d3b3c"])
        C.rect(x, GY, w, 2, tone)
        C.rect(x, GY, w, 1, "#b45a40" if rng.random() < 0.5 else "#a2543f")
        C.rect(x, GY + 2, w, 3, "#3e2133")
        C.rect(x, GY + 5, w, 2, "#160f22")
        C.rect(x + w - 1, GY, 1, 6, "#261629")
        x += w


def rail(C, rng, x0, x1, when):
    for x in range(int(x0), int(x1), 44):
        C.rect(x, GY - 22, 3, 22, "#3e2133")
        C.rect(x, GY - 22, 1, 22, "#5e3038")
        C.rect(x - 1, GY - 24, 5, 2, "#86483f")
        if x + 44 < x1:
            for i in range(44):
                t = i / 44.0
                y = GY - 20 + 5 * 4 * t * (1 - t)
                C.px(x + 2 + i, y, "#5e3038")
                y2 = GY - 11 + 4 * 4 * t * (1 - t)
                C.px(x + 2 + i, y2, "#3e2133")


def lamp_post(C, x, when, h=64, hue=0.0, side=1):
    for i in range(h):
        C.rect(x + np.sin(i / 14.0) * 1.2, GY - i, 3, 1, "#3e2133")
        C.px(x + np.sin(i / 14.0) * 1.2, GY - i, "#5e3038")
    for i in range(16):
        C.rect(x + side * i, GY - h - 4 * np.sin(i / 16.0 * np.pi * 0.8), 2, 2, "#3e2133")
    lx = x + side * 16
    for i in range(8):
        C.px(lx, GY - h - 2 + i, "#3e2133")
    C.rect(lx - 4, GY - h + 5, 9, 2, "#86483f")
    C.rect(lx - 3, GY - h + 7, 7, 9, "#3e2133")
    C.light(lx - 2, GY - h + 8, when, hue, w=5, h=7, halo=30)
    C.rect(lx - 3, GY - h + 16, 7, 1, "#5e3038")


def gate(C, rng):
    """Two old roots bent together over the road; a line of runes on them."""
    F = Field(MW, MH)
    for s in (-1, 1):
        pts = []
        for j in range(15):
            t = j / 14.0
            a = np.pi * 0.5 * t
            pts.append((GATE + s * 92 * np.cos(a) ** 0.8 + s * 6 * np.sin(t * 9), GY + 12 - 208 * np.sin(a) ** 0.9))
        F.stroke(pts, [17 - 9 * j / 14.0 + (9 if j == 0 else 3 if j == 1 else 0) for j in range(15)], 4 if s > 0 else 0)
        tips = []
        grow(F, rng, pts[9], -np.pi / 2 + s * 0.9, 54, 7, 2, tips, up=0)
        grow(F, rng, pts[12], -np.pi / 2 + s * 0.4, 44, 6, 2, tips, up=0.1)
        strands(C, rng, tips, 26, 16, 60, lambda x, y: x / MW, hue=lambda x, y: 0.62, col="#33214c", beads=6, halo=4, power=0.9)
    yy = np.mgrid[0:MH, 0:MW][0]
    v = bark(F, rng, (-0.4, -0.6, 0.6), streak=0.32)
    C.paint(F.mask & (yy < GY + 1), v, BARK, 0.9)
    # a hanging board with the runes
    txt = "HELLO DIGGER"
    w = rune_width(txt) + 14
    x0, y0 = GATE - w / 2, GY - 172
    for sx in (10, w - 12):
        for i in range(26):
            C.px(x0 + sx, y0 - i, "#5e3038")
    C.rect(x0, y0, w, _rm["cell"][1] + 10, "#261629")
    C.rect(x0, y0, w, 1, "#86483f")
    C.rect(x0, y0 + _rm["cell"][1] + 9, w, 1, "#0a0816")
    runes(C, txt, x0 + 7, y0 + 5, GATE / MW, 0.0, halo=4)
    for s in (-1, 1):
        lantern(C, GATE + s * 70 - 2, GY - 100, GATE / MW, 0.0, cord=22, size=4, halo=24)


def bell_row(C, rng):
    """The frame the bells hang from; the bells themselves are sprites."""
    for x in (BELLS - 190, BELLS - 64, BELLS + 64, BELLS + 190):
        for i in range(150):
            C.rect(x + 2 * np.sin(i / 30.0), GY - i, 5, 1, "#261629")
            C.rect(x + 2 * np.sin(i / 30.0), GY - i, 2, 1, "#5e3038")
        C.rect(x - 6, GY - 4, 17, 4, "#3e2133")
        C.rect(x - 4, GY - 156, 13, 6, "#86483f")
        C.light(x + 1, GY - 162, x / MW, 0.0, w=3, h=4, halo=16)
    for i in range(-200, 201):
        y = GY - 152 + 6 * np.cos(i / 63.0 * np.pi) * 0.5
        C.rect(BELLS + i, y, 1, 4, "#3e2133")
        C.px(BELLS + i, y, "#86483f")


def market(C, rng):
    """Kitchens: awnings, pots on coals, strings of drying things."""
    for k, dx in enumerate((-180, -70, 46, 160)):
        x = MARKET + dx
        hue = [0.0, 0.12, 0.0, 0.2][k]
        house(C, rng, x + 10, GY, [36, 30, 40, 32][k], [34, 30, 38, 33][k], x / MW, hue, side=[1, -1, 1, -1][k], stilts=6)
    for k, dx in enumerate((-124, 0, 108)):
        x = MARKET + dx
        # an awning on poles
        for s in (-26, 26):
            C.rect(x + s, GY - 46, 2, 46, "#3e2133")
        for i in range(-30, 31):
            y = GY - 50 + abs(i) * 0.16
            stripe = (i + 30) // 6 % 2
            for j in range(8):
                C.px(x + i, y + j, ["#8c3f67", "#b45a40"][stripe] if j < 6 else ["#58254b", "#86483f"][stripe])
            if (i % 6) < 4:
                C.px(x + i, y + 8, ["#58254b", "#86483f"][stripe])
        C.rect(x - 24, GY - 14, 48, 3, "#86483f")
        C.rect(x - 24, GY - 11, 48, 11, "#261629")
        for j in range(5):
            C.rect(x - 22 + j * 10, GY - 10, 1, 10, "#3e2133")
        # a pot on coals, bowls
        px = x - 8 + k * 6
        for j in range(8):
            hw = [7, 8, 8, 8, 8, 7, 6, 4][j]
            C.rect(px - hw, GY - 24 + j, hw * 2, 1, "#160f22" if j else "#5e3038")
        C.light(px - 6, GY - 26, x / MW, [0.0, 0.5, 0.95][k], w=12, h=2, halo=14, power=1.0)
        C.light(px - 5, GY - 15, x / MW, 0.1, w=10, h=1, halo=6, power=0.9)
        for b in (-20, 14, 20):
            C.rect(x + b, GY - 17, 5, 3, "#b45a40")
            C.rect(x + b, GY - 17, 5, 1, "#ffce99")
    n = 420
    for i in range(n):
        t = i / n
        x = MARKET - 210 + i
        y = GY - 104 + 22 * 4 * t * (1 - t) - 12 * np.sin(t * 9)
        C.px(x, y, "#3e2133")
        if i % 15 == 5:
            L = rng.integers(4, 12)
            c = rng.choice(["#8c3f67", "#b45a40", "#6e3a6b", "#48669e"])
            C.rect(x - 1, y + 1, 3, L, c)
            C.rect(x - 1, y + 1, 1, L, "#e2929d" if rng.random() < 0.3 else c)
        if i % 30 == 20:
            lantern(C, x, y + 4, x / MW, 0.0, cord=3, size=2, halo=13)


# The wall of names: the story of the horror, and the diggers they kept.
def wall(C, rng):
    w, h = 400, 196
    x0, y0 = WALL - w // 2, GY - h
    yy, xx = np.mgrid[0:MH, 0:MW]
    top = y0 + 26 * ((np.arange(MW) - WALL) / (w / 2.0)) ** 2 + ridge_line(MW, 0, 4, 22, rng)
    m = below(top, MH) & (np.abs(xx - WALL) < w / 2 + 4 * np.sin(yy / 11.0)) & (yy < GY)
    tex = fbm(MH, MW, 7, 22, rng, 4)
    s, d = mass_shade(m, (-0.4, -0.7, 0.5), 9, tex, 4)
    C.paint(m, s * 0.50 + (tex - 0.5) * 0.28 + 0.08, STONE, 0.9)
    C.rgb[m & (d < 1.6)] = hexc("5c3a68")

    def cut(x, y, hue=0.0, p=0.75, halo=2):
        if 0 <= int(y) < MH and 0 <= int(x) < MW and m[int(y), int(x)]:
            C.light(x, y, WALL / MW + 0.02, hue, halo=halo, power=p)

    # the sleeping eye, deep at the bottom, shut; its arms; ten chains
    cx, cy = WALL, y0 + 128
    for a in np.linspace(0, np.pi, 90):
        cut(cx + np.cos(a) * 34, cy + np.sin(a) * 11, 0.55)
    for a in np.linspace(0.15, np.pi - 0.15, 8):
        for r in range(4):
            cut(cx + np.cos(a) * (36 + r), cy + np.sin(a) * (12 + r * 1.6), 0.55, 0.6, 1)
    for i in range(6):
        s = -1 if i < 3 else 1
        k = i % 3
        for j in range(74):
            t = j / 74.0
            x = cx + s * (30 + t * (44 + k * 22))
            y = cy + 4 - t * (14 + k * 24) + np.sin(t * 9 + i) * 5 * t
            cut(x, y, 0.55, 0.62, 1)
            if j % 9 == 4:
                cut(x, y + 3, 0.55, 0.4, 0)
    for i in range(10):
        a = np.pi * (1.06 + 0.88 * i / 9.0)
        p0 = np.array([cx + np.cos(a) * 40, cy + np.sin(a) * 20])
        p1 = np.array([cx + np.cos(a) * 168, cy + 6 + np.sin(a) * 92])
        L = np.hypot(*(p1 - p0))
        for j in range(int(L / 5)):
            q = p0 + (p1 - p0) * (j * 5 / L)
            cut(q[0], q[1], 0.0, 0.85, 1)
            cut(q[0] + 1, q[1], 0.0, 0.85, 1)
            cut(q[0] + 2, q[1] + 1, 0.0, 0.5, 0)
    # the singers along the top: small figures, arms up, notes between them
    for i in range(17):
        x = WALL - 176 + i * 22
        y = top[int(x)] + 15
        H_ = 7 + (i * 5) % 4
        for j in range(H_):
            cut(x, y + j, 0.08, 0.85, 1)
        cut(x - 1, y - 2, 0.08, 1.0, 1)
        cut(x + 1, y - 2, 0.08, 1.0, 1)
        for j in range(4):
            cut(x - 1 - j, y + 3 - j, 0.08, 0.7, 0)
            cut(x + 1 + j, y + 3 - j, 0.08, 0.7, 0)
    # the shelf of helmets: seven diggers, and one empty place (raised 8 px
    # when the dedication under it needs a third line)
    sy = GY - 30 - (8 if len(DEDICATION) > 2 else 0)
    C.rect(WALL - 168, sy, 336, 3, "#86483f")
    C.rect(WALL - 168, sy + 3, 336, 3, "#160f22")
    for i in range(8):
        x = WALL - 147 + i * 42
        for j in range(22):
            hw = 14 if j > 7 else int(np.sqrt(max(0, 1 - ((8 - j) / 9.0) ** 2)) * 14)
            C.rect(x - hw, sy - 22 + j, hw * 2, 1, "#0a0a1a")
        C.rect(x - 14, sy - 1, 28, 1, "#271d45")
        if i < 7:
            helmet(C, x - 2, sy - 1, i)
            C.rect(x + 8, sy - 5, 2, 4, "#ffecd6")
            C.light(x + 8, sy - 7, WALL / MW + 0.03 + i * 0.004, 0.0, w=2, h=2, halo=15)
        else:
            C.rect(x - 8, sy - 2, 16, 1, "#5e3038")
    # a dedication carved under the shelf, in runes, dim amber with no halo,
    # waking with the wall's lamps, each line centred. A " -- " is carved as a
    # short dash (the runes are letters only).
    for k, txt in enumerate(DEDICATION):
        parts = txt.split(" -- ")
        w = sum(rune_width(t) for t in parts) + 24 * (len(parts) - 1)
        x = WALL - w / 2
        y = sy + 7 + k * 10 + (1 if len(DEDICATION) < 3 else 0)
        for j, t in enumerate(parts):
            if j:
                for d in range(6):
                    C.light(x + 8 + d, y + 4, WALL / MW + 0.04, 0.08, power=0.42, halo=0)
                x += 24
            x = runes(C, t, x, y, WALL / MW + 0.04, 0.08, power=0.42, halo=0)


def helmet(C, x, y, i):
    """A digger's helmet: shell, visor, a crack or two."""
    shell = [("#8c3f67", "#58254b", "#bd647d"), ("#6e3a6b", "#3b2061", "#a34f9d"), ("#48669e", "#1e244f", "#bfd7e7")][i % 3]
    r = 8
    for j in range(-r, 5):
        hw = int(np.sqrt(max(0, 1 - (j / (r + 0.5)) ** 2)) * r) if j < 1 else r - 1
        C.rect(x - hw, y - 5 + j, hw * 2, 1, shell[0])
        C.rect(x - hw, y - 5 + j, 2, 1, shell[2])
        C.rect(x + hw - 2, y - 5 + j, 2, 1, shell[1])
    for j in range(-3, 3):
        C.rect(x - 4, y - 5 + j, 10, 1, "#b45a40" if j > 0 else "#e8914d")
    C.rect(x - 3, y - 8, 3, 2, "#ffecd6")
    if i % 2:
        C.line((x + 2, y - 8), (x + 5, y - 3), "#261629")
    if i in (2, 4, 6):
        C.line((x - 6, y - 10), (x - 2, y - 13), shell[1])
    if i == 3:
        for j in range(5):
            C.px(x - 7 + j, y - 1 - (j % 2), "#638f45")


def nest(C, rng):
    """The nursery: woven bowls with warm eggs in them, low lamps."""
    for k, (dx, r) in enumerate(((-165, 34), (-58, 44), (66, 38), (170, 32))):
        x = NEST + dx
        y = GY - 2
        # eggs first, then the bowl's front
        for e in range(int(r / 9)):
            ex = x - r * 0.55 + e * (r * 1.1 / max(1, int(r / 9) - 1))
            er = r * rng.uniform(0.17, 0.23)
            for j in range(int(-er * 1.5), int(er * 1.5)):
                hw = er * np.sqrt(max(0, 1 - (j / (er * 1.5)) ** 2))
                C.rect(ex - hw, y - r * 0.52 + j, hw * 2, 1, "#e2929d" if j < -er * 0.2 else "#bd647d")
                C.rect(ex - hw, y - r * 0.52 + j, 2, 1, "#f7dce2")
            C.light(ex - 1, y - r * 0.52 - 1, x / MW, [0.5, 0.1, 0.9, 0.45][k], w=3, h=4, halo=int(er * 2.4), power=0.85)
        for j in range(int(r * 0.52)):
            t = j / (r * 0.52)
            hw = r * np.sqrt(max(0, 1 - (t * 0.86) ** 2))
            for xv in range(int(x - hw), int(x + hw) + 1):
                n = (xv + j * 2) % 6
                c = ["#5e3038", "#86483f", "#5e3038", "#3e2133", "#261629", "#3e2133"][n]
                if j == 0:
                    c = "#b45a40" if n < 4 else "#86483f"
                C.px(xv, y - r * 0.5 + j, c)
        for _ in range(int(r)):
            a = rng.uniform(0, np.pi * 2)
            ex = x + np.cos(a) * r * 1.02
            C.line((ex, y - r * 0.5 + abs(np.sin(a)) * r * 0.3), (ex + rng.normal(0, 4), y - r * 0.5 - rng.uniform(2, 7)), "#5e3038")
    # a canopy of hoops with low lamps over them
    for i in range(-220, 221):
        y = GY - 128 + 14 * np.cos(i / 55.0 * np.pi)
        C.rect(NEST + i, y, 1, 3, "#3e2133")
        C.px(NEST + i, y, "#86483f")
        if i % 55 == 0:
            for j in range(int(GY - y)) if abs(i) == 220 else []:
                C.rect(NEST + i, y + j, 3, 1, "#3e2133")
            lantern(C, NEST + i, y + 18 + 8 * ((i // 55) % 2), NEST / MW, [0.0, 0.5, 0.95, 0.12][(i // 55) % 4], cord=14, size=3, halo=20)


def well(C, rng):
    """The well of song: rings of steps down to a mouth of light, under the
    great trunk."""
    F = Field(MW, MH)
    tips = []
    for i, (dx, r) in enumerate(((-150, 46), (-62, 64), (40, 70), (150, 56), (240, 60))):
        pts = [(WELL + 60 + dx + np.sin(j * 0.6 + i) * 10, GY + 14 - j * 44) for j in range(9)]
        F.stroke(pts, [r * (1.25 if j == 0 else 1.05 if j == 1 else 0.95 - 0.01 * j) for j in range(9)], [0, 12, 18, 10, 2][i])
    yy = np.mgrid[0:MH, 0:MW][0]
    v = bark(F, rng, (-0.45, -0.4, 0.6), streak=0.36, scale=1.5)
    C.paint(F.mask & (yy < GY), v * 0.66, BARK, 0.9)
    # alcoves with lamps up the trunk
    for k in range(34):
        x = WELL + 60 + rng.uniform(-190, 280)
        y = rng.uniform(10, GY - 90)
        if F.mask[int(y), int(min(MW - 1, x))]:
            C.rect(x - 4, y - 7, 9, 12, "#05060f")
            C.rect(x - 5, y + 5, 11, 2, "#5e3038")
            C.light(x - 2, y - 2, WELL / MW + 0.03, rng.choice([0.0, 0.0, 0.12, 0.6]), w=5, h=6, halo=14)
    # the steps: an ellipse of seats, a rim, and the mouth
    for k in range(5):
        w = 190 - k * 24
        y = GY - 3 - k * 0 + k * 4
        C.rect(WELL - w, GY - 10 + k * 2, w * 2, 2, ["#86483f", "#5e3038", "#86483f", "#5e3038", "#b45a40"][k])
    R = 62
    for j in range(-9, 10):
        hw = R * np.sqrt(max(0, 1 - (j / 9.5) ** 2))
        C.rect(WELL - hw - 5, GY - 6 + j, hw * 2 + 10, 1, "#3b2a58" if j < 0 else "#271d45")
        C.rect(WELL - hw - 5, GY - 6 + j, 3, 1, "#8c5a72")
    for j in range(-7, 8):
        hw = R * np.sqrt(max(0, 1 - (j / 7.5) ** 2))
        C.rect(WELL - hw, GY - 6 + j, hw * 2, 1, "#05060f")
        C.light(WELL - hw * 0.94, GY - 6 + j, WELL / MW + 0.05, 0.8, w=max(1, int(hw * 1.88)), h=1, halo=10, power=0.42 + 0.03 * (j + 7))


def main_layer():
    rng = np.random.default_rng(900)
    C = Canvas(MW, MH)
    wh = lambda x: x / MW
    well(C, rng)
    road(C, rng)
    # back rails everywhere the places don't stand
    for a, b in ((0, 250), (430, 520), (930, 985), (1420, 1490), (1920, 2000), (2470, 2640)):
        rail(C, rng, a, b, wh)
    for x, side in ((150, 1), (478, 1), (952, -1), (1452, 1), (1950, -1), (2500, 1), (2600, 1)):
        lamp_post(C, x, wh(x), 70, 0.0, side)
    house(C, rng, 92, GY, 34, 33, wh(92), 0.0, side=-1, stilts=7)
    bell_row(C, rng)
    market(C, rng)
    wall(C, rng)
    nest(C, rng)
    gate(C, rng)
    # the well again in front of the road's boards
    W2 = Canvas(MW, MH)
    R = 62
    for j in range(-9, 10):
        hw = R * np.sqrt(max(0, 1 - (j / 9.5) ** 2))
        C.rect(WELL - hw - 5, GY + 2 + j, hw * 2 + 10, 1, "#5c3a68" if j < -4 else "#3b2a58" if j < 4 else "#271d45")
        C.rect(WELL - hw - 5, GY + 2 + j, 3, 1, "#8c5a72")
    for j in range(-7, 8):
        hw = R * np.sqrt(max(0, 1 - (j / 7.5) ** 2))
        C.rect(WELL - hw, GY + 2 + j, hw * 2, 1, "#05060f")
        C.light(WELL - hw * 0.94, GY + 2 + j, WELL / MW + 0.05, 0.8, w=max(1, int(hw * 1.88)), h=1, halo=8, power=0.45 + 0.03 * (j + 7))
    return C


def front():
    W = 2048
    rng = np.random.default_rng(64)
    C = Canvas(W + 300, H)
    F = Field(W + 300, H)
    tips = []
    for x in (180, 820, 1500, 2180):
        pts = [(x - 150 + j * 42, -14 + 26 * np.sin(j / 7.0 * np.pi)) for j in range(8)]
        F.stroke(pts, [12 - j * 1.2 for j in range(8)])
        for j in (2, 4, 6):
            grow(F, rng, pts[j], np.pi / 2 + rng.normal(0, 0.5), rng.uniform(26, 46), 5, 1, tips, up=-0.2)
    C.flat(F.mask, "#03040c")
    strands(C, rng, tips, 60, 24, 90, lambda x, y: rng.random(), hue=lambda x, y: 0.95, col="#060714", beads=10, halo=5, power=0.8)
    for x0 in (520, 1180, 1860):
        for _ in range(44):
            x = x0 + rng.normal(0, 46)
            L = rng.uniform(18, 58)
            lean = rng.normal(0, 14)
            for i in range(int(L)):
                t = i / L
                w = 2 if t < 0.5 else 1
                C.rect(x + lean * t * t, H - i, w, 1, "#03040c" if rng.random() < 0.9 else "#0b0a1e")
            if rng.random() < 0.3:
                C.light(x + lean, H - L, rng.random(), 0.95, w=2, h=2, halo=6, power=0.8)
    return fold(C, W)


def bells():
    """Seven bells, biggest first, one strip: 48 px cells, hung from the top."""
    C = Canvas(48 * 7, 72)
    for k in range(7):
        r = 19 - k * 2.0
        cx = 24 + 48 * k
        h = r * 2.1
        for j in range(8):
            C.px(cx, j, "#5e3038")
        C.rect(cx - 2, 7, 5, 4, "#86483f")
        for j in range(int(h)):
            t = j / h
            hw = r * (0.42 + 0.38 * t ** 0.6 + 0.22 * t ** 6)
            for xv in range(int(cx - hw), int(cx + hw) + 1):
                f = (xv - cx) / max(1, hw)
                v = 0.62 - f * 0.45 - abs(f + 0.35) * 0.1
                cols = ["#261629", "#3e2133", "#5e3038", "#86483f", "#b45a40", "#e8914d", "#ffce99"]
                if abs(t - 0.72) < 0.03 or abs(t - 0.22) < 0.03:
                    v -= 0.2
                i = int(np.clip(v + (BAYER[j % 4, xv % 4] - 0.5) * 0.16, 0, 0.99) * 7)
                C.px(xv, 11 + j, cols[i])
        C.rect(cx - r, 11 + h, r * 2 + 1, 2, "#ffce99" if k % 2 == 0 else "#e8914d")
        C.rect(cx - r, 13 + h, r * 2 + 1, 1, "#3e2133")
        C.rect(cx - 1, 13 + h, 3, 4, "#261629")
        C.light(cx - 1, 11 + h * 0.5, k / 7.0, [0.0, 0.1, 0.5, 0.6, 0.85, 1.0, 0.0][k], w=2, h=3, halo=int(r * 0.8), power=0.9)
    return C


from vista import curtains, bridge  # noqa: E402  (shared with the far view)

if __name__ == "__main__":
    out = sys.argv[1]
    fa, mi, ma, fr, be = far(), mid(), main_layer(), front(), bells()
    fa.save("walk_far"); mi.save("walk_mid"); ma.save("walk_main"); fr.save("walk_front"); be.save("walk_bells")
    sk = Canvas(640, 360)
    yy = np.mgrid[0:360, 0:640][0]
    sk.paint(np.ones((360, 640), bool), np.clip(yy / 360.0 * 0.75 + 0.05, 0, 1), SKY)
    for i, cx in enumerate((GATE, BELLS, MARKET, WALL, NEST, WELL)):
        L = int(max(0, min(MW - 640, cx - 320)))
        preview([(sk, 0, 0), (fa, -int(L * 0.12) % 1280 - 1280, 0), (fa, -int(L * 0.12) % 1280, 0), (mi, -int(L * 0.4) % 2048 - 2048, 0), (mi, -int(L * 0.4) % 2048, 0), (ma, -L, 0)], 640, 360, out + "walk_%d.png" % i, 2)

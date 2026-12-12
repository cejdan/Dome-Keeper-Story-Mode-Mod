"""The loadout's "Endings Achieved" icons (#484): one unlabeled icon per Story
Mode win (the failures have none), 32 x 32, real colours, lit from the top
left, shaded in dithered ramps with a dark outline. The loadout draws them at
3x; a locked ending shows <id>_dark.png instead, the icon's solid pixels as a
flat black silhouette (no glow, no beam), so each one is built to read by
its shape alone.

  doom   the escape after releasing the horror: the Halcyon Minerals ship
         blasting off nose up, a tentacle reaching up after it
  saved  the horror defeated: the great eye on its stalk
  quota  Fill Quota: the last crate on the hauler's hook in its beam, heaped
         with minerals, stamped with the company's coin
  pact   Build Communicator: the mast with the three translators, singing

Writes mods-unpacked/flantor-StoryMode/art/endings/<id>.png and <id>_dark.png
and, given a
path, a preview: all four at 6x lit and as silhouettes, then at the loadout's
3x over its background.

Run from the Dome Keeper folder:
  ../tools/art-venv/Scripts/python.exe art/tools/make_ending_icons.py [preview.png]
"""
import math
import os
import sys

from PIL import Image

OUT = "mods-unpacked/flantor-StoryMode/art/endings"
S = 32
SCALE = 3  # as the loadout draws them

INK = (22, 14, 30)
LIGHT = (-0.55, -0.65, 0.52)  # top left, towards the viewer
_ll = math.sqrt(sum(c * c for c in LIGHT))
LIGHT = tuple(c / _ll for c in LIGHT)

# ramps, dark to light
STEEL = [(40, 44, 64), (72, 80, 108), (116, 128, 156), (168, 180, 204), (226, 232, 244)]
STEEL_D = [(30, 30, 46), (54, 58, 82), (88, 96, 126), (128, 140, 170)]
GLASS = [(20, 50, 86), (34, 96, 150), (70, 160, 212), (150, 220, 246), (236, 252, 255)]
FIRE = [(132, 30, 32), (214, 70, 34), (250, 140, 44), (255, 206, 88), (255, 246, 196)]
TENT = [(42, 16, 58), (80, 34, 104), (128, 60, 150), (176, 100, 196), (220, 156, 228)]
SUCK = [(196, 120, 176), (238, 176, 214)]
SEA = [(16, 30, 78), (26, 62, 138), (44, 108, 192), (92, 168, 230), (178, 226, 252)]
LAND = [(24, 56, 40), (40, 98, 56), (78, 150, 70), (136, 198, 92), (206, 236, 140)]
SUN = [(250, 140, 44), (255, 200, 90), (255, 238, 170), (255, 255, 236)]
WOOD = [(58, 32, 24), (100, 60, 36), (148, 96, 54), (196, 138, 78), (232, 184, 116)]
IRON = [(40, 36, 46), (70, 64, 76), (112, 104, 116), (164, 158, 168)]
GOLD = [(110, 62, 20), (170, 116, 34), (226, 170, 50), (252, 218, 104), (255, 250, 206)]
BEAM = [(120, 220, 255), (200, 246, 255)]
RUBY = [(110, 16, 40), (196, 34, 58), (250, 104, 110), (255, 200, 200)]
SAPH = [(18, 34, 110), (40, 80, 200), (100, 150, 250), (210, 230, 255)]
EMER = [(14, 70, 50), (30, 140, 90), (90, 216, 140), (210, 255, 220)]
TEAL = [(18, 70, 92), (40, 140, 170), (110, 216, 232), (220, 252, 255)]
VIOL = [(64, 22, 90), (130, 50, 170), (196, 110, 236), (244, 210, 255)]

BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def tone(ramp, t, x, y):
    """t in 0..1 along the ramp, dithered between neighbouring steps."""
    t = max(0.0, min(1.0, t)) * (len(ramp) - 1)
    i = int(t)
    f = t - i
    if i >= len(ramp) - 1:
        return ramp[-1]
    th = (BAYER[int(y) % 4][int(x) % 4] + 0.5) / 16.0
    # only dither the middle of a step; keep wide flat bands (pixel-art look)
    f = max(0.0, min(1.0, (f - 0.3) / 0.4))
    return ramp[i + 1] if f > th else ramp[i]


def lit(nx, ny, nz):
    return nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]


class Icon:
    def __init__(self):
        self.px = {}        # (x, y) -> (r, g, b, a)
        self.solid = set()  # what gets the outline

    def put(self, x, y, c, solid=True, a=255):
        x, y = int(x), int(y)
        if 0 <= x < S and 0 <= y < S:
            self.px[(x, y)] = (c[0], c[1], c[2], a)
            if solid:
                self.solid.add((x, y))
            else:
                self.solid.discard((x, y))

    def sphere(self, cx, cy, r, colour, sy=1.0):
        """colour(x, y, t, n) -> rgb, t the light on the surface."""
        for y in range(S):
            for x in range(S):
                dx = (x + 0.5 - cx) / r
                dy = (y + 0.5 - cy) / (r * sy)
                d = dx * dx + dy * dy
                if d > 1.0:
                    continue
                nz = math.sqrt(1.0 - d)
                t = 0.5 + 0.62 * lit(dx, dy, nz)
                self.put(x, y, colour(x, y, t, (dx, dy, nz)))

    def tube(self, pts, r0, r1, ramp, suckers=0):
        """A tapering tube along a polyline (a tentacle), shaded round; suckers
        on one side (+1 / -1)."""
        segs = []
        total = 0.0
        for a, b in zip(pts, pts[1:]):
            L = math.dist(a, b)
            segs.append((a, b, total, L))
            total += L
        for y in range(S):
            for x in range(S):
                p = (x + 0.5, y + 0.5)
                best = None
                for a, b, s0, L in segs:
                    vx, vy = b[0] - a[0], b[1] - a[1]
                    u = max(0.0, min(1.0, ((p[0] - a[0]) * vx + (p[1] - a[1]) * vy) / (L * L)))
                    qx, qy = a[0] + vx * u, a[1] + vy * u
                    d = math.dist(p, (qx, qy))
                    if best is None or d < best[0]:
                        side = (vx * (p[1] - a[1]) - vy * (p[0] - a[0])) / L
                        best = (d, (s0 + u * L) / total, side, (vx / L, vy / L))
                d, s, side, (tx, ty) = best
                r = r0 + (r1 - r0) * s
                if d > r:
                    continue
                k = max(-1.0, min(1.0, side / r))
                nx, ny = -ty * k, tx * k
                nz = math.sqrt(max(0.0, 1.0 - k * k))
                t = 0.45 + 0.6 * lit(nx, ny, nz)
                c = tone(ramp, t, x, y)
                if suckers and k * suckers > 0.3 and r > 1.5:
                    ph = (s * total) % 3.0
                    if ph < 1.2:
                        c = SUCK[1] if ph < 0.5 else SUCK[0]
                self.put(x, y, c)

    def outline(self, colour=INK):
        out = []
        for (x, y) in list(self.solid):
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                p = (x + dx, y + dy)
                if p not in self.solid and 0 <= p[0] < S and 0 <= p[1] < S:
                    out.append(p)
        for (x, y) in out:
            self.px[(x, y)] = colour + (255,)
            self.solid.add((x, y))

    def glow(self, cx, cy, r, c, strength=150):
        """Soft light, only where nothing is drawn."""
        for y in range(S):
            for x in range(S):
                d = math.dist((x + 0.5, y + 0.5), (cx, cy)) / r
                if d < 1.0 and (x, y) not in self.px:
                    a = int(strength * (1.0 - d) ** 1.6)
                    if a > 18:
                        self.px[(x, y)] = c + (a,)

    def sparkle(self, x, y, size, c=(255, 250, 220)):
        self.put(x, y, c)
        for i in range(1, size + 1):
            fade = SUN[1] if i == size else c
            for dx, dy in ((i, 0), (-i, 0), (0, i), (0, -i)):
                self.put(x + dx, y + dy, fade)

    def image(self):
        im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        for (x, y), c in self.px.items():
            im.putpixel((x, y), c)
        return im


HULL_R = [(40, 40, 54), (70, 72, 90), (104, 106, 124), (140, 142, 158), (186, 188, 202)]
HULL_D = [(28, 28, 40), (48, 50, 64), (72, 74, 92), (100, 102, 120)]
STRIPE = [(150, 80, 20), (214, 132, 36), (246, 176, 64), (255, 222, 130)]
SCLERA = [(150, 136, 172), (200, 190, 214), (232, 226, 240), (250, 248, 255), (255, 255, 255)]
IRIS = [(120, 36, 10), (196, 84, 16), (244, 140, 28), (255, 196, 70), (255, 236, 160)]
LID = [(30, 14, 46), (52, 28, 78), (84, 50, 118), (122, 84, 160)]

# The Halcyon Minerals pickup vessel in ship space (endgame/ship_art.gd):
# x toward the nose, y down, the hull's middle at the origin.
SH_HULL = [(-116, -22), (-104, -28), (-40, -30), (36, -30), (70, -26), (94, -18), (96, 18), (-100, 20), (-116, 12)]
SH_VISOR = [(94, -18), (112, -10), (121, -2), (124, 4), (118, 12), (106, 17), (96, 18)]
SH_BRIDGE = [(30, -30), (42, -43), (74, -43), (90, -29)]
SH_FIN = [(-112, -24), (-126, -56), (-108, -56), (-86, -29)]
SH_ENG_T = [(-138, -24), (-104, -24), (-102, -17), (-104, -10), (-138, -10)]
SH_ENG_B = [(-138, 2), (-104, 2), (-102, 9), (-104, 16), (-138, 16)]
SH_NOZ_T = [(-147, -27), (-138, -23), (-138, -11), (-147, -7)]
SH_NOZ_B = [(-147, -1), (-138, 3), (-138, 15), (-147, 19)]


def _inside(poly, x, y):
    c = False
    n = len(poly)
    for i in range(n):
        (x1, y1), (x2, y2) = poly[i], poly[(i + 1) % n]
        if (y1 > y) != (y2 > y) and x < x1 + (y - y1) * (x2 - x1) / (y2 - y1):
            c = not c
    return c


def _halcyon(ic, cx, cy, ang, sc, q0=(-11.0, -12.0), fat=1.0):
    """The ship, nose up at ang (radians, screen), sc px per ship unit; (cx, cy)
    on screen is q0 in ship space. Returns ship->screen."""
    ca, sa = math.cos(ang), math.sin(ang)
    ux, uy = (ca, -sa), (sa, ca)   # ship x and y axes on screen

    def to_ship(px, py):
        dx, dy = px - cx, py - cy
        return q0[0] + (dx * ux[0] + dy * ux[1]) / sc, q0[1] + (dx * uy[0] + dy * uy[1]) / (sc * fat)

    def to_screen(qx, qy):
        qx, qy = (qx - q0[0]) * sc, (qy - q0[1]) * sc * fat
        return cx + qx * ux[0] + qy * uy[0], cy + qx * ux[1] + qy * uy[1]

    for y in range(S):
        for x in range(S):
            q = to_ship(x + 0.5, y + 0.5)
            qx, qy = q
            c = None
            # light from the ship's top (ship -y), a little from the nose
            t_hull = 0.78 - (qy + 30) / 50 * 0.62 + qx / 900
            if _inside(SH_NOZ_T, qx, qy) or _inside(SH_NOZ_B, qx, qy):
                c = tone(IRON, 0.55 - (qy + 27) / 60, x, y)
            elif _inside(SH_ENG_T, qx, qy) or _inside(SH_ENG_B, qx, qy):
                c = tone(HULL_D, 0.9 - (qy + 24) / 50, x, y)
            elif _inside(SH_FIN, qx, qy):
                c = tone(HULL_D, 0.75 - (qx + 126) / 80, x, y)
                if math.dist((qx, qy), (-110, -44)) < 6.5:   # the company's badge
                    c = STRIPE[2]
            elif _inside(SH_VISOR, qx, qy):
                c = tone(HULL_R, t_hull + 0.12, x, y)
                if abs((qy + 2) - (qx - 108) * 0.6) < 4.5 and qx < 121:  # its orange slash
                    c = STRIPE[2]
            elif _inside(SH_BRIDGE, qx, qy):
                c = tone(HULL_R, t_hull + 0.1, x, y)
                if -40 < qy < -33 and 46 < qx < 72:
                    c = GLASS[3]  # windows
            elif _inside(SH_HULL, qx, qy):
                c = tone(HULL_R, t_hull, x, y)
                if 2 < qy < 11 and qx < 94:
                    c = tone(STRIPE, 0.8 - (qy - 2) / 16, x, y)  # the orange stripe
            if c is not None:
                ic.put(x, y, c)
    return to_screen


def doom():
    # You Saved Yourself: the Halcyon Minerals ship blasting off, nose up, a
    # tentacle reaching after it.
    ic = Icon()
    ang = math.radians(32)
    sc, fat = 0.104, 1.55
    cx, cy = 17.6, 12.6
    ca, sa = math.cos(ang), math.sin(ang)
    # the burn: out of both nozzles, back along the ship (down-left), one plume
    for y in range(S):
        for x in range(S):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            qx = -11 + (dx * ca - dy * sa) / sc
            qy = -12 + (dx * sa + dy * ca) / (sc * fat)
            back = -147 - qx
            if back < -4 or back > 190:
                continue
            f = max(0.0, back) / 190
            hw = 30 * (1 - f) ** 0.55 + 5 + 4 * math.sin(back * 0.08) * f
            u = abs(qy - 0) / hw
            if u > 1:
                continue
            t = 1.05 - f * 0.85 - u * 0.5
            if t < 0.3:
                continue
            ic.put(x, y, tone(FIRE, t, x, y), solid=f < 0.6)
    _halcyon(ic, cx, cy, ang, sc, fat=fat)
    # the tentacle from the bottom right, reaching up after the ship
    ic.tube([(31.5, 32), (30.0, 27.0), (27.6, 23.6), (24.4, 22.2), (22.0, 20.4)], 3.8, 1.0, TENT, suckers=1)
    for (x, y) in ((1, 20), (8, 30), (3, 31), (12, 29)):  # sparks shed by the burn
        ic.put(x, y, FIRE[3], solid=False)
    ic.outline()
    return ic


def saved():
    # The Planet Is Saved: the great eye, on its stalk, in its violet light.
    ic = Icon()
    ex, ey, rx, ry = 16.0, 11.5, 14.6, 10.2
    ic.glow(ex, ey, 17, (168, 110, 230), 120)
    ic.tube([(15.0, 32), (17.2, 28.5), (16.4, 25.0), (16.0, 20.5)], 4.2, 3.4, TENT, suckers=-1)
    for y in range(S):
        for x in range(S):
            dx, dy = (x + 0.5 - ex) / rx, (y + 0.5 - ey) / ry
            d = math.sqrt(dx * dx + dy * dy)
            if d > 1.0:
                continue
            if d > 0.80:   # the lid: a thick dark rim, lit on its top left
                t = 0.45 + 0.7 * lit(dx, dy, 0.4)
                ic.put(x, y, tone(LID, t, x, y))
                continue
            # the white: a ball, shadowed under the lid's top
            nz = math.sqrt(max(0.0, 1 - (d / 0.8) ** 2))
            t = 0.55 + 0.45 * lit(dx, dy, nz) - (0.35 if dy < -0.55 else 0.0)
            ic.put(x, y, tone(SCLERA, t, x, y))
    # red veins running in from the corners
    veins = [[(4, 9), (6, 10), (8, 10), (9, 11)], [(5, 14), (7, 13), (9, 13)],
             [(28, 10), (26, 10), (24, 11), (23, 11)], [(27, 14), (25, 14), (24, 13)],
             [(7, 6), (8, 7), (9, 8)], [(25, 6), (24, 7), (23, 8)]]
    for v in veins:
        for (x, y) in v:
            ic.put(x, y, (206, 52, 72))
    # the iris: orange, lit, a slit pupil
    icx, icy, ir = 16.0, 11.5, 6.2
    for y in range(S):
        for x in range(S):
            dx, dy = (x + 0.5 - icx) / ir, (y + 0.5 - icy) / ir
            d = dx * dx + dy * dy
            if d > 1.0:
                continue
            nz = math.sqrt(1 - d)
            t = 0.35 + 0.75 * lit(dx, dy, nz) + 0.25 * (1 - math.sqrt(d))
            c = tone(IRIS, t, x, y)
            if math.sqrt(d) > 0.86:
                c = IRIS[0]
            if abs(x + 0.5 - icx) < 1.0 and abs(y + 0.5 - icy) < ir * 0.9:
                c = (14, 6, 12)
            ic.put(x, y, c)
    ic.put(13, 8, IRIS[4])
    ic.put(14, 8, IRIS[4])
    ic.put(13, 9, IRIS[3])
    ic.put(9, 6, (255, 255, 255))   # the white's own shine
    ic.outline()
    return ic


def _gem(ic, x, y, ramp):
    ic.put(x, y - 1, ramp[3])
    ic.put(x, y, ramp[2])
    ic.put(x + 1, y, ramp[1])
    ic.put(x, y + 1, ramp[1])
    ic.put(x + 1, y + 1, ramp[0])


def quota():
    # Quota Fulfilled: the last crate on the hauler's hook, in its beam.
    ic = Icon()
    for y in range(0, 31):  # the beam: a cone of cold light from above
        hw = 4 + y * 0.42
        for x in range(S):
            u = abs(x + 0.5 - 16) / hw
            if u <= 1.0 and ((x + y) % 2 == 0 or u < 0.5):
                a = int(80 + 60 * (1 - u) - y * 1.4)
                ic.put(x, y, BEAM[0] if u > 0.55 else BEAM[1], solid=False, a=max(34, a))
    for y in range(0, 8):  # the cable
        ic.put(15, y, IRON[3] if y % 2 == 0 else IRON[1])
        ic.put(16, y, IRON[2] if y % 2 == 0 else IRON[0])
    for (x, y, c) in ((14, 8, IRON[2]), (15, 8, IRON[3]), (16, 8, IRON[2]), (17, 8, IRON[1]),
                      (13, 9, IRON[3]), (18, 9, IRON[1])):
        ic.put(x, y, c)  # the hook's ring
    for i in range(6):  # slings to the crate's corners
        ic.put(12 - i, 10 + i, IRON[2])
        ic.put(19 + i, 10 + i, IRON[1])
    x0, x1, y_front, y_bot = 5, 27, 18, 30
    for y in range(15, y_front):  # the open top, dark inside
        for x in range(x0 + 1, x1 - 1):
            ic.put(x, y, tone(WOOD, 0.1, x, y))
    heap = [(7, 15, GOLD), (9, 14, RUBY), (11, 13, GOLD), (13, 14, SAPH), (15, 12, EMER),
            (17, 13, GOLD), (19, 14, RUBY), (21, 14, GOLD), (23, 15, SAPH), (12, 16, EMER),
            (16, 15, GOLD), (20, 16, SAPH), (9, 16, GOLD), (24, 16, RUBY), (18, 16, GOLD)]
    for (x, y, ramp) in heap:  # the minerals heaped above the rim
        _gem(ic, x, y, ramp)
    for y in range(y_front, y_bot):
        for x in range(x0, x1):
            u = (x - x0) / (x1 - x0)
            if x in (x0, x0 + 1, x1 - 2, x1 - 1):
                ic.put(x, y, tone(IRON, 0.8 - u * 0.5, x, y))  # corner straps
                continue
            t = 0.78 - u * 0.45 - (0.1 if ((y - y_front) // 4) % 2 else 0.0)
            if (y - y_front) % 4 == 3:
                t -= 0.35  # the gap between planks
            ic.put(x, y, tone(WOOD, t, x, y))
    for x in range(x0, x1):
        ic.put(x, y_front, tone(IRON, 0.9 - (x - x0) / 36, x, y_front))
    for (x, y) in ((x0 + 1, y_front + 2), (x0 + 1, y_bot - 2), (x1 - 2, y_front + 2), (x1 - 2, y_bot - 2)):
        ic.put(x, y, IRON[3])  # rivets
    ccx, ccy = 16, 24  # the company's coin, stamped on the front
    for y in range(ccy - 5, ccy + 6):
        for x in range(ccx - 5, ccx + 6):
            dx, dy = (x + 0.5 - ccx) / 4.9, (y + 0.5 - ccy) / 4.9
            d = dx * dx + dy * dy
            if d <= 1.0:
                if d > 0.55:
                    t = 0.45 + 0.6 * lit(dx, dy, math.sqrt(1 - d))
                else:
                    t = 0.62 - 0.45 * lit(dx, dy, 0.7)  # the sunk face
                ic.put(x, y, tone(GOLD, t, x, y))
    for (x, y) in ((16, 20), (15, 21), (16, 21), (17, 21), (15, 22), (16, 23), (17, 24),
                   (15, 25), (16, 25), (17, 25), (16, 26)):
        ic.put(x, y, GOLD[0])
    ic.put(14, 21, GOLD[4])
    ic.outline()
    return ic


def pact():
    # You Stayed: the communicator's mast and the three translators, singing.
    ic = Icon()
    # the song: arcs, the keeper's blue on the left, the creatures' violet on the right
    for i, r in enumerate((8.0, 11.2, 14.4)):
        for a10 in range(-72, 73, 2):
            a = math.radians(a10)
            fade = 1.0 - abs(a10) / 80.0
            if fade < 0.2 or (a10 // 10 + i) % 5 == 4:
                continue
            y = 10 + r * math.sin(a) * 0.85
            for side, ramp in ((-1, TEAL), (1, VIOL)):
                x = 16 + side * r * math.cos(a) - (1 if side > 0 else 0)
                ic.put(x, y, ramp[3] if fade > 0.75 else ramp[2], solid=False)
    ic.glow(16, 9, 10, (190, 230, 255), 130)
    for y in range(10, 28):  # the mast: a lattice pole
        ic.put(15, y, STEEL[3])
        ic.put(16, y, STEEL[1])
        if y % 3 == 0:
            ic.put(14, y, STEEL[2])
            ic.put(17, y, STEEL_D[1])
    for i in range(6):  # tripod feet
        ic.put(14 - i, 25 + i * 0.9, STEEL[2])
        ic.put(17 + i, 25 + i * 0.9, STEEL_D[2])
    for x in range(7, 25):
        ic.put(x, 30, tone(STEEL_D, 0.85 - (x - 7) / 24, x, 30))
    # three arms carrying the translators
    for (ax, ay, tx, ty, ramp) in ((15, 16, 8, 14, TEAL), (16, 19, 24, 17, VIOL), (15, 22, 9, 22, GOLD)):
        n = max(abs(tx - ax), abs(ty - ay))
        for k in range(n + 1):
            ic.put(ax + (tx - ax) * k / n, ay + (ty - ay) * k / n, STEEL[2])
        for y in range(ty - 3, ty + 4):  # a round housing with a glowing eye
            for x in range(tx - 3, tx + 4):
                dx, dy = (x + 0.5 - (tx + 0.5)) / 2.8, (y + 0.5 - (ty + 0.5)) / 2.8
                d = dx * dx + dy * dy
                if d <= 1.0:
                    ic.put(x, y, tone(STEEL, 0.4 + 0.6 * lit(dx, dy, math.sqrt(1 - d)), x, y))
        ic.put(tx, ty, ramp[2])
        ic.put(tx + 1, ty, ramp[1])
        ic.put(tx, ty + 1, ramp[1])
        ic.put(tx, ty - 1, ramp[3])
    ic.sphere(16, 8.5, 3.8, lambda x, y, t, n: tone(GOLD, t + 0.15, x, y))  # the orb
    ic.put(15, 6, GOLD[4])
    ic.outline()
    return ic


ICONS = [("doom", doom), ("saved", saved), ("quota", quota), ("pact", pact)]


def silhouette(im):
    """The locked icon: every fully opaque pixel black, the rest (glows, the
    beam) gone, so the shape stays crisp."""
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    src, dst = im.load(), out.load()
    for y in range(im.height):
        for x in range(im.width):
            if src[x, y][3] == 255:
                dst[x, y] = (0, 0, 0, 255)
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    ims = []
    for name, fn in ICONS:
        im = fn().image()
        im.save(os.path.join(OUT, name + ".png"))
        silhouette(im).save(os.path.join(OUT, name + "_dark.png"))
        ims.append(im)
    if len(sys.argv) > 1:
        z = 6
        cell = S * z + 12
        w = len(ims) * cell + 12
        sheet = Image.new("RGBA", (w, 2 * cell + 12 + S * SCALE + 40), (40, 36, 48, 255))
        for i, im in enumerate(ims):
            big = im.resize((S * z, S * z), Image.NEAREST)
            sheet.alpha_composite(big, (12 + i * cell, 12))
            sheet.alpha_composite(silhouette(big), (12 + i * cell, 12 + cell))
        strip_y = 2 * cell + 24  # the loadout at 3x: lit / silhouette alternating, over its blue
        sheet.alpha_composite(Image.new("RGBA", (w - 24, S * SCALE + 16), (30, 44, 70, 255)), (12, strip_y - 8))
        for i, im in enumerate(ims):
            small = im.resize((S * SCALE, S * SCALE), Image.NEAREST)
            sheet.alpha_composite(small if i % 2 == 0 else silhouette(small), (40 + i * (S * SCALE + 36), strip_y))
        sheet.save(sys.argv[1])


if __name__ == "__main__":
    main()

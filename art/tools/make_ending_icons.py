"""The loadout's "Endings Achieved" icons (#484): one unlabeled icon per Story
Mode win (the failures have none), 32 x 32, real colours, lit from the top
left, shaded in dithered ramps with a dark outline. The loadout draws them at
3x; a locked ending shows <id>_dark.png instead, the icon's solid pixels as a
flat black silhouette (no glow, no beam), so each one is built to read by
its shape alone.

  doom   the escape after releasing the horror: the ship blasting off, the
         tentacles reaching up after it
  saved  the horror defeated: the planet whole, the dome on its crown, light
         breaking out behind it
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


def _ship(ic, cx, top, glass_y):
    """The Halcyon vessel, nose up: a cone, a rounded hull, a porthole, fins."""
    for j in range(7):  # fins, behind the hull
        w = 1 + j // 2
        for i in range(w):
            ic.put(cx - 4 - i, top + 11 + j, tone(STEEL_D, 0.85 - i * 0.2, cx - 4 - i, top + 11 + j))
            ic.put(cx + 3 + i, top + 11 + j, tone(STEEL_D, 0.35 - i * 0.1, cx + 3 + i, top + 11 + j))
    for y in range(top, top + 18):
        dy = y - top
        hw = 4.0 if dy > 6 else 4.0 * math.sqrt(max(0.0, dy + 0.6) / 6.6)
        for x in range(int(cx - 5), int(cx + 5)):
            u = (x + 0.5 - cx) / max(hw, 0.6)
            if abs(u) > 1.0:
                continue
            nz = math.sqrt(1 - u * u)
            ny = -0.5 if dy <= 6 else 0.0
            t = 0.42 + 0.62 * lit(u, ny, nz)
            c = tone(STEEL_D if dy in (7, 13) else STEEL, t, x, y)  # hull seams
            ic.put(x, y, c)
    for x in range(int(cx - 4), int(cx + 4)):  # the company's red band
        u = (x + 0.5 - cx) / 4.0
        t = 0.45 + 0.6 * lit(u, 0, math.sqrt(max(0, 1 - u * u)))
        ic.put(x, top + 15, tone(RUBY, t, x, top + 15))
        ic.put(x, top + 16, tone(RUBY, t - 0.2, x, top + 16))
    for j, w in enumerate((3, 3, 4)):  # nozzle
        for x in range(int(cx - w), int(cx + w)):
            ic.put(x, top + 18 + j, tone(IRON, 0.75 - abs(x + 0.5 - cx) / 6, x, top + 18 + j))
    for y in range(glass_y - 3, glass_y + 3):  # porthole
        for x in range(int(cx - 3), int(cx + 3)):
            d = math.dist((x + 0.5, y + 0.5), (cx, glass_y))
            if d <= 2.7:
                ic.put(x, y, STEEL_D[1] if d > 1.9 else tone(GLASS, 0.9 - (y - glass_y + 2) * 0.2, x, y))
    ic.put(cx - 1, glass_y - 1, GLASS[4])


def doom():
    # You Saved Yourself: the ship blasting off; the tentacles reaching after it.
    ic = Icon()
    for y in range(20, 32):  # the flame: a long teardrop, white hot at the nozzle
        f = (y - 20) / 11.0
        hw = 3.6 * (1 - f) ** 0.7 + 0.5 * math.sin(y * 1.7) * f
        for x in range(9, 23):
            u = abs(x + 0.5 - 16) / max(hw, 0.01)
            if u > 1.0:
                continue
            t = 1.0 - f * 0.85 - u * 0.45
            ic.put(x, y, tone(FIRE, t, x, y), solid=f < 0.75)
    ic.glow(16, 24, 9, (255, 170, 70), 110)
    _ship(ic, 16, 0, 6)
    # two tentacles from the bottom corners, curling up after the flame
    ic.tube([(0.5, 32), (3.0, 27), (4.5, 22), (7.8, 18.6)], 3.6, 1.0, TENT, suckers=1)
    ic.tube([(31.5, 32), (29.2, 28), (27.8, 24.5), (25.0, 22.2)], 3.1, 0.9, TENT, suckers=-1)
    for (x, y) in ((11, 27), (21, 29), (9, 24), (23, 26)):  # sparks shed by the burn
        ic.put(x, y, FIRE[3], solid=False)
    ic.outline()
    return ic


def _planet_colour(x, y, t, n):
    nx, ny, nz = n
    land = (math.sin(nx * 5.1 + 0.6) + math.sin(ny * 4.3 - 1.1) + math.sin((nx + ny) * 3.7 + 2.0)
            + 0.9 * math.sin(nx * 9 - ny * 7))
    if land > 0.55:
        ramp = LAND
    elif land > 0.3:
        ramp = [SEA[1], SEA[2], SEA[3], SEA[4], SEA[4]]  # the shallows
    else:
        ramp = SEA
    if math.sin(ny * 13 + nx * 3) > 0.93 and t > 0.4:
        return (232, 242, 255)  # cloud streaks
    c = tone(ramp, t, x, y)
    if nz < 0.4 and lit(nx, ny, 0.3) > 0.25:
        c = SEA[4]  # the lit rim of the air
    return c


def saved():
    # The Planet Is Saved: the planet, whole and lit, the dome on its crown.
    ic = Icon()
    cx, cy, r = 16, 19, 9.8
    for k in range(12):  # light breaking out from behind it
        a = k * math.pi / 6 + 0.26
        long_ = 16.5 if k % 2 == 0 else 13.5
        for s10 in range(int(r * 10), int(long_ * 10)):
            s = s10 / 10.0
            x, y = cx + math.cos(a) * s, cy + math.sin(a) * s
            w = (long_ - s) / (long_ - r)
            c = SUN[3] if w > 0.75 else SUN[2] if w > 0.5 else SUN[1] if w > 0.25 else SUN[0]
            ic.put(x, y, c, solid=False)
            if k % 2 == 0 and w > 0.35:  # the main rays are two wide
                ic.put(x - math.sin(a) * 0.9, y + math.cos(a) * 0.9, SUN[1], solid=False)
    ic.glow(cx, cy, 16, (255, 220, 140), 120)
    ic.sphere(cx, cy, r, _planet_colour)
    top = int(cy - r) + 1  # the dome on the crown: steel ring, glass cap
    for y in range(top - 6, top):
        for x in range(10, 22):
            dx, dy = (x + 0.5 - 16) / 5.2, (y + 0.5 - top) / 5.6
            d = dx * dx + dy * dy
            if d <= 1.0:
                t = 0.35 + 0.6 * lit(dx, dy, math.sqrt(1 - d))
                ic.put(x, y, tone(GLASS, t, x, y))
    for x in range(10, 22):
        u = (x + 0.5 - 16) / 6
        ic.put(x, top, tone(STEEL, 0.85 - u * 0.4, x, top))
        ic.put(x, top + 1, tone(STEEL_D, 0.6 - u * 0.4, x, top + 1))
    ic.put(13, top - 4, GLASS[4])
    ic.put(14, top - 5, GLASS[4])
    ic.put(13, top - 3, GLASS[3])
    ic.outline()
    ic.sparkle(4, 5, 2)
    ic.sparkle(28, 8, 1)
    ic.sparkle(27, 29, 1)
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

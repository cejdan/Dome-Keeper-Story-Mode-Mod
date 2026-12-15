"""The company's delivery drone and its crate (#489): the Suit Blaster on
credit. Halcyon's look from Fill Quota's drones (quota/scene_station.gd: the
cleanup robot's dark hull, amber band with dark stripes and "HM" plate, the
cleaner's lamp eye and blinking aerial; hauler.py's greys), small enough to
sit beside the keeper at game zoom. Real colours, pixel by pixel, like the
other in-level props the mod draws (not palette-encoded).

  courier.png     3 x 2 frames of DW x DH: columns are the rotors' spin,
                  row 0 claws shut on the crate, row 1 claws open. Faces left
                  (its eye is on the left); the scene flips it.
  crate.png       3 frames of CW x CH: shut, cracked (light in the crack), burst
                  open (lid off, sides out, the Blaster's glint inside).

The scene (credit/delivery_scene.gd) adds the aerial's blink, the rotor wash,
the beam and the dust. Run from the Dome Keeper folder:
  ../tools/art-venv/Scripts/python.exe art/tools/quota/courier.py
It also writes courier_preview.png (8x, and true size on the game's sky) into
the preview folder (QUOTA_PREVIEW)."""
import os
import numpy as np
from PIL import Image

from qkit import METAL, BRAND, GLASS, FONT3, PREVIEW

OUT = "mods-unpacked/flantor-StoryMode/art/credit/"
DW, DH = 40, 28
CW, CH = 24, 20

OUTL = (5, 6, 10)
DARKSTRIPE = (21, 26, 34)


def hexc(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def rgb(c):
    if isinstance(c, str):
        return hexc(c)
    return tuple(int(v) for v in c[:3])


M = [rgb(c) for c in METAL]   # 0 darkest .. 10 lightest
B = [rgb(c) for c in BRAND]   # 0 .. 5
G = [rgb(c) for c in GLASS]


class Pix:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.a = np.zeros((h, w, 4), np.uint8)

    def px(self, x, y, c, a=255):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.a[y, x, :3] = rgb(c)
            self.a[y, x, 3] = a

    def rect(self, x, y, w, h, c, a=255):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.px(xx, yy, c, a)

    def hline(self, x0, x1, y, c):
        for x in range(min(x0, x1), max(x0, x1) + 1):
            self.px(x, y, c)

    def vline(self, x, y0, y1, c):
        for y in range(min(y0, y1), max(y0, y1) + 1):
            self.px(x, y, c)

    def outline(self):
        """A 1 px dark ring round everything drawn."""
        solid = self.a[:, :, 3] > 0
        ring = np.zeros_like(solid)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ring |= np.roll(np.roll(solid, dy, 0), dx, 1)
        ring &= ~solid
        self.a[ring, :3] = OUTL
        self.a[ring, 3] = 255

    def text3(self, s, x, y, c):
        for ch in s:
            g = FONT3[ch]
            for i in range(15):
                if g[i] == "1":
                    self.px(x + i % 3, y + i // 3, c)
            x += 4


# ---- the drone ----------------------------------------------------------------

def drone(spin, open_claws):
    P = Pix(DW, DH)
    cx = DW // 2
    # rotor booms: a strut out to each side from the shoulders
    for side in (-1, 1):
        hx = cx + side * 13
        P.hline(cx + side * 6, hx, 9, M[5])
        P.hline(cx + side * 6, hx, 10, M[3])
        # the motor pod under the rotor
        P.rect(hx - 2, 7, 5, 5, M[4])
        P.hline(hx - 2, hx + 2, 7, M[7])
        P.px(hx - 2, 8, M[6])
        P.rect(hx - 1, 12, 3, 1, M[2])
        # the shaft and the blades (side view: a bar whose length beats)
        P.vline(hx, 4, 6, M[6])
        half = [8, 4, 1][spin]
        P.hline(hx - half, hx + half, 3, M[8] if spin == 0 else M[6])
        if spin == 1:
            P.hline(hx - 7, hx - 5, 3, M[4])
            P.hline(hx + 5, hx + 7, 3, M[4])
        if spin == 2:
            P.hline(hx - 8, hx - 3, 3, M[3])
            P.hline(hx + 3, hx + 8, 3, M[3])
        P.px(hx, 3, M[9])
    # the hull: a squat rounded box, lit from the top left
    x0, x1, y0, y1 = cx - 9, cx + 8, 6, 18
    for y in range(y0, y1 + 1):
        inset = 2 if y == y0 else (1 if y in (y0 + 1, y1) else 0)
        for x in range(x0 + inset, x1 - inset + 1):
            c = M[5]
            if y <= y0 + 1:
                c = M[8]
            elif y <= y0 + 3:
                c = M[6]
            if x >= x1 - 1 - (1 if y > y0 + 1 else 0):
                c = M[3]
            if y == y1:
                c = M[2]
            P.px(x, y, c)
    # the company band, striped, across the lower hull
    for x in range(x0, x1 + 1):
        for y in (13, 14):
            P.px(x, y, B[4] if y == 13 else B[3])
        if (x - x0) % 4 == 0:
            P.px(x, 14, DARKSTRIPE)
            P.px(x + 1, 13, DARKSTRIPE)
    P.hline(x0 + 1, x1 - 1, 15, B[1])
    # the HM plate on its side, over the band
    P.rect(cx - 3, 7, 9, 6, DARKSTRIPE)
    P.text3("HM", cx - 2, 7, B[4])
    # the lamp eye in front (left)
    P.rect(x0, 9, 2, 3, M[2])
    P.px(x0, 10, G[5])
    P.px(x0 + 1, 10, G[4])
    P.px(x0, 9, G[3])
    # the aerial on top, near the back (its light is the scene's)
    P.vline(cx + 5, 2, 5, M[6])
    P.px(cx + 5, 1, M[3])
    # the claws: two arms from the belly; shut they hook under the crate's
    # rim (the crate hangs at y 21..), open they swing out
    for side in (-1, 1):
        ax = cx + side * 5 - (1 if side < 0 else 0)
        P.vline(ax, 19, 21, M[6])
        P.px(ax + side, 19, M[4])
        if open_claws:
            P.px(ax + side, 22, M[7])
            P.px(ax + side * 2, 23, M[5])
            P.px(ax + side * 2, 24, M[4])
        else:
            P.px(ax, 22, M[7])
            P.px(ax - side, 23, M[7])
            P.px(ax - side, 24, M[5])
    P.outline()
    return P


# ---- the crate -----------------------------------------------------------------

def crate_body(P, x0, y0, w, h, crack=False, glint=False):
    """A shut company crate, w x h, its top left at (x0, y0)."""
    for y in range(y0, y0 + h):
        for x in range(x0, x0 + w):
            edge = x in (x0, x0 + w - 1) or y in (y0, y0 + h - 1)
            c = M[4] if edge else B[3]
            if not edge and y == y0 + 1:
                c = B[4]
            if not edge and x >= x0 + w - 2:
                c = B[2]
            P.px(x, y, c)
    # corner brackets
    for (cx, cy) in ((x0, y0), (x0 + w - 2, y0), (x0, y0 + h - 2), (x0 + w - 2, y0 + h - 2)):
        P.rect(cx, cy, 2, 2, M[7] if cy == y0 else M[5])
    # the dark stripes along the bottom
    for x in range(x0 + 1, x0 + w - 1):
        if (x - x0) % 3 == 0:
            P.px(x, y0 + h - 3, DARKSTRIPE)
            P.px(x + 1, y0 + h - 4, DARKSTRIPE)
    # the HM stencil on a dark plate
    P.rect(x0 + w // 2 - 4, y0 + 3, 9, 7, DARKSTRIPE)
    P.text3("HM", x0 + w // 2 - 3, y0 + 4, B[5])
    # lid seam
    P.hline(x0 + 1, x0 + w - 2, y0 + 2, B[1])
    if crack:
        # a zigzag split down the front, light coming through
        pts = [(x0 + w // 2 - 1, y0 + 2), (x0 + w // 2 + 1, y0 + 5), (x0 + w // 2 - 2, y0 + 8),
               (x0 + w // 2 + 2, y0 + 11), (x0 + w // 2, y0 + h - 1)]
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            n = max(abs(bx - ax), abs(by - ay))
            for i in range(n + 1):
                x = round(ax + (bx - ax) * i / n)
                y = round(ay + (by - ay) * i / n)
                P.px(x, y, G[5])
                P.px(x + 1, y, G[3])


def crate(frame):
    P = Pix(CW, CH)
    w, h = 16, 13
    x0, y0 = (CW - w) // 2, CH - h
    if frame == 0:
        crate_body(P, x0, y0, w, h)
    elif frame == 1:
        crate_body(P, x0, y0 + 0, w, h, crack=True)
        # the lid jumps a pixel
        for x in range(x0, x0 + w):
            P.a[y0 - 1, x] = P.a[y0, x]
            P.a[y0, x] = P.a[y0 + 1, x]
        P.px(x0 + w // 2 - 1, y0 + 1, G[5])
    else:
        # burst: the base and its back wall stay, the front falls open, the
        # lid lies tilted behind, the Blaster's glint in the middle
        by = CH - 4
        P.rect(x0 - 2, by + 1, w + 4, 3, M[4])                 # front panel down flat
        P.hline(x0 - 2, x0 + w + 1, by + 1, B[3])
        for x in range(x0 - 1, x0 + w + 2, 3):
            P.px(x, by + 2, DARKSTRIPE)
        P.rect(x0 + 1, by - 6, w - 2, 7, B[2])                 # back wall, in shadow
        P.hline(x0 + 1, x0 + w - 2, by - 6, B[3])
        # side panels splayed out
        for i in range(5):
            P.px(x0 - 1 - i // 2, by - i, M[5])
            P.px(x0 + w + i // 2, by - i, M[5])
        # the lid, tipped back up behind
        for i in range(w - 2):
            P.px(x0 + 2 + i, by - 9 - (i // 5), B[4] if i % 4 else DARKSTRIPE)
            P.px(x0 + 2 + i, by - 8 - (i // 5), B[2])
        # the suit part inside: a dark barrel with a teal core, and its glint
        P.rect(x0 + w // 2 - 4, by - 3, 8, 3, M[2])
        P.hline(x0 + w // 2 - 4, x0 + w // 2 + 3, by - 3, M[6])
        P.rect(x0 + w // 2 - 1, by - 2, 2, 1, G[5])
        P.px(x0 + w // 2 + 4, by - 2, M[7])
        for d in range(1, 4):
            P.px(x0 + w // 2, by - 4 - d, (255, 250, 220) if d < 3 else G[5])
        P.px(x0 + w // 2 - 1, by - 5, G[4])
        P.px(x0 + w // 2 + 1, by - 5, G[4])
    P.outline()
    return P


def sheet(frames, cols, fw, fh):
    rows = (len(frames) + cols - 1) // cols
    out = np.zeros((rows * fh, cols * fw, 4), np.uint8)
    for i, f in enumerate(frames):
        r, c = divmod(i, cols)
        out[r * fh:(r + 1) * fh, c * fw:(c + 1) * fw] = f.a
    return out


def save(arr, name):
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(arr, "RGBA").save(OUT + name + ".png", optimize=True)
    print(OUT + name + ".png", arr.shape[1], "x", arr.shape[0])


def main():
    drones = [drone(s, o) for o in (False, True) for s in range(3)]
    crates = [crate(f) for f in range(3)]
    d = sheet(drones, 3, DW, DH)
    c = sheet(crates, 3, CW, CH)
    save(d, "courier")
    save(c, "crate")
    # preview: 8x of each, and the drone carrying the crate at true size and 3x on a dusk sky
    pv = Image.new("RGBA", (DW * 3 * 8 + 16, DH * 2 * 8 + CH * 8 + 120), (24, 22, 34, 255))
    pv.alpha_composite(Image.fromarray(d).resize((DW * 3 * 8, DH * 2 * 8), 0), (8, 8))
    pv.alpha_composite(Image.fromarray(c).resize((CW * 3 * 8, CH * 8), 0), (8, DH * 2 * 8 + 16))
    combo = Image.new("RGBA", (DW, DH + CH - 6), (0, 0, 0, 0))
    combo.alpha_composite(Image.fromarray(c[:, :CW]), ((DW - CW) // 2, DH - 8))
    combo.alpha_composite(Image.fromarray(d[:DH, :DW]), (0, 0))
    y = DH * 2 * 8 + CH * 8 + 30
    pv.alpha_composite(combo, (CW * 3 * 8 + 40, y))
    pv.alpha_composite(combo.resize((combo.width * 3, combo.height * 3), 0), (CW * 3 * 8 + 100, y - 20))
    pv.save(PREVIEW + "courier_preview.png")
    print(PREVIEW + "courier_preview.png")


if __name__ == "__main__":
    main()

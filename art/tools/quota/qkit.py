"""Shared bits for Fill Quota's ending art (#482), on the pact's painting kit
(art/tools/pact/kit.py): Halcyon's metal and paint ramps, polygon masks, the
ship's lettering (5 x 7 and 3 x 5), plates, rivets and grime.

Every script here writes to mods-unpacked/flantor-StoryMode/art/quota/ and is
run from the Dome Keeper folder: python art/tools/quota/<script>.py"""
import os
import sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "pact"))
import kit  # noqa: E402
from kit import *  # noqa: E402,F401

kit.OUT = "mods-unpacked/flantor-StoryMode/art/quota/"
OUT = kit.OUT
# Previews for checking by eye (not shipped): QUOTA_PREVIEW or the temp folder.
PREVIEW = os.environ.get("QUOTA_PREVIEW", os.path.join(os.environ.get("TEMP", "/tmp"), "quota_preview")) + "/"
os.makedirs(PREVIEW, exist_ok=True)

# Halcyon's greys (endgame data/ship.gd HULL, HULL_MID, HULL_DARK, OUTLINE), dark to light.
METAL = ramp("07080d", "0d1017", "151a22", "1d232d", "262d39", "343c48", "46505e", "5f6b78", "76828f", "8a96a3", "a9b3bd")
# Halcyon yellow (BRAND, BRAND_DARK).
BRAND = ramp("3a240a", "6b4512", "a8721c", "d9951f", "f2b632", "ffd46a")
RUST = ramp("1a0d0c", "2e1512", "4a2018", "6b2e1c", "8f4422", "b0612e")
TEAL = ramp("0a1418", "12232a", "1c3640", "2a4f58", "3e6f73", "5e938c")
GLASS = ramp("0a1a24", "123042", "1d4a63", "2a5a74", "3f84a0", "7fe0ff")
FLESH = ramp("140a12", "2a1220", "45192c", "6a2238", "8f3346", "b9505a")
SKY_NIGHT = ramp("04040a", "07080f", "0a0c18", "0f1124", "151530", "1d1a3c", "2a1f4a")

HUE_AMBER, HUE_ROSE, HUE_TEAL = 0.0, 0.5, 1.0


def poly_mask(w, h, pts):
    im = Image.new("L", (w, h), 0)
    ImageDraw.Draw(im).polygon([(float(x), float(y)) for x, y in pts], fill=255)
    return np.array(im) > 127


def ellipse_mask(w, h, cx, cy, rx, ry):
    yy, xx = np.mgrid[0:h, 0:w]
    return ((xx + 0.5 - cx) / rx) ** 2 + ((yy + 0.5 - cy) / ry) ** 2 <= 1.0


def rect_mask(w, h, x, y, rw, rh):
    m = np.zeros((h, w), bool)
    m[max(0, int(y)):max(0, int(y + rh)), max(0, int(x)):max(0, int(x + rw))] = True
    return m


def outline_of(mask):
    """The ring of pixels just outside a mask."""
    return nd.binary_dilation(mask) & ~mask


def edge_of(mask):
    """The ring of pixels just inside a mask."""
    return mask & ~nd.binary_erosion(mask)


def lit(mask, light=(-0.35, -0.9, 0.45), round_px=16.0, tex=None, tex_amt=0.0):
    s, _ = mass_shade(mask, light, round_px, tex, tex_amt)
    return s


FONT5 = {
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
    "C": ["01111", "10000", "10000", "10000", "10000", "10000", "01111"],
    "D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
    "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    "F": ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
    "G": ["01111", "10000", "10000", "10011", "10001", "10001", "01111"],
    "H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
    "I": ["11111", "00100", "00100", "00100", "00100", "00100", "11111"],
    "K": ["10001", "10010", "10100", "11000", "10100", "10010", "10001"],
    "L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
    "M": ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
    "N": ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
    "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    "P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
    "Q": ["01110", "10001", "10001", "10001", "10101", "10010", "01101"],
    "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
    "S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
    "T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
    "U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
    "V": ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
    "W": ["10001", "10001", "10001", "10101", "10101", "11011", "10001"],
    "Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
    "0": ["01110", "10011", "10101", "10101", "10101", "11001", "01110"],
    "1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
    "2": ["01110", "10001", "00001", "00110", "01000", "10000", "11111"],
    "3": ["11110", "00001", "00001", "01110", "00001", "00001", "11110"],
    "4": ["10010", "10010", "10010", "11111", "00010", "00010", "00010"],
    "5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
    "6": ["01110", "10000", "11110", "10001", "10001", "10001", "01110"],
    "7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
    "8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
    "9": ["01110", "10001", "10001", "01111", "00001", "00001", "01110"],
    "-": ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
    ".": ["00000", "00000", "00000", "00000", "00000", "00000", "00100"],
    "!": ["00100", "00100", "00100", "00100", "00100", "00000", "00100"],
    ",": ["00000", "00000", "00000", "00000", "00000", "00100", "01000"],
    "'": ["00100", "00100", "00000", "00000", "00000", "00000", "00000"],
    " ": ["00000"] * 7,
}

FONT3 = {
    "A": "010101111101101", "B": "110101110101110", "C": "011100100100011", "D": "110101101101110",
    "E": "111100110100111", "F": "111100110100100", "G": "011100101101011", "H": "101101111101101",
    "I": "111010010010111", "J": "001001001101010", "K": "101101110101101", "L": "100100100100111",
    "M": "101111111101101", "N": "110101101101101", "O": "010101101101010", "P": "110101110100100",
    "Q": "010101101110011", "R": "110101110101101", "S": "011100010001110", "T": "111010010010010",
    "U": "101101101101111", "V": "101101101101010", "W": "101101111111101", "X": "101101010101101",
    "Y": "101101010010010", "Z": "111001010100111",
    "0": "111101101101111", "1": "010110010010111", "2": "110001010100111", "3": "110001010001110",
    "4": "101101111001001", "5": "111100110001110", "6": "011100111101111", "7": "111001010010010",
    "8": "111101111101111", "9": "111101111001110",
    "$": "011110010011110", ",": "000000000010100", ".": "000000000000010", ":": "000010000010000",
    "!": "010010010000010", "?": "110001010000010", "-": "000000111000000", "/": "001001010100100",
    "%": "101001010100101", "'": "010010000000000", " ": "000000000000000", "#": "101111101111101",
}


def text5_w(s, k=1):
    return (len(s) * 6 - 1) * k


def text5(C, s, x, y, col, k=1, shadow=None):
    for ch in s.upper():
        g = FONT5.get(ch, FONT5[" "])
        for r, row in enumerate(g):
            for c, b in enumerate(row):
                if b == "1":
                    if shadow is not None:
                        C.rect(x + c * k + k, y + r * k + k, k, k, shadow)
                    C.rect(x + c * k, y + r * k, k, k, col)
        x += 6 * k


def text3_w(s, k=1):
    return (len(s) * 4 - 1) * k


def text3(C, s, x, y, col, k=1):
    for ch in s.upper():
        g = FONT3.get(ch, FONT3[" "])
        for i in range(15):
            if g[i] == "1":
                C.rect(x + (i % 3) * k, y + (i // 3) * k, k, k, col)
        x += 4 * k


def rivets(C, mask, step, rng, col_hi, col_lo, inset=3):
    """A rivet every `step` px along each edge of a mask, a little in."""
    e = edge_of(nd.binary_erosion(mask, iterations=inset))
    ys, xs = np.nonzero(e)
    for y, x in zip(ys, xs):
        if (x + y * 7) % step == 0:
            C.px(x, y, col_lo)
            C.px(x - 1, y - 1, col_hi)


def grime(h, w, rng, amount=0.18, streak=True):
    """Dark weathering: blotches, and streaks running down."""
    g = fbm(h, w, 18, 26, rng, 4)
    g = np.clip((g - 0.45) * 2.2, 0, 1) * amount
    if streak:
        s = fbm(h, w, 60, 2.2, rng, 2)
        g += np.clip((s - 0.55) * 2.5, 0, 1) * amount * 0.8
    return g


def save_png(rgba, name):
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(rgba.astype(np.uint8), "RGBA").save(OUT + name + ".png", optimize=True)
    print(name, rgba.shape[1], "x", rgba.shape[0])


# What quota/shaders/qlights.gdshader does: hue 0 sodium, 0.5 warning red, 1 cold.
SODIUM, RED, COLD = np.array([1.0, 0.62, 0.26]), np.array([1.0, 0.16, 0.12]), np.array([0.62, 0.92, 1.0])
HUE_SODIUM, HUE_RED, HUE_COLD = 0.0, 0.5, 1.0


def qlight_rgb(li, hue):
    h = hue[..., None]
    c = np.where(h < 0.5, SODIUM + (RED - SODIUM) * h * 2, RED + (COLD - RED) * (h - 0.5) * 2)
    hot = np.clip((li - 0.75) * 4, 0, 1)[..., None]
    c = c + (np.array([1.0, 0.97, 0.9]) - c) * hot * 0.7
    return c * li[..., None]


def qpreview(layers, w, h, name, scale=2, on=1.0, bg=(0, 0, 0)):
    """Composites [(canvas, x, y), ...] with every light lit, into PREVIEW."""
    out = np.zeros((h, w, 3))
    out[:] = bg
    for c, ox, oy in layers:
        sx, sy = max(0, -ox), max(0, -oy)
        x0, y0 = max(0, ox), max(0, oy)
        cw, ch = min(w - x0, c.w - sx), min(h - y0, c.h - sy)
        if cw <= 0 or ch <= 0:
            continue
        s = (slice(sy, sy + ch), slice(sx, sx + cw))
        d = (slice(y0, y0 + ch), slice(x0, x0 + cw))
        a = c.a[s][..., None]
        out[d] = out[d] * (1 - a) + c.rgb[s] * a
        out[d] = out[d] + qlight_rgb(c.li[s], c.lh[s]) * 255 * on * (1 - out[d] / 255 * 0.5)
    im = Image.fromarray(out.clip(0, 255).astype(np.uint8))
    im.resize((w * scale, h * scale), 0).save(PREVIEW + name + ".png")
    return PREVIEW + name + ".png"


# ---- light: haze and lamp shafts (station.py) -----------------------------------

def glow_area(C, value, when, hue):
    """Broad light: haze, the furnace's spill. value: per-pixel 0..1."""
    m = value > C.li
    m &= value > 0.015
    C.li[m] = value[m]
    C.lo[m] = when
    C.lh[m] = hue


def glow_rect(C, x, y, w, h, v, when, hue):
    sl = (slice(max(0, y), max(0, y + h)), slice(max(0, x), max(0, x + w)))
    b = C.li[sl]
    m = b < v
    b[m] = v
    C.lo[sl][m] = when
    C.lh[sl][m] = hue


def shaft(C, x, y, spread, length, power, when, hue, yy, xx):
    """A cone of light down through the haze, from a lamp at (x, y)."""
    u = (yy - y) / float(length)
    half = 3 + u * spread
    inside = (u >= 0) & (u <= 1) & (np.abs(xx - x) <= half)
    v = np.where(inside, power * (1 - u) ** 1.3 * (1 - (np.abs(xx - x) / np.maximum(half, 1)) ** 2), 0)
    v = np.floor(v * 24 + bayer(C.h, C.w) * 0.9) / 24.0
    glow_area(C, v, when, hue)

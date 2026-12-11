"""Painting kit for the Build Communicator ending's art (#478).

Everything is painted into plain numpy arrays at the game's pixel size and
saved as two kinds of PNG:

  <name>.png        the layer's colours, from fixed ramps with ordered dither
  <name>_l.png      its lights, one lantern or window per patch:
                    R  how bright (core 255, a stepped halo around it)
                    G  when it wakes, 0..255 along the waking wave
                    B  its hue, 0 amber .. 128 rose .. 255 teal
                    A  0 where there is no light
The shader (pact/shaders/lights.gdshader) turns the second into light.
"""
import os
import numpy as np
from PIL import Image
from scipy import ndimage as nd

OUT = "mods-unpacked/flantor-StoryMode/art/pact/"

BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], float) / 16.0 + 1 / 32.0


def hexc(s):
    s = s.lstrip("#")
    return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4))


def ramp(*cols):
    return np.array([hexc(c) for c in cols], float)


def bayer(h, w):
    return np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]


def quant(v, n, dither=1.0):
    """v in 0..1 to a ramp index 0..n-1, with ordered dither between steps."""
    h, w = v.shape
    x = np.clip(v, 0, 1) * (n - 1)
    return np.clip(np.floor(x + 0.5 + (bayer(h, w) - 0.5) * dither), 0, n - 1).astype(int)


def noise(h, w, sy, sx, rng, wrap=False):
    """Smooth value noise, features about sy x sx px. wrap: seamless in x."""
    gh, gw = int(h / sy) + 3, max(2, int(round(w / sx)))
    g = rng.random((gh, gw))
    if wrap:
        g = np.concatenate([g, g, g], 1)
    else:
        g = rng.random((gh, gw + 3))
    y = np.arange(h) / sy
    x = np.arange(w) * (gw / w) + (gw if wrap else 0) + 0.0
    yy, xx = np.meshgrid(y, x, indexing="ij")
    return nd.map_coordinates(g, [yy, xx], order=3, mode="nearest")


def fbm(h, w, sy, sx, rng, octaves=4, wrap=False):
    out = np.zeros((h, w))
    a, tot = 1.0, 0.0
    for o in range(octaves):
        out += a * noise(h, w, max(1.5, sy / 2 ** o), max(1.5, sx / 2 ** o), rng, wrap)
        tot += a
        a *= 0.5
    return out / tot


class Field:
    """A heap of round-sided limbs: for each pixel the height of the nearest
    surface, so the whole thing can be lit like a solid."""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.z = np.full((h, w), -1e9)
        self.mask = np.zeros((h, w), bool)
        self.u = np.zeros((h, w))      # across the limb, -1..1
        self.v = np.zeros((h, w))      # along it, px
        self.r = np.ones((h, w))

    def stroke(self, pts, rads, z=0.0, v0=0.0):
        """A tapered round limb along pts."""
        pts = np.asarray(pts, float)
        v = v0
        for i in range(len(pts) - 1):
            a, b = pts[i], pts[i + 1]
            ra, rb = rads[i], rads[i + 1]
            R = max(ra, rb) + 1
            x0, x1 = int(max(0, min(a[0], b[0]) - R)), int(min(self.w, max(a[0], b[0]) + R + 2))
            y0, y1 = int(max(0, min(a[1], b[1]) - R)), int(min(self.h, max(a[1], b[1]) + R + 2))
            d = b - a
            L = float(np.hypot(*d))
            if x1 <= x0 or y1 <= y0 or L < 1e-6:
                v += L
                continue
            yy, xx = np.mgrid[y0:y1, x0:x1]
            px, py = xx + 0.5 - a[0], yy + 0.5 - a[1]
            t = np.clip((px * d[0] + py * d[1]) / L ** 2, 0, 1)
            qx, qy = px - t * d[0], py - t * d[1]
            dist = np.hypot(qx, qy)
            rr = ra + (rb - ra) * t
            m = dist <= rr
            side = np.sign(d[0] * py - d[1] * px)
            hz = z + np.sqrt(np.maximum(0, rr ** 2 - dist ** 2))
            zz = self.z[y0:y1, x0:x1]
            m &= hz > zz
            zz[m] = hz[m]
            self.mask[y0:y1, x0:x1][m] = True
            self.u[y0:y1, x0:x1][m] = (side * dist / np.maximum(rr, 0.5))[m]
            self.v[y0:y1, x0:x1][m] = (v + t * L)[m]
            self.r[y0:y1, x0:x1][m] = rr[m]
            v += L
        return v

    def blob(self, x, y, rx, ry, z=0.0):
        R = max(rx, ry) + 2
        x0, x1 = int(max(0, x - R)), int(min(self.w, x + R + 1))
        y0, y1 = int(max(0, y - R)), int(min(self.h, y + R + 1))
        if x1 <= x0 or y1 <= y0:
            return
        yy, xx = np.mgrid[y0:y1, x0:x1]
        q = ((xx + 0.5 - x) / rx) ** 2 + ((yy + 0.5 - y) / ry) ** 2
        hz = z + np.sqrt(np.maximum(0, 1 - q)) * min(rx, ry)
        zz = self.z[y0:y1, x0:x1]
        m = (q <= 1) & (hz > zz)
        zz[m] = hz[m]
        self.mask[y0:y1, x0:x1][m] = True
        self.u[y0:y1, x0:x1][m] = ((xx + 0.5 - x) / rx)[m]
        self.v[y0:y1, x0:x1][m] = (yy - y)[m]
        self.r[y0:y1, x0:x1][m] = min(rx, ry)

    def shade(self, light=(-0.5, -0.6, 0.6), smooth=1.0):
        z = np.where(self.mask, self.z, np.nan)
        low = np.nanmin(z) if self.mask.any() else 0
        z = np.where(self.mask, self.z, low)
        if smooth:
            zs = nd.gaussian_filter(z, smooth)
            z = np.where(self.mask, zs, z)
        gy, gx = np.gradient(z)
        n = np.stack([-gx, -gy, np.ones_like(gx)], -1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        l = np.array(light, float)
        l /= np.linalg.norm(l)
        return np.clip((n * l).sum(-1), 0, 1)


def mass_shade(mask, light=(-0.5, -0.7, 0.5), round_px=14.0, tex=None, tex_amt=0.0):
    """Lights a flat silhouette as if it bulged out of the page."""
    d = nd.distance_transform_edt(np.pad(mask, 1))[1:-1, 1:-1]
    z = np.sqrt(np.clip(1 - (1 - np.minimum(d, round_px) / round_px) ** 2, 0, 1)) * round_px
    if tex is not None:
        z = z + tex * tex_amt
    z = nd.gaussian_filter(z, 0.8)
    gy, gx = np.gradient(z)
    n = np.stack([-gx, -gy, np.ones_like(gx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    l = np.array(light, float)
    l /= np.linalg.norm(l)
    return np.clip((n * l).sum(-1), 0, 1), d


class Canvas:
    def __init__(self, w, h, fill=None):
        self.w, self.h = w, h
        self.rgb = np.zeros((h, w, 3))
        self.a = np.zeros((h, w))
        if fill is not None:
            self.rgb[:] = hexc(fill)
            self.a[:] = 1
        self.li = np.zeros((h, w))     # light: brightness
        self.lo = np.zeros((h, w))     # when it wakes
        self.lh = np.zeros((h, w))     # hue

    def paint(self, mask, v, cols, dither=1.0):
        idx = quant(v, len(cols), dither)
        c = cols[idx]
        self.rgb[mask] = c[mask]
        self.a[mask] = 1

    def flat(self, mask, col):
        self.rgb[mask] = hexc(col) if isinstance(col, str) else col
        self.a[mask] = 1

    def px(self, x, y, col):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h:
            self.rgb[y, x] = hexc(col) if isinstance(col, str) else col
            self.a[y, x] = 1

    def rect(self, x, y, w, h, col):
        x, y = int(round(x)), int(round(y))
        x0, y0 = max(0, x), max(0, y)
        x1, y1 = min(self.w, x + int(w)), min(self.h, y + int(h))
        if x1 > x0 and y1 > y0:
            self.rgb[y0:y1, x0:x1] = hexc(col) if isinstance(col, str) else col
            self.a[y0:y1, x0:x1] = 1

    def line(self, a, b, col):
        n = int(max(abs(b[0] - a[0]), abs(b[1] - a[1]))) + 1
        for i in range(n + 1):
            t = i / n
            self.px(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, col)

    def light(self, x, y, when, hue=0.0, w=1, h=1, halo=7, power=1.0):
        """A lamp: a w x h core and a stepped round halo."""
        x, y = int(round(x)), int(round(y))
        R = int(halo)
        x0, x1 = max(0, x - R), min(self.w, x + w + R)
        y0, y1 = max(0, y - R), min(self.h, y + h + R)
        if x1 <= x0 or y1 <= y0:
            return
        yy, xx = np.mgrid[y0:y1, x0:x1]
        dx = np.maximum(np.maximum(x - xx, xx - (x + w - 1)), 0)
        dy = np.maximum(np.maximum(y - yy, yy - (y + h - 1)), 0)
        d = np.hypot(dx, dy)
        g = np.zeros_like(d)
        if R > 0:
            f = np.clip(1 - d / (R + 0.5), 0, 1) ** 1.7 * 0.5
            g = np.floor(f * 12 + bayer(y1 - y0, x1 - x0) * 0.9) / 12.0
        g[d <= 0] = 1.0
        g *= power
        b = self.li[y0:y1, x0:x1]
        m = g > b
        b[m] = g[m]
        self.lo[y0:y1, x0:x1][m] = np.clip(when, 0, 1)
        self.lh[y0:y1, x0:x1][m] = np.clip(hue, 0, 1)

    def over(self, other, ox=0, oy=0):
        h, w = other.h, other.w
        x0, y0 = max(0, ox), max(0, oy)
        x1, y1 = min(self.w, ox + w), min(self.h, oy + h)
        if x1 <= x0 or y1 <= y0:
            return
        s = (slice(y0 - oy, y1 - oy), slice(x0 - ox, x1 - ox))
        d = (slice(y0, y1), slice(x0, x1))
        m = other.a[s] > 0
        self.rgb[d][m] = other.rgb[s][m]
        self.a[d][m] = 1
        # what is behind a solid thing no longer shines through it
        self.li[d][m] = other.li[s][m]
        self.lo[d][m] = other.lo[s][m]
        self.lh[d][m] = other.lh[s][m]
        m2 = (other.li[s] > self.li[d])
        self.li[d][m2] = other.li[s][m2]
        self.lo[d][m2] = other.lo[s][m2]
        self.lh[d][m2] = other.lh[s][m2]

    def save(self, name, lights=True):
        os.makedirs(OUT, exist_ok=True)
        im = np.dstack([self.rgb, self.a * 255]).clip(0, 255).astype(np.uint8)
        im[self.a <= 0] = 0
        Image.fromarray(im, "RGBA").save(OUT + name + ".png", optimize=True)
        if lights and self.li.max() > 0:
            on = self.li > 0.02
            l = np.dstack([self.li * 255, self.lo * 255, self.lh * 255, on * 255.0]).clip(0, 255).astype(np.uint8)
            l[~on] = 0
            Image.fromarray(l, "RGBA").save(OUT + name + "_l.png", optimize=True)
        print(name, self.w, "x", self.h, "lights" if lights and self.li.max() > 0 else "")


AMBER, ROSE, TEAL = np.array([1.0, 0.68, 0.32]), np.array([1.0, 0.42, 0.55]), np.array([0.40, 0.85, 0.95])


def light_rgb(li, hue):
    """What the shader does, for previews."""
    h = hue[..., None]
    c = np.where(h < 0.5, AMBER + (ROSE - AMBER) * h * 2, ROSE + (TEAL - ROSE) * (h - 0.5) * 2)
    hot = np.clip((li - 0.75) * 4, 0, 1)[..., None]
    c = c + (np.array([1.0, 0.95, 0.82]) - c) * hot * 0.75
    return c * li[..., None]


def preview(layers, w, h, path, scale=2, on=1.0):
    """Composites [(canvas, x, y), ...] with every light lit."""
    out = np.zeros((h, w, 3))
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
        out[d] = out[d] + light_rgb(c.li[s], c.lh[s]) * 255 * on * (1 - out[d] / 255 * 0.5)
    im = Image.fromarray(out.clip(0, 255).astype(np.uint8))
    im.resize((w * scale, h * scale), 0).save(path)

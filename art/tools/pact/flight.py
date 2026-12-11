"""The flight over the clouds. All seamless in x, scrolled at their own speeds
over the vista's sky and moon. (#478)
  fly_far    1280 x 200   the cloud sea far off
  fly_trees  2048 x 360   crowns of the giants standing out of the clouds
  fly_mid    1280 x 200   clouds
  fly_near   1600 x 220   clouds close below
  fly_wisp   1600 x 200   thin cloud that passes in front"""
import sys
import numpy as np
from scipy import ndimage as nd
from kit import *
from parts import *
from walk import fold

CF = ramp("2d1b4b", "3b2061", "512852", "6e3a6b", "8c3f67", "a8506f")
CM = ramp("17162d", "201a3c", "2d1b4b", "3b2061", "512852", "6e3a6b", "a8506f", "e2929d")
CN = ramp("0c0e1b", "0f1124", "17162d", "201a3c", "2d1b4b", "41255c", "6e3a6b", "bd647d", "f0b7a6")


def clouds(w, h, rng, cols, size, top, rows, seed_gap):
    """Billows: rows of round puffs, each lit from above by the moon."""
    C = Canvas(w, h)
    yy, xx = np.mgrid[0:h, 0:w]
    for r in range(rows):
        t = r / max(1, rows - 1)
        F = Field(w * 3, h)
        base = top + (h - top) * (0.10 + 0.75 * t)
        line = ridge_line(w, 0, size * 0.9, w / 5.0, rng, 3, wrap=True)
        x = 0.0
        while x < w:
            rr = size * rng.uniform(0.45, 1.15) * (0.7 + 0.5 * t)
            y = base + line[int(x) % w] + rng.normal(0, size * 0.12)
            for k in range(3):
                bx, by, br = x + rng.normal(0, rr * 0.7), y + rng.uniform(-0.1, 0.7) * rr, rr * rng.uniform(0.45, 0.85)
                for o in (0, w, 2 * w):
                    F.blob(bx + o, by, br * 1.35, br, z=rng.uniform(-3, 3) if o == 0 else 0)
            x += rr * seed_gap
        m3 = F.mask
        fill = np.zeros_like(m3)
        topy = np.argmax(m3, 0)
        for cx in range(w * 3):
            if m3[:, cx].any():
                fill[topy[cx]:, cx] = True
        m = fill[:, w:2 * w]
        s = F.shade((-0.1, -0.95, 0.35), 2.0)[:, w:2 * w]
        n = fbm(h, w, 7, 26, rng, 4, wrap=True)
        depth = np.clip((yy - topy[w:2 * w][None, :]) / (size * 2.4), 0, 1)
        v = s * 0.95 * (1 - depth * 0.85) + (n - 0.5) * 0.22 + 0.10 + 0.12 * (1 - t)
        edge = (yy - topy[w:2 * w][None, :]) < 1.5
        v[edge] += 0.16
        C.paint(m, np.clip(v * 0.92, 0, 1), cols, 1.0)
    return C


def trees():
    rng = np.random.default_rng(77)
    W, H = 2048, 360
    C = Canvas(W + 420, H)
    F = Field(W + 420, H)
    tips = []
    xs = [150, 520, 820, 1260, 1640, 1930, 2198]
    for i, x in enumerate(xs):
        big = [1.0, 0.62, 0.8, 1.25, 0.7, 0.9, 1.0][i]
        top = 210 - 70 * big
        r = 20 * big
        pts = [(x + np.sin(j * 0.7 + i) * 5, H + 10 + (top - H - 10) * j / 7.0) for j in range(8)]
        F.stroke(pts, [r * (1.1 - 0.05 * j) for j in range(8)])
        for s in (-1.25, -0.7, -0.2, 0.35, 0.85, 1.35):
            grow(F, rng, pts[-1], -np.pi / 2 + s, rng.uniform(44, 62) * big, r * 0.55, 3, tips, up=-0.22, spread=0.66)
    v = bark(F, rng, (0.1, -0.8, 0.5), streak=0.2)
    C.paint(F.mask, np.clip(v * 0.9 + 0.04, 0, 1), MID, 0.9)
    wk = lambda x, y: np.clip(1 - y / 360.0, 0, 1)
    strands(C, rng, tips, 620, 18, 90, wk, hue=lambda x, y: [0.0, 0.1, 0.6, 0.0, 0.95, 0.12, 0.0][int(np.argmin([abs(x - q) for q in xs]))], col="#231a42", col2="#3b2560", beads=7, halo=4, power=0.95)
    for i, x in enumerate(xs):
        for _ in range(16):
            y = rng.uniform(150, 330)
            xx = x + rng.normal(0, 16)
            C.light(xx, y, rng.random(), rng.choice([0, 0, 0.1, 0.5]), w=2, h=3, halo=9, power=1.0)
        for _ in range(5):
            t = tips[rng.integers(len(tips))]
            if abs(t[0] - x) < 110 and t[1] < 250:
                pod(C, rng, t[0], t[1] + 16, rng.uniform(6, 10), rng.uniform(8, 12), rng.random(), rng.choice([0, 0, 0.5]), cord=8, halo=13)
    return fold(C, W)


def wisps():
    rng = np.random.default_rng(5)
    w, h = 1600, 200
    C = Canvas(w, h)
    yy, xx = np.mgrid[0:h, 0:w]
    n = fbm(h, w, 14, 150, rng, 5, wrap=True)
    env = np.exp(-((yy - 100) / 62.0) ** 2)
    v = np.clip((n * env - 0.44) * 4, 0, 1)
    m = v > bayer(h, w) * 0.9 + 0.08
    C.paint(m, np.clip(v * 1.2, 0, 1), ramp("3b2061", "512852", "6e3a6b", "a8506f"))
    return C


if __name__ == "__main__":
    rng = np.random.default_rng(12)
    a = clouds(1280, 200, rng, CF, 12, 14, 4, 0.8); a.save("fly_far")
    t = trees(); t.save("fly_trees")
    b = clouds(1280, 200, rng, CM, 24, 30, 4, 0.8); b.save("fly_mid")
    c = clouds(1600, 220, rng, CN, 44, 62, 3, 0.8); c.save("fly_near")
    w = wisps(); w.save("fly_wisp")
    import vista
    r = np.random.default_rng(7)
    sk = vista.sky(r)
    mo = disc_moon(108, np.random.default_rng(3))
    preview([(sk, -160, -40), (mo, 300, 10), (a, 0, 190), (t, -60, 0), (t, 1988, 0), (b, -100, 225), (c, -300, 235)], 640, 360, sys.argv[1], 2)

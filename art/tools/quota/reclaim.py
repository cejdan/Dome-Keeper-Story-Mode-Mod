"""The reclamation deck (#482, quota/scene_reclaim.gd): between the hold
and the boardroom. A catwalk over the works: the hook line bringing the
dead keepers back from their sites, the vat they go into, the pipe from
the vat to the printers, the printers where the next keepers are grown,
and the lift up to the boardroom.

  recl_main   1800 x 360   the deck. The moving parts (the hooks and what
                           hangs on them, the slurry, the pipe's flow, the
                           printing, the lift's cage) are drawn by the scene;
                           their places are mirrored in scene_reclaim.gd.
  recl_far    1000 x 360   the works going on behind (x 0.4): more lines,
                           more vats, the hung in their hundreds, in haze.

Lights (qlights): all on from the start (G 0). Sodium lamps, the vat's red
warning, the printers' cold light.

Run from the Dome Keeper folder: ../tools/art-venv/Scripts/python.exe art/tools/quota/reclaim.py"""
from qkit import *
from hold import glow_area, glow_rect

W, H = 1800, 360
GY = 332                      # the catwalk's floor (scene_reclaim.gd GY)
RAIL_Y = 28                   # the hook line's rail
RAIL_X = (0, 1000)
VAT = (470, 810)              # the tank's sides
VAT_TOP = 172                 # its rim
GLASS = (488, 186, 304, 138)  # the window into it: x, y, w, h (scene: SLURRY)
PIPE_Y = 140                  # the manifold from the vat to the printers
BAYS_X = 1030                 # the first printer bay's left edge
BAY_W, BAY_STEP = 60, 84
BAY_TOP, BAY_BOT = 156, 320
BAY_N = 5
BAY_IN = "0c1519"             # a bay's inside (the scene paints over it in the same colour)
MON = (1140, 50, 240, 70)     # the monitor over the printers
LIFT_X = (1650, 1740)
SIGN_BOARD = "BOARD OF DIRECTORS"

HAZE = ramp("05060b", "080a12", "0c0f19", "111522", "171b2b", "1f2335")
SLIME = ramp("1a0e12", "2e1820", "47252e", "62343c", "7e464c", "9a5c5e", "b97c78")


def lamp(C, x, y, when=0.0, hue=HUE_SODIUM, cone=150, yy=None, xx=None):
    C.rect(x - 5, y, 11, 3, "1d232d")
    C.rect(x - 3, y + 3, 7, 2, "ffd9a0")
    C.light(x - 3, y + 3, when, hue, 7, 2, halo=6, power=0.9)
    u = (yy - y - 5) / float(cone)
    half = 4 + u * 46
    inside = (u >= 0) & (u <= 1) & (np.abs(xx - x) <= half)
    u = np.clip(u, 0, 1)
    v = np.where(inside, 0.22 * (1 - u) ** 1.4 * (1 - (np.abs(xx - x) / np.maximum(half, 1)) ** 2), 0)
    v = np.floor(v * 24 + bayer(C.h, C.w) * 0.9) / 24.0
    m = (v > C.li) & (v > 0.015)
    C.li[m] = v[m]
    C.lo[m] = when
    C.lh[m] = hue


def paint_main(rng):
    C = Canvas(W, H)
    yy, xx = np.mgrid[0:H, 0:W]
    # the back wall: plates, seams, grime
    plates = fbm(H, W, 30, 60, rng, 3)
    g = grime(H, W, rng, 0.22)
    v = 0.30 + (plates - 0.5) * 0.12 - g - (yy / H) * 0.08
    v -= ((xx % 96) < 1) * 0.08 + ((yy % 72) < 1) * 0.06
    # a wall only behind the printers and the lift, and a low bulkhead along
    # the catwalk; elsewhere the deck is open on the works behind (recl_far)
    wall = (yy >= GY - 46) | ((xx >= BAYS_X - 60) & (xx < W))
    C.paint(wall, np.clip(v, 0, 1), METAL)
    C.paint(outline_of(wall) & (yy < GY), np.full((H, W), 0.05), METAL)
    C.rect(0, GY - 46, BAYS_X - 60, 1, "46505e")
    C.rect(BAYS_X - 61, 0, 1, GY - 46, "46505e")
    # girders
    for x in range(20, W, 150):
        m = rect_mask(W, H, x, 0, 10, GY)
        C.paint(m, np.clip(0.22 - np.abs(xx - x - 3) / 22.0, 0, 1), METAL)
        for y in range(10, GY, 18):
            C.rect(x + 1, y, 8, 1, "0d1017")
    # the ceiling
    C.paint(rect_mask(W, H, 0, 0, W, 16), np.clip(0.12 + 0 * xx, 0, 1), METAL)
    C.rect(0, 16, W, 1, "07080d")
    for x in range(75, W, 150):
        lamp(C, x, 16, yy=yy, xx=xx)
    # the hook line's rail
    C.paint(rect_mask(W, H, RAIL_X[0], RAIL_Y - 3, RAIL_X[1] - RAIL_X[0], 6), np.clip(0.4 - np.abs(yy - RAIL_Y) / 8.0, 0, 1), METAL)
    C.rect(RAIL_X[0], RAIL_Y + 3, RAIL_X[1] - RAIL_X[0], 1, "05060b")
    for x in range(RAIL_X[0] + 40, RAIL_X[1], 120):
        C.rect(x, 16, 3, RAIL_Y - 19, "262d39")
    # the way in: RECLAMATION over the arch, in warning red
    C.rect(36, 60, 168, 26, "1a0a0a")
    C.rect(38, 62, 164, 22, "2a0e0c")
    text5(C, "RECLAMATION", 120 - text5_w("RECLAMATION", 2) // 2, 66, "ff5040", 2, "07080d")
    glow_rect(C, 38, 62, 164, 22, 0.16, 0.0, HUE_RED)
    C.light(46, 70, 0.0, HUE_RED, 2, 2, halo=5, power=0.8)
    # the returns' board, where the line comes in
    C.rect(214, 40, 150, 30, "0d1017")
    text3(C, "RETURNS", 220, 45, "d9951f")
    text3(C, "SITES 4,388 - 4,415", 220, 54, "a8721c")
    text3(C, "ON TIME", 220, 62, "5e938c")
    # the vat
    v0, v1 = VAT
    body = rect_mask(W, H, v0, VAT_TOP + 6, v1 - v0, GY - VAT_TOP)
    tank = np.clip(0.34 - np.abs(xx - (v0 + v1) / 2) / ((v1 - v0) * 1.1) - (yy - VAT_TOP) / 900.0, 0, 1)
    tank += (np.abs(xx - v0 - 6) < 2) * 0.18
    C.paint(body, np.clip(tank, 0, 1), METAL)
    for y in range(VAT_TOP + 20, GY, 26):
        C.paint(rect_mask(W, H, v0, y, v1 - v0, 3), np.full((H, W), 0.42), METAL)
        for x in range(v0 + 6, v1, 14):
            C.px(x, y + 1, "a9b3bd")
    lip = rect_mask(W, H, v0 - 8, VAT_TOP, v1 - v0 + 16, 8)
    C.paint(lip, np.clip(0.55 - (yy - VAT_TOP) / 14.0, 0, 1), METAL)
    C.rect(v0 - 8, VAT_TOP, v1 - v0 + 16, 1, "a9b3bd")
    gx, gy, gw, gh = GLASS
    C.rect(gx - 4, gy - 4, gw + 8, gh + 8, "07080d")
    C.paint(rect_mask(W, H, gx - 3, gy - 3, gw + 6, gh + 6), np.full((H, W), 0.5), METAL)
    # the window itself is left clear: the scene draws the slurry and what
    # sinks in it behind the picture
    C.rgb[gy:gy + gh, gx:gx + gw] = 0
    C.a[gy:gy + gh, gx:gx + gw] = 0
    C.li[gy:gy + gh, gx:gx + gw] = 0
    for x in range(gx - 2, gx + gw + 2, 10):
        C.px(x, gy - 2, "a9b3bd")
        C.px(x, gy + gh + 1, "a9b3bd")
    # the vat's plates: what it is, how much comes back
    C.rect(v0 + 10, VAT_TOP + 8, 84, 9, "1d232d")
    text3(C, "RECLAIM VAT 3", v0 + 14, VAT_TOP + 10, "d9951f")
    C.rect(v1 - 92, VAT_TOP + 8, 82, 9, "1d232d")
    text3(C, "RECOVERY 94%", v1 - 88, VAT_TOP + 10, "7fe0ff")
    # its warning lamps, red, and the slurry's glow up the wall
    for x in (v0 - 4, v1 + 1):
        C.rect(x, VAT_TOP - 6, 4, 5, "4a2018")
        C.light(x, VAT_TOP - 6, 0.0, HUE_RED, 4, 4, halo=8, power=1.0)
    sl = np.exp(-((xx - (v0 + v1) / 2) / 200.0) ** 2) * np.clip(1 - (VAT_TOP - yy) / 130.0, 0, 1) * (yy < VAT_TOP) * 0.18
    glow_area(C, np.floor(sl * 24 + bayer(H, W) * 0.9) / 24.0, 0.0, HUE_RED)
    # the banner over it all
    bx, by = (v0 + v1) // 2, 118
    msg = "HALCYON WASTES NOTHING!"
    tw = text5_w(msg, 2)
    C.rect(bx - tw // 2 - 26, by - 6, tw + 52, 26, "3a240a")
    C.paint(rect_mask(W, H, bx - tw // 2 - 24, by - 4, tw + 48, 22), np.clip(0.75 - (yy - by) / 40.0, 0, 1), BRAND)
    text5(C, msg, bx - tw // 2 + 8, by + 1, "3a240a", 2)
    # its sun, on the left of the words
    sx, sy = bx - tw // 2 - 10, by + 7
    for a in range(0, 360, 30):
        r = np.radians(a)
        C.line((sx + np.cos(r) * 4, sy + np.sin(r) * 4), (sx + np.cos(r) * 7, sy + np.sin(r) * 7), "6b4512")
    C.paint(ellipse_mask(W, H, sx, sy, 3.5, 3.5), np.full((H, W), 0.2), BRAND)
    glow_rect(C, bx - tw // 2 - 24, by - 4, tw + 48, 22, 0.25, 0.0, HUE_SODIUM)
    # the manifold: out of the vat's top, along, down into each printer
    px0, px1 = v1 + 2, BAYS_X + (BAY_N - 1) * BAY_STEP + BAY_W // 2 + 6
    C.paint(rect_mask(W, H, v1 - 30, PIPE_Y - 6, 6, VAT_TOP - PIPE_Y + 6), np.clip(0.4 - np.abs(xx - (v1 - 27)) / 6.0, 0, 1), METAL)
    pipe = rect_mask(W, H, v1 - 30, PIPE_Y - 6, px1 - (v1 - 30), 12)
    C.paint(pipe, np.clip(0.42 - np.abs(yy - PIPE_Y) / 10.0, 0, 1), METAL)
    # its glass runs, where the flow shows (the scene draws it)
    for x in range(v1 + 10, px1 - 20, 60):
        C.rect(x, PIPE_Y - 3, 40, 6, "120a0e")
        C.px(x - 1, PIPE_Y - 4, "a9b3bd")
        C.px(x + 40, PIPE_Y - 4, "a9b3bd")
    for i in range(BAY_N):
        cx = BAYS_X + i * BAY_STEP + BAY_W // 2
        C.paint(rect_mask(W, H, cx - 3, PIPE_Y, 6, BAY_TOP - PIPE_Y), np.clip(0.36 - np.abs(xx - cx) / 6.0, 0, 1), METAL)
    # the printers
    for i in range(BAY_N):
        x = BAYS_X + i * BAY_STEP
        frame = rect_mask(W, H, x - 5, BAY_TOP - 8, BAY_W + 10, BAY_BOT - BAY_TOP + 14)
        C.paint(frame, np.clip(0.40 - (yy - BAY_TOP) / 500.0 + ((xx == x - 5) | (xx == x - 4)) * 0.2, 0, 1), METAL)
        C.rect(x, BAY_TOP, BAY_W, BAY_BOT - BAY_TOP, BAY_IN)
        # the print head's rail, the cold light round the glass
        C.rect(x, BAY_TOP, BAY_W, 3, "262d39")
        for yy0 in range(BAY_TOP + 6, BAY_BOT, 10):
            C.px(x - 3, yy0, "7fe0ff")
            C.light(x - 3, yy0, 0.0, HUE_COLD, 1, 1, halo=3, power=0.5)
            C.px(x + BAY_W + 2, yy0, "7fe0ff")
            C.light(x + BAY_W + 2, yy0, 0.0, HUE_COLD, 1, 1, halo=3, power=0.5)
        glow_rect(C, x, BAY_TOP + 3, BAY_W, BAY_BOT - BAY_TOP - 3, 0.07, 0.0, HUE_COLD)
        C.rect(x, BAY_BOT, BAY_W, 6, "1d232d")
        C.rect(x + BAY_W // 2 - 10, BAY_BOT + 1, 20, 2, "07080d")
        lab = "PRINT %d" % (i + 1)
        text3(C, lab, x + BAY_W // 2 - text3_w(lab) // 2, BAY_TOP - 6, "7fe0ff")
    # the monitor's housing (the scene writes on it)
    mx, my, mw, mh = MON
    C.rect(mx - 3, my - 3, mw + 6, mh + 6, "07080d")
    C.paint(rect_mask(W, H, mx - 2, my - 2, mw + 4, mh + 4), np.full((H, W), 0.45), METAL)
    C.rect(mx, my, mw, mh, "04070a")
    C.rect(mx + mw // 2 - 2, my + mh + 3, 4, 16, "262d39")
    # to the pods
    tx = BAYS_X + BAY_N * BAY_STEP + 10
    C.rect(tx, 236, 70, 26, "0d1017")
    text3(C, "TO PODS", tx + 6, 242, "7fe0ff")
    C.rect(tx + 6, 253, 22, 1, "7fe0ff")
    for d in range(3):
        C.rect(tx + 26 - d, 253 - d, 1, 1 + 2 * d, "7fe0ff")
    C.light(tx + 50, 251, 0.0, HUE_COLD, 10, 3, halo=4, power=0.5)
    # the lift's shaft
    l0, l1 = LIFT_X
    C.rect(l0, 0, l1 - l0, GY, "07080d")
    for x in (l0, l1 - 4):
        C.paint(rect_mask(W, H, x, 0, 4, GY), np.clip(0.4 - np.abs(xx - x - 1) / 6.0, 0, 1), METAL)
    for y in range(0, GY, 12):
        C.line((l0 + 4, y), (l1 - 5, y + 12), "151a22")
        C.line((l1 - 5, y), (l0 + 4, y + 12), "151a22")
    tw = text3_w(SIGN_BOARD)
    C.rect((l0 + l1) // 2 - tw // 2 - 5, 94, tw + 10, 18, "1e1309")
    text3(C, SIGN_BOARD, (l0 + l1) // 2 - tw // 2, 98, "ffd46a")
    text3(C, "UP", (l0 + l1) // 2 - 3, 105, "ffd46a")
    glow_rect(C, (l0 + l1) // 2 - tw // 2 - 5, 94, tw + 10, 18, 0.2, 0.0, HUE_SODIUM)
    # the catwalk: its deck and its rail
    C.paint(rect_mask(W, H, 0, GY, W, H - GY), np.clip(0.18 - (yy - GY) / 80.0 + ((xx % 6) < 1) * -0.06, 0, 1), METAL)
    C.rect(0, GY, W, 1, "8a96a3")
    C.rect(0, GY - 15, W, 2, "46505e")
    C.rect(0, GY - 8, W, 1, "343c48")
    for x in range(0, W, 40):
        C.rect(x, GY - 15, 2, 15, "343c48")
    return C


def paint_far(rng):
    """The works behind: rows of lines, the hung, vats, in haze."""
    w, h = 1000, 360
    C = Canvas(w, h)
    yy, xx = np.mgrid[0:h, 0:w]
    band = np.exp(-((yy - 150) / 120.0) ** 2)
    v = 0.22 + band * 0.75 + (fbm(h, w, 40, 120, rng, 3) - 0.5) * 0.2
    C.paint(np.ones((h, w), bool), np.clip(v, 0, 1), HAZE)
    for depth in range(4, -1, -1):
        k = 1.0 - depth * 0.16
        rng2 = np.random.default_rng(300 + depth)
        ry = int(30 + depth * 26)
        col = np.array(HAZE[0]) * (0.6 + depth * 0.25)
        C.rect(0, ry, w, max(1, int(2 * k)), col)
        # the hung, one after another along the line
        x = int(rng2.integers(0, 12))
        step = max(5, int(14 * k))
        while x < w:
            ln = int(rng2.integers(10, 30) * k)
            C.rect(x, ry, 1, ln, col)
            bh, bw = max(4, int(13 * k)), max(2, int(6 * k))
            C.rect(x - bw // 2, ry + ln, bw, bh, col * 1.1)
            C.rect(x - bw // 2 - (1 if k > 0.6 else 0), ry + ln + bh - max(1, bw // 2), bw + (2 if k > 0.6 else 0), max(1, bw // 2) + 1, col * 1.15)
            x += step + int(rng2.integers(0, 4))
        # vats, glowing at the top
        for vx in range(int(rng2.integers(30, 120)), w, int(260 * k) + 40):
            vw = int(110 * k)
            top = int(220 - depth * 16)
            C.rect(vx, top, vw, h - top, col * 0.9)
            C.rect(vx - 2, top - 2, vw + 4, 3, col * 1.3)
            C.light(vx + vw // 2 - vw // 4, top - 2, 0.0, HUE_RED, vw // 2, 1, halo=int(10 * k) + 2, power=0.35 * k)
    return C


def views(main, far):
    out = []
    for name, cam in (("rv_in", 0), ("rv_hooks", 220), ("rv_vat", 380), ("rv_print", 960), ("rv_lift", 1160)):
        layers = [(far, -int(cam * 0.4), 0), (main, -cam, 0)]
        out.append(qpreview(layers, 640, 360, name, 2))
    return out


if __name__ == "__main__":
    rng = np.random.default_rng(4388)
    main = paint_main(rng)
    main.save("recl_main")
    far = paint_far(rng)
    far.save("recl_far")
    print(views(main, far))

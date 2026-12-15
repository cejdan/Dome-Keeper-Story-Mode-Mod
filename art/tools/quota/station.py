"""The deployment satellite (#486, Fill Quota v2: quota/scene_station.gd,
scene_dock.gd, scene_launch.gd). Halcyon's satellite HS-01, the one the
Build Communicator ending sees from far off (art/tools/pact/after.py
halcyon(): the drum, the orange band, the two solar wings, the dish), up
close: the hauler docks in its belly, and inside, left to right, the
receiving bay, the cloning hall with its four tanks, the deployment
cradle and the bridge. Nobody is left aboard but their bones.

  st_main      1500 x 240   the walk. Moving parts (the tanks' liquid and
                            the keepers growing in it, the signs' words and
                            numbers, the screens, the cradle's arm and pod,
                            the crate) are the scene's; their places are
                            mirrored in scene_station.gd. The bridge's
                            window is cut out: the scene puts stars and the
                            planet behind it.
  st_back      1500 x 240   behind the tanks' glass: the hall's far wall
                            in haze, seen through the liquid (x 1.0)
  st_sat        240 x 120   the satellite from outside, its dock open
  st_haul        48 x 18    the hauler, far off

Painted at the coordinates below, then (splice_corridor) a dark corridor
CORRIDOR px wide goes in before the first bulkhead (#486 notes: a longer
walk from the dock): in the saved pictures everything from DOOR1 on sits
CORRIDOR further right, as scene_station.gd's constants have it.

Lights (qlights): all awake (G by x, so `wave` could wake them as the
keeper walks); the cloning hall cold, the bay sodium, the warning lamps red.

Run from the Dome Keeper folder: ../tools/art-venv/Scripts/python.exe art/tools/quota/station.py"""
from qkit import *
import bones

W, H = 1500, 240
GY = 214                       # the floor the keepers walk on (scene GY)
DOOR1 = (300, 330)             # receiving -> cloning
TANKS = [430, 550, 670, 790]   # the tanks' middles (scene TANK_X)
TANK_HALF = 16                 # the glass's half width
GLASS = (98, 186)              # the glass's top and bottom
CAP = (82, 98)                 # the top cap
PLINTH = (186, GY)
SIGN_Y = 58                    # the signs' top (scene SIGN_Y), 52 x 20
CRADLE = 900                   # the deployment cradle's middle (scene CRADLE_X)
RAIL_Y = 30                    # the arm's rail (scene RAIL_Y)
DOOR2 = (960, 990)             # cloning -> bridge
WIN = (1040, 34, 1400, 150)    # the bridge's window: x0, y0, x1, y1 (scene WIN)
CHAIRS = [1130, 1230, 1330]
TERM = 1452                    # the system console's middle (scene TERM_X)
TERM_SCREEN = (1438, 146, 30, 22)   # x, y, w, h (scene TERM_SCREEN)
CORRIDOR = 100                 # spliced in at DOOR1[0] (scene HALL_IN)

# the satellite's own colours (art/tools/pact/after.py halcyon())
DRUM = ramp("2a2c3c", "4a4d66", "6b6f86", "8a8fa6", "a9aec2", "c9cede", "e6e9f2")
BAND = ramp("4a2018", "7a3524", "b45a40", "d4743f", "e8914d")
WING = ramp("070812", "0f1124", "1e244f", "2c3a74", "48669e", "8fb0d6")
COLD_WALL = ramp("05070c", "080c14", "0b121c", "101a26", "152331", "1b2d3d", "22384a", "2c4658")
LIQUID = ramp("03100f", "062019", "0b3328", "124a38", "1b664c", "2a8a66", "46b08a")
BONE = {"B": "d9d0b8", "b": "a89e86", "d": "6b6352", "k": "141218"}
COAT = ramp("33383f", "4f565e", "6b737c", "868d95", "a3aab1", "b9bec4")
UNIFORM = ramp("10151f", "1a2335", "22304a", "2c3d5c", "3b4f74")


# ---- bones ---------------------------------------------------------------------------------

def bone_line(C, a, b, col):
    C.line((round(a[0]), round(a[1])), (round(b[0]), round(b[1])), col)


def skull(C, x, y, face=1, tilt=0, col="d9d0b8"):
    """A 5 x 5 skull, its face to the right (face 1) or left (-1)."""
    rows = ["01110", "11111", "11011", "11111", "01110"]
    for r, row in enumerate(rows):
        for c, b in enumerate(row):
            if b == "1":
                cc = c if face > 0 else 4 - c
                shade = col if (r < 3 and cc < 3) else BONE["b"]
                C.px(x - 2 + cc, y - 2 + r + (tilt if cc >= 3 else 0), shade)
    # the eye and the nose, on the facing side
    ex = x + (1 if face > 0 else -1)
    C.px(ex, y - 1 + tilt, BONE["k"])
    C.px(ex + face, y - 1 + tilt, BONE["k"])
    C.px(ex + face, y + 1 + tilt, BONE["d"])
    # the jaw, a little open
    for i in range(3):
        C.px(x - 1 + i + face, y + 3 + tilt + (1 if i == 1 else 0), BONE["b"])


def ribs(C, n, p, face=1):
    """A ribcage between neck n and the waist p (side on)."""
    for i in range(4):
        t = 0.2 + i * 0.18
        x = n[0] + (p[0] - n[0]) * t
        y = n[1] + (p[1] - n[1]) * t
        C.line((round(x), round(y)), (round(x + 3 * face), round(y + 1)), BONE["b"])
        C.px(round(x + 3 * face), round(y + 1), BONE["d"])


def coat_torso(C, n, p, wide, cols, open_=True):
    """A lab coat or a uniform over the trunk, neck n to hip p."""
    dx, dy = p[0] - n[0], p[1] - n[1]
    L = max(1.0, np.hypot(dx, dy))
    sx, sy = -dy / L, dx / L
    pts = [(n[0] + sx * wide, n[1] + sy * wide), (n[0] - sx * wide, n[1] - sy * wide),
           (p[0] - sx * (wide + 1), p[1] - sy * (wide + 1) + 2), (p[0] + sx * (wide + 1), p[1] + sy * (wide + 1) + 2)]
    m = poly_mask(C.w, C.h, pts)
    v = np.zeros((C.h, C.w))
    yy, xx = np.mgrid[0:C.h, 0:C.w]
    v[:] = 0.55 + ((xx + yy) % 3 == 0) * 0.08
    v -= ((xx - n[0]) * sx + (yy - n[1]) * sy < 0) * 0.25
    C.paint(m, np.clip(v, 0, 1), cols)
    C.flat(outline_of(m) & (C.a == 0), COAT[0] if cols is COAT else UNIFORM[0])


def skeleton(C, ox, oy, J, coat=None, face=1, head_tilt=0):
    """Bones from joints J (local px, added to ox, oy): H head, N neck, P hip,
    K/F knee and foot, E/A elbow and hand; K2/F2, E2/A2 the far limbs."""
    j = {k: (v[0] + ox, v[1] + oy) for k, v in J.items()}
    # the far limbs, darker
    for a, b in (("P", "K2"), ("K2", "F2"), ("N", "E2"), ("E2", "A2")):
        if a in j and b in j:
            bone_line(C, j[a], j[b], BONE["d"])
    bone_line(C, j["N"], j["P"], BONE["b"])
    if coat is not None:
        coat_torso(C, j["N"], j["P"], 2.2, coat)
        ribs(C, j["N"], j["P"], face)
    else:
        ribs(C, j["N"], j["P"], face)
    # the pelvis
    C.rect(round(j["P"][0]) - 1, round(j["P"][1]) - 1, 3, 2, BONE["b"])
    for a, b in (("P", "K"), ("K", "F"), ("N", "E"), ("E", "A")):
        if a in j and b in j:
            bone_line(C, j[a], j[b], BONE["B"])
    for k in ("K", "E"):
        if k in j:
            C.px(round(j[k][0]), round(j[k][1]), BONE["b"])
    if "F" in j:
        C.rect(round(j["F"][0]), round(j["F"][1]), 2 * face if face > 0 else 2, 1, BONE["b"])
    if "A" in j:
        C.px(round(j["A"][0]) + face, round(j["A"][1]), BONE["b"])
    skull(C, round(j["H"][0]), round(j["H"][1]), face, head_tilt)


# Poses, feet on the floor at y 0 (ox, oy is the floor under the hip).
SIT_SLUMP = {"H": (4, -12), "N": (1, -14), "P": (0, -2), "K": (7, -5), "F": (12, -1), "K2": (6, -4), "F2": (11, 0),
             "E": (3, -7), "A": (6, -1), "E2": (2, -8), "A2": (4, -2)}
FACE_DOWN = {"H": (14, -2), "N": (10, -2), "P": (0, -2), "K": (-6, -2), "F": (-12, -1), "K2": (-6, -1), "F2": (-11, 0),
             "E": (14, -4), "A": (19, -2), "E2": (9, -1), "A2": (12, 0)}
ON_BACK = {"H": (-14, -2), "N": (-10, -2), "P": (0, -2), "K": (5, -6), "F": (11, -1), "K2": (6, -2), "F2": (12, 0),
           "E": (-8, -6), "A": (-4, -1), "E2": (-12, 0), "A2": (-16, 0)}
DESK_HEAD = {"H": (11, -15), "N": (6, -15), "P": (0, -8), "K": (6, -8), "F": (6, 0), "K2": (5, -7), "F2": (5, 0),
             "E": (10, -11), "A": (13, -13), "E2": (8, -10), "A2": (12, -12)}


# ---- the hall ------------------------------------------------------------------------------

def lamp_down(C, x, y, when, hue, yy, xx, spread=40, length=150, power=0.22):
    C.rect(x - 4, y, 9, 2, "1d232d")
    C.rect(x - 2, y + 2, 5, 1, "fff2d0" if hue < 0.4 else "dff6ff")
    C.light(x - 2, y + 2, when, hue, 5, 1, halo=5, power=0.9)
    shaft(C, x, y + 3, spread, length, power, when, hue, yy, xx)


def plate_wall(C, x0, x1, y0, y1, cols, rng, base=0.3, seam=48):
    w = x1 - x0
    h = y1 - y0
    yy, xx = np.mgrid[0:h, 0:w]
    v = base + (fbm(h, w, 20, 40, rng, 3) - 0.5) * 0.12 - grime(h, w, rng, 0.16)
    v -= ((xx % seam) == 0) * 0.08 + (((yy + 7) % 40) == 0) * 0.06
    v += (((xx % seam) == 1)) * 0.04
    sub = Canvas(w, h)
    sub.paint(np.ones((h, w), bool), np.clip(v, 0, 1), cols)
    C.over(sub, x0, y0)


def text_sign(C, s, x, y, fg, bg="0b0d12", pad=3, k=1, frame="343c48", font=3):
    tw = text3_w(s, k) if font == 3 else text5_w(s, k)
    th = 5 * k if font == 3 else 7 * k
    C.rect(x - pad - 1, y - pad - 1, tw + pad * 2 + 2, th + pad * 2 + 2, frame)
    C.rect(x - pad, y - pad, tw + pad * 2, th + pad * 2, bg)
    if font == 3:
        text3(C, s, x, y, fg, k)
    else:
        text5(C, s, x, y, fg, k)
    return tw


def paint_main(rng):
    C = Canvas(W, H)
    yy, xx = np.mgrid[0:H, 0:W]

    # -- the shell: ceiling, walls, the floor
    plate_wall(C, 0, W, 0, GY, METAL, rng, 0.18)
    # the cloning hall's wall: colder, ribbed, taller looking
    hall = Canvas(DOOR2[0] - DOOR1[1], GY - 14)
    hy, hx = np.mgrid[0:hall.h, 0:hall.w]
    hv = 0.32 + (fbm(hall.h, hall.w, 30, 50, rng, 3) - 0.5) * 0.1 - grime(hall.h, hall.w, rng, 0.12)
    hv += np.where((hx % 40) < 3, 0.14 - (hx % 40) * 0.04, 0)        # ribs
    hv -= ((hx % 40) == 39) * 0.1
    hv -= (hy / hall.h) * 0.12
    hall.paint(np.ones((hall.h, hall.w), bool), np.clip(hv, 0, 1), COLD_WALL)
    C.over(hall, DOOR1[1], 14)
    # the ceiling
    C.paint(rect_mask(W, H, 0, 0, W, 14), np.clip(0.18 + ((xx % 24) < 2) * 0.1 + 0 * yy, 0, 1), METAL)
    C.rect(0, 14, W, 1, "07080d")
    for x in range(0, W, 96):
        C.rect(x, 0, 6, 14, "151a22")
    # the floor: deck plates, a lip, the dark under the grating
    fl = yy >= GY
    C.paint(fl, np.clip(0.38 - (yy - GY) / 40.0 - ((xx % 8) == 0) * 0.06, 0, 1), METAL)
    C.rect(0, GY, W, 1, "8a96a3")
    C.rect(0, GY + 1, W, 1, "46505e")
    for x in range(0, W, 4):
        C.px(x, GY + 6, "0d1017")
        C.px(x + 2, GY + 10, "0d1017")
    C.paint(rect_mask(W, H, 0, GY + 14, W, H - GY - 14), np.full((H, W), 0.04), METAL)

    # -- A. receiving: the dock's hatch, the belt, the cargo, the speaker
    ax, ay, ar = 44, 150, 38
    ring = ellipse_mask(W, H, ax, ay, ar, ar)
    C.paint(ring, np.clip(lit(ring, round_px=8) * 0.6 + 0.12, 0, 1), METAL)
    door = ellipse_mask(W, H, ax, ay, ar - 8, ar - 8)
    C.paint(door, np.clip(0.25 + lit(door, round_px=20) * 0.3 + ((xx + yy) % 2) * 0.02, 0, 1), METAL)
    for a in range(0, 360, 45):
        r = np.radians(a)
        C.line((ax, ay), (ax + np.cos(r) * (ar - 10), ay + np.sin(r) * (ar - 10)), "262d39")
    C.flat(ellipse_mask(W, H, ax, ay, 8, 8), "1d232d")
    C.flat(ellipse_mask(W, H, ax, ay, 4, 4), "a8721c")
    for a in range(0, 360, 30):
        r = np.radians(a)
        C.px(ax + np.cos(r) * (ar - 3), ay + np.sin(r) * (ar - 3), "8a96a3")
    text_sign(C, "DOCK 1", ax - 11, ay - ar - 14, "f2b632")
    C.rect(ax - 18, ay + ar + 4, 36, 2, "f2b632")
    C.light(ax + 30, ay - 30, 0.0, HUE_RED, 2, 2, halo=6, power=0.9)
    C.rect(ax + 30, ay - 30, 2, 2, "ff4030")
    # cargo racks behind, crates in Halcyon's colours
    for rx0, rx1 in ((96, 280),):
        for sy in range(96, GY - 4, 30):
            C.rect(rx0, sy + 28, rx1 - rx0, 2, "262d39")
            x = rx0 + 2
            while x < rx1 - 18:
                cw = int(rng.integers(18, 30))
                if rng.random() < 0.8:
                    ch = int(rng.integers(16, 27))
                    m = rect_mask(W, H, x, sy + 28 - ch, cw - 2, ch)
                    ramp_ = [BRAND, RUST, TEAL, METAL][int(rng.integers(0, 4))]
                    C.flat(outline_of(m), "07080d")
                    C.paint(m, np.clip(0.18 + rng.random() * 0.12 + ((xx - x) % 4 == 0) * -0.05 + ((yy - (sy + 28 - ch)) < 2) * 0.1 + 0 * yy, 0, 1), ramp_)
                    if rng.random() < 0.4:
                        text3(C, "HM", x + 4, sy + 30 - ch + 3, "1d232d")
                x += cw
        for ux in (rx0, rx1 - 4):
            C.rect(ux, 90, 4, GY - 90, "262d39")
    # the belt along the floor, in from the dock
    C.paint(rect_mask(W, H, 70, GY - 10, 210, 10), np.clip(0.42 - (yy - GY + 10) / 18.0 + 0 * xx, 0, 1), METAL)
    for x in range(74, 280, 10):
        C.flat(ellipse_mask(W, H, x + 3, GY - 4, 3, 3), "283746")
        C.px(x + 2, GY - 6, "76828f")
    C.flat(rect_mask(W, H, 70, GY - 11, 210, 1), "a9b3bd")
    # the speaker on the wall, its cable hanging
    sx, sy = 232, 44
    C.rect(sx - 2, sy - 6, 4, 6, "262d39")
    horn = poly_mask(W, H, [(sx - 3, sy), (sx + 3, sy), (sx + 9, sy + 12), (sx - 9, sy + 12)])
    C.paint(horn, np.clip(lit(horn, round_px=4) * 0.5 + 0.2, 0, 1), METAL)
    C.flat(rect_mask(W, H, sx - 8, sy + 11, 17, 2), "0d1017")
    for i in range(30):
        C.px(sx + 4 + i * 0.3 + np.sin(i * 0.4) * 2, sy - 6 + i * 1.3, "151a22")
    text_sign(C, "RECEIVING", 128, 26, "f2b632")
    for lx in (60, 160, 250):
        lamp_down(C, lx, 15, 0.0, HUE_SODIUM, yy, xx, 34, 190, 0.16)

    # -- the first bulkhead, open
    def bulkhead(x0, x1, label, col):
        m = rect_mask(W, H, x0, 14, x1 - x0, GY - 14)
        C.paint(m, np.clip(0.3 + ((xx - x0) < 3) * 0.15 - ((x1 - xx) < 3) * 0.15 + 0 * yy, 0, 1), METAL)
        op = rect_mask(W, H, x0 + 6, 70, x1 - x0 - 12, GY - 70)
        C.a[op] = 0
        C.flat(rect_mask(W, H, x0 + 4, 64, x1 - x0 - 8, 6), "f2b632")
        C.flat(rect_mask(W, H, x0 + 4, 64, x1 - x0 - 8, 6) & (((xx + yy) // 3) % 2 == 0), "151a22")
        text_sign(C, label, (x0 + x1) // 2 - text3_w(label) // 2, 40, col)
        C.light((x0 + x1) // 2, 60, 0.0, HUE_RED, 1, 1, halo=4, power=0.7)
        C.px((x0 + x1) // 2, 60, "ff4030")
    bulkhead(DOOR1[0], DOOR1[1], "CLONING", "7fe0ff")

    # -- B. the cloning hall
    # the company's sun on the high wall, faded
    lx, ly = 610, 36
    sun = ellipse_mask(W, H, lx, ly, 9, 9)
    C.paint(sun, np.clip(0.45 + lit(sun, round_px=6) * 0.3, 0, 1), BRAND)
    for a in range(0, 360, 30):
        r = np.radians(a)
        C.line((lx + np.cos(r) * 11, ly + np.sin(r) * 11), (lx + np.cos(r) * 15, ly + np.sin(r) * 15), "a8721c")
    # its name under it, in the gap between the second and third tanks' hoses
    for i, word in enumerate(("HALCYON", "MINERALS")):
        text5(C, word, lx - text5_w(word) // 2, ly + 19 + i * 8, "6b4512")
    # the manifold along the ceiling: fat pipes, feeding the tanks
    for py, val in ((20, 0.42), (26, 0.3)):
        m = rect_mask(W, H, DOOR1[1], py, DOOR2[0] - DOOR1[1], 5)
        C.paint(m, np.clip(val + (np.abs(yy - py - 2) < 1) * 0.15 + 0 * xx, 0, 1), TEAL)
    for x in range(DOOR1[1] + 20, DOOR2[0], 60):
        C.rect(x, 19, 3, 13, "1d232d")
    # the tanks: brackets, top caps, the hoses up to the manifold, the plinths
    for i, tx in enumerate(TANKS):
        # hoses: two that sag between the manifold and the cap
        for side in (-1, 1):
            pts = []
            x0, y0 = tx + side * 30, 30
            x1, y1 = tx + side * 8, CAP[0]
            for k in range(41):
                t = k / 40.0
                x = x0 + (x1 - x0) * t
                y = y0 + (y1 - y0) * t + np.sin(t * np.pi) * 10
                pts.append((x, y))
            f = Field(W, H)
            f.stroke(pts, [2.2] * len(pts), z=0)
            v = f.shade(light=(-0.4, -0.8, 0.5))
            C.paint(f.mask, np.clip(v * 0.6 + 0.1, 0, 1), TEAL)
        # the cap: a squat dome with bands and a ring of lamps
        cap = poly_mask(W, H, [(tx - 20, CAP[1]), (tx + 20, CAP[1]), (tx + 17, CAP[0] + 4), (tx + 10, CAP[0]), (tx - 10, CAP[0]), (tx - 17, CAP[0] + 4)])
        C.paint(cap, np.clip(lit(cap, round_px=6) * 0.55 + 0.15 + ((yy - CAP[0]) % 5 == 0) * -0.08, 0, 1), METAL)
        C.flat(outline_of(cap), "05070c")
        for k in range(-3, 4):
            C.px(tx + k * 5, CAP[1] - 3, "7fe0ff")
            C.light(tx + k * 5, CAP[1] - 3, 0.0, HUE_COLD, 1, 1, halo=3, power=0.6)
        # the glass's rims, top and bottom (the glass itself is the scene's)
        for ry in (GLASS[0] - 1, GLASS[1] - 2):
            m = rect_mask(W, H, tx - TANK_HALF - 3, ry, TANK_HALF * 2 + 6, 3)
            C.paint(m, np.clip(0.55 + (yy == ry) * 0.2 + 0 * xx, 0, 1), METAL)
        # the struts at the glass's sides
        for side in (-1, 1):
            m = rect_mask(W, H, tx + side * (TANK_HALF + 2) - (2 if side < 0 else 0), GLASS[0], 2, GLASS[1] - GLASS[0])
            C.paint(m, np.clip(0.45 + 0 * xx + 0 * yy, 0, 1), METAL)
        # the plinth: a stepped base with a panel of lamps
        pl = poly_mask(W, H, [(tx - 22, PLINTH[0] + 2), (tx + 22, PLINTH[0] + 2), (tx + 26, GY), (tx - 26, GY)])
        C.paint(pl, np.clip(lit(pl, round_px=5) * 0.5 + 0.12 + ((xx + yy) % 2) * 0.02, 0, 1), METAL)
        C.flat(outline_of(pl) & (yy < GY), "05070c")
        C.rect(tx - 9, PLINTH[0] + 9, 18, 8, "0b0d12")
        for k in range(4):
            col = ["6aff8a", "ffb040", "7fe0ff", "ff4030"][(k + i) % 4]
            C.px(tx - 7 + k * 4, PLINTH[0] + 12, col)
            C.light(tx - 7 + k * 4, PLINTH[0] + 12, 0.0, HUE_COLD if col != "ff4030" and col != "ffb040" else (HUE_RED if col == "ff4030" else HUE_SODIUM), 1, 1, halo=2, power=0.5)
        C.rect(tx - 26, GY - 2, 52, 2, "343c48")
        # the sign's frame over the tank (its words are the scene's)
        C.rect(tx - 27, SIGN_Y - 1, 54, 22, "343c48")
        C.rect(tx - 26, SIGN_Y, 52, 20, "07090c")
        C.rect(tx - 1, SIGN_Y + 21, 2, CAP[0] - SIGN_Y - 21, "1d232d")
        # cold light spilling out of the glass on the floor and wall
        glow_area(C, np.where((np.abs(xx - tx) < 60) & (yy > 40) & (yy < GY + 14), np.clip(0.12 - np.hypot((xx - tx) / 3.0, (yy - 150) / 2.0) / 380.0, 0, 1), 0), 0.0, HUE_COLD)
        glow_area(C, np.where((np.abs(xx - tx) < 50) & (yy >= GY) & (yy < GY + 6), 0.2 * (1 - np.abs(xx - tx) / 50.0), 0), 0.0, HUE_COLD)
    # cables across the floor between the plinths
    for a, b in zip(TANKS[:-1], TANKS[1:]):
        for k in range(b - a - 52):
            x = a + 26 + k
            C.px(x, GY - 1 + round(np.sin(k * 0.08) * 0.6), "0d1017")
    # the lamps of the hall, high and cold
    for lx in range(DOOR1[1] + 50, DOOR2[0] - 20, 120):
        lamp_down(C, lx, 15, 0.0, HUE_COLD, yy, xx, 50, 200, 0.10)
    # a desk by the way in, its scientist slumped over it
    dx = 350
    dtop = GY - 13
    bones.blit(C, bones.DESK, dx - 4, GY)
    C.rect(dx + 8, dtop, 30, 2, "46505e")
    C.rect(dx + 8, dtop, 30, 1, "76828f")
    C.rect(dx + 10, dtop + 2, 2, GY - dtop - 2, "262d39")
    C.rect(dx + 34, dtop + 2, 2, GY - dtop - 2, "262d39")
    C.rect(dx + 24, dtop - 11, 12, 9, "151a22")
    C.rect(dx + 25, dtop - 10, 10, 6, "0b1a14")
    C.light(dx + 25, dtop - 10, 0.0, HUE_COLD, 10, 6, halo=4, power=0.35)
    C.rect(dx + 29, dtop - 2, 2, 2, "262d39")
    # its chair
    C.rect(dx - 4, GY - 6, 9, 2, "262d39")
    C.rect(dx - 5, GY - 16, 2, 12, "262d39")
    C.rect(dx, GY - 4, 1, 4, "1d232d")
    # scattered sheets
    for px_, py_ in ((dx + 44, GY - 1), (dx + 51, GY - 1), (dx + 20, dtop - 1)):
        C.rect(px_, py_, 5, 1, "c8c2ae")
    # slumped against the second tank's plinth
    bones.blit(C, bones.SIT, TANKS[1] + 25, GY)
    # face down between the third and the fourth, a clipboard out of reach
    bones.blit(C, bones.PRONE, (TANKS[2] + TANKS[3]) // 2 - 18, GY + 1)
    cx_ = (TANKS[2] + TANKS[3]) // 2 + 14
    C.rect(cx_, GY - 2, 6, 2, "6b4512")
    C.rect(cx_ + 1, GY - 2, 4, 1, "e8e2cf")

    # -- C. the deployment cradle
    C.paint(rect_mask(W, H, TANKS[-1] - 10, RAIL_Y - 2, CRADLE + 30 - TANKS[-1] + 10, 4), np.clip(0.5 - (yy == RAIL_Y + 1) * 0.2 + 0 * xx, 0, 1), METAL)
    C.rect(TANKS[-1] - 10, RAIL_Y + 2, CRADLE + 40 - TANKS[-1], 1, "07080d")
    for x in range(TANKS[-1], CRADLE + 30, 40):
        C.rect(x, 14, 2, RAIL_Y - 16, "262d39")
    # the hatch in the floor, hazard-striped, and the dark tube under it
    hx0, hx1 = CRADLE - 26, CRADLE + 26
    C.flat(rect_mask(W, H, hx0, GY, hx1 - hx0, 2) & (((xx + yy) // 3) % 2 == 0), "f2b632")
    C.flat(rect_mask(W, H, hx0, GY, hx1 - hx0, 2) & (((xx + yy) // 3) % 2 == 1), "151a22")
    C.flat(rect_mask(W, H, hx0 + 2, GY + 2, hx1 - hx0 - 4, H - GY - 2), "020306")
    for k in range(4):
        C.rect(hx0 + 2, GY + 6 + k * 6, hx1 - hx0 - 4, 1, "0b0d12")
    # the cradle's clamps either side
    for side in (-1, 1):
        cx0 = CRADLE + side * 30 - (6 if side < 0 else 0)
        m = rect_mask(W, H, cx0, 150, 6, GY - 150)
        C.paint(m, np.clip(0.45 + 0 * xx + ((yy % 10) == 0) * -0.12, 0, 1), METAL)
        C.rect(cx0 + (6 if side < 0 else -6), 176, 6, 3, "5f6b78")
        C.light(cx0 + 2, 150, 0.0, HUE_RED, 2, 2, halo=4, power=0.7)
        C.rect(cx0 + 2, 150, 2, 2, "ff4030")
    text_sign(C, "DEPLOYMENT", CRADLE - text3_w("DEPLOYMENT") // 2, 46, "f2b632")
    glow_area(C, np.where((np.abs(xx - CRADLE) < 30) & (yy > GY - 40) & (yy < GY), 0.08 * (1 - np.abs(xx - CRADLE) / 30.0) * ((yy - GY + 40) / 40.0), 0), 0.0, HUE_RED)

    bulkhead(DOOR2[0], DOOR2[1], "BRIDGE", "f2b632")

    # -- D. the bridge
    bx0 = DOOR2[1]
    # the window: a frame of ribs round the cut-out
    x0, y0, x1, y1 = WIN
    fr = rect_mask(W, H, x0 - 8, y0 - 8, x1 - x0 + 16, y1 - y0 + 16)
    C.paint(fr, np.clip(lit(fr, round_px=6) * 0.4 + 0.15, 0, 1), METAL)
    hole = rect_mask(W, H, x0, y0, x1 - x0, y1 - y0)
    # round its corners
    for cx, cy in ((x0, y0), (x1 - 1, y0), (x0, y1 - 1), (x1 - 1, y1 - 1)):
        for dx_ in range(4):
            for dy_ in range(4 - dx_):
                hole[cy + (dy_ if cy == y0 else -dy_), cx + (dx_ if cx == x0 else -dx_)] = False
    C.a[hole] = 0
    C.rgb[hole] = 0
    for rx in range(x0 + 120, x1, 120):
        m = rect_mask(W, H, rx - 2, y0, 4, y1 - y0)
        C.paint(m, np.clip(0.3 + (xx == rx - 2) * 0.2 + 0 * yy, 0, 1), METAL)
    C.rect(x0 - 8, y1 + 8, x1 - x0 + 16, 1, "07080d")
    # the consoles under the window: sloped desks with screens
    for cx0 in range(x0, x1, 90):
        desk = poly_mask(W, H, [(cx0 + 4, 176), (cx0 + 86, 176), (cx0 + 86, 186), (cx0 + 4, 186)])
        C.paint(desk, np.clip(0.4 + 0 * xx + 0 * yy, 0, 1), METAL)
        C.rect(cx0 + 4, 186, 82, GY - 186, "151a22")
        C.rect(cx0 + 4, 176, 82, 1, "8a96a3")
        for k in range(3):
            sx0 = cx0 + 10 + k * 26
            C.rect(sx0, 166, 20, 10, "0b1620" if (k + cx0) % 3 else "1a0b0b")
            C.light(sx0, 166, 0.0, HUE_COLD if (k + cx0) % 3 else HUE_RED, 20, 10, halo=4, power=0.32)
        for k in range(10):
            C.px(cx0 + 8 + k * 8, 180, ["6aff8a", "ffb040", "7fe0ff"][k % 3])
    # the helm chairs, swung round to face the room, and their crew (#486
    # notes 2): one slumped in its chair, one slid out of it onto its back,
    # legs still over the seat, and one that got out and crawled for the
    # console, its chair empty behind it
    bones.blit(C, bones.CHAIR_SLUMP, CHAIRS[0] - bones.CHAIR_SLUMP_X, GY)
    bones.blit(C, bones.CHAIR_SLID, CHAIRS[1] - bones.CHAIR_SLID_X, GY)
    bones.blit(C, bones.CHAIR, CHAIRS[2] - 9, GY)
    bones.blit(C, bones.PRONE_CREW, CHAIRS[2] + 12, GY + 1)
    # one on the floor by the door, on its back
    bones.blit(C, bones.ON_BACK, bx0 + 26, GY + 1, flip=True)
    # the system console at the end: a standing terminal facing the room
    tx0, ty0, tw, th = TERM_SCREEN
    m = rect_mask(W, H, tx0 - 6, ty0 - 6, tw + 12, th + 12)
    C.paint(m, np.clip(lit(m, round_px=4) * 0.45 + 0.2, 0, 1), METAL)
    C.rect(tx0, ty0, tw, th, "03100a")
    C.light(tx0, ty0, 0.0, HUE_COLD, tw, th, halo=8, power=0.35)
    stand = rect_mask(W, H, TERM - 5, ty0 + th + 6, 10, GY - ty0 - th - 6)
    C.paint(stand, np.clip(0.35 + 0 * xx + 0 * yy, 0, 1), METAL)
    kb = poly_mask(W, H, [(tx0 - 4, ty0 + th + 8), (tx0 + tw + 4, ty0 + th + 8), (tx0 + tw + 8, ty0 + th + 13), (tx0 - 8, ty0 + th + 13)])
    C.paint(kb, np.clip(0.5 + 0 * xx + 0 * yy, 0, 1), METAL)
    for k in range(8):
        C.px(tx0 - 2 + k * 4, ty0 + th + 10, "1d232d")
    text_sign(C, "SYSTEM", TERM - text3_w("SYSTEM") // 2, ty0 - 22, "7fe0ff")
    # the bridge's lamps, low; a red one turning
    for lx in (1010, 1460):
        lamp_down(C, lx, 15, 0.0, HUE_SODIUM, yy, xx, 30, 170, 0.12)
    C.rect(DOOR2[1] + 8, 20, 4, 3, "ff4030")
    C.light(DOOR2[1] + 8, 20, 0.0, HUE_RED, 4, 3, halo=10, power=0.9)
    # the end wall
    C.paint(rect_mask(W, H, W - 8, 14, 8, GY - 14), np.full((H, W), 0.28), METAL)
    return C


def paint_back(rng):
    """Seen through the tanks' liquid: the hall's far wall, a lattice of
    pipes and the cold lamps, soft."""
    C = Canvas(W, H)
    yy, xx = np.mgrid[0:H, 0:W]
    v = 0.18 + (fbm(H, W, 40, 60, rng, 3) - 0.5) * 0.1 + ((xx % 22) < 2) * 0.08 - (yy / H) * 0.08
    m = (xx >= TANKS[0] - 40) & (xx < TANKS[-1] + 40)
    C.paint(m, np.clip(v, 0, 1), COLD_WALL)
    for y in range(40, 200, 34):
        C.flat(m & (yy >= y) & (yy < y + 2), "22384a")
    return C


def paint_sat():
    """HS-01 up close: the drum with its band, two wide wings, the dish, the
    hauler's dock on its left side, the deployment tube's mouth in its belly
    and the red lamp under it."""
    w, h = 240, 120
    C = Canvas(w, h)
    yy, xx = np.mgrid[0:h, 0:w]
    cx = 120
    # the wings
    for s in (-1, 1):
        x0 = 10 if s < 0 else 152
        C.rect(x0, 44, 78, 30, "0f1124")
        for i in range(6):
            for j in range(3):
                px_, py_ = x0 + 2 + i * 13, 46 + j * 9
                m = rect_mask(w, h, px_, py_, 12, 8)
                C.paint(m, np.clip(0.45 + (yy == py_) * 0.25 - ((xx - px_) > 8) * 0.1 + 0 * xx, 0, 1), WING)
                C.px(px_ + 2, py_ + 2, "bfd7e7")
        C.rect(88 if s < 0 else 140, 57, 12, 4, "6b6f86")
    # the drum
    drum = rect_mask(w, h, 98, 26, 44, 66)
    v = np.clip(0.62 - (xx - 98) / 70.0 + ((xx - 98) < 6) * 0.25 - ((yy - 26) % 12 == 0) * 0.06, 0, 1)
    C.paint(drum, v, DRUM)
    C.flat(outline_of(drum), "1a1b26")
    band = rect_mask(w, h, 98, 50, 44, 10)
    C.paint(band, np.clip(0.6 - (xx - 98) / 80.0 + (yy == 50) * 0.3 + 0 * yy, 0, 1), BAND)
    text3(C, "HS-01", 110, 53, "2a1408")
    # windows round the drum: the bridge's, a strip of portholes
    for k in range(5):
        C.rect(102 + k * 8, 34, 4, 3, "0b1a24")
        C.px(102 + k * 8, 34, "7fe0ff")
        C.light(102 + k * 8, 34, 0.0, HUE_COLD, 4, 3, halo=3, power=0.4)
    # the dish on top
    C.rect(112, 20, 16, 6, "4a4d66")
    for j in range(7):
        C.rect(106 - j, 19 - j, 28 + j * 2, 1, "c9cede" if j > 3 else "8a8fa6")
    C.rect(118, 2, 4, 6, "6b6f86")
    # the dock on the drum's left, under the wing: the airlock the hauler
    # noses into (inside, receiving's DOCK 1)
    port = rect_mask(w, h, 93, 78, 6, 12)
    C.paint(port, np.clip(0.55 - (yy - 78) / 30.0 + (xx == 93) * 0.2 + 0 * xx, 0, 1), DRUM)
    C.flat(outline_of(port), "1a1b26")
    C.rect(92, 81, 1, 6, "07080d")
    for k in range(3):
        C.px(95, 80 + k * 4, "f2b632")
    C.px(96, 76, "f2b632")
    C.light(96, 76, 0.0, HUE_SODIUM, 1, 1, halo=4, power=0.8)
    # the deployment tube in the belly: a collar, its doors open
    C.rect(104, 92, 32, 8, "4a4d66")
    C.rect(104, 92, 32, 1, "a9aec2")
    C.rect(110, 100, 20, 6, "2a2c3c")
    C.rect(112, 100, 16, 6, "07080d")
    C.flat(rect_mask(w, h, 104, 96, 32, 2) & (((xx + yy) // 2) % 2 == 0), "f2b632")
    C.rect(117, 106, 6, 8, "6b6f86")
    C.rect(118, 113, 4, 3, "ff4030")
    C.light(118, 113, 0.0, HUE_RED, 4, 3, halo=8, power=1.0)
    return C


def paint_haul():
    """The hauler from far off: the long dark hull, the yellow stripe, the
    pods under it, its lamps."""
    w, h = 48, 18
    C = Canvas(w, h)
    C.rect(4, 4, 40, 7, "151a22")
    C.rect(2, 6, 3, 4, "151a22")
    C.rect(44, 5, 2, 5, "151a22")
    C.rect(4, 4, 40, 1, "46505e")
    C.rect(4, 8, 40, 1, "d9951f")
    for x, ww in ((6, 6), (20, 8), (36, 6)):
        C.rect(x, 11, ww, 3, "1d232d")
    for x in (12, 18, 28, 32):
        C.rect(x, 2, 3, 2, ["a8721c", "6b2e1c", "2a4f58", "343c48"][x % 4])
    C.rect(38, 1, 3, 3, "1d232d")
    C.px(24, 14, "7fe0ff")
    C.light(24, 14, 0.0, HUE_COLD, 1, 1, halo=3, power=0.9)
    for x in (8, 39):
        C.px(x, 14, "7fe0ff")
        C.light(x, 14, 0.0, HUE_COLD, 1, 1, halo=3, power=0.7)
    C.px(5, 5, "ff4030")
    C.light(5, 5, 0.0, HUE_RED, 1, 1, halo=2, power=0.9)
    return C


def paint_corridor(rng, back=False):
    """The corridor's bare shell: plated wall, the ceiling, the floor, no
    lamps (in step with the patterns either side: x counted from DOOR1[0])."""
    w, at = CORRIDOR, DOOR1[0]
    K = Canvas(w, H)
    yy, xx = np.mgrid[0:H, 0:w]
    gx = xx + at
    if back:
        K.paint(np.ones((H, w), bool), np.clip(0.12 - (yy / H) * 0.06 + 0 * xx, 0, 1), COLD_WALL)
        return K
    plate_wall(K, 0, w, 0, GY, METAL, rng, 0.18)
    K.paint(rect_mask(w, H, 0, 0, w, 14), np.clip(0.18 + ((gx % 24) < 2) * 0.1 + 0 * yy, 0, 1), METAL)
    K.rect(0, 14, w, 1, "07080d")
    for x in range(0, w):
        if (x + at) % 96 < 6:
            K.rect(x, 0, 1, 14, "151a22")
    fl = yy >= GY
    K.paint(fl, np.clip(0.38 - (yy - GY) / 40.0 - ((gx % 8) == 0) * 0.06, 0, 1), METAL)
    K.rect(0, GY, w, 1, "8a96a3")
    K.rect(0, GY + 1, w, 1, "46505e")
    for x in range(0, w):
        if (x + at) % 4 == 0:
            K.px(x, GY + 6, "0d1017")
        if (x + at) % 4 == 2:
            K.px(x, GY + 10, "0d1017")
    K.paint(rect_mask(w, H, 0, GY + 14, w, H - GY - 14), np.full((H, w), 0.04), METAL)
    return K


def splice_corridor(C, K):
    """A copy of C with the corridor K put in at DOOR1[0]."""
    at = DOOR1[0]
    D = Canvas(C.w + K.w, C.h)
    for name in ("rgb", "a", "li", "lo", "lh"):
        src, dst, mid = getattr(C, name), getattr(D, name), getattr(K, name)
        dst[:, :at] = src[:, :at]
        dst[:, at:at + K.w] = mid
        dst[:, at + K.w:] = src[:, at:]
    return D


if __name__ == "__main__":
    rng = np.random.default_rng(23112)
    main = paint_main(rng)
    back = paint_back(rng)
    crng = np.random.default_rng(23486)
    main = splice_corridor(main, paint_corridor(crng))
    main.save("st_main")
    back = splice_corridor(back, paint_corridor(crng, back=True))
    back.save("st_back", lights=False)
    sat = paint_sat()
    sat.save("st_sat")
    haul = paint_haul()
    haul.save("st_haul")
    for i, x in enumerate((0, 300, 720, 1000, 1200)):
        print(qpreview([(back, -x, 0), (main, -x, 0)], 480, 240, "pv_st_%d" % i, 3))
    print(qpreview([(sat, 0, 0)], 240, 120, "pv_st_sat", 4, bg=(4, 4, 12)))
    print(qpreview([(haul, 0, 0)], 48, 18, "pv_st_haul", 8, bg=(4, 4, 12)))

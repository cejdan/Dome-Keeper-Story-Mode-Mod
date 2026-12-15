"""The hauler's hold (#482, quota/scene_hold.gd): the walk from the intake
to the boardroom door, 640 px tall so the camera can tilt up.

  hold_main    2600 x 640   the walk: the intake (a porthole on the planet
                            left behind), the furnace, the pod racks (the
                            keeper's own pod and the next one), the memorial
                            wall, the boardroom door
  hold_mid     1600 x 640   racks further back, dark against the haze (x 0.45)
  hold_far     1000 x 640   the hall going on for ever: haze lit by pod
                            lights in their thousands (x 0.15)
  hold_front    640 x 640   pipes and posts in front, near black (tiles, x 1.4)
  hold_door      36 x 112   one leaf of the boardroom door (the scene slides
                            them apart)

The look: dark things against lit haze; the light comes from the pods'
glass, the furnace and the candles under the plaques (the _l maps).

Lights (quota/shaders/qlights.gdshader): G is when a light wakes. The intake
and the furnace are on from the start (G 0); the pods wake with the
keeper's walk (G 0.02 .. 0.45 by x); the memorial wall's candles wake from
the bottom up as the camera tilts (G 0.5 .. 1.0 by height).

Run from the Dome Keeper folder: ../tools/art-venv/Scripts/python.exe art/tools/quota/hold.py"""
from qkit import *

W, H = 2600, 640
GY = 600
FURNACE = (620, 392)          # the maw's middle
MAW_R = 112
PORT = (176, 382)             # the porthole's middle
PORT_R = 62
POD_X = (880, 1960)
POD_W, POD_H = 22, 54
TIER = 64
RACK_COLS = 4
RACK_STEP = RACK_COLS * 32 + 30
MY_POD = 1580                 # the keeper's pod's left edge (quota/scene_hold.gd MY_POD)
NEXT_POD = MY_POD + 32
WALL_X = (1990, 2440)
NAMES_Y = GY - 74             # the named row's top (scene_hold.gd NAMES_Y)
DOOR_X = 2490                 # the door's middle

HOT = ramp("0c0406", "2a0a08", "5a160a", "8f2a0c", "c8480e", "f07a1c", "ffb040", "ffe08a", "fff6d8")
BRONZE = ramp("120a06", "1e1309", "2e1d0e", "4a3018", "6b4a22", "8f6a30", "b08a44", "d4b060")
WALLHEAT = ramp("07080d", "0d1017", "151a22", "1d1c22", "2e1714", "4a2018", "6b2e1c", "8f4422", "b0612e")
HAZE = ramp("05060b", "080b14", "0b111c", "0f1826", "132131", "18293b", "1d3346")
COLD_DARK = ramp("05070c", "0a0f18", "0f1622", "15202d", "1d2a38", "283746", "34465a")


def pod_wake(x):
    return 0.02 + 0.43 * float(np.clip((x - POD_X[0]) / (POD_X[1] - POD_X[0]), 0, 1))


def wall_wake(y):
    return 0.5 + 0.5 * float(np.clip((GY - y) / (GY - 20), 0, 1))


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


def truss(C, x, y, w, h, col, v0, yy, xx):
    """A lattice girder, upright."""
    m = (xx >= x) & (xx < x + w) & (yy >= y) & (yy < y + h)
    e = m & ((xx == x) | (xx == x + w - 1))
    diag = m & ((((yy - y) + (xx - x)) % (w * 2) == 0) | (((yy - y) - (xx - x)) % (w * 2) == 0))
    s = e | diag
    C.paint(s, np.full((C.h, C.w), v0) + (xx == x) * 0.08, col)


# ---- one pod, painted on its own small canvas --------------------------------------------

def pod(rng, state="sleep", big=False, dim=0.0, wake=0.1):
    """An upright cryo pod: a Canvas with the pod's top left at (12, 2).
    state: sleep, empty, open, thaw."""
    w, h = (POD_W, POD_H) if big else (16, 40)
    PW, PH = w + 14, h + 4
    C = Canvas(PW, PH)
    yy, xx = np.mgrid[0:PH, 0:PW]
    x, y = 12, 2
    body = np.zeros((PH, PW), bool)
    body[y + 3:y + h - 3, x:x + w] = True
    body[y:y + 3, x + 2:x + w - 2] = True
    body[y + h - 3:y + h, x + 2:x + w - 2] = True
    C.flat(outline_of(body), "030409")
    # the casing: dark, a cold rim of light on its left edge from the glass beside it
    v = 0.30 - (xx - x) / w * 0.14 - (yy - y) / h * 0.08 - dim * 0.25
    v += ((xx == x) | (xx == x + 1)) * 0.22 * (1 - dim)
    C.paint(body, np.clip(v, 0, 1), COLD_DARK)
    gx, gy, gw, gh = x + 3, y + 7, w - 6, h - 16
    glass = np.zeros((PH, PW), bool)
    glass[gy + 2:gy + gh - 2, gx:gx + gw] = True
    glass[gy:gy + 2, gx + 1:gx + gw - 1] = True
    glass[gy + gh - 2:gy + gh, gx + 1:gx + gw - 1] = True
    frost = fbm(PH, PW, 2.5, 2.5, rng, 2)
    if state in ("sleep", "thaw"):
        gv = 0.5 + (frost - 0.5) * 0.55 + (gy + gh - yy) / gh * 0.22 - dim * 0.3
        C.paint(glass, np.clip(gv, 0, 1), GLASS)
        cx = gx + gw / 2
        head = ellipse_mask(PW, PH, cx, gy + gh * 0.28, gw * 0.23, gw * 0.27)
        neck = (np.abs(xx + 0.5 - cx) < gw * 0.12) & (yy > gy + gh * 0.4) & (yy < gy + gh * 0.56)
        shoulders = poly_mask(PW, PH, [(cx - gw * 0.5, gy + gh), (cx + gw * 0.5, gy + gh), (cx + gw * 0.42, gy + gh * 0.56), (cx - gw * 0.42, gy + gh * 0.56)])
        sil = (head | neck | shoulders) & glass
        C.paint(sil, np.clip(0.14 + (frost - 0.5) * 0.2 - dim * 0.06, 0, 1), GLASS)
        C.paint(glass & (yy < gy + 2 + (frost * 5).astype(int)), np.full((PH, PW), 0.9 - dim * 0.3), GLASS)
        # the glass glows: the pod's own cold light
        gl = np.where(glass, (0.32 + (frost - 0.5) * 0.2) * (1 - dim * 0.6), 0) * (~sil) + np.where(sil, 0.06, 0)
        glow_area(C, gl, wake, HUE_COLD)
    elif state == "empty":
        C.paint(glass, np.clip(0.1 + (yy - gy) / gh * 0.04 + 0 * xx, 0, 1), GLASS)
    elif state == "open":
        C.paint(glass, np.clip(0.16 + (gy + gh - yy) / gh * 0.12 + 0 * xx, 0, 1), COLD_DARK)
        C.flat(rect_mask(PW, PH, gx + 2, gy + gh - 6, gw - 4, 2), "283746")
        C.flat(rect_mask(PW, PH, gx + gw // 2 - 3, gy + 2, 6, 2), "283746")
        # restraints hanging loose
        for sx in (gx + 2, gx + gw - 3):
            C.flat(rect_mask(PW, PH, sx, gy + 10, 1, 9), "46505e")
        door = poly_mask(PW, PH, [(x - 11, gy - 1), (x, gy + 1), (x, gy + gh + 1), (x - 11, gy + gh - 1)])
        C.flat(outline_of(door), "030409")
        C.paint(door, np.clip(0.18 + (xx - x + 11) / 11 * 0.16, 0, 1), GLASS)
        C.paint(door & (yy < gy + 4), np.full((PH, PW), 0.6), GLASS)
    C.flat(edge_of(glass), "0a0f18")
    lx, ly = x + w // 2 - 1, y + 3
    if state in ("sleep", "thaw"):
        C.rect(lx, ly, 2, 1, "bff4ff" if state == "sleep" else "ff6040")
        C.light(lx, ly, wake, HUE_COLD if state == "sleep" else HUE_RED, 2, 1, halo=4 if big else 2, power=0.9 - dim * 0.4)
    else:
        C.rect(lx, ly, 2, 1, "15202d")
    C.flat(rect_mask(PW, PH, x + 3, y + h - 7, w - 6, 3), "0a0f18")
    if big:
        C.rect(x + 4, y + h - 6, w - 8, 1, "283746")
    return C


# ---- the main layer ------------------------------------------------------------------------

def paint_main(rng):
    C = Canvas(W, H)
    yy, xx = np.mgrid[0:H, 0:W]
    gr = grime(H, W, rng, 0.18)
    tex = fbm(H, W, 6, 30, rng, 3)
    fx, fy = FURNACE
    dF = np.hypot(xx - fx, (yy - fy) * 1.1)
    heat = np.clip(1 - dF / 520.0, 0, 1) ** 1.8

    # ---- the walls: plated, dark; the furnace's heat on them ----------------------------------
    wall = np.zeros((H, W), bool)
    wall[:, :POD_X[0] - 22] = True
    wall[:, WALL_X[0] - 30:] = True
    v = 0.18 - gr * 0.7 + tex * 0.05
    for sx in range(0, W, 64):
        v[:, sx] -= 0.05
        v[:, sx + 1] += 0.02
    for sy in range(40, GY, 48):
        v[sy, :] -= 0.05
    C.paint(wall, np.clip(v * 0.6 + heat * 0.75, 0, 1), WALLHEAT)
    # the wall's edge where the hall opens up
    C.paint(wall & (np.abs(xx - (POD_X[0] - 23)) < 6), np.clip(0.25 + heat * 0.4 + 0 * yy, 0, 1), WALLHEAT)
    ceil = (yy < 26)
    C.paint(ceil, np.clip(0.1 - gr * 0.3 + (yy == 25) * 0.12 + heat * 0.3, 0, 1), WALLHEAT)
    for x in range(0, W, 60):
        C.rect(x, 26, 2, 10, "0d1017")
    C.rect(0, 36, W, 2, "0d1017")

    # ---- A. the intake: the porthole, the conveyor, the hopper ----------------------------------
    px_, py_ = PORT
    dP = np.hypot(xx - px_, yy - py_)
    port = dP < PORT_R
    rim = (dP >= PORT_R) & (dP < PORT_R + 10)
    C.flat(outline_of(port | rim), "030409")
    C.paint(rim, np.clip(0.35 - (yy - py_) / 160.0 + ((dP - PORT_R) < 2) * 0.2 - gr * 0.4, 0, 1), METAL)
    for a in range(16):
        t = a * np.pi / 8
        C.px(px_ + np.cos(t) * (PORT_R + 5), py_ + np.sin(t) * (PORT_R + 5), "07080d")
        C.px(px_ + np.cos(t) * (PORT_R + 5) - 1, py_ + np.sin(t) * (PORT_R + 5) - 1, "76828f")
    # through it: space, and the planet the keeper left, its night side, a thin lit rim
    sky = port.copy()
    C.flat(sky, "04040a")
    for i in range(120):
        sx, sy = int(px_ + rng.uniform(-PORT_R, PORT_R)), int(py_ + rng.uniform(-PORT_R, PORT_R))
        if 0 <= sy < H and port[sy, sx]:
            C.px(sx, sy, rng.choice(["bfd7e7", "ffecd6", "5f6b78", "46505e"]))
    pc = (px_ - 30, py_ + 210)
    dPl = np.hypot(xx - pc[0], yy - pc[1])
    planet = port & (dPl < 200)
    shade = np.clip(((xx - pc[0]) * -0.3 + (yy - pc[1]) * -0.95) / 200.0, 0, 1)
    PLAN = ramp("06040c", "120a1e", "1e1230", "2e1a44", "452659", "6a3a70", "a85a7a", "f2a07a")
    C.paint(planet, np.clip(shade ** 2.2 * 0.9 + fbm(H, W, 8, 20, rng, 3) * 0.12 - 0.05, 0, 1), PLAN)
    limb = port & (dPl >= 197) & (dPl < 200)
    C.flat(limb, "f2a07a")
    # the glass's sheen
    sheen = port & (np.abs((xx - px_) + (yy - py_) * 0.8 + 20) < 3)
    C.rgb[sheen] = C.rgb[sheen] * 0.6 + np.array([60, 80, 100])
    glow_area(C, np.where(port & (dPl >= 194) & (dPl < 202), 0.35, 0.0), 0.0, HUE_SODIUM)
    text3(C, "VIEWPORT 3", px_ - text3_w("VIEWPORT 3") // 2, py_ + PORT_R + 16, "46505e")

    belt_y = 548
    C.flat(rect_mask(W, H, 0, belt_y - 1, 352, 1), "030409")
    C.paint(rect_mask(W, H, 0, belt_y, 352, 3), np.full((H, W), 0.35), METAL)
    C.paint(rect_mask(W, H, 0, belt_y + 3, 352, 10), np.clip(0.22 - (yy - belt_y) / 40.0 + 0 * xx, 0, 1), METAL)
    for x in range(4, 352, 12):
        C.flat(ellipse_mask(W, H, x + 3, belt_y + 8, 3, 3) & (np.abs(xx - x - 3) < 4), "283746")
        C.px(x + 2, belt_y + 6, "5f6b78")
    for x in range(20, 352, 80):
        C.rect(x, belt_y + 13, 4, GY - belt_y - 13, "0d1017")
        C.rect(x + 1, belt_y + 13, 1, GY - belt_y - 13, "1d232d")
    hop = poly_mask(W, H, [(336, 500), (398, 500), (386, 556), (350, 556)])
    C.flat(outline_of(hop), "030409")
    C.paint(hop, np.clip(lit(hop, (-0.5, -0.6, 0.5), 8.0) * 0.4 + 0.1 + heat[...] * 0.3, 0, 1), WALLHEAT)
    stripe = hop & (yy >= 504) & (yy <= 509)
    C.flat(stripe & (((xx + yy) // 3) % 2 == 0), "d9951f")
    # the ore pipe: up from the hopper, over, and down into the furnace's chute
    pipe = rect_mask(W, H, 356, 150, 22, 350) | rect_mask(W, H, 356, 150, 276, 22) | rect_mask(W, H, fx - 12, 150, 24, fy - MAW_R - 150 + 6)
    C.flat(outline_of(pipe), "030409")
    pv = np.where(rect_mask(W, H, 356, 150, 276, 22), 0.5 - np.abs(yy - 155) / 22.0, 0.5 - np.abs(xx - 361) / 22.0)
    pv = np.where(rect_mask(W, H, fx - 12, 172, 24, 400), 0.5 - np.abs(xx - fx + 7) / 24.0, pv)
    C.paint(pipe, np.clip(pv - gr * 0.4 + heat * 0.5, 0, 1), WALLHEAT)
    for py in range(180, 500, 40):
        C.rect(354, py, 26, 2, "0d1017")
    for qx in range(400, 600, 40):
        C.rect(qx, 148, 2, 26, "0d1017")
    C.rect(fx - 14, fy - MAW_R - 6, 28, 4, "1d232d")
    text3(C, "INTAKE", 30, 524, "6b4512")
    text3(C, "ORE TO FUEL", 420, 132, "a8721c")
    # work lamps over the belt, shafts of light down to it
    for lx in (60, 250):
        C.rect(lx - 6, 290, 12, 4, "1d232d")
        C.rect(lx - 4, 294, 8, 1, "ffe6b0")
        C.light(lx - 4, 294, 0.0, HUE_SODIUM, 8, 1, halo=5, power=1.0)
        for y in range(36, 290, 3):
            C.rect(lx, y, 1, 2, "0d1017")
        shaft(C, lx, 296, 46, 260, 0.16, 0.0, HUE_SODIUM, yy, xx)
    C.rect(318, 524, 2, 2, "ff4030")
    C.light(318, 524, 0.0, HUE_RED, 2, 2, halo=6)

    # ---- B. the furnace -------------------------------------------------------------------------
    dM = np.hypot(xx - fx, yy - fy)
    ring = (dM < MAW_R + 30) & (dM >= MAW_R)
    housing = poly_mask(W, H, [(fx - MAW_R - 46, GY), (fx - MAW_R - 30, fy - 20), (fx + MAW_R + 30, fy - 20), (fx + MAW_R + 46, GY)]) & ~(dM < MAW_R + 30)
    C.flat(outline_of(ring | (dM < MAW_R) | housing), "030409")
    hv = 0.2 + heat * 0.5 - gr * 0.5 + tex * 0.05 - np.clip((yy - fy) / 400.0, 0, 0.2)
    for sx in range(fx - MAW_R - 40, fx + MAW_R + 46, 22):
        hv[:, sx] -= 0.06
    C.paint(housing, np.clip(hv, 0, 1), WALLHEAT)
    ang = np.arctan2(yy - fy, xx - fx)
    rv = 0.45 + 0.35 * np.clip((MAW_R + 30 - dM) / 30.0, 0, 1) * (0.6 - 0.4 * np.sin(ang)) - gr * 0.4
    seg = (np.abs(((ang + np.pi) / (np.pi / 12)) % 1.0 - 0.5) > 0.46)
    rv -= seg * 0.3
    rv += ((dM - MAW_R) < 3) * 0.25
    C.paint(ring, np.clip(rv, 0, 1), WALLHEAT)
    for a in range(24):
        t = a * np.pi / 12 + np.pi / 24
        C.px(fx + np.cos(t) * (MAW_R + 20), fy + np.sin(t) * (MAW_R + 20), "07080d")
        C.px(fx + np.cos(t) * (MAW_R + 20) - 1, fy + np.sin(t) * (MAW_R + 20) - 1, "f07a1c")
    maw = dM < MAW_R
    swirl = fbm(H, W, 9, 9, rng, 4)
    # a vortex: the swirl twisted round the middle
    twist = np.sin(ang * 3 + dM / 14.0) * 0.18
    mv = np.clip(1.12 - (dM / MAW_R) ** 1.4 * 0.95 + (swirl - 0.5) * 0.55 + twist, 0, 1)
    C.paint(maw, mv, HOT)
    # light: the maw itself, then a wide warm spill over the room
    glow_area(C, np.where(maw, 0.12 + mv ** 2 * 0.4, 0.0), 0.0, HUE_SODIUM)
    spill = np.clip(1 - dM / 460.0, 0, 1) ** 2.2 * 0.3 * (~maw)
    spill = np.floor(spill * 30 + bayer(H, W) * 0.9) / 30.0
    glow_area(C, spill, 0.0, HUE_SODIUM)
    # the fuel gauge
    gx, gy = 436, 300
    face = ellipse_mask(W, H, gx, gy, 38, 38)
    C.flat(outline_of(face), "030409")
    C.paint(face, np.clip(0.4 - np.hypot(xx - gx + 10, yy - gy + 10) / 90.0 + heat * 0.3, 0, 1), WALLHEAT)
    C.flat(ellipse_mask(W, H, gx, gy, 32, 32), "0b0608")
    for k in range(11):
        t = np.pi + k * np.pi / 10
        for r in range(25, 30):
            C.px(gx + np.cos(t) * r, gy + np.sin(t) * r, "ffd46a" if k < 10 else "ff4030")
    for r in range(0, 26):
        C.px(gx + r * 0.985, gy - r * 0.17, "ff6040")
    C.flat(ellipse_mask(W, H, gx, gy, 3, 3), "a9b3bd")
    text5(C, "FUEL", gx - text5_w("FUEL", 1) // 2, gy + 9, "ffd46a")
    text3(C, "100%", gx - text3_w("100%") // 2, gy + 19, "ff6040")
    glow_area(C, np.where(ellipse_mask(W, H, gx, gy, 32, 32) & (yy < gy + 2), 0.18, 0.0), 0.0, HUE_SODIUM)
    s = "NEXT SITE: IN RANGE"
    C.rect(fx + MAW_R + 56, 246, text3_w(s) + 8, 11, "0b0608")
    text3(C, s, fx + MAW_R + 60, 249, "ffb454")
    glow_area(C, np.where(rect_mask(W, H, fx + MAW_R + 56, 246, text3_w(s) + 8, 11), 0.12, 0.0), 0.0, HUE_SODIUM)
    # pipes out of the furnace, running right along the wall to everything else
    for i, py in enumerate((318, 334, 350)):
        p = rect_mask(W, H, fx + MAW_R + 24, py, POD_X[1] - fx - MAW_R - 24, 8)
        C.flat(outline_of(p), "030409")
        C.paint(p, np.clip(0.4 - np.abs(yy - py - 3) / 8.0 - gr * 0.4 + heat * 0.4, 0, 1), WALLHEAT if i == 1 else COLD_DARK)

    # ---- C. the pod racks -------------------------------------------------------------------
    racks = []
    x = POD_X[0]
    while x + RACK_COLS * 32 <= POD_X[1]:
        racks.append(x)
        x += RACK_STEP
    if not any(rx <= MY_POD < rx + RACK_COLS * 32 and (MY_POD - rx - 4) % 32 == 0 for rx in racks):
        raise SystemExit("MY_POD isn't a pod's place in a rack")
    top_y = GY - 4 * TIER - 34
    for ri, rx in enumerate(racks):
        for tier in range(4):
            base = GY - tier * TIER
            dim = tier * 0.14
            C.paint(rect_mask(W, H, rx - 6, base - 3, RACK_COLS * 32 + 8, 4), np.full((H, W), 0.42 - dim), COLD_DARK)
            # the tier's back plate, dark: the pods stand against it, the hall shows above it
            C.paint(rect_mask(W, H, rx - 6, base - TIER + 6, RACK_COLS * 32 + 8, TIER - 9), np.clip(0.12 - dim * 0.3 + (yy - base) / 600.0 + 0 * xx, 0, 1), COLD_DARK)
            for c in range(RACK_COLS):
                px = rx + c * 32 + 4
                state = "sleep"
                if tier > 0 and rng.random() < 0.13:
                    state = "empty"
                if tier == 0 and px == MY_POD:
                    state = "open"
                if tier == 0 and px == NEXT_POD:
                    state = "thaw"
                big = tier == 0
                h = POD_H if big else 40
                P = pod(rng, state, big, dim, pod_wake(px) if state != "thaw" else 0.0)
                C.over(P, px - 12, base - 3 - h - 2)
            if tier > 0:
                for x2 in range(rx - 6, rx + RACK_COLS * 32 + 2, 16):
                    C.rect(x2, base - 14, 1, 11, "15202d")
                C.rect(rx - 6, base - 14, RACK_COLS * 32 + 8, 1, "283746")
        truss(C, rx - 13, top_y, 7, GY - top_y, COLD_DARK, 0.3, yy, xx)
        truss(C, rx + RACK_COLS * 32 + 3, top_y, 7, GY - top_y, COLD_DARK, 0.24, yy, xx)
        C.paint(rect_mask(W, H, rx - 13, top_y, RACK_COLS * 32 + 23, 6), np.full((H, W), 0.35), COLD_DARK)
        lab = "RACK %d" % (ri + 41)
        text3(C, lab, rx + RACK_COLS * 16 - text3_w(lab) // 2, top_y + 9, "46505e")
        # a lamp on top of each rack, its cone down the front
        lx = rx + RACK_COLS * 16
        C.rect(lx - 3, top_y - 3, 6, 3, "1d232d")
        C.rect(lx - 2, top_y, 4, 1, "bff4ff")
        C.light(lx - 2, top_y, pod_wake(lx), HUE_COLD, 4, 1, halo=6, power=0.9)
        shaft(C, lx, top_y + 2, 60, GY - top_y, 0.07, pod_wake(lx), HUE_COLD, yy, xx)
    # chains into the dark above the racks
    for cx in range(POD_X[0] + 70, POD_X[1], 170):
        for y in range(38, 150 + (cx % 5) * 28, 3):
            C.rect(cx, y, 1, 2, "15202d")
        C.rect(cx - 2, 150 + (cx % 5) * 28, 5, 3, "15202d")

    # ---- the floor of the walk, in front of everything -----------------------------------------
    fl = yy >= GY
    v = 0.16 - (yy - GY) / 70.0 - ((xx % 4 == 0) | (yy % 4 == 0)) * 0.05 + heat * 0.5
    C.paint(fl, np.clip(v, 0, 1), WALLHEAT)
    C.rect(0, GY, W, 1, "46505e")
    C.paint(rect_mask(W, H, 0, GY, W, 1), np.clip(0.3 + heat * 0.8 + 0 * xx, 0, 1), WALLHEAT)
    for x in range(0, W, 48):
        C.rect(x, GY + 2, 1, 6, "07080d")

    # ---- D. the memorial wall ------------------------------------------------------------------
    x0, x1 = WALL_X
    mw = rect_mask(W, H, x0, 30, x1 - x0, GY - 30)
    C.paint(mw, np.clip(0.1 - gr * 0.4 + tex * 0.04, 0, 1), METAL)
    C.flat(edge_of(mw), "15202d")
    pw, ph = 12, 6
    cols = (x1 - x0 - 16) // (pw + 2)
    ox = x0 + (x1 - x0 - cols * (pw + 2)) // 2
    for y in range(56, NAMES_Y - 10, ph + 4):
        for c in range(cols):
            px = ox + c * (pw + 2)
            if rng.random() < 0.06:
                C.rect(px, y, pw, ph, "07080d")
                continue
            k = int(np.clip(round((0.2 + rng.uniform(-0.08, 0.1)) * (len(BRONZE) - 1)), 0, len(BRONZE) - 2))
            C.rect(px, y, pw, ph, BRONZE[k])
            C.rect(px, y, pw, 1, BRONZE[k + 1])
            C.rect(px + 2, y + 2, int(rng.integers(5, pw - 3)), 1, "120a06")
            C.rect(px + 2, y + 4, int(rng.integers(3, pw - 5)), 1, "1e1309")
            # a candle under each: it lights the plate above it
            if rng.random() < 0.9:
                w_ = wall_wake(y) + rng.uniform(-0.01, 0.01)
                C.rect(px + pw // 2, y + ph + 1, 1, 2, "ffd46a")
                C.light(px + pw // 2, y + ph + 1, w_, HUE_SODIUM, 1, 1, halo=4, power=rng.uniform(0.55, 0.9))
                glow_rect(C, px, y, pw, ph, 0.07, w_, HUE_SODIUM)
    title = "IN MEMORY OF OUR VALUED KEEPERS"
    tx = (x0 + x1) // 2 - text5_w(title) // 2
    C.rect(tx - 6, 36, text5_w(title) + 12, 13, "120a06")
    text5(C, title, tx, 39, "d4b060", shadow="120a06")
    glow_area(C, np.where(rect_mask(W, H, tx - 6, 36, text5_w(title) + 12, 13), 0.22, 0.0), 1.0, HUE_SODIUM)
    nw = (cols * (pw + 2)) // 8
    for i in range(8):
        px = ox + i * nw
        m = rect_mask(W, H, px, NAMES_Y, nw - 4, 22)
        C.paint(m, np.clip(0.42 - (yy - NAMES_Y) / 60.0 + 0 * xx, 0, 1), BRONZE)
        C.flat(edge_of(m), "6b4a22")
        C.rect(px + nw // 2 - 2, NAMES_Y + 25, 1, 2, "ffd46a")
        C.light(px + nw // 2 - 2, NAMES_Y + 25, 0.5, HUE_SODIUM, 1, 1, halo=7, power=1.0)
        glow_area(C, np.where(m, 0.14, 0.0), 0.5, HUE_SODIUM)

    # ---- E. the boardroom door -----------------------------------------------------------------
    dx = DOOR_X
    frame_ = rect_mask(W, H, dx - 52, GY - 136, 104, 136)
    C.flat(outline_of(frame_), "030409")
    fv = 0.5 - (yy - (GY - 136)) / 400.0 - gr * 0.6 + tex * 0.1
    C.paint(frame_, np.clip(fv, 0, 1), BRONZE)
    for cx in (dx - 46, dx + 40):
        C.paint(rect_mask(W, H, cx, GY - 120, 6, 120), np.clip(0.7 - np.abs(xx - cx - 2) / 8.0 - gr, 0, 1), BRONZE)
    doorway = rect_mask(W, H, dx - 36, GY - 112, 72, 112)
    C.paint(doorway, np.clip(0.42 - np.abs(xx - dx) / 90.0 + (yy - (GY - 112)) / 300.0, 0, 1), BRONZE[:5])
    sign = "BOARD OF DIRECTORS"
    C.rect(dx - text3_w(sign) // 2 - 4, GY - 132, text3_w(sign) + 8, 9, "120a06")
    text3(C, sign, dx - text3_w(sign) // 2, GY - 130, "ffd46a")
    sx, sy = dx, GY - 152
    C.flat(ellipse_mask(W, H, sx, sy, 9, 9), "d4b060")
    C.flat(ellipse_mask(W, H, sx, sy, 5, 5), "f2b632")
    for a in range(12):
        t = a * np.pi / 6
        for r in range(11, 16):
            C.px(sx + np.cos(t) * r, sy + np.sin(t) * r, "d4b060")
    C.light(sx - 4, sy - 4, 0.0, HUE_SODIUM, 8, 8, halo=16, power=0.7)
    glow_area(C, np.where(doorway, 0.2, 0.0), 0.0, HUE_SODIUM)

    # ---- haze: things high up fade into the dark -------------------------------------------------
    up = np.clip((GY - 280 - yy) / 480.0, 0, 0.5)[..., None]
    C.rgb = C.rgb * (1 - up) + HAZE[2] * up
    return C


def paint_door(rng):
    C = Canvas(36, 112)
    yy, xx = np.mgrid[0:112, 0:36]
    m = np.ones((112, 36), bool)
    v = 0.5 + (xx < 2) * 0.2 - (yy / 400.0) + fbm(112, 36, 4, 18, rng, 2) * 0.1
    C.paint(m, np.clip(v, 0, 1), BRONZE)
    C.flat(edge_of(m), "120a06")
    for py in (14, 54, 94):
        C.flat(edge_of(rect_mask(36, 112, 6, py - 8, 24, 28)), "2e1d0e")
    C.rect(30, 56, 2, 8, "d4b060")
    return C


def paint_mid(rng):
    """Racks further back: dark against the haze, their pods lit."""
    w, h = 1600, 640
    C = Canvas(w, h)
    yy, xx = np.mgrid[0:h, 0:w]
    gy = 560
    x = 20
    while x < w:
        tiers = int(rng.integers(7, 11))
        cols = 4
        top = gy - tiers * 44 - 20
        C.paint(rect_mask(w, h, x - 6, top, cols * 20 + 8, gy - top), np.clip(0.18 + (yy - top) / 2000.0 + 0 * xx, 0, 1), COLD_DARK)
        for tier in range(tiers):
            base = gy - tier * 44
            C.rect(x - 6, base - 2, cols * 20 + 8, 2, "15202d")
            for c in range(cols):
                px = x + c * 20 + 2
                if rng.random() > 0.12:
                    C.rect(px + 3, base - 26, 7, 18, "123042")
                    C.rect(px + 4, base - 25, 5, 3, "2a5a74")
                    glow_rect(C, px + 3, base - 26, 7, 18, 0.1, pod_wake(880 + x / w * 1070), HUE_COLD)
                    C.light(px + 6, base - 31, pod_wake(880 + x / w * 1070), HUE_COLD, 1, 1, halo=2, power=0.6)
                else:
                    C.rect(px + 2, base - 28, 9, 22, "0a0f18")
        C.rect(x - 8, top - 6, 4, gy - top + 80, "0f1622")
        C.rect(x + cols * 20 + 4, top - 6, 4, gy - top + 80, "0f1622")
        x += cols * 20 + int(rng.integers(30, 70))
    C.rect(0, gy, w, 80, "0b111c")
    # it all sits in the haze a little
    up = np.clip(0.25 + (gy - yy) / 900.0, 0, 0.7)[..., None]
    C.rgb = C.rgb * (1 - up) + HAZE[3] * up
    return C


def paint_far(rng):
    """The hall goes on: haze lit by pods in their thousands."""
    w, h = 1000, 640
    C = Canvas(w, h)
    yy, xx = np.mgrid[0:h, 0:w]
    band = np.exp(-((yy - 380) / 230.0) ** 2)
    v = 0.15 + band * 0.55 + (fbm(h, w, 50, 120, rng, 3) - 0.5) * 0.25
    C.paint(np.ones((h, w), bool), np.clip(v, 0, 1), HAZE)
    for depth in range(5, -1, -1):
        k = 1.0 - depth * 0.15
        step_x = max(3, int(9 * k))
        step_y = max(4, int(16 * k))
        top = int(40 + depth * 34)
        bot = int(610 - depth * 30)
        rng2 = np.random.default_rng(100 + depth)
        # the racks' dark faces, then their lights
        gx = int(rng2.integers(0, 40))
        while gx < w:
            rw = int(rng2.integers(30, 70) * k)
            C.rect(gx, top, rw, bot - top, np.array(HAZE[max(0, 3 - depth // 2)]) * (0.5 + depth * 0.06))
            for y in range(bot - 6, top + 4, -step_y):
                for x in range(gx + 2, gx + rw - 2, step_x):
                    if rng2.random() < 0.1 + depth * 0.05:
                        continue
                    when = min(1.0, 0.5 + depth * 0.08 + (bot - y) / 5000.0)
                    C.rect(x, y, 1, 2 if depth < 2 else 1, "3f84a0" if depth < 2 else "2a5a74")
                    C.light(x, y, when, HUE_COLD, 1, 1, halo=1 if depth < 2 else 0, power=0.6 * k)
            gx += rw + int(rng2.integers(10, 40) * k)
    return C


def paint_front(rng):
    """Pipes and posts, near black, tiling across."""
    w, h = 640, 640
    C = Canvas(w, h)
    yy, xx = np.mgrid[0:h, 0:w]
    for x in (40, 300, 520):
        m = rect_mask(w, h, x, h - 74, 8, 74)
        C.paint(m, np.clip(0.14 - np.abs(xx - x - 2) / 14.0, 0, 1), METAL)
        C.rect(x - 2, h - 74, 12, 3, "0d1017")
    C.paint(rect_mask(w, h, 0, h - 64, w, 3), np.full((h, w), 0.14), METAL)
    pipe = rect_mask(w, h, 0, h - 26, w, 16)
    C.paint(pipe, np.clip(0.2 - np.abs(yy - (h - 18)) / 16.0, 0, 1), METAL)
    for x in range(0, w, 80):
        C.rect(x, h - 28, 3, 20, "05060b")
    for x in (130, 430):
        for y in range(0, 90 + (x % 50), 3):
            C.rect(x, y, 2, 2, "07080d")
    return C


def views(main, mid, far, front):
    out = []
    for name, cam, cy in (("pv_intake", 0, 280), ("pv_furnace", 330, 230), ("pv_pods", 1100, 220), ("pv_mine", 1380, 280), ("pv_wall_up", 1900, 0), ("pv_wall", 1900, 280), ("pv_door", 1960, 280)):
        layers = [(far, -int(cam * 0.15), -int(cy * 0.3 + 196)), (mid, -int(cam * 0.45), -int(cy * 0.6 + 112)), (main, -cam, -cy)]
        out.append(qpreview(layers, 640, 360, name, 2))
    return out


if __name__ == "__main__":
    import time
    t0 = time.time()
    rng = np.random.default_rng(4416)
    main = paint_main(rng)
    main.save("hold_main")
    paint_door(rng).save("hold_door", lights=False)
    mid = paint_mid(rng)
    mid.save("hold_mid")
    far = paint_far(rng)
    far.save("hold_far")
    front = paint_front(rng)
    front.save("hold_front", lights=False)
    print(views(main, mid, far, front))
    print("%.1f s" % (time.time() - t0))

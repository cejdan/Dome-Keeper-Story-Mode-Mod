"""The boardroom (#482, quota/scene_board.gd): at the top of the hauler,
behind the gilded door. A long table under a great window on the planet;
the board, twelve of them, still in their chairs since 2214; the company's
sun on the wall over the head of the table, the chair under it empty.

  board_room   960 x 360   the room (the camera pans across it)
  board_win    440 x 190   what the window sees: stars and the planet (behind the room)

The chart the core shows, its eye, the dial and the fleet in the window are
drawn by the scene. Run from the Dome Keeper folder:
../tools/art-venv/Scripts/python.exe art/tools/quota/board.py"""
from qkit import *

W, H = 960, 360
GY = 330                     # the floor
WIN = (170, 40, 440, 190)    # the window: x, y, w, h (board_win fills it)
TABLE = (150, 262, 600)      # x, top y, length
SUN = (830, 128, 58)         # the company's sun over the head: x, y, radius
HEAD_X = 812                 # the head chair (the manager's)
SEATS = [196, 246, 296, 346, 396, 446, 496, 546, 596, 646, 696]
WOOD = ramp("0f0805", "1a0d07", "2a1609", "3b200d", "4f2c12", "6b3d19", "8a5226")
GILT = ramp("3a240a", "6b4512", "a8721c", "d9951f", "f2b632", "ffd46a", "fff2c0")
BONE = ramp("2a2620", "4a443a", "6f6756", "958c75", "b8ae94", "d8cfb4")
LEATHER = ramp("0d0605", "1c0c0a", "2e1410", "421d16", "5a2a1e")
CARPET = ramp("12060a", "1f0a10", "2e0f18", "421520", "5a1c28")


def glow_area(C, value, when, hue):
    m = (value > C.li) & (value > 0.015)
    C.li[m] = value[m]
    C.lo[m] = when
    C.lh[m] = hue


def skeleton(C, x, y, pose, rng):
    """A board member, still seated: x the middle, y the table's top. pose:
    0 upright, 1 slumped to one side, 2 head down on the table, 3 head back."""
    S = Canvas(40, 60)
    cx, base = 20, 44                       # base = the table's top in S
    dx = {0: 0, 1: 3, 2: 1, 3: 0}[pose]
    hy = {0: 10, 1: 14, 2: 34, 3: 8}[pose]
    hx = cx + dx * 2 + (2 if pose == 2 else 0)
    # the suit: dark, the shoulders, a tie of gilt
    sh = poly_mask(40, 60, [(cx - 9 + dx, base), (cx - 8 + dx, hy + 12), (cx - 4 + dx, hy + 9), (cx + 4 + dx, hy + 9), (cx + 8 + dx, hy + 12), (cx + 9 + dx, base)])
    if pose == 2:
        sh = poly_mask(40, 60, [(cx - 9, base), (cx - 8, 26), (cx + 2, 22), (cx + 9, 26), (cx + 9, base)])
    S.flat(outline_of(sh), "07050a")
    S.paint(sh, np.full((60, 40), 0.25), METAL)
    S.rect(cx + dx - 1, hy + 10, 2, 8 if pose != 2 else 3, "a8721c")
    S.rect(cx + dx - 2, hy + 9, 4, 1, "d8cfb4")
    # the collar bones and the neck
    if pose != 2:
        S.rect(hx - 1, hy + 6, 2, 4, "958c75")
    # the skull
    sk = ellipse_mask(40, 60, hx, hy, 4.5, 5.0)
    S.flat(outline_of(sk), "07050a")
    yy, xx = np.mgrid[0:60, 0:40]
    S.paint(sk, np.clip(0.75 - (xx - hx + 2) * 0.05 - (yy - hy + 2) * 0.03, 0, 1), BONE)
    if pose != 2:
        S.rect(hx - 3, hy - 1, 2, 2, "0d0a0a")
        S.rect(hx + 1, hy - 1, 2, 2, "0d0a0a")
        S.px(hx, hy + 2, "2a2620")
        S.rect(hx - 2, hy + 4, 5, 1, "6f6756")
        for tx in range(hx - 2, hx + 3, 2):
            S.px(tx, hy + 4, "2a2620")
    else:
        S.rect(hx - 3, hy - 2, 6, 1, "6f6756")
    # hands on the table, finger bones
    for side in (-1, 1):
        if pose == 3 and side > 0:
            continue
        ax = cx + side * 9 + dx
        S.rect(ax - 1, base - 3, 3, 3, "4a443a")
        S.rect(ax - 2 + (side > 0) * 2, base - 1, 3, 1, "b8ae94")
    C.over(S, x - 20, y - base)


def paint_room(rng):
    C = Canvas(W, H)
    yy, xx = np.mgrid[0:H, 0:W]
    # the wall: dark wood panels, gilt rails, dust
    v = 0.17 + (fbm(H, W, 8, 30, rng, 3) - 0.5) * 0.08 - grime(H, W, rng, 0.12) * 0.8 - np.clip((60 - yy) / 120.0, 0, 1) * 0.1
    v -= (np.abs(((xx - 20) % 80) - 40) > 37) * 0.08
    v += ((yy % 6) == 0) * -0.03
    C.paint(np.ones((H, W), bool), np.clip(v, 0, 1), WOOD)
    for ry in (24, 236):
        C.paint(rect_mask(W, H, 0, ry, W, 4), np.clip(0.3 + (yy == ry) * 0.25 - grime(H, W, rng, 0.2) + 0 * xx, 0, 1), GILT)
    # wainscot panels under the rail
    for px in range(10, W, 80):
        m = rect_mask(W, H, px, 248, 66, 70) ^ rect_mask(W, H, px + 2, 250, 62, 66)
        C.flat(m, "2a1609")
    # the ceiling: coffers and a dead chandelier
    C.paint(yy < 24, np.clip(0.12 + ((xx % 48) < 2) * 0.06 + 0 * yy, 0, 1), WOOD)
    cx = 390
    C.rect(cx, 0, 1, 52, "3a240a")
    ch = poly_mask(W, H, [(cx - 26, 52), (cx + 26, 52), (cx + 14, 66), (cx - 14, 66)])
    C.flat(outline_of(ch), "07050a")
    C.paint(ch, np.clip(0.4 - (yy - 52) / 30.0 + 0 * xx, 0, 1), GILT)
    for k in range(-3, 4):
        C.rect(cx + k * 8, 66, 1, 6 + abs(k) % 2 * 3, "6b4512")
        C.px(cx + k * 8, 72 + abs(k) % 2 * 3, "a9b3bd")
    # cobwebs in the corners
    for (ax, ay, sx, sy) in ((0, 28, 1, 1), (W - 1, 28, -1, 1), (WIN[0] - 4, WIN[1] - 4, 1, 1)):
        for k in range(5):
            C.line((ax, ay + k * 6 * sy), (ax + (30 - k * 6) * sx, ay), "5f6b78")
        for r in (8, 16, 24):
            for t in np.linspace(0, 1, r):
                C.px(int(ax + sx * r * (1 - t)), int(ay + sy * r * t), "46505e")
    # the window: a deep gilt frame, mullions, the room's own reflection
    x, y, w, h = WIN
    fr = rect_mask(W, H, x - 8, y - 8, w + 16, h + 16) & ~rect_mask(W, H, x, y, w, h)
    C.flat(outline_of(fr | rect_mask(W, H, x, y, w, h)), "07050a")
    C.paint(fr, np.clip(0.32 + ((xx + yy) % 5 == 0) * 0.12 - grime(H, W, rng, 0.2) + 0 * yy, 0, 1), GILT)
    hole = rect_mask(W, H, x, y, w, h)
    C.a[hole] = 0
    for mx in range(x + 110, x + w, 110):
        C.paint(rect_mask(W, H, mx - 2, y, 4, h), np.full((H, W), 0.35), WOOD)
    C.paint(rect_mask(W, H, x, y + 120, w, 3), np.full((H, W), 0.35), WOOD)
    glow_area(C, np.where(fr, 0.12, 0.0), 0.15, HUE_COLD)
    # the planet's cold light down over the table and the board
    spill = np.clip(1 - np.hypot((xx - (x + w / 2)) / (w * 0.6), (yy - (y + h)) / 90.0), 0, 1) * (yy > y + h - 10) * 0.16
    glow_area(C, np.floor(spill * 20 + bayer(H, W) * 0.9) / 20.0, 0.0, HUE_COLD)
    # the sun: the company's emblem over the head of the table, rays that wake one by one
    sx, sy, r = SUN
    d = np.hypot(xx - sx, yy - sy)
    ang = (np.arctan2(yy - sy, xx - sx) + np.pi) / (2 * np.pi)
    plate = d < r * 0.55
    rays = (d >= r * 0.55) & (d < r) & (((ang * 16) % 1.0) < 0.42 + (r - d) / r * 0.3)
    C.flat(outline_of(plate | rays), "07050a")
    C.paint(rays, np.clip(0.75 - (d - r * 0.55) / r * 0.7 + 0 * xx, 0, 1), GILT)
    C.paint(plate, np.clip(0.55 + (sy - yy) / (r * 2.0) - d / (r * 3) + 0 * xx, 0, 1), GILT)
    C.flat((d >= r * 0.42) & (d < r * 0.46), "3a240a")
    C.flat(d < r * 0.40, "0b0806")
    # each ray lights in turn from the top round (G), the plate last
    glow_area(C, np.where(rays, 0.5 * (1 - (d - r * 0.55) / (r * 0.45)) + 0.15, 0.0), 0.0, HUE_SODIUM)
    m = rays & (C.li > 0)
    C.lo[m] = (np.floor(((ang[m] + 0.25) % 1.0) * 16) / 16.0) * 0.8 + 0.05
    halo = np.clip(1 - (d - r) / 60.0, 0, 1) ** 2 * 0.22 * (d >= r)
    glow_area(C, np.floor(halo * 20 + bayer(H, W) * 0.9) / 20.0, 0.9, HUE_SODIUM)
    text3(C, "HALCYON MINERALS", sx - text3_w("HALCYON MINERALS") // 2, sy + r + 8, "a8721c")
    text3(C, "EST. 2189", sx - text3_w("EST. 2189") // 2, sy + r + 16, "6b4512")
    # the floor: a worn carpet with a gilt border
    fl = yy >= GY
    C.paint(fl, np.clip(0.35 - (yy - GY) / 60.0 + (fbm(H, W, 3, 20, rng, 2) - 0.5) * 0.2 + 0 * xx, 0, 1), CARPET)
    C.flat(fl & (yy == GY + 3) & ((xx // 3) % 2 == 0), "6b4512")
    C.rect(0, GY, W, 1, "07050a")
    # the board: chairs, their backs over the table, and who sits in them
    poses = [0, 1, 2, 0, 3, 1, 0, 2, 0, 1, 3]
    for i, chx in enumerate(SEATS):
        back = rect_mask(W, H, chx - 9, TABLE[1] - 46, 18, 46)
        C.flat(outline_of(back), "07050a")
        C.paint(back, np.clip(0.4 - (yy - (TABLE[1] - 46)) / 120.0 - (np.abs(xx - chx) > 6) * 0.1 + 0 * xx, 0, 1), LEATHER)
        for sy2 in range(TABLE[1] - 42, TABLE[1], 6):
            C.px(chx - 7, sy2, "6b4512")
            C.px(chx + 6, sy2, "6b4512")
        skeleton(C, chx, TABLE[1], poses[i], rng)
    # the head chair: high, gilt, empty, turned to the room
    hc = poly_mask(W, H, [(HEAD_X - 16, GY), (HEAD_X - 16, 212), (HEAD_X - 8, 198), (HEAD_X + 8, 198), (HEAD_X + 16, 212), (HEAD_X + 16, GY - 30), (HEAD_X + 24, GY - 34), (HEAD_X + 26, GY)])
    C.flat(outline_of(hc), "07050a")
    C.paint(hc, np.clip(0.45 - (yy - 204) / 300.0 - (np.abs(xx - HEAD_X) > 9) * 0.1 + 0 * xx, 0, 1), LEATHER)
    C.flat(hc & ((np.abs(xx - HEAD_X) == 15) | (yy == 199)) & (yy < GY - 30), "d9951f")
    C.flat(hc & (np.abs(xx - HEAD_X) < 3) & (np.abs(yy - 212) < 3), "f2b632")
    # the table: long, dark, dust on it, papers, cups, a gavel
    tx, ty, tl = TABLE
    top = rect_mask(W, H, tx, ty, tl, 6)
    C.flat(outline_of(top), "07050a")
    C.paint(top, np.clip(0.55 - (yy - ty) * 0.08 + (fbm(H, W, 2, 40, rng, 2) - 0.5) * 0.2 + 0 * xx, 0, 1), WOOD)
    skirt = rect_mask(W, H, tx + 4, ty + 6, tl - 8, 14)
    C.paint(skirt, np.clip(0.3 - (yy - ty - 6) / 40.0 + 0 * xx, 0, 1), WOOD)
    C.flat(skirt & (yy == ty + 18), "6b4512")
    for lx in (tx + 10, tx + tl // 2, tx + tl - 14):
        C.paint(rect_mask(W, H, lx, ty + 20, 6, GY - ty - 20), np.full((H, W), 0.22), WOOD)
    for i, chx in enumerate(SEATS):
        if i % 3 == 0:
            C.rect(chx - 12, ty - 1, 8, 1, "d8cfb4")
        if i % 4 == 1:
            C.rect(chx + 5, ty - 3, 3, 3, "958c75")
            C.px(chx + 8, ty - 2, "958c75")
        if i % 2 == 0:
            text3(C, "DIR", chx - 5, ty + 9, "a8721c")
    # the dust on the table, a film over everything
    C.flat(top & (yy == ty) & (rng.random((H, W)) < 0.35), "958c75")
    # sconces, dead but two
    for i, scx in enumerate((120, 640, 740)):
        C.rect(scx - 3, 150, 6, 10, "6b4512")
        C.rect(scx - 2, 146, 4, 4, "d9951f" if i == 2 else "3a240a")
        if i == 2:
            C.light(scx - 2, 146, 0.0, HUE_SODIUM, 4, 4, halo=14, power=0.7)
    # the door at the left, shut behind them (the hold's door's other side)
    dm = rect_mask(W, H, 18, GY - 112, 72, 112)
    C.flat(outline_of(dm), "07050a")
    C.paint(dm, np.clip(0.35 - ((xx - 54) == 0) * 0.2 + 0 * yy, 0, 1), WOOD)
    C.flat(dm & ((xx == 54) | (yy == GY - 112)), "a8721c")
    return C


def paint_win(rng):
    x, y, w, h = WIN
    C = Canvas(w, h)
    yy, xx = np.mgrid[0:h, 0:w]
    C.paint(np.ones((h, w), bool), np.clip(0.1 + yy / h * 0.2, 0, 1), SKY_NIGHT)
    for i in range(160):
        sx, sy = int(rng.integers(0, w)), int(rng.integers(0, h))
        C.px(sx, sy, "ffecd6" if rng.random() > 0.8 else "6b7a8f")
    # the planet: the limb, its purples, the night side
    pr = 520
    pcx, pcy = w * 0.6, h + pr - 70
    d = np.hypot(xx - pcx, yy - pcy)
    pl = d < pr
    PL = ramp("07050c", "120c20", "1e1230", "2e1d48", "452659", "6a3a70", "9a5a8a")
    pv = np.clip(0.2 + (pr - d) / 200.0 * -0.4 + ((xx - pcx) / pr) * -0.35 + (fbm(h, w, 6, 30, rng, 3) - 0.5) * 0.25 + 0.35, 0, 1)
    C.paint(pl, pv, PL)
    C.flat(pl & (d > pr - 2), "c27ab0")
    halo = np.clip(1 - (d - pr) / 14.0, 0, 1) * (d >= pr)
    C.flat(halo > 0.6, "2a1f4a")
    # the mine's lights far down on the night side: the site, still lit
    for k in range(4):
        C.px(int(pcx - 120 + k * 3), int(h - 22 + k % 2), "ffd46a")
        C.light(int(pcx - 120 + k * 3), int(h - 22 + k % 2), 0.0, HUE_SODIUM, 1, 1, halo=3, power=0.6)
    return C


if __name__ == "__main__":
    rng = np.random.default_rng(2214)
    room = paint_room(rng)
    room.save("board_room")
    win = paint_win(rng)
    win.save("board_win")
    print(qpreview([(win, WIN[0], WIN[1]), (room, 0, 0)], 640, 360, "pv_board_left", 2))
    print(qpreview([(win, WIN[0] - 320, WIN[1]), (room, -320, 0)], 640, 360, "pv_board_right", 2))

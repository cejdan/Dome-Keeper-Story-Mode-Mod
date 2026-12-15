"""The crew's bones (#486), drawn by hand pixel by pixel for the satellite
(station.py). Each sprite is rows of letters, its bottom row on the floor:

  o outline   W bone   w bone, shade   v bone, deep shade   x socket
  C coat      c coat, shade            q coat, deep shade
  U uniform   u uniform, shade         Y Halcyon yellow     P paper
  K clipboard
and for the helm chairs drawn with their crew (#486 notes 2):
  R seat      r seat, shade            s seat, shine        - armrest
  = base      # stem

Sprites face right; `flip` turns them."""
import numpy as np

PAL = {
    "o": "1a1714", "W": "e6ddc5", "w": "b9ae94", "v": "7d7360", "x": "0b090c",
    "C": "b4b9bf", "c": "838a92", "q": "50575f",
    "U": "3b4f74", "u": "22304a", "Y": "d9951f", "P": "ded8c4", "K": "6b4512",
    "R": "2b3550", "r": "1c2338", "s": "3c4a6e", "-": "46505e", "=": "262d39", "#": "1d232d",
}

# Sat against something at its back, legs out along the floor, the head
# fallen on the chest, one arm down beside it.
SIT = [
    "..oooooo..........",
    ".oWWWWWWo.........",
    ".oWxxWxxo.........",
    ".oWWWvWWo.........",
    "..oWwWwo..........",
    "...ovvo...........",
    ".ooCwwCoo.........",
    "oCCoWvWoCo........",
    "oCcwvvvwcCo.......",
    "oCcoWvWocCo.......",
    "oCcwvvvwcqWo......",
    "oqCCowoCCqWoooooo.",
    "oqcCCCCCcqoWWWWWWo",
    ".oqqqqqqqoowvvvvwWo",
    "..ooooooooooooooooo",
]

# Face down on the floor, reaching ahead, the coat over the back.
PRONE = [
    "..........................",
    "................ooooo.....",
    "......oooooooooowWWWWo....",
    "....ooCCCCCCCCCCowxWWWo...",
    "..ooqcCCCCCCCCCcoWWWwvo.oo",
    ".oWWqqcccccccccqowvwoooWWo",
    "oWWWoooqqqqqqqqqoooo.oWWWo",
    "ooooo.oooooooooo.....ooooo",
]

# In a chair, fallen forward onto the desk; the chair and the desk are
# station.py's.
DESK = [
    ".........ooooo..",
    "......oooWWWWWo.",
    ".....oCCowxWWWWo",
    "....oCCCoWWWvwo.",
    "...oCCCCCowwoWWo",
    "..oCCcCCCcooWWo.",
    "..oCcwCCcqo.oo..",
    "..oCCvCcqo......",
    "..oqCwCqo.......",
    "..oqqqqqooooo...",
    "...oqqqoWWWWWo..",
    "....ooooowvvWo..",
    "........oWo.....",
    "........oWo.....",
    "........oWo.....",
    "........oWWo....",
]

# On its back, knees up, the coat fallen open on the ribs.
ON_BACK = [
    ".........................",
    "..................oo.....",
    ".................oWWo....",
    "................oWwoWo...",
    "....ooooo......oWo..oWo..",
    "...oWWWWWooooooWo....oWo.",
    "..oWWxWxWoCCWvWvCCoo..oWo",
    "..oWWWWWWoCcvWvWccqooooWWo",
    "...owvvwooqqqqqqqqqoooooo.",
    "....ooooo.ooooooooo.......",
]

# From behind, in a helm chair: the back of the skull, fallen to one side,
# over the uniform's shoulders (the chair is station.py's).
HELM = [
    "...ooooo...",
    "..oWWWWWo..",
    ".oWWWWWWwo.",
    ".oWWWWWwvo.",
    "..owWWwvo..",
    "...oowoo...",
    ".oooUwUooo.",
    "oUUUuwuUUUo",
    "oUUuuuuuUUo",
]


# The helm chairs swung round to face the room (#486 notes 2: the crew must
# read from the camera). Each is the chair and its crew in one sprite, the
# chair's stem in the middle column.

# A helm chair, empty.
def _chair():
    rows = ["....oooooooooooo...", "...oRRRRRRRRRRRRo..", "...oRsRRRRRRRRRRo.."]
    rows += ["...oRRRRRRRRRRRRo.."] * 11
    rows += ["oooo" + "R" * 11 + "oooo", "o--o" + "R" * 11 + "o--o", "o==o" + "R" * 11 + "o==o", "oooo" + "r" * 11 + "oooo",
             ".oRRRRRRRRRRRRRRRo.", ".orrrrrrrrrrrrrrro.", "..ooooooooooooooo.."]
    rows += ["........o#o........"] * 7
    rows += [".....ooo=#=ooo.....", "...o===========o..."]
    return rows


CHAIR = _chair()

# Slumped in it, the skull fallen onto a shoulder, the arms over the armrests.
CHAIR_SLUMP = [
    "....oooooooooooo.....",
    "...oRRRRRRRRRRRRo....",
    "...oRsRRRRRRRRRRo....",
    "..ooooooooRRRRRRo....",
    ".oWWWWWWWoRRRRRRo....",
    ".oWxxWxxWoRRRRRRo....",
    ".oWxxWxxwoRRRRRRo....",
    ".oWWWvWWwoRRRRRRo....",
    "..oWwWwvoooRRRRRo....",
    "...oooooovoooooRo....",
    "...oUUUUoWoUUUUoo....",
    "..oUUuUoWvWoUuUUo....",
    "..oUuuUoowooUuuUo....",
    "..oWuuUoWWWoUuuWo....",
    "oooWouUoowooUuoWooo..",
    "o--WooUUoWoUUuoW--o..",
    "o==wo#oUUYUUo#.ow=o..",
    "oooWo#oqqqqqo#.oWoo..",
    "..oWooWWoooWWooWo....",
    "..owoRRRRRRRRRowo....",
    "..oWWooooooooooWW....",
    "...ooWWo...oWWo......",
    ".....oWo...oWo.......",
    ".....owo.#.owo.......",
    ".....oWo.#.oWo.......",
    ".....oWo.#.oWo.......",
    ".....owo.#.owo.......",
    "....oWWo.#.oWWo......",
    "....ooo=====ooo......",
    "...o===========o.....",
]
CHAIR_SLUMP_X = 10           # the chair's stem, from the sprite's left

# Slid out of it onto its back, the legs still over the seat.
CHAIR_SLID = [
    ".................oooooooooooo...",
    "................oRRRRRRRRRRRRo..",
    "................oRsRRRRRRRRRRo..",
    "................oRRRRRRRRRRRRo..",
    "................oRRRRRRRRRRRRo..",
    "................oRRRRRRRRRRRRo..",
    "................oRRRRRRRRRRRRo..",
    "................oRRRRRRRRRRRRo..",
    "................oRRRRRRRRRRRRo..",
    "................oRRRRRRRRRRRRo..",
    "................oRRRRRRRRRRRRo..",
    "................oRRRRRRRRRRRRo..",
    "................oRRRRRRRRRRRRo..",
    "................oRRRRRRRRRooRo..",
    ".............ooooRRRRRooRoWWoooo",
    ".............o--oRRRRowWoWwwo--o",
    ".............o==oRRRooWWwwooo==o",
    ".............oooorroWWWwoorroooo",
    "..............oRRRoWoWwoRRRRRRo.",
    "..............orrrroWworrrrrrro.",
    "...............ooooWwooooooooo..",
    "..ooooo.......o...oWwo#o........",
    ".oWWWWWo....oowo.oWwoo#o........",
    "oWxxWxxoo.oowwo..oWwoo#o........",
    "oWxxWWWoWoWwWoWooWwo.o#o........",
    "oWWWvWwoWwWwWwWwoWwo.o#o........",
    ".owWwWovvvvvvYvvWwo..o#o........",
    "..ooooouuuuuuuuuWwo..o#o........",
    ".owWWWWWWuuuuuuuooooo=#=ooo.....",
    "..ooooooooooooooo===========o...",
]
CHAIR_SLID_X = 22

# Face down on the floor in the bridge's uniform (PRONE wears a lab coat).
PRONE_CREW = [r.replace("C", "U").replace("c", "u").replace("q", "u") for r in PRONE]


def blit(C, rows, x, y_floor, flip=False):
    """Puts a sprite with its bottom row's foot at (x, y_floor - 1)."""
    h = len(rows)
    for r, row in enumerate(rows):
        n = len(row)
        for c, ch in enumerate(row):
            if ch in PAL:
                cc = (n - 1 - c) if flip else c
                C.px(x + cc, y_floor - h + r, PAL[ch])


def preview(path):
    from PIL import Image
    sprites = [SIT, PRONE, DESK, ON_BACK, HELM, CHAIR_SLUMP, CHAIR_SLID, CHAIR, PRONE_CREW]
    W = sum(max(len(r) for r in s) + 4 for s in sprites)
    H = max(len(s) for s in sprites) + 2
    im = np.zeros((H, W, 3), np.uint8)
    im[:] = (20, 24, 32)
    x = 2
    for s in sprites:
        for r, row in enumerate(s):
            for c, ch in enumerate(row):
                if ch in PAL:
                    v = PAL[ch]
                    im[H - 1 - len(s) + r, x + c] = (int(v[:2], 16), int(v[2:4], 16), int(v[4:], 16))
        x += max(len(r) for r in s) + 4
    Image.fromarray(im).resize((W * 10, H * 10), 0).save(path)


if __name__ == "__main__":
    import sys
    preview(sys.argv[1])

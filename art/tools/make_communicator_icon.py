"""Build Communicator's shop icon (#478): the three translators wired to one
mast, singing. 72 x 72, palette-encoded on row 12 like vanilla tech icons.

Run from the Dome Keeper folder:
  ../tools/art-venv/Scripts/python.exe art/tools/make_communicator_icon.py [preview.png]
"""
import math
import sys

from PIL import Image

OUT = "mods-unpacked/flantor-StoryMode/art/icons/storycommunicator.png"
PAL = "systems/style/palettes/palette_1_1.png"
S = 36  # drawn at half size, doubled
px = {}


def put(x, y, c):
    if 0 <= x < S and 0 <= y < S:
        px[(int(x), int(y))] = c


def rect(x, y, w, h, c):
    for j in range(h):
        for i in range(w):
            put(x + i, y + j, c)


# the sound, going out: blue on the keeper's side, red on the creatures'
for r, cb, cr in ((10, 15, 22), (14, 14, 21), (17, 13, 20)):
    for a in range(-58, 59, 2):
        t = math.radians(a)
        if (a // 8) % 5 == 4:
            continue
        put(round(17.5 - r * math.cos(t)), round(11 + r * math.sin(t) * 0.72), cb)
        put(round(17.5 + r * math.cos(t)), round(11 + r * math.sin(t) * 0.72), cr)
# mast and feet
for y in range(8, 32):
    put(17, y, 19)
    put(18, y, 18)
for i in range(7):
    put(16 - i, 26 + i, 19)
    put(19 + i, 26 + i, 18)
rect(8, 32, 20, 2, 17)
rect(8, 32, 20, 1, 14)


def head(x, y, body, lit, eye):
    rect(x - 3, y - 2, 7, 5, 0)
    rect(x - 2, y - 3, 5, 7, 0)
    rect(x - 2, y - 2, 5, 5, body)
    rect(x - 2, y - 2, 5, 1, lit)
    rect(x - 2, y - 2, 1, 5, lit)
    rect(x - 1, y, 3, 1, eye)
    put(x, y - 1, eye)
    put(x, y + 1, 31)


# wires to the side heads
for i in range(6):
    put(17 - i, 20 - (i > 3) * (i - 3), 18)
    put(18 + i, 20 - (i > 3) * (i - 3), 18)
head(17, 10, 21, 26, 30)
head(10, 18, 13, 15, 16)
head(25, 18, 9, 10, 31)

big = Image.new("RGBA", (72, 72), (0, 0, 0, 0))
pal = Image.open(PAL).convert("RGBA")
real = Image.new("RGBA", (72, 72), (40, 34, 56, 255))
for (x, y), c in px.items():
    for d in range(4):
        q = (x * 2 + d % 2, y * 2 + d // 2)
        big.putpixel(q, (c * 8, 0, 240, 255))
        real.putpixel(q, pal.getpixel((c * 10 + 5, 125)))
big.save(OUT)
if len(sys.argv) > 1:
    real.resize((360, 360), 0).save(sys.argv[1])
print("wrote", OUT)

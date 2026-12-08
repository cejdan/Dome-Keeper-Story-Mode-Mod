"""Put a variant of the community textures (#476) into the mod.

The artist's originals stay untouched in art/contrib/story_textures_2026-12-08/.
This writes the chosen variant into mods-unpacked/flantor-StoryMode/art/items/:

    translator.png                  <- translator_<T>.png              (already palette-encoded, row 4)
    translator_chamber_sheet.png    <- gadget_chamber_sheet_<T>.png    (already palette-encoded, row 4)
    minerbones.png                  <- minerbones_<D>.png              (real colours -> encoded)
    minerbones_carry.png            <- minerbonesmini.png              (real colours -> encoded)
    sheet_minerbones.png            <- sheet_minerbones_<S>.png        (real colours -> encoded)

The bones are drawn in real colours. Their tans are encoded into palette row 4,
the row the artist's translator and chamber use, so the three shift together
when a world swaps palettes. The moss greens are not in any vanilla palette:
they live in the mod-owned "bones" cells (art/palette/mineral_cells.json,
util/palette.gd), so they stay the same green in every world.

Usage (from the Dome Keeper folder):
    python art/tools/apply_contrib_art.py --translator 2_4 --bones-drop 2_1 --bones-sheet 2

Translator variants: 1_1 1_2 2_1 2_2 2_3 2_4 2_5 2_6
Bones drop variants: 1 2 2_1 2_2 (2_1 and 2_2 have moss)
Bones sheet variants: 1 2 3 (2 and 3 have moss)
"""
import argparse
import shutil
import subprocess
import sys
from pathlib import Path

GAME = Path(__file__).resolve().parents[2]
SRC = GAME / "art" / "contrib" / "story_textures_2026-12-08"
OUT = GAME / "mods-unpacked" / "flantor-StoryMode" / "art" / "items"
ENCODE = GAME / "art" / "tools" / "palette_encode.py"


def encode(src: Path, dst: Path) -> None:
    r = subprocess.run([sys.executable, "-I", str(ENCODE), "encode", str(src), str(dst), "--rows", "4"],
                       capture_output=True, text=True)
    print((r.stdout + r.stderr).strip())
    if r.returncode:
        sys.exit(f"encoding {src.name} failed")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--translator", default="2_4")
    ap.add_argument("--bones-drop", default="2_1")
    ap.add_argument("--bones-sheet", default="2")
    a = ap.parse_args()
    shutil.copyfile(SRC / f"translator_{a.translator}.png", OUT / "translator.png")
    shutil.copyfile(SRC / f"gadget_chamber_sheet_{a.translator}.png", OUT / "translator_chamber_sheet.png")
    encode(SRC / f"minerbones_{a.bones_drop}.png", OUT / "minerbones.png")
    encode(SRC / "minerbonesmini.png", OUT / "minerbones_carry.png")
    encode(SRC / f"sheet_minerbones_{a.bones_sheet}.png", OUT / "sheet_minerbones.png")
    print(f"translator {a.translator}, bones drop {a.bones_drop}, bones sheet {a.bones_sheet}")


if __name__ == "__main__":
    main()

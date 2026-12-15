# Art pipeline

Sprites are drawn by script in **LibreSprite** (open source, GPL), encoded into the game's palette format, then checked by eye. Godot ignores this folder (`.gdignore`); finished sprites get copied into the mod.

## Steps

1. **Draw.** `art/tools/draw.sh <name> <size>` runs `art/scripts/<name>.js` in LibreSprite batch mode on a blank `art/templates/blank<size>.png`. It writes `art/src/<name>.ase` (editable source, layers kept) and `art/export/real/<name>.png` (real colors).
2. **Encode.** `python art/tools/palette_encode.py encode art/export/real/<name>.png art/export/game/<name>.png --rows 3,11,12` converts real colors to palette indices and fails on any color outside the palette. It decodes the result again and reports round-trip mismatches (must be 0).
3. **Preview.** `python art/tools/preview.py art/preview/<sheet>.png --vanilla <vanilla pngs> --new <game pngs> --palettes palette_1_1,palette_2_1` renders the sprites at 6x and true size, next to vanilla sprites, under each palette.
4. **Every palette.** `python art/tools/palette_grid.py <out.png> name=path.png ... | name=path.png` shows game-encoded sprites under all 22 in-game palettes plus a true-size strip.
5. **Engine check.** `art/tools/engine_render/` is a tiny Godot project that draws sprites through the game's real palette shader and saves a screenshot. Edit the paths in `main.gd`, then run the engine with `--path` pointed at the folder. The window size there is 640x360; widen it for big sprites.

Run all commands from the `Dome Keeper` folder.

## How the game's colors work

Sprites do not store real colors. `systems/style/materials/palette_swap_shader.gdshader` looks up each pixel in a palette texture: **red picks the column (R = column x 8), blue picks the row (B = row x 20)**, green is ignored by the shader. The palette is a 32 x 13 grid of 10 px cells: `systems/style/palettes/palette_1_1.png` (real colors), `index_palette.png` (the matching encoded colors). Vanilla drops use row 3, tech-tree icons row 12.

**Mod-owned colors.** Row 3 columns 14 to 31 (and other high columns in rows 0 to 8) are empty in every vanilla palette. The mod can fill them at runtime, so colors placed there never change between worlds. `art/palette/mineral_cells.json` lists the cells and colors; the encode and preview tools apply it, as the mod will. Mineral sprites (`art/scripts/proto_*.js`) read their colors from that file through `MINERALS` (injected by `draw.sh`). Metals use the `square` shape and gems the `star` shape from `art/scripts/shapes.js`. The full set is previewed in `art/preview/story_mode_minerals.png`.

A real color appears in several rows. The row matters when the game uses another palette (`palette_2_1` etc.), so keep a sprite's colors in the row family of its kind.

## LibreSprite notes (v1.3, `../tools/libresprite`)

- Needs an empty `libresprite.ini` next to the exe (portable mode), or every run crashes on exit with `Error saving file:`.
- In batch mode `app.activeImage` is null: use `app.activeSprite.layer(0).cel(0).image`.
- Templates must not end in a digit: LibreSprite opens `blank8.png` + `blank9.png` as a 2-frame sequence. Use `canvas_<size>px.png`.
- v1.3 has no `--set`; `draw.sh` injects `OUTDIR` into the script instead.
- Draw with `image.putPixel(x, y, app.pixelColor.rgba(r, g, b, a))`; `sprite.saveAs(path, true)` writes `.ase` or `.png` by extension. `console.log` prints to stdout.
- Drawing is pixel maps and code, not brush strokes. That suits small sprites; large art (text box frames, full tiles) is slower to author this way. A human can refine any `.ase` in the LibreSprite or Aseprite GUI.

## Mineral art (generated)

`python art/tools/make_mineral_art.py` writes every mineral's sprites, palette-encoded, straight into `mods-unpacked/flantor-StoryMode/art/minerals/`: `drop_<m>.png`, `icon_<m>.png` (the drop at 3x) and `sheet_<m>.png` (the ore sheet a tile is drawn from). It also writes `art/preview/mineral_sheets.png` in real colors. Shapes and colors come from `SHAPES` in that script and `art/palette/mineral_cells.json`; change those and run it again.

An ore sheet uses vanilla's grid (12 x 12 cells of 24 px, as in `content/map/border/resources_sheet.png`): the border-overlay block sits at cols 0-3, rows 0-3 (vanilla's iron block recolored), and five tile frames sit at cols 0-4, row 5. The tile and border shaders only read the sprite's red and blue channels as palette indices, so a new tile look needs nothing more than a sheet in this layout.

The mod loads these PNGs from their bytes at runtime (`util/assets.gd`), so they need no Godot import; `mods-unpacked/flantor-StoryMode/art/` is `.gdignore`'d. The palette cells are filled at runtime by `util/palette.gd`, which mirrors `mineral_cells.json`.

## Community art (#476)

`art/contrib/story_textures_2026-12-08/` holds the textures of a community artist, [The Clean dude](https://steamcommunity.com/profiles/76561199259680203), exactly as sent: the translator chamber sheets and translators (`gadget_chamber_sheet_<v>.png`, `translator_<v>.png`, already palette-encoded in row 4; the translator lines up with the sheet's last frame) and the miner bones (`minerbones_<v>.png`, `minerbonesmini.png`, `sheet_minerbones_<v>.png`, real colours). `python art/tools/apply_contrib_art.py --bones-drop <v> --bones-sheet <v>` puts them into the mod: it copies all eight translator designs (each run deals a different one to each chamber, `data/translator_art.gd`) and encodes one bones variant into row 4, with their moss green in the mod-owned `bones_moss` cells (fixed in every world). `make_story_items.py` no longer writes the translator or bones. Check the result in game with `t476_art` -> `t476_reload` (`-Extra "--palette=palette_3_1"` for another world), online with `mp_playtest.ps1 t476_mp_host t476_mp_client`.

## The pact's pictures (#478)

The pact ending's scenes are painted by code, in real colours (not palette-encoded), into `mods-unpacked/flantor-StoryMode/art/pact/`: `<name>.png` and, for most, `<name>_l.png`, its lights (red: brightness, green: when the lamp wakes as the light spreads, blue: hue, amber to rose to teal), which `pact/shaders/lights.gdshader` draws over it. `art/tools/pact/kit.py` is the brush box (dithered ramps, trees, lamps), `parts.py` the houses and lanterns; `vista.py` paints the city over the lake, `walk.py` the road through it, `flight.py` the clouds, `after.py` the roots and the great eye, the globe, the company's relay and the village months later. `vista.py` KEEP is how many of the city's houses are drawn (the user wanted air between them). Each takes an output path for a preview:

```
../tools/art-venv/Scripts/python.exe art/tools/pact/vista.py <preview.png>
../tools/art-venv/Scripts/python.exe art/tools/pact/walk.py <preview prefix>
../tools/art-venv/Scripts/python.exe art/tools/pact/flight.py <preview.png>
../tools/art-venv/Scripts/python.exe art/tools/pact/after.py <preview prefix>
```

The creatures in them are the game's own monster sprites, relit by `pact/shaders/creature.gdshader`. The shop icon is `art/tools/make_communicator_icon.py`. Look at any scene in the game with `t478_scenes -Extra "--from=city"`.

## The quota's pictures (#482, v2 #486)

Fill Quota's ending is painted the same way, in real colours with `_l` light maps, into `mods-unpacked/flantor-StoryMode/art/quota/`; `quota/shaders/qlights.gdshader` draws the lights (red: brightness, green: when a light wakes, blue: hue, sodium to red to cold blue) and can make them flicker, sleep or die. `art/tools/quota/qkit.py` is the brush box (grime, rivets, plates, glows, haze and lamp shafts), `hauler.py` the collection vessel over the dome, `ascent.py` the sky the keepers rise through, the vessel's belly, clouds and the cargo bay, `station.py` the deployment satellite HS-01: `st_main` / `st_back` the station's one long room (receiving, the cloning hall with its four tank housings and the Halcyon sun, the deployment cradle and hatch, the bridge with its window, chairs and console), `st_sat` the satellite seen from space (the hauler's dock port on the drum's left, the deployment tube underneath) and `st_haul` the hauler small, for the dock scene (the launch is the pact's orbit shot); `bones.py` the staff's skeletons, hand-pixeled (lying, slumped in a chair facing the room, slid half out of one onto the floor). Each also writes previews for checking by eye into the folder named by the `QUOTA_PREVIEW` environment variable (else `quota_preview` in the temp folder). Run them from the `Dome Keeper` folder (they write to a relative path):

```
../tools/art-venv/Scripts/python.exe art/tools/quota/station.py
../tools/art-venv/Scripts/python.exe art/tools/quota/ascent.py
../tools/art-venv/Scripts/python.exe art/tools/quota/hauler.py
../tools/art-venv/Scripts/python.exe art/tools/quota/courier.py
```

`courier.py` (#489, the Suit Blaster on credit) paints Halcyon's small delivery drone and its crate with the same brushes, into `mods-unpacked/flantor-StoryMode/art/credit/`: `courier.png` (40 x 28 frames: three rotor-spin frames across, claws shut and open down) and `crate.png` (24 x 20 frames: shut, cracked, burst open). `credit/delivery_scene.gd` flies them; look at them in the game with `t489_delivery`.

The tanks' liquid, glass and the clones themselves are shaders over the painting (`quota/shaders/tank.gdshader`: back and front of the liquid, caustics, bubbles, the halo round the clone, the drain and the drops; `clone.gdshader`: the keeper built bottom up, white at the build line, a hologram above it; run backwards, hot, by the cleanup robot's beam), and the signs, the clones (the real keeper puppets), the arm, the pod, the crate, the force field, the cleanup robot, the little cleaner and the console's screen are drawn by the scene (`quota/scene_station.gd`), so the text and the kinds change without new art. Look at any part in the game with `t482_quota -Extra "--from=station --until=station"`.

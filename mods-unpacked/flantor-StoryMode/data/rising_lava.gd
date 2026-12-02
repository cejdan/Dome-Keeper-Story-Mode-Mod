extends RefCounted

# The rising lava after the last chain (#369, End game 2.0 map #363): the
# numbers endgame/rising_lava.gd and the lava field's flood line
# (lava/lava_field.gd) read. All are first-pass values for the user to tune.

# --- the speed -----------------------------------------------------------------
# One speed for every map size, in world px a second (a tile is 24 px), so the
# chase feels the same on a small map as on a huge one: the keeper's climb
# speed doesn't change with the map either. The ticket's starting point was
# 2 minutes from the ocean to the surface; on the huge map (the ocean's lava
# 156 rows down, 3,720 px to the top of the mine) that is 31 px/s, a quarter
# of how fast the Engineer and the Beastmaster climb a shaft with the boss
# gear (127 px/s; the Assessor 155 px/s, measured by t369_probe). 55 px/s
# (2.3 rows a second) takes 68 s on the huge map: a keeper who flies straight
# up their own shaft has about half a minute to spare, one who stops to mine,
# carries a load or digs a new way out does not.
# By hand: `--rise=<seconds>` sets the time from the ocean to the surface on
# the map being played, `--risespeed=<px a second>` the speed itself.
const RISE_PX_PER_S := 55.0
# It wells up slowly at first: the speed starts at this share and reaches
# full speed over RAMP_S seconds (also after a load).
const START_SHARE := 0.25
const RAMP_S := 6.0

# --- the band ------------------------------------------------------------------
# Dug cells in this many rows at the top of the flood are real lava in the lava
# field (they flow, burn, steam, light gas, melt magma); every open cell below
# them, down to the ocean, is lava by the level alone (implied: not stored).
const BAND_ROWS := 3
# The lava's surface reaching the top of this row is "the surface": it breaks
# through round the dome and the keepers have a few seconds to board the ship
# (#406, data/surface_breach.gd), else the run is lost. (Lava never sits
# above data/lava.gd MIN_Y, row 1: the dome's floor is two rows over it.)
const SURFACE_ROW := 1
# Steam off the rising surface: per band surface cell on screen, a puff this
# often a second.
const SURFACE_PUFFS_PER_S := 0.5

# --- the warning (no HUD) ------------------------------------------------------
# A rumble and a camera shake for each local keeper, growing as the lava's
# surface comes closer below it (closeness: 0 FAR_ROWS or more below, 1 at
# NEAR_ROWS, about the bottom edge of the screen, and in the lava). From the
# moment the rise starts every keeper feels a tremor however far up it is;
# it grows from there (#404: the first values, 1.2 .. 6.5 and jolts of 14,
# moved the view less than a pixel and were not felt).
# Strengths are vanilla's camera shake scale (CameraBase.shake: 100 moves the
# view up to 6 world px; vanilla hits are 40-80, a big event 150-200), times
# the game's screen-shake option. Measured by t404_shake (1280 x 720, the mine
# zoom of 4 screen px a world px): the view's rms offset is about 0.5 world px
# far, 0.7 at 30 rows, 1.3 at 17 rows (jolts in) and 1.9 near; jolts and the
# start peak near 5 (the old values: 0 far, 0.1 near, peaks of 0.5).
const FAR_ROWS := 40.0
const NEAR_ROWS := 6.0
const SHAKE_MIN := 28.0          # camera shake strength while rising, however far ...
const SHAKE_MAX := 90.0          # ... and near
const SHAKE_CURVE := 1.5         # strength = lerp(MIN, MAX, closeness ^ SHAKE_CURVE)
const SHAKE_EVERY := 0.1         # a fresh shake this often ...
const SHAKE_LAST := 0.3          # ... each this long: a steady tremor, not pulses
const SHAKE_PERIOD := 18.0       # the noise's period (vanilla's `period`; higher is slower)
# Now and then a heavier jolt and a deep boom, more often the closer it is.
const JOLT_CLOSE := 0.45         # from this closeness (0..1) on
const JOLT_EVERY := [5.0, 1.6]   # seconds between jolts at JOLT_CLOSE and at full
const JOLT_SHAKE := 150.0        # at full (60% of it at JOLT_CLOSE)
const RUMBLE_DB := [-36.0, -9.0] # the rumble loop's volume, far and near
const RUMBLE_FLOOR := 0.15       # the rumble while rising, however far (closeness it plays at)
const START_SHAKE := 140.0       # the rise begins: a roar and a big shake
const STOP_FADE_S := 2.5         # the lair: the rise stops, the rumble and shake fade out

# --- online --------------------------------------------------------------------
const NET_EVERY := 0.2           # the host sends the level this often

# --- the "too late" loss -------------------------------------------------------
# Nobody boarded in the window after the lava reached the surface (#406): the
# lava takes the ship (data/surface_breach.gd WRECK_S), this long before the cards.
const SURFACE_HOLD_S := 6.8
const DEATH_HOLD_S := 1.6        # a keeper lost in the lava: this long before the cards
# After that card the cameras go up to the dome and the lava breaks through
# there (endings/ending_director.gd play_too_late): this long, the pan's 1.6 s
# included, before the horror's last lines.
const DEATH_SURFACE_S := 5.0

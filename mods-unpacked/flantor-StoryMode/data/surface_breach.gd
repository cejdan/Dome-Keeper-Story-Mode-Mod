extends RefCounted

# The lava breaks through at the surface (#406, #403; End game 2.0 map #363):
# the numbers endgame/surface_breach.gd and the ship's wreck (endgame/ship.gd)
# read. Every value is a first pass for the user to tune. Pixels are the
# world's (a tile is 24 px); seconds are unpaused play.

# --- the sequence ------------------------------------------------------------------
# The rising lava reaches the surface (data/rising_lava.gd SURFACE_ROW): the
# ground round the dome cracks and the lava bursts through for BREAK_S, then
# the narrator's beat (BEAT_ID, data/beats.gd) opens; it pauses the game like
# every beat, so the breakthrough holds still behind the box and the reading
# time is not taken from the player. Once it is closed the boarding window runs
# for WINDOW_S: boarding the ship at the dome's hatch then gives the escape
# ending. If nobody boards, the run is lost (Storymode.too_late("surface")):
# the too-late ending's scene (#434, endings/ending_director.gd) has the lava
# take the ship (WRECK_*), the same as after a suit death.
const BREAK_S := 1.8
const BEAT_ID := "surface_breach"
const WINDOW_S := 8.0

# --- the breakthrough --------------------------------------------------------------
# Where the ground splits: px from the dome's middle (the dome's glass is about
# 66 px either side). The first ORIGINS open at once; the ones in LATE open
# during the window, at that share of it: the last one under the ship's middle,
# so the cracks run toward the ship as time runs out.
const ORIGINS := [-104.0, 118.0, 210.0]
const LATE := [[-228.0, 0.35], [-330.0, 0.6], [330.0, 0.5]]
const KEEP_CLEAR := 74.0          # no lava pools within this of the dome's middle (the dome's base)
# Cracks: each origin throws CRACKS_PER jagged lines sideways along the ground
# and down its face; they grow over CRACK_GROW_S and widen as they heat up.
const CRACKS_PER := 4
const CRACK_LEN := [46.0, 120.0]  # px, shortest .. longest
const CRACK_GROW_S := 1.1
# Lava pools spilling out over the ground from each origin, POOL_H px deep at
# most, reaching POOL_REACH px either way by the window's end.
const POOL_H := 5.0
const POOL_REACH := 120.0
# Eruptions: lava spurting up out of the splits, more often as the window runs.
const ERUPT_EVERY := [1.4, 0.45]  # s between eruptions, at the window's start .. end
const ERUPT_DROPS := [14, 26]     # droplets in one
const ERUPT_SPEED := [190.0, 330.0]
const SPOUT_H := [28.0, 72.0]     # px: the column of lava standing up out of the split ...
const SPOUT_W := [10.0, 16.0]     # ... and its width at the foot
const GRAVITY := 520.0
const EMBERS_PER_S := 26.0
const SMOKE_PER_S := 5.0
# The camera (vanilla's shake scale, data/rising_lava.gd): the break's first
# heave, a jolt with each big eruption, and over the window's last share a
# tremor that grows (the rising lava's own shake carries on under it).
const BREAK_SHAKE := 170.0
const JOLT_SHAKE := 70.0
const URGENT_FROM := 0.6          # of the window: the ship shudders, the tremor grows
const URGENT_SHAKE := 60.0

# --- the wreck (#403) -------------------------------------------------------------
# The ground under the ship gives way (a lava pool opens under it, its top
# WRECK_POOL_UP px over the ground), the ship lurches and settles tail first,
# burns, its back breaks in an explosion at WRECK_BLAST_T and both halves sink
# into the lava; gone by WRECK_S. Then fire on the lava and smoke.
const WRECK_POOL_UP := 3.0
const WRECK_POOL_HALF := 190.0    # the pool's half width round the ship's middle
const WRECK_LURCH_PX := 8.0
const WRECK_TILT := -0.2          # radians, tail down, before the break
const WRECK_SINK_PX := 34.0       # sunk by the break
const WRECK_SCORCH_T := 0.5       # its paint burns
const WRECK_LIGHTS_OUT_T := 1.3   # the lights flicker out by then
const WRECK_BLAST_T := 2.3
const WRECK_SPLIT_X := -28.0      # ship space: where its back breaks
const WRECK_BACK_TURN := -0.55    # the tail half's turn after the break (about the break)
const WRECK_FRONT_TURN := 0.42    # the nose half's
const WRECK_DOWN_PX := 150.0      # how far both halves sink after the break
const WRECK_S := 5.2
const BLAST_DEBRIS := 34
const BLAST_SHAKE := 220.0

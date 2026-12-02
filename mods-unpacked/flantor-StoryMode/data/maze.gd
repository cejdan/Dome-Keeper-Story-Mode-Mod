extends RefCounted

# The tentacle maze (#370, End game 2.0 map #363): after Velle's body dies a
# beat plays, the lava ocean sinks to a pool at its bottom and a maze of
# tentacles bursts out of its floor and walls; the keepers climb out through
# it with the chase behind them. Read by the generator (map/maze_gen.gd) and
# the maze (endgame/maze.gd). Every value is a first-pass design call for the
# user to tune.

# --- the beat --------------------------------------------------------------------
const BEAT_ID := "velle_dead"            # data/beats.gd

# --- the lava ------------------------------------------------------------------------
# The ocean sinks to a pool this many rows deep at the funnel's bottom (over
# the chamber's entries: a keeper coming out of the lair crosses it). The
# rising lava's held line (#369) drains back down the shafts first.
const POOL_ROWS := 4
const FLOOD_DRAIN_ROWS_PER_S := 30.0     # the held flood line going back down
const OCEAN_DRAIN_S := 2.2               # the ocean's surface down to the pool

# --- the layout (map/maze_gen.gd) -------------------------------------------------------
# Ribs: horizontal tentacles out of the funnel's walls, a floor and a ceiling
# each, one gap per rib level. The lowest rib is FIRST_RIB rows over the pool's
# surface; the next ones RIB_STEP rows apart (picked per level), the highest at
# least TOP_CLEAR open rows under the ceiling (the corridor to the shafts).
const FIRST_RIB := 4
const RIB_STEP := [4, 5]
const TOP_CLEAR := 3
# The gap in each rib: this many clear tiles (after the swing and a keeper's
# half width), and how far it moves from the gap below it (tiles; the climb
# zig-zags, and the way on is out of sight from the gap below).
const GAP_TILES := [3, 4]
const GAP_SHIFT := [9, 24]
# The first gap stays nearer the lair's entries (the way there is over lava).
const FIRST_GAP_SHIFT := [5, 11]
# Poles: a stalk (a vertical tentacle from the floor) beside each gap, rising
# POLE_OVER rows over its rib: a wall to wall-jump and claw up through the gap
# and hop onto the rib from. Short, so the corridor over it stays open both ways.
const POLE_OVER := 1
# Extra stalks that split corridors into dead ends: this many tries per layout.
const DIVIDERS := [2, 4]
# The two great ocean tentacles (#364) stay as the maze's tallest stalks,
# slumped to one of these shares of their height.
const GIANT_EXTEND := [0.55, 0.7, 0.85, 1.0]
# Candidate layouts tried per map; the best by score wins. Each must be
# solvable from every corner a keeper can reach, climbable at every gap on
# the way, and have at least MIN_DEAD_ENDS dead ends.
const TRIES := 30
const MIN_DEAD_ENDS := 2
const DEAD_END_CELLS := 10               # a dead end is at least this many cells
# Columns kept clear either side of each chamber entry (stalks don't root there).
const ENTRY_GAP := 2

# --- the tentacles -------------------------------------------------------------------
# Shape: segments about SEG px long, tapering from the root to the tip, a
# rounded tip knuckle (map/tentacle_rig.gd Pad).
const SEG := 28.0
const RIB_SEG := 40.0                    # ribs are near straight: longer segments, fewer bodies
const RIB_WIDTH := [30.0, 16.0]
const STALK_WIDTH := [34.0, 18.0]
const PAD_WIDTH := 22.0
const PAD_HEIGHT := 14.0
# Swing at the tip (px each way at full share). Ribs bob up and down, stalks
# sway. The maze waves at wake WAKE (0..4, the ocean's own stages; "about wake
# 1, maybe 2").
const RIB_SWEEP := 24.0
const STALK_SWEEP := 52.0
const WAVE_K := 0.32
const TEMPO := 0.7
const WAKE := 1.5
# The great tentacles' swing share in the maze (their full 10-chain wake would
# fling a keeper across the maze).
const GIANT_SHARE := 0.22
const GIANT_SPEED := 1.1

# --- the reveal ------------------------------------------------------------------------
# Play freezes (the cutscene's way) while every local camera pulls up over the
# ocean, the lava sinks and the tentacles burst out, bottom first.
const PULL_S := 1.3                      # the camera to the shot
const GROW_AT_S := 1.5                   # the first tentacle bursts out
const GROW_SPREAD_S := 2.6               # ... the last one this much later
const GROW_EACH_S := 0.75                # one tentacle, root to full length
const ROAR_AT_S := 4.9
const HOLD_END_S := 5.8                  # then the cameras go back
const RETURN_S := 1.5
const SKIP_AFTER_S := 0.8
const SKIP_HOLD_S := 0.9
const SHOT_MAX_ZOOM := 1.6
const SHOT_H_ROWS := 26.0                 # rows the shot fits in its height

# --- frame cost ---------------------------------------------------------------------------
# A tentacle poses (moves its bodies) only while a keeper is within NEAR_TILES
# of its reach or a view shows it; far ones hold still.
const NEAR_TILES := 5.0
const NET_HZ := 5.0

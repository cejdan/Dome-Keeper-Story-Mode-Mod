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
# Ribs: horizontal tentacles, a floor and a ceiling each, with a gap for every
# way up through their row (often two or three since #436). The lowest rib row
# is FIRST_RIB rows over the pool's surface; the next ones RIB_STEP rows apart
# (picked per level), the highest at least TOP_CLEAR open rows under the
# ceiling (the corridor to the shafts).
const FIRST_RIB := 4
const RIB_STEP := [4, 5]
const TOP_CLEAR := 3
# A real maze (#436): each corridor between two rib rows is cut into rooms
# CELL_W tiles wide (no room narrower than CELL_MIN), and a spanning tree over
# the rooms says which neighbours join: a gap in the rib between two rooms one
# over the other, no wall between two side by side. Every other side is
# closed: a rib, or a wall (a short stalk from the floor or the rib under it
# up through the rib over it). The way up goes sideways and back down a level
# as well as up, with dead ends off it.
const CELL_W := [9, 12]
const CELL_MIN := 6
# The walls stand in columns every corridor shares (rooms line up one over the
# other); a corridor leaves out a column now and then (two rooms one wide one).
const MERGE := 0.2
# The route is laid first: a walk over the rooms that never goes back into a
# room, sideways (weight 1), up (WALK_UP) or down (WALK_DOWN until it has
# dropped back MIN_DROPS times, WALK_DOWN_AFTER then), out into the top
# corridor once it is WALK_MIN of the target length (and never past WALK_MAX).
const WALK_UP := 0.8
const WALK_DOWN := 1.4
const WALK_DOWN_AFTER := 0.4
const WALK_MIN := 0.85
const WALK_MAX := 1.4
const WALK_BUDGET := 300                 # rooms tried per walk (it backtracks)
# The other rooms join it as a tree, grown from the newest room this share of
# the time (long winding dead ends), from any room otherwise (more of them);
# up and down at these weights against sideways' 1.
const NEWEST := 0.7
const UP_WEIGHT := 0.6
const DOWN_WEIGHT := 0.8
# The gap in a rib: this many clear tiles (after the swing and a keeper's half
# width). It sits against a wall of the room under it (or the funnel's own),
# the wall to wall-jump and claw up through the gap.
const GAP_TILES := [3, 4]
# No chimneys: a gap up out of a room keeps this many columns clear of the
# gap it was entered by from below (the keeper crosses the room first). Never
# on the route if a route can be laid that way; a tree branch may have one.
const CHIMNEY_SEP := 3
# Walls: short stalks, thinner and calmer than the old poles (a rib that
# leaves no funnel wall is rooted in one, so they barely sway).
const WALL_WIDTH := [26.0, 18.0]
const WALL_SWEEP := 14.0
# The route's length in grid steps: the old maze's (#370, about 1.45 x the
# funnel's height + 0.37 x its width) times ROUTE_X. "Noticeably longer, not
# twice as long" is about time: 2.1 x the steps came out 1.38 x the bot's
# climb on the huge map (t370_climb 39.6 s against 28.8 s; the new route has
# fewer slow turns per step than the old zig-zag).
const ROUTE_X := 2.1
# Times the way drops back a level (at least), and dead ends (at least).
const MIN_DROPS := 1
const MIN_DEAD_ENDS := 3
const DEAD_END_CELLS := 10               # a dead end is at least this many cells
# The two great ocean tentacles (#364) stay as the maze's tallest stalks,
# slumped to one of these shares of their height (to the nearest rib row):
# a wall in every corridor they cross.
const GIANT_EXTEND := [0.55, 0.7, 0.85, 1.0]
# Plans made per map (cheap, on the rooms); the best TRIES of them by their
# plan are built and checked on the tile grid, and the best of those wins.
# Each must be solvable from every corner a keeper can reach, climbable at
# every gap on the way, drop back MIN_DROPS times, and have MIN_DEAD_ENDS dead
# ends. About 1.6 s on the huge map at worst (in the background from the
# map's start).
const TREES := 80
const TRIES := 10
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

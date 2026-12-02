extends RefCounted

# The horror bursts out at the surface (#433, #434; End game 2.0 map #363): the
# numbers endings/horror_rises.gd and the endings' scene (endings/ending_director.gd)
# read. Look only, a cutscene moment of the flee ending and the too-late ending.
# Pixels are the world's (a tile is 24 px; the dome's glass is about 66 px
# either side of its middle); seconds are real time (it plays on behind the
# horror's beat too).

# --- the sequence -------------------------------------------------------------------
# RUMBLE_S of violet light and heaving ground at every place a tentacle will
# come through, then the tentacles burst out one after another (TENTACLES'
# delays), each whipping up past its height (EMERGE_S) and writhing after.
# The great eye's stalk rises behind the dome from EYE_AT for EYE_RISE_S, the
# eye shut; it opens over EYE_OPEN_S with a roar. HOLD_S after that the
# horror's beat opens (the ending moves on; the horror stays, writhing).
const RUMBLE_S := 0.9
const EMERGE_S := 1.0
const EYE_AT := 2.3
const EYE_RISE_S := 2.4
const EYE_OPEN_S := 0.7
const HOLD_S := 2.2
# The whole moment, the beat's wait: EYE_AT + EYE_RISE_S + EYE_OPEN_S + HOLD_S.
const SCENE_S := EYE_AT + EYE_RISE_S + EYE_OPEN_S + HOLD_S

# The tentacles: [x from the dome's middle, height px, half width at the root,
# lean (radians over its length: + to the right), curl at the tip (radians,
# + to the right), burst delay s after RUMBLE_S, in front of the dome].
# The near pair rise tall and curl over toward the dome; the far ones lean out
# and writhe. Their roots keep clear of the dome's base (74 px).
const TENTACLES := [
	[-118.0, 290.0, 15.0, 0.30, 1.25, 0.00, true],
	[128.0, 310.0, 16.0, -0.32, -1.30, 0.25, true],
	[-226.0, 350.0, 19.0, -0.12, 0.70, 0.55, false],
	[240.0, 340.0, 18.0, 0.10, -0.75, 0.75, false],
	[-336.0, 260.0, 14.0, -0.30, -0.55, 1.05, true],
	[350.0, 275.0, 15.0, 0.30, 0.60, 1.25, true],
	[-430.0, 230.0, 12.0, 0.10, 0.85, 1.45, false],
	[446.0, 240.0, 12.0, -0.12, -0.9, 1.60, false],
	[-290.0, 400.0, 9.0, 0.05, 0.5, 1.95, false],
	[296.0, 410.0, 9.0, -0.05, -0.45, 2.10, false],
]
const TIP_HW := 3.5                # half width at the tip
const SWAY := 0.32                 # radians of the writhing wave along each one
const SWAY_SPEED := 1.7
const EYE_GAP := 46.0              # px between the open eyes along a tentacle (the skin's)
const TONE := -0.14                # the skin's flesh ramp: the finale's surface tentacles' deep purple

# The great eye: on a thick stalk straight up from behind the dome, EYE_H px
# over the ground at the top, EYE_RX x EYE_RY across (the finale's great eye
# was 26 x 21), the stalk STALK_HW wide at the root to STALK_TOP_HW under the eye.
const EYE_H := 300.0
const EYE_RX := 60.0
const EYE_RY := 46.0
const STALK_HW := 30.0
const STALK_TOP_HW := 22.0

# The camera (endings/surface_shot.gd): every local camera pulls back to show
# all of it, centred SHOT_DX right of the dome and SHOT_UP over the ground,
# at least SHOT_W x SHOT_H world px, over PULL_S. The surface's backdrop ends
# a little under 500 px either side of the dome and a little over 400 px over
# the ground (black past it): the shot stays inside.
const SHOT_DX := 0.0
const SHOT_UP := 150.0
const SHOT_W := 900.0
const SHOT_H := 506.0
const PULL_S := 2.6

# The camera's shake (vanilla's scale: 100 is a strong one) and the light.
const SHAKE_RUMBLE := 50.0
const SHAKE_BURST := 110.0
const SHAKE_EYE_RISE := 60.0
const SHAKE_EYE_OPEN := 230.0
const WASH_ALPHA := 0.10           # the violet light over the whole scene, at most

# --- the endings' scene (endings/ending_director.gd) ----------------------------------
# The cameras go to the dome first (WATCH_*: close enough to see the ship and
# the breakthrough), WATCH_S for the pan; the breakthrough runs BREAK_WAIT_S
# before the next step; in the too-late ending (#434) the wreck runs
# WRECK_WAIT_S before the horror (the halves are sinking as the tentacles
# come up out of the lava; data/surface_breach.gd WRECK_S is 5.2).
const WATCH_DX := -70.0
const WATCH_UP := 90.0
const WATCH_W := 760.0
const WATCH_H := 428.0
const WATCH_S := 1.6
const BREAK_WAIT_S := 2.3
const WRECK_WAIT_S := 3.9

extends RefCounted

# The last-chain cutscene (#367, End game 2.0 map #363): the horror hands the
# ship over. endgame/last_chain.gd runs it; every value here is a design call
# for the user to review (#367 PR, "Design calls made"). Seconds are play-frozen
# seconds (the cutscene runs while play is held); pixels are the world's.

# --- the cave: the far ship pulled under (#415) -----------------------------------------
# Every local camera pans from wherever it is to the far ship in the backdrop
# in PAN_S (the same on every peer, so online their cave parts keep step),
# zooming to show FAR_SHOT_W x FAR_SHOT_H world px round it (a narrow view
# crops the sides, down to FAR_MIN_W), its middle FAR_SHOT_DROP px under the
# ship's; a long pan pulls back by up to PAN_DIP of the zoom halfway
# (PAN_DIP_PX for the whole dip). It holds SETTLE_S once there, then the far
# coil pulls the ship under (data/ship.gd PULL_*), the view pushing in by
# PULL_PUSH meanwhile; PULL_LINGER_S on the splash after it is under, then
# the rise. Nothing of it is drawn in the foreground.
const PAN_S := 1.4
const SETTLE_S := 0.35
const FAR_SHOT_W := 400.0
const FAR_SHOT_H := 225.0
const FAR_MIN_W := 230.0
const FAR_SHOT_DROP := 14.0
const FAR_MAX_ZOOM := 4.0
const PAN_DIP := 0.3
const PAN_DIP_PX := 3000.0
const PULL_PUSH := 0.06
const PULL_LINGER_S := 0.3

# --- the rise: every camera eases up to the dome --------------------------------------
# Longer for a longer way up, within RISE_MIN_S..RISE_MAX_S; the view pulls
# back by ZOOM_DIP (a share of its zoom) halfway, for the sense of the depth.
const RISE_MIN_S := 2.4
const RISE_MAX_S := 3.8
const RISE_PX_PER_S := 1500.0
const ZOOM_DIP := 0.32
# Something huge moves up through the rock with the camera: violet light in
# the cracks, a glow, dust (GLINTS_PER_S of them round its head).
const BURROW_GLOW_R := 46.0
const GLINTS_PER_S := 26.0
const BURROW_LEAD := 0.06         # the head runs this share of the way ahead of the camera

# --- at the dome --------------------------------------------------------------------
# The shot (#401): the action runs from SHOT_LEFT_REACH px left of the hole
# (the ship's tail at the break-out, about 125 px, and a margin) to
# SHOT_RIGHT_REACH px right of the dome's middle. A view wide enough for it
# puts its left edge there (the HUD off the hole; the surface's backdrop ends
# not far past it, so a shot further left shows its edge) and shows the extra
# on the dome's side; a narrower one is centred on it. SHOT_W (or the action,
# if wider) x SHOT_H world px at least, the ground SHOT_DROP px under its
# middle, at most SHOT_MAX_ZOOM.
const HOLE_BACK := 110.0          # the hole: this far left of where the ship stands (under its tail)
const SHOT_LEFT_REACH := 150.0
const SHOT_RIGHT_REACH := 110.0
const SHOT_W := 640.0
const SHOT_H := 420.0
const SHOT_DROP := 150.0
const SHOT_MAX_ZOOM := 4.0
const CRACK_S := 1.0              # the ground cracks and glows
const BURST_S := 0.6              # it breaks out with the ship
const CARRY_S := 1.9              # it swings the ship over toward the dome
const SET_S := 0.45               # and sets it down
const MEND_S := 1.0               # the burns heal over, the lights come on
const RELEASE_S := 1.6            # it uncoils and pulls back into the ground
const DOCK_S := 0.7               # the boarding tube comes out (the ship's own)
# Where the ship goes (from the hole, ship centre): under the ground, the top
# of the burst, then it hovers HOVER_PX over its spot before it is set down.
const START_UNDER := Vector2(10.0, 170.0)
const PEAK := Vector2(40.0, -150.0)
const HOVER_PX := 26.0
const START_TILT := -1.15         # radians, nose up
const PEAK_TILT := -0.55
const DIP_TILT := 0.10            # the nose dips as it comes down
# The arm from the hole to the coil: ARM_ROOT_W wide at the ground (the coil's
# own band width at the ship, ShipData.COIL_BAND_W, at the other end).
const ARM_ROOT_W := 74.0
const SHAKE_RISE := 6.0
const SHAKE_CRACK := 12.0
const SHAKE_BURST := 22.0
const SHAKE_SET := 10.0

# --- the seal: the way down (#432) ---------------------------------------------------------
# After the tube is out every camera pans down to the lair seal (open now,
# purple) and holds there before it goes back to its keeper: SEAL_*_S by the
# way down (SEAL_PX_PER_S, within SEAL_MIN_S..SEAL_MAX_S), pulling back by
# SEAL_DIP of the zoom halfway. The shot: SEAL_SHOT_W x SEAL_SHOT_H round the
# seal's middle (the chamber's roof, both entries; a narrow view crops the
# sides, down to SEAL_MIN_W), its middle SEAL_SHOT_DROP px under the roof. If
# the seal's opening (#366) is still waiting for a view (play was frozen from
# the last chain on), it plays in the shot, the blue breaking
# SEAL_BREAK_LEAD_S before the cameras arrive; then SEAL_HOLD_S on the purple
# seal, and the cameras go back.
const SEAL_MIN_S := 1.8
const SEAL_MAX_S := 3.2
const SEAL_PX_PER_S := 1800.0
const SEAL_DIP := 0.25
const SEAL_SHOT_W := 520.0
const SEAL_SHOT_H := 300.0
const SEAL_MIN_W := 380.0
const SEAL_SHOT_DROP := 30.0
const SEAL_MAX_ZOOM := 4.0
const SEAL_BREAK_LEAD_S := 0.4
const SEAL_HOLD_S := 2.0

# --- the beat (first) and back ---------------------------------------------------------------
const BEAT_ID := "last_chain"     # data/beats.gd
const BEAT_DELAY_S := 0.5         # after the chain breaks (the beat opens first, #424)
const RETURN_DELAY_S := 0.6       # after the tube is out, the cameras go back
const RETURN_MIN_S := 1.9
const RETURN_MAX_S := 3.2
const RETURN_PX_PER_S := 1800.0
# When play resumes every keeper's suit is fresh (#416): heat and gas toxin
# at zero, for the climb out through the rising lava (endgame/last_chain.gd
# `_fresh_suits`). Live only; a load after the last chain never refills.

# --- skipping ----------------------------------------------------------------------
# Hold the use key (or accept) this long, once SKIP_AFTER_S in: the ship is set
# down at once and the beat plays. Online, only the host can skip, for everyone.
const SKIP_AFTER_S := 1.2
const SKIP_HOLD_S := 0.8

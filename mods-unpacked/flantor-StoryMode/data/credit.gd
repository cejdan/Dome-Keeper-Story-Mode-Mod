extends RefCounted

# The Suit Blaster on credit (#489): a team that spent its money and farmed
# the top section (B1 to B3) until it can't pay for the Blaster any more gets
# one from Halcyon by drone, and owes the company for it. credit/credit.gd
# (`StoryCredit`) runs the stuck check and the delivery; credit/delivery_scene.gd
# draws it; the art is painted by art/tools/quota/courier.py.
#
# Values from the issue (the user, 2026-12-15) are marked "spec"; the rest are
# starting values chosen while building, for the user to tune.

# The Blaster's shop price, which the check measures against (spec: $200;
# data/upgrades.yaml storySuitblaster).
const PRICE := 200
# The stuck line (spec): owned + unmined at or under this, with owned under
# PRICE, is a soft-lock. $50 over the price: ore stuck in rock never found.
const STUCK_AT := 250
# What the drone takes (spec): the price plus a 50% delivery fee.
const CHARGE := 300

# The top section: biomes 0..this (B1 to B3), the ones above the gate
# (data/map_config.gd GATE_BELOW_BIOME).
const TOP_BIOME := 2

# The live count runs at most this often (seconds): a burst of events (a
# farm-out mined tile after tile) costs one count. Spec: "every few seconds".
const COUNT_EVERY_S := 3.0
# Once the team is due a delivery: how often to look whether it can start now
# (no wave, player 1's keeper at the dome, nothing else on screen).
const DUE_POLL_S := 0.5
# The delivery waits for player 1's keeper (online: the host's) to be this
# close to the dome (px, from the dome's middle; the dome is about 5 tiles
# wide), so the drone comes down where the player is looking. A stuck team
# comes back to the dome soon anyway: the shop, the next wave.
const NEAR_DOME_PX := 200.0

# Pieces a mineral tile drops when nobody has looked at it yet (the map's
# tiles have no richness until revealed; then the tile's own richness counts,
# which the Beastmaster's cats and the Extractor's worms bring down).
# Vanilla iron's map.ironrichness and the mod minerals' TABLE richness are 2,
# the average of the drop roll; diamond's "drops" is 1.

# --- the delivery scene (credit/delivery_scene.gd), seconds and world px ----
# The crate lands this far right of the dome's glass at its widest, on the
# surface (credit.gd drop_spot).
const DROP_GAP := 26.0
# The drone flies in from this far off, right and up of where it hovers.
const FROM := Vector2(420.0, -300.0)
const FLY_IN_S := 3.2
# Hovers this high over the ground (its middle) before it lets go.
const HOVER_UP := 62.0
const HOVER_S := 0.7
# The crate's fall (from the drone's claws to the ground) and what follows.
const FALL_S := 0.42
const CRACK_HOLD_S := 1.6      # the cracked-open crate stands this long
const FADE_S := 1.0            # then fades away
# The Blaster is the keeper's when the crate hits the ground; the drone then
# moves over the dome and takes its fee up its beam.
const TO_DOME_S := 1.4
const DOME_UP := 76.0          # over the dome's roof
const SUCK_S := 2.4
const SUCK_PIECES := 18        # minerals seen going up the beam
const FLY_OUT_S := 2.6
const OUT_TO := Vector2(-460.0, -360.0)

# Data keys (saved with the run, synced to clients).
# "" armed | "off" never needed (Blaster owned, gate open) | "due" stuck,
# waiting for the moment | "delivering" | "granted" (Blaster given, the fee
# not yet taken) | "done" (credit used: never again this run)
const STATE := "team1.story.credit"
const RECIPIENT := "team1.story.creditpid"
# Whether the waves were held off (the monsters' `disabled`) before the
# delivery paused them, to put back after it (a save mid-delivery would
# otherwise bring back the delivery's own pause).
const WAVES_WERE_OFF := "team1.story.creditwaves"
# true once any gate metal broke this run (Map.destroyTile; by the Blaster, a
# Metal Bit, anything). A save from before #489 has no credit keys at all:
# then the gate beat having played says the same (credit.gd).
const GATE_OPEN := "team1.story.gateopen"

# The company's memo (data/logs.gd) and the narrator's metal wall beat
# (data/beats.gd).
const MEMO := "credit_blaster"
const BEAT := "metal_wall"
const BEAT_TRIGGER := "metal_wall"

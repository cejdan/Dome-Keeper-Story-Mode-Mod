extends RefCounted

# The endings' text (#96 doom, #97 saved). Lines are the story script
# (docs/story/script.md, #25).

# Doom ending, the flee (a keeper boards the ship before the horror's body
# dies, #368; the ship lifts off, the lava and the horror burst out at the
# surface, #433): the horror's thanks (one page each, tier 4), the planet's
# end in narration cards, the monsters' last words (key words in *asterisks*,
# shown at the current translation stage), the end screen.
const DOOM_THANKS: Array = [
	["Oh, sweet, sweet air. I'd forgotten the air."],
	["Thank you, now we are both free. Fly home little digger and never return."],
	["Oh, look at all the sheep up here... I'm salivating...."],
	["It's time to"],
	["{huge shake glitch} feast."],
]
# The user cut the narration cards (#424): the thanks, the last words, the end screen.
const DOOM_CARDS: Array = []
const DOOM_LAST_WORDS: Array = ["Why, digger, *why*?", "We *tried*. We tried so hard.", "*Sleep* now, little ones. Close your *eyes*."]
const DOOM_TITLE := "You Saved Yourself"
const DOOM_SUBTITLE := "You can still hear the screams below."

# Saved ending, after the horror is defeated: narration cards, the end screen.
# #368: no pickup comes now, the ship by the dome takes the keeper home.
const SAVED_CARDS: Array = ["The horror falls with a huge thud.", "The local creatures race in and tear the beast apart.", "You board the ship, now loaded with minerals.", "As you depart, you hear the songs of joy."]
const SAVED_TITLE := "The Planet Is Saved"
const SAVED_SUBTITLE := "Saved by the hands that nearly ended it."

# The ship by the dome (#368, endgame/ship.gd): the boarding hatch's prompt, and the keeper's line when the hatch is
# locked (after the horror's body dies, until the final dome battle is won).
const SHIP_BOARD := "Board the ship"
const SHIP_LOCKED := "Can't escape with that thing here!"
# #479 (co-op): the escape waits for every keeper; the hatch says how many are aboard.
const SHIP_WAITING := "Aboard: %d of %d"
# #479 (co-op): a player whose keeper died in the rise sees this while the rest escape.
const YOU_DIED := "You died"

# Too late (#369, endgame/rising_lava.gd): the run lost to the rising lava,
# when a keeper's suit gives out after the last chain (lava, the heat or gas:
# no recall to the dome now) or when the lava reached the surface and nobody
# boarded in the window after it. One ending for both (#434): the cameras go
# to the dome, the lava takes the ship (#403), the horror bursts out, it
# speaks (story beat too_late_thanks), then this card and the end screen
# (endings/ending_director.gd play_too_late). The suit death's own card ("The
# rising lava overheated your suit. No one saved you this time.") was retired
# with it: the scene is the lava taking the ship either way.
const TOO_LATE_CARDS: Array = ["The volcano erupted and took the ship and the dome with it."]
const TOO_LATE_TITLE := "Too Late"
const TOO_LATE_SUBTITLE := "Your ship was right there waiting."

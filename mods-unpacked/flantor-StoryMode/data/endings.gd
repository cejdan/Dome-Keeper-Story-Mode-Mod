extends RefCounted

# The endings' text (#96 doom, #97 saved). Lines are the story script
# (docs/story/script.md, #25).

# Doom ending, after Retire Rich (shown as Fill Quota): the horror's thanks
# (one page each, tier 4), the planet's end in narration cards, the monsters' last words (key words
# in *asterisks*, shown at the current translation stage), the end screen.
const DOOM_THANKS: Array = [
	["Oh, sweet, sweet air. I'd forgotten the air."],
	["Thank you, now we are both free. Fly home little digger and never return."],
	["Oh, look at all the sheep up here... I'm salivating...."],
	["It's time to"],
	["{huge shake glitch} feast."],
]
const DOOM_CARDS: Array = ["The keeper fled the planet, heavy with minerals.", "Below you, the ground shook and opened like an eye.", "Safe in your ship, you were spared from hearing the screams."]
const DOOM_LAST_WORDS: Array = ["Why, digger, *why*?", "We *tried*. We tried so hard.", "*Sleep* now, little ones. Close your *eyes*."]
const DOOM_TITLE := "The Planet Is Lost"
const DOOM_SUBTITLE := "The company gave you a 5% bonus."

# Saved ending, after the horror is defeated: narration cards, the end screen.
# #368: no pickup comes now, the ship by the dome takes the keeper home.
const SAVED_CARDS: Array = ["The horror falls with a huge thud.", "The local creatures race in and tear the beast apart.", "You board the ship, now loaded with minerals.", "As you depart, you hear the songs of joy."]
const SAVED_TITLE := "The Planet Is Saved"
const SAVED_SUBTITLE := "Saved by the hands that nearly ended it."

# The ship by the dome (#368, endgame/ship.gd): the boarding hatch's prompt, and the keeper's line when the hatch is
# locked (after the horror's body dies, until the final dome battle is won).
const SHIP_BOARD := "Board the ship"
const SHIP_LOCKED := "Can't escape with that thing here!"

# Too late (#369, endgame/rising_lava.gd): the run lost to the rising lava.
# The card when a keeper's suit gives out after the last chain (lava, the heat or gas: no recall to the dome now), the
# card when the lava reached the surface and nobody boarded in the window
# after it (the lava took the ship, #403), and the end screen. Between the
# card and the end screen the horror speaks (story beat too_late_thanks); after
# a suit death the cameras go up to the surface first, where the lava breaks
# through (endings/ending_director.gd play_too_late).
const TOO_LATE_DEATH_CARDS: Array = ["The rising lava overheated your suit. No one saved you this time."]
const TOO_LATE_SURFACE_CARDS: Array = ["The volcano erupted and took the ship and the dome with it."]
const TOO_LATE_TITLE := "Too Late"
const TOO_LATE_SUBTITLE := "Your ship was right there waiting."

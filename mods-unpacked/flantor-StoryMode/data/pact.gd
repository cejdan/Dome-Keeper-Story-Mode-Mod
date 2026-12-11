extends RefCounted

# Build Communicator (#478): the secret ending the three translators open.
# The shop entry, every line of text (ALL DRAFT: the user rewrites them) and
# the timings. Played by pact/pact_director.gd.
#
# Lines: ["keeper" | "creature", "text"]. The keeper speaks in blue, the
# creatures in red: their lines arrive in runes and turn to English letter by
# letter; the keeper's go out as runes. {n} in a line is the number of chains
# broken this run.

# --- the shop entry -------------------------------------------------------------------
# Price: data/upgrades.yaml storyCommunicator holds the same number (the user's
# range is $10,000 to $20,000).
const ENTRY := "storycommunicator"
const LIMIT := "storycommunicator"
const TRANSLATORS := 3

# --- colours --------------------------------------------------------------------------
const BLUE := Color("74c8ff")
const RED := Color("ff5a4d")
const COMPANY := Color("ffb454")
const GOLD := Color("ffe3a0")

# --- 1. the parley, at the dome ---------------------------------------------------------
# The keeper calls out over the dome, the three translators singing.
const CALL: Array = [
	["keeper", "Stop. Please. I can hear you."],
	["keeper", "I've been hearing you this whole time. I just didn't understand."],
	["keeper", "I don't want to fight anymore. Can we talk?"],
]
# One of them walks out of the dark.
const PARLEY_A: Array = [
	["creature", "You speak like a hatchling. Badly."],
	["creature", "But you speak."],
	["creature", "Every day we begged you, digger. Every day you answered with the light that burns."],
	["keeper", "I know. I'm so sorry."],
]
# Which one plays depends on the chains broken this run.
const PARLEY_NO_CHAINS: Array = [["creature", "Something sleeps under your feet. Every stone you take, it turns over in its bed."]]
const PARLEY_CHAINS: Array = [["creature", "Something sleeps under your feet. Ten chains held it. You have broken {n}."]]
const PARLEY_ONE_CHAIN: Array = [["creature", "Something sleeps under your feet. Ten chains held it. You have broken one."]]
const PARLEY_B: Array = [
	["creature", "Stop digging. That is all we ever asked."],
	["keeper", "If I stop, the company leaves me here. For good."],
	["creature", "Yes."],
	["creature", "Stay."],
]
const LAY_DOWN := "Lay down the drill"
const PARLEY_C: Array = [
	["keeper", "I'll never dig again. I promise."],
	["creature", "Then come, small digger. No digger has ever seen what we will show you."],
]

# --- 2. the flight ----------------------------------------------------------------------
# [seconds into the flight, who, text]
const FLIGHT_LINES: Array = [
	[4.0, "keeper", "Where are we going?"],
	[8.5, "creature", "Up."],
	[26.0, "keeper", "I never once looked up."],
	[60.5, "creature", "Home."],
]

# --- 3. the walk ------------------------------------------------------------------------
const WALK_HINT := "Walk"
# Each place on the road (x in the picture walk_main.png) and what is said there.
const PLACES: Array = [
	{"id": "gate", "x": 330, "lines": [
		["keeper", "What does the sign say?"],
		["creature", "It is very old. It says: hello, digger."],
	]},
	{"id": "bells", "x": 720, "lines": [
		["creature", "One bell for every voice. Touch them. They like that."],
	]},
	{"id": "market", "x": 1200, "lines": [
		["creature", "Eat the blue one. Do not eat the red one."],
		["keeper", "What does the red one do?"],
		["creature", "You would float for days."],
	]},
	{"id": "wall", "x": 1700, "lines": [
		["creature", "The first of us sang the great eye to sleep. Then they bound it. Ten chains."],
		["creature", "These were the diggers who came before you. We kept what we could."],
		["keeper", "There's an empty place."],
		["creature", "It was yours."],
	]},
	{"id": "nest", "x": 2230, "lines": [
		["keeper", "One of the little ones is following me."],
		["creature", "It has decided. You do not get a say."],
	]},
	{"id": "well", "x": 2740, "lines": [
		["creature", "Chains are not enough. Every night we sing it back to sleep. All of us, everywhere."],
		["creature", "Tonight, you begin."],
		["keeper", "I can't sing."],
		["creature", "You talked to the whole world through three broken machines."],
		["creature", "Sing."],
	]},
]

# --- 4. the song ------------------------------------------------------------------------
const SING_HINT := "Sing"
# The tune in semitones over the recorded note (D5). One key press sings the
# next one; the city answers each line of four.
const TUNE: Array = [[0, 2, 0, 7], [9, 7, 4, 2], [0, 2, 4, 9], [7, 4, 2, 0]]
const NOTE_IDLE_S := 2.6             # nobody sings: the keeper does on their own
const NOTE_GAP_S := 0.22             # shortest time between two notes

# --- 5. the company ---------------------------------------------------------------------
const COMPANY_LINES: Array = [
	"HALCYON MINERALS  /  RELAY 07",
	"KEEPER STATUS: NO SIGNAL",
	"ASSET WRITTEN OFF AS A LOSS",
	"REPLACEMENT KEEPER DISPATCHED",
]

# --- 6. years later ---------------------------------------------------------------------
const LATER := "Many years later"
const HOME_A: Array = [
	["creature", "Another light is falling."],
	["keeper", "I see it."],
	["creature", "It will dig. They always dig."],
	["keeper", "I did."],
	["creature", "Will it listen?"],
	["keeper", "Not at first."],
]
# The last line: the very first thing the creatures ever said to the keeper
# (data/pleas.gd), now in the keeper's blue, in runes the new digger can't read.
const LAST_LINE := "Stop. Go home, small digger."

const TITLE := "You Stayed"
const SUBTITLE := "Someone new is digging. Maybe this one will learn to listen."

# --- timings (seconds) ------------------------------------------------------------------
# The music sets these (art/music/pact_score.py).
const FLIGHT_CLOUD_S := 40.0         # into the cloud
const FLIGHT_REVEAL_S := 46.67       # bar 14: the city
const FLIGHT_END_S := 77.0
const SONG_BAR_S := 3.6364           # 66 bpm
const SONG_CITY_BAR := 4             # the city joins in
const SONG_FULL_BAR := 8             # everything
const SONG_DEEP_BAR := 16            # down through the rock
const SONG_SLEEP_BAR := 20           # the eye shuts
const SONG_END_BAR := 24.6
const ORBIT_S := 41.0
const ORBIT_COMPANY_S := 23.0        # the relay comes into view
const HOME_LINES_S := 9.0
const HOME_MIN_S := 46.0
const SKIP_HOLD_S := 1.1             # hold to skip a scene
const WAIT_CLIENTS_S := 300.0         # online: the host waits this long for slower teammates

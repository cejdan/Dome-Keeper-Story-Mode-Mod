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
const PARLEY_C: Array = [
	["keeper", "I'll never dig again. I promise."],
	["creature", "Then come, small digger. No digger has ever seen what we will show you."],
]

# --- 2. the flight ----------------------------------------------------------------------
# [seconds into the flight, who, text]
const FLIGHT_LINES: Array = [
	[9.6, "keeper", "Where are we going?"],      # they are up over the clouds by then
	[13.0, "creature", "Up."],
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
# The rune that rises with each note, by its semitones: whoever sings a note,
# keeper or creature, shows the same one.
const NOTE_RUNE: Dictionary = {0: "s", 2: "t", 4: "o", 7: "p", 9: "g"}
const ANSWER_BEAT_S := 0.625         # the city's answers (music/pact_answer<n>.ogg), 96 bpm
const NOTE_IDLE_S := 2.6             # nobody sings: the keeper does on their own
const NOTE_GAP_S := 0.22             # shortest time between two notes

# --- 5. the company ---------------------------------------------------------------------
const COMPANY_LINES: Array = [
	"HALCYON MINERALS  /  RELAY 07",
	"KEEPER STATUS: NO SIGNAL",
	"ASSET WRITTEN OFF AS A LOSS",
	"REPLACEMENT KEEPER DISPATCHED",
]

# Words on a black picture, before the planet.
const LATER := "Several Months Later"

# --- 6. the village ---------------------------------------------------------------------
# The keepers live there now. A light comes down from orbit: the next digger.
const HOME_A: Array = [
	["creature", "Another light is falling."],
	["keeper", "The company. They've sent someone new."],
	["creature", "It will dig. They always dig."],
	["creature", "We must stop it, before the sleeper hears."],
	["keeper", "Let me talk to them first. Maybe they'll listen."],
	["creature", "You did not."],
	["keeper", "Not at first. And if they don't either, I'll fight beside you."],
	["creature", "Then we go together, small digger."],
]

# --- more than one player ----------------------------------------------------------------
# Every player's keeper is there, so "I" is "we" and "digger" is "diggers".
# The line as it is above -> the line with two players or more; a line that
# isn't here reads the same for any number. (One pod falls for a team as well.)
const TEAM_LINES: Dictionary = {
	"Stop. Please. I can hear you.": "Stop. Please. We can hear you.",
	"I've been hearing you this whole time. I just didn't understand.": "We've been hearing you this whole time. We just didn't understand.",
	"I don't want to fight anymore. Can we talk?": "We don't want to fight anymore. Can we talk?",
	"You speak like a hatchling. Badly.": "You speak like hatchlings. Badly.",
	"Every day we begged you, digger. Every day you answered with the light that burns.": "Every day we begged you, diggers. Every day you answered with the light that burns.",
	"I know. I'm so sorry.": "We know. We're so sorry.",
	"If I stop, the company leaves me here. For good.": "If we stop, the company leaves us here. For good.",
	"I'll never dig again. I promise.": "We'll never dig again. We promise.",
	"Then come, small digger. No digger has ever seen what we will show you.": "Then come, small diggers. No digger has ever seen what we will show you.",
	"I never once looked up.": "We never once looked up.",
	"One of the little ones is following me.": "One of the little ones is following us.",
	"I can't sing.": "We can't sing.",
	"ASSET WRITTEN OFF AS A LOSS": "ASSETS WRITTEN OFF AS A LOSS",
	"Let me talk to them first. Maybe they'll listen.": "Let us talk to them first. Maybe they'll listen.",
	"Not at first. And if they don't either, I'll fight beside you.": "Not at first. And if they don't either, we'll fight beside you.",
	"Then we go together, small digger.": "Let us go together, small keepers.",
}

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
const LATER_S := 4.6                 # "Several Months Later", on black
const ORBIT_S := 43.5                # about: it ends with the pod's fall
const ORBIT_POD_S := 8.6             # which starts once the company's last line stands there
const ORBIT_COMPANY_S := 23.0        # the relay comes into view
const HOME_LIGHT_S := 4.5            # the village: the light comes into the sky
const HOME_FALL_S := 40.0            # and is this long on its way down
const FALL_S := 4.7                  # the next dome, falling (stages/landing)
const LANDED_S := 6.0                # the landing, to the end screen
const SKIP_HOLD_S := 1.1             # hold to skip a scene
const WAIT_CLIENTS_S := 300.0         # online: the host waits this long for slower teammates

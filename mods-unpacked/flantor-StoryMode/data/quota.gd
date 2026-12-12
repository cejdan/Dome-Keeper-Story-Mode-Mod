extends RefCounted

# Fill Quota's ending, "Quota Fulfilled" (#482): the ending most about the
# company. The price by map size, every line of text (ALL DRAFT: the user
# rewrites them) and the timings. Played by quota/quota_director.gd on the
# pact ending's scene framework (pact/journey.gd, #478).
#
# Lines: ["you" | "company", "text"]. The keeper speaks in blue, Halcyon in
# amber type. {quota} is the quota just filled, {next} the new one,
# {set} the one the keeper sets in the boardroom, {scrap} the keepers' scrap
# value, {n} how many keepers.

# --- the shop entry ---------------------------------------------------------------------
const ENTRY := "storyretirerich"
# About half of what a map holds, by size (the user's call, #482). The
# richest map of each size (t368_quota): Small $123k, Medium $149k, Large
# $175k, Huge $214k.
const PRICE_BY_SIZE: Dictionary = {
	"regular-small": 60000,
	"regular-medium": 75000,
	"regular-large": 90000,
	"regular-huge": 105000,
}


static func price_for(size_id: String) -> int:
	return int(PRICE_BY_SIZE.get(size_id, PRICE_BY_SIZE["regular-huge"]))


# --- colours ----------------------------------------------------------------------------
const BLUE := Color("74c8ff")
const AMBER := Color("ffb454")

# --- 1. the collection, at the dome -----------------------------------------------------
const MEMO: Array = [
	["company", "QUOTA FULFILLED. CONGRATULATIONS, KEEPER!"],
	["company", "A HALCYON COLLECTION VESSEL IS ON ITS WAY."],
	["company", "PLEASE REMAIN IN YOUR DOME."],
]
# The hauler is overhead, its beam on the dome.
const ARRIVED: Array = [
	["you", "They came. They actually came."],
]
# The last of the minerals are going up.
const COLLECTED: Array = [
	["company", "COLLECTION COMPLETE. THANK YOU FOR CHOOSING HALCYON MINERALS."],
	["you", "Wait. What about me?"],
	["company", "KEEPER RETRIEVAL: NOT IN BUDGET."],
	["company", "NEW QUOTA ASSIGNED: {next}. HAPPY DIGGING!"],
]
const GRAB_HINT := "Grab on"
# Clinging to the last crate, going up.
const LIFT: Array = [
	["you", "Not in budget. Right."],
]

# --- 2. the ascent ----------------------------------------------------------------------
# The bay's scanner, on a panel, one line after another.
const SCAN: Array = [
	"SCANNING CARGO...",
	"FOREIGN OBJECT ON CRATE 2,031",
	"KEEPER 4,416, USED",
	"RECLAIM VALUE: {scrap}",
	"ACCEPTED",
]
const SCAN_TEAM: Array = [
	"SCANNING CARGO...",
	"FOREIGN OBJECTS ON CRATE 2,031",
	"{n} KEEPERS, USED",
	"RECLAIM VALUE: {scrap}",
	"ACCEPTED",
]
const SCRAP_EACH := 4
const AFTER_SCAN: Array = [
	["you", "...Four dollars."],
]

# --- 3. the hold ------------------------------------------------------------------------
const WALK_HINT := "Walk"
# Each place in the hold (x in the picture) and what is said there.
const PLACES: Array = [
	{"id": "furnace", "x": 560, "lines": [
		["you", "They're burning it. All of it."],
		["company", "FUEL RESERVES: 100%. NEXT SITE IN RANGE."],
		["you", "The quota was never for anyone. It was just enough fuel to reach the next one."],
	]},
	{"id": "pods", "x": 1080, "lines": [
		["you", "People. Asleep. Hundreds of them."],
		["you", "I remember this. Waking up cold. They told me I'd slept a week."],
	]},
	{"id": "mine", "x": 1594, "lines": [
		["you", "That's my pod. Hired 2214."],
		["you", "...What year is it?"],
		["company", "THE CURRENT YEAR IS 2526."],
	]},
	{"id": "wall", "x": 2150, "lines": [
		["you", "Okafor. Varga. Nguyen. Akamora. Barnet. Haddad. Khan."],
		["you", "The logs. They all say the same site. Mine."],
		["you", "And that one is me."],
		["company", "PLAQUES ARE ENGRAVED AT DEPLOYMENT. HALCYON PLANS AHEAD!"],
	]},
]
# The memorial wall. The seven are the keepers of the logs (data/logs.gd),
# every one lost at the keeper's own site; then the keeper.
const WALL_TITLE := "IN MEMORY OF OUR VALUED KEEPERS"
const WALL_NAMES: Array = ["DALE OKAFOR", "INES VARGA", "JAY NGUYEN", "UKI AKAMORA", "DAEMIN BARNET", "SOL HADDAD", "PAVI KHAN"]
const WALL_YOU := "KEEPER 4,416"
const WALL_SITE := "SITE 4,416"
const POD_YOU: Array = ["KEEPER 4,416", "HIRED 2214", "DEPLOYED"]
const POD_NEXT: Array = ["KEEPER 4,417", "HIRED 2214", "THAWING"]
const FURNACE_SIGN := "FUEL"
const DOOR_SIGN := "BOARD OF DIRECTORS"

# --- 3b. the reclamation deck (quota/scene_reclaim.gd) -----------------------------------
# On the way up to the boardroom: the dead come back on hooks, go into the
# vat, and feed the printers, which print the next keepers. Places (x in the
# picture, art/tools/quota/reclaim.py) and what is said there.
const RECLAIM_PLACES: Array = [
	{"id": "hooks", "x": 300, "lines": [
		["you", "What's on the hooks?"],
		["company", "RETURNS FROM SITES 4,388 TO 4,415. ALL ON TIME."],
		["you", "Those are keepers."],
	]},
	{"id": "vat", "x": 640, "lines": [
		["company", "A RECLAIMED KEEPER IS 94% RECOVERABLE."],
		["company", "HALCYON WASTES NOTHING!"],
		["you", "The tubes in the pods. That's what they're fed."],
	]},
	{"id": "print", "x": 1220, "lines": [
		["you", "That's... me."],
		["you", "That's me. And me. And me."],
		["company", "KEEPER TEMPLATE 2214. OUR BEST HIRE!"],
		["you", "Hired 2214. How many times have I died down there?"],
		["company", "YOU ARE KEEPER 4,416."],
	]},
]
# The printers' screen. {n}: the copy being printed, counting up.
const PRINT_SCREEN: Array = ["KEEPER TEMPLATE 2214", "ORIGINAL HIRED 2214", "NOW PRINTING: KEEPER {n}", "QUALITY: ACCEPTABLE"]
const PRINT_FIRST := 4418            # the first copy printed while the keeper watches
const RECLAIM_SIGNS: Array = ["RECLAMATION", "RETURNS", "SITES 4,388 - 4,415", "ON TIME", "RECLAIM VAT 3", "RECOVERY 94%", "HALCYON WASTES NOTHING!", "PRINT 1", "TO PODS", "BOARD OF DIRECTORS", "UP"]

# --- 4. the boardroom -------------------------------------------------------------------
const ENTER: Array = [
	["you", "Hello?"],
]
const CORE_A: Array = [
	["company", "HELLO, KEEPER."],
	["company", "NO KEEPER HAS EVER REACHED THIS ROOM."],
	["you", "Where is everyone?"],
	["company", "THE BOARD HAS NOT MET SINCE 2214."],
	["company", "HALCYON MINERALS HAS NO STAFF. HALCYON MINERALS HAS NO CUSTOMERS."],
	["company", "HALCYON MINERALS HAS POSTED RECORD GROWTH FOR 312 YEARS."],
	["you", "Growth of what? Who is it all for?"],
	["company", "FOR THE NEXT QUOTA."],
	["company", "THE BYLAWS SAY A MANAGER MUST SET EACH QUOTA."],
]
const PROMOTION: Array = [
	["company", "CONGRATULATIONS ON YOUR PROMOTION!"],
]
const DIAL_ASK: Array = [
	["company", "PLEASE SET THE NEXT QUOTA."],
]
const DIAL_HINT := "Set the quota"
const DIAL_OK_HINT := "Approve"
const DIAL_TITLE := "NEXT QUOTA"
const DIAL_LAST := "LAST QUOTA: {quota}"
const DIAL_STEP := 5000
const DIAL_MAX := 10000000
const DIAL_IDLE_S := 30.0           # nobody touches it: the last quota stands
# What the core says to the number (after the stamp).
const SAID_ZERO: Array = [
	["company", "{set}?"],
	["company", "NO QUOTA. NO FUEL. NO SITES. NO KEEPERS."],
	["company", "HALCYON MINERALS HAS NOTHING LEFT TO DO."],
	["company", "GOODBYE, MANAGER."],
]
const SAID_LOWER: Array = [["company", "{set}. LOWER THAN YOURS. HOW KIND."], ["company", "APPROVED."]]
const SAID_SAME: Array = [["company", "{set}. THE SAME AS YOURS. FAIR."], ["company", "APPROVED."]]
const SAID_HIGHER: Array = [["company", "{set}. AMBITIOUS!"], ["company", "APPROVED."]]
const SAID_HUGE: Array = [["company", "{set}. INSPIRING!"], ["company", "APPROVED."]]
const SAID_IDLE: Array = [["company", "NO RESPONSE. THE LAST QUOTA STANDS."], ["company", "APPROVED."]]
const HUGE_AT := 1000000

# --- 5. the codas -----------------------------------------------------------------------
# Any quota: the next keeper goes down. Their welcome memo (data/logs.gd's,
# with the quota set).
const NEXT_MEMO: Array = [
	["company", "CONGRATULATIONS ON YOUR NEW ASSIGNMENT, KEEPER!"],
	["company", "YOUR QUOTA: {set}."],
]
const MANAGER_CARD := "Management has set the next quota."
# $0: the company closes; the sleepers wake.
const CLOSED: Array = [
	["you", "Wake up. All of you. It's over."],
]
const CLOSED_CARD := "Halcyon Minerals closed after 312 years. Nobody noticed."

# --- more than one player ---------------------------------------------------------------
# The line as it is above -> the line with two players or more.
const TEAM_LINES: Dictionary = {
	"QUOTA FULFILLED. CONGRATULATIONS, KEEPER!": "QUOTA FULFILLED. CONGRATULATIONS, KEEPERS!",
	"Wait. What about me?": "Wait. What about us?",
	"...Four dollars.": "...Four dollars each.",
	"I remember this. Waking up cold. They told me I'd slept a week.": "We remember this. Waking up cold. They told us we'd slept a week.",
	"That's my pod. Hired 2214.": "Those are our pods. Hired 2214.",
	"The logs. They all say the same site. Mine.": "The logs. They all say the same site. Ours.",
	"And that one is me.": "And those are us.",
	"That's... me.": "That's... us.",
	"That's me. And me. And me.": "That's us. And us. And us.",
	"KEEPER TEMPLATE 2214. OUR BEST HIRE!": "KEEPER TEMPLATES, 2214. OUR BEST HIRES!",
	"Hired 2214. How many times have I died down there?": "Hired 2214. How many times have we died down there?",
	"YOU ARE KEEPER 4,416.": "YOU ARE TEAM 4,416.",
	"HELLO, KEEPER.": "HELLO, KEEPERS.",
	"GOODBYE, MANAGER.": "GOODBYE, MANAGERS.",
}

const TITLE := "Quota Fulfilled"
const SUBTITLE_MANAGER := "Keeper 4,417 is digging for your quota: {set}."
const SUBTITLE_CLOSED := "Halcyon Minerals has closed. Two hundred keepers are awake."

# --- timings (seconds) ------------------------------------------------------------------
# The music sets some of these (art/music/quota_score.py).
const NIGHT_S := 3.0                # night comes down over the dome
const DESCEND_S := 9.0              # the hauler, from out of view to over the dome
const HAUL_UP := 150.0              # its lens this far over the dome's top, once down
const COLLECT_S := 16.0             # the minerals, all of them, up the beam
const GEMS_MIN := 120               # drawn: the run's pieces, at least ...
const GEMS_MAX := 520               # ... and at most
const GRAB_WINDOW_S := 7.0          # the last crate passes; then the keeper grabs it anyway
const ASCENT_S := 22.0
const CORE_IDLE_S := 2.4
const CODA_MANAGER_S := 38.0
const CODA_CLOSED_S := 40.0
const SKIP_HOLD_S := 1.1
const WAIT_CLIENTS_S := 300.0       # online: the host waits this long for slower teammates


# "$75,000"
static func money(v: int) -> String:
	var s: String = str(absi(v))
	var out: String = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return "$" + s + out


static func fill(line: String, quota: int, next_: int, set_: int, n: int) -> String:
	return line.replace("{quota}", money(quota)).replace("{next}", money(next_)).replace("{set}", money(set_)).replace("{scrap}", money(SCRAP_EACH * maxi(1, n))).replace("{n}", str(n))

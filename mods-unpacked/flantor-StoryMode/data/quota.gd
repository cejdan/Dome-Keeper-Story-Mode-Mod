extends RefCounted

# Fill Quota's ending, "Quota Fulfilled" (#482, rebuilt as v2 in #486): the
# company is a machine still running with nobody left aboard, and keepers
# are clones. Show, don't tell: few words, the logs on the bridge say the
# rest. The price by map size, every line of text (ALL DRAFT: the user
# rewrites them), the logs, the tanks and the timings. Played by
# quota/quota_director.gd on the pact ending's scene framework
# (pact/journey.gd, #478).
#
# Lines: ["you" | "company", "text"]. The keeper speaks in blue, Halcyon in
# amber type.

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

# --- 1. the collection, at the dome (quota/collect.gd) ----------------------------------
# Night comes down; the hauler is on its way.
const MEMO: Array = [
	["company", "QUOTA REACHED. EXTRACTION SEQUENCE INITIATED."],
]
# The minerals going up the beam, as they go: [share of the minerals up, text].
# The crate (the last of them) is still to come.
const EXTRACTION: Array = [
	[0.25, "EXTRACTION 50%"],
	[0.5, "EXTRACTION 60%"],
	[0.75, "EXTRACTION 70%"],
]
# The last crate rising; the laser unfolds.
const PREPARING: Array = [
	["company", "PREPARING TO RECYCLE DOME."],
]
# The crate (and the keeper) aboard, the dome burning below.
const COMPLETE: Array = [
	["company", "EXTRACTION COMPLETE."],
]
# The keeper sees the laser come round.
const PANIC: Array = [
	["you", "Wait-!"],
]
const GRAB_HINT := "Grab on"

# --- 2. the station (quota/scene_station.gd) --------------------------------------------
const WALK_HINT := "Walk"
const LOGS_HINT := "Replay most recent logs"
const CLOSE_HINT := "Close"
# The four tanks, left to right: the keeper kind and how far it is built.
# The last one is the next keeper, the one the logs see to 100%.
const TANKS: Array = [["keeper1", 40], ["keeper2", 30], ["keeper3", 60], ["keeper4", 95]]
# Claude's pick (#486): the next keeper is a copy of the leading player's
# own kind (their tank swaps into the last place with the Beastmaster's 95%).
# false: the tanks as above, the Beastmaster always next.
const NEXT_IS_PLAYER := true
# Their names on the tanks' signs (the ship's own lettering: A-Z, 0-9).
const TANK_NAMES: Dictionary = {"keeper1": "ENGINEER", "keeper2": "ASSESSOR", "keeper3": "INFILTRATOR", "keeper4": "BEASTMASTER"}
# The lab's signs, over the doors.
const SIGNS: Array = ["RECEIVING", "CLONING", "DEPLOYMENT", "BRIDGE"]

# --- 3. the logs, on the bridge (quota/log_terminal.gd) ---------------------------------
# Oldest first. [day, "HHMMSS", level, text]: day "prev" is the last keeper's
# deployment, "deploy" this one's, "quota" the day the quota was reached
# (deploy + one day a wave of the run). {keeper}: "Keeper" ("Keepers" with
# two players or more); {prev}, {me}, {next}: their numbers.
const LOGS: Array = [
	["prev", "111202", "INFO", "Successful deployment of {keeper} {prev}"],
	["deploy", "104817", "INFO", "{keeper} {prev} signal lost."],
	["deploy", "124601", "INFO", "Successful deployment of {keeper} {me}"],
	["quota", "053806", "INFO", "Quota reached by {keeper} {me}, initiating extraction sequence."],
	["quota", "053912", "INFO", "Dome recycling complete."],
	["quota", "053913", "ERROR", "{keeper} {me} signal not lost!"],
	["quota", "054013", "ERROR", "{keeper} {me} signal not lost!"],
	["quota", "054113", "ERROR", "{keeper} {me} signal not lost!"],
	["quota", "054114", "INFO", "Cleanup Drone dispatched."],
]
# After the drone, on black, in the same terminal: the last word, then the
# pod drops. Empty: straight to the pod.
const AFTER_LOGS: Array = [
	["quota", "055208", "INFO", "{keeper} {me} signal lost."],
	["quota", "055210", "INFO", "Initiating deployment of {keeper} {next}"],
]
const LOG_TITLE := "HALCYON MINERALS  //  DEPLOYMENT SATELLITE HS-01  //  SYSTEM"
const LOG_COMMAND := "> replay --recent"
const PREV_DATE := "2241-01-16"
const DEPLOY_DATE := "2241-03-02"
const KEEPER_ME := 23112             # the keeper (player one) is this one
const LOG_CPS := 55.0                # a line types out this fast (characters a second)
const LOG_LINE_S := 2.2              # then stands this long before the next
const LOG_ERROR_S := 1.5             # between two ERROR lines
const LOG_LAST_WAIT_S := 2.6         # before the last line

# --- the end ------------------------------------------------------------------------------
# The leading player's own line words (two or more players) where they differ.
const TEAM_LINES: Dictionary = {
}

const TITLE := "Quota Fulfilled"
const SUBTITLE := "{keeper} {next} has been deployed."
const SUBTITLE_TEAM := "{keeper} {next} have been deployed."   # two players or more

# --- timings (seconds) ------------------------------------------------------------------
# The music sets some of these (art/music/quota_score.py).
const NIGHT_S := 3.0                # night comes down over the dome
const DESCEND_S := 9.0              # the hauler, from out of view to over the dome
const HAUL_UP := 150.0              # its lens this far over the dome's top, once down
const COLLECT_S := 14.0             # the minerals, all of them, up the beam
const GEMS_MIN := 120               # drawn: the run's pieces, at least ...
const GEMS_MAX := 480               # ... and at most
const GRAB_WINDOW_S := 6.0          # the laser warms up; then the keeper grabs on anyway
const CHARGE_S := 2.6               # grabbed: the laser's last charge, the keeper rising
const FIRE_S := 2.4                 # the laser on the dome
# The cleanup drone, from the logs closing (quota/scene_station.gd).
const DRONE_ALARM_S := 1.6          # the room goes red, the music dies
const DRONE_DOWN_S := 2.4           # out of the ceiling to over the keeper
const DRONE_SCAN_S := 2.2           # its eye looks the keeper over
const DRONE_CHARGE_S := 1.4
const DRONE_ZAP_S := 1.3            # the beam on one keeper (each after the first 0.55 s later)
const DRONE_AFTER_S := 3.2          # it rises away; the room, empty
const IDLE_WALK_S := 12.0           # the station: nobody walks, the keeper walks on
const LOGS_IDLE_S := 14.0           # at the console that long: the logs play anyway
const CLOSE_IDLE_S := 16.0          # the last line up that long: the logs close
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


# --- the logs' numbers ----------------------------------------------------------------------

# "#23112", or the team's "#23112-#23113".
static func keeper_no(first: int, n: int) -> String:
	return "#%d" % first if n <= 1 else "#%d-#%d" % [first, first + n - 1]


# The deployment date plus `days`, "YYYY-MM-DD".
static func add_days(date: String, days: int) -> String:
	var p: PackedStringArray = date.split("-")
	var unix: int = Time.get_unix_time_from_datetime_dict({"year": int(p[0]), "month": int(p[1]), "day": int(p[2]), "hour": 12, "minute": 0, "second": 0})
	var d: Dictionary = Time.get_datetime_dict_from_unix_time(unix + days * 86400)
	return "%04d-%02d-%02d" % [d["year"], d["month"], d["day"]]


# The words of {keeper}, {prev}, {me}, {next} for `n` players.
static func names(n: int) -> Dictionary:
	n = maxi(1, n)
	return {
		"{keeper}": "Keeper" if n == 1 else "Keepers",
		"{prev}": keeper_no(KEEPER_ME - n, n),
		"{me}": keeper_no(KEEPER_ME, n),
		"{next}": keeper_no(KEEPER_ME + n, n),
	}


static func fill(text: String, n: int) -> String:
	var d: Dictionary = names(n)
	for k: String in d:
		text = text.replace(k, d[k])
	return text


# Every log line as it shows: [text, level]. `waves`: the run's waves (one
# day each), `n` players; `rows` LOGS or AFTER_LOGS.
static func log_lines(waves: int, n: int, rows: Array = LOGS) -> Array:
	var days: Dictionary = {"prev": PREV_DATE, "deploy": DEPLOY_DATE, "quota": add_days(DEPLOY_DATE, maxi(1, waves))}
	var out: Array = []
	for l: Array in rows:
		var lvl: String = l[2]
		out.append(["[SYSTEM] %s.%s - %s - %s" % [days[l[0]], l[1], lvl, fill(l[3], n)], lvl])
	return out


static func subtitle(n: int) -> String:
	return fill(SUBTITLE if n < 2 else SUBTITLE_TEAM, n)

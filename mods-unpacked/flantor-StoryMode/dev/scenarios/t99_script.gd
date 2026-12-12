extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 99: the game's story text is the approved script. Parses
# docs/story/script.md and checks every horror beat (id, tier, lines), plea
# pool, data log (title, lines), ending card, last word and end-screen title in
# data/{beats,pleas,logs,endings}.gd matches it exactly, nothing is missing on
# either side, and no data line looks like placeholder text.

const BeatData = preload("res://mods-unpacked/flantor-StoryMode/data/beats.gd")
const PleaData = preload("res://mods-unpacked/flantor-StoryMode/data/pleas.gd")
static var _PleaData = PleaData  # calls go through this: lazy_preload makes const-preload calls slow
const LogData = preload("res://mods-unpacked/flantor-StoryMode/data/logs.gd")
const Endings = preload("res://mods-unpacked/flantor-StoryMode/data/endings.gd")

const Pact = preload("res://mods-unpacked/flantor-StoryMode/data/pact.gd")
const Quota = preload("res://mods-unpacked/flantor-StoryMode/data/quota.gd")

const SCRIPT := "res://docs/story/script.md"
# Beats whose script section has another name.
const BEAT_SECTION := {"doom_thanks": "horror_thanks"}
const PLACEHOLDER := "(?i)\\b(todo|tbd|fixme|placeholder|lorem|ipsum|xxx)\\b|\\[[^\\]]*\\]|<[^>]*>"


func boot() -> Dictionary:
	return {"seed": 12345}


# The script as {"## part": {"### section": {"tier": n, "lines": [...],
# "sub": {"#### kind": [...]}}}}, plus top-level "Key: value" lines.
func _parse(text: String) -> Dictionary:
	var parts: Dictionary = {}
	var keys: Dictionary = {}
	var part: String = ""
	var sec: Dictionary = {}
	var sub: String = ""
	var re_sec: RegEx = RegEx.create_from_string("^### (\\S+)(?: \\(tier (\\d)\\))?")
	for raw: String in text.split("\n"):
		var line: String = raw.strip_edges()
		if line.begins_with("## "):
			part = line.substr(3)
			parts[part] = {}
			sec = {}
			continue
		if line.begins_with("### "):
			var m: RegExMatch = re_sec.search(line)
			sec = {"tier": int(m.get_string(2)) if m.get_string(2) != "" else 0, "lines": [], "sub": {}}
			parts[part][m.get_string(1) if part != "Pleas" else line.substr(4, 7)] = sec
			sub = ""
			continue
		if line.begins_with("#### "):
			sub = line.substr(5)
			sec["sub"][sub] = []
			continue
		if line == "" or sec.is_empty():
			if line.contains(": ") and part.ends_with("titles"):
				keys[line.get_slice(": ", 0)] = line.substr(line.find(": ") + 2)
			continue
		var item: String = line.substr(2) if line.begins_with("- ") else line
		if sub != "":
			sec["sub"][sub].append(item)
		else:
			sec["lines"].append(item)
	parts["keys"] = keys
	return parts


func _diff(want: Array, got: Array) -> Array:
	var out: Array = []
	for i in maxi(want.size(), got.size()):
		var w = want[i] if i < want.size() else "<missing>"
		var g = got[i] if i < got.size() else "<missing>"
		if w != g:
			out.append({"line": i + 1, "script": w, "data": g})
	return out


func run(h) -> void:
	var f: FileAccess = FileAccess.open(SCRIPT, FileAccess.READ)
	h.check("the script is readable at " + SCRIPT, f != null)
	if f == null:
		return
	var s: Dictionary = _parse(f.get_as_text())
	var beats_md: Dictionary = s.get("Story beats", {})
	var doom_md: Dictionary = s.get("Doom ending", {})
	var saved_md: Dictionary = s.get("Saved ending", {})
	var all_lines: Array = []

	# Beats: every data beat has its script section, word for word, same tier.
	var bad: Array = []
	var seen: Dictionary = {}
	for b: Dictionary in BeatData.BEATS:
		var id: String = b["id"]
		var name: String = BEAT_SECTION.get(id, id)
		var sec: Dictionary = beats_md.get(name, doom_md.get(name, {}))
		seen[name] = true
		all_lines.append_array(b["lines"])
		if sec.is_empty():
			bad.append({"beat": id, "problem": "not in the script"})
			continue
		var d: Array = _diff(sec["lines"], b["lines"])
		if not d.is_empty():
			bad.append({"beat": id, "lines": d})
		if sec["tier"] != 0 and sec["tier"] != int(b["tier"]):
			bad.append({"beat": id, "tier": [sec["tier"], b["tier"]]})
	for name: String in beats_md:
		if not seen.has(name):
			bad.append({"beat": name, "problem": "in the script, not in data/beats.gd"})
	h.check("%d beats match the script (lines and tiers), none missing" % BeatData.BEATS.size(), bad.is_empty(), bad)
	# The doom thanks, as pages, also live in data/endings.gd.
	var pages: Array = []
	for p in Endings.DOOM_THANKS:
		if not pages.is_empty():
			pages.append("---")
		pages.append_array(p)
	h.check("Endings.DOOM_THANKS matches the script's horror_thanks", _diff(doom_md.get("horror_thanks", {}).get("lines", []), pages).is_empty(), _diff(doom_md.get("horror_thanks", {}).get("lines", []), pages))

	# Pleas: 4 stages x 3 kinds, each pool line for line.
	bad = []
	var pleas_md: Dictionary = s.get("Pleas", {})
	var n_pleas: int = 0
	for st: String in ["A", "B", "C", "D"]:
		var sec: Dictionary = pleas_md.get("Stage " + st, {})
		for kind: String in ["arrive", "fight", "death"]:
			var want: Array = sec.get("sub", {}).get(kind, [])
			var got: Array = _PleaData.pool(st, kind)
			n_pleas += got.size()
			all_lines.append_array(got)
			if want.is_empty() or not _diff(want, got).is_empty():
				bad.append({"pool": st + "/" + kind, "lines": _diff(want, got)})
		for kind: String in sec.get("sub", {}):
			if not ["arrive", "fight", "death"].has(kind):
				bad.append({"pool": st + "/" + kind, "problem": "in the script, not in data/pleas.gd"})
	h.check("12 plea pools (%d lines) match the script" % n_pleas, bad.is_empty() and PleaData.STAGES.size() == 4 and pleas_md.size() == 4, bad)

	# Data logs: title and body.
	bad = []
	var logs_md: Dictionary = s.get("Data logs", {})
	for l: Dictionary in LogData.LOGS:
		var sec: Dictionary = logs_md.get(l["id"], {})
		all_lines.append(l["title"])
		all_lines.append_array(l["lines"])
		if sec.is_empty():
			bad.append({"log": l["id"], "problem": "not in the script"})
			continue
		var want: Array = sec["lines"].duplicate()
		var title: String = str(want.pop_front()) if not want.is_empty() else ""
		if title != "Title: " + l["title"]:
			bad.append({"log": l["id"], "title": [title, l["title"]]})
		if not _diff(want, l["lines"]).is_empty():
			bad.append({"log": l["id"], "lines": _diff(want, l["lines"])})
	h.check("%d data logs match the script (titles and lines), none missing" % LogData.LOGS.size(), bad.is_empty() and logs_md.size() == LogData.LOGS.size(), bad)

	# Endings: cards, last words, end-screen titles.
	h.check("doom cards match planet_end", _diff(doom_md.get("planet_end", {}).get("lines", []), Endings.DOOM_CARDS).is_empty(), _diff(doom_md.get("planet_end", {}).get("lines", []), Endings.DOOM_CARDS))
	h.check("monsters' last words match monsters_last", _diff(doom_md.get("monsters_last", {}).get("lines", []), Endings.DOOM_LAST_WORDS).is_empty(), _diff(doom_md.get("monsters_last", {}).get("lines", []), Endings.DOOM_LAST_WORDS))
	h.check("saved cards match saved", _diff(saved_md.get("saved", {}).get("lines", []), Endings.SAVED_CARDS).is_empty(), _diff(saved_md.get("saved", {}).get("lines", []), Endings.SAVED_CARDS))
	# The boss sequence's draft text (#162).
	var BossText = load("res://mods-unpacked/flantor-StoryMode/data/boss_text.gd")
	var boss_md: Dictionary = s.get("Boss", {})
	h.check("the monsters' thanks match monsters_thanks", _diff(boss_md.get("monsters_thanks", {}).get("lines", []), BossText.THANKS).is_empty(), _diff(boss_md.get("monsters_thanks", {}).get("lines", []), BossText.THANKS))
	h.check("the lost ending's cards match fallen", _diff(boss_md.get("fallen", {}).get("lines", []), BossText.FALLEN_CARDS).is_empty(), _diff(boss_md.get("fallen", {}).get("lines", []), BossText.FALLEN_CARDS))
	all_lines.append_array(BossText.THANKS + BossText.FALLEN_CARDS)
	var keys: Dictionary = s.get("keys", {})
	var titles: Dictionary = {"Doom title": Endings.DOOM_TITLE, "Doom subtitle": Endings.DOOM_SUBTITLE, "Saved title": Endings.SAVED_TITLE, "Saved subtitle": Endings.SAVED_SUBTITLE,
		"Fallen title": BossText.FALLEN_TITLE, "Fallen subtitle": BossText.FALLEN_SUBTITLE,
		"Pact title": Pact.TITLE, "Pact subtitle": Pact.SUBTITLE,
		"Quota title": Quota.TITLE, "Quota subtitle": Quota.SUBTITLE_MANAGER, "Quota closed subtitle": Quota.SUBTITLE_CLOSED,
		"Too late title": Endings.TOO_LATE_TITLE, "Too late subtitle": Endings.TOO_LATE_SUBTITLE}
	bad = []
	for k: String in titles:
		if keys.get(k, "<missing>") != titles[k]:
			bad.append({k: [keys.get(k, "<missing>"), titles[k]]})
	h.check("end-screen titles and subtitles match", bad.is_empty(), bad)
	all_lines.append_array(Endings.DOOM_CARDS + Endings.DOOM_LAST_WORDS + Endings.SAVED_CARDS + titles.values())

	# The ship's lines (#368): drafts until the user writes them.
	var ship_md: Dictionary = s.get("Ship", {})
	h.check("the ship's prompt matches ship_board", ship_md.get("ship_board", {}).get("lines", []) == [Endings.SHIP_BOARD], [ship_md.get("ship_board", {}), Endings.SHIP_BOARD])
	h.check("the ship's locked line matches ship_locked", ship_md.get("ship_locked", {}).get("lines", []) == [Endings.SHIP_LOCKED], [ship_md.get("ship_locked", {}), Endings.SHIP_LOCKED])
	all_lines.append_array([Endings.SHIP_BOARD, Endings.SHIP_LOCKED])

	# The rising lava's loss (#369): drafts until the user writes them.
	var late_md: Dictionary = s.get("Too late", {})
	# One card for both causes since #434.
	h.check("the too-late card matches too_late (one section, both causes)", _diff(late_md.get("too_late", {}).get("lines", []), Endings.TOO_LATE_CARDS).is_empty() and late_md.size() == 1, [late_md.keys(), late_md.get("too_late", {}), Endings.TOO_LATE_CARDS])
	all_lines.append_array(Endings.TOO_LATE_CARDS)

	# Build Communicator (#478): drafts until the user writes them.
	var pact_md: Dictionary = s.get("Build Communicator", {})
	var secs: Dictionary = {"pact_call": Pact.CALL, "pact_parley_a": Pact.PARLEY_A, "pact_no_chains": Pact.PARLEY_NO_CHAINS, "pact_one_chain": Pact.PARLEY_ONE_CHAIN, "pact_chains": Pact.PARLEY_CHAINS,
		"pact_parley_b": Pact.PARLEY_B, "pact_parley_c": Pact.PARLEY_C, "pact_flight": Pact.FLIGHT_LINES.map(func(l): return [l[1], l[2]]), "pact_home": Pact.HOME_A}
	for p: Dictionary in Pact.PLACES:
		secs["pact_" + p["id"]] = p["lines"]
	var plain: Dictionary = {"pact_company": Pact.COMPANY_LINES, "pact_later": [Pact.LATER], "pact_team": Pact.TEAM_LINES.values()}
	var one: Array = Pact.COMPANY_LINES.duplicate()
	for id: String in secs:
		one.append_array(secs[id].map(func(l): return l[1]))
	h.check("each team line stands in for a line of one player's", Pact.TEAM_LINES.keys().all(func(l): return l in one), Pact.TEAM_LINES.keys().filter(func(l): return not l in one))
	for id: String in secs:
		plain[id] = secs[id].map(func(l): return "%s: %s" % [{"keeper": "Keeper", "creature": "Creature"}[l[0]], l[1]])
	bad = []
	for id: String in plain:
		if not _diff(pact_md.get(id, {}).get("lines", []), plain[id]).is_empty():
			bad.append({id: _diff(pact_md.get(id, {}).get("lines", []), plain[id])})
	h.check("the pact's %d sections match the script, none extra" % plain.size(), bad.is_empty() and pact_md.size() == plain.size(), [bad, pact_md.keys()])

	# Fill Quota's ending (#482): drafts until the user writes them.
	var quota_md: Dictionary = s.get("Fill Quota", {})
	var qs: Dictionary = {"quota_memo": Quota.MEMO, "quota_arrived": Quota.ARRIVED, "quota_collected": Quota.COLLECTED, "quota_lift": Quota.LIFT,
		"quota_after_scan": Quota.AFTER_SCAN, "quota_enter": Quota.ENTER, "quota_core": Quota.CORE_A, "quota_promotion": Quota.PROMOTION,
		"quota_dial_ask": Quota.DIAL_ASK, "quota_said_zero": Quota.SAID_ZERO, "quota_said_lower": Quota.SAID_LOWER, "quota_said_same": Quota.SAID_SAME,
		"quota_said_higher": Quota.SAID_HIGHER, "quota_said_huge": Quota.SAID_HUGE, "quota_said_idle": Quota.SAID_IDLE,
		"quota_next_memo": Quota.NEXT_MEMO, "quota_closed": Quota.CLOSED}
	for p: Dictionary in Quota.PLACES + Quota.RECLAIM_PLACES:
		qs["quota_" + p["id"]] = p["lines"]
	var qplain: Dictionary = {"quota_scan": Quota.SCAN, "quota_scan_team": Quota.SCAN_TEAM, "quota_cards": [Quota.MANAGER_CARD, Quota.CLOSED_CARD], "quota_print_screen": Quota.PRINT_SCREEN, "quota_reclaim_signs": Quota.RECLAIM_SIGNS, "quota_team": Quota.TEAM_LINES.values(),
		"quota_signs": [Quota.WALL_TITLE] + Quota.WALL_NAMES + [Quota.WALL_YOU, Quota.WALL_SITE, " / ".join(Quota.POD_YOU), " / ".join(Quota.POD_NEXT), Quota.FURNACE_SIGN, Quota.DOOR_SIGN, Quota.DIAL_TITLE, Quota.DIAL_LAST]}
	var qone: Array = []
	for id: String in qs:
		qone.append_array(qs[id].map(func(l): return l[1]))
		qplain[id] = qs[id].map(func(l): return "%s: %s" % [{"you": "Keeper", "company": "Company"}[l[0]], l[1]])
	h.check("each quota team line stands in for a line of one player's", Quota.TEAM_LINES.keys().all(func(l): return l in qone), Quota.TEAM_LINES.keys().filter(func(l): return not l in qone))
	bad = []
	for id: String in qplain:
		if not _diff(quota_md.get(id, {}).get("lines", []), qplain[id]).is_empty():
			bad.append({id: _diff(quota_md.get(id, {}).get("lines", []), qplain[id])})
	h.check("the quota's %d sections match the script, none extra" % qplain.size(), bad.is_empty() and quota_md.size() == qplain.size(), [bad, quota_md.keys()])

	# No placeholder text anywhere in the story data. A line marked "[DRAFT] "
	# (#368) is a builder's stand-in the user is to replace: listed, not failed;
	# a narrator's line ("> ", #137) may carry it after its marker (#406).
	var re: RegEx = RegEx.create_from_string(PLACEHOLDER)
	var drafts: Array = all_lines.filter(func(l): return str(l).trim_prefix("> ").begins_with("[DRAFT] "))
	h.note("draft lines waiting for the user", drafts)
	var odd: Array = all_lines.filter(func(l): return (re.search(str(l).trim_prefix("> ").trim_prefix("[DRAFT] ")) != null) or str(l).strip_edges() == "")
	h.check("no placeholder text in %d story lines (%d marked drafts)" % [all_lines.size(), drafts.size()], odd.is_empty(), odd)
	# The parser itself found the whole script (guards against a check that
	# passes because it read nothing).
	h.check("the script parse found 21 story beats, 2 doom sections, 4 plea stages, 10 logs (8 miners', the keeper's welcome and the evacuation refusal)", beats_md.size() == 21 and doom_md.size() == 2 and pleas_md.size() == 4 and logs_md.size() == 10, {"beats": beats_md.size(), "doom": doom_md.keys(), "pleas": pleas_md.keys(), "logs": logs_md.size()})

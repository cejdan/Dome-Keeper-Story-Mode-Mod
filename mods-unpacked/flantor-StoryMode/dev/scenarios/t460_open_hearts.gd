extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 460: hearts shaken loose when the great eye opens, by difficulty
# (Normal 3, Hard 2, Brutal 1, You Asked For It 0), on top of the phase
# change's two. Run once per difficulty: -Extra "--difficulty=-2|-1|0|2".

const Director = preload("res://mods-unpacked/flantor-StoryMode/boss/boss_director.gd")
static var _Director = Director  # calls go through this: lazy_preload makes const-preload calls slow
const Boss = preload("res://mods-unpacked/flantor-StoryMode/data/boss.gd")
const TIMEOUT := 180
const WANT := {-2: 3, -1: 2, 0: 1, 2: 0}


func boot() -> Dictionary:
	return {"seed": 12345, "free": true}


func run(h) -> void:
	h.disable_waves()
	var td = Level.map.tileData
	var ch: Rect2i = td.get_meta("story_boss_chamber")
	var area: Array = []
	for y in range(ch.position.y - 4, ch.end.y + 3):
		for x in range(ch.position.x - 3, ch.end.x + 3):
			area.append(Vector2i(x, y))
	await h.reveal(area)
	await h.teleport_tile(ch.position + Vector2i(4, ch.size.y - 1))
	var started: bool = await h.until(func(): return _Director.current() == "fight", 8.0)
	h.check("the fight starts", started, _Director.current())
	if not started:
		return
	var velle = _Director.instance().velle
	velle.attack_enabled = false
	velle.spawn_bombs = false
	await h.until(func(): return velle.state == "fight", 8.0)
	await h.wait(1.0)
	var diff: int = Level.difficulty("team1")
	var want: int = int(WANT.get(diff, -1))
	h.note("difficulty", {"difficulty": diff, "tier": Boss.TIER_NAMES[Boss.tier()]})
	h.check("no hearts lying before the eye opens", velle.pickups.is_empty(), velle.pickups.size())
	for s: Dictionary in velle.stalks:
		if s["alive"]:
			_Director.explosion_at(velle.to_global(s["pos"]), "bomb")
	var opened: bool = await h.until(func(): return velle.state == "open", 6.0)
	h.check("the eye opens", opened, velle.state)
	await h.frames(2)
	h.check("%d hearts as the eye opens" % want, velle.pickups.size() == want and velle.stats["hearts_dropped"] == want, velle.pickups.size())
	await h.wait(0.8)
	await h.shot("open_hearts")
	# The phase change still adds its own two.
	velle.pickups.clear()
	velle._damage_core(velle.hp - Boss.PHASE_AT[0] + 0.5)
	await h.frames(2)
	h.check("the phase change still drops %d" % Boss.HEARTS_PER_PHASE, velle.pickups.size() == Boss.HEARTS_PER_PHASE, velle.pickups.size())

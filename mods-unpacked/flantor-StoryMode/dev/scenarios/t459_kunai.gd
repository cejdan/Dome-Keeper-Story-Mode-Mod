extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 459: the Infiltrator's kunai hurt Velle. A kunai thrown at an eye
# stalk explodes on it (four pop one), one at the shut great eye clangs off the
# lid, and once the eye is open each kunai costs Velle 0.5 and a shuriken 4.

const Director = preload("res://mods-unpacked/flantor-StoryMode/boss/boss_director.gd")
static var _Director = Director  # calls go through this: lazy_preload makes const-preload calls slow
const Boss = preload("res://mods-unpacked/flantor-StoryMode/data/boss.gd")
const TIMEOUT := 180


func boot() -> Dictionary:
	return {"seed": 12345, "free": true, "keeper": "keeper3"}


# Throws from where the keeper stands at `target` (global) and waits for it to
# explode. Returns the kunai's last position.
func _throw(h, k, target: Vector2, charged: bool, label: String = "", from = null) -> void:
	if from != null:
		# A clear line: the chamber's stone pillars stand between the floor and the eye.
		k.global_position = from
		await h.frames(1)
	var dir: Vector2 = (target - k.global_position).normalized()
	k.networkThrowKunai(charged, dir, k.position, false, Vector2.ZERO)
	var kn = null
	for c in Level.map.get_children():
		if "has_damage_upgrade" in c and not c.exploded:
			kn = c
	var path: Array = []
	for i in 6:
		if is_instance_valid(kn):
			path.append([kn.global_position.round(), kn.linear_velocity.round(), kn.exploded])
		await h.frames(1)
	h.note("throw " + label, {"keeper": k.global_position.round(), "target": target.round(), "dir": dir, "kunai": kn.get_class() if is_instance_valid(kn) else null, "path": path})
	if label != "":
		await h.burst(label, 8, 2)
	await h.wait(0.9)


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
	var k = h.keeper()
	h.check("the keeper is the Infiltrator", k != null and k.techId == "keeper3", k.techId if k else null)
	h.note("kunai", {"cooldown": Data.ofOr(k.playerId + ".keeper3.kunaicooldown", null),
		"shuriken cooldown": Data.ofOr(k.playerId + ".keeper3.shurikencooldown", null),
		"shuriken radius": Data.ofOr(k.playerId + ".keeper3.shurikenstrength", null)})
	var boss = _Director.instance()
	var started: bool = await h.until(func(): return _Director.current() == "fight", 8.0)
	h.check("the fight starts", started, _Director.current())
	if not started:
		return
	var velle = boss.velle
	velle.attack_enabled = false
	velle.spawn_bombs = false
	await h.until(func(): return velle.state == "fight", 8.0)
	await h.wait(2.0)
	await h.shot("fight")

	# 1. Two kunai at the nearest stalk pop it.
	var s: Dictionary = velle.stalks[0]
	var popped0: int = velle.stats["stalks_popped"]
	await _throw(h, k, velle.to_global(s["pos"]), false, "kunai_stalk")
	h.check("a kunai hurts a stalk", s["alive"] and s["hp"] < Boss.STALK_HP, s["hp"])
	await _throw(h, k, velle.to_global(s["pos"]), false)
	h.check("a second kunai doesn't pop it", s["alive"], s["hp"])
	await _throw(h, k, velle.to_global(s["pos"]), false)
	h.check("a third kunai doesn't pop it", s["alive"], s["hp"])
	await _throw(h, k, velle.to_global(s["pos"]), false)
	h.check("a fourth kunai pops it", not s["alive"] and velle.stats["stalks_popped"] == popped0 + 1, s["hp"])

	# 2. The shut eye: the lid clangs, no damage.
	var blocked0: int = velle.stats["blocked"]
	var hp0: float = velle.hp
	var above: Vector2 = velle.to_global(velle.eye_pos() + Vector2(-20, -90))
	await _throw(h, k, velle.to_global(velle.eye_pos()), false, "kunai_lid", above)
	h.check("a kunai on the shut lid clangs", velle.stats["blocked"] > blocked0 and velle.hp == hp0, {"blocked": velle.stats["blocked"], "hp": velle.hp})

	# 3. Pop the rest (bombs) and the eye opens.
	for st: Dictionary in velle.stalks:
		if st["alive"]:
			_Director.explosion_at(velle.to_global(st["pos"]), "bomb")
	var opened: bool = await h.until(func(): return velle.is_open(), 8.0)
	h.check("the eye opens", opened, velle.state)
	await h.wait(0.4)
	hp0 = velle.hp
	await _throw(h, k, velle.to_global(velle.eye_pos()), false, "kunai_eye", above)
	h.check("a kunai costs the open eye 0.5", is_equal_approx(velle.hp, hp0 - 0.5), {"before": hp0, "after": velle.hp})
	hp0 = velle.hp
	await _throw(h, k, velle.to_global(velle.eye_pos()), true, "shuriken_eye", above)
	h.check("a shuriken costs the open eye 4", is_equal_approx(velle.hp, hp0 - 4.0), {"before": hp0, "after": velle.hp})
	await h.shot("after")
	h.note("stats", velle.stats)

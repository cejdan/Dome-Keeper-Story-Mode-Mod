extends "res://mods-unpacked/flantor-StoryMode/dev/mp_scenario.gd"

# #476 online, host half (with t476_mp_client): the host shares its translator
# chambers' designs, opens the B2 chamber and takes the translator; the client
# checks its own chambers deal the same designs and the translator it sees
# wears its chamber's. Run: dev/mp_playtest.ps1 t476_mp_host t476_mp_client

const TIMEOUT := 360
const Art = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t476_art.gd")


func boot() -> Dictionary:
	return {"loadout": true, "nethost": true}


func run(h) -> void:
	if not await host_start(h):
		return
	await h.wait(2.0)
	var chs: Array = Art.chambers()
	var designs: Array = chs.map(func(c): return c.design)
	h.note("host designs", designs)
	h.check("3 chambers with 3 different designs", chs.size() == 3 and designs[0] != designs[1] and designs[1] != designs[2] and designs[0] != designs[2], designs)
	share("designs", designs)
	var ch = chs[0]
	var at: Vector2i = Vector2i(ch.coord)
	await h.dig_room(at + Vector2i(-3, -3), at + Vector2i(4, -1))
	await h.reveal([at, at + Vector2i(1, 0), at + Vector2i(0, 1), at + Vector2i(1, 1)])
	await h.teleport_tile(at + Vector2i(-2, -1))
	for c: Vector2i in [at, at + Vector2i(1, 0), at + Vector2i(0, 1), at + Vector2i(1, 1)]:
		var t = Level.map.getTile(Vector2(c))
		if t != null:
			Level.map.destroyTile("team1", "", t)
	await h.until(func(): return ch.currentState == ch.State.OPEN, 8.0)
	await h.wait(0.5)
	ch.registerHit("player1")
	await h.wait(1.0)
	var ts: Array = Art.translators()
	h.check("the host's translator wears design %s" % ch.design, ts.size() == 1 and ts[0].design == ch.design, ts.map(func(d): return d.design))
	if ts.size() == 1:
		share("translator", {"uid": ts[0].UID, "design": ts[0].design})
	await h.shot("host_translator")
	host_wait_clients_left(h, 120.0)
	await h.until(func(): return Network.clients.is_empty(), 120.0)

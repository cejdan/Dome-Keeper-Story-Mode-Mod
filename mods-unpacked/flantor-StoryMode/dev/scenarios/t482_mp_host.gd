extends "res://mods-unpacked/flantor-StoryMode/dev/mp_scenario.gd"

# Ticket 482 online, host half: the client buys Fill Quota with its own keys
# (t482_mp_client) and both games play "Quota Fulfilled" together, both
# keepers in every scene. The host's player one leads: grabs the crate, walks
# the hold and the boardroom, turns the dial (to `--set=<n>`, default three
# times the quota) and approves; the client's game follows. `-Extra "--eight"`:
# four local players on each side (splitscreen online), eight keepers. Pair: t482_mp_client.

const TIMEOUT := 900
const Play = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t482_play.gd")
const Quota = preload("res://mods-unpacked/flantor-StoryMode/data/quota.gd")
const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
const ID := "team1.storyretirerich"


func boot() -> Dictionary:
	var b: Dictionary = {"loadout": true, "nethost": true}
	if Story.has_user_arg("eight"):
		b["splitscreen"] = true
	return b


func run(h) -> void:
	var n: int = 8 if Story.has_user_arg("eight") else 2
	if n == 8:
		GameWorld.figuredOutMovementInLoadout = true
		for i in 4:
			h.check("host: device %d joined" % i, await h.join_device(i))
	if not await host_start(h, n, "storymode", "", ["keeper1", "keeper3", "keeper2", "keeper4", "keeper3", "keeper1", "keeper4", "keeper2"].slice(0, n)):
		return
	h.mute_beats()
	h.disable_waves()
	h.check("host: %d keepers" % n, Keepers.getAll().size() == n, Keepers.getAll().map(func(k): return [k.playerId, k.techId, k.peerId]))
	for m: Array in [["iron", 60], ["bronze", 30], ["gold", 14], ["sapphire", 8]]:
		h.set_inv(m[0], m[1])
	var q = Level.mode.get_node("StoryQuota")
	h.set_inv("money", q.price() + 10)
	h.check("host: on offer at the map's price", await h.until(func(): return int(GameWorld.upgrades.get(ID, {}).get("cost", {}).get("money", 0)) == q.price(), 6.0))
	share("go", true)
	h.check("host: the client's purchase lands", await h.until(func(): return GameWorld.boughtUpgrades.has(ID), 90.0))
	var r: Dictionary = await Play.play(h, {"every": 8.0, "set": int(Story.user_arg("set", "-1"))})
	share("led", {"set": r["set"], "shown": r["shown"].size(), "scenes": r["scenes"]})
	h.note("host: keepers in each scene", r["pups"])
	h.check("host: every scene", r["scenes"] == ["collect", "ascent", "hold", "reclaim", "board", "coda"], r["scenes"])
	h.check("host: every keeper in every scene (the coda shows the next keeper)", r["pups"].keys().all(func(k): return k == "coda" or r["pups"][k] == n), r["pups"])
	h.check("host: the team's words", r["shown"].any(func(l): return Quota.TEAM_LINES.values().has(l[2])), r["shown"].size())
	h.check("host: the end screen", await h.until(func(): return Level.stage.endingPanel != null, 120.0) and Level.stage.endingPanel.titleLabel.text == Quota.TITLE and GameWorld.won)
	h.check("host: hardly a wait, they were together", q.waited < 8.0, q.waited)
	await h.wait(2.0)
	await h.shot("end")
	await host_wait_clients_left(h, 90.0)

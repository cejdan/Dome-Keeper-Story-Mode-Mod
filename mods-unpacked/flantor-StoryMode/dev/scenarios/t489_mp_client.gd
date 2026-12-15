extends "res://mods-unpacked/flantor-StoryMode/dev/mp_scenario.gd"

# #489 online, client half: the memo opens here too, the drone's scene plays
# here (from the host), the HUD shows the team's -300, and this player's shop
# sells nothing while in debt. Pair: t489_mp_host.

const TIMEOUT := 300
const Credit = preload("res://mods-unpacked/flantor-StoryMode/credit/credit.gd")
static var _Credit = Credit  # calls go through this: lazy_preload makes const-preload calls slow
const CreditData = preload("res://mods-unpacked/flantor-StoryMode/data/credit.gd")


func boot() -> Dictionary:
	return {"netjoin": true}


func run(h) -> void:
	h.check("this is a client", not h.multiplayer.is_server())
	h.check("the host is ready", await shared(h, "go", 150.0) == true)
	var credit = _Credit.instance()
	h.check("the credit node is here too, not armed", credit != null and not _Credit.armed)
	# Stand inside the dome, out of the drone's way.
	h.keeper().teleport(Level.getDome("team1").global_position + Vector2(-20, -10))
	var id: String = await h.read_beat("client_memo", 30.0)
	h.check("the memo opens on the client", id == CreditData.MEMO, id)
	var came: bool = await h.until(func(): return credit.scene != null, 10.0)
	h.check("the drone's scene plays on the client", came)
	await h.wait(2.0)
	await h.shot("client_drone")
	if came:
		var sc = credit.scene
		await h.until(func(): return sc.phase == "landed" or sc.phase == "burst", 8.0)
		await h.burst("client_crate", 6, 3)
	await shared(h, "delivered", 40.0)
	await h.wait(1.0)
	var hud = h.get_tree().root.find_child("StoryMoneyHud", true, false)
	var hud_text: String = ""
	if hud != null:
		for l in hud.find_children("*", "Label", true, false):
			hud_text += l.text
	h.check("the client's HUD shows -300", hud_text == "-300", hud_text)
	await h.shot("client_in_debt")
	var ok: bool = await h.buy("drill1")
	await h.wait(1.0)
	h.check("the client's shop sells nothing in debt", not GameWorld.boughtUpgrades.has(h.keeper().playerId + ".drill1"), ok)
	h.check("one scene on the client", credit.scenes == 1, credit.scenes)
	await shared(h, "over", 60.0)
	await h.wait(1.0)

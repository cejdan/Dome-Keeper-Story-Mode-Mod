extends "res://mods-unpacked/flantor-StoryMode/dev/mp_scenario.gd"

# #489 online, host half: a farmed-out, broke team of two. The company's memo
# opens for both, the drone flies in on both, player 1 (the host's keeper) gets
# the Suit Blaster, the client's keeper doesn't, the team's money goes to
# -$300 and the delivery comes once a run. Pair: t489_mp_client.

const TIMEOUT := 300
const Credit = preload("res://mods-unpacked/flantor-StoryMode/credit/credit.gd")
static var _Credit = Credit  # calls go through this: lazy_preload makes const-preload calls slow
const CreditData = preload("res://mods-unpacked/flantor-StoryMode/data/credit.gd")
const DevCredit = preload("res://mods-unpacked/flantor-StoryMode/dev/dev_credit.gd")
static var _DevCredit = DevCredit  # calls go through this: lazy_preload makes const-preload calls slow


func boot() -> Dictionary:
	return {"loadout": true, "nethost": true, "beats": true}


func run(h) -> void:
	if not await host_start(h, 2, "storymode"):
		return
	h.disable_waves()
	await h.wait(1.0)
	var credit = _Credit.instance()
	h.check("armed on the host", _Credit.armed)
	share("go", true)
	await h.wait(6.0)  # the client steps into the dome
	_DevCredit.farm_out(0)
	await h.until(func(): return _Credit.state() != "", CreditData.COUNT_EVERY_S + 3.0)
	h.check("the team is stuck", _Credit.state() == "delivering" or _Credit.state() == "due", _Credit.state())
	var id: String = await h.read_beat("host_memo", 8.0)
	h.check("the memo opens on the host", id == CreditData.MEMO, id)
	await h.until(func(): return credit.scene != null, 6.0)
	await h.wait(2.0)
	await h.shot("host_drone")
	await h.until(func(): return _Credit.state() == "done" and credit.scene == null, 25.0)
	h.check("player 1 (the host's keeper) has the Blaster", GameWorld.boughtUpgrades.has("player1.suitblaster") and GameWorld.boughtUpgrades.has("player1.storysuitblaster"))
	h.check("the client's keeper doesn't", not GameWorld.boughtUpgrades.has("player2.suitblaster"))
	h.check("the team's money is -$300", int(Data.ofOr("team1.inventory.money", 0)) == -CreditData.CHARGE, Data.ofOr("team1.inventory.money", 0))
	share("delivered", true)
	await h.wait(10.0)  # the client checks its HUD and shop
	_DevCredit.farm_out(0)
	await h.wait(CreditData.COUNT_EVERY_S + 2.0)
	h.check("once per run", credit.scenes == 1 and _Credit.state() == "done", credit.scenes)
	share("over", true)
	await host_wait_clients_left(h, 90.0)

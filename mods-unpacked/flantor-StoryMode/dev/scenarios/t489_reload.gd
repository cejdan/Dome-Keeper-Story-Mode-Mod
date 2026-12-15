extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 489: the Suit Blaster on credit across a save and reload.
#   default        slot 89 (t489_delivery's end, -$180 in debt): the debt,
#                  the Blaster and "credit used" all come back; the shop still
#                  sells nothing; no second delivery; deliveries pay it off.
#   --slot=88      slot 88 (t489_delivery -Extra "--midsave": saved while the
#                  drone flew in): the delivery plays again (no memo), the
#                  Blaster is given once and the fee taken once.

const Credit = preload("res://mods-unpacked/flantor-StoryMode/credit/credit.gd")
static var _Credit = Credit  # calls go through this: lazy_preload makes const-preload calls slow
const CreditData = preload("res://mods-unpacked/flantor-StoryMode/data/credit.gd")
const StoryBeats = preload("res://mods-unpacked/flantor-StoryMode/beats/story_beats.gd")
static var _StoryBeats = StoryBeats  # calls go through this: lazy_preload makes const-preload calls slow
const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow

const MONEY := "team1.inventory.money"


func boot() -> Dictionary:
	return {"load": int(_Story.user_arg("slot", "89")), "beats": true}


func _money() -> int:
	return int(Data.ofOr(MONEY, 0))


func _blasters() -> int:
	return GameWorld.boughtUpgrades.filter(func(u): return str(u).ends_with("suitblaster")).size()


func run(h) -> void:
	h.disable_waves()
	var credit = _Credit.instance()
	var slot: String = _Story.user_arg("slot", "89")
	h.note("loaded", {"slot": slot, "state": _Credit.state(), "money": _money()})
	if slot == "88":
		h.check("loaded mid-delivery", _Credit.state() == "delivering" and _money() == 0, [_Credit.state(), _money()])
		var came: bool = await h.until(func(): return credit.scene != null, 8.0)
		h.check("the delivery plays again", came)
		h.check("without the memo again", _StoryBeats.has_played(CreditData.MEMO) and not (_StoryBeats.is_open() and _StoryBeats.instance().open_id == CreditData.MEMO))
		await h.wait(2.0)
		await h.shot("reloaded_drone")
		await h.until(func(): return _Credit.state() == "done" and credit.scene == null, 25.0)
		h.check("the Blaster is given once, the fee taken once", _Credit.state() == "done" and _blasters() == 2 and _money() == -CreditData.CHARGE and credit.scenes == 1, {"state": _Credit.state(), "bought": GameWorld.boughtUpgrades.filter(func(u): return "blaster" in str(u)), "money": _money(), "scenes": credit.scenes})
		await h.shot("reloaded_after")
		return

	h.check("the debt came back", _money() == -180, _money())
	h.check("credit used: state done", _Credit.state() == "done", _Credit.state())
	h.check("the Blaster came back (and its shop entry)", GameWorld.boughtUpgrades.has("player1.suitblaster") and GameWorld.boughtUpgrades.has("player1.storysuitblaster"))
	h.check("the check never reconnects", not _Credit.armed)
	await h.wait(1.0)
	var hud = h.get_tree().root.find_child("StoryMoneyHud", true, false)
	var hud_text: String = ""
	if hud != null:
		for l in hud.find_children("*", "Label", true, false):
			hud_text += l.text
	h.check("the HUD shows -180", hud_text == "-180", hud_text)
	await h.shot("reloaded_in_debt")
	var ok: bool = await h.buy("drill1")
	h.check("the shop still sells nothing", not ok and not GameWorld.boughtUpgrades.has("player1.drill1") and _money() == -180, _money())
	Data.apply(MONEY, -180)
	await h.wait(CreditData.COUNT_EVERY_S + 1.0)
	h.check("no second delivery", credit.scene == null and credit.scenes == 0 and not _StoryBeats.is_open())
	await h.deliver("sapphire", 4)
	await h.until(func(): return _money() >= 0, 20.0)
	h.check("deliveries pay it off", _money() >= 0, _money())

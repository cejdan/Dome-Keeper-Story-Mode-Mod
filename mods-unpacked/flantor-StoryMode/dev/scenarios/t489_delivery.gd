extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 489: the Suit Blaster on credit, the whole delivery. A farmed-out,
# broke team at the dome: the stuck check finds it, the company's memo opens
# (one page), the drone flies in with the crate, drops it beside the dome, the
# crate cracks open on the ground and fades away, player 1's keeper has the
# Suit Blaster (its shop entry bought, Heat Shielding I on offer), the drone's
# beam takes $300 and the balance shows -$300 on the HUD and in the shop. In
# debt the shop sells nothing (by real input), a lava death takes nothing,
# deliveries pay it back, and at $0 or more the shop sells again. The credit
# is once per run: broke again, nothing comes.
#   -Extra "--midsave"  saves slot 88 while the drone flies in (-> t489_reload
#                       -Extra "--slot=88"); the end of the run saves slot 89
#                       (-> t489_reload).

const Credit = preload("res://mods-unpacked/flantor-StoryMode/credit/credit.gd")
static var _Credit = Credit  # calls go through this: lazy_preload makes const-preload calls slow
const CreditData = preload("res://mods-unpacked/flantor-StoryMode/data/credit.gd")
const DevCredit = preload("res://mods-unpacked/flantor-StoryMode/dev/dev_credit.gd")
static var _DevCredit = DevCredit  # calls go through this: lazy_preload makes const-preload calls slow
const StoryBeats = preload("res://mods-unpacked/flantor-StoryMode/beats/story_beats.gd")
static var _StoryBeats = StoryBeats  # calls go through this: lazy_preload makes const-preload calls slow
const LogBox = preload("res://mods-unpacked/flantor-StoryMode/beats/LogBox.gd")
static var _LogBox = LogBox  # calls go through this: lazy_preload makes const-preload calls slow
const LogData = preload("res://mods-unpacked/flantor-StoryMode/data/logs.gd")
const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow

const MONEY := "team1.inventory.money"


func boot() -> Dictionary:
	return {"seed": 12345, "beats": true}


func _money() -> int:
	return int(Data.ofOr(MONEY, 0))


func run(h) -> void:
	h.disable_waves()
	await h.wait(1.0)
	var credit = _Credit.instance()
	h.check("the credit node is on the mode", credit != null and credit.get_parent() == Level.mode, credit)
	h.check("a new run: the check is on, nothing owed", _Credit.armed and _Credit.state() == "", [_Credit.armed, _Credit.state()])
	var k = h.keeper()
	var pid: String = k.playerId
	h.check("nobody owns the Blaster", not _Credit.blaster_owned())
	var memo: Dictionary = LogData.by_id(CreditData.MEMO)
	h.check("the memo is one page", _LogBox.pages(memo["lines"], bool(memo.get("one_page", false))).size() == 1, memo)

	var left: Dictionary = _DevCredit.farm_out(0)
	h.note("farmed out", left)
	var due: bool = await h.until(func(): return _Credit.state() != "", CreditData.COUNT_EVERY_S + 3.0)
	h.check("farmed out and broke: the check finds the team stuck", due and credit.verdicts.has("due"), {"state": _Credit.state(), "count": credit.last_count, "verdicts": credit.verdicts})
	h.check("the check let go of its listeners", not _Credit.armed)
	h.note("the stuck count", credit.last_count)
	await h.shot("stuck_at_dome")

	# The memo.
	var memo_open: bool = await h.until(func(): return _StoryBeats.is_open() and _StoryBeats.instance().open_id == CreditData.MEMO, 6.0)
	h.check("the company's memo opens", memo_open, _StoryBeats.instance().open_id)
	h.check("the waves are held from the delivery's start", Level.monstersByTeamId["team1"].disabled)
	var box = h.beat_box()
	var pages: int = box.page_count() if box != null else -1
	var text: String = box.text() if box != null else ""
	h.check("the memo shows on one page", pages == 1, pages)
	h.check("the memo is the user's words", text == "\n\n".join(PackedStringArray(memo["lines"])), text)
	if box != null:
		var frame: Control = box.find_child("LogFrame", true, false)
		var vp: Rect2 = box.get_viewport_rect()
		if frame != null:
			await h.until(func(): return not box.is_revealing(), 12.0)
			var r: Rect2 = frame.get_global_rect()
			h.check("the memo's page fits on screen", vp.encloses(r), {"frame": r, "view": vp})
	var id: String = await h.read_beat("memo", 3.0)
	h.check("the memo was read", id == CreditData.MEMO, id)

	# The drone.
	var came: bool = await h.until(func(): return credit.scene != null, 4.0)
	h.check("the drone comes once the memo is closed", came)
	var sc = credit.scene
	if sc == null:
		return
	await h.wait(1.2)
	await h.shot("drone_flying_in")
	if _Story.has_user_arg("midsave"):
		SaveGame.saveGame("singleplayer", 88, true)
		h.note("saved slot 88 mid-flight", {"state": _Credit.state()})
	await h.until(func(): return sc.phase == "hover" or sc.phase == "drop", 5.0)
	await h.shot("drone_hovering")
	await h.until(func(): return sc.phase == "drop", 3.0)
	await h.burst("crate_falls", 10, 2)
	await h.until(func(): return sc.phase == "landed", 3.0)
	await h.burst("crate_cracks", 16, 2)
	h.check("the keeper has the Suit Blaster once the crate is down", GameWorld.boughtUpgrades.has(pid + ".suitblaster"), GameWorld.boughtUpgrades.filter(func(u): return "blaster" in u))
	h.check("its shop entry is bought", GameWorld.boughtUpgrades.has(pid + ".storysuitblaster"))
	h.check("Heat Shielding I is on offer now", GameWorld.isUpgradeAddable(pid + ".storyheatshield1") if GameWorld.has_method("isUpgradeAddable") else true)
	await h.wait(0.6)
	await h.shot("crate_open")
	await h.until(func(): return sc.phase == "crate_gone" or sc.phase == "to_dome" or sc.phase == "suck", 4.0)
	await h.burst("crate_fades", 8, 4)
	await h.until(func(): return sc.phase == "suck", 6.0)
	await h.wait(0.5)
	await h.shot("beam_takes_the_fee")
	await h.burst("beam", 10, 4)
	h.check("the drone took $300: the balance is -$300", _money() == -CreditData.CHARGE, _money())
	h.check("the state is done", _Credit.state() == "done", _Credit.state())
	var gone: bool = await h.until(func(): return credit.scene == null, 8.0)
	h.check("the drone flies off and the scene ends", gone, sc.events if is_instance_valid(sc) else "freed")
	h.note("scene events", sc.events if is_instance_valid(sc) else [])
	h.check("the waves are as they were (held by the harness)", Level.monstersByTeamId["team1"].disabled)
	await h.shot("after_delivery")

	# The HUD shows the minus.
	var hud = h.get_tree().root.find_child("StoryMoneyHud", true, false)
	var hud_text: String = ""
	if hud != null:
		for l in hud.find_children("*", "Label", true, false):
			hud_text += l.text
	h.check("the money HUD shows -300", hud_text == "-300", hud_text)

	# The shop in debt: shows the minus, sells nothing (by real input).
	Level.stage.startUpgradesInput(k)
	await h.wait(1.5)
	var pop = h.get_tree().root.find_child("LabelIron", true, false)
	h.check("the shop shows -300", pop != null and pop.text == "-300", pop.text if pop != null else null)
	await h.shot("shop_in_debt")
	var bought0: int = GameWorld.boughtUpgrades.size()
	for i in 4:
		await h.press("ui_select")
		await h.wait(0.3)
	await h.press("ui_right")
	await h.wait(0.3)
	await h.press("ui_select")
	await h.wait(0.5)
	h.check("nothing was sold in debt", GameWorld.boughtUpgrades.size() == bought0 and _money() == -CreditData.CHARGE, {"bought": GameWorld.boughtUpgrades.size() - bought0, "money": _money()})
	await h.press("ui_cancel")
	await h.wait(1.0)

	# A lava death in debt takes nothing.
	var lava = Level.map.get_node_or_null("StoryLavaField")
	if lava != null:
		lava.team_death(k, "lava")
		await h.wait(0.5)
		h.check("a lava death in debt takes nothing", _money() == -CreditData.CHARGE and lava.last_penalty == 0, {"money": _money(), "penalty": lava.last_penalty})
		# Its beat (the horror saved you) opens: read it.
		await h.read_beat("lava_death", 4.0, false)

	# Deliveries pay it back.
	await h.deliver("gold", 12)
	await h.until(func(): return _money() == -CreditData.CHARGE + 120, 20.0)
	h.check("deliveries pay the debt back ($120 of gold)", _money() == -CreditData.CHARGE + 120, _money())
	await h.shot("debt_after_gold")
	if _Story.has_user_arg("midsave"):
		return
	SaveGame.saveGame("singleplayer", 89, true)
	h.note("saved slot 89 in debt", {"money": _money()})
	await h.deliver("sapphire", 4)
	await h.until(func(): return _money() >= 0, 20.0)
	await h.wait(0.5)
	h.check("back to $0 or more", _money() >= 0, _money())
	var ok: bool = await h.buy("drill1")
	h.check("the shop sells again (Drill I)", ok and GameWorld.boughtUpgrades.has(pid + ".drill1"), _money())

	# Once per run: broke and farmed out again, nothing comes.
	_DevCredit.farm_out(0)
	await h.wait(CreditData.COUNT_EVERY_S + 2.0)
	h.check("once per run: no second delivery", _Credit.state() == "done" and credit.scene == null and credit.scenes == 1 and not _StoryBeats.is_open(), {"state": _Credit.state(), "scenes": credit.scenes})

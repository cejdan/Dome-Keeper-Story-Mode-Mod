extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 489: the narrator's metal wall beat, and the runs that never need the
# credit.
#   default     the keeper reaches the gate's metal: the beat opens (three
#               lines); then gate metal breaks (a rusher's Metal Bit): the
#               check goes off for good, and a broke, farmed-out team gets no
#               delivery.
#   --owned     the keeper buys the Suit Blaster first: the check goes off,
#               and reaching the gate's metal opens no beat.

const Credit = preload("res://mods-unpacked/flantor-StoryMode/credit/credit.gd")
static var _Credit = Credit  # calls go through this: lazy_preload makes const-preload calls slow
const CreditData = preload("res://mods-unpacked/flantor-StoryMode/data/credit.gd")
const DevCredit = preload("res://mods-unpacked/flantor-StoryMode/dev/dev_credit.gd")
static var _DevCredit = DevCredit  # calls go through this: lazy_preload makes const-preload calls slow
const StoryBeats = preload("res://mods-unpacked/flantor-StoryMode/beats/story_beats.gd")
static var _StoryBeats = StoryBeats  # calls go through this: lazy_preload makes const-preload calls slow
const Metal = preload("res://mods-unpacked/flantor-StoryMode/data/metal.gd")
const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow


func boot() -> Dictionary:
	return {"seed": 12345, "beats": true}


func run(h) -> void:
	h.disable_waves()
	await h.wait(1.0)
	var credit = _Credit.instance()
	var owned: bool = _Story.has_user_arg("owned")
	if owned:
		Data.apply("team1.inventory.money", 200)
		var ok: bool = await h.buy("storysuitblaster")
		await h.wait(0.5)
		h.check("bought the Suit Blaster", ok and _Credit.blaster_owned())
		h.check("the check is off for good", not _Credit.armed and _Credit.state() == "off", {"state": _Credit.state(), "verdicts": credit.verdicts})

	var gate: Vector2i = _DevCredit.stand_on_gate(h.keeper())
	h.snap_camera()
	h.note("on the gate", gate)
	if owned:
		await h.wait(4.0)
		await h.shot("on_gate_owned")
		var seen: Array = []
		for i in 4:
			var o: String = await h.read_beat("other", 2.0, false)
			if o == "":
				break
			seen.append(o)
		h.check("Blaster owned: no metal wall beat", not seen.has(CreditData.BEAT) and not _StoryBeats.has_played(CreditData.BEAT), seen)
		return

	var id: String = await h.read_beat("metal_wall", 6.0)
	h.check("reaching the gate's metal opens the metal wall beat", id == CreditData.BEAT, id)
	await h.wait(1.0)
	# Reaching B3 has its own beat, queued behind: read what else opens.
	var others: Array = []
	for i in 4:
		var o: String = await h.read_beat("other", 2.0, false)
		if o == "":
			break
		others.append(o)
	h.check("the metal wall beat plays once", not others.has(CreditData.BEAT) and not (_StoryBeats.is_open() and _StoryBeats.instance().open_id == CreditData.BEAT), others)
	await h.shot("on_gate")

	# A rusher's Metal Bit cuts the gate.
	h.check("still armed before the gate breaks", _Credit.armed and _Credit.state() == "")
	var tile = Level.map.getTile(Vector2(gate))
	h.check("the gate tile is there", tile != null and tile.type == Metal.GATE_TYPE, tile.type if tile != null else null)
	if tile != null:
		Level.map.destroyTile("team1", "", tile)
	await h.read_beat("gate_broken", 4.0, false)
	await h.wait(0.5)
	h.check("gate metal broke: the check is off for good", not _Credit.armed and _Credit.state() == "off" and bool(Data.ofOr(CreditData.GATE_OPEN, false)), {"state": _Credit.state(), "verdicts": credit.verdicts})
	var counts0: int = credit.counts
	var checks0: int = credit.checks
	_DevCredit.farm_out(0)
	await h.wait(CreditData.COUNT_EVERY_S + 2.0)
	h.check("broke and farmed out with the gate open: nothing counted, nothing comes", credit.counts == counts0 and _Credit.state() == "off" and credit.scenes == 0 and credit.checks == checks0, {"counts": credit.counts, "checks": credit.checks})

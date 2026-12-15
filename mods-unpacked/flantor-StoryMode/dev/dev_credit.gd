extends Node

# Dev-only (#489, the Suit Blaster on credit): see the delivery by hand.
#   -- --story --credit        a farmed-out, broke run: $0, no minerals left
#                              above the gate, nothing loose. The stuck check
#                              finds it at once and the drone comes once the
#                              keeper is at the dome (it starts there).
#   -- --story --credit=gate   the same, and the keeper stands on the gate's
#                              metal in a small room: the narrator's metal
#                              wall beat opens; walk back up for the drone.
# Scenarios use the static helpers (t489_*). Host only (Data, the map).

const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const Minerals = preload("res://mods-unpacked/flantor-StoryMode/data/minerals.gd")
const Bones = preload("res://mods-unpacked/flantor-StoryMode/data/bones.gd")
const Metal = preload("res://mods-unpacked/flantor-StoryMode/data/metal.gd")
const CreditData = preload("res://mods-unpacked/flantor-StoryMode/data/credit.gd")

var _stage_id := 0


func _process(_delta: float) -> void:
	if not OS.has_feature("editor") or not _Story.has_user_arg("credit") or _Story.user_arg("scenario") != "":
		set_process(false)
		return
	var stage = Level.stage
	if stage == null or not is_instance_valid(stage) or stage.get_instance_id() == _stage_id:
		return
	if not _Story.is_story() or not stage.get("keeperInputStarted") or Keepers.getAll().is_empty() or not multiplayer.is_server():
		return
	_stage_id = stage.get_instance_id()
	var left: Dictionary = farm_out()
	print("[devcredit] farmed out: ", left)
	if _Story.user_arg("credit", "") == "gate":
		print("[devcredit] on the gate at ", stand_on_gate(Keepers.getAll()[0]))


# Takes every mineral (and miner bones) above the gate out of the map but
# `keep_iron` iron tiles, frees every loose one and sets the money to `money`,
# then wakes the stuck check. Returns what was taken.
static func farm_out(money: int = 0, keep_iron: int = 0) -> Dictionary:
	# The money first: the tiles taken below wake the check as they go.
	Data.apply("team1.inventory.money", money)
	var map = Level.map
	var td = map.tileData
	var taken: int = 0
	var kept: int = 0
	var ids: Array = []
	for m: String in Minerals.ORDER:
		ids.append(int(Minerals.TABLE[m]["tile_id"]))
	ids.append(Bones.TILE_ID)
	for id: int in ids:
		for c: Vector2i in td.get_resource_cells_by_id(id).duplicate():
			if td.get_biomev(c) > CreditData.TOP_BIOME:
				continue
			# Leave `keep_iron` iron tiles in the map (a scenario's last few).
			if id == 0 and kept < keep_iron:
				kept += 1
				continue
			var tile = map.tiles.get(Vector2(c))
			if tile != null:
				map.changeTileType(tile, Data.TILE_DIRT_START)
			else:
				td.set_resourcev(c, Data.TILE_DIRT_START)
			taken += 1
	var freed: int = 0
	if Level.drops != null and Level.drops.synchronizer != null:
		for d in Level.drops.synchronizer.drops.values():
			if is_instance_valid(d) and (Minerals.TABLE.has(str(d.get("type"))) or str(d.get("type")) == Bones.TYPE):
				Level.drops.network_free_drop(d.UID)
				freed += 1
	Data.apply("team1.inventory.money", money)
	var credit = load(Story.MOD_DIR + "credit/credit.gd").instance()
	if credit != null:
		credit.poke()
	return {"tiles": taken, "drops": freed, "money": money, "iron_kept": kept}


# Opens a small room over the gate's metal near the map's middle and puts
# keeper `k` in it. Returns the gate cell under it.
static func stand_on_gate(k) -> Vector2i:
	var map = Level.map
	var td = map.tileData
	var best := Vector2i(0, -1)
	var near: int = 1 << 30
	for c: Vector2i in td.get_resource_cells_by_id(Metal.GATE_ID):
		var d: int = absi(c.x) * 4 + c.y
		if absi(c.x) > 1 and d < near and td.get_resourcev(c + Vector2i(0, -1)) != Metal.GATE_ID:
			near = d
			best = c
	var cells: Array = []
	for y in range(best.y - 3, best.y):
		for x in range(best.x - 2, best.x + 3):
			if td.get_resourcev(Vector2i(x, y)) != Metal.GATE_ID:
				cells.append(Vector2(x, y))
	map.tileCoordsToReveal.append_array(cells)
	map.floodRevealTiles()
	if map.has_method("finish_flood"):
		map.finish_flood()
	map.freeTiles(cells)
	k.teleport(map.getTilePos(Vector2(best.x, best.y - 1)))
	# What the keeper sees round it: the gate's metal comes into view.
	var around: Array = []
	for y in range(best.y - 1, best.y + 2):
		for x in range(best.x - 4, best.x + 5):
			around.append(Vector2(x, y))
	map.tileCoordsToReveal.append_array(around)
	map.floodRevealTiles()
	return best

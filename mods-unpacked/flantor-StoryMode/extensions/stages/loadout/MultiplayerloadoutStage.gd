extends "res://stages/loadout/MultiplayerloadoutStage.gd"

# Story Mode in the loadout screen. Story Mode borrows the Relic Hunt block for
# its difficulty and map size pickers (run modifiers hidden). All four map
# sizes are open in Story Mode, whatever Relic Hunt has unlocked (#320). Every
# dome (#269) and every keeper (#297) vanilla offers is offered. Vanilla modes
# are untouched.

const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
const MapConfig = preload("res://mods-unpacked/flantor-StoryMode/data/map_config.gd")
const MAP_SIZES: Array = ["regular-small", "regular-medium", "regular-large", "regular-huge"]


@rpc("reliable", "any_peer")
func gameModeSelected(id: String, playSound: = true, firstLoad: = false):
	super(id, playSound, firstLoad)
	if Level.loadout.modeId == Story.MODE_ID:
		_story_apply()


func _story_apply() -> void:
	# The size the player last had in Story Mode, or Story Mode's default
	# (#320); never the size another mode left behind.
	var size: String = MapConfig.DEFAULT_MAP_SIZE
	if GameWorld.hasLastLoadoutsByMode(Story.MODE_ID):
		var last: Loadout = GameWorld.getLastLoadoutsByMode(Story.MODE_ID)
		if last.modeId == Story.MODE_ID:
			setLoadout(last, false)
			var had: String = str(last.modeConfig.get(CONST.MODE_CONFIG_MAP_ARCHETYPE, ""))
			if MapConfig.MAP_SIZE_SHARE.has(had):
				size = had
	mapSizeSelected(size, false, false)
	Level.loadout.modeConfig.erase(CONST.MODE_CONFIG_WORLDMODIFIERS)
	difficultySelected(Level.loadout.difficultyByTeamId.get("team1", 0), "team1", false, false)
	updateClientLoadout()


func updateBlockVisibility(forceRebuild: = false):
	var story: bool = Level.loadout != null and Level.loadout.modeId == Story.MODE_ID
	# Vanilla decides which blocks to show by mode id. Story Mode wants exactly
	# Relic Hunt's blocks, so it wears that id for the length of the call.
	if story:
		Level.loadout.modeId = CONST.MODE_RELICHUNT
	super(forceRebuild)
	if story:
		Level.loadout.modeId = Story.MODE_ID
	if initialized:
		_story_dress(story)


func _story_dress(story: bool) -> void:
	var block: Node = find_child("BlockRelicHuntLoadout", true, false)
	if block != null:
		var headline: Label = block.get_node_or_null("Headline")
		if headline != null:
			headline.text = "loadout.storymode.headline" if story else "loadout.relichunt.title"
		_story_map_sizes(story)
		var modifiers: Node = block.find_child("ModifiersBox", true, false)
		if modifiers != null and story:
			modifiers.visible = false
		_story_endings(block, story)


# --- Endings Achieved (#484) -------------------------------------------------

# A row of unlabeled icons under Story Mode's pickers, one per win (four; the
# failures have none): a black silhouette until this profile has reached that
# ending (endings/endings_seen.gd), then in colour; a reached one shows its word
# while a keeper stands on it or the mouse is over it (endings/ending_icon.gd).
# Shown only with Story Mode picked.
const ENDING_ICON_PX := 32
const ENDING_ICON_SCALE := 3          # the 32 px icons drawn at 96 px, like the loadout's other pictures


func _story_endings(block: Node, story: bool) -> void:
	var inner: Node = block.get_node_or_null("VBoxContainer")
	if inner == null:
		return
	var box: VBoxContainer = inner.get_node_or_null("StoryEndings")
	if box == null:
		if not story:
			return
		box = _make_endings_box(inner)
	box.visible = story
	if not story:
		return
	var seen: Dictionary = load(Story.MOD_DIR + "endings/endings_seen.gd").all()
	var Assets = load(Story.MOD_DIR + "util/assets.gd")
	var widest: float = 0.0
	for col in box.get_node("Icons").get_children():
		# Not reached: a flat black silhouette, no detail (the user, 2026-12-12),
		# <id>_dark.png: the icon's solid pixels only, so its glow doesn't smudge.
		var reached: bool = seen.has(col.id)
		col.set_reached(reached, Assets.tex(Story.MOD_DIR + "art/endings/%s%s.png" % [col.id, "" if reached else "_dark"]))
		widest = maxf(widest, col.caption.get_combined_minimum_size().x)
	# Every column as wide as the widest word, so the icons stay evenly spaced.
	for col in box.get_node("Icons").get_children():
		col.custom_minimum_size.x = widest


func _make_endings_box(inner: Node) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = "StoryEndings"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 20)
	# The heading looks like the block's own ("Difficulty", "Map Size").
	var like: Label = inner.find_child("Label3", true, false)
	var head: Label = like.duplicate() if like != null else Label.new()
	head.name = "Headline"
	head.text = "loadout.storymode.endings"
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(head)
	var row := HBoxContainer.new()
	row.name = "Icons"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var Seen = load(Story.MOD_DIR + "endings/endings_seen.gd")
	var Icon = load(Story.MOD_DIR + "endings/ending_icon.gd")
	for id: String in Seen.IDS:
		# The icon, and under it the ending's word while it is hovered (once reached).
		var col: VBoxContainer = Icon.new()
		col.setup(id, ENDING_ICON_PX * ENDING_ICON_SCALE, like)
		row.add_child(col)
	inner.add_child(box)
	# Under the pickers, above the (hidden in Story Mode) run modifiers.
	var pickers: Node = inner.get_node_or_null("HBoxContainer")
	if pickers != null:
		inner.move_child(box, pickers.get_index() + 1)
	return box


func _story_on() -> bool:
	return Level.loadout != null and Level.loadout.modeId == Story.MODE_ID


# Vanilla puts a locked map size back to Small whenever unlocks change; in
# Story Mode every size is open (#320).
func fallbackLockedSelections() -> void:
	var story: bool = _story_on()
	var size = Level.loadout.modeConfig.get(CONST.MODE_CONFIG_MAP_ARCHETYPE) if story else null
	super()
	if story and MAP_SIZES.has(size):
		mapSizeSelected(size, false, false)


func refreshUnlockableChoices() -> void:
	super()
	if _story_on():
		_story_map_sizes(true)


# Story Mode opens every map size (#320); other modes get vanilla's locks back
# (fillMapSizes), and a size Story Mode left selected that the mode has not
# unlocked goes back to Small.
func _story_map_sizes(story: bool) -> void:
	var box: Node = find_child("MapsizeContainers", true, false)
	if box == null:
		return
	for c in box.get_children():
		if c is Label or not MAP_SIZES.has(c.id):
			continue
		var open: bool = story or (GameWorld.unlocks.is_unlocked(c.id) and not (GameWorld.buildType == CONST.BUILD_TYPE.EXHIBITION and c.id != CONST.MAP_SMALL))
		var desc: String = CONST.mapSizesStringsById.get(c.id) + ".description" if story or GameWorld.unlocks.is_unlocked(c.id) else "unlock.mapsize." + c.id.replace("regular-", "")
		c.setChoice(CONST.mapSizesStringsById.get(c.id), c.id, null, desc)
		c.set_enabled(open)
	if not story and Level.loadout != null and multiplayer.is_server():
		var size: String = str(Level.loadout.modeConfig.get(CONST.MODE_CONFIG_MAP_ARCHETYPE, ""))
		if MAP_SIZES.has(size) and not GameWorld.unlocks.is_unlocked(size):
			mapSizeSelected(CONST.MAP_SMALL, false, true)


# --- room for every mode (#352) ---------------------------------------------------

# Vanilla's tile blocks carve room for vanilla's modes only. The list grows
# down from a fixed top, so Story Mode (last), Versus in multiplayer and any
# other mod's modes run on into the rock and the indestructible wall. Every
# loadout map is built here, so clear the cells under the list as it really is.
const MODE_LIST_MARGIN := 8.0   # world px kept clear round the list


func createMapDataFor(requirements) -> MapData:
	var tileData: MapData = super(requirements)
	_clear_mode_list(tileData)
	return tileData


# The list's world rect. The first loadout map is built before the UI's first
# layout pass, and is then cached, so lay the list out here first, top-down as
# the deferred pass would: the containers above it, then every container in it.
# Twice: a wrapping label keeps the height it had at its old width in its
# cached minimum size until that is invalidated, so the second pass first
# invalidates every size in the list.
func _mode_list_rect() -> Rect2:
	var box: Control = find_child("GameModeContainers", true, false)
	if box == null or not box.is_inside_tree():
		return Rect2()
	var chain: Array = []
	var n: Node = box.get_parent()
	while n is Control:
		chain.push_front(n)
		n = n.get_parent()
	for i in 2:
		if i == 1:
			_invalidate_tree(box)
		for c in chain:
			if c is Container:
				c.notification(Container.NOTIFICATION_SORT_CHILDREN)
		_sort_tree(box)
	var r := Rect2()
	for c in box.get_children():
		if c is Control and c.visible:
			var xf: Transform2D = c.get_global_transform()
			var cr := Rect2(xf.origin, c.size * xf.get_scale())
			r = cr if r.size == Vector2.ZERO else r.merge(cr)
	return r


func _invalidate_tree(c: Node) -> void:
	for ch in c.get_children():
		_invalidate_tree(ch)
	if c is Control:
		c.update_minimum_size()


func _sort_tree(c: Node) -> void:
	if c is Container:
		c.notification(Container.NOTIFICATION_SORT_CHILDREN)
	for ch in c.get_children():
		if ch is Control and ch.visible:
			_sort_tree(ch)


func _clear_mode_list(tileData: MapData) -> void:
	var r: Rect2 = _mode_list_rect()
	if r.size.x <= 0.0 or r.size.y <= 0.0 or MAP == null:
		return
	r = r.grow(MODE_LIST_MARGIN)
	var a: Vector2i = MAP.getTileCoord(r.position)
	var b: Vector2i = MAP.getTileCoord(r.end)
	var cleared: int = 0
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			var c := Vector2(x, y)
			if tileData.get_resourcev(c) >= 0:
				tileData.clear_resource(c)
				cleared += 1
	ModLoaderLog.info("Loadout: cleared %d cells under the mode list (%s..%s)" % [cleared, a, b], "flantor-StoryMode")


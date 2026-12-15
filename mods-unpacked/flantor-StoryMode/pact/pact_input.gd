extends InputProcessor

# Input while the pact plays (#478): nothing reaches the game. The pause key
# opens the pause menu; left and right walk (`dir`); up and down do nothing
# (#486: they filled the skip ring); any other key hurries a line, sings a
# note, and held counts toward skipping a scene (`held`).

signal tapped

var owner_node = null            # pact_director: gives the pause menu a keeper
var only: int = -1               # splitscreen: the device that leads (player one's); -1 any
var dir: float = 0.0
var held: bool = false
var _left: bool = false
var _right: bool = false
var _stick: float = 0.0
var _down: Dictionary = {}


func _recalc() -> void:
	dir = (1.0 if _right else 0.0) - (1.0 if _left else 0.0)
	if dir == 0.0:
		dir = _stick
	held = not _down.is_empty()


func buttonEvent(event) -> bool:
	if justPressed(event, "escape"):
		# the menu is for whoever pressed it (splitscreen: any player's device)
		var k = Keepers.getLocalKeeperByDeviceId(InputSystem.getDeviceIndex(event))
		if k == null and deviceId >= 0:
			k = Keepers.getLocalKeeperByDeviceId(deviceId)
		if k == null and owner_node != null:
			k = owner_node.local_keeper()
		if k != null and Level.stage != null:
			Level.stage.openPauseMenu(k)
		return true
	if only >= 0 and InputSystem.getDeviceIndex(event) != only:
		return true
	var side: bool = false
	if event.is_action("ui_left"):
		_left = pressed(event, "ui_left")
		side = true
	elif event.is_action("ui_right"):
		_right = pressed(event, "ui_right")
		side = true
	if side:
		_recalc()
		return true
	if event.is_action("ui_up") or event.is_action("ui_down"):
		return true
	var id: String = event.as_text() if not (event is InputEventJoypadButton) else "pad%d" % event.button_index
	if event is InputEventKey:
		id = "k%d" % (event.physical_keycode if event.physical_keycode != 0 else event.keycode)
	elif event is InputEventMouseButton:
		if event.button_index > 2:
			return true
		id = "m%d" % event.button_index
	elif event is InputEventJoypadMotion:
		return true
	if event.is_pressed():
		if not _down.has(id):
			_down[id] = true
			_recalc()
			tapped.emit()
	else:
		_down.erase(id)
		_recalc()
	return true


func stick_move(event) -> bool:
	if event.axis == JOY_AXIS_LEFT_X and (only < 0 or InputSystem.getDeviceIndex(event) == only):
		_stick = event.axis_value if absf(event.axis_value) >= Options.gamepadStickDeadZone else 0.0
		_recalc()
	return true


func mouse_move(_event) -> bool:
	return true


func onPaused() -> void:
	clear()


func clear() -> void:
	_left = false
	_right = false
	_stick = 0.0
	_down.clear()
	_recalc()

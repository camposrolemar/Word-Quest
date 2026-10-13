class_name GameInput
extends RefCounted
## Registers the WORD QUEST movement bindings at runtime.
##
## The project ships without WASD bindings and Android needs an on-screen stick, so the
## controls are installed in code at startup rather than baked into project.godot.
## That keeps the design resolution, renderer and Android settings untouched while still
## giving desktop demonstrations the familiar WASD / arrow-key scheme.

## Arrow keys already exist as Godot's built-in ui_* actions; WASD is added to them so
## both schemes drive the same action.
const WASD_BINDINGS: Dictionary = {
	"ui_left": [KEY_A, KEY_LEFT],
	"ui_right": [KEY_D, KEY_RIGHT],
	"ui_up": [KEY_W, KEY_UP],
	"ui_down": [KEY_S, KEY_DOWN],
}

## Explicit action names used by PlayerCharacter, kept separate from the ui_* defaults so
## a future control remap has a stable target.
const MOVE_BINDINGS: Dictionary = {
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"move_up": [KEY_W, KEY_UP],
	"move_down": [KEY_S, KEY_DOWN],
}


static func install() -> void:
	for action_name: String in WASD_BINDINGS:
		_ensure_action(action_name)
		for keycode: int in WASD_BINDINGS[action_name]:
			_add_key(action_name, keycode)
	for action_name: String in MOVE_BINDINGS:
		_ensure_action(action_name)
		for keycode: int in MOVE_BINDINGS[action_name]:
			_add_key(action_name, keycode)
	_ensure_action("interact")
	_add_key("interact", KEY_SPACE)
	_add_key("interact", KEY_ENTER)
	_add_key("interact", KEY_KP_ENTER)
	_ensure_action("ui_cancel_extra")
	_add_key("ui_cancel_extra", KEY_ESCAPE)


static func _ensure_action(action_name: String) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)


static func _add_key(action_name: String, keycode: int) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = keycode
	# Avoid stacking duplicate events when the scene is re-entered.
	for existing: InputEvent in InputMap.action_get_events(action_name):
		if existing is InputEventKey and (existing as InputEventKey).physical_keycode == keycode:
			return
	InputMap.action_add_event(action_name, event)

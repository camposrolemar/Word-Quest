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

## Explicit action names used by the player controller (Player3D), kept separate from the
## ui_* defaults so a future control remap has a stable target.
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
	# E as well, because the world has been telling the learner to press it: every marker's floating
	# prompt reads "PRESS E" and the walk-up prompt reads "PRESS E OR TAP ENTER", which was false --
	# E was bound only in the frozen prototype, by a different action name. Binding it here is one
	# line and makes three existing on-screen prompts true.
	_add_key("interact", KEY_E)
	# Jump is real locomotion, not a prototype extra: the avatar already had gravity, a
	# grounded-only take-off and a full jump clip set, but no key or touch control reaching it.
	# SPACE is the binding the prototype and the desktop convention both use. It is also an
	# `interact` key, so `VillageWorld._update_interaction()` ignores an interact press that is
	# the same event as this action; walking up to a signpost still enters it with E or ENTER.
	_ensure_action("jump")
	_add_key("jump", KEY_SPACE)
	# `Player3D._try_jump` also polls this older action name so a scene that installs only the
	# prototype bindings keeps working. Registering it here keeps that poll from raising
	# "the InputMap action ... doesn't exist" on every physics frame.
	_ensure_action("prototype_jump")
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

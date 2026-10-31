class_name PrototypeInput
extends RefCounted
## Throwaway extra bindings for the Cartoon 3D prototype.
##
## `GameInput` owns the shipped 2D control scheme and is deliberately left untouched, so
## the prototype registers its own two extra actions here instead of editing that file.
## Both keys differ from every existing binding on purpose: jump is Space, opening a
## location is E/Enter. That keeps "hop" and "enter" from ever sharing a key press, which
## matters because a Grade 3 learner will hit exactly the wrong one if they overlap.
##
## Delete with the rest of prototype/ once the direction is signed off.

const BINDINGS: Dictionary = {
	"prototype_jump": [KEY_SPACE],
	"prototype_interact": [KEY_E],
}


static func install() -> void:
	for action_name: String in BINDINGS:
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		for keycode: int in BINDINGS[action_name]:
			_add_key(action_name, keycode)


static func _add_key(action_name: String, keycode: int) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = keycode
	for existing: InputEvent in InputMap.action_get_events(action_name):
		if existing is InputEventKey and (existing as InputEventKey).physical_keycode == keycode:
			return
	InputMap.action_add_event(action_name, event)

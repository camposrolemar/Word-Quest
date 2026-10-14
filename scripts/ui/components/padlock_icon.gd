extends TextureRect
## Padlock badge marking a locked location or mission.
##
## Was a placeholder that drew a padlock with primitives. Now backed by the hand-authored
## assets/art/ui/padlock.svg. Unlocked still desaturates and shrinks slightly rather than
## disappearing, so a row keeps its shape when it unlocks mid-session.

const PADLOCK_TEXTURE: Texture2D = preload("res://assets/art/ui/padlock.svg")

const LOCKED_COLOR: Color = Color(1, 1, 1, 1)
const UNLOCKED_COLOR: Color = Color(0.85, 0.88, 0.90, 0.32)

@export var locked: bool = true


func _ready() -> void:
	if texture == null:
		texture = PADLOCK_TEXTURE
	custom_minimum_size = Vector2(52, 52)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_locked(locked)


func set_locked(p_locked: bool) -> void:
	locked = p_locked
	modulate = LOCKED_COLOR if locked else UNLOCKED_COLOR
	queue_redraw()

extends TextureRect
## Decorative green foliage sprig, the motif that flanks titles and buttons.
##
## Was a placeholder that drew leaf blobs when no texture was assigned. Now backed by the
## hand-authored assets/art/ui/foliage_sprig.svg, so the real artwork shows. A caller that
## assigns its own `texture` still wins; the sprig art is only the default.

const SPRIG_TEXTURE: Texture2D = preload("res://assets/art/ui/foliage_sprig.svg")


func _ready() -> void:
	if texture == null:
		texture = SPRIG_TEXTURE
	custom_minimum_size = Vector2(96, 48)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE

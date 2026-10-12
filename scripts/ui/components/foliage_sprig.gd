extends TextureRect
## Decorative green foliage sprig.
##
## Placeholder only. With no texture assigned this draws simple leaf blobs so
## the element is actually visible during layout testing. Once an approved
## sprite is assigned to `texture`, the draw call is skipped entirely and the
## real artwork is shown.

func _ready() -> void:
	custom_minimum_size = Vector2(64, 48)
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	modulate = Color(0.2, 0.6, 0.2, 1.0)
	queue_redraw()


func _draw() -> void:
	if texture != null:
		return
	var height: float = size.y
	draw_circle(Vector2(size.x * 0.30, height * 0.50), height * 0.35, Color(0.16, 0.48, 0.16))
	draw_circle(Vector2(size.x * 0.55, height * 0.40), height * 0.30, Color(0.24, 0.62, 0.24))
	draw_circle(Vector2(size.x * 0.76, height * 0.55), height * 0.28, Color(0.16, 0.48, 0.16))
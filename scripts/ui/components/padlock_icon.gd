extends TextureRect
## Padlock icon on a dark circular base.
##
## Placeholder only. With no texture assigned this draws a simple padlock so
## the locked/unlocked state is actually visible during layout testing. Once an
## approved sprite is assigned to `texture`, the draw call is skipped entirely.

@export var locked: bool = true


func _ready() -> void:
	custom_minimum_size = Vector2(48, 48)
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	set_locked(locked)


func set_locked(p_locked: bool) -> void:
	locked = p_locked
	queue_redraw()


func _draw() -> void:
	if texture != null:
		return
	var center: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.45
	draw_circle(center, radius, Color(0.13, 0.13, 0.15))
	if locked:
		var gold: Color = Color(0.92, 0.78, 0.25)
		draw_arc(center + Vector2(0.0, -radius * 0.10), radius * 0.26, PI, TAU, 18, gold, 4.0)
		draw_rect(Rect2(center.x - radius * 0.32, center.y - radius * 0.10, radius * 0.64, radius * 0.66), gold)
	else:
		var green: Color = Color(0.35, 0.80, 0.35)
		draw_arc(center + Vector2(radius * 0.16, -radius * 0.10), radius * 0.26, PI * 0.55, TAU, 18, green, 4.0)
		draw_rect(Rect2(center.x - radius * 0.32, center.y - radius * 0.10, radius * 0.64, radius * 0.58), green)
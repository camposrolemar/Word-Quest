class_name CalmPageBackdrop
extends Control
## Sky page behind the text-heavy screens: a soft vertical gradient, two hazy clouds, a
## low-contrast meadow ridge and a few distant treetops.
##
## It is scenery, not content: contrast is kept well below the cream panels' so no
## learning text is ever asked to compete with it. Shared rather than private to one
## screen so In Progress, My Progress, Level Complete, Settings, Credits and the activity
## sessions render the same backdrop as the Word Corner hub instead of each drawing its
## own.
##
## Drawn, not an image: nothing to import, nothing to leak, and it scales to any viewport
## without a crop. GL Compatibility safe -- _draw() only.

const SKY_TOP: Color = Color(0.478, 0.749, 0.937)
const SKY_MID: Color = Color(0.663, 0.859, 0.969)
const SKY_LOW: Color = Color(0.898, 0.960, 0.988)
const RIDGE_FAR: Color = Color(0.639, 0.812, 0.749, 0.55)
const RIDGE_NEAR: Color = Color(0.518, 0.733, 0.561, 0.50)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 1.0 or h <= 1.0:
		return

	var bands: int = 40
	var band_h: float = h / float(bands)
	for index: int in bands:
		var t: float = float(index) / float(bands - 1)
		var colour: Color = SKY_TOP.lerp(SKY_MID, minf(t * 1.6, 1.0))
		if t > 0.52:
			colour = colour.lerp(SKY_LOW, (t - 0.52) / 0.48)
		draw_rect(Rect2(0.0, band_h * float(index), w, band_h + 1.0), colour, true)

	# Warm sun haze, upper right.
	draw_circle(Vector2(w * 0.86, h * 0.16), h * 0.20, Color(1.0, 0.97, 0.86, 0.22))
	draw_circle(Vector2(w * 0.86, h * 0.16), h * 0.11, Color(1.0, 0.98, 0.90, 0.30))

	# Two overlapping cloud banks, faint enough that the header panel stays the focus.
	_cloud(Vector2(w * 0.20, h * 0.13), h * 0.052, w * 0.045)
	_cloud(Vector2(w * 0.68, h * 0.25), h * 0.040, w * 0.034)

	# Distant meadow so the page has a horizon without becoming an illustration.
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, h * 0.86),
		Vector2(w * 0.18, h * 0.80),
		Vector2(w * 0.40, h * 0.855),
		Vector2(w * 0.63, h * 0.795),
		Vector2(w * 0.85, h * 0.85),
		Vector2(w, h * 0.81),
		Vector2(w, h),
		Vector2(0.0, h),
	]), RIDGE_FAR)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, h * 0.94),
		Vector2(w * 0.26, h * 0.90),
		Vector2(w * 0.52, h * 0.945),
		Vector2(w * 0.78, h * 0.90),
		Vector2(w, h * 0.935),
		Vector2(w, h),
		Vector2(0.0, h),
	]), RIDGE_NEAR)

	# A handful of treetops on the ridge line: the village is still out there.
	for slot: float in [0.10, 0.17, 0.46, 0.55, 0.79, 0.90]:
		var cx: float = w * slot
		var cy: float = h * 0.885
		draw_circle(Vector2(cx, cy), h * 0.016, Color(0.42, 0.63, 0.47, 0.55))
		draw_circle(Vector2(cx - h * 0.011, cy + h * 0.006), h * 0.011, Color(0.46, 0.67, 0.50, 0.45))
		draw_circle(Vector2(cx + h * 0.011, cy + h * 0.006), h * 0.011, Color(0.46, 0.67, 0.50, 0.45))


func _cloud(centre: Vector2, radius: float, spread: float) -> void:
	draw_circle(centre, radius, Color(1.0, 1.0, 1.0, 0.38))
	draw_circle(centre + Vector2(spread, radius * 0.22), radius * 0.72, Color(1.0, 1.0, 1.0, 0.30))
	draw_circle(centre - Vector2(spread, radius * 0.18), radius * 0.62, Color(1.0, 1.0, 1.0, 0.28))

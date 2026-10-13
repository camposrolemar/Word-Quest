class_name LocationMarker
extends Node2D
## The visible landmark for one village location on the map.
##
## Placeholder scenery, drawn in code because the repository ships no location artwork.
## Every landmark has a distinct silhouette and colour so the eight places are
## recognisable at a glance, plus a signboard showing the name and its current
## state. Replacing this later means assigning a texture and extending `_draw`.

var location_id: String = "home"
var display_name: String = "Home"
var is_unlocked: bool = false
var is_completed: bool = false
var day_index: int = 1

var _flash: float = 0.0


static func palette_for(identifier: String) -> Dictionary:
	match identifier:
		"home":
			return {"body": Color(0.86, 0.72, 0.52), "roof": Color(0.72, 0.32, 0.28), "accent": Color(0.98, 0.86, 0.60)}
		"road":
			return {"body": Color(0.78, 0.66, 0.46), "roof": Color(0.55, 0.40, 0.22), "accent": Color(0.86, 0.72, 0.44)}
		"church":
			return {"body": Color(0.94, 0.92, 0.88), "roof": Color(0.42, 0.30, 0.56), "accent": Color(0.95, 0.85, 0.45)}
		"sari_sari_store":
			return {"body": Color(0.90, 0.80, 0.60), "roof": Color(0.30, 0.55, 0.70), "accent": Color(0.95, 0.70, 0.30)}
		"farm":
			return {"body": Color(0.80, 0.74, 0.52), "roof": Color(0.46, 0.34, 0.20), "accent": Color(0.92, 0.78, 0.25)}
		"gymnasium":
			return {"body": Color(0.88, 0.88, 0.92), "roof": Color(0.82, 0.32, 0.34), "accent": Color(0.35, 0.55, 0.80)}
		"libuacan_cold_spring":
			return {"body": Color(0.76, 0.88, 0.84), "roof": Color(0.22, 0.52, 0.58), "accent": Color(0.55, 0.90, 0.92)}
		_:
			return {"body": Color(0.92, 0.84, 0.64), "roof": Color(0.36, 0.42, 0.62), "accent": Color(0.95, 0.82, 0.30)}


func setup(entry: Location) -> void:
	location_id = entry.id
	display_name = entry.display_name
	day_index = entry.day_index
	queue_redraw()


func set_state(unlocked: bool, completed: bool) -> void:
	if unlocked != is_unlocked or completed != is_completed:
		is_unlocked = unlocked
		is_completed = completed
		queue_redraw()


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 2.0)
		queue_redraw()


func pulse() -> void:
	_flash = 1.0
	queue_redraw()


func _draw() -> void:
	var palette: Dictionary = palette_for(location_id)
	var body: Color = palette.get("body", Color(0.8, 0.7, 0.5))
	var roof: Color = palette.get("roof", Color(0.5, 0.35, 0.25))
	var accent: Color = palette.get("accent", Color(0.95, 0.8, 0.3))

	# Locked places are desaturated so the open ones read first.
	var tint: Color = Color(1, 1, 1, 1) if is_unlocked else Color(0.55, 0.55, 0.60, 1)
	body = body.lerp(Color(0.45, 0.45, 0.50), 0.55 if not is_unlocked else 0.0)
	roof = roof.lerp(Color(0.40, 0.40, 0.45), 0.55 if not is_unlocked else 0.0)

	draw_circle(Vector2(0, 78), 78.0, Color(0, 0, 0, 0.12))

	# base slab
	draw_rect(Rect2(-70, -20, 140, 100), body, true)
	draw_rect(Rect2(-70, -20, 140, 100), UITheme.COLOR_WOOD_DARK, false, 3.0)

	match location_id:
		"church":
			# steeple
			draw_rect(Rect2(-16, -110, 32, 92), body, true)
			draw_colored_polygon(PackedVector2Array([Vector2(-26, -110), Vector2(26, -110), Vector2(0, -152)]), roof)
			draw_line(Vector2(0, -152), Vector2(0, -172), UITheme.COLOR_WOOD_DARK, 4.0)
			draw_line(Vector2(-9, -164), Vector2(9, -164), UITheme.COLOR_WOOD_DARK, 4.0)
		"gymnasium":
			# arched roof
			draw_rect(Rect2(-86, -20, 172, 40), body, true)
			for step: int in 7:
				draw_arc(Vector2(-78 + step * 26.0, -20), 22.0, PI, TAU, 16, roof, 7.0)
		"sari_sari_store":
			# striped awning
			for stripe: int in 8:
				draw_rect(Rect2(-76 + stripe * 19.0, -48, 19, 28), roof if stripe % 2 == 0 else accent, true)
			draw_rect(Rect2(-76, -48, 152, 28), UITheme.COLOR_WOOD_DARK, false, 3.0)
		"farm":
			# barn roof plus a crop row
			draw_colored_polygon(PackedVector2Array([Vector2(-84, -20), Vector2(84, -20), Vector2(0, -76)]), roof)
			for stalk: int in 5:
				draw_line(Vector2(-50 + stalk * 25.0, 20), Vector2(-50 + stalk * 25.0, -12), Color(0.95, 0.80, 0.30), 5.0)
		"libuacan_cold_spring":
			# pool and rocks
			draw_circle(Vector2(0, 34), 62.0, accent)
			draw_arc(Vector2(0, 34), 62.0, 0.0, TAU, 32, UITheme.COLOR_WOOD_DARK, 4.0)
			draw_circle(Vector2(-78, 46), 18.0, Color(0.55, 0.55, 0.58))
			draw_circle(Vector2(76, 50), 14.0, Color(0.55, 0.55, 0.58))
			# shelter posts
			draw_rect(Rect2(-64, -60, 10, 74), roof, true)
			draw_rect(Rect2(54, -60, 10, 74), roof, true)
			draw_colored_polygon(PackedVector2Array([Vector2(-84, -60), Vector2(84, -60), Vector2(0, -96)]), roof)
		"road":
			# gate posts with the wooden barrier beam
			draw_rect(Rect2(-74, -64, 16, 148), roof, true)
			draw_rect(Rect2(58, -64, 16, 148), roof, true)
			draw_rect(Rect2(-58, -40, 116, 20), accent, true)
			draw_rect(Rect2(-58, -40, 116, 20), UITheme.COLOR_WOOD_DARK, false, 3.0)
		_:
			# home and school: simple roof + door
			draw_colored_polygon(PackedVector2Array([Vector2(-84, -20), Vector2(84, -20), Vector2(0, -74)]), roof)
			draw_rect(Rect2(-18, 26, 36, 54), UITheme.COLOR_WOOD_DARK, true)

	# door / window detail
	if location_id != "libuacan_cold_spring":
		draw_rect(Rect2(-18, 30, 36, 50), Color(0.35, 0.22, 0.14), true)

	# signboard with the place name
	var sign_w: float = maxf(150.0, float(display_name.length()) * 13.0)
	var sign_rect: Rect2 = Rect2(-sign_w * 0.5, -196.0, sign_w, 44.0)
	var sign_fill: Color = accent if is_unlocked else Color(0.45, 0.45, 0.48)
	if _flash > 0.0:
		sign_fill = sign_fill.lerp(Color(1, 1, 1), _flash * 0.7)
	draw_rect(sign_rect, sign_fill, true)
	draw_rect(sign_rect, UITheme.COLOR_WOOD_DARK, false, 4.0)
	draw_rect(Rect2(-5, sign_rect.position.y + 44.0, 10, 26.0), UITheme.COLOR_WOOD_DARK, true)
	var font: Font = ThemeDB.get_fallback_font()
	var size: int = 22
	var text: String = display_name.to_upper()
	while font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > sign_w - 16.0 and size > 12:
		size -= 1
	draw_string(font, sign_rect.position + Vector2(8.0, float(size) + 8.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, UITheme.COLOR_WOOD_DARK)

	# state badge: padlock for locked, tick for completed, day number otherwise
	var badge: Vector2 = Vector2(sign_w * 0.5 - 6.0, -196.0 + 22.0)
	draw_circle(badge, 21.0, UITheme.COLOR_WOOD_DARK)
	if not is_unlocked:
		draw_rect(Rect2(badge.x - 10.0, badge.y - 4.0, 20.0, 15.0), Color(0.92, 0.90, 0.85), true)
		draw_arc(badge + Vector2(0, -4), 8.0, PI, TAU, 14, Color(0.92, 0.90, 0.85), 4.0)
	elif is_completed:
		draw_line(badge + Vector2(-9, 1), badge + Vector2(-2, 8), UITheme.COLOR_GOLD_STAR, 5.0)
		draw_line(badge + Vector2(-2, 8), badge + Vector2(10, -8), UITheme.COLOR_GOLD_STAR, 5.0)
	else:
		draw_string(font, badge + Vector2(-7, 8), str(day_index), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UITheme.COLOR_TEXT_LIGHT)

class_name LocationMarker
extends Node2D
## The visible landmark for one village location on the map.
##
## Placeholder scenery drawn in code, because the repository ships no location artwork.
## Each of the eight places gets its own silhouette so it is recognisable at a glance,
## plus a carved wooden sign, a state badge, and a soft glow that marks the location the
## learner can currently enter. Locked places are desaturated and carry a padlock.
##
## Assigning real painted sprites later means extending `_draw`; the state logic and the
## sign/badge layout stay as they are.

var location_id: String = "home"
var display_name: String = "Home"
var day_index: int = 1
var is_unlocked: bool = false
var is_completed: bool = false
## Set by the map for the one location the learner should walk to next.
var is_active_target: bool = false

var _pulse: float = 0.0
var _time: float = 0.0


static func palette_for(identifier: String) -> Dictionary:
	match identifier:
		"home":
			return {"wall": Color(0.94, 0.83, 0.63), "roof": Color(0.74, 0.36, 0.30), "trim": Color(0.62, 0.28, 0.24), "accent": Color(0.99, 0.86, 0.58)}
		"road":
			return {"wall": Color(0.88, 0.76, 0.55), "roof": Color(0.58, 0.42, 0.24), "trim": Color(0.42, 0.30, 0.17), "accent": Color(0.93, 0.78, 0.45)}
		"church":
			return {"wall": Color(0.96, 0.94, 0.90), "roof": Color(0.44, 0.32, 0.58), "trim": Color(0.32, 0.24, 0.42), "accent": Color(0.99, 0.86, 0.42)}
		"sari_sari_store":
			return {"wall": Color(0.93, 0.85, 0.66), "roof": Color(0.28, 0.54, 0.70), "trim": Color(0.20, 0.42, 0.56), "accent": Color(0.98, 0.72, 0.30)}
		"farm":
			return {"wall": Color(0.86, 0.80, 0.58), "roof": Color(0.52, 0.30, 0.20), "trim": Color(0.38, 0.22, 0.15), "accent": Color(0.96, 0.80, 0.26)}
		"gymnasium":
			return {"wall": Color(0.91, 0.92, 0.95), "roof": Color(0.80, 0.30, 0.34), "trim": Color(0.60, 0.22, 0.26), "accent": Color(0.34, 0.56, 0.82)}
		"libuacan_cold_spring":
			return {"wall": Color(0.80, 0.91, 0.86), "roof": Color(0.20, 0.52, 0.58), "trim": Color(0.15, 0.40, 0.46), "accent": Color(0.60, 0.92, 0.94)}
		_:
			return {"wall": Color(0.94, 0.88, 0.70), "roof": Color(0.34, 0.42, 0.64), "trim": Color(0.24, 0.30, 0.48), "accent": Color(0.99, 0.84, 0.34)}


func setup(entry: Location) -> void:
	location_id = entry.id
	display_name = entry.display_name
	day_index = entry.day_index
	queue_redraw()


func set_state(unlocked: bool, completed: bool, active: bool = false) -> void:
	if unlocked != is_unlocked or completed != is_completed or active != is_active_target:
		is_unlocked = unlocked
		is_completed = completed
		is_active_target = active
		queue_redraw()


func pulse() -> void:
	_pulse = 1.0


func _process(delta: float) -> void:
	if _pulse > 0.0:
		_pulse = maxf(0.0, _pulse - delta * 1.6)
		queue_redraw()
	if is_active_target:
		_time += delta
		queue_redraw()


func _draw() -> void:
	var palette: Dictionary = palette_for(location_id)
	var wall: Color = palette["wall"]
	var roof: Color = palette["roof"]
	var trim: Color = palette["trim"]
	var accent: Color = palette["accent"]

	# Locked places recede so the open ones read first.
	if not is_unlocked:
		wall = wall.lerp(Color(0.46, 0.46, 0.50), 0.62)
		roof = roof.lerp(Color(0.40, 0.40, 0.45), 0.62)
		trim = trim.lerp(Color(0.36, 0.36, 0.40), 0.62)
		accent = accent.lerp(Color(0.50, 0.50, 0.54), 0.62)

	_draw_glow(accent)
	draw_circle(Vector2(0, 92), 84.0, Color(0, 0, 0, 0.14))
	_draw_ground_pad(accent)

	# The illustrated landmark replaces the drawn building. The per-location _draw_*
	# helpers above are kept intact so the procedural art is still available, but the
	# texture is what a player now sees: consistent contour weight with the rest of the
	# game and a recognisable silhouette per place.
	var landmark: Texture2D = ArtLibrary.location(location_id)
	if landmark != null:
		_draw_landmark(landmark)
	else:
		match location_id:
			"church": _draw_church(wall, roof, trim, accent)
			"gymnasium": _draw_gymnasium(wall, roof, trim, accent)
			"sari_sari_store": _draw_store(wall, roof, trim, accent)
			"farm": _draw_farm(wall, roof, trim, accent)
			"libuacan_cold_spring": _draw_spring(wall, roof, trim, accent)
			"road": _draw_road_gate(wall, roof, trim, accent)
			"school": _draw_school(wall, roof, trim, accent)
			_: _draw_home(wall, roof, trim, accent)

	_draw_sign(accent)


## Draws the hand-authored landmark centred on the marker. Sized to occupy roughly the same
## footprint the drawn buildings used, so the sign and badge stay put.
func _draw_landmark(landmark: Texture2D) -> void:
	var target: Vector2 = Vector2(196.0, 196.0)
	var source: Vector2 = Vector2(landmark.get_width(), landmark.get_height())
	if source.x <= 0.0 or source.y <= 0.0:
		return
	# Fit inside the target box without distorting the artwork.
	var fit: float = minf(target.x / source.x, target.y / source.y)
	var drawn: Vector2 = source * fit
	var at: Vector2 = Vector2(-drawn.x * 0.5, -drawn.y * 0.5 + 40.0)
	var tint: Color = Color(1, 1, 1, 1) if is_unlocked else Color(0.74, 0.76, 0.80, 1)
	draw_texture_rect(landmark, Rect2(at, drawn), false, tint)


## Soft halo marking the location the learner should head for, plus a pulse when they
## arrive. This is the visual cue that pairs with the proximity prompt.
func _draw_glow(accent: Color) -> void:
	if not is_unlocked:
		return
	var base: float = 26.0
	if is_active_target:
		base += sin(_time * 2.4) * 6.0
	if _pulse > 0.0:
		base += _pulse * 34.0
	draw_circle(Vector2(0, 40), base, Color(accent.r, accent.g, accent.b, 0.20))
	draw_circle(Vector2(0, 40), base * 0.62, Color(accent.r, accent.g, accent.b, 0.22))


func _draw_ground_pad(accent: Color) -> void:
	# A worn earth pad so buildings sit on the terrain instead of floating.
	draw_circle(Vector2(0, 74), 76.0, Color(0.60, 0.53, 0.38, 0.55))
	draw_circle(Vector2(0, 74), 58.0, Color(0.68, 0.60, 0.44, 0.60))


func _outline(rect: Rect2, colour: Color, width: float = 3.0) -> void:
	draw_rect(rect, colour, false, width)


func _door(centre_y: float, width: float = 34.0, height: float = 52.0) -> void:
	draw_rect(Rect2(-width * 0.5, centre_y - height, width, height), Color(0.34, 0.22, 0.14), true)
	_outline(Rect2(-width * 0.5, centre_y - height, width, height), UITheme.COLOR_WOOD_DARKEST, 2.5)
	draw_circle(Vector2(width * 0.26, centre_y - height * 0.5), 3.4, UITheme.COLOR_GOLD_STAR)


func _window(centre: Vector2, size: float, accent: Color) -> void:
	draw_rect(Rect2(centre.x - size * 0.5, centre.y - size * 0.5, size, size), Color(0.56, 0.82, 0.92), true)
	_outline(Rect2(centre.x - size * 0.5, centre.y - size * 0.5, size, size), UITheme.COLOR_WOOD_DARKEST, 2.5)
	draw_line(centre + Vector2(-size * 0.5, 0), centre + Vector2(size * 0.5, 0), UITheme.COLOR_WOOD_DARKEST, 2.0)
	draw_line(centre + Vector2(0, -size * 0.5), centre + Vector2(0, size * 0.5), UITheme.COLOR_WOOD_DARKEST, 2.0)
	if is_unlocked:
		draw_circle(centre + Vector2(size * 0.2, -size * 0.2), size * 0.22, Color(accent.r, accent.g, accent.b, 0.55))


func _draw_home(wall: Color, roof: Color, trim: Color, accent: Color) -> void:
	# Thatched cottage: rounded walls, pitched roof, chimney and flower box.
	draw_rect(Rect2(-62, -18, 124, 92), wall, true)
	_outline(Rect2(-62, -18, 124, 92), UITheme.COLOR_WOOD_DARKEST, 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-76, -18), Vector2(76, -18), Vector2(0, -80)]), roof)
	draw_colored_polygon(PackedVector2Array([Vector2(-58, -20), Vector2(58, -20), Vector2(0, -64)]), roof.lightened(0.14))
	draw_rect(Rect2(38, -96, 18, 40), trim, true)
	_outline(Rect2(38, -96, 18, 40), UITheme.COLOR_WOOD_DARKEST, 2.0)
	_door(74.0)
	_window(Vector2(-38, 12), 26.0, accent)
	_window(Vector2(38, 12), 26.0, accent)
	# flower box under the left window
	draw_rect(Rect2(-56, 24, 36, 14), UITheme.COLOR_WOOD_MEDIUM, true)
	_outline(Rect2(-56, 24, 36, 14), UITheme.COLOR_WOOD_DARKEST, 2.0)
	for index: int in 4:
		draw_circle(Vector2(-50 + index * 9, 21), 4.0, [Color(0.96, 0.5, 0.56), Color(0.99, 0.82, 0.32), Color(0.86, 0.6, 0.94), Color(0.96, 0.5, 0.56)][index])


func _draw_road_gate(wall: Color, roof: Color, trim: Color, accent: Color) -> void:
	# The wooden obstacle from the reference: two posts and a barrier beam.
	draw_rect(Rect2(-78, -86, 22, 168), roof, true)
	_outline(Rect2(-78, -86, 22, 168), UITheme.COLOR_WOOD_DARKEST, 3.0)
	draw_rect(Rect2(56, -86, 22, 168), roof, true)
	_outline(Rect2(56, -86, 22, 168), UITheme.COLOR_WOOD_DARKEST, 3.0)
	# cross-braces
	draw_line(Vector2(-72, -78), Vector2(70, -34), trim, 8.0)
	draw_line(Vector2(-72, -34), Vector2(70, -78), trim, 8.0)
	# the log itself
	draw_rect(Rect2(-62, -54, 124, 26), accent, true)
	_outline(Rect2(-62, -54, 124, 26), UITheme.COLOR_WOOD_DARKEST, 3.0)
	for knot: int in 4:
		draw_circle(Vector2(-40 + knot * 27, -41), 4.0, UITheme.COLOR_WOOD_DARK)
	# cleared marker
	if is_completed:
		draw_line(Vector2(-30, -14), Vector2(-8, 8), UITheme.COLOR_GOLD_STAR, 8.0)
		draw_line(Vector2(-8, 8), Vector2(34, -40), UITheme.COLOR_GOLD_STAR, 8.0)


func _draw_church(wall: Color, roof: Color, trim: Color, accent: Color) -> void:
	draw_rect(Rect2(-72, -14, 144, 88), wall, true)
	_outline(Rect2(-72, -14, 144, 88), UITheme.COLOR_WOOD_DARKEST, 3.0)
	# roof
	draw_colored_polygon(PackedVector2Array([Vector2(-84, -14), Vector2(84, -14), Vector2(0, -62)]), roof)
	# steeple
	draw_rect(Rect2(-18, -122, 36, 110), wall, true)
	_outline(Rect2(-18, -122, 36, 110), UITheme.COLOR_WOOD_DARKEST, 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-28, -122), Vector2(28, -122), Vector2(0, -166)]), roof)
	# cross
	draw_line(Vector2(0, -166), Vector2(0, -194), accent, 5.0)
	draw_line(Vector2(-11, -184), Vector2(11, -184), accent, 5.0)
	_window(Vector2(0, -96), 20.0, accent)
	_window(Vector2(-44, 18), 26.0, accent)
	_window(Vector2(44, 18), 26.0, accent)
	_door(74.0, 40.0, 58.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-22, 74), Vector2(22, 74), Vector2(0, 44)]), trim)


func _draw_gymnasium(wall: Color, roof: Color, trim: Color, accent: Color) -> void:
	# Domed sports hall with a colonnade.
	draw_rect(Rect2(-88, -18, 176, 92), wall, true)
	_outline(Rect2(-88, -18, 176, 92), UITheme.COLOR_WOOD_DARKEST, 3.0)
	for step: int in 8:
		draw_arc(Vector2(-80 + step * 23.0, -18), 24.0, PI, TAU, 18, roof, 9.0)
	draw_line(Vector2(-92, -18), Vector2(92, -18), UITheme.COLOR_WOOD_DARKEST, 4.0)
	for post: int in 4:
		draw_rect(Rect2(-76 + post * 46, 6, 16, 68), trim, true)
		_outline(Rect2(-76 + post * 46, 6, 16, 68), UITheme.COLOR_WOOD_DARKEST, 2.0)
	_door(74.0, 44.0, 58.0)
	# banner
	draw_rect(Rect2(66, -66, 26, 40), accent, true)
	_outline(Rect2(66, -66, 26, 40), UITheme.COLOR_WOOD_DARKEST, 2.0)


func _draw_store(wall: Color, roof: Color, trim: Color, accent: Color) -> void:
	draw_rect(Rect2(-74, -18, 148, 92), wall, true)
	_outline(Rect2(-74, -18, 148, 92), UITheme.COLOR_WOOD_DARKEST, 3.0)
	# striped awning with a scalloped edge
	for stripe: int in 9:
		var x: float = -80 + stripe * 18.0
		draw_rect(Rect2(x, -52, 18, 30), roof if stripe % 2 == 0 else accent, true)
		draw_circle(Vector2(x + 9, -22), 9.0, roof if stripe % 2 == 0 else accent)
	draw_line(Vector2(-80, -52), Vector2(82, -52), UITheme.COLOR_WOOD_DARKEST, 3.0)
	# shop window with goods
	draw_rect(Rect2(-64, -6, 128, 40), Color(0.58, 0.83, 0.92), true)
	_outline(Rect2(-64, -6, 128, 40), UITheme.COLOR_WOOD_DARKEST, 3.0)
	for jar: int in 5:
		draw_rect(Rect2(-56 + jar * 25, 8, 14, 22), [accent, Color(0.5, 0.75, 0.45), Color(0.9, 0.5, 0.45)][jar % 3], true)
	_door(74.0, 32.0, 50.0)
	# crates
	draw_rect(Rect2(76, 54, 26, 20), UITheme.COLOR_WOOD_MEDIUM, true)
	_outline(Rect2(76, 54, 26, 20), UITheme.COLOR_WOOD_DARKEST, 2.0)


func _draw_farm(wall: Color, roof: Color, trim: Color, accent: Color) -> void:
	# Barn with silo and crop rows.
	draw_rect(Rect2(-86, -14, 128, 88), wall, true)
	_outline(Rect2(-86, -14, 128, 88), UITheme.COLOR_WOOD_DARKEST, 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-98, -14), Vector2(56, -14), Vector2(-21, -70)]), roof)
	# silo
	draw_rect(Rect2(46, -104, 40, 102), wall, true)
	_outline(Rect2(46, -104, 40, 102), UITheme.COLOR_WOOD_DARKEST, 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(40, -104), Vector2(92, -104), Vector2(66, -136)]), trim)
	# crop rows
	for row: int in 4:
		for stalk: int in 6:
			var bx: float = -80 + stalk * 15.0
			var by: float = 80 + row * 9.0
			draw_line(Vector2(bx, by), Vector2(bx, by - 12.0), accent, 3.0)
			draw_circle(Vector2(bx, by - 14.0), 3.4, accent.lightened(0.25))
	_door(-14.0 + 88.0, 40.0, 56.0)
	draw_line(Vector2(-20, 74), Vector2(20, 74), UITheme.COLOR_WOOD_DARKEST, 3.0)


func _draw_spring(wall: Color, roof: Color, trim: Color, accent: Color) -> void:
	# Bamboo shelter over a clear pool.
	draw_rect(Rect2(-70, -74, 14, 86), trim, true)
	draw_rect(Rect2(56, -74, 14, 86), trim, true)
	draw_colored_polygon(PackedVector2Array([Vector2(-92, -74), Vector2(92, -74), Vector2(0, -114)]), roof)
	draw_line(Vector2(-92, -74), Vector2(92, -74), UITheme.COLOR_WOOD_DARKEST, 3.0)
	# pool
	draw_circle(Vector2(0, 40), 66.0, Color(0.74, 0.92, 0.96))
	draw_circle(Vector2(0, 40), 56.0, accent)
	draw_arc(Vector2(0, 40), 66.0, 0.0, TAU, 36, UITheme.COLOR_WOOD_DARKEST, 4.0)
	# ripples
	draw_arc(Vector2(0, 40), 38.0, 0.0, TAU, 28, Color(1, 1, 1, 0.45), 3.0)
	draw_arc(Vector2(0, 40), 22.0, 0.0, TAU, 20, Color(1, 1, 1, 0.35), 2.5)
	# rocks
	draw_circle(Vector2(-86, 54), 20.0, Color(0.58, 0.58, 0.60))
	draw_circle(Vector2(84, 58), 16.0, Color(0.58, 0.58, 0.60))
	# reeds
	for reed: int in 3:
		draw_line(Vector2(-96 + reed * 8, 74), Vector2(-100 + reed * 8, 34), Color(0.4, 0.62, 0.3), 3.0)


func _draw_school(wall: Color, roof: Color, trim: Color, accent: Color) -> void:
	# Two-storey school with a bell and a flagpole.
	draw_rect(Rect2(-84, -30, 168, 104), wall, true)
	_outline(Rect2(-84, -30, 168, 104), UITheme.COLOR_WOOD_DARKEST, 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-96, -30), Vector2(96, -30), Vector2(0, -76)]), roof)
	# upper windows
	for index: int in 4:
		_window(Vector2(-57 + index * 38, -2), 24.0, accent)
	# lower windows
	for index: int in 3:
		_window(Vector2(-38 + index * 38, 44), 22.0, accent)
	_door(74.0, 42.0, 56.0)
	# bell tower
	draw_rect(Rect2(62, -122, 30, 96), wall, true)
	_outline(Rect2(62, -122, 30, 96), UITheme.COLOR_WOOD_DARKEST, 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(56, -122), Vector2(98, -122), Vector2(77, -150)]), roof)
	draw_arc(Vector2(77, -100), 9.0, 0.0, PI, 14, accent, 5.0)
	# flagpole
	draw_line(Vector2(-100, 74), Vector2(-100, -10), UITheme.COLOR_WOOD_DARKEST, 4.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-100, -10), Vector2(-74, -2), Vector2(-100, 8)]), accent)


# --- sign + badge -------------------------------------------------------------

func _draw_sign(accent: Color) -> void:
	var sign_width: float = maxf(168.0, float(display_name.length()) * 14.0)
	var sign_rect: Rect2 = Rect2(-sign_width * 0.5, -214.0, sign_width, 50.0)

	# posts behind the board
	draw_rect(Rect2(-sign_width * 0.32, sign_rect.end.y, 10.0, 34.0), UITheme.COLOR_WOOD_DARK, true)
	draw_rect(Rect2(sign_width * 0.32 - 10.0, sign_rect.end.y, 10.0, 34.0), UITheme.COLOR_WOOD_DARK, true)

	# board
	var board: Color = accent if is_unlocked else Color(0.50, 0.49, 0.52)
	draw_rect(Rect2(sign_rect.position + Vector2(3, 4), sign_rect.size), Color(0, 0, 0, 0.25), true)
	draw_rect(sign_rect, board, true)
	_outline(sign_rect, UITheme.COLOR_WOOD_DARKEST, 4.0)
	draw_line(sign_rect.position + Vector2(6, 6), sign_rect.position + Vector2(sign_width - 6, 6), Color(1, 1, 1, 0.25), 2.0)

	var face: Color = UITheme.COLOR_WOOD_DARKEST if is_unlocked else Color(0.30, 0.30, 0.34)
	var font: Font = UIKit.font_title_face()
	var size: int = 24
	var text: String = display_name.to_upper()
	while font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > sign_width - 46.0 and size > 13:
		size -= 1
	draw_string(font, sign_rect.position + Vector2(10.0, float(size) + 12.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, face)

	_draw_badge(Vector2(sign_rect.end.x - 22.0, sign_rect.position.y + 25.0))


## Locked shows a padlock, completed shows a gold tick, otherwise the day number. The
## badge is the at-a-glance answer to "where am I in the journey".
func _draw_badge(badge: Vector2) -> void:
	draw_circle(badge + Vector2(2, 3), 23.0, Color(0, 0, 0, 0.25))
	draw_circle(badge, 22.0, UITheme.COLOR_WOOD_DARKEST)

	if not is_unlocked:
		draw_rect(Rect2(badge.x - 10.0, badge.y - 3.0, 20.0, 15.0), Color(0.90, 0.88, 0.82), true)
		draw_arc(badge + Vector2(0, -3), 8.0, PI, TAU, 14, Color(0.90, 0.88, 0.82), 4.0)
		return

	if is_completed:
		draw_line(badge + Vector2(-9, 1), badge + Vector2(-2, 8), UITheme.COLOR_GOLD_STAR, 5.0)
		draw_line(badge + Vector2(-2, 8), badge + Vector2(10, -8), UITheme.COLOR_GOLD_STAR, 5.0)
		return

	var font: Font = UIKit.font_title_face()
	draw_string(font, badge + Vector2(-8, 8), str(day_index), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UITheme.COLOR_TEXT_LIGHT)

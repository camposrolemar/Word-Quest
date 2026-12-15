class_name LibuacanAnswerPicture
extends Control
## Flat storybook illustrations for the Libuacan PLAY comprehension answer cards
## (items 16-19): purse, ball, dry spring, closed cottages, keeping/returning/
## hiding the purse, and caretaker/shopkeeper/farmer figures. Drawn centre- and
## unit-relative like FarmCluePicture so one kind implementation serves every
## card size. Presentation only: no input, no state beyond `kind`.

var kind: String = "":
	set(value):
		kind = value
		queue_redraw()

const EDGE: Color = Color(0.35, 0.20, 0.08)
const INK: Color = Color(0.227, 0.137, 0.078)
const SKIN: Color = Color(0.95, 0.75, 0.53)
const PINK: Color = Color(0.94, 0.45, 0.62)
const PALE: Color = Color(0.98, 0.68, 0.78)
const GOLD: Color = Color(0.95, 0.75, 0.25)
const DROP_BLUE: Color = Color(0.55, 0.85, 0.95)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 8.0 or h < 8.0:
		return
	var u: float = minf(w, h) * 0.42
	var c: Vector2 = Vector2(w * 0.5, h * 0.52)
	_shadow(c + Vector2(0.0, u * 1.02), u * 0.85, u * 0.20)
	match kind:
		"purse":
			_purse(c, u, 0.0)
		"purse_lost":
			draw_set_transform(c, -0.18, Vector2.ONE)
			_purse(Vector2.ZERO, u, 0.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			_ellipse(c + Vector2(u * 0.55, u * 0.95), u * 0.30, u * 0.10, Color(0.82, 0.74, 0.54))
			var leaf: PackedVector2Array = PackedVector2Array([
				c + Vector2(u * 0.48, u * 0.92), c + Vector2(u * 0.72, u * 0.80),
				c + Vector2(u * 0.78, u * 0.95)])
			draw_colored_polygon(leaf, Color(0.45, 0.62, 0.30))
		"ball":
			_ball(c, u)
		"spring_dry":
			_spring_dry(c, u)
		"cottages_closed":
			_cottage(c + Vector2(-u * 0.45, u * 0.10), u * 0.72, true)
			_cottage(c + Vector2(u * 0.48, u * 0.28), u * 0.55, true)
		"keeping":
			_purse(c, u * 0.82, 0.0)
			var sleeve: Color = Color(0.87, 0.42, 0.30)
			draw_arc(c + Vector2(-u * 0.95, u * 0.05), u * 0.45, -0.7, 0.9, 12, sleeve, u * 0.16, true)
			draw_arc(c + Vector2(u * 0.95, u * 0.05), u * 0.45, PI - 0.9, PI + 0.7, 12, sleeve, u * 0.16, true)
			draw_circle(c + Vector2(-u * 0.62, u * 0.18), u * 0.11, SKIN)
			draw_circle(c + Vector2(u * 0.62, u * 0.18), u * 0.11, SKIN)
		"returning":
			_purse(c + Vector2(-u * 0.45, 0.0), u * 0.72, 0.0)
			var arrow: PackedVector2Array = PackedVector2Array([
				c + Vector2(-u * 0.05, -u * 0.10), c + Vector2(u * 0.62, -u * 0.10),
				c + Vector2(u * 0.62, -u * 0.34), c + Vector2(u * 1.05, u * 0.02),
				c + Vector2(u * 0.62, u * 0.38), c + Vector2(u * 0.62, u * 0.14),
				c + Vector2(-u * 0.05, u * 0.14)])
			draw_colored_polygon(arrow, Color(0.30, 0.68, 0.36))
			_heart(c + Vector2(u * 0.78, -u * 0.62), u * 0.30)
		"hiding":
			draw_set_transform(c, -0.12, Vector2.ONE)
			_purse(Vector2(0.0, -u * 0.18), u * 0.85, 0.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			_crate(c + Vector2(0.0, u * 0.62), u * 1.15, u * 0.62)
		"caretaker":
			_person(c, u, Color(0.16, 0.55, 0.52), Color(0.45, 0.29, 0.14), "cap", "key")
		"shopkeeper":
			_person(c + Vector2(-u * 0.25, 0.0), u, Color(0.85, 0.50, 0.28), Color(0.45, 0.29, 0.14), "hair", "shop")
		"farmer":
			_person(c, u, Color(0.30, 0.62, 0.30), Color(0.24, 0.44, 0.72), "straw", "hoe")
		# --- Session 8 school final-challenge additions (additive; the kinds above are
		# --- untouched). Each one is a distinct, literal picture of its answer.
		"throwing":
			_throwing(c, u)
		"book":
			_book(c, u)
		"lola":
			_person(c, u, Color(0.80, 0.58, 0.72), Color(0.42, 0.32, 0.22), "bun", "cane")
		"girl":
			_person(c, u, Color(0.95, 0.62, 0.45), Color(0.24, 0.44, 0.72), "hair", "")
		"school":
			_schoolhouse(c, u)
		"market":
			_market(c, u)
		"farm":
			_farm(c, u)
		"clock":
			_clock(c, u)
		"sharing_story":
			_sharing_story(c, u)
		_:
			_purse(c, u, 0.0)


func _shadow(center: Vector2, rx: float, ry: float) -> void:
	_ellipse(center, rx, ry, Color(0.12, 0.07, 0.03, 0.18))


func _ellipse(center: Vector2, rx: float, ry: float, colour: Color) -> void:
	if rx <= 0.0:
		return
	draw_set_transform(center, 0.0, Vector2(1.0, ry / rx))
	draw_circle(Vector2.ZERO, rx, colour)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The story purse in flat form: pink rounded body, pale flap, arched handle,
## gold clasp, three wet drops. `tilt` is reserved for callers that pre-rotate.
func _purse(c: Vector2, u: float, tilt: float) -> void:
	var body: StyleBoxFlat = _rbox(PINK, EDGE, u * 0.16)
	draw_style_box(body, Rect2(c + Vector2(-u * 0.48, -u * 0.05), Vector2(u * 0.96, u * 0.78)))
	var flap: StyleBoxFlat = _rbox(PALE, EDGE, u * 0.12)
	draw_style_box(flap, Rect2(c + Vector2(-u * 0.50, -u * 0.40), Vector2(u * 1.00, u * 0.34)))
	draw_arc(c + Vector2(0.0, -u * 0.40), u * 0.30, PI, TAU, 18, PINK.darkened(0.14), u * 0.09, true)
	draw_circle(c + Vector2(0.0, u * 0.02), u * 0.09, GOLD)
	draw_circle(c + Vector2(0.0, u * 0.02), u * 0.045, EDGE)
	for drop_pos: Vector2 in [Vector2(-0.28, 0.20), Vector2(0.22, 0.30), Vector2(0.36, 0.06)]:
		draw_circle(c + drop_pos * u, u * 0.055, DROP_BLUE)


func _ball(c: Vector2, u: float) -> void:
	var r: float = u * 0.62
	draw_circle(c, r, Color(0.92, 0.38, 0.22))
	var cream: Color = Color(0.98, 0.95, 0.88)
	var navy: Color = Color(0.24, 0.44, 0.72)
	draw_colored_polygon(PackedVector2Array([
		c, c + Vector2(cos(-1.2) * r, sin(-1.2) * r), c + Vector2(cos(0.3) * r, sin(0.3) * r)]), cream)
	draw_colored_polygon(PackedVector2Array([
		c, c + Vector2(cos(1.7) * r, sin(1.7) * r), c + Vector2(cos(3.1) * r, sin(3.1) * r)]), navy)
	draw_arc(c, r, 0.0, TAU, 32, EDGE, maxf(2.0, u * 0.06), true)
	draw_circle(c + Vector2(-u * 0.18, -u * 0.22), u * 0.09, Color(1, 1, 1, 0.85))


func _spring_dry(c: Vector2, u: float) -> void:
	_ellipse(c + Vector2(0.0, u * 0.35), u * 0.85, u * 0.34, Color(0.82, 0.74, 0.54))
	_ellipse(c + Vector2(0.0, u * 0.35), u * 0.64, u * 0.24, Color(0.72, 0.64, 0.50))
	var crack: Color = Color(0.45, 0.32, 0.18)
	draw_polyline(PackedVector2Array([
		c + Vector2(-u * 0.45, u * 0.28), c + Vector2(-u * 0.20, u * 0.38),
		c + Vector2(-u * 0.05, u * 0.30), c + Vector2(u * 0.15, u * 0.40)]), crack, maxf(2.0, u * 0.05), true)
	draw_polyline(PackedVector2Array([
		c + Vector2(u * 0.05, u * 0.30), c + Vector2(u * 0.25, u * 0.22),
		c + Vector2(u * 0.42, u * 0.32)]), crack, maxf(2.0, u * 0.05), true)
	for rock_pos: Vector2 in [Vector2(-0.70, 0.22), Vector2(-0.30, 0.58), Vector2(0.45, 0.55), Vector2(0.72, 0.20)]:
		draw_circle(c + rock_pos * u, u * 0.09, Color(0.55, 0.55, 0.52))
	var stem: PackedVector2Array = PackedVector2Array([
		c + Vector2(u * 0.62, u * 0.55), c + Vector2(u * 0.68, u * 0.10), c + Vector2(u * 0.60, -u * 0.18)])
	draw_polyline(stem, Color(0.45, 0.55, 0.25), maxf(2.0, u * 0.05), true)
	var leaf: PackedVector2Array = PackedVector2Array([
		c + Vector2(u * 0.60, -u * 0.18), c + Vector2(u * 0.42, -u * 0.34), c + Vector2(u * 0.52, -u * 0.05)])
	draw_colored_polygon(leaf, Color(0.55, 0.60, 0.28))


func _cottage(c: Vector2, u: float, closed: bool) -> void:
	var base: float = u * 0.55
	var walls: StyleBoxFlat = _rbox(Color(0.92, 0.80, 0.58), EDGE, u * 0.08)
	draw_style_box(walls, Rect2(c + Vector2(-u * 0.55, -base * 0.2), Vector2(u * 1.10, u * 0.95)))
	var roof: PackedVector2Array = PackedVector2Array([
		c + Vector2(-u * 0.68, -base * 0.2), c + Vector2(0.0, -base * 0.2 - u * 0.42),
		c + Vector2(u * 0.68, -base * 0.2), c + Vector2(u * 0.52, -base * 0.2 + u * 0.06),
		c + Vector2(-u * 0.52, -base * 0.2 + u * 0.06)])
	draw_colored_polygon(roof, Color(0.55, 0.38, 0.20))
	var door: StyleBoxFlat = _rbox(Color(0.45, 0.29, 0.14), EDGE, u * 0.05)
	draw_style_box(door, Rect2(c + Vector2(-u * 0.16, u * 0.18), Vector2(u * 0.32, u * 0.57)))
	if closed:
		var brace: Color = Color(0.98, 0.95, 0.88)
		var d0: Vector2 = c + Vector2(-u * 0.16, u * 0.18)
		var d1: Vector2 = c + Vector2(u * 0.16, u * 0.75)
		draw_line(d0, d1, brace, maxf(2.0, u * 0.05), true)
		draw_line(Vector2(d1.x, d0.y), Vector2(d0.x, d1.y), brace, maxf(2.0, u * 0.05), true)
		var shut: StyleBoxFlat = _rbox(Color(0.55, 0.38, 0.20), EDGE, u * 0.04)
		draw_style_box(shut, Rect2(c + Vector2(-u * 0.48, -u * 0.05), Vector2(u * 0.24, u * 0.30)))
		draw_line(c + Vector2(-u * 0.36, -u * 0.05), c + Vector2(-u * 0.36, u * 0.25), EDGE, maxf(1.5, u * 0.04), true)


func _crate(c: Vector2, wdt: float, hgt: float) -> void:
	var wood: Color = Color(0.76, 0.51, 0.24)
	var dark: Color = Color(0.58, 0.38, 0.18)
	var box: StyleBoxFlat = _rbox(wood, EDGE, wdt * 0.08)
	draw_style_box(box, Rect2(c + Vector2(-wdt * 0.5, -hgt * 0.5), Vector2(wdt, hgt)))
	draw_line(c + Vector2(-wdt * 0.5, -hgt * 0.12), c + Vector2(wdt * 0.5, -hgt * 0.12), dark, maxf(2.0, wdt * 0.05), true)
	draw_line(c + Vector2(-wdt * 0.5, hgt * 0.22), c + Vector2(wdt * 0.5, hgt * 0.22), dark, maxf(2.0, wdt * 0.05), true)
	var rim: StyleBoxFlat = _rbox(dark, EDGE, wdt * 0.06)
	draw_style_box(rim, Rect2(c + Vector2(-wdt * 0.54, -hgt * 0.62), Vector2(wdt * 1.08, hgt * 0.16)))


func _heart(c: Vector2, u: float) -> void:
	var col: Color = Color(0.92, 0.30, 0.42)
	draw_circle(c + Vector2(-u * 0.42, -u * 0.25), u * 0.42, col)
	draw_circle(c + Vector2(u * 0.42, -u * 0.25), u * 0.42, col)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-u * 0.78, -u * 0.05), c + Vector2(u * 0.78, -u * 0.05),
		c + Vector2(0.0, u * 0.95)]), col)


## One dignified storybook figure for every role; identity comes from the hat
## and one prop only (cap+key / hair+apron+shop / straw hat+hoe). Same skin tone
## for all roles -- no caricature.
func _person(c: Vector2, u: float, shirt: Color, legwear: Color, hat_kind: String, prop_kind: String) -> void:
	var lw: float = maxf(2.5, u * 0.16)
	draw_line(c + Vector2(-u * 0.22, u * 0.55), c + Vector2(-u * 0.30, u * 1.05), INK, lw, true)
	draw_line(c + Vector2(u * 0.22, u * 0.55), c + Vector2(u * 0.30, u * 1.05), INK, lw, true)
	var torso: StyleBoxFlat = _rbox(shirt, EDGE, u * 0.10)
	draw_style_box(torso, Rect2(c + Vector2(-u * 0.38, -u * 0.05), Vector2(u * 0.76, u * 0.62)))
	var lower: StyleBoxFlat = _rbox(legwear, EDGE, u * 0.08)
	draw_style_box(lower, Rect2(c + Vector2(-u * 0.28, u * 0.36), Vector2(u * 0.56, u * 0.34)))
	var aw: float = maxf(2.0, u * 0.12)
	draw_line(c + Vector2(-u * 0.36, u * 0.12), c + Vector2(-u * 0.62, u * 0.52), INK, aw, true)
	draw_line(c + Vector2(u * 0.36, u * 0.12), c + Vector2(u * 0.62, u * 0.52), INK, aw, true)
	draw_circle(c + Vector2(0.0, -u * 0.38), u * 0.32, SKIN)
	draw_arc(c + Vector2(0.0, -u * 0.38), u * 0.32, 0.15, PI - 0.15, 16, EDGE, maxf(1.5, u * 0.05), true)
	draw_circle(c + Vector2(-u * 0.11, -u * 0.42), u * 0.035, INK)
	draw_circle(c + Vector2(u * 0.11, -u * 0.42), u * 0.035, INK)
	draw_arc(c + Vector2(0.0, -u * 0.32), u * 0.10, 0.25, PI - 0.25, 8, INK, maxf(1.5, u * 0.03), true)
	match hat_kind:
		"cap":
			var teal: Color = Color(0.16, 0.55, 0.52)
			_ellipse(c + Vector2(0.0, -u * 0.66), u * 0.34, u * 0.10, teal.darkened(0.15))
			draw_circle(c + Vector2(0.0, -u * 0.68), u * 0.28, teal.darkened(0.15))
			_ellipse(c + Vector2(u * 0.10, -u * 0.58), u * 0.20, u * 0.06, teal.darkened(0.30))
		"straw":
			_ellipse(c + Vector2(0.0, -u * 0.62), u * 0.52, u * 0.10, GOLD)
			_ellipse(c + Vector2(0.0, -u * 0.70), u * 0.30, u * 0.16, GOLD.darkened(0.08))
		"hair":
			draw_arc(c + Vector2(0.0, -u * 0.40), u * 0.32, PI, TAU, 16, Color(0.42, 0.27, 0.12), u * 0.10, true)
			var apron: StyleBoxFlat = _rbox(Color(0.97, 0.92, 0.82), EDGE, u * 0.08)
			draw_style_box(apron, Rect2(c + Vector2(-u * 0.30, u * 0.05), Vector2(u * 0.60, u * 0.55)))
		"bun":
			draw_circle(c + Vector2(0.0, -u * 0.72), u * 0.16, Color(0.74, 0.74, 0.76))
			draw_arc(c + Vector2(0.0, -u * 0.38), u * 0.32, PI, TAU, 16,
				Color(0.74, 0.74, 0.76), u * 0.10, true)
	match prop_kind:
		"key":
			var hand: Vector2 = c + Vector2(u * 0.66, u * 0.58)
			draw_arc(hand, u * 0.11, 0.0, TAU, 16, GOLD, maxf(2.0, u * 0.045), true)
			draw_line(hand + Vector2(0.0, u * 0.10), hand + Vector2(0.0, u * 0.30), GOLD, maxf(2.0, u * 0.045), true)
			draw_line(hand + Vector2(0.0, u * 0.24), hand + Vector2(u * 0.08, u * 0.24), GOLD, maxf(2.0, u * 0.04), true)
			draw_line(hand + Vector2(0.0, u * 0.31), hand + Vector2(u * 0.08, u * 0.31), GOLD, maxf(2.0, u * 0.04), true)
		"hoe":
			var hand: Vector2 = c + Vector2(u * 0.62, u * 0.52)
			var tip: Vector2 = c + Vector2(u * 1.05, u * 1.02)
			draw_line(hand + Vector2(-u * 0.25, -u * 0.45), tip, Color(0.55, 0.38, 0.20), maxf(2.5, u * 0.07), true)
			var blade: PackedVector2Array = PackedVector2Array([
				tip, tip + Vector2(u * 0.22, u * 0.02), tip + Vector2(u * 0.18, u * 0.20), tip + Vector2(-u * 0.04, u * 0.16)])
			draw_colored_polygon(blade, Color(0.62, 0.62, 0.65))
		"shop":
			var shop_c: Vector2 = c + Vector2(u * 0.95, u * 0.72)
			var counter: StyleBoxFlat = _rbox(Color(0.55, 0.38, 0.20), EDGE, u * 0.06)
			draw_style_box(counter, Rect2(shop_c + Vector2(-u * 0.32, -u * 0.10), Vector2(u * 0.64, u * 0.36)))
			for stripe: int in 4:
				var sx: float = -0.32 + float(stripe) * 0.16
				var awning: PackedVector2Array = PackedVector2Array([
					shop_c + Vector2((sx) * u, -u * 0.42), shop_c + Vector2((sx + 0.16) * u, -u * 0.42),
					shop_c + Vector2((sx + 0.16) * u, -u * 0.14), shop_c + Vector2((sx) * u, -u * 0.14)])
				draw_colored_polygon(awning, Color(0.85, 0.50, 0.28) if stripe % 2 == 0 else Color(0.97, 0.92, 0.82))
		"cane":
			var cane_hand: Vector2 = c + Vector2(u * 0.62, u * 0.48)
			draw_line(cane_hand, cane_hand + Vector2(u * 0.12, u * 0.62),
				Color(0.45, 0.29, 0.14), maxf(2.0, u * 0.055), true)
			draw_arc(cane_hand + Vector2(u * 0.02, 0.0), u * 0.10, PI * 0.5, PI * 1.5, 12,
				Color(0.45, 0.29, 0.14), maxf(2.0, u * 0.055), true)


## Purse tossed away into a bin: the "threw the purse away" distractors.
func _throwing(c: Vector2, u: float) -> void:
	var bin_c: Vector2 = c + Vector2(u * 0.72, u * 0.48)
	draw_set_transform(c + Vector2(-u * 0.35, -u * 0.30), -0.35, Vector2.ONE)
	_purse(Vector2.ZERO, u * 0.58, 0.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for line_i: int in 3:
		var start: Vector2 = c + Vector2(
			-u * 0.02 + float(line_i) * u * 0.12, -u * 0.34 - float(line_i) * u * 0.10)
		draw_line(start, start + Vector2(u * 0.24, u * 0.10),
			Color(0.60, 0.58, 0.55), maxf(1.5, u * 0.045), true)
	var bin_box: StyleBoxFlat = _rbox(Color(0.55, 0.62, 0.66), EDGE, u * 0.08)
	draw_style_box(bin_box, Rect2(bin_c + Vector2(-u * 0.30, -u * 0.22), Vector2(u * 0.60, u * 0.70)))
	_ellipse(bin_c + Vector2(0.0, -u * 0.22), u * 0.34, u * 0.10, Color(0.42, 0.49, 0.53))
	for stripe: int in 3:
		var sx: float = bin_c.x - u * 0.18 + float(stripe) * u * 0.18
		draw_line(Vector2(sx, bin_c.y - u * 0.10), Vector2(sx, bin_c.y + u * 0.36),
			Color(0.40, 0.47, 0.51), maxf(1.5, u * 0.04), true)


func _book(c: Vector2, u: float) -> void:
	var cover: StyleBoxFlat = _rbox(Color(0.24, 0.52, 0.78), EDGE, u * 0.10)
	draw_style_box(cover, Rect2(c + Vector2(-u * 0.62, -u * 0.45), Vector2(u * 1.24, u * 0.90)))
	var page: StyleBoxFlat = _rbox(Color(0.99, 0.96, 0.86), EDGE, u * 0.06)
	draw_style_box(page, Rect2(c + Vector2(-u * 0.50, -u * 0.34), Vector2(u * 0.92, u * 0.68)))
	for line_i: int in 3:
		var y: float = -u * 0.14 + float(line_i) * u * 0.16
		draw_line(c + Vector2(-u * 0.36, y), c + Vector2(u * 0.26, y),
			Color(0.55, 0.48, 0.38), maxf(1.2, u * 0.035), true)
	draw_line(c + Vector2(-u * 0.10, -u * 0.45), c + Vector2(-u * 0.10, u * 0.45),
		EDGE, maxf(1.5, u * 0.05), true)


func _schoolhouse(c: Vector2, u: float) -> void:
	var wall: Color = Color(0.96, 0.88, 0.70)
	draw_rect(Rect2(c + Vector2(-u * 0.75, -u * 0.10), Vector2(u * 1.50, u * 0.95)), wall, true)
	draw_rect(Rect2(c + Vector2(-u * 0.75, -u * 0.10), Vector2(u * 1.50, u * 0.95)),
		EDGE, false, maxf(1.5, u * 0.05))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-u * 0.92, -u * 0.10), c + Vector2(0.0, -u * 0.62),
		c + Vector2(u * 0.92, -u * 0.10)]), Color(0.70, 0.35, 0.26))
	var door: StyleBoxFlat = _rbox(Color(0.45, 0.29, 0.14), EDGE, u * 0.05)
	draw_style_box(door, Rect2(c + Vector2(-u * 0.16, u * 0.28), Vector2(u * 0.32, u * 0.57)))
	for window_i: int in 2:
		var wx: float = -u * 0.58 + float(window_i) * u * 0.92
		var glass: StyleBoxFlat = _rbox(Color(0.62, 0.83, 0.95), EDGE, u * 0.04)
		draw_style_box(glass, Rect2(c + Vector2(wx, u * 0.12), Vector2(u * 0.26, u * 0.26)))
	draw_line(c + Vector2(-u * 0.55, -u * 0.55), c + Vector2(-u * 0.55, -u * 1.00),
		EDGE, maxf(1.5, u * 0.05), true)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-u * 0.55, -u * 1.00), c + Vector2(-u * 0.15, -u * 0.90),
		c + Vector2(-u * 0.55, -u * 0.80)]), Color(0.22, 0.52, 0.80))


func _market(c: Vector2, u: float) -> void:
	var counter: StyleBoxFlat = _rbox(Color(0.62, 0.42, 0.22), EDGE, u * 0.06)
	draw_style_box(counter, Rect2(c + Vector2(-u * 0.75, u * 0.25), Vector2(u * 1.50, u * 0.45)))
	for stripe: int in 5:
		var x: float = -0.75 + float(stripe) * 0.30
		var colour: Color = (Color(0.90, 0.35, 0.32) if stripe % 2 == 0
			else Color(0.99, 0.95, 0.86))
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(u * x, -u * 0.50), c + Vector2(u * (x + 0.30), -u * 0.50),
			c + Vector2(u * (x + 0.26), -u * 0.12), c + Vector2(u * (x + 0.06), -u * 0.12)]), colour)
	for post: int in 2:
		var px: float = -u * 0.70 + float(post) * u * 1.40
		draw_line(c + Vector2(px, -u * 0.12), c + Vector2(px, u * 0.30),
			EDGE, maxf(2.0, u * 0.06), true)
	var fruit_colours: Array[Color] = [
		Color(0.90, 0.35, 0.25), Color(0.95, 0.75, 0.20), Color(0.40, 0.70, 0.30)]
	for fruit: int in 3:
		draw_circle(c + Vector2((-0.40 + 0.40 * float(fruit)) * u, u * 0.14),
			u * 0.10, fruit_colours[fruit])


func _farm(c: Vector2, u: float) -> void:
	_ellipse(c + Vector2(0.0, u * 0.55), u * 1.00, u * 0.35, Color(0.55, 0.72, 0.35))
	for row_i: int in 3:
		var y: float = u * 0.36 + float(row_i) * u * 0.16
		draw_line(c + Vector2(-u * 0.80, y), c + Vector2(u * 0.80, y),
			Color(0.42, 0.58, 0.26), maxf(1.5, u * 0.05), true)
	for stalk: int in 4:
		var root: Vector2 = c + Vector2((-0.54 + float(stalk) * 0.36) * u, u * 0.40)
		var top: Vector2 = root + Vector2(u * 0.04, -u * 0.42)
		draw_line(root, top, Color(0.36, 0.58, 0.22), maxf(1.5, u * 0.045), true)
		for grain: int in 3:
			draw_circle(top + Vector2(-u * 0.05 + float(grain) * u * 0.06, u * 0.06 + float(grain) * u * 0.06),
				u * 0.045, GOLD.darkened(0.10))
	draw_circle(c + Vector2(u * 0.70, -u * 0.58), u * 0.18, GOLD)


func _clock(c: Vector2, u: float) -> void:
	draw_circle(c, u * 0.60, Color(0.99, 0.96, 0.88))
	draw_arc(c, u * 0.60, 0.0, TAU, 32, EDGE, maxf(2.0, u * 0.06), true)
	draw_circle(c, u * 0.05, EDGE)
	draw_line(c, c + Vector2(0.0, -u * 0.38), EDGE, maxf(2.0, u * 0.05), true)
	draw_line(c, c + Vector2(u * 0.26, u * 0.10), EDGE, maxf(2.0, u * 0.05), true)
	for bell: int in 2:
		var bx: float = -u * 0.42 + float(bell) * u * 0.84
		draw_circle(c + Vector2(bx, -u * 0.60), u * 0.10, GOLD.darkened(0.15))


## Jelian sharing her story: a schoolgirl holding an open book, with speech
## cues and the returned purse beside her. Used by the Session 8 story panel
## and the matching "shared her story" answer card.
func _sharing_story(c: Vector2, u: float) -> void:
	_person(c + Vector2(-u * 0.10, 0.0), u * 0.92,
		Color(0.95, 0.62, 0.45), Color(0.24, 0.44, 0.72), "hair", "")
	var page: StyleBoxFlat = _rbox(Color(0.99, 0.96, 0.86), EDGE, u * 0.05)
	draw_style_box(page, Rect2(c + Vector2(-u * 0.60, u * 0.20), Vector2(u * 0.50, u * 0.30)))
	draw_style_box(page, Rect2(c + Vector2(u * 0.10, u * 0.20), Vector2(u * 0.50, u * 0.30)))
	draw_line(c + Vector2(0.0, u * 0.20), c + Vector2(0.0, u * 0.50),
		EDGE, maxf(1.5, u * 0.04), true)
	for line_i: int in 2:
		var y: float = u * 0.28 + float(line_i) * u * 0.10
		draw_line(c + Vector2(-u * 0.50, y), c + Vector2(-u * 0.18, y),
			Color(0.55, 0.48, 0.38), maxf(1.0, u * 0.03), true)
		draw_line(c + Vector2(u * 0.18, y), c + Vector2(u * 0.50, y),
			Color(0.55, 0.48, 0.38), maxf(1.0, u * 0.03), true)
	for line_i: int in 3:
		var start: Vector2 = c + Vector2(u * 0.28 + float(line_i) * u * 0.10, -u * 0.72)
		draw_line(start, start + Vector2(u * 0.16, 0.0),
			Color(0.30, 0.55, 0.85), maxf(1.2, u * 0.035), true)
	_purse(c + Vector2(u * 0.72, u * 0.58), u * 0.34, 0.0)


func _rbox(fill: Color, edge: Color, radius: float) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(maxi(2, int(round(radius * 0.25))))
	box.set_corner_radius_all(int(round(radius)))
	box.anti_aliasing = true
	return box

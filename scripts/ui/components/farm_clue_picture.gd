class_name FarmCluePicture
extends Control
## Small hand-drawn farm vignette used as the picture clue on the FARM LEARN card.
##
## One farm scene (sky, hills, soil and crop rows) is shared by every item; `kind`
## adds the prop that matches the example sentence -- seeds, a watering can, a
## harvest basket, a tomato plant, a helping heart, a sprout or a farmer at work.
## The `"garden_helpers"` kind is the wide cooperation vignette for Farm SIMULATE:
## two children working among the crops, with a fence, a small barn and a crate.
## Drawn with _draw() only, so it needs no new imported art and stays GL
## Compatibility safe.
##
## In round two of LEARN the picture clues are deliberately put away; the screen
## simply does not add this control, so the word and sentence carry the item.

const SKY: Color = Color(0.74, 0.90, 0.99)
const SKY_DEEP: Color = Color(0.57, 0.82, 0.97)
const HILL: Color = Color(0.52, 0.76, 0.40)
const GRASS: Color = Color(0.40, 0.66, 0.29)
const SOIL: Color = Color(0.58, 0.40, 0.22)
const SOIL_DARK: Color = Color(0.45, 0.29, 0.14)
const LEAF: Color = Color(0.24, 0.60, 0.24)
const LEAF_LIGHT: Color = Color(0.47, 0.79, 0.37)
const INK: Color = Color(0.22, 0.13, 0.07)
const SKIN: Color = Color(0.95, 0.75, 0.53)
const HAT: Color = Color(0.93, 0.79, 0.42)
const SHIRT: Color = Color(0.87, 0.34, 0.36)
const OVERALL: Color = Color(0.24, 0.44, 0.72)
const BASKET: Color = Color(0.76, 0.51, 0.24)
const BASKET_DARK: Color = Color(0.50, 0.30, 0.11)
const TOMATO: Color = Color(0.90, 0.24, 0.20)
const CARROT: Color = Color(0.95, 0.55, 0.14)
const EGGPLANT: Color = Color(0.55, 0.29, 0.66)
const WATER: Color = Color(0.35, 0.68, 0.94)
const HEART: Color = Color(0.92, 0.30, 0.42)

var kind: String = "work":
	set(value):
		kind = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 4.0 or h <= 4.0:
		return
	var radius: int = maxi(6, int(minf(w, h) * 0.09))

	var sky: StyleBoxFlat = StyleBoxFlat.new()
	sky.bg_color = SKY
	sky.corner_radius_top_left = radius
	sky.corner_radius_top_right = radius
	draw_style_box(sky, Rect2(0.0, 0.0, w, h * 0.64))

	var soil: StyleBoxFlat = StyleBoxFlat.new()
	soil.bg_color = SOIL
	soil.corner_radius_bottom_left = radius
	soil.corner_radius_bottom_right = radius
	draw_style_box(soil, Rect2(0.0, h * 0.64, w, h * 0.36))

	# Sun and one soft cloud.
	draw_circle(Vector2(w * 0.84, h * 0.14), h * 0.075, Color(1.0, 0.93, 0.55))
	draw_circle(Vector2(w * 0.84, h * 0.14), h * 0.12, Color(1.0, 0.95, 0.68, 0.25))
	draw_circle(Vector2(w * 0.20, h * 0.12), h * 0.05, Color(1, 1, 1, 0.9))
	draw_circle(Vector2(w * 0.26, h * 0.13), h * 0.04, Color(1, 1, 1, 0.9))
	draw_circle(Vector2(w * 0.14, h * 0.14), h * 0.035, Color(1, 1, 1, 0.9))

	# Rolling hill line.
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, h * 0.64),
		Vector2(0.0, h * 0.50),
		Vector2(w * 0.22, h * 0.42),
		Vector2(w * 0.46, h * 0.50),
		Vector2(w * 0.70, h * 0.41),
		Vector2(w, h * 0.49),
		Vector2(w, h * 0.64),
	]), HILL)
	draw_rect(Rect2(0.0, h * 0.62, w, h * 0.04), GRASS, true)

	# Two crop rows in the soil, so every clue sits on the farm.
	for row: int in 2:
		var y: float = h * (0.78 + float(row) * 0.13)
		var count: int = 5 + row
		for index: int in count:
			var x: float = w * (float(index) + 0.6) / float(count)
			draw_circle(Vector2(x, y), h * 0.028, LEAF)
			draw_circle(Vector2(x - h * 0.022, y - h * 0.008), h * 0.020, LEAF_LIGHT)

	var centre: Vector2 = Vector2(w * 0.52, h * 0.54)
	var unit: float = minf(w, h) * 0.20
	match kind:
		"work", "working":
			_farmer(centre + Vector2(-unit * 0.25, unit * 0.20), unit)
			_hoe(centre + Vector2(unit * 0.85, unit * 0.35), unit)
		"seeds":
			_seed_pouch(centre, unit)
			for offset: Vector2 in [Vector2(-0.9, 0.45), Vector2(-0.55, 0.68), Vector2(0.05, 0.55)]:
				draw_circle(centre + offset * unit, unit * 0.10, Color(0.78, 0.59, 0.30))
		"help", "help_them", "farm_helpers":
			_heart(centre + Vector2(0.0, -unit * 0.15), unit * 0.85)
			_sprout(centre + Vector2(-unit * 0.75, unit * 0.55), unit * 0.65)
			_sprout(centre + Vector2(unit * 0.75, unit * 0.55), unit * 0.65)
			if kind == "farm_helpers":
				_farmer(centre + Vector2(-unit * 1.25, unit * 0.55), unit * 0.55)
				_farmer(centre + Vector2(unit * 1.25, unit * 0.55), unit * 0.55)
		"vegetables", "gather":
			_tomato_plant(centre + Vector2(-unit * 0.75, unit * 0.30), unit * 0.9)
			_carrot(centre + Vector2(unit * 0.10, unit * 0.42), unit * 0.7)
			_eggplant(centre + Vector2(unit * 0.85, unit * 0.20), unit * 0.7)
			if kind == "gather":
				_basket(centre + Vector2(0.0, unit * 0.55), unit * 0.8)
		"busy":
			_farmer(centre + Vector2(-unit * 0.55, unit * 0.20), unit * 0.95)
			_basket(centre + Vector2(unit * 0.75, unit * 0.60), unit * 0.75)
			_bee(centre + Vector2(unit * 0.30, -unit * 0.75), unit * 0.45)
		"water":
			_watering_can(centre + Vector2(-unit * 0.15, unit * 0.15), unit)
			_sprout(centre + Vector2(unit * 0.95, unit * 0.55), unit * 0.65)
		"carry", "carrying":
			_farmer(centre + Vector2(-unit * 0.30, unit * 0.15), unit * 0.9)
			_basket(centre + Vector2(unit * 0.80, unit * 0.05), unit * 0.8)
		"help_farmer":
			_heart(centre + Vector2(-unit * 0.35, -unit * 0.10), unit * 0.7)
			_farmer(centre + Vector2(unit * 0.55, unit * 0.25), unit * 0.9)
		"pick":
			_tomato_plant(centre + Vector2(0.0, unit * 0.25), unit * 1.1)
			draw_circle(centre + Vector2(-unit * 1.05, -unit * 0.35), unit * 0.12,
				Color(1.0, 0.90, 0.30))
		"ready":
			_basket(centre + Vector2(0.0, unit * 0.35), unit)
			_check(centre + Vector2(unit * 1.05, -unit * 0.55), unit * 0.55)
		"grow", "green":
			_sprout(centre + Vector2(-unit * 0.85, unit * 0.45), unit * 0.55)
			_sprout(centre + Vector2(0.0, unit * 0.20), unit * 0.80)
			_sprout(centre + Vector2(unit * 0.90, unit * 0.45), unit * 0.55)
		"garden_helpers":
			_garden_helpers(w, h)

	# Rounded frame on top, so the painted scene ends on the same contour the
	# rest of the card language uses.
	var frame: StyleBoxFlat = StyleBoxFlat.new()
	frame.bg_color = Color(0, 0, 0, 0)
	frame.set_border_width_all(2)
	frame.border_color = Color(0.36, 0.22, 0.09, 0.85)
	frame.set_corner_radius_all(radius)
	draw_style_box(frame, Rect2(0.0, 0.0, w, h))


# -----------------------------------------------------------------------------
# Props
# -----------------------------------------------------------------------------

func _farmer(centre: Vector2, unit: float, shirt: Color = SHIRT,
		overall: Color = OVERALL, hat: Color = HAT) -> void:
	# Legs and shoes.
	draw_line(centre + Vector2(-unit * 0.22, unit * 0.55), centre + Vector2(-unit * 0.30, unit * 1.05), INK, unit * 0.16, true)
	draw_line(centre + Vector2(unit * 0.22, unit * 0.55), centre + Vector2(unit * 0.30, unit * 1.05), INK, unit * 0.16, true)
	# Overalls and shirt.
	draw_rect(Rect2(centre + Vector2(-unit * 0.38, unit * 0.05), Vector2(unit * 0.76, unit * 0.62)), shirt)
	draw_rect(Rect2(centre + Vector2(-unit * 0.28, unit * 0.36), Vector2(unit * 0.56, unit * 0.34)), overall)
	# Arms.
	draw_line(centre + Vector2(-unit * 0.36, unit * 0.18), centre + Vector2(-unit * 0.62, unit * 0.52), INK, unit * 0.12, true)
	draw_line(centre + Vector2(unit * 0.36, unit * 0.18), centre + Vector2(unit * 0.60, unit * 0.48), INK, unit * 0.12, true)
	# Head.
	draw_circle(centre + Vector2(0.0, -unit * 0.30), unit * 0.32, SKIN)
	draw_circle(centre + Vector2(-unit * 0.10, -unit * 0.34), unit * 0.035, INK)
	draw_circle(centre + Vector2(unit * 0.10, -unit * 0.34), unit * 0.035, INK)
	draw_arc(centre + Vector2(0.0, -unit * 0.24), unit * 0.10, 0.25, PI - 0.25, 8, INK, unit * 0.030, true)
	# Straw hat: brim then crown.
	_ellipse(centre + Vector2(0.0, -unit * 0.56), unit * 0.52, unit * 0.10, hat)
	_ellipse(centre + Vector2(0.0, -unit * 0.64), unit * 0.30, unit * 0.16, hat.darkened(0.08))


## The wide cooperation vignette for Farm SIMULATE: two children working among the
## crops -- one tending with a hoe, one beside a harvest basket -- with a fence, a
## small barn and a vegetable crate. Drawn in w/h fractions (not the centre/unit
## cluster the small LEARN props use) so the pair stays readable in a wide panel.
func _garden_helpers(w: float, h: float) -> void:
	_small_barn(w, h)
	_garden_fence(w, h)
	var unit: float = h * 0.30
	var girl: Vector2 = Vector2(w * 0.30, h * 0.52)
	var boy: Vector2 = Vector2(w * 0.58, h * 0.52)
	_farmer(girl, unit)
	_farmer(boy, unit, Color(0.30, 0.62, 0.30), Color(0.55, 0.38, 0.18),
		Color(0.85, 0.65, 0.35))
	_hoe(boy + Vector2(unit * 0.80, unit * 0.30), unit * 0.9)
	_basket(Vector2(w * 0.44, h * 0.80), unit * 0.72)
	_crate(Vector2(w * 0.11, h * 0.80), unit * 0.85)
	_heart(Vector2(w * 0.44, h * 0.24), unit * 0.42)
	_sprout(Vector2(w * 0.84, h * 0.86), unit * 0.55)
	_sprout(Vector2(w * 0.70, h * 0.90), unit * 0.45)


func _garden_fence(w: float, h: float) -> void:
	var base_y: float = h * 0.66
	var post_h: float = h * 0.10
	var posts: int = 9
	for index: int in posts:
		var x: float = w * (0.04 + 0.92 * float(index) / float(maxi(posts - 1, 1)))
		var top: Vector2 = Vector2(x, base_y - post_h)
		var bottom: Vector2 = Vector2(x, base_y + h * 0.012)
		draw_line(top, bottom, BASKET_DARK, maxf(2.0, h * 0.008), true)
		draw_line(top + Vector2(1.0, 0.0), bottom - Vector2(1.0, 0.0),
			BASKET, maxf(1.5, h * 0.005), true)
	for rail: int in 2:
		var y: float = base_y - post_h * (0.72 - float(rail) * 0.38)
		draw_line(Vector2(0.0, y), Vector2(w, y - h * 0.004),
			BASKET_DARK, maxf(2.0, h * 0.007), true)
		draw_line(Vector2(0.0, y - 1.0), Vector2(w, y - h * 0.004 - 1.0),
			BASKET, maxf(1.5, h * 0.004), true)


func _small_barn(w: float, h: float) -> void:
	var left: float = w * 0.76
	var top: float = h * 0.20
	var bw: float = w * 0.19
	var bh: float = h * 0.26
	var barn_red: Color = Color(0.78, 0.30, 0.24)
	var roof: Color = Color(0.45, 0.26, 0.12)
	draw_colored_polygon(PackedVector2Array([
		Vector2(left - bw * 0.08, top),
		Vector2(left + bw * 0.5, top - bh * 0.34),
		Vector2(left + bw * 1.08, top),
	]), roof)
	draw_rect(Rect2(left, top, bw, bh), barn_red, true)
	draw_rect(Rect2(left + bw * 0.30, top + bh * 0.34, bw * 0.40, bh * 0.66),
		Color(0.97, 0.92, 0.82), true)
	draw_line(Vector2(left + bw * 0.30, top + bh * 0.34),
		Vector2(left + bw * 0.70, top + bh), BASKET_DARK, maxf(1.5, h * 0.006), true)
	draw_line(Vector2(left + bw * 0.70, top + bh * 0.34),
		Vector2(left + bw * 0.30, top + bh), BASKET_DARK, maxf(1.5, h * 0.006), true)
	draw_rect(Rect2(left + bw * 0.38, top + bh * 0.10, bw * 0.24, bh * 0.18),
		Color(0.97, 0.92, 0.82), true)


func _crate(centre: Vector2, unit: float) -> void:
	# Open vegetable crate: slatted box with the harvest peeking over the rim.
	draw_rect(Rect2(centre + Vector2(-unit * 0.55, -unit * 0.28), Vector2(unit * 1.10, unit * 0.62)), BASKET)
	for line: int in 2:
		var y: float = centre.y + unit * (0.02 + float(line) * 0.20)
		draw_line(Vector2(centre.x - unit * 0.55, y), Vector2(centre.x + unit * 0.55, y),
			BASKET_DARK, unit * 0.045, true)
	draw_rect(Rect2(centre + Vector2(-unit * 0.58, -unit * 0.36), Vector2(unit * 1.16, unit * 0.12)), BASKET_DARK)
	draw_circle(centre + Vector2(-unit * 0.32, -unit * 0.42), unit * 0.17, TOMATO)
	draw_circle(centre + Vector2(-unit * 0.05, -unit * 0.46), unit * 0.15, CARROT)
	draw_circle(centre + Vector2(unit * 0.24, -unit * 0.42), unit * 0.16, Color(0.47, 0.79, 0.37))
	draw_circle(centre + Vector2(unit * 0.44, -unit * 0.40), unit * 0.13, EGGPLANT)


func _basket(centre: Vector2, unit: float) -> void:
	# Handle.
	draw_arc(centre + Vector2(0.0, -unit * 0.15), unit * 0.48, PI, TAU, 18, BASKET_DARK, unit * 0.10, true)
	# Body: a woven trapezoid.
	draw_colored_polygon(PackedVector2Array([
		centre + Vector2(-unit * 0.55, -unit * 0.10),
		centre + Vector2(unit * 0.55, -unit * 0.10),
		centre + Vector2(unit * 0.40, unit * 0.52),
		centre + Vector2(-unit * 0.40, unit * 0.52),
	]), BASKET)
	for line: int in 3:
		var y: float = -unit * 0.10 + unit * 0.16 * float(line + 1)
		draw_line(centre + Vector2(-unit * 0.52, y), centre + Vector2(unit * 0.52, y),
			BASKET_DARK, unit * 0.035, true)
	# Harvest peeking over the rim.
	draw_circle(centre + Vector2(-unit * 0.24, -unit * 0.18), unit * 0.16, TOMATO)
	draw_circle(centre + Vector2(unit * 0.18, -unit * 0.20), unit * 0.15, CARROT)
	draw_circle(centre + Vector2(unit * 0.42, -unit * 0.12), unit * 0.12, EGGPLANT)


func _tomato_plant(centre: Vector2, unit: float) -> void:
	draw_line(centre + Vector2(0.0, unit * 0.75), centre + Vector2(0.0, -unit * 0.45), LEAF, unit * 0.10, true)
	for offset: Vector2 in [Vector2(-0.32, 0.20), Vector2(0.32, 0.05), Vector2(-0.30, -0.20), Vector2(0.30, -0.35)]:
		draw_circle(centre + offset * unit, unit * 0.20, LEAF_LIGHT)
	draw_circle(centre + Vector2(-unit * 0.28, unit * 0.38), unit * 0.18, TOMATO)
	draw_circle(centre + Vector2(unit * 0.30, unit * 0.22), unit * 0.16, TOMATO)
	draw_circle(centre + Vector2(0.0, -unit * 0.28), unit * 0.14, TOMATO)


func _carrot(centre: Vector2, unit: float) -> void:
	draw_colored_polygon(PackedVector2Array([
		centre + Vector2(-unit * 0.18, -unit * 0.10),
		centre + Vector2(unit * 0.18, -unit * 0.10),
		centre + Vector2(0.0, unit * 0.70),
	]), CARROT)
	for offset: Vector2 in [Vector2(-0.12, -0.30), Vector2(0.06, -0.34), Vector2(0.18, -0.26)]:
		draw_circle(centre + offset * unit, unit * 0.12, LEAF)


func _eggplant(centre: Vector2, unit: float) -> void:
	_ellipse(centre, unit * 0.30, unit * 0.48, EGGPLANT)
	draw_circle(centre + Vector2(unit * 0.10, -unit * 0.48), unit * 0.14, LEAF)


func _sprout(centre: Vector2, unit: float) -> void:
	draw_line(centre, centre + Vector2(0.0, -unit * 0.55), LEAF, unit * 0.10, true)
	draw_colored_polygon(PackedVector2Array([
		centre + Vector2(0.0, -unit * 0.55),
		centre + Vector2(-unit * 0.55, -unit * 0.85),
		centre + Vector2(-unit * 0.25, -unit * 0.35),
	]), LEAF_LIGHT)
	draw_colored_polygon(PackedVector2Array([
		centre + Vector2(0.0, -unit * 0.55),
		centre + Vector2(unit * 0.55, -unit * 0.80),
		centre + Vector2(unit * 0.22, -unit * 0.32),
	]), LEAF)


func _heart(centre: Vector2, unit: float) -> void:
	draw_circle(centre + Vector2(-unit * 0.22, -unit * 0.10), unit * 0.26, HEART)
	draw_circle(centre + Vector2(unit * 0.22, -unit * 0.10), unit * 0.26, HEART)
	draw_colored_polygon(PackedVector2Array([
		centre + Vector2(-unit * 0.47, unit * 0.00),
		centre + Vector2(unit * 0.47, unit * 0.00),
		centre + Vector2(0.0, unit * 0.52),
	]), HEART)


func _watering_can(centre: Vector2, unit: float) -> void:
	# Body.
	var body: StyleBoxFlat = StyleBoxFlat.new()
	body.bg_color = WATER
	body.set_corner_radius_all(int(maxi(3.0, unit * 0.18)))
	body.set_border_width_all(maxi(1.0, unit * 0.06))
	body.border_color = Color(0.15, 0.36, 0.58)
	draw_style_box(body, Rect2(centre + Vector2(-unit * 0.55, -unit * 0.18), Vector2(unit * 0.90, unit * 0.65)))
	# Spout.
	draw_line(centre + Vector2(unit * 0.32, unit * 0.10), centre + Vector2(unit * 0.95, -unit * 0.30),
		Color(0.15, 0.36, 0.58), unit * 0.14, true)
	draw_line(centre + Vector2(unit * 0.32, unit * 0.10), centre + Vector2(unit * 0.95, -unit * 0.30),
		WATER, unit * 0.08, true)
	# Handle.
	draw_arc(centre + Vector2(-unit * 0.10, -unit * 0.18), unit * 0.34, PI, TAU, 12,
		Color(0.15, 0.36, 0.58), unit * 0.10, true)
	# Falling drops.
	for offset: Vector2 in [Vector2(0.82, 0.05), Vector2(0.95, 0.22), Vector2(0.70, 0.28)]:
		draw_circle(centre + offset * unit, unit * 0.07, Color(0.42, 0.75, 0.98))


func _seed_pouch(centre: Vector2, unit: float) -> void:
	var pouch: StyleBoxFlat = StyleBoxFlat.new()
	pouch.bg_color = Color(0.86, 0.68, 0.38)
	pouch.set_corner_radius_all(int(maxi(4.0, unit * 0.22)))
	pouch.set_border_width_all(maxi(1.0, unit * 0.06))
	pouch.border_color = Color(0.47, 0.30, 0.11)
	draw_style_box(pouch, Rect2(centre + Vector2(-unit * 0.52, -unit * 0.42), Vector2(unit * 1.04, unit * 1.0)))
	# Tie and label.
	draw_line(centre + Vector2(-unit * 0.50, -unit * 0.28), centre + Vector2(unit * 0.50, -unit * 0.28),
		Color(0.47, 0.30, 0.11), unit * 0.09, true)
	draw_circle(centre + Vector2(0.0, unit * 0.08), unit * 0.20, Color(0.55, 0.78, 0.38))


func _hoe(centre: Vector2, unit: float) -> void:
	draw_line(centre + Vector2(-unit * 0.30, -unit * 0.85), centre + Vector2(unit * 0.20, unit * 0.55),
		Color(0.55, 0.36, 0.16), unit * 0.12, true)
	draw_colored_polygon(PackedVector2Array([
		centre + Vector2(unit * 0.10, unit * 0.48),
		centre + Vector2(unit * 0.55, unit * 0.42),
		centre + Vector2(unit * 0.58, unit * 0.75),
		centre + Vector2(unit * 0.18, unit * 0.75),
	]), Color(0.62, 0.66, 0.70))


func _bee(centre: Vector2, unit: float) -> void:
	draw_circle(centre, unit * 0.42, Color(1.0, 0.84, 0.26))
	draw_line(centre + Vector2(-unit * 0.18, -unit * 0.35), centre + Vector2(-unit * 0.18, unit * 0.35),
		INK, unit * 0.10, true)
	draw_line(centre + Vector2(unit * 0.16, -unit * 0.32), centre + Vector2(unit * 0.16, unit * 0.32),
		INK, unit * 0.10, true)
	draw_circle(centre + Vector2(-unit * 0.15, -unit * 0.38), unit * 0.20, Color(1, 1, 1, 0.85))
	draw_circle(centre + Vector2(unit * 0.20, -unit * 0.40), unit * 0.16, Color(1, 1, 1, 0.80))


func _check(centre: Vector2, unit: float) -> void:
	draw_circle(centre, unit * 0.55, Color(0.32, 0.70, 0.30))
	draw_polyline(PackedVector2Array([
		centre + Vector2(-unit * 0.28, unit * 0.02),
		centre + Vector2(-unit * 0.06, unit * 0.24),
		centre + Vector2(unit * 0.32, -unit * 0.24),
	]), Color(1, 1, 1), unit * 0.13, true)


## Exact ellipse helper: Godot 4's draw_circle only draws circles, so a horizontal
## squash transform gives the hat brim and eggplant their oval silhouette.
func _ellipse(centre: Vector2, rx: float, ry: float, colour: Color) -> void:
	draw_set_transform(centre, 0.0, Vector2(1.0, ry / maxf(rx, 0.001)))
	draw_circle(Vector2.ZERO, rx, colour)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 1.0))

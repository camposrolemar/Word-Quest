class_name CharacterAvatar
extends Control
## A readable placeholder character: a friendly storybook figure drawn in code.
##
## No character sprites exist in the repository yet, so rather than block gameplay on
## missing artwork this draws a clean, legible stand-in with a distinct silhouette,
## skin tone, hair style and shirt colour per character. Swapping in real art later
## means assigning `texture`; the draw path is then skipped entirely.

const BASE_SIZE: Vector2 = Vector2(120, 150)

var character_id: String = "ana"
var skin: Color = Color(0.86, 0.68, 0.52)
var hair: Color = Color(0.25, 0.16, 0.10)
var shirt: Color = Color(0.85, 0.35, 0.30)
var hair_style: String = "bob"


static func palette_for(character: String) -> Dictionary:
	match character:
		"bino":
			return {
				"skin": Color(0.78, 0.58, 0.42),
				"hair": Color(0.12, 0.10, 0.09),
				"shirt": Color(0.25, 0.50, 0.80),
				"hair_style": "short",
			}
		"carlo":
			return {
				"skin": Color(0.90, 0.74, 0.58),
				"hair": Color(0.18, 0.12, 0.08),
				"shirt": Color(0.30, 0.62, 0.35),
				"hair_style": "short",
			}
		"daisy":
			return {
				"skin": Color(0.94, 0.80, 0.66),
				"hair": Color(0.72, 0.45, 0.15),
				"shirt": Color(0.90, 0.60, 0.20),
				"hair_style": "ponytail",
			}
		_:
			return {
				"skin": Color(0.88, 0.70, 0.55),
				"hair": Color(0.28, 0.17, 0.11),
				"shirt": Color(0.86, 0.36, 0.42),
				"hair_style": "bob",
			}


func setup(character: String) -> void:
	character_id = character
	var palette: Dictionary = palette_for(character)
	skin = palette.get("skin", skin)
	hair = palette.get("hair", hair)
	shirt = palette.get("shirt", shirt)
	hair_style = str(palette.get("hair_style", "bob"))
	custom_minimum_size = BASE_SIZE
	queue_redraw()


func _ready() -> void:
	custom_minimum_size = BASE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func _draw() -> void:
	var box: Vector2 = size if size.length() > 1.0 else BASE_SIZE
	var unit: float = minf(box.x / BASE_SIZE.x, box.y / BASE_SIZE.y)
	var origin: Vector2 = (box - BASE_SIZE * unit) * 0.5
	var head_r: float = 26.0 * unit
	var head_center: Vector2 = origin + Vector2(60.0, 42.0) * unit
	var body_rect: Rect2 = Rect2(origin + Vector2(34.0, 70.0) * unit, Vector2(52.0, 66.0) * unit)

	# soft shadow so the figure sits on the scene instead of floating
	draw_circle(origin + Vector2(60.0, 140.0) * unit, 26.0 * unit, Color(0, 0, 0, 0.18))

	# body / shirt
	draw_rect(body_rect, shirt, true)
	draw_rect(body_rect, UITheme.COLOR_WOOD_DARK, false, 3.0 * unit)

	# arms
	var arm: Color = shirt.darkened(0.12)
	draw_rect(Rect2(body_rect.position - Vector2(10.0 * unit, 4.0 * unit), Vector2(10.0, 40.0) * unit), arm, true)
	draw_rect(Rect2(body_rect.position + Vector2(body_rect.size.x, 4.0 * unit), Vector2(10.0, 40.0) * unit), arm, true)

	# head
	draw_circle(head_center, head_r, skin)
	draw_arc(head_center, head_r, 0.0, TAU, 32, UITheme.COLOR_WOOD_DARK, 3.0 * unit, true)

	# hair
	match hair_style:
		"short":
			draw_arc(head_center, head_r + 2.0 * unit, PI, TAU, 24, hair, 12.0 * unit, true)
		"ponytail":
			draw_arc(head_center, head_r + 2.0 * unit, PI, TAU, 24, hair, 12.0 * unit, true)
			draw_circle(head_center + Vector2(head_r + 6.0 * unit, 6.0 * unit), 11.0 * unit, hair)
		_:
			draw_arc(head_center, head_r + 2.0 * unit, PI, TAU, 24, hair, 16.0 * unit, true)
			draw_rect(Rect2(head_center + Vector2(-head_r - 3.0 * unit, 0.0), Vector2(9.0 * unit, 30.0 * unit)), hair, true)
			draw_rect(Rect2(head_center + Vector2(head_r - 6.0 * unit, 0.0), Vector2(9.0 * unit, 30.0 * unit)), hair, true)

	# eyes and smile, so the face reads as friendly at a glance
	var eye: Vector2 = Vector2(5.5 * unit, 0.0)
	draw_circle(head_center + Vector2(-eye.x, -2.0 * unit), 3.4 * unit, Color(0.12, 0.09, 0.07))
	draw_circle(head_center + Vector2(eye.x, -2.0 * unit), 3.4 * unit, Color(0.12, 0.09, 0.07))
	draw_arc(head_center + Vector2(0.0, 6.0 * unit), 9.0 * unit, 0.25 * PI, 0.75 * PI, 14, Color(0.35, 0.18, 0.16), 2.6 * unit, true)

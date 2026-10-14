class_name CharacterAvatar
extends Control
## A readable placeholder character: a friendly storybook figure drawn in code.
##
## No character sprites exist in the repository yet, so rather than block gameplay on
## missing artwork this draws a clean, legible stand-in with a distinct silhouette,
## skin tone, hair style and shirt colour per character. Assigning `texture` later
## replaces the drawing entirely.

const BASE_SIZE: Vector2 = Vector2(130, 160)

var character_id: String = "ana"
var skin: Color = Color(0.86, 0.68, 0.52)
var hair: Color = Color(0.25, 0.16, 0.10)
var shirt: Color = Color(0.85, 0.35, 0.30)
var hair_style: String = "bob"
## Guards the _ready() fallback so an explicit setup() before add_child() is not undone.
var _configured: bool = false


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
	_configured = true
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
	# Scenes that declare character_id in the .tscn (the title screen) never call setup(),
	# so without this every declared avatar rendered with Ana's default palette.
	if not _configured:
		setup(character_id)
	queue_redraw()


func _draw() -> void:
	var box: Vector2 = size if size.length_squared() > 1.0 else BASE_SIZE
	var unit: float = minf(box.x / BASE_SIZE.x, box.y / BASE_SIZE.y)
	var origin: Vector2 = (box - BASE_SIZE * unit) * 0.5
	var outline: Color = UITheme.COLOR_WOOD_DARKEST

	# grounding shadow
	draw_circle(origin + Vector2(65.0, 150.0) * unit, 30.0 * unit, Color(0, 0, 0, 0.16))

	# legs
	draw_line(origin + Vector2(52, 112) * unit, origin + Vector2(50, 146) * unit, Color(0.26, 0.30, 0.44), 11.0 * unit)
	draw_line(origin + Vector2(78, 112) * unit, origin + Vector2(80, 146) * unit, Color(0.26, 0.30, 0.44), 11.0 * unit)
	# shoes
	draw_circle(origin + Vector2(49, 148) * unit, 7.0 * unit, Color(0.32, 0.22, 0.14))
	draw_circle(origin + Vector2(81, 148) * unit, 7.0 * unit, Color(0.32, 0.22, 0.14))

	# body / dress
	var body_rect: Rect2 = Rect2(origin + Vector2(38.0, 66.0) * unit, Vector2(54.0, 74.0) * unit)
	draw_rect(body_rect, shirt, true)
	draw_rect(body_rect, outline, false, 3.0 * unit)
	draw_rect(Rect2(body_rect.position + Vector2(0, 0), Vector2(body_rect.size.x, 12.0 * unit)), shirt.darkened(0.10), true)

	# arms
	draw_line(body_rect.position + Vector2(-6, 6) * unit, body_rect.position + Vector2(-14, 44) * unit, shirt.darkened(0.12), 9.0 * unit)
	draw_line(body_rect.position + Vector2(body_rect.size.x + 6, 6) * unit, body_rect.position + Vector2(body_rect.size.x + 14, 44) * unit, shirt.darkened(0.12), 9.0 * unit)
	draw_circle(body_rect.position + Vector2(-15, 48) * unit, 6.0 * unit, skin)
	draw_circle(body_rect.position + Vector2(body_rect.size.x + 15, 48) * unit, 6.0 * unit, skin)

	# head
	var head_centre: Vector2 = origin + Vector2(65.0, 38.0) * unit
	var head_r: float = 27.0 * unit
	draw_circle(head_centre, head_r, skin)
	draw_arc(head_centre, head_r, 0.0, TAU, 36, outline, 3.0 * unit)

	# hair
	match hair_style:
		"short":
			draw_arc(head_centre, head_r + 2.0 * unit, PI, TAU, 28, hair, 13.0 * unit)
		"ponytail":
			draw_arc(head_centre, head_r + 2.0 * unit, PI, TAU, 28, hair, 13.0 * unit)
			draw_circle(head_centre + Vector2(head_r + 8.0 * unit, 8.0 * unit), 12.0 * unit, hair)
			draw_circle(head_centre + Vector2(head_r + 8.0 * unit, 8.0 * unit), 12.0 * unit, hair)
		_:
			draw_arc(head_centre, head_r + 2.0 * unit, PI, TAU, 28, hair, 18.0 * unit)
			draw_rect(Rect2(head_centre + Vector2(-head_r - 5.0 * unit, -2.0 * unit), Vector2(11.0 * unit, 34.0 * unit)), hair, true)
			draw_rect(Rect2(head_centre + Vector2(head_r - 6.0 * unit, -2.0 * unit), Vector2(11.0 * unit, 34.0 * unit)), hair, true)

	# face
	draw_circle(head_centre + Vector2(-9, -3) * unit, 3.6 * unit, Color(0.14, 0.10, 0.08))
	draw_circle(head_centre + Vector2(9, -3) * unit, 3.6 * unit, Color(0.14, 0.10, 0.08))
	draw_circle(head_centre + Vector2(-8, -4) * unit, 1.3 * unit, Color(1, 1, 1, 0.8))
	draw_circle(head_centre + Vector2(10, -4) * unit, 1.3 * unit, Color(1, 1, 1, 0.8))
	draw_arc(head_centre + Vector2(0, 7) * unit, 10.0 * unit, 0.2 * PI, 0.8 * PI, 18, Color(0.42, 0.22, 0.20), 2.8 * unit, true)
	# cheeks
	draw_circle(head_centre + Vector2(-16, 6) * unit, 5.0 * unit, Color(0.96, 0.62, 0.55, 0.35))
	draw_circle(head_centre + Vector2(16, 6) * unit, 5.0 * unit, Color(0.96, 0.62, 0.55, 0.35))

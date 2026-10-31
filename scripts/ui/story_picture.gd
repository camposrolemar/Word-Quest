class_name StoryPicture
extends Control
## A storybook illustration for the Day 1 picture-and-word matching activity.
##
## The repository ships no picture artwork, and the reference's "Meet the Cards" activity
## supplies pictures rather than meanings for most of these words. Rather than ship a
## blank panel, each focus word is drawn here as a simple, readable scene so the learner
## genuinely sees something to name.
##
## The panel is chosen from the item's correct answer, so it needs no change to the
## verified curriculum data: no new answer keys, no invented questions.

## Maps a focus word to a drawing. Unknown words get a neutral card so the panel is never
## blank, which would silently hide a content bug.
static func art_for(word: String) -> String:
	match word.to_lower().strip_edges():
		"dam": return "dam"
		"villagers": return "village"
		"guardians": return "guardians"
		"preserve": return "preserve"
		"mythical": return "mythical"
		"the", "a", "to", "is", "it": return "dam"
		_: return "unknown"


var art: String = "unknown"


func setup(word: String) -> void:
	art = art_for(word)
	queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func _draw() -> void:
	var inner: Rect2 = Rect2(Vector2.ZERO, size).grow(-UIKit.px(8.0))

	# The hand-authored illustration takes over from the drawn scenes. Same word-to-art
	# mapping, so the verified curriculum data and answer keys are untouched; only the
	# rendering changes. The procedural scenes below are kept as a fallback for a focus
	# word with no art, which art_for() reports as "unknown" rather than blank.
	var art_texture: Texture2D = ArtLibrary.word(art)
	if art != "unknown" and art_texture != null:
		_draw_artwork(inner, art_texture)
		return

	_draw_fallback(inner)


## Draws the illustration letterboxed inside the panel, with the carved border on top so
## the art never overlaps the frame.
func _draw_artwork(inner: Rect2, texture: Texture2D) -> void:
	var source: Vector2 = Vector2(texture.get_width(), texture.get_height())
	if source.x <= 0.0 or source.y <= 0.0 or inner.size.x <= 0.0 or inner.size.y <= 0.0:
		return
	var fit: float = minf(inner.size.x / source.x, inner.size.y / source.y)
	var drawn: Vector2 = source * fit
	var at: Vector2 = inner.position + (inner.size - drawn) * 0.5
	# The panel is wider than the 4:3 art, so the remainder is matted first.
	# It used to be a dark brown, which read as two stray stripes rather than a mount and
	# made the panel look unfinished. A parchment mat in the same tone as the surrounding
	# cards reads as a picture mounted on card, and the art keeps its own lighter backing.
	draw_rect(inner, UITheme.COLOR_PARCHMENT_DARK, true)
	draw_rect(Rect2(at, drawn), Color(0.96, 0.93, 0.85), true)
	draw_texture_rect(texture, Rect2(at, drawn), false)
	draw_rect(inner, UITheme.COLOR_WOOD_DARKEST, false, UIKit.px(4.0))


## The original drawn scenes, now only reachable for a word with no artwork.
func _draw_fallback(inner: Rect2) -> void:
	# sky + ground so every scene reads as a place rather than a flat swatch
	draw_rect(inner, Color(0.60, 0.83, 0.94), true)
	draw_circle(inner.position + Vector2(inner.size.x * 0.78, inner.size.y * 0.20), inner.size.y * 0.11, Color(1.0, 0.93, 0.66))
	draw_rect(Rect2(inner.position, Vector2(inner.size.x, inner.size.y * 0.42)), Color(0.60, 0.83, 0.94))
	draw_rect(Rect2(inner.position + Vector2(0, inner.size.y * 0.42), Vector2(inner.size.x, inner.size.y * 0.58)), Color(0.48, 0.71, 0.38))
	draw_rect(Rect2(inner.position + Vector2(0, inner.size.y * 0.40), Vector2(inner.size.x, inner.size.y * 0.04)), Color(0.40, 0.62, 0.32))

	match art:
		"dam": _draw_dam(inner)
		"village": _draw_village(inner)
		"guardians": _draw_guardians(inner)
		"preserve": _draw_preserve(inner)
		"mythical": _draw_mythical(inner)
		_: _draw_unknown(inner)

	draw_rect(inner, UITheme.COLOR_WOOD_DARKEST, false, UIKit.px(4.0))


func _h(inner: Rect2, fraction: float) -> float:
	return inner.size.y * fraction


# --- individual scenes -------------------------------------------------------

func _draw_dam(inner: Rect2) -> void:
	# A concrete dam wall holding a lake back, with water spilling over the top.
	var water_top: float = _h(inner, 0.34)
	draw_rect(Rect2(inner.position + Vector2(0, _h(inner, 0.34)), Vector2(inner.size.x, _h(inner, 0.66))), Color(0.30, 0.62, 0.76))
	for ripple: int in 3:
		var y: float = inner.position.y + water_top + _h(inner, 0.10) + ripple * _h(inner, 0.09)
		draw_line(Vector2(inner.position.x + inner.size.x * 0.06, y), Vector2(inner.position.x + inner.size.x * 0.34, y), Color(1, 1, 1, 0.35), UIKit.px(3.0))

	# the wall, stepped so it reads as a built structure
	draw_rect(Rect2(inner.position + Vector2(inner.size.x * 0.34, _h(inner, 0.20)), Vector2(inner.size.x * 0.32, _h(inner, 0.80))), Color(0.80, 0.78, 0.74))
	draw_rect(Rect2(inner.position + Vector2(inner.size.x * 0.34, _h(inner, 0.20)), Vector2(inner.size.x * 0.32, _h(inner, 0.80))), Color(0.35, 0.32, 0.30), false, UIKit.px(3.0))
	# brick courses
	for course: int in 4:
		var y: float = inner.position.y + _h(inner, 0.34) + course * _h(inner, 0.16)
		draw_line(Vector2(inner.position.x + inner.size.x * 0.34, y), Vector2(inner.position.x + inner.size.x * 0.66, y), Color(0.62, 0.60, 0.58), UIKit.px(2.0))
	# spillway water on the far side
	draw_rect(Rect2(inner.position + Vector2(inner.size.x * 0.66, _h(inner, 0.52)), Vector2(inner.size.x * 0.30, _h(inner, 0.48))), Color(0.36, 0.70, 0.82))
	for fall: int in 4:
		var fx: float = inner.position.x + inner.size.x * (0.70 + float(fall) * 0.07)
		draw_line(Vector2(fx, inner.position.y + _h(inner, 0.56)), Vector2(fx, inner.position.y + _h(inner, 0.92)), Color(1, 1, 1, 0.40), UIKit.px(4.0))


func _draw_village(inner: Rect2) -> void:
	# Three cottages and two people: people who live in a village.
	for house: int in 3:
		var hx: float = inner.position.x + inner.size.x * (0.08 + float(house) * 0.28)
		var hw: float = inner.size.x * 0.20
		var hh: float = _h(inner, 0.30)
		var top: float = inner.position.y + _h(inner, 0.62) - hh
		var wall: Color = [Color(0.95, 0.86, 0.66), Color(0.92, 0.80, 0.72), Color(0.94, 0.88, 0.70)][house]
		draw_rect(Rect2(hx, top, hw, hh), wall, true)
		draw_colored_polygon(PackedVector2Array([
			Vector2(hx - hw * 0.12, top),
			Vector2(hx + hw * 1.12, top),
			Vector2(hx + hw * 0.5, top - hh * 0.52)]),
			[Color(0.76, 0.36, 0.30), Color(0.32, 0.56, 0.70), Color(0.86, 0.62, 0.22)][house])
		draw_rect(Rect2(hx + hw * 0.36, top + hh * 0.48, hw * 0.28, hh * 0.52), Color(0.42, 0.28, 0.18), true)

	# two villagers
	for person: int in 2:
		var px: float = inner.position.x + inner.size.x * (0.36 + float(person) * 0.22)
		var base: float = inner.position.y + _h(inner, 0.96)
		var skin: Color = Color(0.88, 0.70, 0.55) if person == 0 else Color(0.78, 0.58, 0.42)
		var shirt: Color = Color(0.86, 0.36, 0.42) if person == 0 else Color(0.30, 0.62, 0.35)
		draw_line(Vector2(px, base), Vector2(px, base - _h(inner, 0.20)), shirt, UIKit.px(9.0))
		draw_circle(Vector2(px, base - _h(inner, 0.26)), _h(inner, 0.075), skin)
		draw_arc(Vector2(px, base - _h(inner, 0.28)), _h(inner, 0.075), PI, TAU, 18, Color(0.26, 0.16, 0.10), UIKit.px(7.0))


func _draw_guardians(inner: Rect2) -> void:
	# A tall guardian figure standing protectively in front of something small.
	var base: float = inner.position.y + _h(inner, 0.96)
	var cx: float = inner.position.x + inner.size.x * 0.5
	var skin: Color = Color(0.86, 0.68, 0.52)
	# cloak
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - _h(inner, 0.05), base - _h(inner, 0.44)),
		Vector2(cx + _h(inner, 0.05), base - _h(inner, 0.44)),
		Vector2(cx + _h(inner, 0.17), base),
		Vector2(cx - _h(inner, 0.17), base)]), Color(0.34, 0.42, 0.66))
	# shield in front
	draw_rect(Rect2(cx - _h(inner, 0.10), base - _h(inner, 0.40), _h(inner, 0.20), _h(inner, 0.30)), Color(0.78, 0.70, 0.50), true)
	draw_rect(Rect2(cx - _h(inner, 0.10), base - _h(inner, 0.40), _h(inner, 0.20), _h(inner, 0.30)), UITheme.COLOR_WOOD_DARK, false, UIKit.px(3.0))
	draw_line(Vector2(cx, base - _h(inner, 0.38)), Vector2(cx, base - _h(inner, 0.13)), Color(0.86, 0.36, 0.42), UIKit.px(6.0))
	# head + arms
	draw_circle(Vector2(cx, base - _h(inner, 0.50)), _h(inner, 0.085), skin)
	draw_arc(Vector2(cx, base - _h(inner, 0.53)), _h(inner, 0.085), PI, TAU, 18, Color(0.24, 0.15, 0.10), UIKit.px(8.0))
	draw_line(Vector2(cx - _h(inner, 0.05), base - _h(inner, 0.40)), Vector2(cx - _h(inner, 0.16), base - _h(inner, 0.22)), skin, UIKit.px(7.0))
	draw_line(Vector2(cx + _h(inner, 0.05), base - _h(inner, 0.40)), Vector2(cx + _h(inner, 0.16), base - _h(inner, 0.22)), skin, UIKit.px(7.0))
	# the thing being protected
	draw_circle(Vector2(cx + inner.size.x * 0.24, base - _h(inner, 0.10)), _h(inner, 0.08), Color(0.55, 0.75, 0.45))


func _draw_preserve(inner: Rect2) -> void:
	# Hands cradling a sapling: to keep something safe and in good condition.
	var base: float = inner.position.y + _h(inner, 0.94)
	var cx: float = inner.position.x + inner.size.x * 0.5
	# trunk
	draw_line(Vector2(cx, base), Vector2(cx, base - _h(inner, 0.42)), Color(0.44, 0.30, 0.17), UIKit.px(11.0))
	# canopy
	draw_circle(Vector2(cx, base - _h(inner, 0.52)), _h(inner, 0.16), Color(0.24, 0.52, 0.26))
	draw_circle(Vector2(cx - _h(inner, 0.11), base - _h(inner, 0.46)), _h(inner, 0.12), Color(0.34, 0.62, 0.30))
	draw_circle(Vector2(cx + _h(inner, 0.11), base - _h(inner, 0.47)), _h(inner, 0.12), Color(0.34, 0.62, 0.30))
	# protective ring
	draw_arc(Vector2(cx, base - _h(inner, 0.30)), _h(inner, 0.30), 0.15 * PI, 0.85 * PI, 28, Color(1.0, 0.84, 0.30, 0.75), UIKit.px(6.0))
	# two hands beneath
	for hand: int in 2:
		var hx: float = cx + (-1.0 if hand == 0 else 1.0) * _h(inner, 0.24)
		draw_circle(Vector2(hx, base - _h(inner, 0.04)), _h(inner, 0.065), Color(0.90, 0.74, 0.60))
		draw_circle(Vector2(hx, base - _h(inner, 0.04)), _h(inner, 0.065), UITheme.COLOR_WOOD_DARK, false, UIKit.px(2.5))


func _draw_mythical(inner: Rect2) -> void:
	# A stylised creature under a starry sky: a legend or an imaginary story.
	var cx: float = inner.position.x + inner.size.x * 0.5
	var base: float = inner.position.y + _h(inner, 0.86)
	# stars
	var star_spots: Array[Vector2] = [Vector2(0.14, 0.14), Vector2(0.26, 0.08), Vector2(0.40, 0.18), Vector2(0.62, 0.10), Vector2(0.76, 0.20), Vector2(0.88, 0.12)]
	for spot: Vector2 in star_spots:
		_star(Vector2(inner.position.x + inner.size.x * spot.x, inner.position.y + _h(inner, spot.y)), UIKit.px(4.0))
	# moon
	draw_circle(Vector2(inner.position.x + inner.size.x * 0.86, inner.position.y + _h(inner, 0.14)), _h(inner, 0.09), Color(1.0, 0.95, 0.78))
	# body
	draw_circle(Vector2(cx, base - _h(inner, 0.18)), _h(inner, 0.16), Color(0.52, 0.36, 0.62))
	# wings
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - _h(inner, 0.12), base - _h(inner, 0.24)),
		Vector2(cx - _h(inner, 0.38), base - _h(inner, 0.44)),
		Vector2(cx - _h(inner, 0.14), base - _h(inner, 0.08))]), Color(0.68, 0.52, 0.78))
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx + _h(inner, 0.12), base - _h(inner, 0.24)),
		Vector2(cx + _h(inner, 0.38), base - _h(inner, 0.44)),
		Vector2(cx + _h(inner, 0.14), base - _h(inner, 0.08))]), Color(0.68, 0.52, 0.78))
	# head + horns + eye
	draw_circle(Vector2(cx, base - _h(inner, 0.40)), _h(inner, 0.12), Color(0.58, 0.40, 0.68))
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - _h(inner, 0.10), base - _h(inner, 0.46)),
		Vector2(cx - _h(inner, 0.16), base - _h(inner, 0.60)),
		Vector2(cx - _h(inner, 0.04), base - _h(inner, 0.50))]), Color(0.92, 0.86, 0.60))
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx + _h(inner, 0.10), base - _h(inner, 0.46)),
		Vector2(cx + _h(inner, 0.16), base - _h(inner, 0.60)),
		Vector2(cx + _h(inner, 0.04), base - _h(inner, 0.50))]), Color(0.92, 0.86, 0.60))
	draw_circle(Vector2(cx - _h(inner, 0.04), base - _h(inner, 0.42)), _h(inner, 0.022), Color(1.0, 0.86, 0.30))
	draw_circle(Vector2(cx + _h(inner, 0.04), base - _h(inner, 0.42)), _h(inner, 0.022), Color(1.0, 0.86, 0.30))
	# tail
	draw_line(Vector2(cx + _h(inner, 0.14), base - _h(inner, 0.14)), Vector2(cx + _h(inner, 0.30), base - _h(inner, 0.02)), Color(0.58, 0.40, 0.68), UIKit.px(7.0))


func _draw_unknown(inner: Rect2) -> void:
	draw_circle(inner.get_center(), minf(inner.size.x, inner.size.y) * 0.22, Color(0.98, 0.94, 0.84))
	draw_line(inner.get_center() + Vector2(-14, -14) * UIKit.scale, inner.get_center() + Vector2(14, 14) * UIKit.scale, Color(0.55, 0.50, 0.42), UIKit.px(5.0))
	draw_line(inner.get_center() + Vector2(14, -14) * UIKit.scale, inner.get_center() + Vector2(-14, 14) * UIKit.scale, Color(0.55, 0.50, 0.42), UIKit.px(5.0))


func _star(centre: Vector2, radius: float) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in 10:
		var angle: float = -PI * 0.5 + float(index) * PI / 5.0
		var r: float = radius if index % 2 == 0 else radius * 0.45
		points.append(centre + Vector2(cos(angle), sin(angle)) * r)
	draw_colored_polygon(points, Color(1.0, 0.96, 0.80))

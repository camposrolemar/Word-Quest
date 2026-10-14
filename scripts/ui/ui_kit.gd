class_name UIKit
extends RefCounted
## Reusable, responsive building blocks for every WORD QUEST screen.
##
## All sizing goes through a single scale factor derived from the real viewport, so the
## same layout code holds together at 1280x720 on a laptop and at 854x480 on a phone in
## landscape. Nothing on screen uses absolute coordinates: panels are anchored and
## containers do the arranging, which is what stops clipped buttons and overlapping text.
##
## Presentation only. Screens call into GameState when they need progression; this file
## never mutates game state.

## Design reference resolution. Every size is authored against this and scaled.
const DESIGN_SIZE: Vector2 = Vector2(1280, 720)

## Floor and ceiling for the scale so text stays legible on small screens and does not
## become comically large on large ones.
const MIN_SCALE: float = 0.68
const MAX_SCALE: float = 1.10

## Touch target floor from the project guidelines, before scaling.
const MIN_TOUCH: Vector2 = Vector2(88, 88)

static var scale: float = 1.0
## Set by the layout test so a screen can be built and measured at a resolution the
## headless display is not actually using. Zero means "use the real viewport".
static var forced_viewport_size: Vector2 = Vector2.ZERO


## Call once at the top of a screen's _ready(), before any control is built.
static func begin(viewport_size: Vector2) -> void:
	if forced_viewport_size.length_squared() > 1.0:
		viewport_size = forced_viewport_size
	var raw: float = minf(viewport_size.x / DESIGN_SIZE.x, viewport_size.y / DESIGN_SIZE.y)
	scale = clampf(raw, MIN_SCALE, MAX_SCALE)


## Convenience overload for a node sitting inside the tree.
##
## Also installs the shared theme on the node's window, so every screen inherits the same
## fonts, colours and cream input/button surfaces from resources/wq_theme.tres. Without
## this the .tres was dead weight and LineEdits fell back to the engine default dark box.
static func begin_for(node: CanvasItem) -> void:
	if node == null or not node.is_inside_tree():
		begin(DESIGN_SIZE)
		return
	var window: Window = node.get_window()
	if window != null and window.theme == null:
		window.theme = ArtLibrary.THEME
	var view: Vector2 = node.get_viewport().get_visible_rect().size
	begin(view if view.length_squared() > 1.0 else DESIGN_SIZE)


static func px(value: float) -> float:
	return value * scale


static func svec(value: Vector2) -> Vector2:
	return value * scale


static func sfont(size: int) -> int:
	return maxi(11, int(round(float(size) * scale)))


static func font_title_face() -> Font:
	var theme: UITheme = UITheme.new()
	return theme.font_title


static func font_body_face() -> Font:
	var theme: UITheme = UITheme.new()
	return theme.font_body


## The body face at a readable medium weight.
##
## font_body_face() hands back the raw variable font, which Godot opens at "Nunito
## ExtraLight" -- fine for a paragraph, too thin for a small status readout on wood, where
## it faded out completely at 854x480. Pinning the weight axis the same way
## font_display_face() pins the title face gives an intermediate weight without changing
## the family, so the face still matches the rest of the game.
static func font_body_medium() -> Font:
	var base: Font = font_body_face()
	if base == null:
		return null
	var variation: FontVariation = FontVariation.new()
	variation.base_font = base
	variation.variation_opentype = {2003265652: 600}
	variation.variation_embolden = 0.02
	return variation


## The title face at its heavy weight.
##
## Fredoka ships as a variable font and Godot opens it at the default instance, which is
## "Fredoka Light" (wght 300). Headings, button labels and card names therefore render thin
## unless the weight axis is pinned. 2003265652 is the numeric tag for 'wght'; passing the
## string "wght" instead had no measurable effect. The small embolden is insurance for
## rasterisers that ignore the axis request.
##
## Additive: font_title_face() is untouched, so every existing screen keeps its current
## weight until it opts in by calling this.
static func font_display_face() -> Font:
	var base: Font = font_title_face()
	if base == null:
		return null
	var variation: FontVariation = FontVariation.new()
	variation.base_font = base
	variation.variation_opentype = {2003265652: 700}
	variation.variation_embolden = 0.04
	return variation


# --- text --------------------------------------------------------------------

## `do_wrap` is OFF by default on purpose. A Label with autowrap enabled reports a tiny
## minimum width, so inside an HBox it gets squeezed and wraps one letter per line --
## which is exactly how "QUESTION 1 of 5" ended up stacked vertically and blew the
## header up to a third of the screen. Labels that genuinely need wrapping must opt in
## AND give themselves an explicit minimum width.
##
## Named do_wrap, not wrap: `wrap` is a global-scope function and a parameter named
## that shadows it.
static func title_label(text: String, size: int = 48, colour: Color = UITheme.COLOR_TEXT_LIGHT, do_wrap: bool = false) -> Label:
	var theme: UITheme = UITheme.new()
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_override("font", theme.font_title)
	label.add_theme_font_size_override("font_size", sfont(size))
	label.add_theme_color_override("font_color", colour)
	label.add_theme_color_override("font_outline_color", UITheme.COLOR_WOOD_DARKEST)
	# int(round(...)): sfont() is int, so a bare / 7 would be integer division and
	# a float would narrow on the way into maxi(). round keeps the intended value.
	label.add_theme_constant_override("outline_size", maxi(3, int(round(sfont(size) / 7.0))))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if do_wrap else TextServer.AUTOWRAP_OFF
	# clip_text stays false even when not wrapping: a clipped Label reports a minimum
	# width of 0, so inside an HBox it collapses to a sliver instead of showing its text.
	label.clip_text = false
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Named do_wrap, not wrap: `wrap` is a global-scope function and a parameter named
## that shadows it.
static func body_label(text: String, size: int = 24, dark: bool = false, do_wrap: bool = false) -> Label:
	var theme: UITheme = UITheme.new()
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_override("font", theme.font_body)
	label.add_theme_font_size_override("font_size", sfont(size))
	if dark:
		label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_DARK)
	else:
		label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_LIGHT)
		label.add_theme_color_override("font_outline_color", UITheme.COLOR_WOOD_DARKEST)
		# int(round(...)): sfont() is int, so a bare / 8 would be integer division.
		label.add_theme_constant_override("outline_size", maxi(3, int(round(sfont(size) / 8.0))))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if do_wrap else TextServer.AUTOWRAP_OFF
	# clip_text stays false even when not wrapping: a clipped Label reports a minimum
	# width of 0, so inside an HBox it collapses to a sliver instead of showing its text.
	label.clip_text = false
	return label


# --- buttons -----------------------------------------------------------------

## Chunky storybook button. `min_size` is in design pixels and is scaled, and the result
## is never allowed below the touch-target floor.
static func button(text: String, primary: bool = false, min_size: Vector2 = Vector2(240, 88), font_size: int = 24) -> Button:
	var theme: UITheme = UITheme.new()
	var node: Button = Button.new()
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.autowrap_mode = TextServer.AUTOWRAP_OFF

	var width: float = maxf(px(min_size.x), px(MIN_TOUCH.x))
	var height: float = maxf(px(min_size.y), px(MIN_TOUCH.y))
	node.custom_minimum_size = Vector2(width, height)

	node.add_theme_font_override("font", theme.font_title)
	node.add_theme_font_size_override("font_size", sfont(font_size))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, UITheme.COLOR_WOOD_DARKEST)
	node.add_theme_color_override("font_disabled_color", UITheme.COLOR_DISABLED)

	# The illustrated button art, 9-sliced, shared by every screen.
	var styles: Dictionary = ArtLibrary.button_styles("primary" if primary else "")
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		if styles.has(state):
			node.add_theme_stylebox_override(state, styles[state])
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	# Shared press scale, focus ring and hover ring. The styleboxes above already supply
	# hover/pressed colour for the textured face; PressFeedback adds the tactile
	# scale-down and the gold keyboard focus ring, which it draws itself rather than
	# through the empty focus stylebox the Button keeps.
	PressFeedback.attach(node)
	return node


## Large tappable answer card for the activities. Selection is shown with a green fill and
## a lifted border so a learner can see at a glance which word they picked.
static func answer_card(text: String, selected: bool, font_size: int = 26) -> Button:
	var theme: UITheme = UITheme.new()
	var node: Button = Button.new()
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.toggle_mode = false
	node.custom_minimum_size = Vector2(px(230.0), px(104.0))

	node.add_theme_font_override("font", theme.font_title)
	node.add_theme_font_size_override("font_size", sfont(font_size))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, UITheme.COLOR_WOOD_DARKEST)
	node.add_theme_color_override("font_disabled_color", UITheme.COLOR_DISABLED)

	var texture: Texture2D = ArtLibrary.UI_BTN_GREEN if selected else ArtLibrary.UI_BTN_CREAM
	node.add_theme_stylebox_override("normal", ArtLibrary.button_box(texture))
	node.add_theme_stylebox_override("hover", ArtLibrary.button_box(texture, ArtLibrary.BUTTON_MARGIN, Color(1.06, 1.06, 1.06)))
	node.add_theme_stylebox_override("pressed", ArtLibrary.button_box(texture, ArtLibrary.BUTTON_MARGIN, Color(0.86, 0.86, 0.86), 4.0))
	# A held card under the pointer is drawn from "hover_pressed", not "pressed".
	node.add_theme_stylebox_override("hover_pressed", ArtLibrary.button_box(texture, ArtLibrary.BUTTON_MARGIN, Color(0.86, 0.86, 0.86), 4.0))
	node.add_theme_stylebox_override("disabled", ArtLibrary.button_box(texture, ArtLibrary.BUTTON_MARGIN, Color(0.72, 0.70, 0.66, 0.8)))
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	# Press scale and hover ring only. keyboard_focus is off: a lingering gold focus ring
	# on an answer card would compete with the card's own selected fill, and these are
	# touch-first targets with no keyboard route to them.
	PressFeedback.attach(node, -1, false)
	return node




## A framed slot that holds the storybook illustration. A thin carved slice, so the
## picture keeps as much of the card as possible.
static func picture_frame() -> PanelContainer:
	var node: PanelContainer = PanelContainer.new()
	var box: StyleBoxTexture = ArtLibrary.sign_box(20.0)
	box.content_margin_left = 10.0
	box.content_margin_right = 10.0
	box.content_margin_top = 10.0
	box.content_margin_bottom = 10.0
	node.add_theme_stylebox_override("panel", box)
	return node


# --- containers --------------------------------------------------------------

## Parchment card with roomier padding than card().
##
## card() pads by 20px/14px, which sits INSIDE the border line parchment_panel.svg draws
## about 28.5px in, so labels land on the contour. Raising card()'s padding globally was
## tried and rejected: it pushed the Settings mute row into the header and shoved HINT and
## CHECK off the bottom of the 854x480 layout. So this is an opt-in, screen-local card and
## card() keeps its current behaviour for every other caller.
static func padded_card(horizontal: float = 34.0, vertical: float = 32.0) -> PanelContainer:
	var node: PanelContainer = PanelContainer.new()
	var box: StyleBoxTexture = ArtLibrary.card_box().duplicate() as StyleBoxTexture
	box.content_margin_left = px(horizontal)
	box.content_margin_right = px(horizontal)
	box.content_margin_top = px(vertical)
	box.content_margin_bottom = px(vertical)
	node.add_theme_stylebox_override("panel", box)
	return node


## Parchment content card with a wooden border. The workhorse of the activity and
## result screens.
static func card() -> PanelContainer:
	var node: PanelContainer = PanelContainer.new()
	node.add_theme_stylebox_override("panel", ArtLibrary.card_box())
	return node


## Plain wood frame, for banners and headers.
static func panel(parchment: bool = true) -> PanelContainer:
	var node: PanelContainer = PanelContainer.new()
	if parchment:
		node.add_theme_stylebox_override("panel", ArtLibrary.card_box())
	else:
		node.add_theme_stylebox_override("panel", ArtLibrary.sign_box(48.0))
	return node


## Small carved plaque for compact HUD readouts.
static func plaque() -> PanelContainer:
	var theme: UITheme = UITheme.new()
	var node: PanelContainer = PanelContainer.new()
	node.add_theme_stylebox_override("panel", theme.stylebox_plaque)
	return node


## Dark rounded chip for compact readouts that must sit over the map.
static func chip() -> PanelContainer:
	var theme: UITheme = UITheme.new()
	var node: PanelContainer = PanelContainer.new()
	node.add_theme_stylebox_override("panel", theme.stylebox_chip)
	return node


## Vertical carved plate behind a side menu.
static func menu_plate() -> PanelContainer:
	var theme: UITheme = UITheme.new()
	var node: PanelContainer = PanelContainer.new()
	node.add_theme_stylebox_override("panel", theme.stylebox_menu_plate)
	return node


static func full_rect(node: Control) -> Control:
	node.set_anchors_preset(Control.PRESET_FULL_RECT)
	node.offset_left = 0.0
	node.offset_top = 0.0
	node.offset_right = 0.0
	node.offset_bottom = 0.0
	return node


## Forces a root Control to genuinely fill its viewport.
##
## `set_anchors_preset()` alone is not enough: with the default `keep_offsets = false`
## it recomputes offsets so the control keeps its CURRENT rect, and a scene root that
## was saved without anchors is 0x0. That produced the whole Day 1 activity collapsing
## into the top-left corner. This variant sets the anchors and zeroes the offsets, so the
## result is correct even if a .tscn is missing its anchor block.
static func fill(node: Control) -> void:
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func rect(colour: Color) -> ColorRect:
	var node: ColorRect = ColorRect.new()
	node.color = colour
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func spacer(min_height: float = 0.0, expand: bool = false) -> Control:
	var node: Control = Control.new()
	node.custom_minimum_size = Vector2(0, px(min_height))
	node.size_flags_vertical = Control.SIZE_EXPAND_FILL if expand else Control.SIZE_SHRINK_CENTER
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func hsep() -> HSeparator:
	var node: HSeparator = HSeparator.new()
	node.add_theme_stylebox_override("separator", _sep_line())
	node.add_theme_constant_override("separation", maxi(4, int(px(8))))
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func _sep_line() -> StyleBoxFlat:
	var line: StyleBoxFlat = StyleBoxFlat.new()
	line.bg_color = UITheme.COLOR_PARCHMENT_DARK
	line.content_margin_top = 2
	line.content_margin_bottom = 2
	line.corner_radius_top_left = 2
	line.corner_radius_top_right = 2
	line.corner_radius_bottom_left = 2
	line.corner_radius_bottom_right = 2
	return line


# --- progress + stars --------------------------------------------------------

## Rounded green progress bar. `value` is 0..100 and always comes from real saved data.
static func progress_bar(value: int, label_text: String = "") -> Control:
	var theme: UITheme = UITheme.new()
	var column: VBoxContainer = VBoxContainer.new()
	# int(px(...)): px() returns float; maxi() takes int, so a bare float would narrow.
	column.add_theme_constant_override("separation", maxi(2, int(px(4))))

	if not label_text.is_empty():
		var caption: Label = body_label(label_text, 18, true)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		column.add_child(caption)

	var bar: ProgressBar = ProgressBar.new()
	bar.min_value = 0
	bar.max_value = 100
	bar.value = clampi(value, 0, 100)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, px(22))
	bar.add_theme_stylebox_override("background", theme.stylebox_progress_bg)
	bar.add_theme_stylebox_override("fill", theme.stylebox_progress_fill)
	# Non-interactive visual: default STOP would block taps in the card it sits in.
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(bar)
	return column


## Star row. `filled` counts earned stars; empty slots stay visible so the scale reads.
##
## These are the project's star ARTWORK, not an asterisk character. The old version drew
## a literal "*" glyph in the title font, which rendered as a tiny unreadable speck on
## Location Preview, My Progress and Level Complete -- the rating was the one thing a
## learner is meant to read at a glance. Empty slots keep the same silhouette and are
## dimmed instead, so the row always reads as a three-star scale.
static func star_row(filled: int, total: int = 3, size: int = 40) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# int(px(...)): px() returns float; maxi() takes int, so a bare float would narrow.
	row.add_theme_constant_override("separation", maxi(2, int(px(6))))
	var edge: float = px(float(size))
	for index: int in maxi(total, 0):
		var star: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR, Vector2(edge, edge))
		star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if index < filled:
			star.modulate = Color.WHITE
		else:
			# Same shape, dimmed: keeps the three-star scale readable without pretending an
			# unearned star is filled.
			star.modulate = Color(0.46, 0.42, 0.36, 0.55)
		row.add_child(star)
	return row


# --- screens -----------------------------------------------------------------

## Standard full-screen background.
##
## Now the three-layer illustrated village (sky, ridge, meadow) with a slow parallax drift,
## replacing the flat painted gradient. Screens that need a calmer backdrop for dense text
## still get the plain painter via flat_backdrop().
static func sky_backdrop() -> Control:
	return VillageBackdrop.create()


## The composed illustrated village scene: palms, the school and the framing foliage, all
## in one 16:9 plate. Used by the menu screens (Player Hub, Location Preview) because it is
## a finished composition rather than a parallax strip.
##
## COVERED, never stretched: the art is authored 16:9, so a few pixels are cropped at the
## edges on other aspect ratios instead of squashing the palm trunks or the school roofline.
static func scene_backdrop() -> Control:
	var host: Control = Control.new()
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	full_rect(host)

	var art: TextureRect = TextureRect.new()
	art.texture = ArtLibrary.BG_CHAR_SELECT
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	full_rect(art)
	host.add_child(art)

	# A warm wash so cream boards and their dark contours keep their contrast against a
	# busy illustration. Kept faint, matching the Character Select screen's haze.
	var haze: ColorRect = ColorRect.new()
	haze.color = Color(1.0, 0.97, 0.86, 0.14)
	haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	full_rect(haze)
	host.add_child(haze)
	return host


## Gives a ScrollContainer a visible carved scrollbar, so a list that runs past the fold
## announces itself instead of looking truncated.
static func style_scrollbar(scroll: ScrollContainer) -> void:
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	# Deliberately NOT forcing custom_minimum_size: Godot already reserves the scrollbar's
	# own width, and overriding it made the bar draw on top of the list's right-hand
	# labels instead of pushing them in.

	var trough: StyleBoxFlat = StyleBoxFlat.new()
	trough.bg_color = Color(0.20, 0.12, 0.06, 0.45)
	trough.set_corner_radius_all(int(px(5.0)))
	bar.add_theme_stylebox_override("scroll", trough)

	var thumb: StyleBoxFlat = StyleBoxFlat.new()
	thumb.bg_color = UITheme.COLOR_WOOD_LIGHT
	thumb.set_border_width_all(2)
	thumb.border_color = UITheme.COLOR_WOOD_DARKEST
	thumb.set_corner_radius_all(int(px(5.0)))
	bar.add_theme_stylebox_override("scroll_focus", StyleBoxEmpty.new())
	bar.add_theme_stylebox_override("grabber", thumb)

	var hot: StyleBoxFlat = thumb.duplicate() as StyleBoxFlat
	hot.bg_color = UITheme.COLOR_WOOD_HIGHLIGHT
	bar.add_theme_stylebox_override("grabber_highlight", hot)
	bar.add_theme_stylebox_override("grabber_pressed", hot)


## Flat painted sky/ground split, for screens where the illustrated parallax would compete
## with a lot of body copy (the activity body, the settings form).
static func flat_backdrop() -> Control:
	var root: Control = BackdropPainter.new()
	UIKit.full_rect(root)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return root


class BackdropPainter extends Control:
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 1.0 or h <= 1.0:
			return

		# Sky, warming toward the horizon.
		var bands: int = 28
		for index: int in bands:
			var t: float = float(index) / float(bands - 1)
			var colour: Color = UITheme.COLOR_SKY_DEEP.lerp(UITheme.COLOR_SKY, t)
			draw_rect(Rect2(0.0, h * 0.62 * t, w, h * 0.62 / float(bands) + 1.0), colour, true)

		# Low hills, then the meadow, then a near bank. Exactly 38% of the height is ground.
		draw_rect(Rect2(0.0, h * 0.62, w, h * 0.14), UITheme.COLOR_GRASS_DEEP, true)
		draw_rect(Rect2(0.0, h * 0.76, w, h * 0.24), UITheme.COLOR_GRASS, true)

		# Warm sun glow in the upper right.
		draw_circle(Vector2(w * 0.82, h * 0.16), h * 0.13, Color(1.0, 0.94, 0.70, 0.18))
		draw_circle(Vector2(w * 0.82, h * 0.16), h * 0.07, Color(1.0, 0.96, 0.76, 0.30))

		# Soft horizon haze so the seam between sky and ground is not a hard line.
		draw_rect(Rect2(0.0, h * 0.58, w, h * 0.07), Color(1.0, 0.96, 0.84, 0.16), true)

		# A few drifting clouds.
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 90210
		for index: int in 4:
			var cx: float = rng.randf_range(0.08, 0.92) * w
			var cy: float = rng.randf_range(0.08, 0.36) * h
			var r: float = rng.randf_range(26.0, 46.0)
			draw_circle(Vector2(cx, cy), r, Color(1, 1, 1, 0.34))
			draw_circle(Vector2(cx + r * 0.8, cy + r * 0.18), r * 0.72, Color(1, 1, 1, 0.26))
			draw_circle(Vector2(cx - r * 0.8, cy + r * 0.22), r * 0.62, Color(1, 1, 1, 0.24))

extends Control
## Landing page: the first screen of WORD QUEST.
##
## A live 3D village (the same res://scenes/gameplay/VillageWorld.tscn the Adventure Map and
## the Player Hub use, switched to its documented `hub_mode` backdrop) renders behind the
## menu, with the Boy and the Girl standing together in their school uniforms. The 2D layer
## above it carries the colourful MAGLAMBING / WORD QUEST logo and one route: PLAY -> Character
## Select. Those two children are the only characters on screen: the scenery NPCs the shared
## world authors down the road are hidden here, and no gameplay avatar is ever built.
##
## RESPONSIVENESS. Nothing is positioned with desktop pixels. One VBox ('ButtonContainer')
## is anchored on the right for landscape (characters on the left, title and actions on the
## right) and across the full width for portrait (title on top, characters in the middle,
## actions at the bottom), with an expanding spacer between the title and the actions. The
## 3D camera is re-framed from the viewport aspect so both children stay fully visible in
## either orientation. A resize rebuilds the column, so a rotation is handled correctly.
##
## HEADLESS. Nothing renders without a display, and instancing VillageWorld costs about a
## second, so every automated layout/input test runs against the painted fallback and the
## real UI instead of paying for a world it cannot show.
##
## The menu is presentation only: it reads the profile for nothing but the PLAY tooltip and
## writes no game state. Navigation goes through SceneRouter like every other screen.

const CHARACTER_SELECT_SCENE: String = "res://scenes/ui/CharacterSelect.tscn"
const VILLAGE_WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"

const BRAND_TEXT: String = "MAGLAMBING"
const TITLE_TEXT: String = "WORD QUEST"
const SUBTITLE_TEXT: String = "SECRET SENTENCE MISSION"
const PLAY_TEXT: String = "PLAY"
const PLAY_HINT_TEXT: String = "START YOUR ADVENTURE"

## Height/width ratio above which the screen is laid out as a phone in portrait.
const PORTRAIT_RATIO: float = 1.15
## Left anchor of the menu column on a landscape screen. The Boy and the Girl are framed
## into the space to the left of it, never underneath it.
const LANDSCAPE_COLUMN_LEFT: float = 0.545

## Sizes in design pixels, scaled through UIKit, so the same layout survives 854x480 and
## a 2400-wide desktop. All of them clear the 88x88 touch floor from AGENTS.md section 6.
const BUTTON_GAP: float = 14.0
const PLAY_HEIGHT: float = 104.0

## Logo geometry, in design pixels. The card is a rounded shape with a cream rim; its
## depth comes from a soft violet shadow rather than from a carved dark frame.
const LOGO_RADIUS: float = 30.0
const LOGO_BORDER: float = 5.0
const LOGO_PADDING_H: float = 26.0
const LOGO_PADDING_V: float = 16.0
const LOGO_STAR: float = 26.0

## PLAY board geometry.
const PLAY_RADIUS: float = 30.0
const PLAY_GLYPH: float = 34.0

## 3D framing. STAGE_WORLD_HEIGHT is the feet-to-headroom span the camera has to hold; the
## fill fraction says how much of the viewport height that span should occupy, which is the
## only knob that changes between a wide screen and a tall one.
const CAMERA_FOV: float = 50.0
const CAMERA_TILT_DEG: float = 3.0
const STAGE_WORLD_HEIGHT: float = 2.6
const STAGE_CENTER_Y: float = 0.95
const LANDSCAPE_FILL: float = 0.62
const PORTRAIT_FILL: float = 0.36
## How far each child stands from the middle: 0.76 m between their centres, which is close
## enough to read as two friends posing shoulder to shoulder. Their arms, hats and backpacks
## still clear one another at that spacing, so nothing intersects.
const JOIN_X: float = 0.38
## Pushes the pair left of centre on a landscape screen, clear of the menu column.
const LANDSCAPE_SHIFT: float = 0.17

## Landing-page palette: sunny yellow, sky blue, green, coral and soft violet. Outlines and
## shadows use a deep violet ink rather than black or brown, which keeps the lettering
## friendly instead of heavy.
const COLOR_YELLOW: Color = Color(1.0, 0.83, 0.30)
const COLOR_SKY: Color = Color(0.33, 0.70, 0.94)
const COLOR_GREEN: Color = Color(0.29, 0.74, 0.36)
const COLOR_GREEN_LIGHT: Color = Color(0.40, 0.84, 0.46)
const COLOR_GREEN_PRESSED: Color = Color(0.22, 0.60, 0.29)
const COLOR_GREEN_DEEP: Color = Color(0.12, 0.34, 0.17)
const COLOR_CORAL: Color = Color(0.98, 0.47, 0.38)
const COLOR_PURPLE: Color = Color(0.46, 0.36, 0.70)
const COLOR_INK: Color = Color(0.26, 0.18, 0.44)
const COLOR_CREAM: Color = Color(1.0, 0.98, 0.92)

@onready var backdrop: ColorRect = $Backdrop

var _art: TextureRect = null
var _ui: VBoxContainer = null
var _spacer: Control = null
var _play_button: Button = null
var _portrait: bool = false

var _world: Node3D = null
var _camera: Camera3D = null
var _boy: Player3D = null
var _girl: Player3D = null


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	_install_art()
	_rebuild()
	_animate_in()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)
	_start_world()


## Paints the school illustration as the first frame while the live village is being built,
## and keeps it as the fallback if the world cannot be built at all.
##
## COVERED, not SCALE: at 16:9 it costs a sub-pixel crop, and stretching it on a phone's
## 20:9 panel would visibly squash the palms. MOUSE_FILTER_IGNORE keeps it from eating taps.
func _install_art() -> void:
	_art = TextureRect.new()
	_art.name = "BackdropArt"
	_art.texture = ArtLibrary.BG_SCHOOL
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(_art)
	backdrop.add_child(_art)


## The logical canvas size. Under `canvas_items` + `expand` this keeps the window's aspect,
## so it is the correct basis for both the 2D layout and the 3D camera framing.
func _layout_size() -> Vector2:
	var view: Vector2 = get_viewport().get_visible_rect().size
	if view.length_squared() <= 1.0:
		view = UIKit.DESIGN_SIZE
	return view


## Recomputes UIKit's scale for the current canvas, decides the layout mode, and returns
## the size the layout should be built against.
##
## The portrait compensation matches the Player Hub: `canvas_items` maps a tall 720-wide
## phone onto a 1280-wide canvas, so at 1x an 88px button would land at roughly 50 physical
## pixels. Scaling up keeps the primary action comfortably tappable on a real device, and
## is skipped when the layout test supplies a forced viewport (that test measures the plain
## 1x geometry it asked for).
func _apply_scale() -> Vector2:
	var view: Vector2 = _layout_size()
	UIKit.begin(view)
	_portrait = view.y > view.x * PORTRAIT_RATIO
	if _portrait and UIKit.forced_viewport_size.length_squared() <= 1.0:
		var window: Vector2 = Vector2(DisplayServer.window_get_size())
		if window.x > 1.0 and window.y > 1.0:
			var canvas_scale: float = maxf(
				minf(window.x / view.x, window.y / view.y), 0.35)
			UIKit.scale = clampf(
				maxf(UIKit.scale, (1.0 / canvas_scale) * 0.82), 1.0, 1.6)
	return view


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _ui != null and is_instance_valid(_ui):
		remove_child(_ui)
		_ui.queue_free()
		_ui = null
	var view: Vector2 = _apply_scale()
	var margin_side: float = clampf(UIKit.safe_inset(view.x, true), 24.0, 64.0)
	var margin_vert: float = clampf(UIKit.safe_inset(view.y, false), 16.0, 40.0)
	_ui = _build_column(view, margin_side, margin_vert)
	add_child(_ui)
	_frame_camera()


## The whole menu, built at the current scale. Anchors decide WHERE the column sits; the
## box container decides how the title, the flexible gap and the actions are arranged
## inside it, so no control carries a desktop pixel coordinate.
func _build_column(view: Vector2, margin_side: float, margin_vert: float) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "ButtonContainer"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", int(round(UIKit.px(BUTTON_GAP))))

	column.anchor_top = 0.0
	column.anchor_bottom = 1.0
	column.offset_top = margin_vert
	column.offset_bottom = -margin_vert
	if _portrait:
		column.anchor_left = 0.0
		column.anchor_right = 1.0
		column.offset_left = margin_side
		column.offset_right = -margin_side
	else:
		column.anchor_left = LANDSCAPE_COLUMN_LEFT
		column.anchor_right = 1.0
		column.offset_left = 0.0
		column.offset_right = -margin_side

	var column_width: float = view.x - margin_side
	if _portrait:
		column_width = view.x - margin_side * 2.0
	else:
		column_width = view.x * (1.0 - LANDSCAPE_COLUMN_LEFT) - margin_side

	column.add_child(_build_title_block(maxf(column_width, UIKit.px(180.0))))
	# The gap that keeps the title at the top and the actions at the bottom. On a tall phone
	# it is where the two children stand; on a desktop it is simply breathing room.
	_spacer = UIKit.spacer(0.0, true)
	column.add_child(_spacer)

	_play_button = _build_play_button()
	column.add_child(_play_button)
	return column


## The landing-page logo, built from live UI shapes rather than a wooden sign.
##
## Three stacked layers give it soft depth: a rounded sky-blue card with a cream rim and a
## violet drop shadow, a coral name pill for MAGLAMBING, and WORD QUEST in the display face
## with a soft violet outline. Two small gold stars flank the main title and the subtitle
## sits under it at roughly a quarter of its size, so the hierarchy reads exactly as the
## branding asks: WORD QUEST first, MAGLAMBING clearly visible, mission line secondary.
##
## Each line is sized with ArtLibrary.fit_font_size against the width the column can spare,
## so nothing can be clipped at 854x480, on a portrait phone, or on a wide desktop.
func _build_title_block(width: float) -> Control:
	var card: PanelContainer = PanelContainer.new()
	card.name = "LogoCard"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var card_style: StyleBoxFlat = StyleBoxFlat.new()
	card_style.bg_color = COLOR_SKY
	card_style.set_border_width_all(maxi(3, int(round(UIKit.px(LOGO_BORDER)))))
	card_style.border_color = COLOR_CREAM
	card_style.set_corner_radius_all(int(round(UIKit.px(LOGO_RADIUS))))
	card_style.content_margin_left = UIKit.px(LOGO_PADDING_H)
	card_style.content_margin_right = UIKit.px(LOGO_PADDING_H)
	card_style.content_margin_top = UIKit.px(LOGO_PADDING_V)
	card_style.content_margin_bottom = UIKit.px(LOGO_PADDING_V)
	card_style.shadow_color = Color(COLOR_INK.r, COLOR_INK.g, COLOR_INK.b, 0.30)
	card_style.shadow_size = int(round(UIKit.px(12.0)))
	card_style.shadow_offset = Vector2(0.0, UIKit.px(6.0))
	card.add_theme_stylebox_override("panel", card_style)

	var stack: VBoxContainer = VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	card.add_child(stack)

	stack.add_child(_build_brand_pill())

	var star_edge: float = UIKit.px(LOGO_STAR)
	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", int(round(UIKit.px(9.0))))
	stack.add_child(title_row)
	title_row.add_child(_logo_star(star_edge))

	var title_width: float = maxf(
		width - UIKit.px(LOGO_PADDING_H * 2.0 + LOGO_BORDER * 2.0 + 26.0) - star_edge * 2.0,
		UIKit.px(150.0))
	title_row.add_child(_title_label(
		TITLE_TEXT, COLOR_YELLOW, title_width, UIKit.sfont(66), UIKit.sfont(26), 0.09,
		COLOR_INK, Color(COLOR_INK.r, COLOR_INK.g, COLOR_INK.b, 0.45)))
	title_row.add_child(_logo_star(star_edge))

	var subtitle_width: float = maxf(
		width - UIKit.px(LOGO_PADDING_H * 2.0 + LOGO_BORDER * 2.0 + 12.0),
		UIKit.px(150.0))
	stack.add_child(_title_label(
		SUBTITLE_TEXT, COLOR_CREAM, subtitle_width, UIKit.sfont(16), UIKit.sfont(12), 0.12,
		COLOR_PURPLE, Color(COLOR_INK.r, COLOR_INK.g, COLOR_INK.b, 0.35)))
	return card


## Coral name pill above the main title. Its corner radius is half its own height, so it
## stays a capsule at every scale; the height is fixed with a minimum size for the same
## reason rather than being left to whatever the label happens to measure.
func _build_brand_pill() -> Control:
	var pill: PanelContainer = PanelContainer.new()
	pill.name = "BrandPill"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var height: float = (float(UIKit.sfont(22)) * 1.4 + UIKit.px(10.0))
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = COLOR_CORAL
	style.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	style.border_color = COLOR_CREAM
	style.set_corner_radius_all(int(round(height * 0.48)))
	style.content_margin_left = UIKit.px(24.0)
	style.content_margin_right = UIKit.px(24.0)
	style.content_margin_top = UIKit.px(4.0)
	style.content_margin_bottom = UIKit.px(6.0)
	style.shadow_color = Color(0.52, 0.18, 0.14, 0.30)
	style.shadow_size = int(round(UIKit.px(4.0)))
	style.shadow_offset = Vector2(0.0, UIKit.px(3.0))
	pill.add_theme_stylebox_override("panel", style)
	pill.custom_minimum_size = Vector2(0.0, height)

	var label: Label = UIKit.display_label(BRAND_TEXT, 22, COLOR_CREAM)
	# The display helper keeps a dark outline for light ink; this replaces its brown with the
	# pill's own deeper coral so the name reads as part of the badge.
	label.add_theme_color_override("font_outline_color", Color(0.58, 0.19, 0.14))
	label.add_theme_constant_override(
		"outline_size", maxi(2, int(round(UIKit.px(2.0)))))
	pill.add_child(label)
	return pill


## One small gold star flanking the main title. Reuses the project's star artwork, and
## ignores the mouse so decoration can never sit between a tap and a control.
func _logo_star(edge: float) -> TextureRect:
	var star: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR, Vector2(edge, edge))
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return star


## One line of the logo: display face, a soft thin outline in the caller's ink, and a drop
## shadow beneath it, shrunk until it fits `max_width`.
func _title_label(text: String, colour: Color, max_width: float, start_size: int,
		floor_size: int, outline_ratio: float, outline_colour: Color,
		shadow_colour: Color) -> Label:
	var font: Font = UIKit.font_display_face()
	var size: int = ArtLibrary.fit_font_size(font, text, max_width, start_size, floor_size)
	var label: Label = Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.clip_text = false
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", colour)
	label.add_theme_color_override("font_outline_color", outline_colour)
	# Proportional to the fitted size, so the outline stays a cartoon edge at 96px on a
	# desktop and a hairline at 27px on a small phone instead of swallowing the letters.
	label.add_theme_constant_override(
		"outline_size", maxi(3, int(round(float(size) * outline_ratio))))
	label.add_theme_color_override("font_shadow_color", shadow_colour)
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override(
		"shadow_offset_y", maxi(1, int(round(UIKit.px(4.0)))))
	label.add_theme_constant_override(
		"shadow_outline_size", maxi(1, int(round(UIKit.px(2.0)))))
	return label


## The primary action: a bright green rounded board with a glossy highlight, a cream play
## triangle and soft green depth. Drawn with StyleBoxFlat rather than the shared hub art so
## the button matches the new logo's rounded, outline-light look instead of carrying the old
## heavy dark contour. Its height grows to its own content on a small window so the two
## lines of type can never be squeezed.
func _build_play_button() -> Button:
	var play_size: int = UIKit.sfont(42)
	var hint_size: int = UIKit.sfont(16)
	var content_height: float = (
		float(play_size) * 1.25 + float(hint_size) * 1.45 + UIKit.px(20.0))

	var button: Button = Button.new()
	button.name = "PlayButton"
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(
		0.0, maxf(UIKit.px(PLAY_HEIGHT), content_height))
	_apply_play_styles(button)

	# Gloss strip across the top third. A child of the Button, so it is freed with it, and
	# MOUSE_FILTER_IGNORE, so it can never sit between a tap and the button.
	var gloss: Panel = Panel.new()
	gloss.name = "Gloss"
	gloss.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gloss.anchor_left = 0.07
	gloss.anchor_top = 0.12
	gloss.anchor_right = 0.93
	gloss.anchor_bottom = 0.44
	gloss.offset_left = 0.0
	gloss.offset_top = 0.0
	gloss.offset_right = 0.0
	gloss.offset_bottom = 0.0
	var gloss_style: StyleBoxFlat = StyleBoxFlat.new()
	gloss_style.bg_color = Color(1.0, 1.0, 1.0, 0.22)
	gloss_style.set_corner_radius_all(int(round(UIKit.px(18.0))))
	gloss.add_theme_stylebox_override("panel", gloss_style)
	button.add_child(gloss)

	var center: CenterContainer = CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(center)
	button.add_child(center)

	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	center.add_child(row)

	var glyph: PlayGlyph = PlayGlyph.new()
	glyph.custom_minimum_size = Vector2(UIKit.px(PLAY_GLYPH), UIKit.px(PLAY_GLYPH))
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(glyph)

	var stack: VBoxContainer = VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 0)
	row.add_child(stack)

	var play_label: Label = UIKit.display_label(PLAY_TEXT, 42, COLOR_CREAM)
	play_label.add_theme_color_override("font_outline_color", COLOR_GREEN_DEEP)
	stack.add_child(play_label)

	var hint: Label = UIKit.body_medium_label(PLAY_HINT_TEXT, 16, false)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", Color(0.94, 1.0, 0.90))
	hint.add_theme_color_override("font_outline_color", COLOR_GREEN_DEEP)
	stack.add_child(hint)

	button.pressed.connect(_on_play_pressed)
	PressFeedback.attach(button, int(round(UIKit.px(PLAY_RADIUS))))
	return button


## Green button states. A held button on a touchscreen is drawn from "hover_pressed", not
## "pressed", so that key exists too. Hover lifts the fill and the shadow; press sinks the
## shadow, which is the depth cue without any heavy border. Focus is an empty box because
## PressFeedback draws the gold ring itself.
func _apply_play_styles(button: Button) -> void:
	button.add_theme_stylebox_override("normal", _play_box(COLOR_GREEN, 10.0, 5.0))
	button.add_theme_stylebox_override("hover", _play_box(COLOR_GREEN_LIGHT, 12.0, 6.0))
	button.add_theme_stylebox_override("pressed", _play_box(COLOR_GREEN_PRESSED, 4.0, 2.0))
	button.add_theme_stylebox_override(
		"hover_pressed", _play_box(COLOR_GREEN_PRESSED, 4.0, 2.0))
	button.add_theme_stylebox_override(
		"disabled", _play_box(Color(0.62, 0.72, 0.60), 3.0, 2.0))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _play_box(fill: Color, shadow_size: float, shadow_offset: float) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = fill
	style.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	style.border_color = Color(0.62, 0.93, 0.66)
	style.set_corner_radius_all(int(round(UIKit.px(PLAY_RADIUS))))
	style.content_margin_left = UIKit.px(20.0)
	style.content_margin_right = UIKit.px(20.0)
	style.content_margin_top = UIKit.px(10.0)
	style.content_margin_bottom = UIKit.px(10.0)
	style.shadow_color = Color(0.10, 0.34, 0.16, 0.38)
	style.shadow_size = int(round(UIKit.px(shadow_size)))
	style.shadow_offset = Vector2(0.0, UIKit.px(shadow_offset))
	return style


## A rotation or a window resize changes the mode and/or the scale, so the column is rebuilt
## from the new numbers instead of being stretched away from its authored sizes.
func _on_viewport_resized() -> void:
	if not is_inside_tree():
		return
	_rebuild()


func _animate_in() -> void:
	if _ui == null:
		return
	_ui.modulate.a = 0.0
	var tween: Tween = create_tween()
	tween.tween_property(_ui, "modulate:a", 1.0, 0.30)


# =============================================================================
# Live 3D village
# =============================================================================

## Builds the village after this screen's own first frame has painted.
##
## Instancing VillageWorld costs roughly a second of main-thread work, so paying it inside
## _ready() would delay the very first screen of the game. A one-shot Timer child means
## leaving the title screen inside that window frees the coroutine with it.
func _start_world() -> void:
	if DisplayServer.get_name() == "headless" or Engine.is_editor_hint():
		return
	var timer: Timer = Timer.new()
	timer.one_shot = true
	timer.wait_time = 0.05
	add_child(timer)
	timer.start()
	await timer.timeout
	if not is_inside_tree():
		return
	if SceneRouter.is_changing_scene():
		return
	_build_world()


## Adds the shared world as scenery, puts the two schoolchildren in it and frames them with
## a camera of its own.
##
## The scene's Player node is freed before the tree is entered, so no gameplay avatar is
## ever built; the world runs in `hub_mode`, which builds the terrain, lighting, road,
## buildings, trees and props while skipping the learner's input, HUD, markers and overlay.
## Both characters go through VillageWorld.configure_avatar -- the same function the
## village and the hub use -- so the uniforms, hair, cap, backpack and skirt are the
## production appearance rather than a second, drifting copy of it.
func _build_world() -> void:
	var packed: PackedScene = ResourceLoader.load(VILLAGE_WORLD_SCENE) as PackedScene
	if packed == null:
		push_warning("TitleScreen: '%s' failed to load; keeping the illustrated backdrop."
			% VILLAGE_WORLD_SCENE)
		return
	var world: Node = packed.instantiate()
	if not (world is Node3D):
		push_warning("TitleScreen: '%s' is not a Node3D world; keeping the illustration."
			% VILLAGE_WORLD_SCENE)
		if world != null:
			world.free()
		return

	var default_player: Node = world.get_node_or_null("Player")
	if default_player != null:
		default_player.free()
	world.set("hub_mode", true)
	add_child(world)
	_world = world as Node3D

	# The shared world authors two scenery NPCs down the road (VillageWorld._setup_npcs)
	# for the Adventure Map. This screen is a portrait of the two learners, so that whole
	# group -- figures, their blockers and their nameplates -- is hidden and stopped. It is
	# hidden rather than deleted: the buildings, trees, road and every other prop are left
	# exactly as the world built them, and no village code is touched.
	var npcs: Node = world.get_node_or_null("NPCs")
	if npcs != null:
		npcs.visible = false
		npcs.process_mode = Node.PROCESS_MODE_DISABLED

	# Both children stand on the same line of road, at the same ground level, shoulder to
	# shoulder. Their yaw is deliberately NOT set here: it is computed from the real camera
	# position in _face_the_camera(), because this camera is pushed sideways to keep the pair
	# in the open left of the screen, so "straight down the road" (yaw 0) is not "at the
	# player" -- it left both of them angled toward the side of the frame in the last render.
	_boy = _spawn_character("boy", Vector3(-JOIN_X, 0.0, 0.0))
	_girl = _spawn_character("girl", Vector3(JOIN_X, 0.0, 0.0))

	_camera = Camera3D.new()
	_camera.name = "TitleCamera"
	_camera.fov = CAMERA_FOV
	_camera.near = 0.05
	_camera.far = 400.0
	world.add_child(_camera)
	# Set after the world's own CameraRig has resolved its pose in _ready(), so this is the
	# camera the viewport renders from.
	_camera.current = true
	_frame_camera()

	# Cross-dissolve the fallback layer away to reveal the live village.
	#
	# THIS FADE IS THE RENDERING FIX. 2D canvas items draw over 3D in the same viewport, so
	# the Backdrop node's opaque sky-blue fill -- the colour the very first frame needs --
	# sat on top of the entire village. Fading only the illustration inside it hid the art
	# and left the opaque rect in place, which is why the screen showed flat blue with no
	# village and no children. Tweening the layer's own modulate fades the rect AND the art
	# together, so what is left in front of the renderer is nothing but the live world.
	if backdrop != null and is_instance_valid(backdrop):
		var fade: Tween = create_tween()
		fade.tween_property(backdrop, "modulate:a", 0.0, 0.45)
		fade.tween_callback(backdrop.hide)


## One decorative child. Control stays off: these are display figures, so they idle in place
## with no steering, gravity or gait analysis, exactly like the hub's showcase.
func _spawn_character(character_id: String, pos: Vector3) -> Player3D:
	var avatar: Player3D = Player3D.new()
	# Configure before adding so _ready() builds the correct model, skin and scale.
	VillageWorld.configure_avatar(avatar, character_id)
	avatar.control_enabled = false
	avatar.face_movement = false
	avatar.simulate_physics = false
	avatar.analyze_gait = false
	avatar.position = pos
	_world.add_child(avatar)
	return avatar


## Points the 3D camera so both children are fully in frame.
##
## Landscape: the pair is framed into the left of the screen, shifted by a fraction of the
## visible width so the menu column never covers them. Portrait: the pair is centred, and
## the camera pulls back until the narrower visible width can hold them both, which is what
## keeps them whole on a tall phone.
func _frame_camera() -> void:
	if _camera == null or not is_instance_valid(_camera):
		return
	var view: Vector2 = _layout_size()
	var aspect: float = maxf(view.x / maxf(view.y, 1.0), 0.30)
	var fill: float = PORTRAIT_FILL if _portrait else LANDSCAPE_FILL
	var visible_height: float = STAGE_WORLD_HEIGHT / fill
	var tan_v: float = tan(deg_to_rad(CAMERA_FOV * 0.5))
	var distance: float = visible_height / (2.0 * tan_v)

	var span: float = JOIN_X * 2.0 + 1.05
	var visible_width: float = 2.0 * distance * tan_v * aspect
	if visible_width < span:
		distance *= span / visible_width
		visible_width = 2.0 * distance * tan_v * aspect

	var shift: float = 0.0 if _portrait else visible_width * LANDSCAPE_SHIFT
	_camera.position = Vector3(shift, STAGE_CENTER_Y + 0.2, distance)
	_camera.rotation_degrees = Vector3(-CAMERA_TILT_DEG, 0.0, 0.0)
	# The camera pose has just changed (first build, rotation, or resize), so the children
	# are re-aimed at the lens afterwards. This is the only place their yaw is decided.
	_face_the_camera()


## Turns both children so they look straight into the lens.
##
## THE MODEL'S FORWARD IS +Z AT YAW 0, and the previous pass assumed that was enough. It is
## not, because this screen does not view the pair down the world -Z axis: the camera is
## pushed sideways by LANDSCAPE_SHIFT (and, on a wide window, sits ~1.3 m to their +X side),
## so the line of sight from the lens to each child is 10-22 degrees off their face. Seen
## from that angle a child whose yaw is 0 appears to look past the viewer, toward the side of
## the frame -- exactly the "slightly sideways" read in the last screenshot.
##
## Facing the player therefore means facing the CAMERA POSITION, not the world axis: the yaw
## whose forward (sin, cos) points at the lens. Because it is recomputed inside
## _frame_camera(), both children keep looking at the viewer on every aspect ratio, and in
## portrait the same maths turns them gently toward a centred lens.
func _face_the_camera() -> void:
	if _camera == null or not is_instance_valid(_camera):
		return
	for node: Node in [_boy, _girl]:
		var avatar: Player3D = node as Player3D
		if avatar == null or not is_instance_valid(avatar):
			continue
		var to_camera: Vector3 = _camera.global_position - avatar.global_position
		# Yaw only: the aim point's height must not pitch the character.
		avatar.rotation.y = atan2(to_camera.x, to_camera.z)


# =============================================================================
# Routes
# =============================================================================

## Unchanged from before this pass: the same faded transition into Character Select.
func _on_play_pressed() -> void:
	SceneRouter.goto_scene_faded(CHARACTER_SELECT_SCENE)


## The cream play triangle inside the PLAY button.
##
## Drawn rather than lettered or textured: the bundled display fonts do not all carry a
## U+25B6 play symbol, and a new image would be an asset this screen does not need. The soft
## white disc behind it reuses the same rounded-shape language as the logo's layers.
class PlayGlyph extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var width: float = size.x
		var height: float = size.y
		if width < 2.0 or height < 2.0:
			return
		var disc: float = minf(width, height)
		draw_circle(
			Vector2(width * 0.5, height * 0.5), disc * 0.5, Color(1.0, 1.0, 1.0, 0.20))
		var inset: float = disc * 0.28
		var middle: float = height * 0.5
		draw_colored_polygon(PackedVector2Array([
			Vector2(inset, middle - disc * 0.24),
			Vector2(width - inset, middle),
			Vector2(inset, middle + disc * 0.24),
		]), Color(1.0, 0.99, 0.94))

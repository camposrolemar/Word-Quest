extends Control
## PREVIEW / MOCKUP ONLY — NOT THE PRODUCTION TITLE SCREEN.
##
## This scene composes a proposed Word Quest main menu from the project's existing free
## artwork so it can be reviewed as screenshots before TitleScreen.tscn or TitleScreen.gd
## are changed. It is deliberately a separate scene and script: nothing here is loaded by
## project.godot, SceneRouter, or any gameplay screen.
##
## Reused assets, all already in this repository:
##   assets/art/backgrounds/school_scene.svg   village/school backdrop
##   assets/art/ui/logo_sign.svg               carved title plank + foliage
##   assets/art/ui/subtitle_plaque.svg         cream subtitle board
##   assets/art/ui/hub_button_green.svg        primary button face
##   assets/art/ui/hub_button_cream.svg        secondary button face
##   assets/art/ui/foliage_sprig.svg           corner foliage
##   assets/art/ui/starburst.svg               warm gold rays behind the title
##   assets/art/ui/star.svg                     gold star
##   assets/art/ui/menu_icon_settings.svg      Settings icon
##   assets/art/ui/menu_icon_credits.svg       Credits icon
##   assets/art/characters/title_boy.svg       left hero figure
##   assets/art/characters/title_girl.svg      right hero figure
##   assets/fonts/Fredoka-Variable.ttf         SIL Open Font License (OFL-Fredoka.txt)
##   assets/fonts/Nunito-Variable.ttf          SIL Open Font License (OFL-Nunito.txt)
##
## Layout is anchor-based and sized through UIKit, so it is intended to hold together at
## 1280x720 and 854x480. The preview wires its buttons to the same destinations as the real
## screen, but it never reads or writes SaveSystem/GameState.

const TITLE_TEXT: String = "WORD QUEST"
const SUBTITLE_TEXT: String = "SECRET SENTENCE MISSION"
const PLAY_TEXT: String = "PLAY"
const PLAY_HINT_TEXT: String = "START YOUR ADVENTURE"

const TITLE_SIGN_SIZE: Vector2 = Vector2(700.0, 367.5)
const SUBTITLE_SIZE: Vector2 = Vector2(600.0, 131.0)
const SUBTITLE_TOP: float = 300.0
const CHARACTER_HEIGHT: float = 470.0

const CHARACTER_SELECT_SCENE: String = "res://scenes/ui/CharacterSelect.tscn"
const SETTINGS_SCENE: String = "res://scenes/ui/SettingsScreen.tscn"
const CREDITS_SCENE: String = "res://scenes/ui/CreditsScreen.tscn"

var _title_block: Control = null
var _actions: Control = null


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)

	add_child(_build_backdrop())
	add_child(_build_rays())
	add_child(_build_characters())
	add_child(_build_title_block())
	_actions = _build_actions()
	add_child(_actions)
	add_child(_build_foreground())

	_animate_in()


# =============================================================================
# Backdrop
# =============================================================================

## The composed school scene is already the title world used by the Player Hub. A warm
## wash and the hub's soft vignette keep the cream and green controls readable without
## hiding the village.
func _build_backdrop() -> Control:
	var host: Control = Control.new()
	host.name = "PreviewBackdrop"
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(host)

	var art: TextureRect = TextureRect.new()
	art.texture = ArtLibrary.BG_SCHOOL
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(art)
	host.add_child(art)

	var vignette: TextureRect = TextureRect.new()
	vignette.texture = ArtLibrary.UI_HUB_VIGNETTE
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(vignette)
	host.add_child(vignette)

	var wash: ColorRect = ColorRect.new()
	wash.color = Color(1.0, 0.96, 0.82, 0.09)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(wash)
	host.add_child(wash)
	return host


## The two title-screen children frame the menu instead of being cropped into it. They sit
## behind the sign and the buttons, so the controls always stay fully readable.
func _build_characters() -> Control:
	var host: Control = Control.new()
	host.name = "PreviewCharacters"
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(host)
	host.add_child(_character(ArtLibrary.TITLE_BOY, 0.035, false))
	host.add_child(_character(ArtLibrary.TITLE_GIRL, 0.710, true))
	return host


func _character(texture: Texture2D, left_anchor: float, flipped: bool) -> TextureRect:
	var width: float = UIKit.px(CHARACTER_HEIGHT * 320.0 / 520.0)
	var height: float = UIKit.px(CHARACTER_HEIGHT)
	var figure: TextureRect = TextureRect.new()
	figure.texture = texture
	figure.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	figure.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	figure.flip_h = flipped
	figure.mouse_filter = Control.MOUSE_FILTER_IGNORE
	figure.anchor_left = left_anchor
	figure.anchor_top = 1.0
	figure.anchor_right = left_anchor
	figure.anchor_bottom = 1.0
	figure.offset_left = 0.0
	figure.offset_top = -height
	figure.offset_right = width
	figure.offset_bottom = 0.0
	return figure


## Gold rays behind the sign, kept faint so the village still reads as the setting.
func _build_rays() -> Control:
	var host: Control = Control.new()
	host.name = "PreviewRays"
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(host)

	var burst: TextureRect = TextureRect.new()
	burst.texture = ArtLibrary.UI_STARBURST
	burst.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	burst.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	burst.modulate = Color(1.0, 0.94, 0.60, 0.30)
	burst.mouse_filter = Control.MOUSE_FILTER_IGNORE
	burst.anchor_left = 0.5
	burst.anchor_right = 0.5
	burst.anchor_top = 0.0
	burst.anchor_bottom = 0.0
	var side: float = UIKit.px(360.0)
	burst.offset_left = -side
	burst.offset_right = side
	burst.offset_top = -UIKit.px(110.0)
	burst.offset_bottom = UIKit.px(610.0)
	host.add_child(burst)
	return host


# =============================================================================
# Title
# =============================================================================

## The wordmark and subtitle are live labels over the project's existing carved plank and
## cream plaque. Keeping the type live is what lets the same composition fit at both
## review sizes without baking a second set of art.
func _build_title_block() -> Control:
	_title_block = Control.new()
	_title_block.name = "PreviewTitleBlock"
	_title_block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_block.anchor_left = 0.5
	_title_block.anchor_right = 0.5
	_title_block.anchor_top = 0.0
	_title_block.anchor_bottom = 0.0
	var half_width: float = UIKit.px(TITLE_SIGN_SIZE.x) * 0.5
	_title_block.offset_left = -half_width
	_title_block.offset_right = half_width
	_title_block.offset_top = UIKit.px(8.0)
	_title_block.offset_bottom = UIKit.px(8.0 + SUBTITLE_TOP + SUBTITLE_SIZE.y)

	var sign_size: Vector2 = UIKit.svec(TITLE_SIGN_SIZE)
	var sign: TextureRect = TextureRect.new()
	sign.texture = ArtLibrary.UI_LOGO_SIGN
	sign.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sign.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign.size = sign_size
	_title_block.add_child(sign)

	var inner: Rect2 = ArtLibrary.logo_inner_rect(Rect2(Vector2.ZERO, sign_size))
	var title_label: Label = _fitted_label(
		TITLE_TEXT, UIKit.font_display_face(), inner.size, 96, 44)
	title_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.78))
	title_label.add_theme_color_override("font_outline_color", UITheme.COLOR_WOOD_DARKEST)
	title_label.add_theme_constant_override("outline_size", maxi(7, int(UIKit.px(10.0))))
	title_label.add_theme_color_override("font_shadow_color", Color(0.12, 0.06, 0.02, 0.55))
	title_label.add_theme_constant_override("shadow_offset_x", 0)
	title_label.add_theme_constant_override("shadow_offset_y", maxi(2, int(UIKit.px(5.0))))
	title_label.add_theme_constant_override("shadow_outline_size", maxi(1, int(UIKit.px(2.0))))
	title_label.position = inner.position
	title_label.size = inner.size
	_title_block.add_child(title_label)

	var plaque: TextureRect = TextureRect.new()
	plaque.texture = ArtLibrary.UI_SUBTITLE_PLAQUE
	plaque.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plaque.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plaque_size: Vector2 = UIKit.svec(SUBTITLE_SIZE)
	plaque.position = Vector2((sign_size.x - plaque_size.x) * 0.5, UIKit.px(SUBTITLE_TOP))
	plaque.size = plaque_size
	_title_block.add_child(plaque)

	var subtitle_label: Label = _fitted_label(
		SUBTITLE_TEXT, UIKit.font_display_face(),
		Vector2(plaque_size.x * 0.84, UIKit.px(52.0)), 30, 16)
	subtitle_label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_DARK)
	subtitle_label.add_theme_constant_override("outline_size", 0)
	subtitle_label.position = Vector2(plaque_size.x * 0.08, UIKit.px(18.0))
	subtitle_label.size = Vector2(plaque_size.x * 0.84, plaque_size.y - UIKit.px(26.0))
	plaque.add_child(subtitle_label)
	return _title_block


## Shared title-face loader for this preview. ArtLibrary exposes the same Fredoka weight
## through UIKit; calling UIKit keeps the preview aligned with the production screens.
func _fitted_label(text: String, font: Font, max_size: Vector2, start_size: int, min_size: int) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.clip_text = false
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", font)
	var fitted: int = ArtLibrary.fit_font_size_box(
		font, text, max_size, maxi(1, int(UIKit.px(float(start_size)))), maxi(1, int(UIKit.px(float(min_size)))))
	label.add_theme_font_size_override("font_size", fitted)
	return label


# =============================================================================
# Actions
# =============================================================================

func _build_actions() -> Control:
	var margin: MarginContainer = MarginContainer.new()
	margin.name = "PreviewActions"
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(margin)
	margin.add_theme_constant_override("margin_left", int(UIKit.safe_inset(1280.0)))
	margin.add_theme_constant_override("margin_right", int(UIKit.safe_inset(1280.0)))
	margin.add_theme_constant_override("margin_bottom", int(UIKit.px(40.0)))

	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_END
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(UIKit.px(16.0)))
	margin.add_child(column)

	column.add_child(_build_play_button())

	var secondary: HBoxContainer = HBoxContainer.new()
	secondary.alignment = BoxContainer.ALIGNMENT_CENTER
	secondary.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	secondary.add_theme_constant_override("separation", int(UIKit.px(18.0)))
	secondary.add_child(_build_secondary_button(
		"SETTINGS", ArtLibrary.UI_ICON_SETTINGS, _on_settings_pressed))
	secondary.add_child(_build_secondary_button(
		"CREDITS", ArtLibrary.UI_ICON_CREDITS, _on_credits_pressed))
	column.add_child(secondary)
	return margin


## Hero action. The green carved face carries a star and two lines of type, so PLAY is the
## unmistakable next step for a Grade 3 learner.
func _build_play_button() -> Button:
	var button: Button = Button.new()
	button.name = "PreviewPlayButton"
	button.custom_minimum_size = Vector2(UIKit.px(390.0), UIKit.px(118.0))
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_button_styles(button, ArtLibrary.hub_button_styles("primary"))

	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(margin)
	margin.add_theme_constant_override("margin_left", int(UIKit.px(26.0)))
	margin.add_theme_constant_override("margin_right", int(UIKit.px(26.0)))
	margin.add_theme_constant_override("margin_top", int(UIKit.px(10.0)))
	margin.add_theme_constant_override("margin_bottom", int(UIKit.px(10.0)))
	button.add_child(margin)

	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(UIKit.px(14.0)))
	margin.add_child(row)

	var star: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_STAR, Vector2(UIKit.px(54.0), UIKit.px(54.0)))
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(star)

	var text: VBoxContainer = VBoxContainer.new()
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation", int(UIKit.px(1.0)))
	row.add_child(text)

	var play_label: Label = UIKit.display_label(
		PLAY_TEXT, 44, Color(1.0, 0.98, 0.88))
	play_label.add_theme_color_override("font_outline_color", UITheme.COLOR_WOOD_DARKEST)
	play_label.add_theme_constant_override("outline_size", maxi(4, int(UIKit.px(7.0))))
	text.add_child(play_label)

	var hint: Label = UIKit.body_medium_label(PLAY_HINT_TEXT, 20, false)
	hint.add_theme_color_override("font_color", Color(0.93, 1.0, 0.86))
	hint.add_theme_color_override("font_outline_color", Color(0.12, 0.28, 0.07, 0.85))
	hint.add_theme_constant_override("outline_size", maxi(2, int(UIKit.px(3.0))))
	text.add_child(hint)

	button.pressed.connect(_on_play_pressed)
	PressFeedback.attach(button, int(UIKit.px(26.0)))
	return button


func _build_secondary_button(text: String, icon: Texture2D, action: Callable) -> Button:
	var button: Button = Button.new()
	button.custom_minimum_size = Vector2(UIKit.px(226.0), UIKit.px(88.0))
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_button_styles(button, ArtLibrary.hub_button_styles("secondary"))

	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(margin)
	margin.add_theme_constant_override("margin_left", int(UIKit.px(20.0)))
	margin.add_theme_constant_override("margin_right", int(UIKit.px(20.0)))
	margin.add_theme_constant_override("margin_top", int(UIKit.px(8.0)))
	margin.add_theme_constant_override("margin_bottom", int(UIKit.px(8.0)))
	button.add_child(margin)

	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(UIKit.px(9.0)))
	margin.add_child(row)

	var glyph: TextureRect = ArtLibrary.sprite(
		icon, Vector2(UIKit.px(34.0), UIKit.px(34.0)))
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(glyph)

	var label: Label = UIKit.display_label(text, 20, UITheme.COLOR_TEXT_DARK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)

	button.pressed.connect(action)
	PressFeedback.attach(button, int(UIKit.px(22.0)))
	return button


func _apply_button_styles(button: Button, styles: Dictionary) -> void:
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		if styles.has(state):
			button.add_theme_stylebox_override(state, styles[state])
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


# =============================================================================
# Foreground foliage
# =============================================================================

## Sprigs frame the page and echo the foliage already carved into the title sign. They are
## decorative only and never cover a control.
func _build_foreground() -> Control:
	var host: Control = Control.new()
	host.name = "PreviewForeground"
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(host)

	host.add_child(_sprig(Vector2(0.0, 0.0), Vector2(-38.0, -26.0), Vector2(250.0, 125.0), false))
	host.add_child(_sprig(Vector2(1.0, 0.0), Vector2(-212.0, -26.0), Vector2(250.0, 125.0), true))
	host.add_child(_sprig(Vector2(0.0, 1.0), Vector2(-46.0, -104.0), Vector2(300.0, 150.0), false))
	host.add_child(_sprig(Vector2(1.0, 1.0), Vector2(-254.0, -104.0), Vector2(300.0, 150.0), true))

	var left_star: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_STAR, Vector2(UIKit.px(26.0), UIKit.px(26.0)))
	left_star.anchor_left = 0.16
	left_star.anchor_top = 0.31
	left_star.anchor_right = 0.16
	left_star.anchor_bottom = 0.31
	left_star.offset_left = -UIKit.px(13.0)
	left_star.offset_top = -UIKit.px(13.0)
	left_star.offset_right = UIKit.px(13.0)
	left_star.offset_bottom = UIKit.px(13.0)
	left_star.modulate = Color(1.0, 0.95, 0.62, 0.92)
	host.add_child(left_star)

	var right_star: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_STAR, Vector2(UIKit.px(20.0), UIKit.px(20.0)))
	right_star.anchor_left = 0.84
	right_star.anchor_top = 0.38
	right_star.anchor_right = 0.84
	right_star.anchor_bottom = 0.38
	right_star.offset_left = -UIKit.px(10.0)
	right_star.offset_top = -UIKit.px(10.0)
	right_star.offset_right = UIKit.px(10.0)
	right_star.offset_bottom = UIKit.px(10.0)
	right_star.modulate = Color(1.0, 0.95, 0.62, 0.86)
	host.add_child(right_star)
	return host


func _sprig(anchor: Vector2, offset: Vector2, size: Vector2, flipped: bool) -> TextureRect:
	var sprig: TextureRect = TextureRect.new()
	sprig.texture = ArtLibrary.UI_FOLIAGE
	sprig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprig.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprig.flip_h = flipped
	sprig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sprig.anchor_left = anchor.x
	sprig.anchor_top = anchor.y
	sprig.anchor_right = anchor.x
	sprig.anchor_bottom = anchor.y
	var scaled_size: Vector2 = UIKit.svec(size)
	sprig.offset_left = UIKit.px(offset.x)
	sprig.offset_top = UIKit.px(offset.y)
	sprig.offset_right = UIKit.px(offset.x) + scaled_size.x
	sprig.offset_bottom = UIKit.px(offset.y) + scaled_size.y
	return sprig


# =============================================================================
# Preview behaviour
# =============================================================================

func _animate_in() -> void:
	if _title_block != null:
		_title_block.modulate.a = 0.0
		var title_tween: Tween = create_tween()
		title_tween.tween_property(_title_block, "modulate:a", 1.0, 0.28)
	if _actions != null:
		_actions.modulate.a = 0.0
		var action_tween: Tween = create_tween()
		action_tween.tween_interval(0.12)
		action_tween.tween_property(_actions, "modulate:a", 1.0, 0.28)


## Preview-only navigation. Same destinations as the live screen, so a reviewer can check
## that the proposed composition keeps the menu routes intact without touching production
## files or saved progress.
func _on_play_pressed() -> void:
	SceneRouter.goto_scene(CHARACTER_SELECT_SCENE)


func _on_settings_pressed() -> void:
	SceneRouter.goto_scene(SETTINGS_SCENE)


func _on_credits_pressed() -> void:
	SceneRouter.goto_scene(CREDITS_SCENE)

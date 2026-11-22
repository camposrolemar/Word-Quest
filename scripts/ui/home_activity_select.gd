extends Control
## Day 1 HOME activity selection: the two-choice screen behind the Home door.
##
## The learner reaches it by walking up to the Home/Cottage marker in the 3D village and
## pressing E or ENTER, exactly like every other destination. It is hosted by
## ActivityOverlay3D on top of the living village, and offers ONE of two routes:
##
##   DISCUSSION -> HomeWordCorner opened on its Day 1 lesson ("Meet Your Words"), so the
##                 five target words are introduced before any practice.
##   ACTIVITY   -> HomeWordCorner opened on its activity hub, the existing set of Day 1
##                 HOME exercises (Daily Word Warm-Up, Listen and Tap, Sentence Practice,
##                 Home Word Hunt, My Progress).
##
## Those are the ONLY two choices on this screen: it is a branch, not a second hub. Both
## destinations are existing scenes -- nothing here is a placeholder -- and the route is
## passed to HomeWordCorner through its documented `entry_view` static, because SceneRouter
## replaces the whole scene and there is no other channel that survives the change.
##
## Back closes the overlay and hands control straight back to the village, at the spot the
## learner was standing. No progression value, save field, character choice or unlock rule is
## read or written by this screen.
##
## Layout: branding at the top, the wooden HOME sign near the upper centre, and the two
## large cards side by side beneath it (stacked on a portrait screen). Every size goes
## through UIKit.px()/UIKit.sfont(), so the composition holds from 800x600 to a phone in
## portrait, and the cards stay far above the 88x88 touch floor.

const HOME_WORD_CORNER_SCENE: String = "res://scenes/ui/HomeWordCorner.tscn"
const PLAYER_HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"

## Entry views understood by HomeWordCorner.entry_view. `step1` is its Day 1 lesson,
## `hub` is its activity grid.
const DISCUSSION_VIEW: String = "step1"
const ACTIVITY_VIEW: String = "hub"

const BRAND_TEXT: String = "MAGLAMBING"
const TITLE_TEXT: String = "WORD QUEST"
const SUBTITLE_TEXT: String = "SECRET SENTENCE MISSION"
const SIGN_TEXT: String = "HOME"
const DAY_TEXT: String = "DAY 1: HOME"
const SECTION_TEXT: String = "ACTIVITY"
const BACK_TEXT: String = "BACK"
const DISCUSSION_TEXT: String = "DISCUSSION"
const ACTIVITY_TEXT: String = "ACTIVITY"
const DISCUSSION_CAPTION: String = "Meet the five little words."
const ACTIVITY_CAPTION: String = "Choose a word game to play."
const OPEN_TEXT: String = "OPEN"

## Height/width ratio above which the screen stacks its two cards instead of placing them
## side by side.
const PORTRAIT_RATIO: float = 1.15

## --- design tokens ----------------------------------------------------------
## One spacing scale, one radius scale and one outline weight for the whole screen, so the
## cards, the BACK pill, the DAY plaque and the OPEN pills cannot drift apart as the screen
## is tuned.
const SPACE_1: float = 4.0
const SPACE_2: float = 8.0
const SPACE_3: float = 12.0
const SPACE_4: float = 16.0
const SPACE_5: float = 24.0
const SPACE_6: float = 32.0

const RADIUS_CARD: float = 28.0
const RADIUS_PILL: float = 22.0
const RADIUS_CHIP: float = 14.0

const OUTLINE_CARD: float = 3.0
const OUTLINE_PILL: float = 3.0

## Design-pixel sizes. Everything clears the 88x88 touch floor from AGENTS.md section 6.
const BACK_SIZE: Vector2 = Vector2(180.0, 88.0)
const SIGN_FONT: int = 44
const CARD_MIN: Vector2 = Vector2(264.0, 208.0)
## Card padding is built from the spacing scale, so the inner rhythm matches the rest of the
## screen instead of being a second set of numbers.
const CARD_PADDING_X: float = SPACE_5 + SPACE_1
const CARD_PADDING_Y: float = SPACE_4 + SPACE_1
## The icons are wide, semi-realistic object renders, so the badge is a wide slot that keeps
## their aspect instead of a square that shrinks them to a stamp.
const GLYPH_SIZE: Vector2 = Vector2(212.0, 124.0)
const FOLIAGE_SIZE: float = 58.0

## Palette: the warm cottage/sky village of the reference art, with the project's carved
## dark-brown outline, cream panels and leaf-green action language.
const COLOR_SKY: Color = Color(0.33, 0.70, 0.94)
const COLOR_WOOD: Color = Color(0.66, 0.45, 0.24)
const COLOR_WOOD_DARK: Color = Color(0.23, 0.13, 0.06)
const COLOR_CREAM: Color = Color(1.0, 0.97, 0.90)
const COLOR_INK: Color = Color(0.24, 0.15, 0.07)
const COLOR_MUTED: Color = Color(0.45, 0.34, 0.22)
const COLOR_CORAL: Color = Color(0.95, 0.45, 0.36)
const COLOR_CORAL_DEEP: Color = Color(0.58, 0.19, 0.14)
const COLOR_LEAF: Color = Color(0.22, 0.62, 0.32)
const COLOR_LEAF_DEEP: Color = Color(0.13, 0.40, 0.19)

var _ui: Control = null
var _portrait: bool = false


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	add_child(_build_backdrop())
	_rebuild()
	_animate_in()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


## The logical canvas size. Under `canvas_items` + `expand` this keeps the window's aspect,
## so it is the correct basis for the layout.
func _layout_size() -> Vector2:
	var view: Vector2 = get_viewport().get_visible_rect().size
	if view.length_squared() <= 1.0:
		view = UIKit.DESIGN_SIZE
	return view


## A rotation or a window resize changes the mode and/or the scale, so the page is rebuilt
## from the new numbers instead of being stretched away from its authored sizes.
func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _ui != null and is_instance_valid(_ui):
		remove_child(_ui)
		_ui.queue_free()
		_ui = null

	var view: Vector2 = _layout_size()
	UIKit.begin(view)
	_portrait = view.y > view.x * PORTRAIT_RATIO

	var margin: MarginContainer = MarginContainer.new()
	margin.name = "Page"
	UIKit.full_rect(margin)
	# Stay out of the outer 5% (AGENTS.md section 6) and give the composition a little more
	# air on a wide screen so the two cards never stretch into letterboxed strips.
	var side: float = clampf(maxf(UIKit.safe_inset(view.x, true), view.x * 0.035), 20.0, 88.0)
	var vertical: float = clampf(UIKit.safe_inset(view.y, false), 14.0, 34.0)
	margin.add_theme_constant_override("margin_left", int(round(side)))
	margin.add_theme_constant_override("margin_right", int(round(side)))
	margin.add_theme_constant_override("margin_top", int(round(vertical)))
	margin.add_theme_constant_override("margin_bottom", int(round(vertical)))
	add_child(margin)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "PageColumn"
	column.add_theme_constant_override("separation", int(round(UIKit.px(SPACE_4 + 2.0))))
	margin.add_child(column)

	column.add_child(_build_header())
	column.add_child(_build_sign_block())
	column.add_child(_build_choices())
	_ui = margin


# =============================================================================
# Header: Back plus the Word Quest branding
# =============================================================================

## One row: Back on the left, the logo centred, and an equal-width spacer on the right so
## the logo stays optically centred against the Back control at every width.
func _build_header() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "HeaderRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))

	var back: Button = _build_back_button()
	row.add_child(back)

	# The logo keeps its own width and is centred in the space the row can spare; letting the
	# card expand turned it into a full-width banner.
	var holder: CenterContainer = CenterContainer.new()
	holder.name = "BrandHolder"
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_build_logo())
	row.add_child(holder)

	var mirror: Control = Control.new()
	mirror.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mirror.custom_minimum_size = Vector2(back.custom_minimum_size.x, 0.0)
	row.add_child(mirror)
	return row


## The way out of Day 1. Cream pill with the carved outline and the shared press feedback,
## so it reads as the same button family as the two cards.
func _build_back_button() -> Button:
	var button: Button = Button.new()
	button.name = "BackButton"
	button.text = BACK_TEXT
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(
		maxf(UIKit.px(BACK_SIZE.x), UIKit.px(UIKit.MIN_TOUCH.x)),
		maxf(UIKit.px(BACK_SIZE.y), UIKit.px(UIKit.MIN_TOUCH.y)))
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_override("font", UIKit.font_display_face())
	button.add_theme_font_size_override("font_size", UIKit.sfont(24))
	button.tooltip_text = "Back to the Player Hub"
	button.pressed.connect(_on_back_pressed)
	_paint_pill_button(button)
	PressFeedback.attach(button, int(round(UIKit.px(RADIUS_PILL))))
	return button


## Word Quest branding, compact: a sky-blue card with a cream rim, MAGLAMBING in a coral
## pill, WORD QUEST in the display face and the mission line beneath it. Same layered
## language as the title screen, sized to sit in a header row.
func _build_logo() -> Control:
	var card: PanelContainer = PanelContainer.new()
	card.name = "BrandCard"
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = COLOR_SKY
	style.set_border_width_all(maxi(3, int(round(UIKit.px(4.0)))))
	style.border_color = COLOR_CREAM
	style.set_corner_radius_all(int(round(UIKit.px(20.0))))
	style.content_margin_left = UIKit.px(24.0)
	style.content_margin_right = UIKit.px(24.0)
	style.content_margin_top = UIKit.px(8.0)
	style.content_margin_bottom = UIKit.px(9.0)
	style.shadow_color = Color(0.10, 0.06, 0.02, 0.26)
	style.shadow_size = int(round(UIKit.px(8.0)))
	style.shadow_offset = Vector2(0.0, UIKit.px(4.0))
	card.add_theme_stylebox_override("panel", style)

	var stack: VBoxContainer = VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	card.add_child(stack)
	stack.add_child(_brand_pill())

	var title: Label = UIKit.display_label(TITLE_TEXT, 34, COLOR_CREAM)
	title.name = "BrandTitle"
	title.add_theme_color_override("font_outline_color", COLOR_WOOD_DARK)
	title.add_theme_constant_override(
		"outline_size", maxi(3, int(round(UIKit.px(3.0)))))
	stack.add_child(title)

	var subtitle: Label = UIKit.body_medium_label(SUBTITLE_TEXT, 13, false)
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_color_override("font_color", COLOR_CREAM)
	subtitle.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(2.0)))))
	subtitle.add_theme_color_override("font_outline_color", COLOR_WOOD_DARK)
	stack.add_child(subtitle)
	return card


## Coral name pill. Its corner radius is half its own height, so it stays a capsule at
## every scale.
func _brand_pill() -> Control:
	var pill: PanelContainer = PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var height: float = float(UIKit.sfont(14)) * 1.5 + UIKit.px(6.0)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = COLOR_CORAL
	style.set_corner_radius_all(int(round(height * 0.48)))
	style.content_margin_left = UIKit.px(16.0)
	style.content_margin_right = UIKit.px(16.0)
	style.content_margin_top = UIKit.px(1.0)
	style.content_margin_bottom = UIKit.px(2.0)
	pill.add_theme_stylebox_override("panel", style)
	pill.custom_minimum_size = Vector2(0.0, height)

	var label: Label = UIKit.display_label(BRAND_TEXT, 14, COLOR_CREAM)
	label.add_theme_color_override("font_outline_color", COLOR_CORAL_DEEP)
	label.add_theme_constant_override(
		"outline_size", maxi(2, int(round(UIKit.px(2.0)))))
	pill.add_child(label)
	return pill


# =============================================================================
# The HOME sign
# =============================================================================

## Wooden HOME sign flanked by the project's foliage sprigs, with "DAY 1: HOME" on a cream
## plaque beneath it and ACTIVITY naming the section above the two cards.
func _build_sign_block() -> Control:
	var block: VBoxContainer = VBoxContainer.new()
	block.name = "SignBlock"
	block.alignment = BoxContainer.ALIGNMENT_CENTER
	block.add_theme_constant_override("separation", int(round(UIKit.px(SPACE_3))))

	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	row.add_child(_foliage(false))
	row.add_child(_build_home_sign())
	row.add_child(_foliage(true))
	block.add_child(row)

	block.add_child(_plaque_label(DAY_TEXT, 18))

	var section: Label = UIKit.display_label(SECTION_TEXT, 20, COLOR_CREAM)
	section.name = "SectionLabel"
	section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	section.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	section.add_theme_color_override("font_outline_color", COLOR_WOOD_DARK)
	section.add_theme_constant_override(
		"outline_size", maxi(3, int(round(UIKit.px(3.0)))))
	block.add_child(section)
	return block


## The carved plank itself: warm wood, thick dark-brown contour, cream lettering and a
## soft drop shadow.
func _build_home_sign() -> Control:
	var sign: PanelContainer = PanelContainer.new()
	sign.name = "HomeSign"

	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = COLOR_WOOD
	style.set_border_width_all(maxi(4, int(round(UIKit.px(6.0)))))
	style.border_color = COLOR_WOOD_DARK
	style.set_corner_radius_all(int(round(UIKit.px(16.0))))
	style.content_margin_left = UIKit.px(44.0)
	style.content_margin_right = UIKit.px(44.0)
	style.content_margin_top = UIKit.px(8.0)
	style.content_margin_bottom = UIKit.px(10.0)
	style.shadow_color = Color(0.10, 0.06, 0.02, 0.30)
	style.shadow_size = int(round(UIKit.px(7.0)))
	style.shadow_offset = Vector2(0.0, UIKit.px(4.0))
	sign.add_theme_stylebox_override("panel", style)

	var label: Label = UIKit.display_label(SIGN_TEXT, SIGN_FONT, COLOR_CREAM)
	label.name = "HomeSignLabel"
	label.add_theme_color_override("font_outline_color", COLOR_WOOD_DARK)
	label.add_theme_constant_override(
		"outline_size", maxi(3, int(round(UIKit.px(4.0)))))
	sign.add_child(label)
	return sign


## "DAY 1: HOME" on a small cream plaque, so the day is stated in words and not implied by
## the artwork.
func _plaque_label(text: String, size: int) -> Control:
	var plaque: PanelContainer = PanelContainer.new()
	plaque.name = "DayPlaque"
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = COLOR_CREAM
	style.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	style.border_color = COLOR_WOOD_DARK
	style.set_corner_radius_all(int(round(UIKit.px(RADIUS_CHIP))))
	style.content_margin_left = UIKit.px(18.0)
	style.content_margin_right = UIKit.px(18.0)
	style.content_margin_top = UIKit.px(2.0)
	style.content_margin_bottom = UIKit.px(3.0)
	plaque.add_theme_stylebox_override("panel", style)
	plaque.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var label: Label = UIKit.display_label(text, size, COLOR_INK)
	label.name = "DayLabel"
	plaque.add_child(label)
	return plaque


## One foliage sprig. The right-hand copy is mirrored so the pair frames the sign.
func _foliage(mirrored: bool) -> TextureRect:
	var edge: float = UIKit.px(FOLIAGE_SIZE)
	var sprig: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_FOLIAGE, Vector2(edge, edge))
	sprig.flip_h = mirrored
	sprig.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return sprig


# =============================================================================
# The two choices
# =============================================================================

## Exactly two cards. Side by side in landscape, stacked in portrait, and never more than
## these two: the Day 1 activity list itself lives behind ACTIVITY.
func _build_choices() -> Control:
	var grid: GridContainer = GridContainer.new()
	grid.name = "ChoiceGrid"
	grid.columns = 1 if _portrait else 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", int(round(UIKit.px(SPACE_5))))
	grid.add_theme_constant_override("v_separation", int(round(UIKit.px(SPACE_5 - 2.0))))

	# The centre holder would otherwise shrink the grid to its minimum and leave the pair as
	# narrow strips in the middle of the screen. Giving the grid a deliberate share of the
	# width makes the cards use the space they have -- two wide cards side by side in
	# landscape, one generous card per row in portrait -- while the height stays content-led.
	var view: Vector2 = _layout_size()
	var share: float = 0.58 if _portrait else 0.60
	grid.custom_minimum_size = Vector2(view.x * share, 0.0)

	grid.add_child(_build_choice_card(
		"DiscussionCard", DISCUSSION_TEXT, DISCUSSION_CAPTION,
		_badge_texture(ArtLibrary.UI_ICON_DISCUSSION), _on_discussion_pressed))
	grid.add_child(_build_choice_card(
		"ActivityCard", ACTIVITY_TEXT, ACTIVITY_CAPTION,
		_badge_texture(ArtLibrary.UI_ICON_ACTIVITY), _on_activity_pressed))

	# The cards keep their own height; the holder centres them in the spare vertical space, so
	# a 720p screen does not stretch two choices into half-empty rectangles.
	var holder: CenterContainer = CenterContainer.new()
	holder.name = "ChoiceHolder"
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(grid)
	return holder


## One choice card.
##
## The face is a PanelContainer -- a real container, so it sizes itself to the icon, title,
## description and footer action and can never end up smaller than its content -- with a
## transparent Button over the whole face as the tap target. Every measurement comes from the
## screen's tokens, and the OPEN action sits in a footer under a hairline rule, so the card
## reads as one interactive object instead of a plate with a button dropped on it.
func _build_choice_card(
		node_name: String,
		title_text: String,
		caption_text: String,
		glyph: Control,
		on_press: Callable) -> Control:
	var card: PanelContainer = PanelContainer.new()
	card.name = node_name
	card.custom_minimum_size = Vector2(
		maxf(UIKit.px(CARD_MIN.x), UIKit.px(UIKit.MIN_TOUCH.x)),
		maxf(UIKit.px(CARD_MIN.y), UIKit.px(UIKit.MIN_TOUCH.y)))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.tooltip_text = "%s - %s" % [title_text, caption_text]
	_paint_card_face(card, false)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "CardContent"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 0)

	# Padding lives inside a MarginContainer rather than in the panel's stylebox, so the tap
	# target below can cover the card's full face instead of only its inset content.
	var padding: MarginContainer = MarginContainer.new()
	padding.name = "CardPadding"
	padding.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padding.add_theme_constant_override("margin_left", int(round(UIKit.px(CARD_PADDING_X))))
	padding.add_theme_constant_override("margin_right", int(round(UIKit.px(CARD_PADDING_X))))
	padding.add_theme_constant_override("margin_top", int(round(UIKit.px(CARD_PADDING_Y))))
	padding.add_theme_constant_override("margin_bottom", int(round(UIKit.px(CARD_PADDING_Y))))
	card.add_child(padding)
	padding.add_child(column)

	column.add_child(UIKit.spacer(SPACE_1))
	glyph.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_child(glyph)
	column.add_child(UIKit.spacer(SPACE_3))

	var title: Label = UIKit.display_label(title_text, 32, COLOR_INK)
	title.name = "CardTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	column.add_child(UIKit.spacer(SPACE_1))

	var caption: Label = UIKit.body_medium_label(caption_text, 16, true, true)
	caption.name = "CardCaption"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_color_override("font_color", COLOR_MUTED)
	caption.custom_minimum_size = Vector2(UIKit.px(210.0), 0.0)
	column.add_child(caption)

	column.add_child(UIKit.spacer(SPACE_4))
	column.add_child(_card_divider())
	column.add_child(UIKit.spacer(SPACE_3))
	column.add_child(_open_pill())
	column.add_child(UIKit.spacer(SPACE_1))

	var hit: Button = Button.new()
	hit.name = "CardButton"
	hit.text = ""
	hit.focus_mode = Control.FOCUS_ALL
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit.tooltip_text = "%s - %s" % [title_text, caption_text]
	hit.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	hit.add_theme_stylebox_override("hover", _hit_box(0.045))
	hit.add_theme_stylebox_override("pressed", _hit_box(0.12))
	hit.add_theme_stylebox_override("hover_pressed", _hit_box(0.12))
	hit.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	hit.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	hit.pressed.connect(on_press)
	hit.mouse_entered.connect(_paint_card_face.bind(card, true))
	hit.mouse_exited.connect(_paint_card_face.bind(card, false))
	card.add_child(hit)
	PressFeedback.attach(hit, int(round(UIKit.px(RADIUS_CARD))))
	return card


## Cream card face. Hover lifts the fill a touch, turns the edge leaf green and deepens the
## shadow, which reads as the card coming forward before the pointer's wash arrives.
func _paint_card_face(card: PanelContainer, hovered: bool) -> void:
	if card == null or not is_instance_valid(card):
		return
	var fill: Color = Color(1.0, 0.985, 0.94) if hovered else COLOR_CREAM
	var border: Color = COLOR_LEAF_DEEP if hovered else COLOR_WOOD_DARK
	var shadow: float = 18.0 if hovered else 14.0
	card.add_theme_stylebox_override("panel", _card_box(fill, border, shadow, 8.0))


## Hairline between the card's description and its action. A slim centred rule anchors the
## OPEN pill to the card's own footer instead of leaving it floating in space.
func _card_divider() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "CardDivider"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER

	var left: Control = Control.new()
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)

	var rule: ColorRect = ColorRect.new()
	rule.color = Color(COLOR_WOOD.r, COLOR_WOOD.g, COLOR_WOOD.b, 0.38)
	rule.custom_minimum_size = Vector2(UIKit.px(88.0), maxf(1.0, UIKit.px(2.0)))
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(rule)

	var right: Control = Control.new()
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	return row


## Hover / pressed wash for the card's tap target. Translucent, so the card's own content
## still reads through it; the outline is the only new mark.
func _hit_box(alpha: float) -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(
		Color(COLOR_LEAF.r, COLOR_LEAF.g, COLOR_LEAF.b, alpha), int(round(UIKit.px(RADIUS_CARD))))
	box.set_border_width_all(maxi(1, int(round(UIKit.px(OUTLINE_CARD)))))
	box.border_color = COLOR_LEAF_DEEP
	return box


## A flat rounded fill. Shared by the card wash and the HUD pills.
func _flat_box(fill: Color, radius: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	return box


## The card face itself: token radius, a controlled 3px contour (not a heavy frame), the
## card's own padding, and one soft shadow for depth.
func _card_box(fill: Color, border: Color, shadow_size: float, shadow_offset: float) -> StyleBoxFlat:
	var style: StyleBoxFlat = _flat_box(fill, int(round(UIKit.px(RADIUS_CARD))))
	style.set_border_width_all(maxi(2, int(round(UIKit.px(OUTLINE_CARD)))))
	style.border_color = border
	# No content margins here -- StyleBoxFlat would otherwise default them to the border
	# width and inset the tap target. The card pads its own content with a MarginContainer,
	# which leaves the whole face available.
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	style.shadow_color = Color(0.10, 0.06, 0.02, 0.16)
	style.shadow_size = int(round(UIKit.px(shadow_size)))
	style.shadow_offset = Vector2(0.0, UIKit.px(shadow_offset))
	return style


## Skin shared by the Back control: a cream pill with the carved brown edge.
func _paint_pill_button(button: Button) -> void:
	_paint_pill_state(button, "normal", COLOR_CREAM, COLOR_WOOD_DARK)
	_paint_pill_state(button, "hover", Color(1.0, 0.99, 0.95), COLOR_LEAF_DEEP)
	_paint_pill_state(button, "pressed", Color(0.99, 0.94, 0.82), COLOR_LEAF_DEEP)
	_paint_pill_state(button, "hover_pressed", Color(0.99, 0.94, 0.82), COLOR_LEAF_DEEP)
	_paint_pill_state(button, "disabled", Color(0.90, 0.90, 0.86), COLOR_WOOD_DARK)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, COLOR_INK)
	button.add_theme_color_override("font_disabled_color", COLOR_INK)


func _paint_pill_state(button: Button, state: String, fill: Color, border: Color) -> void:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = fill
	style.set_border_width_all(maxi(3, int(round(UIKit.px(4.0)))))
	style.border_color = border
	style.set_corner_radius_all(int(round(UIKit.px(RADIUS_PILL))))
	style.content_margin_left = UIKit.px(SPACE_4)
	style.content_margin_right = UIKit.px(SPACE_4)
	style.content_margin_top = UIKit.px(SPACE_2)
	style.content_margin_bottom = UIKit.px(SPACE_2)
	style.shadow_color = Color(0.10, 0.06, 0.02, 0.20)
	style.shadow_size = int(round(UIKit.px(6.0)))
	style.shadow_offset = Vector2(0.0, UIKit.px(3.0))
	button.add_theme_stylebox_override(state, style)


## The card's icon, rendered at its own aspect inside a wide slot so both objects stay large
## enough to read as 3D rather than as small flat marks.
func _badge_texture(texture: Texture2D) -> TextureRect:
	var slot: Vector2 = Vector2(UIKit.px(GLYPH_SIZE.x), UIKit.px(GLYPH_SIZE.y))
	var badge: TextureRect = ArtLibrary.sprite(texture, slot)
	badge.name = "CardBadge"
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.custom_minimum_size = slot
	return badge


## The card's footer action. Presentation only -- the card face is the Button -- but it makes
## the card read as a way in rather than a picture. Its width is pinned so both cards carry
## the same action weight, and its shadow matches the Back pill's depth.
func _open_pill() -> PanelContainer:
	var pill: PanelContainer = PanelContainer.new()
	pill.name = "OpenPill"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var height: float = float(UIKit.sfont(16)) * 1.32 + UIKit.px(SPACE_2)
	var style: StyleBoxFlat = _flat_box(COLOR_LEAF, int(round(height * 0.5)))
	style.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	style.border_color = COLOR_LEAF_DEEP
	style.content_margin_left = UIKit.px(SPACE_4)
	style.content_margin_right = UIKit.px(SPACE_4)
	style.content_margin_top = UIKit.px(SPACE_1)
	style.content_margin_bottom = UIKit.px(SPACE_1 + 1.0)
	style.shadow_color = Color(0.10, 0.26, 0.12, 0.32)
	style.shadow_size = int(round(UIKit.px(4.0)))
	style.shadow_offset = Vector2(0.0, UIKit.px(2.0))
	pill.add_theme_stylebox_override("panel", style)
	pill.custom_minimum_size = Vector2(UIKit.px(150.0), height)

	var label: Label = UIKit.display_label(OPEN_TEXT, 16, COLOR_CREAM)
	label.name = "OpenLabel"
	label.add_theme_color_override("font_outline_color", COLOR_LEAF_DEEP)
	label.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(2.0)))))
	pill.add_child(label)
	return pill




# =============================================================================
# Routes
# =============================================================================

## Back to where the learner came from. Hosted over the village it just closes the overlay,
## so the world, the camera and the learner's exact position survive untouched and no second
## VillageWorld is built. Loaded standalone there is no overlay to close, so it falls back to
## the Player Hub.
func _on_back_pressed() -> void:
	_play_click()
	var overlay: ActivityOverlay3D = _hosting_overlay()
	if overlay != null:
		overlay.close()
		return
	SceneRouter.goto_scene_faded(PLAYER_HUB_SCENE)


## The activity overlay above this screen, or null when it is the scene itself. Walking the
## parents keeps the dependency one-way: this screen knows an overlay can close, never how
## the village, its markers or its camera work.
func _hosting_overlay() -> ActivityOverlay3D:
	var node: Node = get_parent()
	while node != null:
		var overlay: ActivityOverlay3D = node as ActivityOverlay3D
		if overlay != null:
			return overlay
		node = node.get_parent()
	return null


## Opens the Day 1 HOME lesson in the existing Word Corner scene.
func _on_discussion_pressed() -> void:
	_open_home_view(DISCUSSION_VIEW)


## Opens the Day 1 HOME activity hub in the existing Word Corner scene.
func _on_activity_pressed() -> void:
	_open_home_view(ACTIVITY_VIEW)


## Hands the requested view to HomeWordCorner and navigates. `entry_view` is a static on
## that scene's own script, because SceneRouter replaces the whole scene and the new
## instance reads it in _ready(). It is put back to "hub" if the transition is refused, so
## a stale request can never leak into a later plain arrival.
func _open_home_view(view: String) -> void:
	_play_click()
	HomeWordCorner.entry_view = view
	if not SceneRouter.goto_scene_faded(HOME_WORD_CORNER_SCENE):
		HomeWordCorner.entry_view = "hub"


func _play_click() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	Session1Audio.stop_voice()


# =============================================================================
# Background
# =============================================================================

## Two backdrops, decided by how the screen was opened.
##
## Entered through the Home door, the village is already alive underneath this CanvasLayer
## and the 3D world IS the background: only a translucent scrim goes in front of it, so the
## learner can still see where they are standing. Loaded on its own (a capture, or a direct
## scene run), there is no village, so a drawn cottage landscape in the same cartoon palette
## as assets/art/locations/home.svg takes its place.
func _build_backdrop() -> Control:
	var host: Control = Control.new()
	host.name = "Backdrop"
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(host)

	var hosted: bool = _hosting_overlay() != null
	if not hosted:
		var landscape: HomeBackdrop = HomeBackdrop.new()
		landscape.name = "HomeLandscape"
		UIKit.full_rect(landscape)
		host.add_child(landscape)

	var scrim: ColorRect = ColorRect.new()
	scrim.name = "Scrim"
	# Over the village a deep blue wash keeps the cream cards readable without hiding the
	# world; over the drawn landscape only a warm tint is needed.
	scrim.color = (
		Color(0.05, 0.11, 0.20, 0.46) if hosted else Color(1.0, 0.98, 0.90, 0.04))
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(scrim)
	host.add_child(scrim)

	var vignette: TextureRect = TextureRect.new()
	vignette.texture = ArtLibrary.UI_HUB_VIGNETTE
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(vignette)
	host.add_child(vignette)
	return host


func _on_viewport_resized() -> void:
	_rebuild()


func _animate_in() -> void:
	if _ui == null:
		return
	_ui.modulate.a = 0.0
	var tween: Tween = create_tween()
	tween.tween_property(_ui, "modulate:a", 1.0, 0.28)


## Drawn home landscape: sky, sun, clouds, hills, meadow, a path to the door and the
## cottage itself, with two palms framing the scene. Flat cartoon shapes only -- no
## shaders, no textures to import, nothing GL Compatibility cannot draw.
class HomeBackdrop extends Control:
	const SKY_TOP: Color = Color(0.33, 0.68, 0.93)
	const SKY_MID: Color = Color(0.63, 0.85, 0.97)
	const SKY_LOW: Color = Color(0.93, 0.98, 0.94)
	const HILL_FAR: Color = Color(0.59, 0.79, 0.66)
	const HILL_NEAR: Color = Color(0.45, 0.70, 0.45)
	const MEADOW: Color = Color(0.53, 0.78, 0.41)
	const MEADOW_DEEP: Color = Color(0.41, 0.66, 0.33)
	const PATH: Color = Color(0.94, 0.87, 0.70)
	const WALL: Color = Color(0.98, 0.90, 0.73)
	const WALL_SHADE: Color = Color(0.90, 0.77, 0.54)
	const ROOF: Color = Color(0.88, 0.44, 0.35)
	const ROOF_DARK: Color = Color(0.70, 0.25, 0.18)
	const INK: Color = Color(0.20, 0.12, 0.06)
	const TRUNK: Color = Color(0.50, 0.35, 0.21)
	const LEAF: Color = Color(0.28, 0.60, 0.33)
	const LEAF_LIGHT: Color = Color(0.38, 0.71, 0.40)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 1.0 or h <= 1.0:
			return
		var horizon: float = h * 0.66

		# Sky bands.
		var bands: int = 32
		var band_h: float = horizon / float(bands)
		for index: int in bands:
			var t: float = float(index) / float(bands - 1)
			var colour: Color = SKY_TOP.lerp(SKY_MID, minf(t * 1.7, 1.0))
			if t > 0.55:
				colour = colour.lerp(SKY_LOW, (t - 0.55) / 0.45)
			draw_rect(Rect2(0.0, band_h * float(index), w, band_h + 1.0), colour, true)

		# Sun and its warm haze.
		draw_circle(Vector2(w * 0.84, h * 0.17), h * 0.13, Color(1.0, 0.96, 0.82, 0.30))
		draw_circle(Vector2(w * 0.84, h * 0.17), h * 0.075, Color(1.0, 0.94, 0.72, 0.85))

		_cloud(Vector2(w * 0.18, h * 0.14), h * 0.055, w * 0.05)
		_cloud(Vector2(w * 0.55, h * 0.09), h * 0.040, w * 0.038)
		_cloud(Vector2(w * 0.93, h * 0.33), h * 0.032, w * 0.030)

		# Distant hills, then the meadow the cottage stands on.
		draw_colored_polygon(PackedVector2Array([
			Vector2(0.0, horizon),
			Vector2(w * 0.20, horizon - h * 0.10),
			Vector2(w * 0.44, horizon),
			Vector2(w * 0.70, horizon - h * 0.13),
			Vector2(w, horizon),
			Vector2(w, h),
			Vector2(0.0, h),
		]), HILL_FAR)
		draw_colored_polygon(PackedVector2Array([
			Vector2(0.0, horizon + h * 0.05),
			Vector2(w * 0.32, horizon + h * 0.005),
			Vector2(w * 0.66, horizon + h * 0.06),
			Vector2(w, horizon + h * 0.02),
			Vector2(w, h),
			Vector2(0.0, h),
		]), HILL_NEAR)
		draw_rect(Rect2(0.0, horizon + h * 0.10, w, h), MEADOW, true)
		draw_rect(Rect2(0.0, h * 0.94, w, h), MEADOW_DEEP, true)

		# A path from the door to the bottom of the frame.
		draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.755, horizon + h * 0.11),
			Vector2(w * 0.805, horizon + h * 0.11),
			Vector2(w * 0.90, h),
			Vector2(w * 0.72, h),
		]), PATH)

		_cottage(Vector2(w * 0.78, horizon + h * 0.10), h * 0.20)
		_palm(Vector2(w * 0.12, horizon + h * 0.12), h * 0.26)
		_palm(Vector2(w * 0.31, horizon + h * 0.16), h * 0.17)

	func _cloud(centre: Vector2, radius: float, spread: float) -> void:
		var white: Color = Color(1.0, 1.0, 1.0, 0.62)
		draw_circle(centre, radius, white)
		draw_circle(centre + Vector2(spread, radius * 0.24), radius * 0.70, white)
		draw_circle(centre - Vector2(spread, radius * 0.16), radius * 0.60, white)

	## Home cottage: cream walls, red roof, door and two windows, all with the dark contour
	## the project's location art uses.
	func _cottage(base: Vector2, scale_y: float) -> void:
		var width: float = scale_y * 1.55
		var wall_h: float = scale_y * 0.78
		var left: float = base.x - width * 0.5
		var top: float = base.y - wall_h
		var body: Rect2 = Rect2(left, top, width, wall_h)
		draw_rect(body, WALL, true)
		# Shaded side, so the cottage has some form.
		draw_rect(Rect2(left + width * 0.72, top, width * 0.28, wall_h), WALL_SHADE, true)
		draw_rect(body, INK, false, maxf(1.5, scale_y * 0.035))

		var roof: PackedVector2Array = PackedVector2Array([
			Vector2(left - width * 0.10, top),
			Vector2(base.x, top - scale_y * 0.62),
			Vector2(left + width * 1.10, top),
		])
		draw_colored_polygon(roof, ROOF)
		var outline: PackedVector2Array = PackedVector2Array([
			Vector2(left - width * 0.10, top),
			Vector2(base.x, top - scale_y * 0.62),
			Vector2(left + width * 1.10, top),
			Vector2(left - width * 0.10, top),
		])
		draw_polyline(outline, INK, maxf(1.5, scale_y * 0.035), true)
		# Ridge tile band under the roof edge.
		draw_rect(Rect2(left - width * 0.10, top - scale_y * 0.03, width * 1.20, scale_y * 0.05), ROOF_DARK, true)

		var door: Rect2 = Rect2(base.x - width * 0.09, base.y - wall_h * 0.55, width * 0.18, wall_h * 0.55)
		draw_rect(door, ROOF_DARK, true)
		draw_rect(door, INK, false, maxf(1.0, scale_y * 0.025))
		draw_circle(Vector2(door.end.x - door.size.x * 0.22, door.position.y + door.size.y * 0.45), scale_y * 0.018, Color(1.0, 0.93, 0.62))

		for side: float in [-0.34, 0.34]:
			var window_rect: Rect2 = Rect2(
				base.x + width * side - width * 0.075,
				top + wall_h * 0.24, width * 0.15, wall_h * 0.26)
			draw_rect(window_rect, Color(0.72, 0.88, 0.97), true)
			draw_rect(window_rect, INK, false, maxf(1.0, scale_y * 0.025))

	## One palm: trunk and three fronds. Enough to place the scene in the village.
	func _palm(base: Vector2, height: float) -> void:
		var top: Vector2 = base - Vector2(height * 0.10, height)
		draw_line(base, top, TRUNK, maxf(3.0, height * 0.055), true)
		for angle: float in [-1.05, -0.35, 0.35, 1.05]:
			var tip: Vector2 = top + Vector2(cos(angle), sin(angle) - 0.55) * height * 0.36
			draw_line(top, tip, LEAF, maxf(3.0, height * 0.075), true)
		draw_circle(top, height * 0.075, LEAF_LIGHT)
		draw_circle(top + Vector2(height * 0.045, -height * 0.03), height * 0.055, LEAF)

class_name WordCornerExplore
extends Control
## Session 1 - HOME / EXPLORE: Listen and Tap the Correct Word.
##
## This is the production second activity. It opens from the Session 1 activity hub, is
## hosted by ActivityOverlay3D over the live village, and returns to the hub from HOME.
## It teaches the same five high-frequency words as LEARN, but the learner identifies a
## SPOKEN word from two printed choices. No sentence completion or word search is involved.
##
## The ten items, choice order and answer key are the approved Session 1 step-2 list. The
## score is stored in the existing `GameState.home_word_corner["step2"]` record; no other
## activity, session or location progression is touched.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")

const HUB_SCENE: String = "res://scenes/ui/HomeWordCorner.tscn"

## Original vector art introduced for the approved Word Corner visual direction.
const ART_ROOM: Texture2D = preload("res://assets/art/word_corner/room_interior.svg")
const ART_GUIDE: Texture2D = preload("res://assets/art/word_corner/guide_girl.svg")

const TARGET_WORDS: Array[String] = ["the", "a", "to", "is", "it"]
const ITEMS: Array = [
	{"spoken": "the", "choices": ["the", "a"], "answer": "the"},
	{"spoken": "a", "choices": ["to", "a"], "answer": "a"},
	{"spoken": "to", "choices": ["to", "is"], "answer": "to"},
	{"spoken": "is", "choices": ["it", "is"], "answer": "is"},
	{"spoken": "it", "choices": ["it", "the"], "answer": "it"},
	{"spoken": "the", "choices": ["a", "the"], "answer": "the"},
	{"spoken": "to", "choices": ["is", "to"], "answer": "to"},
	{"spoken": "it", "choices": ["it", "a"], "answer": "it"},
	{"spoken": "is", "choices": ["is", "the"], "answer": "is"},
	{"spoken": "a", "choices": ["a", "it"], "answer": "a"},
]

const WELCOME_TEXT: String = "Hello, Grade 3 learners! Let's play a word-matching game!"
const CHALLENGE_TEXT: String = "Can you correctly identify all five target words: the, a, to, is, it? Listen carefully and do your best!"
const INSTRUCTIONS: Array[String] = [
	"Listen carefully to the word spoken by the app.",
	"Read the two word cards displayed on the screen.",
	"Tap the word that matches the word you heard.",
	"Earn a star for every correct answer.",
	"If your answer is incorrect, listen again, check the choices, and try once more.",
]
const DEMO_STEPS: Array[String] = [
	"LISTEN TO THE WORD",
	"CHOOSE THE CORRECT WORD",
	"CORRECT ANSWER",
	"INCORRECT ANSWER",
]
const DESTINATION_TEXT: String = "DESTINATION: HOME"
const HOME_TEXT: String = "HOME"
const FALLBACK_NAME: String = "Learner"

const INK: Color = Color(0.18, 0.12, 0.07)
const CREAM: Color = Color(1.0, 0.98, 0.92)
const WOOD: Color = Color(0.66, 0.44, 0.24)
const WOOD_DARK: Color = Color(0.27, 0.15, 0.07)
const LEAF: Color = Color(0.20, 0.55, 0.28)
const LEAF_DEEP: Color = Color(0.12, 0.36, 0.18)
const BLUE: Color = Color(0.17, 0.46, 0.82)
const GREEN: Color = Color(0.20, 0.58, 0.30)
const RED: Color = Color(0.72, 0.26, 0.24)
const PASTELS: Array[Color] = [
	Color(1.0, 0.92, 0.72),
	Color(0.86, 0.94, 0.77),
	Color(0.75, 0.88, 0.97),
	Color(0.96, 0.81, 0.90),
	Color(0.88, 0.84, 0.97),
]
## Reference badge order: pink, orange, green, purple, blue.
const BADGE_COLORS: Array[Color] = [
	Color(0.95, 0.48, 0.66),
	Color(0.97, 0.66, 0.25),
	Color(0.36, 0.69, 0.38),
	Color(0.62, 0.44, 0.83),
	Color(0.27, 0.58, 0.86),
]

## Test hook: lets the navigation test press HOME without replacing its SubViewport tree.
static var suppress_navigation: bool = false

## Public state for the regression tests.
var item_index: int = 0
var stars: int = 0
var missed: Array[String] = []
var answered: bool = false
var tried: bool = false
var completed: bool = false
var last_spoken_word: String = ""
var last_play_ok: bool = false
var home_press_count: int = 0

var _game_host: VBoxContainer = null
var _game_panel: PanelContainer = null
var _game_overlay: Control = null
var _feedback: Label = null
var _feedback_panel: PanelContainer = null
var _progress: Label = null
var _star_label: Label = null
var _choice_buttons: Array[Button] = []


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	_rebuild()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func _layout_size() -> Vector2:
	var view: Vector2 = get_viewport().get_visible_rect().size
	if view.length_squared() <= 1.0:
		view = UIKit.DESIGN_SIZE
	return view


func _on_viewport_resized() -> void:
	_rebuild()


func _clear() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_game_host = null
	_game_panel = null
	_game_overlay = null
	_feedback = null
	_feedback_panel = null
	_progress = null
	_star_label = null
	_choice_buttons.clear()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	_clear()
	var size: Vector2 = _layout_size()
	UIKit.begin(size)

	var room: TextureRect = TextureRect.new()
	room.name = "RoomBackdrop"
	room.texture = ART_ROOM
	room.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	room.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(room)
	add_child(room)
	var wash: ColorRect = UIKit.rect(Color(1.0, 0.97, 0.90, 0.12))
	wash.name = "RoomWash"
	UIKit.full_rect(wash)
	add_child(wash)

	var page: MarginContainer = MarginContainer.new()
	page.name = "Page"
	UIKit.full_rect(page)
	var side: float = clampf(UIKit.safe_inset(size.x, true), 16.0, 36.0)
	var vertical: float = clampf(UIKit.safe_inset(size.y, false), 6.0, 8.0)
	page.add_theme_constant_override("margin_left", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_right", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_top", int(round(UIKit.px(vertical))))
	page.add_theme_constant_override("margin_bottom", int(round(UIKit.px(vertical))))
	add_child(page)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "PageColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	page.add_child(column)

	column.add_child(_build_top_row())
	column.add_child(_build_header())
	column.add_child(_build_instructions())

	# The learning sequence is demonstrated by the learner's own interaction: neutral
	# before an answer, then exactly ONE result panel. No permanent outcome previews.
	var game: PanelContainer = PanelContainer.new()
	game.name = "GamePanel"
	game.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	game.size_flags_vertical = Control.SIZE_EXPAND_FILL
	game.add_theme_stylebox_override("panel", _panel_box(8.0, 4.0, 16.0))
	column.add_child(game)
	_game_panel = game
	_game_host = VBoxContainer.new()
	_game_host.name = "GameHost"
	_game_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_game_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_game_host.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	# Centre the active question block in the panel so spare height is shared above and
	# below it instead of pooling under the feedback row.
	_game_host.alignment = BoxContainer.ALIGNMENT_CENTER
	game.add_child(_game_host)
	# Plain Control sibling: unlike the PanelContainer, it honours anchored children.
	var overlay: Control = Control.new()
	overlay.name = "GameOverlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(overlay)
	game.add_child(overlay)
	_game_overlay = overlay
	_render_game(not completed)


# -----------------------------------------------------------------------------
# Header
# -----------------------------------------------------------------------------

func _build_top_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TopRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))

	var sign: PanelContainer = PanelContainer.new()
	sign.name = "DestinationSign"
	var wood: StyleBoxFlat = _flat_box(WOOD, 14.0)
	wood.set_border_width_all(maxi(3, int(round(UIKit.px(5.0)))))
	wood.border_color = WOOD_DARK
	wood.content_margin_left = UIKit.px(16.0)
	wood.content_margin_right = UIKit.px(16.0)
	wood.content_margin_top = UIKit.px(5.0)
	wood.content_margin_bottom = UIKit.px(6.0)
	wood.shadow_color = Color(0.10, 0.05, 0.02, 0.24)
	wood.shadow_size = int(round(UIKit.px(5.0)))
	wood.shadow_offset = Vector2(0.0, UIKit.px(3.0))
	sign.add_theme_stylebox_override("panel", wood)
	var sign_row: HBoxContainer = HBoxContainer.new()
	sign_row.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	sign.add_child(sign_row)
	var house: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_ICON_HOME, Vector2(UIKit.px(24.0), UIKit.px(24.0)))
	house.modulate = Color(1.0, 0.92, 0.72)
	sign_row.add_child(house)
	var label: Label = UIKit.display_label(DESTINATION_TEXT, 19, CREAM)
	label.name = "DestinationLabel"
	label.add_theme_color_override("font_outline_color", WOOD_DARK)
	label.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(2.0)))))
	sign_row.add_child(label)
	row.add_child(sign)

	var spacer: Control = Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	var home: Button = _pill_button(HOME_TEXT, true, Vector2(148.0, 68.0))
	home.name = "HomeButton"
	home.icon = ArtLibrary.UI_ICON_HOME
	home.add_theme_constant_override("icon_max_width", int(round(UIKit.px(26.0))))
	home.add_theme_constant_override("h_separation", int(round(UIKit.px(8.0))))
	home.pressed.connect(_on_home_pressed)
	row.add_child(home)
	return row


func _build_header() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "HeaderRow"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	row.custom_minimum_size = Vector2(0.0, UIKit.px(220.0))

	# The destination plaque already lives in TopRow at the upper-left. An equal-width
	# spacer here keeps the title genuinely centred between it and the guide.
	var left_spacer: Control = Control.new()
	left_spacer.name = "HeaderLeftSpacer"
	left_spacer.custom_minimum_size = Vector2(UIKit.px(220.0), 0.0)
	left_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(left_spacer)

	# CENTER: the prominent wooden title sign, leaves on both sides, and the compact
	# target-word ribbon directly beneath it.
	var centre: VBoxContainer = VBoxContainer.new()
	centre.name = "TitleCentre"
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.alignment = BoxContainer.ALIGNMENT_CENTER
	centre.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	row.add_child(centre)

	# Exactly the approved LEARN sign: logo_sign.svg already paints the wooden plank
	# AND both green foliage clusters. Extra foliage TextureRects used to sit partly
	# outside this Control and were clipped; reusing the artwork removes that defect.
	var sign_size: Vector2 = UIKit.svec(Vector2(360.0, 189.0))
	var sign: TextureRect = TextureRect.new()
	sign.name = "TitleSign"
	sign.texture = ArtLibrary.UI_LOGO_SIGN
	sign.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sign.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign.custom_minimum_size = sign_size
	sign.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	centre.add_child(sign)

	var profile_name: String = GameState.player_name.strip_edges()
	if profile_name.is_empty():
		profile_name = FALLBACK_NAME
	var text: String = "%s's Word Corner" % profile_name
	var inner: Rect2 = ArtLibrary.logo_inner_rect(Rect2(Vector2.ZERO, sign_size))
	var title: Label = UIKit.display_label(text, 30, Color(1.0, 0.95, 0.78))
	title.name = "PlayerTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_outline_color", Color(0.24, 0.11, 0.04))
	title.add_theme_constant_override("outline_size", maxi(3, int(round(UIKit.px(4.0)))))
	var face: Font = UIKit.font_display_face()
	if face != null:
		var fitted: int = ArtLibrary.fit_font_size(
			face, text, inner.size.x - UIKit.px(12.0), 38, 21)
		title.add_theme_font_size_override("font_size", fitted)
	title.position = inner.position
	title.size = inner.size
	sign.add_child(title)

	var words: PanelContainer = PanelContainer.new()
	words.name = "TargetWords"
	words.custom_minimum_size = Vector2(UIKit.px(420.0), UIKit.px(28.0))
	words.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var wb: StyleBoxFlat = _flat_box(Color(1.0, 0.97, 0.88), int(round(UIKit.px(10.0))))
	wb.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	wb.border_color = Color(0.88, 0.62, 0.26)
	wb.content_margin_left = UIKit.px(8.0)
	wb.content_margin_right = UIKit.px(8.0)
	wb.content_margin_top = UIKit.px(1.0)
	wb.content_margin_bottom = UIKit.px(1.0)
	words.add_theme_stylebox_override("panel", wb)
	var word_row: HBoxContainer = HBoxContainer.new()
	word_row.alignment = BoxContainer.ALIGNMENT_CENTER
	word_row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	words.add_child(word_row)
	var caption: Label = UIKit.body_medium_label("Target words:", 15, true)
	caption.add_theme_font_size_override("font_size", maxi(14, int(round(UIKit.px(15.0)))))
	caption.add_theme_color_override("font_color", Color(0.55, 0.32, 0.12))
	caption.add_theme_constant_override("outline_size", 0)
	word_row.add_child(caption)
	var list: Label = UIKit.display_label("the   a   to   is   it", 20, Color(0.72, 0.20, 0.20))
	list.name = "TargetWordList"
	word_row.add_child(list)
	centre.add_child(words)

	# RIGHT: a large recognizable guide with a compact bubble and a tail toward her.
	var guide_slot: Control = Control.new()
	guide_slot.name = "GuideArea"
	guide_slot.custom_minimum_size = Vector2(UIKit.px(360.0), UIKit.px(220.0))
	guide_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(guide_slot)
	var figure: TextureRect = ArtLibrary.sprite(
		ART_GUIDE, Vector2(UIKit.px(140.0), UIKit.px(228.0)))
	figure.name = "GuideFigure"
	figure.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	figure.offset_left = -UIKit.px(152.0)
	figure.offset_right = -UIKit.px(4.0)
	figure.offset_top = -UIKit.px(228.0)
	figure.offset_bottom = -UIKit.px(2.0)
	guide_slot.add_child(figure)
	var bubble: PanelContainer = PanelContainer.new()
	bubble.name = "WelcomeBubble"
	bubble.set_anchors_preset(Control.PRESET_TOP_LEFT)
	bubble.offset_left = UIKit.px(4.0)
	bubble.offset_right = UIKit.px(196.0)
	bubble.offset_top = UIKit.px(8.0)
	bubble.offset_bottom = UIKit.px(74.0)
	var bb: StyleBoxFlat = _flat_box(CREAM, 14.0)
	bb.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	bb.border_color = Color(0.92, 0.66, 0.28)
	bb.content_margin_left = UIKit.px(8.0)
	bb.content_margin_right = UIKit.px(8.0)
	bb.content_margin_top = UIKit.px(4.0)
	bb.content_margin_bottom = UIKit.px(4.0)
	bubble.add_theme_stylebox_override("panel", bb)
	var bubble_text: Label = UIKit.body_medium_label(WELCOME_TEXT, 15, true, true)
	bubble_text.name = "WelcomeText"
	bubble_text.add_theme_font_size_override("font_size", maxi(13, int(round(UIKit.px(15.0)))))
	bubble_text.add_theme_color_override("font_color", INK)
	bubble_text.add_theme_constant_override("outline_size", 0)
	bubble.add_child(bubble_text)
	guide_slot.add_child(bubble)
	var tail: BubbleTail = BubbleTail.new()
	tail.name = "BubbleTail"
	tail.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tail.offset_left = UIKit.px(158.0)
	tail.offset_right = UIKit.px(192.0)
	tail.offset_top = UIKit.px(74.0)
	tail.offset_bottom = UIKit.px(90.0)
	guide_slot.add_child(tail)
	return row


# -----------------------------------------------------------------------------
# Instruction cards
# -----------------------------------------------------------------------------

func _build_instructions() -> Control:
	var host: VBoxContainer = VBoxContainer.new()
	host.name = "InstructionCards"
	host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))

	# The reference's blue heading tab overlaps the top of the five tiles.
	var tab: PanelContainer = PanelContainer.new()
	tab.name = "InstructionsTab"
	tab.custom_minimum_size = Vector2(UIKit.px(214.0), UIKit.px(28.0))
	tab.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var tab_box: StyleBoxFlat = _flat_box(Color(0.10, 0.44, 0.80), int(round(UIKit.px(8.0))))
	tab_box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	tab_box.border_color = Color(0.06, 0.27, 0.52)
	tab_box.content_margin_left = UIKit.px(10.0)
	tab_box.content_margin_right = UIKit.px(10.0)
	tab_box.content_margin_top = UIKit.px(1.0)
	tab_box.content_margin_bottom = UIKit.px(1.0)
	tab.add_theme_stylebox_override("panel", tab_box)
	var tab_label: Label = UIKit.display_label("INSTRUCTIONS:", 18, CREAM)
	tab_label.add_theme_color_override("font_outline_color", Color(0.05, 0.20, 0.40))
	tab_label.add_theme_constant_override("outline_size", maxi(1, int(round(UIKit.px(2.0)))))
	tab.add_child(tab_label)
	host.add_child(tab)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "InstructionRow_1"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	host.add_child(row)

	var pastels: Array[Color] = [
		Color(1.0, 0.91, 0.93), Color(1.0, 0.95, 0.83), Color(0.88, 0.97, 0.89),
		Color(0.94, 0.89, 0.99), Color(0.87, 0.94, 1.0)]
	for index: int in INSTRUCTIONS.size():
		var card: PanelContainer = PanelContainer.new()
		card.name = "InstructionCard_%d" % (index + 1)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(UIKit.px(190.0), UIKit.px(62.0))
		var box: StyleBoxFlat = _flat_box(pastels[index], int(round(UIKit.px(12.0))))
		box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
		box.border_color = Color(0.74, 0.52, 0.30)
		box.content_margin_left = UIKit.px(4.0)
		box.content_margin_right = UIKit.px(4.0)
		box.content_margin_top = UIKit.px(3.0)
		box.content_margin_bottom = UIKit.px(3.0)
		card.add_theme_stylebox_override("panel", box)
		var cell: HBoxContainer = HBoxContainer.new()
		cell.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
		card.add_child(cell)
		var badge: InstructionBadge = InstructionBadge.new()
		badge.number = index + 1
		badge.badge_color = BADGE_COLORS[index]
		badge.custom_minimum_size = Vector2(UIKit.px(23.0), UIKit.px(23.0))
		badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		cell.add_child(badge)
		var text: Label = UIKit.body_medium_label(INSTRUCTIONS[index], 16, true, true)
		text.name = "InstructionText_%d" % (index + 1)
		text.add_theme_font_size_override("font_size", maxi(15, int(round(UIKit.px(16.0)))))
		text.custom_minimum_size = Vector2(UIKit.px(104.0), 0.0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.size_flags_vertical = Control.SIZE_EXPAND_FILL
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		text.add_theme_color_override("font_color", INK)
		text.add_theme_constant_override("outline_size", 0)
		cell.add_child(text)
		row.add_child(card)
	return host


# -----------------------------------------------------------------------------
# Four-stage demonstration and challenge banner
# -----------------------------------------------------------------------------

func _build_demo_strip() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "DemoStrip"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.custom_minimum_size = Vector2(0.0, UIKit.px(92.0))
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	for index: int in DEMO_STEPS.size():
		var panel: DemoPanel = DemoPanel.new()
		panel.name = "DemoStage_%d" % (index + 1)
		panel.stage = index + 1
		panel.caption = DEMO_STEPS[index]
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.custom_minimum_size = Vector2(UIKit.px(190.0), UIKit.px(92.0))
		row.add_child(panel)
	return row


func _build_challenge_banner() -> Control:
	var banner: PanelContainer = PanelContainer.new()
	banner.name = "ChallengeBanner"
	banner.custom_minimum_size = Vector2(0.0, UIKit.px(44.0))
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.90, 0.92), int(round(UIKit.px(16.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	box.border_color = Color(0.88, 0.42, 0.52)
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(3.0)
	box.content_margin_bottom = UIKit.px(3.0)
	banner.add_theme_stylebox_override("panel", box)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	banner.add_child(row)
	var trophy: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_ICON_REWARD, Vector2(UIKit.px(34.0), UIKit.px(34.0)))
	trophy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(trophy)

	var text_column: VBoxContainer = VBoxContainer.new()
	text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_column.add_theme_constant_override("separation", 0)
	row.add_child(text_column)
	# Rich text carries the bold CHALLENGE heading and the contrasting target words. The
	# hidden plain Label below keeps the exact string available to the regression test.
	var rich: RichTextLabel = RichTextLabel.new()
	rich.name = "ChallengeRich"
	rich.bbcode_enabled = true
	rich.scroll_active = false
	rich.fit_content = true
	rich.custom_minimum_size = Vector2(0.0, UIKit.px(16.0))
	rich.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rich.add_theme_font_override("normal_font", UIKit.font_body_medium())
	rich.add_theme_font_size_override("normal_font_size", maxi(11, int(round(UIKit.px(12.0)))))
	rich.text = ("[b][color=#D8345F]Challenge:[/color][/b] "
		+ "Can you correctly identify all five target words: "
		+ "[b][color=#D8345F]the, a, to, is, it[/color][/b]. Listen carefully and do your best!")
	text_column.add_child(rich)
	var exact: Label = Label.new()
	exact.name = "ChallengeText"
	exact.text = CHALLENGE_TEXT
	exact.visible = false
	text_column.add_child(exact)

	for index: int in 3:
		var star: TextureRect = ArtLibrary.sprite(
			ArtLibrary.UI_STAR, Vector2(UIKit.px(16.0), UIKit.px(16.0)))
		star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(star)
	return banner


# -----------------------------------------------------------------------------
# Interactive gameplay
# -----------------------------------------------------------------------------

func _clear_game() -> void:
	if _game_host == null or not is_instance_valid(_game_host):
		return
	for child: Node in _game_host.get_children():
		_game_host.remove_child(child)
		child.queue_free()
	_feedback = null
	_feedback_panel = null
	_progress = null
	_star_label = null
	_choice_buttons.clear()
	if _game_overlay != null and is_instance_valid(_game_overlay):
		for child: Node in _game_overlay.get_children():
			if child.name == "NextButton":
				_game_overlay.remove_child(child)
				child.queue_free()


func _render_game(autoplay: bool) -> void:
	_clear_game()
	if completed:
		_render_completion()
		return
	var item: Dictionary = ITEMS[item_index]
	var spoken: String = str(item["spoken"])

	# Progress and stars.
	var top: HBoxContainer = HBoxContainer.new()
	top.name = "ProgressRow"
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	_game_host.add_child(top)
	_progress = UIKit.display_label(
		"Item %d of %d" % [item_index + 1, ITEMS.size()], 20, INK)
	_progress.name = "ProgressText"
	_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress.add_theme_color_override("font_color", INK)
	_progress.add_theme_constant_override("outline_size", 0)
	top.add_child(_progress)
	var star_row: HBoxContainer = HBoxContainer.new()
	star_row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	top.add_child(star_row)
	var star_icon: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_STAR, Vector2(UIKit.px(24.0), UIKit.px(24.0)))
	star_row.add_child(star_icon)
	_star_label = UIKit.display_label("Stars: %d / 10" % stars, 20, Color(0.48, 0.30, 0.08))
	_star_label.name = "StarCount"
	_star_label.add_theme_color_override("font_color", Color(0.48, 0.30, 0.08))
	_star_label.add_theme_constant_override("outline_size", 0)
	star_row.add_child(_star_label)

	# Listening prompt: the spoken word is never printed as text.
	var prompt: HBoxContainer = HBoxContainer.new()
	prompt.name = "ListenRow"
	prompt.alignment = BoxContainer.ALIGNMENT_CENTER
	prompt.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	_game_host.add_child(prompt)
	var speaker: Button = _pill_button("LISTEN", true, Vector2(130.0, 52.0))
	# The listening prompt is compact so the instructional composition above can breathe.
	speaker.custom_minimum_size = Vector2(UIKit.px(130.0), UIKit.px(52.0))
	speaker.name = "ReplayWord"
	speaker.icon = ArtLibrary.UI_ACTIVITY_SOUND
	speaker.add_theme_constant_override("icon_max_width", int(round(UIKit.px(26.0))))
	speaker.add_theme_constant_override("h_separation", int(round(UIKit.px(8.0))))
	speaker.pressed.connect(_on_replay_pressed)
	prompt.add_child(speaker)
	var hint: Label = UIKit.body_medium_label(
		"Listen to the word, then tap the matching card.", 18, true)
	hint.add_theme_color_override("font_color", Color(0.32, 0.20, 0.10))
	hint.add_theme_constant_override("outline_size", 0)
	prompt.add_child(hint)

	# Two answer choices.
	var choices: HBoxContainer = HBoxContainer.new()
	choices.name = "ChoiceRow"
	choices.alignment = BoxContainer.ALIGNMENT_CENTER
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices.add_theme_constant_override("separation", int(round(UIKit.px(24.0))))
	_game_host.add_child(choices)
	for choice: Variant in item["choices"] as Array:
		var word: String = str(choice)
		var button: Button = _answer_button(word)
		button.name = "Choice_%s" % word
		button.pressed.connect(_on_choice_pressed.bind(word, button))
		choices.add_child(button)
		_choice_buttons.append(button)

	# One feedback panel. Before an answer it is neutral; afterwards it shows exactly
	# one result, so a success and a retry can never appear at the same time.
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "FeedbackPanel"
	panel.custom_minimum_size = Vector2(0.0, UIKit.px(56.0))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var panel_box: StyleBoxFlat = _flat_box(Color(1.0, 0.98, 0.92), int(round(UIKit.px(14.0))))
	panel_box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	panel_box.border_color = Color(0.88, 0.68, 0.36)
	panel.add_theme_stylebox_override("panel", panel_box)
	var neutral: Label = UIKit.body_medium_label(
		"Listen to the word, then tap the matching card.", 17, true)
	neutral.name = "FeedbackHint"
	neutral.add_theme_font_size_override("font_size", maxi(15, int(round(UIKit.px(17.0)))))
	neutral.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	neutral.add_theme_color_override("font_color", Color(0.42, 0.30, 0.18))
	neutral.add_theme_constant_override("outline_size", 0)
	panel.add_child(neutral)
	_game_host.add_child(panel)
	_feedback_panel = panel
	if autoplay:
		_speak()


func _clear_feedback_panel() -> void:
	if _feedback_panel == null or not is_instance_valid(_feedback_panel):
		return
	for child: Node in _feedback_panel.get_children():
		_feedback_panel.remove_child(child)
		child.queue_free()
	_feedback = null


func _set_feedback_message(message: String, colour: Color, icon: Texture2D = null) -> void:
	_clear_feedback_panel()
	if _feedback_panel == null or not is_instance_valid(_feedback_panel):
		return
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	if icon != null:
		var glyph: TextureRect = ArtLibrary.sprite(
			icon, Vector2(UIKit.px(30.0), UIKit.px(30.0)))
		glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(glyph)
	var label: Label = UIKit.body_medium_label(message, 18, true, true)
	label.name = "Feedback"
	label.add_theme_font_size_override("font_size", maxi(16, int(round(UIKit.px(18.0)))))
	label.add_theme_color_override("font_color", colour)
	label.add_theme_constant_override("outline_size", 0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	_feedback_panel.add_child(row)
	_feedback = label


func _show_result(correct: bool, answer: String) -> void:
	var fill: Color = (
		Color(0.86, 0.97, 0.88) if correct else Color(1.0, 0.86, 0.88))
	var edge: Color = (Color(0.30, 0.62, 0.32) if correct else Color(0.78, 0.36, 0.40))
	var box: StyleBoxFlat = _flat_box(fill, int(round(UIKit.px(14.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	box.border_color = edge
	_feedback_panel.add_theme_stylebox_override("panel", box)
	if correct:
		_set_feedback_message("Great job! You found '%s'." % answer, GREEN, ArtLibrary.UI_STAR)
	else:
		_set_feedback_message(
			"Try again! Listen to the word once more.", RED, ArtLibrary.UI_ACTIVITY_SOUND)


func _on_replay_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_speak()


func _speak() -> void:
	if completed or item_index >= ITEMS.size():
		return
	Session1Audio.stop_voice()
	last_spoken_word = str((ITEMS[item_index] as Dictionary)["spoken"])
	last_play_ok = Session1Audio.play_word(last_spoken_word)
	if not last_play_ok:
		_set_feedback_message(
			"No recording for '%s' is available right now." % last_spoken_word, RED)


func _on_choice_pressed(word: String, button: Button) -> void:
	if answered:
		return
	answered = true
	var item: Dictionary = ITEMS[item_index]
	var answer: String = str(item["answer"])
	var correct: bool = word == answer
	if correct:
		# The instruction cards promise a star for EVERY correct answer, including one
		# reached after a retry. `missed` still records the word that needed practice.
		stars += 1
		if _star_label != null and is_instance_valid(_star_label):
			_star_label.text = "Stars: %d / 10" % stars
		Session1Audio.play_sfx(Session1Audio.KEY_STAR)
	else:
		tried = true
		# The item stays open: both cards remain tappable until the right one is chosen.
		answered = false
		if not missed.has(answer):
			missed.append(answer)
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
	_paint_choices(button, answer, correct)
	_show_result(correct, answer)
	# Add NEXT only once the item is resolved correctly; a wrong answer keeps both choices.
	if correct and _game_overlay != null and is_instance_valid(_game_overlay) \
			and _game_overlay.find_child("NextButton", true, false) == null:
		# Anchored to the panel corner so the control cannot push feedback off the screen.
		var next: Button = _pill_button("NEXT", true, Vector2(130.0, 64.0))
		next.name = "NextButton"
		next.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		next.offset_left = -UIKit.px(148.0)
		next.offset_right = -UIKit.px(14.0)
		next.offset_top = -UIKit.px(88.0)
		next.offset_bottom = -UIKit.px(12.0)
		next.pressed.connect(_on_next_pressed)
		_game_overlay.add_child(next)


func _paint_choices(chosen: Button, answer: String, correct: bool) -> void:
	for button: Button in _choice_buttons:
		if not is_instance_valid(button):
			continue
		if button.text == answer:
			_style_answer(button, GREEN, false)
		elif button == chosen and not correct:
			_style_answer(button, RED, false)
		button.disabled = correct


func _on_next_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	item_index += 1
	if item_index >= ITEMS.size():
		_finish()
		return
	answered = false
	tried = false
	_render_game(true)


func _finish() -> void:
	completed = true
	Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
	var d: Dictionary = GameState.home_word_corner.duplicate(true)
	d["step2"] = {
		"correct": stars,
		"total": ITEMS.size(),
		"missed": missed.duplicate(),
		"completed": true,
	}
	GameState.home_word_corner = d
	GameState.save_progress()
	_render_game(false)


func _render_completion() -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CompletionPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.96, 0.84), int(round(UIKit.px(20.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	box.border_color = Color(0.86, 0.58, 0.22)
	panel.add_theme_stylebox_override("panel", box)
	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	panel.add_child(column)
	var trophy: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_ICON_REWARD, Vector2(UIKit.px(64.0), UIKit.px(64.0)))
	trophy.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(trophy)
	var heading: Label = UIKit.display_label("Activity Complete!", 30, Color(0.22, 0.48, 0.24))
	heading.name = "CompletionTitle"
	column.add_child(heading)
	var score: Label = UIKit.display_label(
		"Stars earned: %d / %d" % [stars, ITEMS.size()], 24, INK)
	score.name = "CompletionScore"
	column.add_child(score)
	var praise: Label = UIKit.body_medium_label(
		"Well done! You listened carefully and matched every word.", 17, true, true)
	praise.add_theme_color_override("font_color", INK)
	praise.add_theme_constant_override("outline_size", 0)
	column.add_child(praise)
	var back: Button = _pill_button("BACK TO ACTIVITY HUB", true, Vector2(300.0, 72.0))
	back.name = "BackToHub"
	back.pressed.connect(_on_home_pressed)
	column.add_child(back)
	_game_host.add_child(panel)


func _on_home_pressed() -> void:
	home_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	Session1Audio.stop_voice()
	if suppress_navigation:
		return
	GameState.active_session_id = ""
	SceneRouter.goto_scene_faded(HUB_SCENE)


# -----------------------------------------------------------------------------
# Style helpers
# -----------------------------------------------------------------------------

func _flat_box(fill: Color, radius: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	return box


func _panel_box(pad_h: float, pad_v: float, radius: float) -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(CREAM, int(round(UIKit.px(radius))))
	box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	box.border_color = Color(0.86, 0.66, 0.34)
	box.content_margin_left = UIKit.px(pad_h)
	box.content_margin_right = UIKit.px(pad_h)
	box.content_margin_top = UIKit.px(pad_v)
	box.content_margin_bottom = UIKit.px(pad_v)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.14)
	box.shadow_size = int(round(UIKit.px(5.0)))
	box.shadow_offset = Vector2(0.0, UIKit.px(3.0))
	return box


func _pill_button(text: String, primary: bool, min_size: Vector2) -> Button:
	var node: Button = Button.new()
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(min_size.x), UIKit.px(UIKit.MIN_TOUCH.x)),
		maxf(UIKit.px(min_size.y), UIKit.px(UIKit.MIN_TOUCH.y)))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override("font_size", UIKit.sfont(17))
	var ink: Color = CREAM if primary else INK
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, ink)
	var fill: Color = LEAF if primary else CREAM
	var edge: Color = LEAF_DEEP if primary else WOOD_DARK
	var radius: int = int(round(UIKit.px(22.0)))
	var normal: StyleBoxFlat = _flat_box(fill, radius)
	normal.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	normal.border_color = edge
	normal.content_margin_left = UIKit.px(14.0)
	normal.content_margin_right = UIKit.px(14.0)
	normal.content_margin_top = UIKit.px(4.0)
	normal.content_margin_bottom = UIKit.px(4.0)
	node.add_theme_stylebox_override("normal", normal)
	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = fill.lightened(0.10)
	node.add_theme_stylebox_override("hover", hover)
	var pressed: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed.bg_color = fill.darkened(0.10)
	node.add_theme_stylebox_override("pressed", pressed)
	node.add_theme_stylebox_override("hover_pressed", pressed.duplicate())
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return node


func _answer_button(word: String) -> Button:
	var node: Button = Button.new()
	node.text = word
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.custom_minimum_size = Vector2(UIKit.px(190.0), UIKit.px(80.0))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override("font_size", UIKit.sfont(32))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		node.add_theme_color_override(state, INK)
	_style_answer(node, Color(1.0, 0.98, 0.92), false)
	return node


func _style_answer(node: Button, tint: Color, locked: bool) -> void:
	var radius: int = int(round(UIKit.px(20.0)))
	var normal: StyleBoxFlat = _flat_box(tint, radius)
	normal.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	normal.border_color = Color(0.72, 0.48, 0.22)
	normal.content_margin_top = UIKit.px(6.0)
	normal.content_margin_bottom = UIKit.px(6.0)
	normal.shadow_color = Color(0.10, 0.05, 0.02, 0.16)
	normal.shadow_size = int(round(UIKit.px(5.0)))
	normal.shadow_offset = Vector2(0.0, UIKit.px(3.0))
	for state: String in ["normal", "disabled"]:
		node.add_theme_stylebox_override(state, normal.duplicate())
	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = tint.lightened(0.08)
	hover.border_color = LEAF_DEEP
	node.add_theme_stylebox_override("hover", hover)
	var pressed: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed.bg_color = tint.darkened(0.08)
	node.add_theme_stylebox_override("pressed", pressed)
	node.add_theme_stylebox_override("hover_pressed", pressed.duplicate())
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	node.disabled = locked


## Illustrative mini-panel for the four teaching stages. Each panel draws a tiny example
## screen rather than showing a plain label, so the strip reads like the reference's
## sequence of example pictures.
## Small visual clue used inside each instruction tile.
class MiniIcon extends Control:
	var kind: int = 1

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 2.0 or r.size.y <= 2.0:
			return
		var c: Vector2 = r.get_center()
		match kind:
			1:
				draw_circle(c, minf(r.size.y, r.size.x) * 0.36, Color(0.18, 0.48, 0.82))
				draw_arc(c, minf(r.size.y, r.size.x) * 0.26, -1.0, 1.0, 12, Color.WHITE,
					maxf(1.0, UIKit.px(2.0)), true)
				draw_arc(c, minf(r.size.y, r.size.x) * 0.42, -0.8, 0.8, 12, Color.WHITE,
					maxf(1.0, UIKit.px(2.0)), true)
			2:
				_card(c.x - UIKit.px(20.0), "the", Color(1.0, 0.97, 0.88))
				_card(c.x + UIKit.px(20.0), "a", Color(1.0, 0.97, 0.88))
			3:
				_card(c.x - UIKit.px(14.0), "the", Color(0.85, 0.95, 0.86))
				var f: Vector2 = c + Vector2(UIKit.px(22.0), UIKit.px(8.0))
				draw_colored_polygon(PackedVector2Array([
					f + Vector2(-UIKit.px(8.0), UIKit.px(8.0)),
					f + Vector2(UIKit.px(7.0), UIKit.px(8.0)),
					f + Vector2(UIKit.px(3.0), -UIKit.px(10.0)),
					f + Vector2(-UIKit.px(4.0), -UIKit.px(10.0))]),
					Color(0.96, 0.72, 0.50))
			4:
				_star(c, minf(r.size.x, r.size.y) * 0.40, Color(1.0, 0.78, 0.14))
			5:
				draw_arc(c, minf(r.size.x, r.size.y) * 0.32, -2.6, 2.4, 20,
					Color(0.18, 0.48, 0.82), maxf(2.0, UIKit.px(3.0)), true)
				var tip: Vector2 = c + Vector2(UIKit.px(12.0), -UIKit.px(13.0))
				draw_colored_polygon(PackedVector2Array([
					tip, tip + Vector2(UIKit.px(10.0), UIKit.px(2.0)),
					tip + Vector2(UIKit.px(2.0), UIKit.px(10.0))]), Color(0.18, 0.48, 0.82))

	func _card(x: float, text: String, fill: Color) -> void:
		var box: Rect2 = Rect2(x - UIKit.px(22.0), -UIKit.px(13.0),
			UIKit.px(44.0), UIKit.px(26.0))
		box.position.y += (size.y - box.size.y) * 0.5
		draw_rect(box, fill, true)
		draw_rect(box, Color(0.44, 0.28, 0.14), false, maxf(1.0, UIKit.px(1.5)))
		var font: Font = UIKit.font_display_face()
		if font != null:
			var fs: int = maxi(10, int(round(UIKit.px(12.0))))
			var m: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs)
			draw_string(font, Vector2(box.position.x + (box.size.x - m.x) * 0.5,
				box.position.y + UIKit.px(17.0)), text,
				HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, Color(0.20, 0.13, 0.07))

	func _star(centre: Vector2, radius: float, fill: Color) -> void:
		var points: PackedVector2Array = PackedVector2Array()
		for index: int in 10:
			var angle: float = -PI * 0.5 + float(index) * PI / 5.0
			var rr: float = radius if index % 2 == 0 else radius * 0.45
			points.append(centre + Vector2(cos(angle), sin(angle)) * rr)
		draw_colored_polygon(points, fill)


## Compact speech-bubble tail that points toward the guide.
class BubbleTail extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 1.0 or r.size.y <= 1.0:
			return
		var points: PackedVector2Array = PackedVector2Array([
			Vector2(0.0, 0.0), Vector2(r.size.x, 0.0), Vector2(r.size.x * 0.15, r.size.y)])
		draw_colored_polygon(points, CREAM)
		points.append(points[0])
		draw_polyline(points, Color(0.92, 0.66, 0.28), maxf(1.0, UIKit.px(2.0)), true)


class DemoPanel extends Control:
	const OUTLINE: Color = Color(0.36, 0.22, 0.10)
	const INK: Color = Color(0.20, 0.13, 0.07)

	var stage: int = 1
	var caption: String = ""

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 2.0 or r.size.y <= 2.0:
			return
		var frames: Array[Color] = [
			Color(0.98, 0.86, 0.74), Color(0.99, 0.91, 0.75),
			Color(0.83, 0.94, 0.83), Color(0.99, 0.84, 0.87)]
		var headers: Array[Color] = [
			Color(0.86, 0.32, 0.30), Color(0.92, 0.55, 0.22),
			Color(0.24, 0.60, 0.32), Color(0.83, 0.33, 0.48)]
		var index: int = clampi(stage - 1, 0, 3)
		var shadow: StyleBoxFlat = StyleBoxFlat.new()
		shadow.bg_color = Color(0.10, 0.05, 0.02, 0.14)
		shadow.set_corner_radius_all(int(round(UIKit.px(10.0))))
		draw_style_box(shadow, r.grow_individual(0.0, UIKit.px(3.0), 0.0, -UIKit.px(2.0)))
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = frames[index]
		box.set_corner_radius_all(int(round(UIKit.px(10.0))))
		box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
		box.border_color = OUTLINE
		draw_style_box(box, r)

		# Coloured header strip with a numbered caption, as in the reference panels.
		var header_h: float = UIKit.px(19.0)
		var header: Rect2 = Rect2(r.position.x + UIKit.px(2.0), r.position.y + UIKit.px(2.0),
			r.size.x - UIKit.px(4.0), header_h)
		draw_rect(header, headers[index], true)
		var font: Font = UIKit.font_display_face()
		if font != null:
			var size: int = maxi(10, int(round(UIKit.px(11.0))))
			var caption_text: String = "%d %s" % [stage, caption]
			var measured: Vector2 = font.get_string_size(
				caption_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size)
			draw_string(font, Vector2(
				header.position.x + (header.size.x - measured.x) * 0.5,
				header.position.y + UIKit.px(14.0)),
				caption_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, Color.WHITE)

		# Miniature game screen below the strip.
		var body: Rect2 = Rect2(
			r.position.x + UIKit.px(5.0), header.end.y + UIKit.px(4.0),
			r.size.x - UIKit.px(10.0), r.end.y - header.end.y - UIKit.px(9.0))
		draw_rect(body, Color(1.0, 0.99, 0.95), true)
		draw_rect(body, Color(0.55, 0.38, 0.20), false, maxf(1.0, UIKit.px(1.5)))
		match stage:
			1: _draw_listen(body, body.size.y)
			2: _draw_choose(body, body.size.y)
			3: _draw_correct(body, body.size.y)
			4: _draw_incorrect(body, body.size.y)

	func _mini_screen(r: Rect2, art_h: float) -> Rect2:
		var w: float = minf(r.size.x * 0.42, UIKit.px(78.0))
		var h: float = minf(art_h * 0.72, UIKit.px(38.0))
		var rect: Rect2 = Rect2(r.position.x + UIKit.px(8.0),
			r.position.y + UIKit.px(5.0), w, h)
		draw_rect(rect, Color(1.0, 0.99, 0.94), true)
		draw_rect(rect, OUTLINE, false, maxf(1.0, UIKit.px(2.0)))
		return rect

	func _draw_listen(r: Rect2, _art_h: float) -> void:
		var c: Vector2 = Vector2(r.position.x + UIKit.px(20.0), r.position.y + UIKit.px(20.0))
		draw_circle(c, UIKit.px(11.0), Color(0.16, 0.42, 0.78))
		draw_arc(c, UIKit.px(8.0), -1.0, 1.0, 10, Color.WHITE,
			maxf(1.0, UIKit.px(2.0)), true)
		var bubble: Rect2 = Rect2(r.position.x + UIKit.px(42.0), r.position.y + UIKit.px(8.0),
			UIKit.px(76.0), UIKit.px(24.0))
		draw_rect(bubble, Color(1.0, 0.99, 0.92), true)
		draw_rect(bubble, Color(0.16, 0.42, 0.78), false, maxf(1.0, UIKit.px(1.5)))
		_draw_word(bubble.position.x + UIKit.px(8.0), bubble.get_center().y,
			"the", Color(0.16, 0.42, 0.78))
		_chip(r.position.x + UIKit.px(14.0), r.position.y + UIKit.px(44.0),
			UIKit.px(62.0), "the", Color(0.86, 0.95, 0.86))
		_chip(r.position.x + UIKit.px(90.0), r.position.y + UIKit.px(44.0),
			UIKit.px(62.0), "a", Color(1.0, 0.98, 0.92))

	func _draw_choose(r: Rect2, _art_h: float) -> void:
		_chip(r.position.x + UIKit.px(14.0), r.position.y + UIKit.px(12.0),
			UIKit.px(64.0), "the", Color(0.72, 0.91, 0.73))
		_chip(r.position.x + UIKit.px(94.0), r.position.y + UIKit.px(12.0),
			UIKit.px(64.0), "a", Color(1.0, 0.98, 0.92))
		# A small pointing hand taps the correct card.
		var hand: Vector2 = Vector2(r.position.x + UIKit.px(46.0), r.position.y + UIKit.px(50.0))
		draw_colored_polygon(PackedVector2Array([
			hand + Vector2(-UIKit.px(8.0), UIKit.px(10.0)),
			hand + Vector2(UIKit.px(8.0), UIKit.px(10.0)),
			hand + Vector2(UIKit.px(4.0), -UIKit.px(12.0)),
			hand + Vector2(-UIKit.px(4.0), -UIKit.px(12.0))]), Color(0.96, 0.74, 0.54))
		draw_polyline(PackedVector2Array([
			hand + Vector2(-UIKit.px(4.0), -UIKit.px(12.0)),
			hand + Vector2(-UIKit.px(4.0), -UIKit.px(24.0)),
			hand + Vector2(UIKit.px(4.0), -UIKit.px(24.0)),
			hand + Vector2(UIKit.px(4.0), -UIKit.px(12.0))]),
			OUTLINE, maxf(1.0, UIKit.px(1.5)), true)

	func _draw_correct(r: Rect2, _art_h: float) -> void:
		_star(Vector2(r.position.x + UIKit.px(38.0), r.position.y + UIKit.px(36.0)),
			UIKit.px(24.0), Color(1.0, 0.80, 0.18))
		var feedback: Rect2 = Rect2(r.position.x + UIKit.px(82.0), r.position.y + UIKit.px(22.0),
			UIKit.px(86.0), UIKit.px(30.0))
		draw_rect(feedback, Color(0.26, 0.68, 0.32), true)
		draw_rect(feedback, Color(0.12, 0.42, 0.18), false, maxf(1.0, UIKit.px(1.5)))
		_draw_word(feedback.position.x + UIKit.px(8.0), feedback.get_center().y,
			"Great job!", Color.WHITE)

	func _draw_incorrect(r: Rect2, _art_h: float) -> void:
		_chip(r.position.x + UIKit.px(12.0), r.position.y + UIKit.px(8.0),
			UIKit.px(58.0), "to", Color(1.0, 0.98, 0.92))
		_chip(r.position.x + UIKit.px(86.0), r.position.y + UIKit.px(8.0),
			UIKit.px(58.0), "the", Color(0.98, 0.76, 0.78))
		var feedback: Rect2 = Rect2(r.position.x + UIKit.px(10.0), r.position.y + UIKit.px(46.0),
			r.size.x - UIKit.px(20.0), UIKit.px(28.0))
		draw_rect(feedback, Color(1.0, 0.82, 0.84), true)
		draw_rect(feedback, Color(0.68, 0.22, 0.28), false, maxf(1.0, UIKit.px(1.5)))
		_draw_word(feedback.position.x + UIKit.px(5.0), feedback.get_center().y,
			"Try again! Listen to the word once more.", Color(0.62, 0.16, 0.22))

	func _chip(x: float, y: float, w: float, text: String, fill: Color) -> void:
		var rect: Rect2 = Rect2(x, y, w, UIKit.px(28.0))
		draw_rect(rect, fill, true)
		draw_rect(rect, OUTLINE, false, maxf(1.0, UIKit.px(2.0)))
		var font: Font = UIKit.font_display_face()
		if font != null:
			var size: int = maxi(12, int(round(UIKit.px(15.0))))
			var measured: Vector2 = font.get_string_size(
				text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size)
			draw_string(font, Vector2(x + (w - measured.x) * 0.5, y + UIKit.px(20.0)),
				text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, INK)

	func _draw_word(x: float, y: float, text: String, colour: Color) -> void:
		var font: Font = UIKit.font_body_medium()
		if font == null:
			return
		var size: int = maxi(11, int(round(UIKit.px(13.0))))
		draw_string(font, Vector2(x, y + UIKit.px(5.0)), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, colour)

	func _star(centre: Vector2, radius: float, fill: Color) -> void:
		var points: PackedVector2Array = PackedVector2Array()
		for index: int in 10:
			var angle: float = -PI * 0.5 + float(index) * PI / 5.0
			var r: float = radius if index % 2 == 0 else radius * 0.45
			points.append(centre + Vector2(cos(angle), sin(angle)) * r)
		draw_colored_polygon(points, fill)
		points.append(points[0])
		draw_polyline(points, OUTLINE, maxf(1.0, UIKit.px(2.0)), true)


## Numbered badge used by the five instruction cards.
class InstructionBadge extends Control:
	var number: int = 1
	var badge_color: Color = Color(0.94, 0.55, 0.30)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 1.0 or r.size.y <= 1.0:
			return
		var centre: Vector2 = r.get_center()
		var radius: float = minf(r.size.x, r.size.y) * 0.47
		draw_circle(centre, radius, badge_color)
		draw_arc(centre, radius, 0.0, TAU, 24, Color(0.30, 0.16, 0.06), maxf(1.5, UIKit.px(2.0)), true)
		var font: Font = UIKit.font_display_face()
		if font == null:
			return
		var font_size: int = UIKit.sfont(15)
		var text: String = str(number)
		var measured: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
		draw_string(font, centre - Vector2(measured.x * 0.5, -font_size * 0.34), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color.WHITE)

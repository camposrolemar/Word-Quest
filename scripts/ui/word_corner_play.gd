class_name WordCornerPlay
extends Control
## Session 1 - HOME / Activity 4: PLAY (Home Word Hunt).
##
## Two parts of ten items each. Part 1 asks the learner to pick a requested target word from
## exactly two choices. Part 2 keeps the sentence "It is a bag." and asks the learner to find
## the requested word inside it; when that word is absent, the learner must use the separate
## word cards. All twenty items are supplied content and must not be reordered or reworded.
##
## This is a standalone production screen hosted by ActivityOverlay3D, mirroring the LEARN,
## EXPLORE and SIMULATE activities. Results live in `home_word_corner["step4_play"]` so they
## never overwrite the legacy in-hub step4 record or the other three activities.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")

const HUB_SCENE: String = "res://scenes/ui/HomeWordCorner.tscn"
const ART_ROOM: Texture2D = preload("res://assets/art/word_corner/room_interior.svg")
const ART_GUIDE: Texture2D = preload("res://assets/art/word_corner/guide_girl.svg")
const ART_BAG: Texture2D = preload("res://assets/art/word_corner/bag_picture.svg")
const ART_BAG_HERE: Texture2D = preload("res://assets/art/word_corner/bag_here_picture.svg")
const ART_CHILD_ROOM: Texture2D = preload("res://assets/art/word_corner/child_room_picture.svg")

const TARGETS: Array[String] = ["the", "a", "to", "is", "it"]

## Each picture clue illustrates an example sentence that really contains the requested
## word. "the" and "to" are absent from the fixed Part 2 sentence, so a bag alone would not
## help a learner find them; their clues use the approved example sentences instead.
const PICTURES: Dictionary = {
	"bag": ART_BAG,
	"bag_here": ART_BAG_HERE,
	"child_room": ART_CHILD_ROOM,
}
const PICTURE_CAPTIONS: Dictionary = {
	"bag": "a bag",
	"bag_here": "the bag is here",
	"child_room": "going to the room",
}
const SENTENCE: String = "It is a bag."

## Exact client sequence. The answer is the requested target, never a button position.
const PART1: Array = [
	{"target": "the", "choices": ["the", "a"]},
	{"target": "a", "choices": ["to", "a"]},
	{"target": "to", "choices": ["to", "it"]},
	{"target": "is", "choices": ["the", "is"]},
	{"target": "it", "choices": ["it", "a"]},
	{"target": "the", "choices": ["to", "the"]},
	{"target": "is", "choices": ["is", "it"]},
	{"target": "a", "choices": ["a", "the"]},
	{"target": "it", "choices": ["to", "it"]},
	{"target": "to", "choices": ["to", "is"]},
]

const PART2: Array = [
	{"target": "it", "in_sentence": true},
	{"target": "is", "in_sentence": true},
	{"target": "a", "in_sentence": true},
	{"target": "the", "in_sentence": false},
	{"target": "to", "in_sentence": false},
	{"target": "it", "in_sentence": true},
	{"target": "a", "in_sentence": true},
	{"target": "is", "in_sentence": true},
	{"target": "the", "in_sentence": false},
	{"target": "to", "in_sentence": false},
]

const INTRO_STEPS: Array[String] = [
	"1. Look at the word cards and listen carefully to the audio.",
	"2. Tap the correct word from the two choices shown on the screen.",
	"3. Find all five target words: the, a, to, is, and it.",
	"4. Next, find the target words in the sentence \"It is a bag.\"",
	"5. Use the picture hints and listen again if you need help.",
	"6. Complete the activity to record your score and review the words you missed.",
]
const CHALLENGE: String = (
	"Can you find all five words correctly? Keep practicing and do your best!")
const PART2_INSTRUCTION: String = (
	"Look at the sentence and tap the requested word. "
	+ "If the word is not in the sentence, find it on the separate word cards.")
const ABSENT_DIRECTION: String = (
	"This word is not in the sentence. Tap it on the word cards below.")

const DESTINATION_TEXT: String = "DESTINATION: HOME"
const HOME_TEXT: String = "HOME"
const FALLBACK_NAME: String = "Learner"
const WELCOME_TEXT: String = "Let's find the words together!"
const GUIDE_CORRECT_TEXT: String = "Great job! Well done!"
const GUIDE_WRONG_TEXT: String = "Good try! Listen again."

const INK: Color = Color(0.18, 0.12, 0.07)
const CREAM: Color = Color(1.0, 0.98, 0.92)
const WOOD: Color = Color(0.66, 0.44, 0.24)
const WOOD_DARK: Color = Color(0.27, 0.15, 0.07)
const BLUE: Color = Color(0.17, 0.46, 0.82)
const GREEN: Color = Color(0.20, 0.58, 0.30)
const RED: Color = Color(0.72, 0.26, 0.24)
const GOLD: Color = Color(1.0, 0.94, 0.72)
const GOLD_EDGE: Color = Color(0.82, 0.56, 0.12)
const CHOICE_COLOR: Color = Color(1.0, 0.96, 0.84)

## Test hooks: keep navigation inside the harness and make timing deterministic.
static var suppress_navigation: bool = false

## Public state for regression tests.
var item_index: int = 0
var score: int = 0
var missed: Array[String] = []
var answered: bool = false
var tried: bool = false
var completed: bool = false
var show_intro: bool = true
var hint_shown: bool = false
var completion_recorded: bool = false
var home_press_count: int = 0
var last_listen_request: String = ""
var last_listen_ok: bool = false
var last_tapped: String = ""
var next_press_count: int = 0

var _generation: int = 0
var _score_label: Label = null
var _status_label: Label = null
var _status_is_listening: bool = false
var _welcome_label: Label = null
var _feedback_label: Label = null
var _hint_panel: PanelContainer = null
var _choice_buttons: Array[Button] = []

## Score is written once per completed run, no matter how often NEXT or HOME is pressed.
func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	_rebuild()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func _on_viewport_resized() -> void:
	_rebuild()


func _layout_size() -> Vector2:
	var view: Vector2 = get_viewport().get_visible_rect().size
	if view.length_squared() <= 1.0:
		view = UIKit.DESIGN_SIZE
	return view


func _portrait() -> bool:
	var view: Vector2 = _layout_size()
	return view.y > view.x


func _compact_landscape() -> bool:
	return not _portrait() and _layout_size().y <= 720.0


func _narrow_landscape() -> bool:
	return _compact_landscape() and _layout_size().x <= 900.0


func _lv(normal: float, compact: float, narrow: float) -> float:
	if _narrow_landscape():
		return narrow
	if _compact_landscape():
		return compact
	return normal


func _fs(desktop: int, mobile: int) -> int:
	var view: Vector2 = _layout_size()
	var width: float = view.x
	var base: int = desktop
	if width < 1100.0:
		base = (maxi(mobile, int(round(float(desktop) * 0.95)))
			if width >= 900.0 else mobile)
	if _compact_landscape():
		var ratio: float = clampf(view.y / 680.0, 0.66, 1.0)
		if _narrow_landscape():
			ratio *= 0.84
		return maxi(11, int(round(float(base) * ratio)))
	return base


func _clear() -> void:
	_generation += 1
	Session1Audio.stop_voice()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_score_label = null
	_status_label = null
	_status_is_listening = false
	_welcome_label = null
	_feedback_label = null
	_hint_panel = null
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

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "PageScroll"
	UIKit.full_rect(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = (ScrollContainer.SCROLL_MODE_AUTO if _portrait()
		else ScrollContainer.SCROLL_MODE_DISABLED)
	add_child(scroll)

	var page: MarginContainer = MarginContainer.new()
	page.name = "Page"
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var side: float = clampf(UIKit.safe_inset(size.x, true), 14.0, 34.0)
	var vertical: float = (_lv(8.0, 2.0, 1.0) if _compact_landscape()
		else clampf(UIKit.safe_inset(size.y, false), 5.0, 8.0))
	page.add_theme_constant_override("margin_left", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_right", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_top", int(round(UIKit.px(vertical))))
	page.add_theme_constant_override("margin_bottom", int(round(UIKit.px(vertical))))
	scroll.add_child(page)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "PageColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = (Control.SIZE_EXPAND_FILL if not _portrait()
		else Control.SIZE_SHRINK_BEGIN)
	column.add_theme_constant_override("separation", int(round(UIKit.px(0.0))))
	page.add_child(column)

	column.add_child(_build_top_row())
	column.add_child(_build_header())
	var header_balance: Control = UIKit.spacer(0.0, true)
	header_balance.name = "HeaderBalance"
	column.add_child(header_balance)
	column.add_child(_build_intro() if show_intro else (
		_build_completion() if completed else _build_activity()))
	var floor_balance: Control = UIKit.spacer(0.0, true)
	floor_balance.name = "FloorBalance"
	column.add_child(floor_balance)


# -----------------------------------------------------------------------------
# Header
# -----------------------------------------------------------------------------

func _build_top_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TopRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	var sign: PanelContainer = PanelContainer.new()
	sign.name = "DestinationSign"
	var wood: StyleBoxFlat = _flat_box(WOOD, 14)
	wood.set_border_width_all(maxi(3, int(round(UIKit.px(5.0)))))
	wood.border_color = WOOD_DARK
	wood.content_margin_left = UIKit.px(16.0)
	wood.content_margin_right = UIKit.px(16.0)
	wood.content_margin_top = UIKit.px(5.0)
	wood.content_margin_bottom = UIKit.px(6.0)
	sign.add_theme_stylebox_override("panel", wood)
	var sign_row: HBoxContainer = HBoxContainer.new()
	sign.add_child(sign_row)
	var house: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_ICON_HOME, Vector2(UIKit.px(24.0), UIKit.px(24.0)))
	house.modulate = Color(1.0, 0.92, 0.72)
	sign_row.add_child(house)
	var label: Label = UIKit.display_label(DESTINATION_TEXT, 18, CREAM)
	label.name = "DestinationLabel"
	label.add_theme_font_size_override("font_size", _fs(18, 18))
	label.add_theme_color_override("font_outline_color", WOOD_DARK)
	label.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(2.0)))))
	sign_row.add_child(label)
	row.add_child(sign)

	var spacer: Control = Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	var home_w: float = _lv(148.0, 120.0, 108.0)
	var home_h: float = _lv(68.0, 56.0, 48.0)
	var home: Button = _pill_button(HOME_TEXT, true, Vector2(home_w, home_h))
	if _compact_landscape():
		home.custom_minimum_size = Vector2(
			maxf(UIKit.px(home_w), 104.0), maxf(UIKit.px(home_h), 44.0))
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
	var guide_slot: Control = Control.new()
	guide_slot.name = "GuideArea"
	guide_slot.custom_minimum_size = Vector2(
		UIKit.px(_lv(320.0, 250.0, 200.0)), UIKit.px(_lv(160.0, 112.0, 92.0)))
	guide_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(guide_slot)

	var centre: VBoxContainer = VBoxContainer.new()
	centre.name = "TitleCentre"
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.alignment = BoxContainer.ALIGNMENT_CENTER
	centre.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	row.add_child(centre)

	var sign_size: Vector2 = UIKit.svec(Vector2(
		_lv(300.0, 230.0, 200.0), _lv(158.0, 108.0, 88.0)))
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
	var title_text: String = "%s's Word Corner" % profile_name
	var hidden_title: Label = Label.new()
	hidden_title.name = "PlayerTitle"
	hidden_title.text = title_text
	hidden_title.visible = false
	sign.add_child(hidden_title)
	var inner: Rect2 = ArtLibrary.logo_inner_rect(Rect2(Vector2.ZERO, sign_size))
	var first: Label = UIKit.display_label("%s's" % profile_name, 22, Color(1.0, 0.95, 0.78))
	first.name = "TitleName"
	first.add_theme_font_size_override("font_size", _fs(24, 22))
	first.add_theme_color_override("font_outline_color", Color(0.24, 0.11, 0.04))
	first.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(3.0)))))
	first.position = Vector2(inner.position.x, inner.position.y)
	first.size = Vector2(inner.size.x, inner.size.y * 0.44)
	sign.add_child(first)
	var second: Label = UIKit.display_label("Word Corner", 22, Color(1.0, 0.95, 0.78))
	second.name = "TitleWords"
	second.add_theme_font_size_override("font_size", _fs(24, 22))
	second.add_theme_color_override("font_outline_color", Color(0.24, 0.11, 0.04))
	second.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(3.0)))))
	second.position = Vector2(inner.position.x, inner.position.y + inner.size.y * 0.48)
	second.size = Vector2(inner.size.x, inner.size.y * 0.46)
	sign.add_child(second)

	var play_chip: PanelContainer = PanelContainer.new()
	play_chip.name = "PlayBadge"
	play_chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var chip_box: StyleBoxFlat = _flat_box(Color(0.86, 0.97, 0.88), int(round(UIKit.px(14.0))))
	chip_box.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	chip_box.border_color = GREEN
	chip_box.content_margin_left = UIKit.px(18.0)
	chip_box.content_margin_right = UIKit.px(18.0)
	chip_box.content_margin_top = UIKit.px(2.0)
	chip_box.content_margin_bottom = UIKit.px(2.0)
	play_chip.add_theme_stylebox_override("panel", chip_box)
	var play_label: Label = UIKit.display_label("PLAY", 18, GREEN)
	play_label.name = "PlayIdentity"
	play_label.add_theme_font_size_override("font_size", _fs(18, 18))
	play_label.add_theme_constant_override("outline_size", 0)
	play_chip.add_child(play_label)
	centre.add_child(play_chip)

	var words: PanelContainer = PanelContainer.new()
	words.name = "TargetWords"
	words.custom_minimum_size = Vector2(
		UIKit.px(_lv(410.0, 340.0, 300.0)), UIKit.px(_lv(30.0, 22.0, 18.0)))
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
	words.add_child(word_row)
	var caption: Label = UIKit.body_medium_label("Target words:", 14, true)
	caption.add_theme_font_size_override("font_size", _fs(15, 16))
	caption.add_theme_color_override("font_color", Color(0.55, 0.32, 0.12))
	caption.add_theme_constant_override("outline_size", 0)
	word_row.add_child(caption)
	var list: Label = UIKit.display_label("the   a   to   is   it", 19, Color(0.72, 0.20, 0.20))
	list.name = "TargetWordList"
	list.add_theme_font_size_override("font_size", _fs(21, 20))
	word_row.add_child(list)
	centre.add_child(words)

	var guide_h: float = _lv(191.0, 125.0, 108.0)
	var guide_w: float = _lv(118.0, 78.0, 68.0)
	var figure: TextureRect = ArtLibrary.sprite(
		ART_GUIDE, Vector2(UIKit.px(guide_w), UIKit.px(guide_h)))
	figure.name = "GuideFigure"
	figure.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	figure.offset_left = -UIKit.px(guide_w + 14.0)
	figure.offset_right = -UIKit.px(4.0)
	figure.offset_top = -UIKit.px(guide_h)
	figure.offset_bottom = -UIKit.px(2.0)
	guide_slot.add_child(figure)
	# A plain Panel keeps its offsets exactly, so changing the message can never resize or
	# reposition the bubble between gameplay states. The label is centred inside that fixed
	# rect and wraps within it.
	var bubble_w: float = _lv(190.0, 160.0, 140.0)
	var bubble_h: float = _lv(70.0, 60.0, 52.0)
	var bubble_top: float = _lv(6.0, 4.0, 2.0)
	var bubble: Panel = Panel.new()
	bubble.name = "WelcomeBubble"
	bubble.set_anchors_preset(Control.PRESET_TOP_LEFT)
	bubble.offset_left = UIKit.px(4.0)
	bubble.offset_right = UIKit.px(4.0 + bubble_w)
	bubble.offset_top = UIKit.px(bubble_top)
	bubble.offset_bottom = UIKit.px(bubble_top + bubble_h)
	var bb: StyleBoxFlat = _flat_box(CREAM, int(round(UIKit.px(14.0))))
	bb.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	bb.border_color = Color(0.92, 0.66, 0.28)
	bubble.add_theme_stylebox_override("panel", bb)
	var bubble_text: Label = UIKit.body_medium_label(WELCOME_TEXT, 14, true, true)
	bubble_text.name = "WelcomeText"
	bubble_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	bubble_text.offset_left = UIKit.px(8.0)
	bubble_text.offset_right = -UIKit.px(8.0)
	bubble_text.offset_top = UIKit.px(4.0)
	bubble_text.offset_bottom = -UIKit.px(4.0)
	bubble_text.add_theme_font_size_override("font_size", _fs(14, 15))
	bubble_text.add_theme_color_override("font_color", INK)
	bubble_text.add_theme_constant_override("outline_size", 0)
	bubble_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bubble_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bubble_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble_text.clip_text = true
	bubble.add_child(bubble_text)
	_welcome_label = bubble_text
	guide_slot.add_child(bubble)
	var tail: BubbleTail = BubbleTail.new()
	tail.name = "BubbleTail"
	tail.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tail.offset_left = UIKit.px(4.0 + bubble_w - 34.0)
	tail.offset_right = UIKit.px(4.0 + bubble_w)
	tail.offset_top = UIKit.px(bubble_top + bubble_h)
	tail.offset_bottom = UIKit.px(bubble_top + bubble_h + 16.0)
	guide_slot.add_child(tail)
	return row


# -----------------------------------------------------------------------------
# Intro, activity and completion
# -----------------------------------------------------------------------------

func _build_intro() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "IntroPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var box: StyleBoxFlat = _flat_box(CREAM, int(round(UIKit.px(16.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	box.border_color = Color(0.84, 0.60, 0.28)
	box.content_margin_left = UIKit.px(14.0)
	box.content_margin_right = UIKit.px(14.0)
	box.content_margin_top = UIKit.px(8.0)
	box.content_margin_bottom = UIKit.px(8.0)
	panel.add_theme_stylebox_override("panel", box)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(round(UIKit.px(_lv(4.0, 2.0, 1.0)))))
	panel.add_child(column)

	var heading: Label = UIKit.display_label("HOME WORD HUNT - PLAY", 26, Color(0.18, 0.42, 0.22))
	heading.name = "IntroTitle"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", _fs(26, 27))
	heading.add_theme_constant_override("outline_size", 0)
	column.add_child(heading)

	for step: String in INTRO_STEPS:
		var line: Label = UIKit.body_medium_label(step, 15, true, true)
		line.add_theme_font_size_override("font_size", _fs(15, 16))
		line.add_theme_color_override("font_color", INK)
		line.add_theme_constant_override("outline_size", 0)
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_child(line)

	var challenge: Label = UIKit.body_medium_label(CHALLENGE, 16, true, true)
	challenge.name = "ChallengeText"
	challenge.add_theme_font_size_override("font_size", _fs(16, 17))
	challenge.add_theme_color_override("font_color", Color(0.52, 0.26, 0.08))
	challenge.add_theme_constant_override("outline_size", 0)
	challenge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(challenge)

	var start: Button = _pill_button("START PLAY", true, Vector2(180.0, 52.0))
	start.name = "StartButton"
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.pressed.connect(_on_start_pressed)
	column.add_child(start)
	return panel


func _build_activity() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ActivityPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var box: StyleBoxFlat = _flat_box(CREAM, int(round(UIKit.px(16.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	box.border_color = Color(0.84, 0.60, 0.28)
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(6.0)
	box.content_margin_bottom = UIKit.px(6.0)
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(8.0, 4.0, 2.0)))))
	panel.add_child(column)

	var progress_row: HBoxContainer = HBoxContainer.new()
	progress_row.name = "ProgressRow"
	var part_label: Label = UIKit.display_label(
		"PART %d OF 2" % _current_part(), 19, INK)
	part_label.name = "PartLabel"
	part_label.add_theme_font_size_override("font_size", _fs(19, 18))
	part_label.add_theme_constant_override("outline_size", 0)
	part_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_row.add_child(part_label)
	var progress: Label = UIKit.display_label(_progress_text(), 19, INK)
	progress.name = "ProgressText"
	progress.add_theme_font_size_override("font_size", _fs(19, 18))
	progress.add_theme_constant_override("outline_size", 0)
	progress_row.add_child(progress)
	var star_row: HBoxContainer = HBoxContainer.new()
	star_row.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	star_row.add_child(ArtLibrary.sprite(
		ArtLibrary.UI_STAR, Vector2(UIKit.px(22.0), UIKit.px(22.0))))
	var score_label: Label = UIKit.display_label(
		"Score: %d / %d" % [score, PART1.size() + PART2.size()], 19, Color(0.48, 0.30, 0.08))
	score_label.name = "ScoreCount"
	score_label.add_theme_font_size_override("font_size", _fs(19, 18))
	score_label.add_theme_constant_override("outline_size", 0)
	star_row.add_child(score_label)
	_score_label = score_label
	progress_row.add_child(star_row)
	column.add_child(progress_row)

	var body: BoxContainer = (
		VBoxContainer.new() if _portrait() else HBoxContainer.new())
	body.name = "ActivityBody"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(14.0, 8.0, 4.0)))))
	column.add_child(body)

	var picture: PanelContainer = PanelContainer.new()
	picture.name = "PicturePanel"
	picture.custom_minimum_size = Vector2(
		UIKit.px(_lv(170.0, 122.0, 100.0)), UIKit.px(_lv(184.0, 132.0, 108.0)))
	var pic_box: StyleBoxFlat = _flat_box(Color(1.0, 0.97, 0.88), int(round(UIKit.px(18.0))))
	pic_box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	pic_box.border_color = Color(0.70, 0.50, 0.24)
	picture.add_theme_stylebox_override("panel", pic_box)
	var pic_col: VBoxContainer = VBoxContainer.new()
	pic_col.alignment = BoxContainer.ALIGNMENT_CENTER
	picture.add_child(pic_col)
	var pic_px: float = _lv(150.0, 104.0, 84.0)
	var picture_key: String = _picture_key()
	var clue_texture: Texture2D = PICTURES.get(picture_key, ART_BAG) as Texture2D
	var bag: TextureRect = ArtLibrary.sprite(
		clue_texture, Vector2(UIKit.px(pic_px), UIKit.px(pic_px)))
	bag.name = "PictureClue"
	bag.set_meta("picture_key", picture_key)
	bag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pic_col.add_child(bag)
	var caption: Label = UIKit.body_medium_label(
		str(PICTURE_CAPTIONS.get(picture_key, "a bag")), 14, true)
	caption.add_theme_font_size_override("font_size", _fs(16, 16))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_color_override("font_color", INK)
	caption.add_theme_constant_override("outline_size", 0)
	pic_col.add_child(caption)
	body.add_child(picture)

	var right: VBoxContainer = VBoxContainer.new()
	right.name = "QuestionColumn"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(4.0, 2.0, 1.0)))))
	body.add_child(right)

	var request: Label = UIKit.display_label(
		"Find the word: %s" % str(_expected_answer()).to_lower(), 24,
		Color(0.34, 0.18, 0.07))
	request.name = "RequestedWord"
	request.add_theme_font_size_override("font_size", _fs(24, 25))
	request.add_theme_constant_override("outline_size", 0)
	request.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	request.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(request)

	var instruction: Label = UIKit.body_medium_label(
		PART2_INSTRUCTION if _current_part() == 2
		else "Listen to the word, then tap the matching word below.", 14, true, true)
	instruction.name = "InstructionText"
	instruction.add_theme_font_size_override("font_size", _fs(14, 15))
	instruction.add_theme_color_override("font_color", Color(0.40, 0.26, 0.12))
	instruction.add_theme_constant_override("outline_size", 0)
	instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instruction.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(instruction)

	var controls: HBoxContainer = HBoxContainer.new()
	controls.name = "ControlsRow"
	controls.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	right.add_child(controls)
	var listen: Button = _listen_button()
	listen.name = "ListenButton"
	listen.pressed.connect(_on_listen_pressed)
	controls.add_child(listen)
	var hint: Button = _hint_button()
	hint.name = "HintButton"
	hint.pressed.connect(_on_hint_pressed)
	controls.add_child(hint)
	_status_label = UIKit.body_medium_label("", 13, true, true)
	_status_label.name = "AudioStatus"
	_status_label.add_theme_font_size_override("font_size", _fs(13, 14))
	_status_label.add_theme_color_override("font_color", Color(0.40, 0.30, 0.18))
	_status_label.add_theme_constant_override("outline_size", 0)
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(_status_label)

	# A matching invisible slot holds the hint's height, so showing or hiding the hint
	# cannot move the sentence, choices, feedback or NEXT.
	var hint_reserve: Control = Control.new()
	hint_reserve.name = "HintReserve"
	hint_reserve.custom_minimum_size = Vector2(0.0, _hint_slot_height())
	hint_reserve.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_reserve.visible = not hint_shown
	right.add_child(hint_reserve)
	_hint_panel = _build_hint_panel()
	_hint_panel.visible = hint_shown
	right.add_child(_hint_panel)

	if _current_part() == 1:
		var choices: HBoxContainer = HBoxContainer.new()
		choices.name = "ChoiceRow"
		choices.alignment = BoxContainer.ALIGNMENT_CENTER
		choices.add_theme_constant_override("separation", int(
			round(UIKit.px(_lv(12.0, 6.0, 3.0)))))
		right.add_child(choices)
		_choice_buttons.clear()
		for choice: String in (PART1[_item()]["choices"] as Array):
			var button: Button = _choice_card(choice)
			button.pressed.connect(_on_choice_pressed.bind(choice, button))
			choices.add_child(button)
			_choice_buttons.append(button)
	else:
		right.add_child(_build_sentence_area())

	var action_region: HBoxContainer = HBoxContainer.new()
	action_region.name = "ActionRegion"
	action_region.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_region.custom_minimum_size = Vector2(
		0.0, maxf(UIKit.px(_lv(52.0, 44.0, 44.0)), 44.0))
	action_region.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	right.add_child(action_region)
	var feedback: PanelContainer = PanelContainer.new()
	feedback.name = "FeedbackPanel"
	feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feedback.size_flags_vertical = Control.SIZE_EXPAND_FILL
	feedback.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	action_region.add_child(feedback)
	var next: Button = _pill_button("NEXT", true, Vector2(120.0, 48.0))
	next.name = "NextButton"
	next.visible = false
	next.custom_minimum_size = Vector2(
		maxf(UIKit.px(120.0), 100.0), maxf(UIKit.px(_lv(52.0, 44.0, 44.0)), 44.0))
	next.pressed.connect(_on_next_pressed)
	action_region.add_child(next)
	return panel


func _build_sentence_area() -> Control:
	var holder: VBoxContainer = VBoxContainer.new()
	holder.name = "SentenceArea"
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	var in_sentence: bool = bool(PART2[_item() - PART1.size()].get("in_sentence", false))
	var tokens: Array[String] = []
	for raw: Variant in SENTENCE.split(" "):
		tokens.append(str(raw).strip_edges().trim_suffix(".").trim_suffix(","))
	if in_sentence:
		var sentence_row: HBoxContainer = HBoxContainer.new()
		sentence_row.name = "SentenceWordRow"
		sentence_row.alignment = BoxContainer.ALIGNMENT_CENTER
		sentence_row.add_theme_constant_override("separation", int(
			round(UIKit.px(_lv(8.0, 4.0, 2.0)))))
		holder.add_child(sentence_row)
		_choice_buttons.clear()
		for token: String in tokens:
			var button: Button = _choice_card(token)
			button.pressed.connect(_on_choice_pressed.bind(token, button))
			sentence_row.add_child(button)
			_choice_buttons.append(button)
	else:
		var plain: Label = UIKit.display_label(SENTENCE, 24, Color(0.18, 0.42, 0.22))
		plain.name = "SentenceText"
		plain.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plain.add_theme_font_size_override("font_size", _fs(24, 25))
		plain.add_theme_constant_override("outline_size", 0)
		holder.add_child(plain)
		var direction: Label = UIKit.body_medium_label(ABSENT_DIRECTION, 14, true, true)
		direction.name = "AbsentDirection"
		direction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		direction.add_theme_font_size_override("font_size", _fs(14, 15))
		direction.add_theme_color_override("font_color", Color(0.52, 0.26, 0.08))
		direction.add_theme_constant_override("outline_size", 0)
		direction.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		holder.add_child(direction)
		var cards: HBoxContainer = HBoxContainer.new()
		cards.name = "WordCardRow"
		cards.alignment = BoxContainer.ALIGNMENT_CENTER
		cards.add_theme_constant_override("separation", int(
			round(UIKit.px(_lv(8.0, 4.0, 2.0)))))
		holder.add_child(cards)
		_choice_buttons.clear()
		for word: String in TARGETS:
			var button: Button = _choice_card(word)
			button.pressed.connect(_on_choice_pressed.bind(word, button))
			cards.add_child(button)
			_choice_buttons.append(button)
	return holder


func _build_hint_panel() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "HintPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(0.0, _hint_slot_height())
	var box: StyleBoxFlat = _flat_box(GOLD, int(round(UIKit.px(12.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	box.border_color = GOLD_EDGE
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(2.0)
	box.shadow_color = Color(0.36, 0.24, 0.06, 0.18)
	box.shadow_size = int(round(UIKit.px(4.0)))
	panel.add_theme_stylebox_override("panel", box)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	panel.add_child(row)
	var bulb: HintBulb = HintBulb.new()
	bulb.name = "HintBulb"
	var bulb_px: float = _lv(24.0, 20.0, 16.0)
	bulb.custom_minimum_size = Vector2(UIKit.px(bulb_px), UIKit.px(bulb_px))
	bulb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bulb)
	var title: Label = UIKit.display_label("HINT", 14, Color(0.50, 0.28, 0.04))
	title.name = "HintLabel"
	title.add_theme_font_size_override("font_size", _fs(14, 15))
	title.add_theme_constant_override("outline_size", 0)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)
	var text: Label = UIKit.body_medium_label(_hint_text(), 14, true, true)
	text.name = "HintText"
	text.add_theme_font_size_override("font_size", _fs(14, 15))
	text.add_theme_color_override("font_color", Color(0.36, 0.22, 0.07))
	text.add_theme_constant_override("outline_size", 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(text)
	return panel


func _hint_text() -> String:
	if _current_part() == 2:
		if bool(PART2[_item() - PART1.size()].get("in_sentence", false)):
			return "Look for this word inside the sentence. Tap it there."
		return ABSENT_DIRECTION
	return "Listen to the word. Look at the picture. Tap the word you hear."


func _build_completion() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CompletionPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.96, 0.84), int(round(UIKit.px(16.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	box.border_color = Color(0.86, 0.58, 0.22)
	panel.add_theme_stylebox_override("panel", box)
	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	panel.add_child(column)

	var trophy: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_ICON_REWARD, Vector2(UIKit.px(52.0), UIKit.px(52.0)))
	trophy.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(trophy)
	var heading: Label = UIKit.display_label("PLAY Complete!", 26, Color(0.22, 0.48, 0.24))
	heading.name = "CompletionTitle"
	heading.add_theme_font_size_override("font_size", _fs(26, 27))
	heading.add_theme_constant_override("outline_size", 0)
	column.add_child(heading)

	var score_label: Label = UIKit.display_label(
		"Total score: %d / %d" % [score, PART1.size() + PART2.size()], 22, INK)
	score_label.name = "CompletionScore"
	score_label.add_theme_font_size_override("font_size", _fs(22, 22))
	score_label.add_theme_constant_override("outline_size", 0)
	column.add_child(score_label)
	var correct: Label = UIKit.body_medium_label("Correct answers: %d" % score, 16, true)
	correct.name = "CompletionCorrect"
	correct.add_theme_font_size_override("font_size", _fs(16, 17))
	correct.add_theme_constant_override("outline_size", 0)
	column.add_child(correct)
	var missed_text: String = ", ".join(missed) if not missed.is_empty() else "none"
	var practice: Label = UIKit.body_medium_label(
		"Missed answers: %d - Words to practise: %s" % [missed.size(), missed_text],
		16, true, true)
	practice.name = "MissedReview"
	practice.add_theme_font_size_override("font_size", _fs(16, 17))
	practice.add_theme_color_override("font_color", Color(0.45, 0.24, 0.10))
	practice.add_theme_constant_override("outline_size", 0)
	practice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(practice)
	var cheer: Label = UIKit.body_medium_label(
		"Great job! You practised all five target words.", 16, true, true)
	cheer.name = "CompletionMessage"
	cheer.add_theme_font_size_override("font_size", _fs(16, 17))
	cheer.add_theme_constant_override("outline_size", 0)
	column.add_child(cheer)
	var back: Button = _pill_button("BACK TO ACTIVITY HUB", true, Vector2(280.0, 52.0))
	back.name = "BackToHub"
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_on_home_pressed)
	column.add_child(back)
	return panel


# -----------------------------------------------------------------------------
# Gameplay
# -----------------------------------------------------------------------------

func _item() -> int:
	return clampi(item_index, 0, PART1.size() + PART2.size() - 1)


func _current_part() -> int:
	return 1 if item_index < PART1.size() else 2


func _expected_answer() -> String:
	return str(PART1[_item()]["target"]) if _current_part() == 1 \
		else str(PART2[_item() - PART1.size()]["target"])


## Part 2 always illustrates the fixed sentence; Part 1 uses the word's example sentence.
func _picture_key() -> String:
	if _current_part() == 2:
		return "bag"
	var target: String = _expected_answer()
	if target == "the":
		return "bag_here"
	if target == "to":
		return "child_room"
	return "bag"


## Fixed slot height for the revealable hint. The reserve and the panel share this exact
## value so toggling the hint never changes the height of the question column.
func _hint_slot_height() -> float:
	return maxf(UIKit.px(_lv(34.0, 28.0, 28.0)), 26.0)


func _progress_text() -> String:
	if _current_part() == 1:
		return "Item %d of %d" % [item_index + 1, PART1.size()]
	return "Item %d of %d" % [item_index - PART1.size() + 1, PART2.size()]


func _normalise_word(value: String) -> String:
	return value.strip_edges().to_lower().trim_suffix(".").trim_suffix(",") \
		.trim_suffix("!").trim_suffix("?")


func _on_start_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	show_intro = false
	_rebuild()


func _process(_delta: float) -> void:
	# A "Listening..." label must never outlive the sound it describes.
	if _status_is_listening and not AudioManager.is_voice_playing():
		_clear_listening_status()


func _clear_listening_status() -> void:
	_status_is_listening = false
	if _status_label != null and is_instance_valid(_status_label):
		_status_label.text = ""


func _on_listen_pressed() -> void:
	if completed or show_intro:
		return
	_generation += 1
	_clear_listening_status()
	last_listen_request = SENTENCE if _current_part() == 2 else str(_expected_answer())
	last_listen_ok = (Session1Audio.play_sentence(last_listen_request)
		if _current_part() == 2 else Session1Audio.play_word(last_listen_request))
	if last_listen_ok:
		_status_is_listening = true
		if _status_label != null and is_instance_valid(_status_label):
			_status_label.text = "Listening to the sentence."
	elif _status_label != null and is_instance_valid(_status_label):
		_status_label.text = "No recording yet - use the picture and the hint."


func _on_hint_pressed() -> void:
	if completed or show_intro:
		return
	hint_shown = not hint_shown
	if _hint_panel != null and is_instance_valid(_hint_panel):
		_hint_panel.visible = hint_shown
	var reserve: Control = find_child("HintReserve", true, false) as Control
	if reserve != null:
		reserve.visible = not hint_shown


func _record_miss(word: String) -> void:
	var normalised: String = _normalise_word(word)
	for existing: String in missed:
		if _normalise_word(existing) == normalised:
			return
	missed.append(normalised)


func _set_choice_style(button: Button, state: String) -> void:
	if button == null or not is_instance_valid(button):
		return
	var fill: Color = CHOICE_COLOR
	var edge: Color = Color(0.72, 0.48, 0.22)
	var border: float = 3.0
	if state == "correct":
		fill = Color(0.84, 0.96, 0.87)
		edge = Color(0.24, 0.58, 0.28)
		border = 4.0
	elif state == "wrong":
		fill = Color(1.0, 0.82, 0.85)
		edge = Color(0.74, 0.28, 0.34)
		border = 4.0
	button.add_theme_stylebox_override("normal", _choice_box(fill, edge, border))
	button.add_theme_stylebox_override("hover", _choice_box(
		Color(1.0, 0.99, 0.93), edge, border))
	button.add_theme_stylebox_override("pressed", _choice_box(
		fill.darkened(0.12), edge.darkened(0.10), border))
	button.add_theme_stylebox_override("hover_pressed", _choice_box(
		fill.darkened(0.12), edge.darkened(0.10), border))
	button.add_theme_stylebox_override("disabled", _choice_box(fill, edge, border))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _on_choice_pressed(chosen_text: String, chosen: Button) -> void:
	if answered or completed or show_intro:
		return
	last_tapped = chosen_text
	var correct: bool = _normalise_word(chosen_text) == _normalise_word(_expected_answer())
	_generation += 1
	Session1Audio.stop_voice()
	_clear_listening_status()
	for button: Button in _choice_buttons:
		_set_choice_style(button, "normal")
	if correct:
		answered = true
		score += 1
		if _score_label != null and is_instance_valid(_score_label):
			_score_label.text = "Score: %d / %d" % [score, PART1.size() + PART2.size()]
		_set_choice_style(chosen, "correct")
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_set_guide_reaction(GUIDE_CORRECT_TEXT)
		_show_feedback("Great job! Correct answer!", true)
		_reveal_next()
	else:
		tried = true
		_record_miss(_expected_answer())
		_set_choice_style(chosen, "wrong")
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_set_guide_reaction(GUIDE_WRONG_TEXT)
		_show_feedback("Try again! Listen carefully.", false)
		for button: Button in _choice_buttons:
			if button != chosen and is_instance_valid(button):
				button.disabled = false


func _show_feedback(message: String, success: bool) -> void:
	var panel: PanelContainer = find_child("FeedbackPanel", true, false) as PanelContainer
	if panel == null:
		return
	for child: Node in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	var box: StyleBoxFlat = _flat_box(
		Color(0.86, 0.97, 0.88) if success else Color(1.0, 0.86, 0.88),
		int(round(UIKit.px(12.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	box.border_color = Color(0.30, 0.62, 0.32) if success else Color(0.78, 0.36, 0.40)
	panel.add_theme_stylebox_override("panel", box)
	var label: Label = UIKit.body_medium_label(message, 16, true, true)
	label.name = "Feedback"
	label.add_theme_font_size_override("font_size", _fs(16, 17))
	label.add_theme_color_override("font_color", GREEN if success else RED)
	label.add_theme_constant_override("outline_size", 0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(label)
	_feedback_label = label


func _reveal_next() -> void:
	var next: Button = find_child("NextButton", true, false) as Button
	if next != null:
		next.visible = true


func _set_guide_reaction(message: String) -> void:
	if _welcome_label != null and is_instance_valid(_welcome_label):
		_welcome_label.text = message


func _on_next_pressed() -> void:
	next_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	item_index += 1
	if item_index >= PART1.size() + PART2.size():
		_finish()
		return
	answered = false
	tried = false
	hint_shown = false
	_rebuild()


func _finish() -> void:
	completed = true
	if not completion_recorded:
		completion_recorded = true
		var d: Dictionary = GameState.home_word_corner.duplicate(true)
		d["step4_play"] = {
			"correct": score,
			"total": PART1.size() + PART2.size(),
			"missed": missed.duplicate(),
			"completed": true,
		}
		GameState.home_word_corner = d
		GameState.record_attempt("home", score, PART1.size() + PART2.size())
		GameState.record_competency("EN3VWK-I-1",
			float(score) / float(PART1.size() + PART2.size()))
		GameState.save_progress()
		Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
	_rebuild()


func _on_home_pressed() -> void:
	home_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	Session1Audio.stop_voice()
	_clear_listening_status()
	_generation += 1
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


func _choice_box(fill: Color, edge: Color, border: float) -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(fill, int(round(UIKit.px(16.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(border)))))
	box.border_color = edge
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.14)
	box.shadow_size = int(round(UIKit.px(4.0)))
	box.shadow_offset = Vector2(0.0, UIKit.px(2.0))
	return box


func _choice_card(text: String) -> Button:
	var node: Button = Button.new()
	node.name = "Choice_%s" % text
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var w: float = _lv(104.0, 84.0, 72.0)
	var h: float = _lv(64.0, 48.0, 44.0)
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(w), _lv(90.0, 80.0, 72.0)), maxf(UIKit.px(h), 44.0))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override("font_size", _fs(26, 26))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color"]:
		node.add_theme_color_override(state, INK)
	_set_choice_style(node, "normal")
	return node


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
	node.add_theme_font_size_override("font_size", _fs(18, 18))
	var ink: Color = CREAM if primary else INK
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, ink)
	var fill: Color = GREEN if primary else CREAM
	var edge: Color = Color(0.12, 0.36, 0.18) if primary else WOOD_DARK
	var normal: StyleBoxFlat = _flat_box(fill, int(round(UIKit.px(20.0))))
	normal.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	normal.border_color = edge
	normal.content_margin_left = UIKit.px(12.0)
	normal.content_margin_right = UIKit.px(12.0)
	normal.content_margin_top = UIKit.px(4.0)
	normal.content_margin_bottom = UIKit.px(4.0)
	node.add_theme_stylebox_override("normal", normal)
	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = fill.lightened(0.10)
	node.add_theme_stylebox_override("hover", hover)
	var pressed: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed.bg_color = fill.darkened(0.12)
	node.add_theme_stylebox_override("pressed", pressed)
	node.add_theme_stylebox_override("hover_pressed", pressed.duplicate())
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return node


func _listen_button() -> Button:
	var node: Button = Button.new()
	node.text = "LISTEN"
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.icon = ArtLibrary.UI_ACTIVITY_SOUND
	node.add_theme_constant_override("icon_max_width", int(round(UIKit.px(24.0))))
	node.add_theme_constant_override("h_separation", int(round(UIKit.px(6.0))))
	var w: float = _lv(150.0, 118.0, 104.0)
	var h: float = _lv(58.0, 48.0, 44.0)
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(w), _lv(120.0, 112.0, 104.0)), maxf(UIKit.px(h), 44.0))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override("font_size", _fs(18, 18))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, CREAM)
	var normal: StyleBoxFlat = _flat_box(BLUE, int(round(UIKit.px(20.0))))
	normal.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	normal.border_color = Color(0.10, 0.28, 0.55)
	normal.content_margin_left = UIKit.px(12.0)
	normal.content_margin_right = UIKit.px(12.0)
	normal.content_margin_top = UIKit.px(4.0)
	normal.content_margin_bottom = UIKit.px(4.0)
	node.add_theme_stylebox_override("normal", normal)
	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = BLUE.lightened(0.12)
	node.add_theme_stylebox_override("hover", hover)
	var pressed: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed.bg_color = BLUE.darkened(0.20)
	pressed.border_color = Color(0.06, 0.18, 0.38)
	node.add_theme_stylebox_override("pressed", pressed)
	node.add_theme_stylebox_override("hover_pressed", pressed.duplicate())
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return node


func _hint_button() -> Button:
	var node: Button = Button.new()
	node.text = "HINT"
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var w: float = _lv(150.0, 118.0, 104.0)
	var h: float = _lv(58.0, 48.0, 44.0)
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(w), _lv(120.0, 112.0, 104.0)), maxf(UIKit.px(h), 44.0))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override("font_size", _fs(18, 18))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, Color(0.42, 0.24, 0.04))
	var normal: StyleBoxFlat = _flat_box(GOLD, int(round(UIKit.px(20.0))))
	normal.set_border_width_all(maxi(3, int(round(UIKit.px(3.0)))))
	normal.border_color = GOLD_EDGE
	normal.content_margin_left = UIKit.px(12.0)
	normal.content_margin_right = UIKit.px(12.0)
	normal.content_margin_top = UIKit.px(4.0)
	normal.content_margin_bottom = UIKit.px(4.0)
	normal.shadow_color = Color(0.36, 0.24, 0.06, 0.24)
	normal.shadow_size = int(round(UIKit.px(4.0)))
	normal.shadow_offset = Vector2(0.0, UIKit.px(2.0))
	node.add_theme_stylebox_override("normal", normal)
	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(1.0, 0.99, 0.86)
	node.add_theme_stylebox_override("hover", hover)
	var pressed: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.96, 0.87, 0.58)
	node.add_theme_stylebox_override("pressed", pressed)
	node.add_theme_stylebox_override("hover_pressed", pressed.duplicate())
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return node


## Small hand-drawn bulb: recognisable at every landscape size without a new asset.
class HintBulb extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 1.0 or r.size.y <= 1.0:
			return
		var centre: Vector2 = Vector2(r.size.x * 0.5, r.size.y * 0.48)
		var radius: float = minf(r.size.x, r.size.y) * 0.26
		var ray_width: float = maxf(1.5, UIKit.px(2.0))
		for index: int in 8:
			var angle: float = TAU * float(index) / 8.0
			var direction: Vector2 = Vector2(cos(angle), sin(angle))
			draw_line(centre + direction * radius * 1.24,
				centre + direction * radius * 1.58, GOLD_EDGE, ray_width, true)
		draw_circle(centre, radius, Color(1.0, 0.85, 0.28))
		draw_arc(centre, radius, 0.0, TAU, 24, Color(0.62, 0.38, 0.06),
			maxf(1.5, UIKit.px(2.0)), true)
		var base_y: float = centre.y + radius * 0.86
		var base_h: float = r.size.y * 0.13
		var base_w: float = radius * 0.52
		var base: PackedVector2Array = PackedVector2Array([
			Vector2(centre.x - base_w, base_y), Vector2(centre.x + base_w, base_y),
			Vector2(centre.x + base_w * 0.72, base_y + base_h),
			Vector2(centre.x - base_w * 0.72, base_y + base_h)])
		draw_colored_polygon(base, Color(0.70, 0.44, 0.14))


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
			Vector2(0.0, 0.0), Vector2(r.size.x, 0.0), Vector2(r.size.x * 0.35, r.size.y)])
		draw_colored_polygon(points, CREAM)
		points.append(points[0])
		draw_polyline(points, Color(0.92, 0.66, 0.28), maxf(1.0, UIKit.px(2.0)), true)

class_name ChurchKindnessWords
extends Control
## CHURCH / Activity 3 - SIMULATE: The Kindness Words at Church.
##
## Client-locked sequence:
##   LISTEN -> TAP THE WORD -> FOLLOW THE SENTENCE -> UNDERSTAND THE SENTENCE
##
## Part 1 (10 items) reads "They went to the church." (items 1-5) and
## "We went to the church." (items 6-10), then asks for one word among three choices.
## A correct answer locks the choice, awards one point and one star, reads the sentence
## again, and highlights the five words from left to right before NEXT appears.
##
## Part 2 (10 items) shows the same sentences as five tappable word blocks. The learner
## must tap the word in the requested position (first word, went, to, the, last word).
## The handler checks the block's position and its text, so a word elsewhere never counts.
##
## Two supplemental comprehension questions follow the 20 required items and are scored
## separately. Only a real finish writes progression, and only through the existing
## GameState.record_word_trail_step("church", "step3", ...) convention.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WQType = preload("res://resources/ui/theme/WordQuestTypography.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const Session1Audio = preload("res://scripts/ui/session1_audio.gd")

const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"
const CHURCH_TEX: Texture2D = preload("res://assets/art/locations/church.svg")

const LOCATION_ID: String = "church"
const STEP_ID: String = "step3"
const SAVE_KEY: String = "church_activity3_simulate"
const DESTINATION_TEXT: String = "CHURCH"
const TITLE_TEXT: String = "The Kindness Words at Church"
const COMPLETION_TITLE: String = "THE KINDNESS WORDS AT CHURCH COMPLETED!"
const COMPLETION_MESSAGE: String = (
	"Amazing! You listened, recognized and followed the words in the sentences!")
const TOTAL_ITEMS: int = 20
const PART_SIZE: int = 10
const COMPREHENSION_TOTAL: int = 2

const TARGET_WORDS: Array[String] = ["they", "went", "to", "the", "we"]
## Church is a requested word in Part 1 items 5 and 10 even though it is not one of the
## five target vocabulary words. It is tracked for honest practice feedback.
const VOCAB_WORDS: Array[String] = ["they", "went", "to", "the", "we", "church"]

const DISCUSSION_TEXT: String = "At church, we listen, read, and show respect."
const DISCUSSION_QUESTIONS: Array[String] = []
const DISCUSSION_ANSWERS: Array[String] = []

const INSTRUCTIONS: Array[String] = [
	"Listen to the complete sentence.",
	"Find the missing word.",
	"Tap the correct word.",
	"Listen and follow the sentence.",
	"Tap the word in the correct position.",
	"Answer the two comprehension questions.",
]

## Part 1 - exact client sequence. Three choices per item: the correct word plus two
## distractors drawn from the same two sentences. "church" stays a target in items 5/10.
const PART1: Array[Dictionary] = [
	{"id": "p1_01", "part": 1, "sentence": "They went to the church.", "target": "they", "choices": ["went", "they", "we"]},
	{"id": "p1_02", "part": 1, "sentence": "They went to the church.", "target": "went", "choices": ["to", "went", "the"]},
	{"id": "p1_03", "part": 1, "sentence": "They went to the church.", "target": "to", "choices": ["they", "the", "to"]},
	{"id": "p1_04", "part": 1, "sentence": "They went to the church.", "target": "the", "choices": ["we", "went", "the"]},
	{"id": "p1_05", "part": 1, "sentence": "They went to the church.", "target": "church", "choices": ["they", "church", "went"]},
	{"id": "p1_06", "part": 1, "sentence": "We went to the church.", "target": "we", "choices": ["they", "to", "we"]},
	{"id": "p1_07", "part": 1, "sentence": "We went to the church.", "target": "went", "choices": ["they", "went", "we"]},
	{"id": "p1_08", "part": 1, "sentence": "We went to the church.", "target": "to", "choices": ["to", "we", "the"]},
	{"id": "p1_09", "part": 1, "sentence": "We went to the church.", "target": "the", "choices": ["went", "the", "they"]},
	{"id": "p1_10", "part": 1, "sentence": "We went to the church.", "target": "church", "choices": ["we", "church", "to"]},
]

## Part 2 - exact client sequence. Every item carries the expected block index so the
## handler can verify position as well as word.
const PART2: Array[Dictionary] = [
	{"id": "p2_01", "part": 2, "sentence": "They went to the church.", "request": "first word", "target": "They", "position": 0},
	{"id": "p2_02", "part": 2, "sentence": "They went to the church.", "request": "went", "target": "went", "position": 1},
	{"id": "p2_03", "part": 2, "sentence": "They went to the church.", "request": "to", "target": "to", "position": 2},
	{"id": "p2_04", "part": 2, "sentence": "They went to the church.", "request": "the", "target": "the", "position": 3},
	{"id": "p2_05", "part": 2, "sentence": "They went to the church.", "request": "last word", "target": "church", "position": 4},
	{"id": "p2_06", "part": 2, "sentence": "We went to the church.", "request": "first word", "target": "We", "position": 0},
	{"id": "p2_07", "part": 2, "sentence": "We went to the church.", "request": "went", "target": "went", "position": 1},
	{"id": "p2_08", "part": 2, "sentence": "We went to the church.", "request": "to", "target": "to", "position": 2},
	{"id": "p2_09", "part": 2, "sentence": "We went to the church.", "request": "the", "target": "the", "position": 3},
	{"id": "p2_10", "part": 2, "sentence": "We went to the church.", "request": "last word", "target": "church", "position": 4},
]

const COMPREHENSION: Array[Dictionary] = [
	{
		"id": "q1", "question": "Who went to the church?",
		"choices": ["They", "We"], "answer": "They",
	},
	{
		"id": "q2", "question": "Where did they go?",
		"choices": ["To the church", "To the school", "To the park"],
		"answer": "To the church",
	},
]

const WORD_COLORS: Dictionary = {
	"they": Color(1.0, 0.84, 0.52),
	"went": Color(0.66, 0.85, 1.0),
	"to": Color(1.0, 0.72, 0.66),
	"the": Color(0.72, 0.88, 0.62),
	"we": Color(0.84, 0.74, 0.98),
	"church": Color(0.98, 0.80, 0.92),
}

static var suppress_navigation: bool = false
## Timings are variables so the headless test and capture tools can shorten visual waits
## without changing the production rhythm.
static var follow_start_seconds: float = 0.36
static var follow_highlight_seconds: float = 0.30
static var wrong_flash_seconds: float = 0.55

var phase: String = "intro"
var item_index: int = 0
var comp_index: int = 0
var score: int = 0
var stars_earned: int = 0
var part1_score: int = 0
var part2_score: int = 0
var comprehension_score: int = 0
var answered: bool = false
var completed: bool = false
var completion_recorded: bool = false
var follow_ready: bool = false
var follow_active: bool = false
var last_audio_request: String = ""
var last_audio_ok: bool = false
var last_tapped: String = ""
var start_press_count: int = 0
var listen_press_count: int = 0
var replay_press_count: int = 0
var next_press_count: int = 0
var back_press_count: int = 0
var choice_press_count: int = 0
var item_results: Array[Dictionary] = []
var comprehension_results: Array[Dictionary] = []
var missed: Array[String] = []

var _follow_token: int = 0
var _status_label: Label = null
var _feedback_label: Label = null
var _next_button: Button = null
var _score_label: Label = null
var _star_label: Label = null
var _question_label: Label = null
var _choice_buttons: Array[Button] = []
var _part2_buttons: Array[Button] = []
var _follow_word_panels: Array[PanelContainer] = []
var _follow_word_labels: Array[Label] = []
var _blank_label: Label = null
var _character_container: SubViewportContainer = null
var _character_viewport: SubViewport = null
var _character_avatar: Player3D = null
var layout_metrics: Dictionary = {}


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	_init_results()
	_rebuild()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func _exit_tree() -> void:
	_follow_token += 1
	WordTrailAudio.stop()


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


func _compact() -> bool:
	return not _portrait() and _layout_size().y <= 600.0


func _lv(normal: float, compact: float, portrait: float) -> float:
	if _portrait():
		return portrait
	if _compact():
		return compact
	return normal


func _fs(desktop: int, mobile: int, portrait: int = 0) -> int:
	var view: Vector2 = _layout_size()
	var base: int = mobile if view.x < 1000.0 else desktop
	if _portrait():
		return portrait if portrait > 0 else maxi(12, int(round(float(base) * 0.94)))
	if _compact():
		return maxi(12, int(round(float(base) * 0.90)))
	return base


func _init_results() -> void:
	item_results.clear()
	for item: Dictionary in PART1:
		item_results.append({
			"id": str(item["id"]),
			"part": 1,
			"sentence": str(item["sentence"]),
			"requested": str(item["target"]),
			"requested_word": str(item["target"]).to_lower(),
			"requested_position": -1,
			"attempts": 0,
			"wrong_attempts": 0,
			"first_try_correct": false,
			"final_correct": false,
			"sequence_completed": false,
			"score": 0,
			"stars": 0,
		})
	for item: Dictionary in PART2:
		item_results.append({
			"id": str(item["id"]),
			"part": 2,
			"sentence": str(item["sentence"]),
			"requested": str(item["request"]),
			"requested_word": str(item["target"]).to_lower(),
			"requested_position": int(item["position"]),
			"attempts": 0,
			"wrong_attempts": 0,
			"first_try_correct": false,
			"final_correct": false,
			"sequence_completed": false,
			"score": 0,
			"stars": 0,
		})
	comprehension_results.clear()
	for question: Dictionary in COMPREHENSION:
		comprehension_results.append({
			"id": str(question["id"]),
			"question": str(question["question"]),
			"attempts": 0,
			"wrong_attempts": 0,
			"first_try_correct": false,
			"correct": false,
		})


func _all_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append_array(PART1)
	out.append_array(PART2)
	return out


func _current_item() -> Dictionary:
	var items: Array[Dictionary] = _all_items()
	if item_index < 0 or item_index >= items.size():
		return {}
	return items[item_index]


func _current_part() -> int:
	if phase in ["part2", "comprehension", "complete"]:
		return 2
	return 1


func _part_title() -> String:
	if phase == "comprehension":
		return "Comprehension Questions"
	if phase == "complete":
		return "Activity Complete"
	return ("Part 2 - Follow the Words" if _current_part() == 2
		else "Part 1 - Listen and Tap the Correct Word")


func _question_counter_text() -> String:
	if completed:
		return "20 / 20"
	return "Item %d of %d" % [clampi(item_index + 1, 1, TOTAL_ITEMS), TOTAL_ITEMS]


func _score_text() -> String:
	return "Score: %d / %d" % [score, TOTAL_ITEMS]


func _star_text() -> String:
	return "Stars: %d / %d" % [stars_earned, TOTAL_ITEMS]


func _normalise(value: String) -> String:
	return value.strip_edges().to_lower().trim_suffix(".").trim_suffix(",") \
		.trim_suffix("!").trim_suffix("?")


func _sentence_words(sentence: String) -> Array[String]:
	var out: Array[String] = []
	for raw: String in sentence.split(" ", false):
		var word: String = raw.strip_edges().trim_suffix(".").trim_suffix(",")
		if not word.is_empty():
			out.append(word)
	return out


func _clear() -> void:
	_follow_token += 1
	WordTrailAudio.stop()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_status_label = null
	_feedback_label = null
	_next_button = null
	_score_label = null
	_star_label = null
	_question_label = null
	_choice_buttons.clear()
	_part2_buttons.clear()
	_follow_word_panels.clear()
	_follow_word_labels.clear()
	_blank_label = null
	_character_container = null
	_character_viewport = null
	_character_avatar = null


func _rebuild() -> void:
	if not is_inside_tree():
		return
	_clear()
	UIKit.begin(_layout_size())
	add_child_with_name(_build_backdrop(), "KindnessBackdrop")

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "PageScroll"
	UIKit.full_rect(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	add_child(scroll)

	var page: MarginContainer = MarginContainer.new()
	page.name = "Page"
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var side: float = clampf(UIKit.safe_inset(_layout_size().x, true), 10.0, 26.0)
	var vert: float = clampf(UIKit.safe_inset(_layout_size().y, false), 4.0, 6.0)
	page.add_theme_constant_override("margin_left", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_right", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_top", int(round(UIKit.px(vert))))
	page.add_theme_constant_override("margin_bottom", int(round(UIKit.px(vert))))
	scroll.add_child(page)

	var root: VBoxContainer = VBoxContainer.new()
	root.name = "RootColumn"
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", int(round(UIKit.px(_lv(5.0, 4.0, 4.0)))))
	page.add_child(root)

	root.add_child(_build_header())
	if phase == "complete":
		root.add_child(_build_completion())
	elif phase == "comprehension":
		root.add_child(_build_comprehension())
	else:
		root.add_child(_build_main_panel())
	call_deferred("_capture_layout_metrics")


func add_child_with_name(node: Node, node_name: String) -> void:
	node.name = node_name
	add_child(node)


# -----------------------------------------------------------------------------
# Backdrop, header and intro
# -----------------------------------------------------------------------------

func _build_backdrop() -> Control:
	var root: Control = Backdrop.new()
	root.name = "ChurchKindnessBackdrop"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var glow: ColorRect = ColorRect.new()
	glow.name = "SunWash"
	glow.color = Color(1.0, 0.97, 0.78, 0.20)
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(glow)

	var church: TextureRect = TextureRect.new()
	church.name = "ChurchArt"
	church.texture = CHURCH_TEX
	church.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	church.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	church.modulate = Color(1.0, 1.0, 1.0, 0.18)
	church.mouse_filter = Control.MOUSE_FILTER_IGNORE
	church.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	var art_size: float = UIKit.px(220.0 if not _portrait() else 150.0)
	church.offset_left = -art_size - UIKit.px(10.0)
	church.offset_top = -art_size - UIKit.px(6.0)
	church.offset_right = -UIKit.px(6.0)
	church.offset_bottom = -UIKit.px(4.0)
	root.add_child(church)

	_add_foliage(root, Control.PRESET_TOP_LEFT, Vector2(UIKit.px(10.0), UIKit.px(8.0)), 0.52)
	_add_foliage(root, Control.PRESET_TOP_RIGHT, Vector2(-UIKit.px(78.0), UIKit.px(8.0)), 0.44)
	_add_foliage(root, Control.PRESET_BOTTOM_LEFT, Vector2(UIKit.px(8.0), -UIKit.px(78.0)), 0.38)
	return root


func _add_foliage(root: Control, preset: int, position: Vector2, alpha: float) -> void:
	var leaf: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE,
		Vector2(UIKit.px(68.0), UIKit.px(68.0)))
	leaf.name = "Foliage_%s" % str(preset)
	leaf.modulate = Color(1.0, 1.0, 1.0, alpha)
	leaf.set_anchors_preset(preset)
	leaf.position = position
	leaf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(leaf)


func _build_header() -> Control:
	var board: PanelContainer = PanelContainer.new()
	board.name = "HeaderSign"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.add_theme_stylebox_override("panel", WQStyles.wooden_sign_compact())

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "HeaderRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	board.add_child(row)

	var home: Button = _pill_button("HOME", false, Vector2(84.0, 42.0))
	home.name = "HomeButton"
	home.icon = ArtLibrary.UI_ICON_HOME
	home.add_theme_constant_override("icon_max_width", int(round(UIKit.px(18.0))))
	home.add_theme_constant_override("h_separation", int(round(UIKit.px(4.0))))
	home.add_theme_font_size_override("font_size", _fs(13, 11, 11))
	home.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	home.pressed.connect(_on_back_pressed)
	row.add_child(home)

	var titles: VBoxContainer = VBoxContainer.new()
	titles.name = "HeaderTitles"
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	titles.add_theme_constant_override("separation", 0)
	row.add_child(titles)

	var dest: Label = UIKit.display_label(DESTINATION_TEXT, 13, Color(1.0, 0.86, 0.48))
	dest.name = "DestinationLabel"
	dest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dest.add_theme_font_size_override("font_size", _fs(13, 12, 12))
	dest.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	dest.add_theme_constant_override("outline_size", 2)
	titles.add_child(dest)

	var title: Label = UIKit.display_label(TITLE_TEXT.to_upper(), 28, Color(1.0, 0.97, 0.86))
	title.name = "TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(26, 18, 20))
	title.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	title.add_theme_constant_override("outline_size", 3)
	titles.add_child(title)

	var part: Label = UIKit.display_label(_part_title(), 13,
		Color(0.98, 0.93, 0.78))
	part.name = "PartLabel"
	part.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	part.add_theme_font_size_override("font_size", _fs(13, 12, 12))
	part.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	part.add_theme_constant_override("outline_size", 2)
	titles.add_child(part)

	var stats: VBoxContainer = VBoxContainer.new()
	stats.name = "StatsColumn"
	stats.custom_minimum_size = Vector2(UIKit.px(_lv(132.0, 118.0, 118.0)), 0.0)
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(stats)

	_question_label = UIKit.display_label(_question_counter_text(), 15, Color(1.0, 0.96, 0.82))
	_question_label.name = "QuestionCounter"
	_question_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_question_label.add_theme_font_size_override("font_size", _fs(15, 13, 13))
	_question_label.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	_question_label.add_theme_constant_override("outline_size", 2)
	stats.add_child(_question_label)

	_score_label = UIKit.display_label(_score_text(), 14, Color(0.92, 1.0, 0.84))
	_score_label.name = "ScoreLabel"
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_score_label.add_theme_font_size_override("font_size", _fs(14, 12, 12))
	_score_label.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	_score_label.add_theme_constant_override("outline_size", 2)
	stats.add_child(_score_label)

	_star_label = UIKit.display_label(_star_text(), 14, Color(1.0, 0.90, 0.40))
	_star_label.name = "StarLabel"
	_star_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_star_label.add_theme_font_size_override("font_size", _fs(14, 12, 12))
	_star_label.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	_star_label.add_theme_constant_override("outline_size", 2)
	stats.add_child(_star_label)
	return board


func _build_main_panel() -> Control:
	if phase == "intro":
		return _build_intro()
	return _build_play_panel()


func _build_intro() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "IntroPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", WQStyles.card_elevated())

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "IntroColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(_lv(8.0, 4.0, 5.0)))))
	panel.add_child(column)

	# Phase A layout: prominent scene (3D guide + church garden + sentence preview)
	# beside a dedicated 6-step instructions panel, then a prominent target-words
	# board and a large START ACTIVITY button.
	var top: BoxContainer = (VBoxContainer.new() if _portrait() else HBoxContainer.new())
	top.name = "IntroTop"
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_theme_constant_override("separation", int(round(UIKit.px(_lv(10.0, 6.0, 6.0)))))
	column.add_child(top)

	top.add_child(_build_intro_story())
	top.add_child(_build_intro_instructions())

	var footer: BoxContainer = (VBoxContainer.new() if _portrait() else HBoxContainer.new())
	footer.name = "IntroFooterRow"
	footer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	column.add_child(footer)

	footer.add_child(_build_intro_target_words_board())

	var start: Button = _pill_button("START ACTIVITY", true,
		Vector2(_lv(260.0, 200.0, 240.0), _lv(58.0, 48.0, 52.0)))
	start.name = "StartButton"
	start.add_theme_font_size_override("font_size", _fs(22, 18, 20))
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	start.pressed.connect(_on_start_pressed)
	footer.add_child(start)
	return panel


func _build_intro_story() -> Control:
	var story: PanelContainer = PanelContainer.new()
	story.name = "StoryPanel"
	story.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story.size_flags_stretch_ratio = 1.15
	var box: StyleBoxFlat = WQStyles.card_soft()
	box.bg_color = Color(0.94, 0.99, 0.92, 0.98)
	box.border_color = Color(0.58, 0.78, 0.50)
	box.set_border_width_all(2)
	box.content_margin_left = UIKit.px(_lv(10.0, 8.0, 8.0))
	box.content_margin_right = UIKit.px(_lv(10.0, 8.0, 8.0))
	box.content_margin_top = UIKit.px(_lv(8.0, 5.0, 6.0))
	box.content_margin_bottom = UIKit.px(_lv(8.0, 5.0, 6.0))
	story.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "StoryColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(_lv(6.0, 3.0, 4.0)))))
	story.add_child(column)

	column.add_child(_group_caption("CHURCH GARDEN", WQColors.GREEN_DEEP,
		"StoryCaption"))

	var hero: BoxContainer = (HBoxContainer.new() if not _portrait() or _layout_size().x >= 520.0 else VBoxContainer.new())
	hero.name = "IntroHero"
	hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero.add_theme_constant_override("separation", int(round(UIKit.px(_lv(10.0, 6.0, 6.0)))))
	column.add_child(hero)

	var avatar_col: VBoxContainer = VBoxContainer.new()
	avatar_col.name = "IntroAvatarColumn"
	avatar_col.alignment = BoxContainer.ALIGNMENT_CENTER
	avatar_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hero.add_child(avatar_col)
	_character_container = _create_character_display()
	avatar_col.add_child(_character_container)

	if not _compact():
		var bubble: PanelContainer = PanelContainer.new()
		bubble.name = "GuideBubble"
		var bubble_box: StyleBoxFlat = WQStyles.card_soft()
		bubble_box.bg_color = Color(1.0, 0.99, 0.92, 0.98)
		bubble_box.content_margin_left = UIKit.px(8.0)
		bubble_box.content_margin_right = UIKit.px(8.0)
		bubble_box.content_margin_top = UIKit.px(4.0)
		bubble_box.content_margin_bottom = UIKit.px(4.0)
		bubble.add_theme_stylebox_override("panel", bubble_box)
		avatar_col.add_child(bubble)
		var bubble_label: Label = UIKit.body_medium_label("Let's read these\nwords together!", 12, true, true)
		bubble_label.name = "GuideBubbleText"
		bubble_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bubble_label.add_theme_font_size_override("font_size", _fs(12, 11, 11))
		bubble_label.add_theme_color_override("font_color", WQColors.INK_SOFT)
		bubble_label.add_theme_constant_override("outline_size", 0)
		bubble.add_child(bubble_label)

	var details: VBoxContainer = VBoxContainer.new()
	details.name = "IntroDetails"
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	hero.add_child(details)

	var discussion: Label = _body(DISCUSSION_TEXT, 15, WQColors.INK, "DiscussionText", true)
	discussion.add_theme_font_size_override("font_size", _fs(15, 13, 13))
	details.add_child(discussion)

	var sentence_card: PanelContainer = _sentence_card("They went to the church.",
		"IntroSentence", _fs(28, 22, 22))
	details.add_child(sentence_card)

	var listen: Button = _pill_button("LISTEN", false, Vector2(132.0, 44.0))
	listen.name = "IntroListenButton"
	listen.icon = ArtLibrary.UI_ACTIVITY_SOUND
	listen.add_theme_constant_override("icon_max_width", int(round(UIKit.px(20.0))))
	listen.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	listen.pressed.connect(_on_intro_listen_pressed)
	details.add_child(listen)

	var art: TextureRect = TextureRect.new()
	art.name = "IntroChurchArt"
	art.texture = CHURCH_TEX
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2(UIKit.px(_lv(170.0, 110.0, 120.0)),
		UIKit.px(_lv(140.0, 90.0, 96.0)))
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if _portrait() else Control.SIZE_EXPAND_FILL
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _portrait():
		# Keep the church art visible but compact in portrait to protect START visibility.
		if _layout_size().y <= 820.0:
			art.custom_minimum_size = Vector2(UIKit.px(96.0), UIKit.px(76.0))
		else:
			art.custom_minimum_size = Vector2(UIKit.px(120.0), UIKit.px(96.0))
		column.add_child(art)
	else:
		hero.add_child(art)
	return story


func _build_intro_instructions() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "InstructionsPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 1.05
	var box: StyleBoxFlat = WQStyles.card_soft()
	box.bg_color = Color(0.99, 0.97, 0.90, 0.98)
	box.content_margin_left = UIKit.px(_lv(10.0, 8.0, 8.0))
	box.content_margin_right = UIKit.px(_lv(10.0, 8.0, 8.0))
	box.content_margin_top = UIKit.px(_lv(8.0, 5.0, 6.0))
	box.content_margin_bottom = UIKit.px(_lv(8.0, 5.0, 6.0))
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "InstructionsColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(_lv(6.0, 4.0, 4.0)))))
	panel.add_child(column)

	column.add_child(_group_caption("HOW TO PLAY", WQColors.GREEN_DEEP,
		"InstructionsCaption"))

	var rows: VBoxContainer = VBoxContainer.new()
	rows.name = "InstructionRows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", int(round(UIKit.px(_lv(6.0, 4.0, 4.0)))))
	column.add_child(rows)

	for i: int in INSTRUCTIONS.size():
		rows.add_child(_build_instruction_row(i + 1, INSTRUCTIONS[i]))
	return panel


func _build_instruction_row(number: int, text: String) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "InstructionRow%d" % number
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))

	var badge: PanelContainer = PanelContainer.new()
	badge.name = "NumberBadge%d" % number
	badge.custom_minimum_size = Vector2(UIKit.px(_lv(30.0, 24.0, 26.0)), UIKit.px(_lv(30.0, 24.0, 26.0)))
	badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var badge_box: StyleBoxFlat = StyleBoxFlat.new()
	badge_box.bg_color = Color(0.40, 0.63, 0.30, 1.0)
	badge_box.border_color = Color(0.24, 0.40, 0.18, 1.0)
	badge_box.set_border_width_all(2)
	badge_box.set_corner_radius_all(int(round(UIKit.px(_lv(15.0, 12.0, 13.0)))))
	badge_box.content_margin_left = 0.0
	badge_box.content_margin_right = 0.0
	badge_box.content_margin_top = 0.0
	badge_box.content_margin_bottom = 0.0
	badge.add_theme_stylebox_override("panel", badge_box)
	row.add_child(badge)

	var number_label: Label = UIKit.display_label(str(number), 14, Color(1.0, 0.98, 0.92))
	number_label.name = "NumberLabel%d" % number
	number_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	number_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	number_label.add_theme_font_size_override("font_size", _fs(14, 11, 11))
	number_label.add_theme_constant_override("outline_size", 0)
	badge.add_child(number_label)

	var label: Label = UIKit.body_medium_label(text, 14, true, true)
	label.name = "InstructionLabel%d" % number
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", _fs(14, 11, 12))
	label.add_theme_color_override("font_color", WQColors.INK)
	label.add_theme_constant_override("outline_size", 0)
	row.add_child(label)
	return row


func _build_intro_target_words_board() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "TargetWordsPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = WQStyles.card_soft()
	box.bg_color = Color(1.0, 0.98, 0.90, 0.98)
	box.border_color = Color(0.78, 0.62, 0.30)
	box.set_border_width_all(2)
	box.content_margin_left = UIKit.px(_lv(10.0, 8.0, 8.0))
	box.content_margin_right = UIKit.px(_lv(10.0, 8.0, 8.0))
	box.content_margin_top = UIKit.px(_lv(6.0, 4.0, 4.0))
	box.content_margin_bottom = UIKit.px(_lv(6.0, 4.0, 4.0))
	panel.add_theme_stylebox_override("panel", box)

	var row: BoxContainer = (VBoxContainer.new() if _portrait() else HBoxContainer.new())
	row.name = "TargetWordsBoardRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	panel.add_child(row)

	var title: Label = UIKit.display_label("TARGET WORDS", 16, WQColors.GREEN_DEEP)
	title.name = "TargetWordsCaption"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(16, 14, 14))
	title.add_theme_constant_override("outline_size", 0)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)

	var cards: HBoxContainer = HBoxContainer.new()
	cards.name = "TargetWordsBoardCards"
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	row.add_child(cards)

	for word: String in TARGET_WORDS:
		var card: PanelContainer = PanelContainer.new()
		card.name = "TargetWordBoard_%s" % word
		card.custom_minimum_size = Vector2(maxf(UIKit.px(_lv(100.0, 76.0, 64.0)), 52.0),
			maxf(UIKit.px(_lv(50.0, 42.0, 40.0)), 38.0))
		var cbox: StyleBoxFlat = WQStyles.card_soft()
		cbox.bg_color = WORD_COLORS.get(word, WQColors.CREAM)
		cbox.border_color = Color(0.56, 0.44, 0.24)
		cbox.set_border_width_all(2)
		cbox.set_corner_radius_all(10)
		card.add_theme_stylebox_override("panel", cbox)
		var label: Label = UIKit.display_label(word.to_upper(), 22, WQColors.INK)
		label.name = "TargetWordBoardLabel_%s" % word
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", _fs(24, 20, 18))
		label.add_theme_constant_override("outline_size", 0)
		card.add_child(label)
		cards.add_child(card)
	return panel


func _on_intro_listen_pressed() -> void:
	WordTrailAudio.stop()
	last_audio_request = "They went to the church."
	last_audio_ok = WordTrailAudio.speak_sentence(last_audio_request)


func _on_start_pressed() -> void:
	start_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	phase = "part1"
	item_index = 0
	answered = false
	follow_ready = false
	_rebuild()


func _build_play_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "MainPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", WQStyles.card_elevated())

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "PlayColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(_lv(4.0, 3.0, 3.0)))))
	panel.add_child(column)

	var item: Dictionary = _current_item()
	if item.is_empty():
		return panel

	# Middle: church scene (left) + main sentence work (right), reference-style.
	var middle: BoxContainer = (VBoxContainer.new() if _portrait() else HBoxContainer.new())
	middle.name = "PlayMiddle"
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(middle)

	middle.add_child(_build_scene_panel())
	middle.add_child(_build_work_panel(item))

	# Dedicated Follow and Read strip for Part 1. Part 2's sentence board already
	# provides the tappable word blocks, so repeating the strip there would only
	# duplicate the same controls.
	if _current_part() == 1:
		column.add_child(_build_follow_read_strip(item))

	# Compact footer: target words and progress share one small strip so the
	# current task keeps the vertical space. Comprehension-only content lives in
	# its own phase instead of competing with the sentence activity.
	column.add_child(_build_progress(_current_part() == 1))
	return panel


func _build_scene_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ScenePanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 1.0
	panel.custom_minimum_size = Vector2(UIKit.px(_lv(340.0, 280.0, 0.0)),
		UIKit.px(_lv(300.0, 220.0, 210.0)))
	var box: StyleBoxFlat = WQStyles.card_soft()
	box.bg_color = Color(1.0, 0.98, 0.88, 1.0)
	box.border_color = Color(0.55, 0.73, 0.42)
	box.set_border_width_all(3)
	box.set_corner_radius_all(int(round(UIKit.px(16.0))))
	box.content_margin_left = UIKit.px(4.0)
	box.content_margin_right = UIKit.px(4.0)
	box.content_margin_top = UIKit.px(4.0)
	box.content_margin_bottom = UIKit.px(4.0)
	panel.add_theme_stylebox_override("panel", box)

	var layer: Control = Control.new()
	layer.name = "SceneLayer"
	layer.clip_contents = true
	layer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(layer)

	var garden: GardenScene = GardenScene.new()
	garden.name = "GardenArt"
	garden.set_anchors_preset(Control.PRESET_FULL_RECT)
	garden.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(garden)

	var plaque: PanelContainer = PanelContainer.new()
	plaque.name = "SceneTitlePlaque"
	plaque.set_anchors_preset(Control.PRESET_CENTER_TOP)
	plaque.offset_left = -UIKit.px(88.0)
	plaque.offset_right = UIKit.px(88.0)
	plaque.offset_top = UIKit.px(6.0)
	plaque.offset_bottom = UIKit.px(34.0)
	var plaque_box: StyleBoxFlat = WQStyles.wooden()
	plaque_box.content_margin_left = UIKit.px(10.0)
	plaque_box.content_margin_right = UIKit.px(10.0)
	plaque_box.content_margin_top = UIKit.px(2.0)
	plaque_box.content_margin_bottom = UIKit.px(2.0)
	plaque.add_theme_stylebox_override("panel", plaque_box)
	layer.add_child(plaque)
	var title: Label = UIKit.display_label("CHURCH GARDEN", 14, Color(1.0, 0.96, 0.84))
	title.name = "SceneTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(14, 12, 12))
	title.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	title.add_theme_constant_override("outline_size", 2)
	plaque.add_child(title)

	var art: TextureRect = TextureRect.new()
	art.name = "PlayChurchArt"
	art.texture = CHURCH_TEX
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	art.offset_left = -UIKit.px(_lv(210.0, 170.0, 180.0))
	art.offset_right = -UIKit.px(6.0)
	art.offset_top = -UIKit.px(_lv(105.0, 85.0, 90.0))
	art.offset_bottom = UIKit.px(_lv(55.0, 45.0, 50.0))
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(art)

	_character_container = _create_character_display()
	_character_container.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	var av_size: Vector2 = _character_container.custom_minimum_size
	_character_container.offset_left = UIKit.px(8.0)
	_character_container.offset_right = UIKit.px(8.0) + av_size.x
	_character_container.offset_top = -av_size.y - UIKit.px(6.0)
	_character_container.offset_bottom = -UIKit.px(6.0)
	layer.add_child(_character_container)

	var bubble: PanelContainer = PanelContainer.new()
	bubble.name = "GuideBubble"
	bubble.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	bubble.offset_left = -UIKit.px(_lv(150.0, 124.0, 130.0))
	bubble.offset_right = -UIKit.px(8.0)
	bubble.offset_top = -UIKit.px(_lv(54.0, 46.0, 48.0))
	bubble.offset_bottom = -UIKit.px(8.0)
	var bubble_box: StyleBoxFlat = WQStyles.card_soft()
	bubble_box.bg_color = Color(1.0, 0.99, 0.92, 0.98)
	bubble_box.border_color = Color(0.72, 0.56, 0.30)
	bubble_box.set_border_width_all(2)
	bubble_box.set_corner_radius_all(int(round(UIKit.px(12.0))))
	bubble_box.content_margin_left = UIKit.px(6.0)
	bubble_box.content_margin_right = UIKit.px(6.0)
	bubble_box.content_margin_top = UIKit.px(3.0)
	bubble_box.content_margin_bottom = UIKit.px(3.0)
	bubble.add_theme_stylebox_override("panel", bubble_box)
	layer.add_child(bubble)
	var bubble_label: Label = UIKit.body_medium_label("Let's read these\nwords together!", 11, true, true)
	bubble_label.name = "GuideBubbleText"
	bubble_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bubble_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bubble_label.add_theme_font_size_override("font_size", _fs(11, 10, 10))
	bubble_label.add_theme_color_override("font_color", WQColors.INK_SOFT)
	bubble_label.add_theme_constant_override("outline_size", 0)
	bubble.add_child(bubble_label)
	return panel


func _build_work_panel(item: Dictionary) -> Control:
	var work: VBoxContainer = VBoxContainer.new()
	work.name = "WorkColumn"
	work.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	work.size_flags_stretch_ratio = 1.2
	work.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))

	if _current_part() == 2:
		work.add_child(_build_part2_sentence_board(item))
		work.add_child(_build_request_panel(item))
	else:
		work.add_child(_build_part1_sentence_board(item))
		work.add_child(_build_request_panel(item))
		work.add_child(_build_choices(item))

	work.add_child(_build_controls())
	work.add_child(_build_feedback_row())
	return work


func _build_part1_sentence_board(item: Dictionary) -> Control:
	var narrow: bool = (_layout_size().x >= 200.0 and _layout_size().x < 430.0)
	var board: PanelContainer = PanelContainer.new()
	board.name = "SentenceBoard"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.clip_contents = true
	var box: StyleBoxFlat = WQStyles.instruction()
	box.bg_color = Color(1.0, 0.99, 0.94, 1.0)
	box.border_color = Color(0.72, 0.54, 0.26)
	box.set_border_width_all(3)
	box.set_corner_radius_all(int(round(UIKit.px(14.0))))
	box.content_margin_left = UIKit.px(6.0 if narrow else 12.0)
	box.content_margin_right = UIKit.px(6.0 if narrow else 12.0)
	box.content_margin_top = UIKit.px(4.0 if narrow else 8.0)
	box.content_margin_bottom = UIKit.px(4.0 if narrow else 8.0)
	board.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(round(UIKit.px(_lv(4.0, 2.0, 2.0)))))
	board.add_child(column)
	column.add_child(_banner_caption("MISSING-WORD SENTENCE",
		Color(0.62, 0.45, 0.24), Color(1.0, 0.96, 0.84), "SentenceCaption"))

	var row: Container
	if narrow:
		var flow: HFlowContainer = HFlowContainer.new()
		flow.alignment = FlowContainer.ALIGNMENT_CENTER
		flow.add_theme_constant_override("h_separation", int(round(UIKit.px(4.0))))
		flow.add_theme_constant_override("v_separation", int(round(UIKit.px(2.0))))
		row = flow
	else:
		var h: HBoxContainer = HBoxContainer.new()
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
		row = h
	row.name = "SentenceWords"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(row)

	var words: Array[String] = _sentence_words(str(item.get("sentence", "")))
	var target: String = _normalise(str(item.get("target", "")))
	var shown: bool = false
	for i: int in words.size():
		var is_target: bool = _normalise(words[i]) == target and not shown
		if is_target:
			shown = true
			var blank: PanelContainer = PanelContainer.new()
			blank.name = "MissingWordBlank"
			blank.custom_minimum_size = Vector2(maxf(UIKit.px(_lv(156.0, 124.0, 100.0) if not narrow else 64.0), 56.0),
				maxf(UIKit.px(_lv(62.0, 52.0, 48.0) if not narrow else 40.0), 40.0))
			var blank_box: StyleBoxFlat = WQStyles.card_soft()
			blank_box.bg_color = Color(1.0, 0.94, 0.72, 1.0)
			blank_box.border_color = Color(0.78, 0.54, 0.16)
			blank_box.set_border_width_all(4)
			blank_box.set_corner_radius_all(int(round(UIKit.px(14.0))))
			blank.add_theme_stylebox_override("panel", blank_box)
			_blank_label = UIKit.display_label("_____", 28, WQColors.WOOD_DARK)
			_blank_label.name = "BlankWordLabel"
			_blank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_blank_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_blank_label.add_theme_font_size_override("font_size", _fs(28, 22, 18) if not narrow else _fs(18, 16, 16))
			_blank_label.add_theme_constant_override("outline_size", 0)
			blank.add_child(_blank_label)
			row.add_child(blank)
		else:
			var label: Label = UIKit.display_label(words[i], 30, WQColors.INK)
			label.name = "SentenceWordStatic_%d" % (i + 1)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.add_theme_font_size_override("font_size", _fs(30, 24, 20) if not narrow else _fs(18, 16, 15))
			label.add_theme_constant_override("outline_size", 0)
			row.add_child(label)
		if i < words.size() - 1:
			var spacer: Control = Control.new()
			spacer.custom_minimum_size = Vector2(UIKit.px(2.0 if not narrow else 1.0), 0.0)
			row.add_child(spacer)
	var period: Label = UIKit.display_label(".", 30, WQColors.INK)
	period.name = "SentencePeriod"
	period.add_theme_font_size_override("font_size", _fs(30, 24, 24))
	period.add_theme_constant_override("outline_size", 0)
	row.add_child(period)

	var help: Label = _body("Tap the missing word below.", 13, WQColors.INK_SOFT,
		"SentenceHelp", true)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(help)
	return board


func _build_follow_read_strip(item: Dictionary) -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "FollowReadPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = WQStyles.card_soft()
	box.bg_color = Color(1.0, 0.98, 0.88, 0.99)
	box.border_color = Color(0.86, 0.66, 0.28)
	box.set_border_width_all(3)
	box.set_corner_radius_all(int(round(UIKit.px(14.0))))
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(3.0)
	box.content_margin_bottom = UIKit.px(3.0)
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	panel.add_child(column)

	var header: HBoxContainer = HBoxContainer.new()
	header.name = "FollowReadHeader"
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	column.add_child(header)
	header.add_child(_banner_caption("FOLLOW AND READ",
		Color(0.60, 0.42, 0.22), Color(1.0, 0.96, 0.84), "FollowReadCaption"))
	var hint: Label = _body("Listen, then follow the words from left to right.", 12,
		WQColors.INK_SOFT, "FollowReadHint", true)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(hint)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "FollowReadRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	column.add_child(row)

	_follow_word_panels.clear()
	_follow_word_labels.clear()
	var words: Array[String] = _sentence_words(str(item.get("sentence", "")))
	var narrow: bool = (_layout_size().x >= 200.0 and _layout_size().x < 430.0)
	for i: int in words.size():
		var word_panel: PanelContainer = PanelContainer.new()
		word_panel.name = "SentenceWord_%d" % (i + 1)
		word_panel.custom_minimum_size = Vector2(
			maxf(UIKit.px(_lv(118.0, 94.0, 76.0) if not narrow else _lv(58.0, 52.0, 52.0)), 44.0),
			maxf(UIKit.px(_lv(46.0, 38.0, 42.0) if not narrow else 38.0), 38.0))
		word_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_FILL
		var word_box: StyleBoxFlat = _word_box("normal")
		word_box.bg_color = WORD_COLORS.get(words[i].to_lower(), Color(1.0, 1.0, 0.97))
		word_box.border_color = word_box.bg_color.darkened(0.38)
		word_box.set_corner_radius_all(int(round(UIKit.px(12.0))))
		word_panel.add_theme_stylebox_override("panel", word_box)
		var label: Label = UIKit.display_label(words[i], 24, WQColors.INK)
		label.name = "WordText_%d" % (i + 1)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", _fs(24, 20, 16) if not narrow else _fs(16, 15, 14))
		label.add_theme_constant_override("outline_size", 0)
		word_panel.add_child(label)
		row.add_child(word_panel)
		_follow_word_panels.append(word_panel)
		_follow_word_labels.append(label)
		if i < words.size() - 1 and not narrow:
			var arrow: Label = UIKit.display_label("→", 18, WQColors.INK_SOFT)
			arrow.name = "WordArrow_%d" % (i + 1)
			arrow.add_theme_font_size_override("font_size", _fs(18, 15, 14))
			arrow.add_theme_constant_override("outline_size", 0)
			arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(arrow)
	var period: Label = UIKit.display_label(".", 24, WQColors.INK)
	period.name = "SentencePeriod"
	period.add_theme_font_size_override("font_size", _fs(24, 20, 18))
	period.add_theme_constant_override("outline_size", 0)
	row.add_child(period)

	# Progress indicators (5 dots/markers) for the follow/read strip.
	var dots: HBoxContainer = HBoxContainer.new()
	dots.name = "FollowReadDots"
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	dots.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	column.add_child(dots)
	for i: int in words.size():
		var dot: PanelContainer = PanelContainer.new()
		dot.name = "FollowDot_%d" % (i + 1)
		var side: float = maxf(UIKit.px(_lv(14.0, 12.0, 12.0)), 10.0)
		dot.custom_minimum_size = Vector2(side, side)
		var dbox: StyleBoxFlat = StyleBoxFlat.new()
		dbox.bg_color = Color(0.94, 0.92, 0.84)
		dbox.border_color = Color(0.62, 0.56, 0.40)
		dbox.set_border_width_all(2)
		dbox.set_corner_radius_all(int(round(side * 0.5)))
		dot.add_theme_stylebox_override("panel", dbox)
		dots.add_child(dot)
	return panel


func _build_part2_sentence_board(item: Dictionary) -> Control:
	var narrow: bool = (_layout_size().x >= 200.0 and _layout_size().x < 430.0)
	var board: PanelContainer = PanelContainer.new()
	board.name = "SentenceBoard"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.clip_contents = true
	var box: StyleBoxFlat = WQStyles.instruction()
	box.bg_color = Color(1.0, 0.99, 0.93, 0.98)
	box.border_color = Color(0.82, 0.66, 0.36)
	box.set_border_width_all(2)
	box.content_margin_left = UIKit.px(4.0 if narrow else 8.0)
	box.content_margin_right = UIKit.px(4.0 if narrow else 8.0)
	box.content_margin_top = UIKit.px(4.0 if narrow else 5.0)
	box.content_margin_bottom = UIKit.px(4.0 if narrow else 5.0)
	board.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	board.add_child(column)
	column.add_child(_group_caption("FOLLOW THE WORDS • TAP THE BLOCK ASKED FOR",
		WQColors.GREEN_DEEP, "SentenceCaption"))

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "WordBlockRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	column.add_child(row)

	_follow_word_panels.clear()
	_follow_word_labels.clear()
	_part2_buttons.clear()
	var words: Array[String] = _sentence_words(str(item["sentence"]))
	for i: int in words.size():
		var cell: VBoxContainer = VBoxContainer.new()
		cell.name = "WordCell_%d" % (i + 1)
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_FILL
		cell.add_theme_constant_override("separation", 0)
		row.add_child(cell)

		var badge: Label = UIKit.display_label(str(i + 1), 12, WQColors.INK_SOFT)
		badge.name = "PositionBadge_%d" % (i + 1)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.add_theme_font_size_override("font_size", _fs(12, 11, 10))
		badge.add_theme_constant_override("outline_size", 0)
		cell.add_child(badge)

		var button: Button = Button.new()
		button.name = "WordBlock_%d" % (i + 1)
		button.text = words[i]
		button.focus_mode = Control.FOCUS_NONE
		button.clip_text = false
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.custom_minimum_size = Vector2(
			maxf(UIKit.px(_lv(118.0, 94.0, 82.0) if not narrow else _lv(58.0, 52.0, 52.0)), 44.0),
			maxf(UIKit.px(_lv(64.0, 54.0, 50.0) if not narrow else 44.0), 44.0))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_FILL
		button.add_theme_font_override("font", UIKit.font_display_face())
		button.add_theme_font_size_override("font_size", _fs(28, 22, 18) if not narrow else _fs(16, 15, 14))
		for state: String in ["font_color", "font_hover_color", "font_pressed_color",
				"font_focus_color", "font_disabled_color"]:
			button.add_theme_color_override(state, WQColors.INK)
		_style_word_block(button, "normal")
		button.pressed.connect(_on_word_block_pressed.bind(i, words[i], button))
		cell.add_child(button)
		_part2_buttons.append(button)

		if i < words.size() - 1 and not narrow:
			var arrow: Label = UIKit.display_label("›", 18, WQColors.INK_SOFT)
			arrow.name = "DirectionArrow_%d" % (i + 1)
			arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			arrow.add_theme_font_size_override("font_size", _fs(18, 15, 15))
			arrow.add_theme_constant_override("outline_size", 0)
			arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(arrow)

	var period: Label = UIKit.display_label(".", 26, WQColors.INK)
	period.name = "SentencePeriod"
	period.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	period.add_theme_font_size_override("font_size", _fs(26, 21, 21))
	period.add_theme_constant_override("outline_size", 0)
	row.add_child(period)
	return board


func _build_request_panel(item: Dictionary) -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "RequestPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = WQStyles.instruction()
	box.bg_color = Color(1.0, 0.93, 0.60, 1.0)
	box.border_color = Color(0.80, 0.56, 0.14)
	box.set_border_width_all(2)
	box.set_corner_radius_all(int(round(UIKit.px(12.0))))
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(4.0)
	box.content_margin_bottom = UIKit.px(4.0)
	panel.add_theme_stylebox_override("panel", box)

	var text: String = ""
	if _current_part() == 2:
		if str(item.get("request", "")) in ["first word", "last word"]:
			text = "Tap the %s." % str(item["request"])
		else:
			text = "Tap the word \"%s\" in the sentence." % str(item["request"])
	else:
		text = "Tap the word \"%s\"." % str(item["target"])
	var request: Label = UIKit.display_label(text, 18, WQColors.WOOD_DARK)
	request.name = "RequestText"
	request.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	request.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	request.add_theme_font_size_override("font_size", _fs(18, 15, 15))
	request.add_theme_constant_override("outline_size", 0)
	panel.add_child(request)
	return panel


func _build_choices(item: Dictionary) -> Control:
	var holder: VBoxContainer = VBoxContainer.new()
	holder.name = "ChoicesHolder"
	holder.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ChoicesRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(_lv(14.0, 10.0, 8.0)))))
	holder.add_child(row)
	_choice_buttons.clear()
	var choices: Array = item.get("choices", []) as Array
	for i: int in choices.size():
		var word: String = str(choices[i])
		var button: Button = _create_choice_button(word)
		button.name = "Choice_%s" % word.to_lower()
		row.add_child(button)
		_choice_buttons.append(button)
	return holder


func _build_controls() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ControlsRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))

	var listen: Button = _pill_button("LISTEN", true, Vector2(148.0, 56.0))
	listen.name = "ListenButton"
	listen.icon = ArtLibrary.UI_ACTIVITY_SOUND
	listen.add_theme_constant_override("icon_max_width", int(round(UIKit.px(24.0))))
	listen.add_theme_font_size_override("font_size", _fs(18, 15, 16))
	listen.pressed.connect(_on_listen_pressed)
	row.add_child(listen)

	var replay: Button = _pill_button("REPLAY", false, Vector2(132.0, 56.0))
	replay.name = "ReplayButton"
	replay.add_theme_font_size_override("font_size", _fs(18, 15, 16))
	replay.pressed.connect(_on_replay_pressed)
	row.add_child(replay)

	_status_label = UIKit.body_medium_label(
		"LISTEN reads the whole sentence.", 13, true, true)
	_status_label.name = "AudioStatus"
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", _fs(13, 11, 11))
	_status_label.add_theme_color_override("font_color", WQColors.INK_SOFT)
	_status_label.add_theme_constant_override("outline_size", 0)
	row.add_child(_status_label)
	return row


func _build_feedback_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "FeedbackRow"
	row.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(34.0), 34.0))
	row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))

	_feedback_label = UIKit.body_medium_label("", 14, true, true)
	_feedback_label.name = "FeedbackLabel"
	_feedback_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.add_theme_font_size_override("font_size", _fs(14, 12, 12))
	_feedback_label.add_theme_constant_override("outline_size", 0)
	row.add_child(_feedback_label)

	_next_button = _pill_button("NEXT", true, Vector2(112.0, 48.0))
	_next_button.name = "NextButton"
	_next_button.visible = _can_advance()
	_next_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_next_button.pressed.connect(_on_next_pressed)
	row.add_child(_next_button)
	return row


func _build_progress(with_targets: bool = false) -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ProgressPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = WQStyles.card_soft()
	box.bg_color = Color(1.0, 0.98, 0.91, 0.96)
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(2.0)
	panel.add_theme_stylebox_override("panel", box)

	var row: HFlowContainer = HFlowContainer.new()
	row.name = "ProgressSummary"
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", int(round(UIKit.px(_lv(10.0, 8.0, 8.0)))))
	row.add_theme_constant_override("v_separation", int(round(UIKit.px(2.0))))
	panel.add_child(row)

	var part_score: Label = UIKit.body_medium_label(
		"Part 1: %d / %d    •    Part 2: %d / %d" % [
			part1_score, PART_SIZE, part2_score, PART_SIZE],
		12, true, false)
	part_score.name = "PartScoreLabel"
	part_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	part_score.add_theme_font_size_override("font_size", _fs(13, 12, 12))
	part_score.add_theme_color_override("font_color", WQColors.INK_SOFT)
	part_score.add_theme_constant_override("outline_size", 0)
	row.add_child(part_score)

	if with_targets:
		var targets: HBoxContainer = HBoxContainer.new()
		targets.name = "TargetWords"
		targets.alignment = BoxContainer.ALIGNMENT_CENTER
		targets.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
		row.add_child(targets)
		var tcap: Label = UIKit.body_medium_label("TARGET WORDS", 11, true, false)
		tcap.name = "TargetWordsCaption"
		tcap.add_theme_font_size_override("font_size", _fs(11, 10, 10))
		tcap.add_theme_color_override("font_color", WQColors.INK_SOFT)
		tcap.add_theme_constant_override("outline_size", 0)
		targets.add_child(tcap)
		for word: String in TARGET_WORDS:
			var chip: Label = UIKit.display_label(word, 12, WQColors.INK)
			chip.name = "TargetChip_%s" % word
			chip.add_theme_font_size_override("font_size", _fs(13, 11, 11))
			chip.add_theme_constant_override("outline_size", 0)
			chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var chip_box: StyleBoxFlat = WQStyles.card_soft()
			chip_box.bg_color = WORD_COLORS.get(word, WQColors.CREAM)
			chip_box.content_margin_left = UIKit.px(6.0)
			chip_box.content_margin_right = UIKit.px(6.0)
			chip_box.content_margin_top = UIKit.px(0.0)
			chip_box.content_margin_bottom = UIKit.px(0.0)
			var holder: PanelContainer = PanelContainer.new()
			holder.add_theme_stylebox_override("panel", chip_box)
			holder.add_child(chip)
			targets.add_child(holder)

	var dots: HBoxContainer = HBoxContainer.new()
	dots.name = "CheckpointRow"
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	dots.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	row.add_child(dots)
	for i: int in TOTAL_ITEMS:
		var dot: CheckpointDot = CheckpointDot.new()
		dot.name = "Checkpoint_%02d" % (i + 1)
		var rec: Dictionary = item_results[i] if i < item_results.size() else {}
		dot.state = ("done" if bool(rec.get("final_correct", false))
			else "current" if i == item_index and phase in ["part1", "part2"] else "pending")
		var side: float = maxf(UIKit.px(_lv(12.0, 9.0, 9.0)), 8.0)
		dot.custom_minimum_size = Vector2(side, side)
		dots.add_child(dot)
	return panel


func _can_advance() -> bool:
	if completed or not answered:
		return false
	if _current_part() == 2:
		return true
	return follow_ready


func _word_box(state: String) -> StyleBoxFlat:
	var box: StyleBoxFlat = WQStyles.card_soft()
	box.bg_color = Color(1.0, 1.0, 0.97, 1.0)
	box.border_color = Color(0.72, 0.62, 0.44)
	box.set_border_width_all(2)
	box.set_corner_radius_all(12)
	box.content_margin_left = UIKit.px(6.0)
	box.content_margin_right = UIKit.px(6.0)
	box.content_margin_top = UIKit.px(3.0)
	box.content_margin_bottom = UIKit.px(3.0)
	if state == "active":
		box.bg_color = Color(1.0, 0.88, 0.46, 1.0)
		box.border_color = Color(0.82, 0.52, 0.10)
		box.set_border_width_all(4)
	elif state == "done":
		box.bg_color = Color(0.74, 0.92, 0.66, 1.0)
		box.border_color = Color(0.24, 0.58, 0.24)
		box.set_border_width_all(3)
	return box


func _style_word_block(button: Button, state: String) -> void:
	if button == null or not is_instance_valid(button):
		return
	var fill: Color = WORD_COLORS.get(button.text.to_lower(), WQColors.CREAM)
	var edge: Color = Color(0.52, 0.40, 0.24)
	if state == "correct":
		fill = Color(0.64, 0.90, 0.58)
		edge = Color(0.20, 0.56, 0.20)
	elif state == "wrong":
		fill = Color(1.0, 0.70, 0.70)
		edge = Color(0.76, 0.24, 0.28)
	elif state == "disabled":
		fill = fill.lerp(Color(0.85, 0.85, 0.85), 0.42)
	for state_name: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(state_name,
			WQStyles.answer(fill, edge, state_name if state_name != "hover_pressed" else "pressed"))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _create_choice_button(word: String) -> Button:
	var narrow: bool = (_layout_size().x >= 200.0 and _layout_size().x < 430.0)
	var button: Button = Button.new()
	button.text = word
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = false
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(
		maxf(UIKit.px(_lv(170.0, 138.0, 120.0) if not narrow else 84.0), 84.0 if narrow else 88.0),
		maxf(UIKit.px(_lv(92.0, 76.0, 70.0) if not narrow else 64.0), 64.0))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_override("font", UIKit.font_display_face())
	button.add_theme_font_size_override("font_size", _fs(32, 26, 22) if not narrow else _fs(22, 19, 18))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(state, WQColors.INK)
	_style_choice_button(button, "normal")
	button.pressed.connect(_on_choice_pressed.bind(word, button))
	return button


func _style_choice_button(button: Button, state: String) -> void:
	if button == null or not is_instance_valid(button):
		return
	var fill: Color = WORD_COLORS.get(button.text.to_lower(), WQColors.CREAM)
	var edge: Color = Color(0.52, 0.40, 0.24)
	if state == "correct":
		fill = Color(0.64, 0.90, 0.58)
		edge = Color(0.20, 0.56, 0.20)
	elif state == "wrong":
		fill = Color(1.0, 0.70, 0.70)
		edge = Color(0.76, 0.24, 0.28)
	elif state == "disabled":
		fill = fill.lerp(Color(0.86, 0.86, 0.86), 0.38)
	for state_name: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(state_name,
			WQStyles.answer(fill, edge, state_name if state_name != "hover_pressed" else "pressed"))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


# -----------------------------------------------------------------------------
# Gameplay
# -----------------------------------------------------------------------------

func _on_listen_pressed() -> void:
	if completed or phase not in ["part1", "part2"]:
		return
	listen_press_count += 1
	_play_current_sentence()


func _on_replay_pressed() -> void:
	if completed or phase not in ["part1", "part2"]:
		return
	replay_press_count += 1
	_play_current_sentence()


func _play_current_sentence() -> void:
	var item: Dictionary = _current_item()
	if item.is_empty():
		return
	WordTrailAudio.stop()
	last_audio_request = str(item.get("sentence", ""))
	last_audio_ok = WordTrailAudio.speak_sentence(last_audio_request)
	if _status_label != null and is_instance_valid(_status_label):
		_status_label.text = ("Listen carefully and follow the words." if last_audio_ok
			else "No voice available - read the sentence yourself.")


func _on_choice_pressed(choice: String, chosen: Button) -> void:
	if phase != "part1" or answered or completed:
		return
	var item: Dictionary = _current_item()
	if item.is_empty() or item_index < 0 or item_index >= item_results.size():
		return
	choice_press_count += 1
	last_tapped = choice
	var rec: Dictionary = item_results[item_index]
	rec["attempts"] = int(rec.get("attempts", 0)) + 1
	var correct: bool = _normalise(choice) == _normalise(str(item["target"]))
	WordTrailAudio.stop()

	if not correct:
		rec["wrong_attempts"] = int(rec.get("wrong_attempts", 0)) + 1
		item_results[item_index] = rec
		_record_miss(str(item["target"]))
		_style_choice_button(chosen, "wrong")
		chosen.disabled = true
		chosen.mouse_default_cursor_shape = Control.CURSOR_ARROW
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_set_feedback("Try again! Listen carefully and tap the word.", false)
		return

	answered = true
	rec["final_correct"] = true
	rec["first_try_correct"] = int(rec.get("wrong_attempts", 0)) == 0
	rec["score"] = 1
	rec["stars"] = 1
	item_results[item_index] = rec
	score += 1
	stars_earned += 1
	part1_score += 1
	_style_choice_button(chosen, "correct")
	if _blank_label != null and is_instance_valid(_blank_label):
		_blank_label.text = str(item.get("target", choice))
		_blank_label.add_theme_color_override("font_color", WQColors.GREEN_DEEP)
	for button: Button in _choice_buttons:
		if button != chosen:
			_style_choice_button(button, "disabled")
			button.disabled = true
			button.mouse_default_cursor_shape = Control.CURSOR_ARROW
	_update_stats_labels()
	Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
	_show_star_reward()
	_set_feedback("Correct! +1 point and +1 star. Follow the words.", true)
	_set_next_visible(false)
	# The client sequence asks for the sentence to be read again before the learner
	# follows it. The highlight pass is presentation only and never awards again.
	last_audio_request = str(item["sentence"])
	last_audio_ok = WordTrailAudio.speak_sentence(last_audio_request)
	_start_follow_read()


func _start_follow_read() -> void:
	_follow_token += 1
	var token: int = _follow_token
	follow_ready = false
	follow_active = true
	var delay: float = maxf(0.01, follow_start_seconds)
	await get_tree().create_timer(delay).timeout
	if not _follow_token_valid(token):
		return
	for i: int in _follow_word_panels.size():
		_style_follow_word(i, "active")
		await get_tree().create_timer(maxf(0.01, follow_highlight_seconds)).timeout
		if not _follow_token_valid(token):
			return
		_style_follow_word(i, "done")
	await get_tree().create_timer(0.06).timeout
	if not _follow_token_valid(token):
		return
	follow_active = false
	follow_ready = true
	if item_index >= 0 and item_index < item_results.size():
		var rec: Dictionary = item_results[item_index]
		rec["sequence_completed"] = true
		item_results[item_index] = rec
	_set_feedback("Nice reading! You followed every word.", true)
	_set_next_visible(true)


func _follow_token_valid(token: int) -> bool:
	return token == _follow_token and is_inside_tree() and phase == "part1" \
		and not completed


func _style_follow_word(index: int, state: String) -> void:
	if index < 0 or index >= _follow_word_panels.size():
		return
	var panel: PanelContainer = _follow_word_panels[index]
	if panel == null or not is_instance_valid(panel):
		return
	panel.add_theme_stylebox_override("panel", _word_box(state))
	if index < _follow_word_labels.size():
		var label: Label = _follow_word_labels[index]
		if label != null and is_instance_valid(label):
			label.add_theme_color_override("font_color",
				WQColors.GREEN_DEEP if state == "done" else WQColors.WOOD_DARK)
	var dot: PanelContainer = find_child("FollowDot_%d" % (index + 1), true, false) as PanelContainer
	if dot != null and is_instance_valid(dot):
		var dbox: StyleBoxFlat = StyleBoxFlat.new()
		dbox.bg_color = Color(0.94, 0.92, 0.84)
		dbox.border_color = Color(0.62, 0.56, 0.40)
		dbox.set_border_width_all(1)
		dbox.set_corner_radius_all(7)
		if state == "active":
			dbox.bg_color = Color(1.0, 0.82, 0.30)
			dbox.border_color = Color(0.72, 0.46, 0.08)
		elif state == "done":
			dbox.bg_color = Color(0.42, 0.76, 0.36)
			dbox.border_color = Color(0.20, 0.48, 0.18)
		dot.add_theme_stylebox_override("panel", dbox)


func _on_word_block_pressed(index: int, word: String, button: Button) -> void:
	if phase != "part2" or answered or completed:
		return
	var item: Dictionary = _current_item()
	if item.is_empty() or item_index < 0 or item_index >= item_results.size():
		return
	choice_press_count += 1
	last_tapped = word
	var rec: Dictionary = item_results[item_index]
	rec["attempts"] = int(rec.get("attempts", 0)) + 1
	var expected_position: int = int(item.get("position", -1))
	var position_ok: bool = index == expected_position
	var word_ok: bool = _normalise(word) == _normalise(str(item.get("target", "")))
	var correct: bool = position_ok and word_ok
	WordTrailAudio.stop()

	if not correct:
		rec["wrong_attempts"] = int(rec.get("wrong_attempts", 0)) + 1
		item_results[item_index] = rec
		_record_miss(str(item.get("target", "")))
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_set_feedback("Try again! Check the position and the word.", false)
		_flash_word_block(button)
		return

	answered = true
	rec["final_correct"] = true
	rec["first_try_correct"] = int(rec.get("wrong_attempts", 0)) == 0
	rec["score"] = 1
	rec["stars"] = 1
	item_results[item_index] = rec
	score += 1
	stars_earned += 1
	part2_score += 1
	_style_word_block(button, "correct")
	for other: Button in _part2_buttons:
		if other != button:
			_style_word_block(other, "disabled")
			other.disabled = true
			other.mouse_default_cursor_shape = Control.CURSOR_ARROW
	_update_stats_labels()
	Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
	_show_star_reward()
	var label_text: String = ("the first word" if expected_position == 0
		else "the last word" if expected_position == 4
		else "the word \"%s\"" % str(item.get("target", "")))
	_set_feedback("Great job! You found %s." % label_text, true)
	_set_next_visible(true)
	_mark_part2_sequence_progress()


func _flash_word_block(button: Button) -> void:
	if button == null or not is_instance_valid(button):
		return
	button.disabled = true
	_style_word_block(button, "wrong")
	await get_tree().create_timer(maxf(0.05, wrong_flash_seconds)).timeout
	if not is_instance_valid(button) or answered or phase != "part2":
		return
	button.disabled = false
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_word_block(button, "normal")


func _mark_part2_sequence_progress() -> void:
	var current: Dictionary = _current_item()
	var sentence: String = str(current.get("sentence", ""))
	var complete: bool = true
	var rows: Array[int] = []
	for i: int in range(PART_SIZE, TOTAL_ITEMS):
		var rec: Dictionary = item_results[i]
		if str(rec.get("sentence", "")) != sentence:
			continue
		rows.append(i)
		if not bool(rec.get("final_correct", false)):
			complete = false
	if not complete:
		return
	for i: int in rows:
		var rec: Dictionary = item_results[i]
		rec["sequence_completed"] = true
		item_results[i] = rec
	for i: int in rows:
		var position: int = int(item_results[i].get("requested_position", -1))
		if position < 0:
			continue
		var badge: Label = find_child("PositionBadge_%d" % (position + 1),
			true, false) as Label
		if badge != null and is_instance_valid(badge):
			badge.text = "✓"
			badge.add_theme_color_override("font_color", WQColors.GREEN_DEEP)


func _set_next_visible(value: bool) -> void:
	if _next_button == null or not is_instance_valid(_next_button):
		return
	_next_button.visible = value


func _set_feedback(text: String, success: bool) -> void:
	if _feedback_label == null or not is_instance_valid(_feedback_label):
		return
	_feedback_label.text = text
	_feedback_label.add_theme_color_override("font_color",
		WQColors.GREEN_DEEP if success else WQColors.CORAL_EDGE)


func _update_stats_labels() -> void:
	if _question_label != null and is_instance_valid(_question_label):
		_question_label.text = _question_counter_text()
	if _score_label != null and is_instance_valid(_score_label):
		_score_label.text = _score_text()
	if _star_label != null and is_instance_valid(_star_label):
		_star_label.text = _star_text()


func _show_star_reward() -> void:
	var star: Label = UIKit.display_label("★ +1", 26, Color(1.0, 0.80, 0.16))
	star.name = "StarReward"
	star.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	star.position = Vector2(-UIKit.px(128.0), UIKit.px(66.0))
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(star)
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(star, "position:y", star.position.y - UIKit.px(26.0), 0.7) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(star, "modulate:a", 0.0, 0.7).set_delay(0.2)
	tween.chain().tween_callback(star.queue_free)


func _on_next_pressed() -> void:
	if not _can_advance():
		return
	next_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	answered = false
	follow_ready = false
	follow_active = false
	if phase == "part1" and item_index >= PART_SIZE - 1:
		phase = "part2"
		item_index = PART_SIZE
		_rebuild()
		return
	if phase == "part2" and item_index >= TOTAL_ITEMS - 1:
		phase = "comprehension"
		comp_index = 0
		_rebuild()
		return
	item_index += 1
	_rebuild()


func _record_miss(word: String) -> void:
	var normalised: String = _normalise(word)
	if normalised.is_empty():
		return
	for existing: String in missed:
		if _normalise(existing) == normalised:
			return
	missed.append(normalised)


# -----------------------------------------------------------------------------
# Supplemental comprehension
# -----------------------------------------------------------------------------

func _current_comprehension() -> Dictionary:
	if comp_index < 0 or comp_index >= COMPREHENSION.size():
		return {}
	return COMPREHENSION[comp_index]


func _build_comprehension_preview() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ComprehensionPreview"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 1.1
	var box: StyleBoxFlat = WQStyles.card_soft()
	box.bg_color = Color(1.0, 0.97, 0.84, 0.99)
	box.border_color = Color(0.90, 0.70, 0.30)
	box.set_border_width_all(2)
	box.set_corner_radius_all(int(round(UIKit.px(14.0))))
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(6.0)
	box.content_margin_bottom = UIKit.px(6.0)
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	panel.add_child(column)
	column.add_child(_banner_caption("COMPREHENSION QUESTIONS",
		Color(0.88, 0.62, 0.20), Color(0.32, 0.20, 0.06), "CompPreviewCaption"))

	for qi: int in COMPREHENSION.size():
		var q: Dictionary = COMPREHENSION[qi]
		var qcol: VBoxContainer = VBoxContainer.new()
		qcol.name = "CompPreviewRow%d" % (qi + 1)
		qcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qcol.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
		column.add_child(qcol)

		var row: HBoxContainer = HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
		qcol.add_child(row)

		var badge: PanelContainer = PanelContainer.new()
		badge.custom_minimum_size = Vector2(UIKit.px(24.0), UIKit.px(24.0))
		badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var bbox: StyleBoxFlat = StyleBoxFlat.new()
		bbox.bg_color = Color(0.94, 0.44, 0.42)
		bbox.set_corner_radius_all(int(round(UIKit.px(12.0))))
		badge.add_theme_stylebox_override("panel", bbox)
		var bl: Label = UIKit.display_label(str(qi + 1), 12, Color(1.0, 0.98, 0.92))
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bl.add_theme_font_size_override("font_size", _fs(12, 10, 10))
		bl.add_theme_constant_override("outline_size", 0)
		badge.add_child(bl)
		row.add_child(badge)

		var ql: Label = _body(str(q.get("question", "")), 14, WQColors.INK,
			"CompPreviewQ%d" % (qi + 1), true)
		ql.add_theme_font_size_override("font_size", _fs(14, 12, 12))
		ql.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ql)

		var answers: HBoxContainer = HBoxContainer.new()
		answers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		answers.alignment = BoxContainer.ALIGNMENT_END
		answers.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
		qcol.add_child(answers)
		for ci: int in (q.get("choices", []) as Array).size():
			var choice: Variant = (q.get("choices", []) as Array)[ci]
			var chip: PanelContainer = PanelContainer.new()
			chip.name = "CompPreviewChip_%d_%d" % [qi + 1, ci + 1]
			chip.custom_minimum_size = Vector2(UIKit.px(_lv(64.0, 52.0, 44.0)), UIKit.px(_lv(28.0, 24.0, 22.0)))
			var cbox: StyleBoxFlat = WQStyles.card_soft()
			cbox.bg_color = Color(1.0, 0.99, 0.92)
			cbox.border_color = Color(0.76, 0.60, 0.34)
			cbox.set_border_width_all(1)
			cbox.set_corner_radius_all(int(round(UIKit.px(9.0))))
			chip.add_theme_stylebox_override("panel", cbox)
			var cl: Label = UIKit.body_medium_label(str(choice), 12, true, false)
			cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			cl.add_theme_font_size_override("font_size", _fs(12, 10, 10))
			cl.add_theme_color_override("font_color", WQColors.INK_SOFT)
			cl.add_theme_constant_override("outline_size", 0)
			chip.add_child(cl)
			answers.add_child(chip)
	return panel


func _build_target_words_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "TargetWordsPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 0.9
	var box: StyleBoxFlat = WQStyles.card_soft()
	box.bg_color = Color(1.0, 0.97, 0.99, 0.99)
	box.border_color = Color(0.86, 0.58, 0.76)
	box.set_border_width_all(2)
	box.set_corner_radius_all(int(round(UIKit.px(14.0))))
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(6.0)
	box.content_margin_bottom = UIKit.px(6.0)
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	panel.add_child(column)
	column.add_child(_banner_caption("TARGET WORDS",
		Color(0.80, 0.48, 0.68), Color(1.0, 0.97, 0.99), "TargetWordsCaption"))
	var row: HFlowContainer = HFlowContainer.new()
	row.name = "TargetWordsCards"
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("h_separation", int(round(UIKit.px(6.0))))
	row.add_theme_constant_override("v_separation", int(round(UIKit.px(4.0))))
	column.add_child(row)
	for word: String in TARGET_WORDS:
		var card: PanelContainer = PanelContainer.new()
		card.name = "TargetWordCard_%s" % word
		card.custom_minimum_size = Vector2(maxf(UIKit.px(_lv(78.0, 62.0, 58.0)), 48.0),
			maxf(UIKit.px(_lv(48.0, 40.0, 38.0)), 36.0))
		var cbox: StyleBoxFlat = WQStyles.card_soft()
		cbox.bg_color = WORD_COLORS.get(word, WQColors.CREAM)
		cbox.border_color = Color(0.58, 0.46, 0.28)
		cbox.set_border_width_all(2)
		cbox.set_corner_radius_all(int(round(UIKit.px(10.0))))
		card.add_theme_stylebox_override("panel", cbox)
		var label: Label = UIKit.display_label(word.to_upper(), 18, WQColors.INK)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", _fs(18, 15, 15))
		label.add_theme_constant_override("outline_size", 0)
		card.add_child(label)
		row.add_child(card)
	return panel


func _build_comprehension() -> Control:
	var wrapper: VBoxContainer = VBoxContainer.new()
	wrapper.name = "ComprehensionWrap"
	wrapper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrapper.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))

	var top: BoxContainer = (VBoxContainer.new() if _portrait() else HBoxContainer.new())
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	wrapper.add_child(top)
	top.add_child(_build_scene_panel())

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ComprehensionPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 1.2
	panel.add_theme_stylebox_override("panel", WQStyles.card_elevated())
	top.add_child(panel)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "ComprehensionColumn"
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	panel.add_child(column)

	var title: Label = UIKit.display_label("COMPREHENSION QUESTIONS",
		20, WQColors.GREEN_DEEP)
	title.name = "ComprehensionTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(20, 16, 16))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var score_label: Label = UIKit.body_medium_label(
		"Comprehension: %d / %d    •    Question %d of %d" % [
			comprehension_score, COMPREHENSION_TOTAL, comp_index + 1,
			COMPREHENSION_TOTAL],
		13, true, false)
	score_label.name = "ComprehensionScoreLabel"
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_label.add_theme_font_size_override("font_size", _fs(13, 12, 12))
	score_label.add_theme_color_override("font_color", WQColors.INK_SOFT)
	score_label.add_theme_constant_override("outline_size", 0)
	column.add_child(score_label)

	column.add_child(_sentence_card("They went to the church.",
		"ComprehensionSentence", 24))

	var question: Dictionary = _current_comprehension()
	if question.is_empty():
		return wrapper
	var q: Label = UIKit.display_label(str(question["question"]), 26, WQColors.INK)
	q.name = "ComprehensionQuestion"
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	q.add_theme_font_size_override("font_size", _fs(26, 20, 20))
	q.add_theme_constant_override("outline_size", 0)
	column.add_child(q)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ComprehensionChoices"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(row)
	var choices: Array = question.get("choices", []) as Array
	for i: int in choices.size():
		var text: String = str(choices[i])
		var button: Button = Button.new()
		button.name = "CompChoice_%d" % (i + 1)
		button.text = text
		button.focus_mode = Control.FOCUS_NONE
		button.clip_text = false
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.custom_minimum_size = Vector2(
			maxf(UIKit.px(_lv(160.0, 140.0, 130.0)), 88.0),
			maxf(UIKit.px(_lv(66.0, 54.0, 52.0)), 44.0))
		button.add_theme_font_override("font", UIKit.font_display_face())
		button.add_theme_font_size_override("font_size", _fs(21, 16, 16))
		for state: String in ["font_color", "font_hover_color", "font_pressed_color",
				"font_focus_color", "font_disabled_color"]:
			button.add_theme_color_override(state, WQColors.INK)
		_style_comprehension_button(button, "normal")
		button.pressed.connect(_on_comprehension_pressed.bind(text, button))
		row.add_child(button)

	var feedback: Label = UIKit.body_medium_label("", 14, true, true)
	feedback.name = "ComprehensionFeedback"
	feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(30.0), 30.0))
	feedback.add_theme_font_size_override("font_size", _fs(14, 12, 12))
	feedback.add_theme_constant_override("outline_size", 0)
	column.add_child(feedback)

	var next: Button = _pill_button(
		"FINISH" if comp_index >= COMPREHENSION_TOTAL - 1 else "NEXT QUESTION",
		true, Vector2(190.0, 50.0))
	next.name = "ComprehensionNextButton"
	next.visible = answered
	next.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	next.pressed.connect(_on_comprehension_next)
	column.add_child(next)

	# The comprehension phase keeps a single focused question panel: the sentence
	# context is already inside it, so a second Follow and Read strip and a
	# non-interactive preview would only duplicate the same content.
	return wrapper


func _on_comprehension_pressed(choice: String, button: Button) -> void:
	if phase != "comprehension" or answered or completed:
		return
	var question: Dictionary = _current_comprehension()
	if question.is_empty() or comp_index < 0 or comp_index >= comprehension_results.size():
		return
	choice_press_count += 1
	last_tapped = choice
	var rec: Dictionary = comprehension_results[comp_index]
	rec["attempts"] = int(rec.get("attempts", 0)) + 1
	var correct: bool = _normalise(choice) == _normalise(str(question["answer"]))
	if not correct:
		rec["wrong_attempts"] = int(rec.get("wrong_attempts", 0)) + 1
		comprehension_results[comp_index] = rec
		_style_comprehension_button(button, "wrong")
		button.disabled = true
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_set_comprehension_feedback("Try again! Think about who went and where.",
			false)
		return

	answered = true
	rec["correct"] = true
	rec["first_try_correct"] = int(rec.get("wrong_attempts", 0)) == 0
	comprehension_results[comp_index] = rec
	comprehension_score += 1
	_style_comprehension_button(button, "correct")
	for child: Node in button.get_parent().get_children():
		if child is Button and child != button:
			var other: Button = child as Button
			_style_comprehension_button(other, "disabled")
			other.disabled = true
			other.mouse_default_cursor_shape = Control.CURSOR_ARROW
	Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
	_set_comprehension_feedback("Correct! Great thinking.", true)
	var score_label: Label = find_child("ComprehensionScoreLabel", true, false) as Label
	if score_label != null and is_instance_valid(score_label):
		score_label.text = "Comprehension: %d / %d    •    Question %d of %d" % [
			comprehension_score, COMPREHENSION_TOTAL, comp_index + 1,
			COMPREHENSION_TOTAL]
	var next: Button = find_child("ComprehensionNextButton", true, false) as Button
	if next != null and is_instance_valid(next):
		next.visible = true


func _style_comprehension_button(button: Button, state: String) -> void:
	if button == null or not is_instance_valid(button):
		return
	var fill: Color = Color(1.0, 0.93, 0.76)
	var edge: Color = Color(0.52, 0.40, 0.24)
	if state == "correct":
		fill = Color(0.64, 0.90, 0.58)
		edge = Color(0.20, 0.56, 0.20)
	elif state == "wrong":
		fill = Color(1.0, 0.70, 0.70)
		edge = Color(0.76, 0.24, 0.28)
	elif state == "disabled":
		fill = fill.lerp(Color(0.86, 0.86, 0.86), 0.40)
	for state_name: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(state_name,
			WQStyles.answer(fill, edge, state_name if state_name != "hover_pressed" else "pressed"))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _set_comprehension_feedback(text: String, success: bool) -> void:
	var label: Label = find_child("ComprehensionFeedback", true, false) as Label
	if label == null or not is_instance_valid(label):
		return
	label.text = text
	label.add_theme_color_override("font_color",
		WQColors.GREEN_DEEP if success else WQColors.CORAL_EDGE)


func _on_comprehension_next() -> void:
	if phase != "comprehension" or not answered or completed:
		return
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if comp_index < COMPREHENSION_TOTAL - 1:
		comp_index += 1
		answered = false
		_rebuild()
		return
	_finish()


# -----------------------------------------------------------------------------
# Completion and progression
# -----------------------------------------------------------------------------

func _finish() -> void:
	completed = true
	answered = true
	phase = "complete"
	if not completion_recorded:
		completion_recorded = true
		var performance: Dictionary = _word_performance()
		var prior: Dictionary = {}
		var existing: Variant = GameState.word_trail.get(SAVE_KEY, {})
		if typeof(existing) == TYPE_DICTIONARY:
			prior = existing as Dictionary
		var detail: Dictionary = {
			"score": score,
			"best_score": maxi(int(prior.get("best_score", 0)), score),
			"part1_score": part1_score,
			"part2_score": part2_score,
			"comprehension_score": comprehension_score,
			"stars": stars_earned,
			"total": TOTAL_ITEMS,
			"comprehension_total": COMPREHENSION_TOTAL,
			"completed": true,
			"missed": missed.duplicate(),
			"mastered": (performance["mastered"] as Array).duplicate(),
			"review": (performance["review"] as Array).duplicate(),
			"word_stats": _word_stats(),
			"item_results": item_results.duplicate(true),
			"comprehension_results": comprehension_results.duplicate(true),
		}
		var trail: Dictionary = GameState.word_trail.duplicate(true)
		trail[SAVE_KEY] = detail
		GameState.word_trail = trail
		# Canonical church step3 record. record_word_trail_step keeps the best correct
		# score and never unlocks the next destination by itself.
		GameState.record_word_trail_step(
			LOCATION_ID, STEP_ID, score, TOTAL_ITEMS, _words_needing_practice())
		Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
	_rebuild()


func _build_completion() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CompletionPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", WQStyles.card_elevated())

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "CompletionColumn"
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	panel.add_child(column)

	var rating: int = 3 if score >= 18 else 2 if score >= 14 else 1 if score >= 8 else 0
	if comprehension_score == COMPREHENSION_TOTAL and rating < 3:
		rating += 1
	var star_row: HBoxContainer = UIKit.star_row(rating, 3, 38)
	star_row.name = "CompletionStarsRow"
	column.add_child(star_row)

	var heading: Label = UIKit.display_label(COMPLETION_TITLE, 25, WQColors.GREEN_DEEP)
	heading.name = "CompletionTitle"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_theme_font_size_override("font_size", _fs(25, 19, 19))
	heading.add_theme_constant_override("outline_size", 0)
	column.add_child(heading)

	var message: Label = UIKit.body_medium_label(COMPLETION_MESSAGE, 16, true, true)
	message.name = "CompletionMessage"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.add_theme_font_size_override("font_size", _fs(16, 14, 14))
	message.add_theme_color_override("font_color", WQColors.GREEN_DEEP)
	message.add_theme_constant_override("outline_size", 0)
	column.add_child(message)

	var performance: Dictionary = _word_performance()
	var stats: Array = [
		["CompletionScore", "Final score: %d / %d" % [score, TOTAL_ITEMS]],
		["CompletionQuestions", "Questions completed: %d / %d" % [TOTAL_ITEMS, TOTAL_ITEMS]],
		["CompletionPart1", "Part 1 score: %d / %d" % [part1_score, PART_SIZE]],
		["CompletionPart2", "Part 2 score: %d / %d" % [part2_score, PART_SIZE]],
		["CompletionStars", "Stars earned: %d / %d" % [stars_earned, TOTAL_ITEMS]],
		["CompletionComprehension", "Comprehension: %d / %d" % [
			comprehension_score, COMPREHENSION_TOTAL]],
		["CompletionTargetWords", "Target words: %s" % _format_word_list(TARGET_WORDS)],
		["CompletionPractice", "Words needing more practice: %s" % _format_word_list(
			performance["review"])],
		["CompletionMasteredRetries", "Words mastered after retries: %s" % _format_word_list(
			performance["retry_mastered"])],
	]
	var stats_grid: GridContainer = GridContainer.new()
	stats_grid.name = "CompletionStatsGrid"
	stats_grid.columns = 1 if _portrait() else 2
	stats_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_grid.add_theme_constant_override("h_separation", int(round(UIKit.px(12.0))))
	stats_grid.add_theme_constant_override("v_separation", int(round(UIKit.px(2.0))))
	column.add_child(stats_grid)
	for entry: Array in stats:
		var label: Label = _body(str(entry[1]), 14, WQColors.INK, str(entry[0]), true)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", _fs(14, 12, 12))
		stats_grid.add_child(label)

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.name = "CompletionButtons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(buttons)

	var replay: Button = _pill_button("REPLAY ACTIVITY", true, Vector2(180.0, 52.0))
	replay.name = "ReplayActivityButton"
	replay.pressed.connect(_on_replay_activity_pressed)
	buttons.add_child(replay)

	var back: Button = _pill_button("BACK TO CHURCH", false, Vector2(180.0, 52.0))
	back.name = "BackToChurchButton"
	back.pressed.connect(_on_back_pressed)
	buttons.add_child(back)
	return panel


func _word_performance() -> Dictionary:
	var mastered: Array[String] = []
	var retry_mastered: Array[String] = []
	var review: Array[String] = []
	for word: String in VOCAB_WORDS:
		var seen: bool = false
		var all_correct: bool = true
		var any_wrong: bool = false
		for rec: Dictionary in item_results:
			if _normalise(str(rec.get("requested_word", ""))) != _normalise(word):
				continue
			seen = true
			if int(rec.get("wrong_attempts", 0)) > 0:
				any_wrong = true
			if not bool(rec.get("final_correct", false)):
				all_correct = false
		if not seen:
			continue
		if all_correct and not any_wrong:
			mastered.append(word)
		if all_correct and any_wrong:
			retry_mastered.append(word)
		if any_wrong or not all_correct:
			review.append(word)
	return {
		"mastered": mastered,
		"retry_mastered": retry_mastered,
		"review": review,
	}


func _words_needing_practice() -> Array[String]:
	var out: Array[String] = []
	for word: String in _word_performance()["review"]:
		out.append(word)
	var range_items: Array = missed.duplicate()
	for word: String in range_items:
		var normalised: String = _normalise(str(word))
		if normalised.is_empty() or out.has(normalised):
			continue
		# A missed word that was later answered correctly on every appearance is
		# "mastered after retries", not a word that still needs practice.
		var still_unresolved: bool = false
		for rec: Dictionary in item_results:
			if _normalise(str(rec.get("requested_word", ""))) == normalised \
					and not bool(rec.get("final_correct", false)):
				still_unresolved = true
				break
		if still_unresolved:
			out.append(normalised)
	return out


func _word_stats() -> Dictionary:
	var result: Dictionary = {}
	for word: String in VOCAB_WORDS:
		var attempts: int = 0
		var wrong: int = 0
		var resolved: int = 0
		var retries: int = 0
		var items: int = 0
		for rec: Dictionary in item_results:
			if _normalise(str(rec.get("requested_word", ""))) != _normalise(word):
				continue
			items += 1
			attempts += int(rec.get("attempts", 0))
			wrong += int(rec.get("wrong_attempts", 0))
			if bool(rec.get("final_correct", false)):
				resolved += 1
			if int(rec.get("wrong_attempts", 0)) > 0:
				retries += 1
		result[word] = {
			"attempts": attempts,
			"wrong_attempts": wrong,
			"resolved": resolved,
			"retries": retries,
			"items": items,
		}
	return result


func _on_replay_activity_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	phase = "part1"
	item_index = 0
	comp_index = 0
	score = 0
	stars_earned = 0
	part1_score = 0
	part2_score = 0
	comprehension_score = 0
	answered = false
	completed = false
	completion_recorded = false
	follow_ready = false
	follow_active = false
	last_audio_request = ""
	last_audio_ok = false
	last_tapped = ""
	missed.clear()
	_init_results()
	_rebuild()


func _on_back_pressed() -> void:
	back_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if suppress_navigation:
		return
	GameState.active_session_id = "church"
	var router: Node = get_node_or_null("/root/SceneRouter")
	if router != null and router.has_method("goto_scene_faded"):
		router.call("goto_scene_faded", WORD_TRAIL_SCENE)


# -----------------------------------------------------------------------------
# Shared layout helpers
# -----------------------------------------------------------------------------

func _group_caption(text: String, colour: Color, node_name: String) -> Label:
	var label: Label = UIKit.display_label(text, 13, colour)
	label.name = node_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.add_theme_font_size_override("font_size", _fs(13, 11, 11))
	label.add_theme_constant_override("outline_size", 0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


## Small wooden-banner caption used on the learning panels: a rounded plaque with a
## centred display-face label. Purely decorative, so it never intercepts input.
func _banner_caption(text: String, fill: Color, ink: Color, node_name: String) -> PanelContainer:
	var plaque: PanelContainer = PanelContainer.new()
	plaque.name = node_name
	plaque.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = fill.darkened(0.35)
	box.set_border_width_all(2)
	box.set_corner_radius_all(int(round(UIKit.px(10.0))))
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(1.0)
	box.content_margin_bottom = UIKit.px(1.0)
	plaque.add_theme_stylebox_override("panel", box)
	var label: Label = UIKit.display_label(text, 13, ink)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", _fs(13, 11, 11))
	label.add_theme_constant_override("outline_size", 0)
	plaque.add_child(label)
	return plaque


func _body(text: String, size: int, colour: Color, node_name: String,
		wrap: bool = false) -> Label:
	var label: Label = UIKit.body_medium_label(text, size, true, wrap)
	label.name = node_name
	label.add_theme_font_size_override("font_size", _fs(size, maxi(11, size - 1), 11))
	label.add_theme_color_override("font_color", colour)
	label.add_theme_constant_override("outline_size", 0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _sentence_card(text: String, node_name: String, size: int) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.name = node_name
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = WQStyles.instruction()
	box.bg_color = Color(0.90, 0.97, 0.90, 1.0)
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(5.0)
	box.content_margin_bottom = UIKit.px(5.0)
	card.add_theme_stylebox_override("panel", box)
	var label: Label = UIKit.display_label(text, size, WQColors.GREEN_DEEP)
	label.name = "SentenceText"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", _fs(size, maxi(16, size - 4), 18))
	label.add_theme_constant_override("outline_size", 0)
	card.add_child(label)
	return card


func _word_chips(words: Array[String], node_name: String) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = node_name
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	for word: String in words:
		var chip: Label = UIKit.display_label(word, 16, WQColors.INK)
		chip.name = "WordChip_%s" % word
		chip.add_theme_font_size_override("font_size", _fs(16, 13, 13))
		chip.add_theme_constant_override("outline_size", 0)
		chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var box: StyleBoxFlat = WQStyles.card_soft()
		box.bg_color = WORD_COLORS.get(word, WQColors.CREAM)
		box.content_margin_left = UIKit.px(8.0)
		box.content_margin_right = UIKit.px(8.0)
		box.content_margin_top = UIKit.px(3.0)
		box.content_margin_bottom = UIKit.px(3.0)
		var holder: PanelContainer = PanelContainer.new()
		holder.add_theme_stylebox_override("panel", box)
		holder.add_child(chip)
		row.add_child(holder)
	return row


func _pill_button(text: String, primary: bool, min_size: Vector2) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = false
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(
		maxf(UIKit.px(min_size.x), 88.0), maxf(UIKit.px(min_size.y), 44.0))
	button.add_theme_font_override("font", UIKit.font_display_face())
	button.add_theme_font_size_override("font_size", _fs(15, 13, 13))
	var ink: Color = Color(1.0, 0.98, 0.92) if primary else WQColors.INK
	for state: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(state, ink)
	var kind: String = "primary" if primary else "secondary"
	button.add_theme_stylebox_override("normal", WQStyles.button(kind))
	button.add_theme_stylebox_override("hover", WQStyles.button(kind, "hover"))
	button.add_theme_stylebox_override("focus", WQStyles.button(kind, "focus"))
	button.add_theme_stylebox_override("pressed", WQStyles.button(kind, "pressed"))
	button.add_theme_stylebox_override("hover_pressed", WQStyles.button(kind, "pressed"))
	button.add_theme_stylebox_override("disabled", WQStyles.button("disabled"))
	return button


func _format_word_list(words: Array) -> String:
	if words.is_empty():
		return "None"
	var upper: Array[String] = []
	for word: Variant in words:
		upper.append(str(word).to_upper())
	return ", ".join(upper)


func _capture_layout_metrics() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var scroll: ScrollContainer = find_child("PageScroll", true, false) as ScrollContainer
	var panel: Control = find_child("IntroPanel", true, false) as Control
	var story: Control = find_child("StoryPanel", true, false) as Control
	var sentence: Control = find_child("IntroSentence", true, false) as Control
	var instructions: Control = find_child("InstructionsPanel", true, false) as Control
	var rows: Control = find_child("InstructionRows", true, false) as Control
	var targets: Control = find_child("TargetWordsPanel", true, false) as Control
	var start: Button = find_child("StartButton", true, false) as Button
	var avatar: Control = find_child("CharacterDisplay", true, false) as Control
	var art: Control = find_child("IntroChurchArt", true, false) as Control
	layout_metrics = {
		"viewport": _layout_size(),
		"phase": phase,
		"scroll_width": scroll.size.x if scroll else 0.0,
		"scroll_height": scroll.size.y if scroll else 0.0,
		"scroll_content_height": scroll.get_child(0).size.y if scroll and scroll.get_child_count() > 0 else 0.0,
		"scroll_natural_min_height": scroll.get_child(0).get_combined_minimum_size().y if scroll and scroll.get_child_count() > 0 else 0.0,
		"scrollbar_visible": scroll.get_v_scroll_bar().visible if scroll else false,
		"panel_width": panel.size.x if panel else 0.0,
		"panel_height": panel.size.y if panel else 0.0,
		"story_width": story.size.x if story else 0.0,
		"story_height": story.size.y if story else 0.0,
		"sentence_width": sentence.size.x if sentence else 0.0,
		"instructions_width": instructions.size.x if instructions else 0.0,
		"instructions_height": instructions.size.y if instructions else 0.0,
		"instruction_rows_width": rows.size.x if rows else 0.0,
		"targets_width": targets.size.x if targets else 0.0,
		"start_visible": start.visible if start else false,
		"start_width": start.size.x if start else 0.0,
		"start_height": start.size.y if start else 0.0,
		"avatar_width": avatar.size.x if avatar else 0.0,
		"avatar_height": avatar.size.y if avatar else 0.0,
		"art_width": art.size.x if art else 0.0,
		"art_height": art.size.y if art else 0.0,
		"instruction_rows": [],
	}
	if rows != null:
		for child: Node in rows.get_children():
			if child is HBoxContainer:
				var row: HBoxContainer = child as HBoxContainer
				var label: Label = null
				for c: Node in row.get_children():
					if c is Label and str(c.name).begins_with("InstructionLabel"):
						label = c as Label
						break
				layout_metrics["instruction_rows"].append({
					"name": row.name,
					"row_width": row.size.x,
					"row_height": row.size.y,
					"label_width": label.size.x if label else 0.0,
					"label_height": label.size.y if label else 0.0,
					"label_text": label.text if label else "",
				})
	# Vertical budget per section: used by the no-scroll QA pass to prove every
	# essential element fits inside the usable viewport.
	for section: String in ["HeaderSign", "PlayMiddle", "SentenceBoard", "ChoicesRow",
			"ControlsRow", "FollowReadPanel", "LowerLearningPanels", "ProgressPanel",
			"FeedbackRow", "RequestPanel"]:
		var node: Control = find_child(section, true, false) as Control
		layout_metrics["section_" + section] = node.size.y if node else 0.0
	print("[ChurchKindnessWords][layout] %s" % JSON.stringify(layout_metrics))


# -----------------------------------------------------------------------------
# Selected production 3D character
# -----------------------------------------------------------------------------

func _create_character_display() -> SubViewportContainer:
	var container: SubViewportContainer = SubViewportContainer.new()
	container.name = "CharacterDisplay"
	container.custom_minimum_size = Vector2(UIKit.px(104.0), UIKit.px(136.0))
	container.size = container.custom_minimum_size
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var viewport: SubViewport = SubViewport.new()
	viewport.name = "CharacterViewport"
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.size = Vector2i(208, 272)
	container.add_child(viewport)
	_character_viewport = viewport

	var ambient: Environment = Environment.new()
	ambient.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambient.ambient_light_color = Color(0.74, 0.81, 0.90)
	ambient.ambient_light_energy = 0.55
	ambient.background_mode = Environment.BG_COLOR
	ambient.background_color = Color(0.0, 0.0, 0.0, 0.0)
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.environment = ambient
	viewport.add_child(world_environment)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	sun.light_energy = 0.78
	sun.light_color = Color(1.0, 0.97, 0.9)
	sun.shadow_enabled = false
	viewport.add_child(sun)

	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20.0, 140.0, 0.0)
	fill.light_energy = 0.28
	fill.light_color = Color(0.90, 0.94, 1.0)
	fill.shadow_enabled = false
	viewport.add_child(fill)

	var camera: Camera3D = Camera3D.new()
	camera.name = "CharacterCamera"
	camera.fov = 42.0
	camera.position = Vector3(0.55, 1.0, 2.95)
	camera.look_at_from_position(camera.position, Vector3(0.0, 0.78, 0.0), Vector3.UP)
	camera.current = true
	viewport.add_child(camera)

	var avatar: Player3D = Player3D.new()
	avatar.name = "Avatar"
	var character_id: String = str(GameState.character_id).strip_edges().to_lower()
	if character_id.is_empty():
		character_id = "boy"
	VillageWorld.configure_avatar(avatar, character_id)
	avatar.control_enabled = false
	avatar.face_movement = false
	avatar.simulate_physics = false
	avatar.analyze_gait = false
	viewport.add_child(avatar)
	avatar.position = Vector3.ZERO
	# Three-quarter front view facing the learning content, not the camera's back.
	avatar.rotation.y = atan2(1.0, 0.72)
	_character_avatar = avatar
	if avatar.has_method("play_idle"):
		avatar.play_idle()
	_size_character_display(container)
	return container


func _size_character_display(container: SubViewportContainer) -> void:
	if container == null or _character_viewport == null:
		return
	var view: Vector2 = _layout_size()
	var w: float = UIKit.px(104.0)
	var h: float = UIKit.px(136.0)
	if view.y <= 680.0:
		w = UIKit.px(88.0)
		h = UIKit.px(116.0)
	if view.y <= 480.0:
		w = UIKit.px(76.0)
		h = UIKit.px(100.0)
	if _portrait():
		w = UIKit.px(84.0)
		h = UIKit.px(112.0)
	container.custom_minimum_size = Vector2(w, h)
	container.size = Vector2(w, h)
	# SubViewportContainer.stretch = true owns the SubViewport size; assigning it here
	# would only raise "can't change the size" warnings. The container size is the
	# render size, so the avatar stays crisp at every layout.


# -----------------------------------------------------------------------------
# Painted backdrop, garden scene and checkpoint marker
# -----------------------------------------------------------------------------

## Storybook church garden painted behind the 3D guide. Everything is pinned to
## proportions so the scene reads at 1280x720, 854x480 and 600x800 alike.
class GardenScene extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 2.0 or r.size.y <= 2.0:
			return
		var w: float = r.size.x
		var h: float = r.size.y

		# Warm sky wash with a soft sun.
		draw_rect(r, Color(0.74, 0.92, 1.0))
		draw_rect(Rect2(0.0, 0.0, w, h * 0.42), Color(0.64, 0.87, 0.99))
		draw_circle(Vector2(w * 0.16, h * 0.16), minf(w, h) * 0.09,
			Color(1.0, 0.92, 0.52, 0.95))

		# Distant ridge and meadow.
		draw_colored_polygon(PackedVector2Array([
			Vector2(0.0, h * 0.44), Vector2(w * 0.22, h * 0.28),
			Vector2(w * 0.45, h * 0.42), Vector2(w * 0.68, h * 0.26),
			Vector2(w, h * 0.40), Vector2(w, h), Vector2(0.0, h),
		]), Color(0.50, 0.78, 0.44))
		draw_rect(Rect2(0.0, h * 0.44, w, h * 0.56), Color(0.56, 0.83, 0.42))

		# Winding path to the church door.
		draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.18, h), Vector2(w * 0.36, h),
			Vector2(w * 0.52, h * 0.56), Vector2(w * 0.62, h * 0.50),
			Vector2(w * 0.58, h * 0.46), Vector2(w * 0.44, h * 0.54),
		]), Color(0.90, 0.78, 0.55))

		# Rounded bushes behind the flower beds.
		for bush: Array in [
			[Vector2(0.08, 0.72), 0.10], [Vector2(0.26, 0.80), 0.08],
			[Vector2(0.88, 0.70), 0.11], [Vector2(0.72, 0.82), 0.07],
		]:
			var centre: Vector2 = Vector2(w * float(bush[0].x), h * float(bush[0].y))
			var rad: float = minf(w, h) * float(bush[1])
			draw_circle(centre, rad, Color(0.30, 0.60, 0.28))
			draw_circle(centre + Vector2(-rad * 0.7, rad * 0.25), rad * 0.7,
				Color(0.36, 0.67, 0.32))
			draw_circle(centre + Vector2(rad * 0.7, rad * 0.22), rad * 0.68,
				Color(0.33, 0.64, 0.30))

		# Flower beds along the foreground.
		var petals: Array[Color] = [Color(1.0, 0.52, 0.68), Color(1.0, 0.86, 0.32),
			Color(0.78, 0.60, 1.0), Color(1.0, 0.62, 0.38)]
		for i: int in 16:
			var fx: float = 0.04 + fmod(float(i) * 0.062, 0.93)
			var fy: float = 0.82 + fmod(float(i) * 0.047, 0.14)
			var centre: Vector2 = Vector2(w * fx, h * fy)
			var petal: Color = petals[i % petals.size()]
			var s: float = maxf(2.0, minf(w, h) * 0.012)
			draw_line(centre + Vector2(0.0, s), centre + Vector2(0.0, s * 3.2),
				Color(0.22, 0.48, 0.20), maxf(1.0, s * 0.5))
			draw_circle(centre + Vector2(-s, 0.0), s, petal)
			draw_circle(centre + Vector2(s, 0.0), s, petal)
			draw_circle(centre + Vector2(0.0, -s), s, petal)
			draw_circle(centre + Vector2(0.0, s), s, petal)
			draw_circle(centre, s * 0.7, Color(1.0, 0.80, 0.25))

		# Little garden fence along the bottom edge.
		var rail_y: float = h * 0.92
		draw_line(Vector2(0.0, rail_y), Vector2(w, rail_y),
			Color(0.72, 0.52, 0.30), maxf(2.0, h * 0.012))
		for i: int in 9:
			var px: float = w * (0.05 + float(i) * 0.112)
			draw_line(Vector2(px, rail_y - h * 0.05), Vector2(px, rail_y + h * 0.03),
				Color(0.80, 0.60, 0.36), maxf(2.0, h * 0.014))


class Backdrop extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 2.0 or r.size.y <= 2.0:
			return
		draw_rect(r, Color(0.66, 0.86, 0.99))
		var horizon: float = r.size.y * 0.50
		draw_rect(Rect2(0.0, horizon, r.size.x, r.size.y - horizon),
			Color(0.52, 0.78, 0.40))

		# Warm sun and soft cumulus.
		var sun_centre: Vector2 = Vector2(r.size.x * 0.84, r.size.y * 0.13)
		draw_circle(sun_centre, minf(r.size.x, r.size.y) * 0.072,
			Color(1.0, 0.93, 0.56, 0.95))
		for cloud: Array in [
			[Vector2(0.10, 0.12), 0.065], [Vector2(0.18, 0.10), 0.050],
			[Vector2(0.22, 0.055), 0.040], [Vector2(0.52, 0.08), 0.045],
			[Vector2(0.58, 0.06), 0.035], [Vector2(0.64, 0.09), 0.030],
		]:
			draw_circle(Vector2(r.size.x * float(cloud[0].x),
				r.size.y * float(cloud[0].y)),
				minf(r.size.x, r.size.y) * float(cloud[1]),
				Color(1.0, 1.0, 1.0, 0.72))

		# Layered hills behind the village.
		draw_colored_polygon(PackedVector2Array([
			Vector2(0.0, horizon + r.size.y * 0.02),
			Vector2(r.size.x * 0.18, horizon - r.size.y * 0.10),
			Vector2(r.size.x * 0.36, horizon + r.size.y * 0.01),
			Vector2(r.size.x * 0.56, horizon - r.size.y * 0.14),
			Vector2(r.size.x * 0.78, horizon - r.size.y * 0.02),
			Vector2(r.size.x, horizon - r.size.y * 0.08),
			Vector2(r.size.x, r.size.y), Vector2(0.0, r.size.y),
		]), Color(0.38, 0.67, 0.34))
		draw_colored_polygon(PackedVector2Array([
			Vector2(0.0, horizon + r.size.y * 0.10),
			Vector2(r.size.x * 0.24, horizon - r.size.y * 0.02),
			Vector2(r.size.x * 0.48, horizon + r.size.y * 0.08),
			Vector2(r.size.x * 0.72, horizon - r.size.y * 0.01),
			Vector2(r.size.x, horizon + r.size.y * 0.07),
			Vector2(r.size.x, r.size.y), Vector2(0.0, r.size.y),
		]), Color(0.47, 0.75, 0.39))

		# Winding path toward the church.
		draw_colored_polygon(PackedVector2Array([
			Vector2(r.size.x * 0.44, r.size.y),
			Vector2(r.size.x * 0.55, r.size.y),
			Vector2(r.size.x * 0.60, r.size.y * 0.74),
			Vector2(r.size.x * 0.72, r.size.y * 0.62),
			Vector2(r.size.x * 0.66, r.size.y * 0.58),
			Vector2(r.size.x * 0.53, r.size.y * 0.71),
		]), Color(0.82, 0.69, 0.46, 0.90))

		# Simple flowers and grass tufts, pinned to proportions so any aspect works.
		for i: int in 14:
			var fx: float = fmod(0.07 + float(i) * 0.067, 0.94)
			var fy: float = 0.62 + fmod(float(i) * 0.083, 0.30)
			var centre: Vector2 = Vector2(r.size.x * fx, r.size.y * fy)
			var petal: Color = [Color(1.0, 0.55, 0.70), Color(1.0, 0.87, 0.35),
				Color(0.82, 0.63, 1.0)][i % 3]
			draw_line(centre + Vector2(0.0, 4.0), centre + Vector2(0.0, 15.0),
				Color(0.24, 0.48, 0.22), 2.0)
			draw_circle(centre + Vector2(-4.0, 0.0), 4.0, petal)
			draw_circle(centre + Vector2(4.0, 0.0), 4.0, petal)
			draw_circle(centre + Vector2(0.0, -4.0), 4.0, petal)
			draw_circle(centre, 2.6, Color(1.0, 0.80, 0.25))


class CheckpointDot extends Control:
	var state: String = "pending"

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		if size.x <= 1.0 or size.y <= 1.0:
			return
		var centre: Vector2 = size * 0.5
		var radius: float = minf(size.x, size.y) * 0.42
		var fill: Color = Color(0.99, 0.96, 0.87)
		var edge: Color = Color(0.62, 0.52, 0.36)
		if state == "done":
			fill = Color(0.42, 0.76, 0.36)
			edge = Color(0.20, 0.48, 0.18)
		elif state == "current":
			fill = Color(1.0, 0.82, 0.30)
			edge = Color(0.72, 0.46, 0.08)
		draw_circle(centre, radius, fill)
		draw_arc(centre, radius, 0.0, TAU, 20, edge, 2.0, true)
		if state == "done":
			draw_line(centre + Vector2(-radius * 0.42, 0.0),
				centre + Vector2(-radius * 0.10, radius * 0.34),
				Color(1.0, 1.0, 1.0), 2.0, true)
			draw_line(centre + Vector2(-radius * 0.10, radius * 0.34),
				centre + Vector2(radius * 0.46, -radius * 0.32),
				Color(1.0, 1.0, 1.0), 2.0, true)


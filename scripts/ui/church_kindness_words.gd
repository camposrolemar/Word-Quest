class_name ChurchKindnessWords
extends Control
## CHURCH / Activity 3 - SIMULATE: The Kindness Words at Church.
##
## Client-locked sequence:
##   READ AND DISCUSS -> TAP THE WORD IN THE SENTENCE -> FOLLOW THE SENTENCE
##   -> UNDERSTAND THE SENTENCE
##
## The intro is not scored: it reads "They went to the church.", asks who went and
## where they went, explains "they" (the people) and "went" (the action), helps the
## learner recognise all five target words, and reminds them to respect community
## places. The real 3D Church from the production village stands behind the words.
##
## Part 1 (10 items) shows the complete sentence "They went to the church." (items 1-5)
## and "We went to the church." (items 6-10) with every word tappable. There is no
## missing-word blank and no choice list: the learner taps the requested word directly
## in the sentence. A correct answer locks the sentence, awards one point and one star,
## reads the sentence again, and reveals NEXT at once.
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
const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"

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

const DISCUSSION_QUESTIONS: Array[String] = ["Who went to the church?", "Where did they go?"]
const DISCUSSION_ANSWERS: Array[String] = ["They", "To the church"]
const RESPECT_TEXT: String = "Show respect in a church and in every community place."

const INSTRUCTIONS: Array[String] = [
	"Listen to the sentence.",
	"Look at the church.",
	"Tap the asked word.",
	"Follow left to right.",
	"Practice five words.",
	"Answer two questions.",
]

## Part 1 - exact client sequence. The whole sentence stays visible and every word is
## tappable; "church" is requested in items 5/10 but is not a target vocabulary word.
const PART1: Array[Dictionary] = [
	{"id": "p1_01", "part": 1, "sentence": "They went to the church.", "target": "they"},
	{"id": "p1_02", "part": 1, "sentence": "They went to the church.", "target": "went"},
	{"id": "p1_03", "part": 1, "sentence": "They went to the church.", "target": "to"},
	{"id": "p1_04", "part": 1, "sentence": "They went to the church.", "target": "the"},
	{"id": "p1_05", "part": 1, "sentence": "They went to the church.", "target": "church"},
	{"id": "p1_06", "part": 1, "sentence": "We went to the church.", "target": "we"},
	{"id": "p1_07", "part": 1, "sentence": "We went to the church.", "target": "went"},
	{"id": "p1_08", "part": 1, "sentence": "We went to the church.", "target": "to"},
	{"id": "p1_09", "part": 1, "sentence": "We went to the church.", "target": "the"},
	{"id": "p1_10", "part": 1, "sentence": "We went to the church.", "target": "church"},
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
## Timing is a variable so the headless test and capture tools can shorten the
## wrong-answer flash without changing the production rhythm.
static var wrong_flash_seconds: float = 0.55

## The 3D Church backdrop is one permanent VillageWorld for the whole activity.
## The learning panel and its header cover the left of the screen, so the Church
## and the child are framed in the open right-hand window.
const CHURCH_CAMERA_OFFSET: Vector3 = Vector3(10.0, 3.8, 22.0)
const CHURCH_CAMERA_PITCH_DEGREES: float = -5.5
const CHURCH_CAMERA_YAW_DEGREES: float = 50.0
const CHURCH_AVATAR_OFFSET: Vector3 = Vector3(7.2, 0.0, 16.3)
## Portrait keeps the church centred in a much narrower horizontal field.
const CHURCH_CAMERA_OFFSET_PORTRAIT: Vector3 = Vector3(8.0, 3.4, 18.0)
const CHURCH_CAMERA_PITCH_PORTRAIT: float = -3.0
const CHURCH_CAMERA_YAW_PORTRAIT: float = 24.0
const CHURCH_AVATAR_OFFSET_PORTRAIT: Vector3 = Vector3(6.0, 0.0, 10.0)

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
var church_ready: bool = false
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

var _status_label: Label = null
var _feedback_label: Label = null
var _next_button: Button = null
var _score_label: Label = null
var _star_label: Label = null
var _question_label: Label = null
var _word_tap_buttons: Array[Button] = []
var _part2_buttons: Array[Button] = []
var _church_scene: SubViewportContainer = null
var _church_viewport: SubViewport = null
var _church_world: Node3D = null
var _church_camera: Camera3D = null
var _church_avatar: Player3D = null
var _church_idle_timer: Timer = null
var _sky_fallback: ColorRect = null
var layout_metrics: Dictionary = {}


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	_init_results()
	_rebuild()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func _exit_tree() -> void:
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


## Width of the learning panel. Zero means full width (portrait or very narrow);
## otherwise the panel keeps the right side of the screen open for the 3D Church.
func _panel_width() -> float:
	var view: Vector2 = _layout_size()
	if _portrait() or view.x < 700.0:
		return 0.0
	return view.x * 0.62


func _lv(normal: float, compact: float, portrait: float) -> float:
	if _portrait():
		return portrait
	if _compact():
		return compact
	return normal


func _fs(desktop: int, mobile: int, portrait: int = 0) -> int:
	var view: Vector2 = _layout_size()
	var base: int = mobile if view.x < 1000.0 else desktop
	# AGENTS.md section 6: no text in this activity renders below 20 px.
	if _portrait():
		return maxi(20, portrait if portrait > 0 else int(round(float(base) * 0.94)))
	if _compact():
		return maxi(20, int(round(float(base) * 0.90)))
	return maxi(20, base)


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
	if phase == "intro":
		return "Introduction"
	if phase == "comprehension":
		return "Comprehension Questions"
	if phase == "complete":
		return "Activity Complete"
	return ("Part 2 - Follow the Words" if _current_part() == 2
		else "Part 1 - Tap the Word in the Sentence")


func _question_counter_text() -> String:
	if phase == "comprehension":
		return "Question %d of %d" % [comp_index + 1, COMPREHENSION_TOTAL]
	if completed or phase == "complete":
		return "Done"
	return "Item %d of %d" % [clampi(item_index + 1, 1, TOTAL_ITEMS), TOTAL_ITEMS]


func _score_text() -> String:
	if phase == "comprehension":
		return "Comprehension: %d / %d" % [comprehension_score, COMPREHENSION_TOTAL]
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
	WordTrailAudio.stop()
	# The full-screen 3D Church background and its sky fallback are permanent
	# children of this screen: they are never detached, rebuilt or freed here, so
	# exactly one VillageWorld lives for the whole activity entry.
	for child: Node in get_children():
		if child == _church_scene or child == _sky_fallback:
			continue
		remove_child(child)
		child.queue_free()
	_status_label = null
	_feedback_label = null
	_next_button = null
	_score_label = null
	_star_label = null
	_question_label = null
	_word_tap_buttons.clear()
	_part2_buttons.clear()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	_clear()
	UIKit.begin(_layout_size())
	_mount_church_background()
	_apply_church_composition()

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
	# AGENTS.md section 6: critical UI stays out of the outer 5% of the viewport.
	# Landscape Android notches and gesture zones are on the left/right edges, so
	# the horizontal margin uses the measured safe area instead of a fixed 26 px.
	var side: float = clampf(UIKit.safe_inset(_layout_size().x, true), 10.0, 80.0)
	var vert: float = clampf(UIKit.safe_inset(_layout_size().y, false), 4.0, 4.0)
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


## The 3D background is mounted once and stays mounted for every phase. Later
## page children are added after it, so the UI always draws on top.
func _mount_church_background() -> void:
	if _sky_fallback == null or not is_instance_valid(_sky_fallback):
		_sky_fallback = ColorRect.new()
		_sky_fallback.name = "SkyFallback"
		_sky_fallback.color = Color(0.66, 0.86, 0.99)
		_sky_fallback.set_anchors_preset(Control.PRESET_FULL_RECT)
		_sky_fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_sky_fallback)
	var scene: SubViewportContainer = _ensure_church_scene()
	if scene != null and scene.get_parent() == null:
		add_child(scene)


# -----------------------------------------------------------------------------
# Header and intro
# -----------------------------------------------------------------------------


func _build_header() -> Control:
	var board: PanelContainer = PanelContainer.new()
	board.name = "HeaderSign"
	# The sign sits over the learning column, leaving the 3D Church window on the
	# right open from the very top of the screen.
	board.size_flags_horizontal = (Control.SIZE_EXPAND_FILL if _panel_width() <= 0.0
		else Control.SIZE_SHRINK_BEGIN)
	board.custom_minimum_size = Vector2(_panel_width(), 0.0)
	board.add_theme_stylebox_override("panel", WQStyles.wooden_sign_compact())

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "HeaderRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	board.add_child(row)

	var back: Button = _pill_button("BACK", false, Vector2(110.0, 88.0))
	back.name = "BackButton"
	back.add_theme_font_size_override("font_size", _fs(28, 22, 22))
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_on_back_pressed)
	row.add_child(back)

	var titles: VBoxContainer = VBoxContainer.new()
	titles.name = "HeaderTitles"
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	titles.add_theme_constant_override("separation", 0)
	row.add_child(titles)

	var dest: Label = UIKit.display_label(DESTINATION_TEXT, 20, Color(1.0, 0.86, 0.48))
	dest.name = "DestinationLabel"
	dest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dest.add_theme_font_size_override("font_size", _fs(24, 20, 20))
	dest.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	dest.add_theme_constant_override("outline_size", 2)
	titles.add_child(dest)

	var title: Label = UIKit.display_label(TITLE_TEXT.to_upper(), 34, Color(1.0, 0.97, 0.86))
	title.name = "TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(36, 26, 28))
	title.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	title.add_theme_constant_override("outline_size", 3)
	title.add_theme_constant_override("line_spacing", 0)
	titles.add_child(title)

	var part: Label = UIKit.display_label(_part_title(), 22,
		Color(0.98, 0.93, 0.78))
	part.name = "PartLabel"
	part.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	part.add_theme_font_size_override("font_size", _fs(24, 20, 20))
	part.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	part.add_theme_constant_override("outline_size", 2)
	titles.add_child(part)

	# The intro has nothing scored yet and the completion card repeats every
	# result, so both phases keep the sign clean. Comprehension reports its own
	# question progress instead of the 20-item counter.
	if phase in ["part1", "part2", "comprehension"]:
		var stats: VBoxContainer = VBoxContainer.new()
		stats.name = "StatsColumn"
		stats.custom_minimum_size = Vector2(UIKit.px(_lv(208.0, 172.0, 172.0)), 0.0)
		stats.alignment = BoxContainer.ALIGNMENT_CENTER
		stats.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
		row.add_child(stats)

		_question_label = UIKit.display_label(_question_counter_text(), 20,
			Color(1.0, 0.96, 0.82))
		_question_label.name = "QuestionCounter"
		_question_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_question_label.add_theme_font_size_override("font_size", _fs(22, 20, 20))
		_question_label.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
		_question_label.add_theme_constant_override("outline_size", 2)
		stats.add_child(_question_label)

		_score_label = UIKit.display_label(_score_text(), 20, Color(0.92, 1.0, 0.84))
		_score_label.name = "ScoreLabel"
		_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_score_label.add_theme_font_size_override("font_size", _fs(22, 20, 20))
		_score_label.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
		_score_label.add_theme_constant_override("outline_size", 2)
		stats.add_child(_score_label)

		if phase in ["part1", "part2"]:
			_star_label = UIKit.display_label(_star_text(), 20, Color(1.0, 0.90, 0.40))
			_star_label.name = "StarLabel"
			_star_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			_star_label.add_theme_font_size_override("font_size", _fs(22, 20, 20))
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
	panel.size_flags_horizontal = (Control.SIZE_EXPAND_FILL if _panel_width() <= 0.0
		else Control.SIZE_SHRINK_BEGIN)
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel.custom_minimum_size = Vector2(_panel_width(), 0.0)
	panel.add_theme_stylebox_override("panel", WQStyles.card_elevated())

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "IntroColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(_lv(3.0, 2.0, 3.0)))))
	panel.add_child(column)

	# Sentence and target words first (full panel width), then the discussion
	# beside the six short steps, then START.
	column.add_child(_build_intro_sentence_row())
	column.add_child(_build_intro_target_words_board())

	var top: BoxContainer = (VBoxContainer.new() if _portrait()
		else HBoxContainer.new())
	top.name = "IntroTop"
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_theme_constant_override("separation", int(round(UIKit.px(_lv(10.0, 6.0, 6.0)))))
	column.add_child(top)

	top.add_child(_build_intro_story())
	top.add_child(_build_intro_instructions())

	var start: Button = _pill_button("START ACTIVITY", true,
		Vector2(_lv(280.0, 210.0, 250.0), _lv(90.0, 64.0, 72.0)))
	start.name = "StartButton"
	start.add_theme_font_size_override("font_size", _fs(30, 22, 24))
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	start.pressed.connect(_on_start_pressed)
	column.add_child(start)
	return panel


## The sentence appears exactly once, with LISTEN beside it.
func _build_intro_sentence_row() -> Control:
	var row: BoxContainer = (VBoxContainer.new() if _portrait()
		else HBoxContainer.new())
	row.name = "IntroSentenceRow"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))

	var sentence_card: PanelContainer = _sentence_card("They went to the church.",
		"IntroSentence", _fs(38, 28, 30))
	sentence_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sentence_card)

	var listen: Button = _pill_button("LISTEN", false, Vector2(150.0, 90.0))
	listen.name = "IntroListenButton"
	listen.icon = ArtLibrary.UI_ACTIVITY_SOUND
	listen.add_theme_constant_override("icon_max_width", int(round(UIKit.px(28.0))))
	listen.add_theme_font_size_override("font_size", _fs(28, 20, 22))
	listen.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	listen.pressed.connect(_on_intro_listen_pressed)
	row.add_child(listen)
	return row


## Compact discussion only: who / where / what the two key words mean / remember.
func _build_intro_story() -> Control:
	var story: PanelContainer = PanelContainer.new()
	story.name = "StoryPanel"
	story.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story.size_flags_stretch_ratio = 1.2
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
	column.add_theme_constant_override("separation", int(round(UIKit.px(_lv(5.0, 3.0, 4.0)))))
	story.add_child(column)

	for qi: int in DISCUSSION_ANSWERS.size():
		var prompt: String = "WHO?" if qi == 0 else "WHERE?"
		var qa: Label = _body("%s  %s" % [prompt, DISCUSSION_ANSWERS[qi]],
			26, WQColors.WOOD_DARK, "DiscussionQA%d" % (qi + 1), true)
		column.add_child(qa)

	var meanings: Label = _body("they = people  â€¢  went = action", 26, WQColors.GREEN_DEEP,
		"WordMeaningsText", true)
	column.add_child(meanings)

	var respect: Label = _body(RESPECT_TEXT, 26, WQColors.CORAL_EDGE, "RespectText", true)
	column.add_child(respect)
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
	column.add_theme_constant_override("separation", int(round(UIKit.px(_lv(4.0, 2.0, 3.0)))))
	panel.add_child(column)

	var rows: VBoxContainer = VBoxContainer.new()
	rows.name = "InstructionRows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", int(round(UIKit.px(_lv(3.0, 2.0, 2.0)))))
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
	badge.custom_minimum_size = Vector2(UIKit.px(_lv(28.0, 24.0, 26.0)), UIKit.px(_lv(28.0, 24.0, 26.0)))
	badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var badge_box: StyleBoxFlat = StyleBoxFlat.new()
	badge_box.bg_color = Color(0.40, 0.63, 0.30, 1.0)
	badge_box.border_color = Color(0.24, 0.40, 0.18, 1.0)
	badge_box.set_border_width_all(2)
	badge_box.set_corner_radius_all(int(round(UIKit.px(_lv(14.0, 12.0, 13.0)))))
	badge_box.content_margin_left = 0.0
	badge_box.content_margin_right = 0.0
	badge_box.content_margin_top = 0.0
	badge_box.content_margin_bottom = 0.0
	badge.add_theme_stylebox_override("panel", badge_box)
	row.add_child(badge)

	var number_label: Label = UIKit.display_label(str(number), 22, Color(1.0, 0.98, 0.92))
	number_label.name = "NumberLabel%d" % number
	number_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	number_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	number_label.add_theme_font_size_override("font_size", _fs(22, 20, 20))
	number_label.add_theme_constant_override("outline_size", 0)
	badge.add_child(number_label)

	var label: Label = UIKit.body_medium_label(text, 20, true, true)
	label.name = "InstructionLabel%d" % number
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", _fs(26, 20, 22))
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
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(2.0)
	panel.add_theme_stylebox_override("panel", box)

	var cards: HFlowContainer = HFlowContainer.new()
	cards.name = "TargetWordsBoardCards"
	cards.alignment = FlowContainer.ALIGNMENT_CENTER
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("h_separation", int(round(UIKit.px(6.0))))
	cards.add_theme_constant_override("v_separation", int(round(UIKit.px(4.0))))
	panel.add_child(cards)

	var title: Label = UIKit.display_label("TARGET WORDS:", 22, WQColors.GREEN_DEEP)
	title.name = "TargetWordsCaption"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.add_theme_font_size_override("font_size", _fs(22, 20, 20))
	title.add_theme_constant_override("outline_size", 0)
	cards.add_child(title)

	for word: String in TARGET_WORDS:
		var card: PanelContainer = PanelContainer.new()
		card.name = "TargetWordBoard_%s" % word
		card.custom_minimum_size = Vector2(maxf(UIKit.px(_lv(96.0, 76.0, 64.0)), 52.0),
			maxf(UIKit.px(_lv(40.0, 36.0, 34.0)), 36.0))
		var cbox: StyleBoxFlat = WQStyles.card_soft()
		cbox.bg_color = WORD_COLORS.get(word, WQColors.CREAM)
		cbox.border_color = Color(0.56, 0.44, 0.24)
		cbox.set_border_width_all(2)
		cbox.set_corner_radius_all(10)
		card.add_theme_stylebox_override("panel", cbox)
		var label: Label = UIKit.display_label(word, 28, WQColors.INK)
		label.name = "TargetWordBoardLabel_%s" % word
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", _fs(28, 22, 22))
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
	_rebuild()


func _build_play_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "MainPanel"
	panel.size_flags_horizontal = (Control.SIZE_EXPAND_FILL if _panel_width() <= 0.0
		else Control.SIZE_SHRINK_BEGIN)
	panel.custom_minimum_size = Vector2(_panel_width(), 0.0)
	panel.add_theme_stylebox_override("panel", WQStyles.card_elevated())

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "PlayColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(_lv(6.0, 4.0, 4.0)))))
	panel.add_child(column)

	var item: Dictionary = _current_item()
	if item.is_empty():
		return panel

	column.add_child(_build_work_panel(item))
	column.add_child(_build_progress())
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

	work.add_child(_build_controls())
	work.add_child(_build_feedback_row())
	return work


func _build_part1_sentence_board(item: Dictionary) -> Control:
	var board: PanelContainer = PanelContainer.new()
	board.name = "SentenceBoard"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.clip_contents = true
	var box: StyleBoxFlat = WQStyles.instruction()
	box.bg_color = Color(1.0, 0.99, 0.94, 1.0)
	box.border_color = Color(0.72, 0.54, 0.26)
	box.set_border_width_all(3)
	box.set_corner_radius_all(int(round(UIKit.px(14.0))))
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(6.0)
	box.content_margin_bottom = UIKit.px(6.0)
	board.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	board.add_child(column)

	# The full sentence stays visible. Every word is a real button: no blank,
	# no choice list, no duplicate row of the same sentence.
	var row: HFlowContainer = HFlowContainer.new()
	row.name = "SentenceWords"
	_word_tap_buttons.clear()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("h_separation", int(round(UIKit.px(16.0))))
	row.add_theme_constant_override("v_separation", int(round(UIKit.px(16.0))))
	column.add_child(row)

	_word_tap_buttons.clear()
	var words: Array[String] = _sentence_words(str(item.get("sentence", "")))
	for i: int in words.size():
		var button: Button = Button.new()
		button.name = "WordTap_%d" % (i + 1)
		button.text = words[i]
		button.focus_mode = Control.FOCUS_NONE
		button.clip_text = false
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.custom_minimum_size = Vector2(
			maxf(UIKit.px(_lv(128.0, 96.0, 92.0)), 56.0),
			maxf(UIKit.px(_lv(100.0, 80.0, 76.0)), 52.0))
		button.add_theme_font_override("font", UIKit.font_display_face())
		button.add_theme_font_size_override("font_size", _fs(38, 28, 30))
		for state: String in ["font_color", "font_hover_color", "font_pressed_color",
				"font_focus_color", "font_disabled_color"]:
			button.add_theme_color_override(state, WQColors.INK)
		_style_word_block(button, "normal")
		button.pressed.connect(_on_sentence_word_pressed.bind(i, words[i], button))
		row.add_child(button)
		_word_tap_buttons.append(button)

	var period: Label = UIKit.display_label(".", 38, WQColors.INK)
	period.name = "SentencePeriod"
	period.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	period.add_theme_font_size_override("font_size", _fs(38, 28, 30))
	period.add_theme_constant_override("outline_size", 0)
	row.add_child(period)
	return board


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

	var row: HFlowContainer = HFlowContainer.new()
	row.name = "WordBlockRow"
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", int(round(UIKit.px(6.0))))
	row.add_theme_constant_override("v_separation", int(round(UIKit.px(6.0))))
	column.add_child(row)

	_part2_buttons.clear()
	var words: Array[String] = _sentence_words(str(item["sentence"]))
	for i: int in words.size():
		var cell: VBoxContainer = VBoxContainer.new()
		cell.name = "WordCell_%d" % (i + 1)
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_FILL
		cell.add_theme_constant_override("separation", 0)
		row.add_child(cell)

		var badge: Label = UIKit.display_label(str(i + 1), 20, WQColors.INK_SOFT)
		badge.name = "PositionBadge_%d" % (i + 1)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.add_theme_font_size_override("font_size", _fs(22, 20, 20))
		badge.add_theme_constant_override("outline_size", 0)
		cell.add_child(badge)

		var button: Button = Button.new()
		button.name = "WordBlock_%d" % (i + 1)
		button.text = words[i]
		button.focus_mode = Control.FOCUS_NONE
		button.clip_text = false
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.custom_minimum_size = Vector2(
			maxf(UIKit.px(_lv(124.0, 96.0, 86.0) if not narrow else _lv(58.0, 52.0, 52.0)), 44.0),
			maxf(UIKit.px(_lv(100.0, 80.0, 76.0) if not narrow else 64.0), 44.0))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_FILL
		button.add_theme_font_override("font", UIKit.font_display_face())
		button.add_theme_font_size_override("font_size", _fs(36, 26, 28) if not narrow else _fs(24, 20, 20))
		for state: String in ["font_color", "font_hover_color", "font_pressed_color",
				"font_focus_color", "font_disabled_color"]:
			button.add_theme_color_override(state, WQColors.INK)
		_style_word_block(button, "normal")
		button.pressed.connect(_on_word_block_pressed.bind(i, words[i], button))
		cell.add_child(button)
		_part2_buttons.append(button)

		if i < words.size() - 1 and not narrow:
			var arrow: Label = UIKit.display_label("â€º", 24, WQColors.INK_SOFT)
			arrow.name = "DirectionArrow_%d" % (i + 1)
			arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			arrow.add_theme_font_size_override("font_size", _fs(24, 20, 20))
			arrow.add_theme_constant_override("outline_size", 0)
			arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(arrow)

	var period: Label = UIKit.display_label(".", 38, WQColors.INK)
	period.name = "SentencePeriod"
	period.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	period.add_theme_font_size_override("font_size", _fs(38, 28, 30))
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
		text = "Tap the word \"%s\" in the sentence." % str(item["target"])
	var request: Label = UIKit.display_label(text, 26, WQColors.WOOD_DARK)
	request.name = "RequestText"
	request.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	request.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	request.add_theme_font_size_override("font_size", _fs(32, 24, 26))
	request.add_theme_constant_override("outline_size", 0)
	panel.add_child(request)
	return panel


func _build_controls() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ControlsRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))

	var listen: Button = _pill_button("LISTEN", true, Vector2(150.0, 96.0))
	listen.name = "ListenButton"
	listen.icon = ArtLibrary.UI_ACTIVITY_SOUND
	listen.add_theme_constant_override("icon_max_width", int(round(UIKit.px(28.0))))
	listen.add_theme_font_size_override("font_size", _fs(28, 20, 22))
	listen.pressed.connect(_on_listen_pressed)
	row.add_child(listen)

	var replay: Button = _pill_button("REPLAY", false, Vector2(150.0, 96.0))
	replay.name = "ReplayButton"
	replay.add_theme_font_size_override("font_size", _fs(28, 20, 22))
	replay.pressed.connect(_on_replay_pressed)
	row.add_child(replay)

	_status_label = UIKit.body_medium_label(
		"", 22, true, true)
	_status_label.name = "AudioStatus"
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", _fs(22, 20, 20))
	_status_label.add_theme_color_override("font_color", WQColors.INK_SOFT)
	_status_label.add_theme_constant_override("outline_size", 0)
	row.add_child(_status_label)
	return row


func _build_feedback_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "FeedbackRow"
	row.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(44.0), 44.0))
	row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))

	_feedback_label = UIKit.body_medium_label("", 20, true, true)
	_feedback_label.name = "FeedbackLabel"
	_feedback_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.add_theme_font_size_override("font_size", _fs(24, 20, 20))
	_feedback_label.add_theme_constant_override("outline_size", 0)
	row.add_child(_feedback_label)

	_next_button = _pill_button("NEXT", true, Vector2(150.0, 96.0))
	_next_button.name = "NextButton"
	_next_button.add_theme_font_size_override("font_size", _fs(30, 22, 24))
	_next_button.visible = _can_advance()
	_next_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_next_button.pressed.connect(_on_next_pressed)
	row.add_child(_next_button)
	return row


## One visual progress display: the twenty checkpoint dots. The header already
## carries the numeric item counter and the score, so the strip repeats neither.
func _build_progress() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ProgressPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = WQStyles.card_soft()
	box.bg_color = Color(1.0, 0.98, 0.91, 0.96)
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(3.0)
	box.content_margin_bottom = UIKit.px(3.0)
	panel.add_theme_stylebox_override("panel", box)

	var summary: HFlowContainer = HFlowContainer.new()
	summary.name = "ProgressSummary"
	summary.alignment = FlowContainer.ALIGNMENT_CENTER
	summary.add_theme_constant_override("h_separation", int(round(UIKit.px(6.0))))
	summary.add_theme_constant_override("v_separation", int(round(UIKit.px(2.0))))
	panel.add_child(summary)

	# The five target words stay visible during play as a compact colour row.
	var targets: HBoxContainer = HBoxContainer.new()
	targets.name = "TargetWords"
	targets.alignment = BoxContainer.ALIGNMENT_CENTER
	targets.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	summary.add_child(targets)
	for word: String in TARGET_WORDS:
		var chip: Label = UIKit.display_label(word, 20, WQColors.INK)
		chip.name = "TargetChip_%s" % word
		chip.add_theme_font_size_override("font_size", _fs(24, 20, 20))
		chip.add_theme_constant_override("outline_size", 0)
		chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var chip_box: StyleBoxFlat = WQStyles.card_soft()
		chip_box.bg_color = WORD_COLORS.get(word, WQColors.CREAM)
		chip_box.content_margin_left = UIKit.px(5.0)
		chip_box.content_margin_right = UIKit.px(5.0)
		chip_box.content_margin_top = UIKit.px(0.0)
		chip_box.content_margin_bottom = UIKit.px(0.0)
		var holder: PanelContainer = PanelContainer.new()
		holder.add_theme_stylebox_override("panel", chip_box)
		holder.add_child(chip)
		targets.add_child(holder)

	var dots: HBoxContainer = HBoxContainer.new()
	dots.name = "CheckpointRow"
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	dots.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	summary.add_child(dots)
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
	return not completed and answered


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


## Part 1: the learner taps a word directly in the complete sentence. There is no
## blank and no choice list, so the tapped token itself must match the request.
func _on_sentence_word_pressed(index: int, word: String, chosen: Button) -> void:
	if phase != "part1" or answered or completed:
		return
	var item: Dictionary = _current_item()
	if item.is_empty() or item_index < 0 or item_index >= item_results.size():
		return
	choice_press_count += 1
	last_tapped = word
	var rec: Dictionary = item_results[item_index]
	rec["attempts"] = int(rec.get("attempts", 0)) + 1
	var correct: bool = _normalise(word) == _normalise(str(item["target"]))
	WordTrailAudio.stop()

	if not correct:
		rec["wrong_attempts"] = int(rec.get("wrong_attempts", 0)) + 1
		item_results[item_index] = rec
		_record_miss(str(item["target"]))
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_set_feedback("Try again! Find \"%s\" in the sentence." % str(item["target"]), false)
		_flash_word_block(chosen)
		return

	answered = true
	rec["final_correct"] = true
	rec["first_try_correct"] = int(rec.get("wrong_attempts", 0)) == 0
	rec["sequence_completed"] = true
	rec["score"] = 1
	rec["stars"] = 1
	item_results[item_index] = rec
	score += 1
	stars_earned += 1
	part1_score += 1
	_style_word_block(chosen, "correct")
	for button: Button in _word_tap_buttons:
		if button != chosen:
			_style_word_block(button, "disabled")
			button.disabled = true
			button.mouse_default_cursor_shape = Control.CURSOR_ARROW
	_update_stats_labels()
	Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
	_show_star_reward()
	_set_feedback("Correct! You found \"%s\". +1 point and +1 star." % word, true)
	# Read the sentence again after the answer, then let the learner move on.
	last_audio_request = str(item["sentence"])
	last_audio_ok = WordTrailAudio.speak_sentence(last_audio_request)
	_set_next_visible(true)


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
	if not is_instance_valid(button) or answered or completed:
		return
	if phase not in ["part1", "part2"]:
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
			badge.text = "âœ“"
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
	var star: Label = UIKit.display_label("â˜… +1", 28, Color(1.0, 0.80, 0.16))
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

	var top: BoxContainer = VBoxContainer.new()
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	wrapper.add_child(top)

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ComprehensionPanel"
	panel.size_flags_horizontal = (Control.SIZE_EXPAND_FILL if _panel_width() <= 0.0
		else Control.SIZE_SHRINK_BEGIN)
	panel.custom_minimum_size = Vector2(_panel_width(), 0.0)
	panel.add_theme_stylebox_override("panel", WQStyles.card_elevated())
	top.add_child(panel)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "ComprehensionColumn"
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	panel.add_child(column)

	var title: Label = UIKit.display_label("COMPREHENSION QUESTIONS",
		30, WQColors.GREEN_DEEP)
	title.name = "ComprehensionTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(32, 24, 26))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	column.add_child(_sentence_card("They went to the church.",
		"ComprehensionSentence", 34))

	var question: Dictionary = _current_comprehension()
	if question.is_empty():
		return wrapper
	var q: Label = UIKit.display_label(str(question["question"]), 30, WQColors.INK)
	q.name = "ComprehensionQuestion"
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	q.add_theme_font_size_override("font_size", _fs(32, 24, 26))
	q.add_theme_constant_override("outline_size", 0)
	column.add_child(q)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ComprehensionChoices"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))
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
			maxf(UIKit.px(_lv(190.0, 156.0, 146.0)), 88.0),
			maxf(UIKit.px(_lv(96.0, 80.0, 76.0)), 44.0))
		button.add_theme_font_override("font", UIKit.font_display_face())
		button.add_theme_font_size_override("font_size", _fs(30, 22, 24))
		for state: String in ["font_color", "font_hover_color", "font_pressed_color",
				"font_focus_color", "font_disabled_color"]:
			button.add_theme_color_override(state, WQColors.INK)
		_style_comprehension_button(button, "normal")
		button.pressed.connect(_on_comprehension_pressed.bind(text, button))
		row.add_child(button)

	var feedback: Label = UIKit.body_medium_label("", 20, true, true)
	feedback.name = "ComprehensionFeedback"
	feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(44.0), 44.0))
	feedback.add_theme_font_size_override("font_size", _fs(24, 20, 20))
	feedback.add_theme_constant_override("outline_size", 0)
	column.add_child(feedback)

	var next: Button = _pill_button(
		"FINISH" if comp_index >= COMPREHENSION_TOTAL - 1 else "NEXT QUESTION",
		true, Vector2(230.0, 96.0))
	next.name = "ComprehensionNextButton"
	next.add_theme_font_size_override("font_size", _fs(30, 22, 24))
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
	_update_stats_labels()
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
	panel.size_flags_horizontal = (Control.SIZE_EXPAND_FILL if _panel_width() <= 0.0
		else Control.SIZE_SHRINK_BEGIN)
	panel.custom_minimum_size = Vector2(_panel_width(), 0.0)
	panel.add_theme_stylebox_override("panel", WQStyles.card_elevated())

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "CompletionColumn"
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	panel.add_child(column)

	var rating: int = 3 if score >= 18 else 2 if score >= 14 else 1 if score >= 8 else 0
	if comprehension_score == COMPREHENSION_TOTAL and rating < 3:
		rating += 1
	var star_row: HBoxContainer = UIKit.star_row(rating, 3, 44)
	star_row.name = "CompletionStarsRow"
	column.add_child(star_row)

	var heading: Label = UIKit.display_label(COMPLETION_TITLE, 32, WQColors.GREEN_DEEP)
	heading.name = "CompletionTitle"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_theme_font_size_override("font_size", _fs(36, 26, 28))
	heading.add_theme_constant_override("outline_size", 0)
	column.add_child(heading)

	var message: Label = UIKit.body_medium_label(COMPLETION_MESSAGE, 22, true, true)
	message.name = "CompletionMessage"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.add_theme_font_size_override("font_size", _fs(26, 20, 22))
	message.add_theme_color_override("font_color", WQColors.GREEN_DEEP)
	message.add_theme_constant_override("outline_size", 0)
	column.add_child(message)

	var performance: Dictionary = _word_performance()
	var stats: Array = [
		["CompletionScore", "Final score: %d / %d" % [score, TOTAL_ITEMS]],
		["CompletionQuestions", "Sentence items: %d / %d" % [TOTAL_ITEMS, TOTAL_ITEMS]],
		["CompletionPart1", "Part 1 score: %d / %d" % [part1_score, PART_SIZE]],
		["CompletionPart2", "Part 2 score: %d / %d" % [part2_score, PART_SIZE]],
		["CompletionStars", "Stars earned: %d / %d" % [stars_earned, TOTAL_ITEMS]],
		["CompletionComprehension", "Comprehension: %d / %d" % [
			comprehension_score, COMPREHENSION_TOTAL]],
		["CompletionPractice", "Still needs practice: %s" % _format_word_list(
			_words_needing_practice())],
		["CompletionMasteredRetries", "Tried again and got it right: %s" % _format_word_list(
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
		var label: Label = _body(str(entry[1]), 20, WQColors.INK, str(entry[0]), true)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", _fs(22, 20, 20))
		stats_grid.add_child(label)

	# The word recap needs the full width: half a column wraps it and breaks the
	# alignment of the results grid.
	var target_recap: Label = _body("Target words: %s" % _format_word_list(TARGET_WORDS),
		22, WQColors.INK, "CompletionTargetWords", true)
	target_recap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	target_recap.add_theme_font_size_override("font_size", _fs(22, 20, 20))
	column.add_child(target_recap)

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.name = "CompletionButtons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))
	column.add_child(buttons)

	var replay: Button = _pill_button("REPLAY ACTIVITY", true, Vector2(240.0, 96.0))
	replay.name = "ReplayActivityButton"
	replay.add_theme_font_size_override("font_size", _fs(28, 20, 22))
	replay.pressed.connect(_on_replay_activity_pressed)
	buttons.add_child(replay)

	var back: Button = _pill_button("BACK TO CHURCH", false, Vector2(240.0, 96.0))
	back.name = "BackToChurchButton"
	back.add_theme_font_size_override("font_size", _fs(28, 20, 22))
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
	# A word that was missed but later answered correctly is "mastered after a
	# retry", not still needing practice. Only unresolved words belong here, so
	# the two completion lists can never name the same word.
	var out: Array[String] = []
	for word: String in VOCAB_WORDS:
		var seen: bool = false
		var unresolved: bool = false
		for rec: Dictionary in item_results:
			if _normalise(str(rec.get("requested_word", ""))) != _normalise(word):
				continue
			seen = true
			if not bool(rec.get("final_correct", false)):
				unresolved = true
		if seen and unresolved:
			out.append(word)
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
	button.add_theme_font_size_override("font_size", _fs(26, 20, 22))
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
	var church_scene: Control = find_child("ChurchScene", true, false) as Control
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
		"church_scene_width": church_scene.size.x if church_scene else 0.0,
		"church_scene_height": church_scene.size.y if church_scene else 0.0,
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
	for section: String in ["HeaderSign", "PlayMiddle", "SentenceBoard", "SentenceWords",
			"ControlsRow", "ProgressPanel", "FeedbackRow", "RequestPanel", "ChurchScene"]:
		var node: Control = find_child(section, true, false) as Control
		layout_metrics["section_" + section] = node.size.y if node else 0.0
	print("[ChurchKindnessWords][layout] %s" % JSON.stringify(layout_metrics))


# -----------------------------------------------------------------------------
# Production 3D Church presentation
# -----------------------------------------------------------------------------

## Builds the real production VillageWorld in hub mode once, with the real
## ParishChurch and the selected learner, and a camera that frames them.
## Returns the same SubViewportContainer every call: the intro, the play panel
## and the comprehension panel share one 3D world instead of duplicating it.
func _ensure_church_scene() -> SubViewportContainer:
	if _church_scene != null and is_instance_valid(_church_scene):
		return _church_scene

	var container: SubViewportContainer = SubViewportContainer.new()
	container.name = "ChurchScene"
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Revealed once the village build and its deferred batch settle, so the
	# half-built or unbatched village is never drawn full screen.
	container.visible = false

	var viewport: SubViewport = SubViewport.new()
	viewport.name = "ChurchViewport"
	viewport.own_world_3d = true
	viewport.handle_input_locally = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if OS.has_feature("mobile"):
		viewport.scaling_3d_scale = 0.85
	container.add_child(viewport)
	_church_viewport = viewport

	if OS.has_feature("mobile"):
		# The full-screen 3D is fill-bound on Android. The only moving content
		# is the idle avatar, so render it at a low steady rate instead of every
		# frame; desktop keeps the smooth idle.
		_church_idle_timer = Timer.new()
		_church_idle_timer.name = "ChurchIdleTimer"
		_church_idle_timer.wait_time = 0.2
		_church_idle_timer.timeout.connect(_on_church_idle_tick)
		viewport.add_child(_church_idle_timer)
		_church_idle_timer.start()

	var packed: PackedScene = load(VILLAGE_SCENE) as PackedScene
	if packed == null:
		push_error("ChurchKindnessWords: %s could not be loaded." % VILLAGE_SCENE)
		_church_scene = container
		container.visible = true
		return container
	var village: Node3D = packed.instantiate() as Node3D
	# Hub mode builds scenery only; the default gameplay player is freed before
	# tree entry exactly like the other hub backdrops (CharacterSelect, Road3D).
	var default_player: Node = village.get_node_or_null("Player")
	if default_player != null:
		default_player.free()
	village.hub_mode = true
	viewport.add_child(village)
	_church_world = village
	var rig: Node = village.get_node_or_null("CameraRig")
	if rig != null:
		rig.process_mode = Node.PROCESS_MODE_DISABLED
		var rig_cam: Camera3D = rig.find_child("Camera3D", true, false) as Camera3D
		if rig_cam != null:
			rig_cam.current = false

	_church_camera = Camera3D.new()
	_church_camera.name = "ChurchCamera"
	_church_camera.fov = 52.0
	_church_camera.near = 0.1
	_church_camera.far = 300.0
	_church_camera.current = true
	viewport.add_child(_church_camera)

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
	_church_avatar = avatar
	_apply_church_composition()
	if avatar.has_method("play_idle"):
		avatar.play_idle()

	_church_scene = container
	_reveal_church_when_ready()
	return container


## Frames the real Church and the selected learner in the open right-hand strip.
## Recomputed on every rebuild so a resize or orientation change re-fits it.
func _apply_church_composition() -> void:
	if _church_camera == null or not is_instance_valid(_church_camera) \
			or _church_avatar == null or not is_instance_valid(_church_avatar):
		return
	var portrait: bool = _portrait()
	var cam_offset: Vector3 = CHURCH_CAMERA_OFFSET_PORTRAIT if portrait else CHURCH_CAMERA_OFFSET
	var pitch: float = CHURCH_CAMERA_PITCH_PORTRAIT if portrait else CHURCH_CAMERA_PITCH_DEGREES
	var yaw: float = CHURCH_CAMERA_YAW_PORTRAIT if portrait else CHURCH_CAMERA_YAW_DEGREES
	var avatar_offset: Vector3 = CHURCH_AVATAR_OFFSET_PORTRAIT if portrait else CHURCH_AVATAR_OFFSET
	_church_camera.position = VillageWorld.SITE_CHURCH + cam_offset
	_church_camera.rotation_degrees = Vector3(pitch, yaw, 0.0)
	_church_avatar.position = VillageWorld.SITE_CHURCH + avatar_offset
	var to_camera: Vector3 = _church_camera.position - _church_avatar.position
	_church_avatar.rotation.y = atan2(to_camera.x, to_camera.z)


func _on_church_idle_tick() -> void:
	if _church_viewport == null or not is_instance_valid(_church_viewport):
		return
	if _church_scene == null or not _church_scene.is_visible_in_tree():
		_church_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	_church_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## The hub village builds in slices in windowed play and its static batch is
## deferred. Wait for both before showing the background, with a bounded budget
## so a broken build can never leave the activity permanently blank.
func _reveal_church_when_ready() -> void:
	var budget: int = 900
	while is_instance_valid(_church_world) and budget > 0:
		budget -= 1
		var ready: bool = true
		if _church_world.has_method("get_loading_progress"):
			ready = float(_church_world.call("get_loading_progress")) >= 0.999
		if ready and _church_world.has_method("is_pending_batch_active") \
				and bool(_church_world.call("is_pending_batch_active")):
			ready = false
		if ready:
			break
		await get_tree().process_frame
	if _church_scene == null or not is_instance_valid(_church_scene):
		return
	church_ready = true
	_church_scene.visible = true


# -----------------------------------------------------------------------------
# Checkpoint marker
# -----------------------------------------------------------------------------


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


class_name ChurchWordMatch
extends Control
## CHURCH / Activity 2 - EXPLORE: Church Word Match.
##
## Part 1: Listen and Choose (10 items, isolated words, manual LISTEN).
## Part 2: Sentence Practice (5 items): the sentence is spoken first, then the
## "Find the word ..." instruction, and only then are the choices enabled.
## Retry/scoring are unchanged: unlimited retries until correct, the wrong
## sign stays disabled, +1 score and +1 star per eventually-correct item.
## Progress records to GameState.record_word_trail_step("church", "step2", ...).

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WQType = preload("res://resources/ui/theme/WordQuestTypography.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const Session1Audio = preload("res://scripts/ui/session1_audio.gd")

const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"
const CHURCH_TEX: Texture2D = preload("res://assets/art/locations/church.svg")
const NO_VOICE: String = "No voice available - read the words yourself."
const CHOICE_COLORS: Array[Color] = [
	Color(1.0, 0.90, 0.72),
	Color(0.82, 0.93, 1.0),
	Color(0.90, 0.84, 1.0),
]

const TARGET_WORDS: Array[String] = ["they", "went", "to", "the", "we"]
const TITLE_TEXT: String = "Church Word Match"
const DESTINATION_TEXT: String = "CHURCH"

# Part 1 - exact client sequence.
const PART1: Array[Dictionary] = [
	{"part": 1, "kind": "listen_choice", "spoken": "they", "choices": ["went", "they", "we"], "answer": "they"},
	{"part": 1, "kind": "listen_choice", "spoken": "went", "choices": ["to", "went", "the"], "answer": "went"},
	{"part": 1, "kind": "listen_choice", "spoken": "to", "choices": ["they", "the", "to"], "answer": "to"},
	{"part": 1, "kind": "listen_choice", "spoken": "the", "choices": ["we", "went", "the"], "answer": "the"},
	{"part": 1, "kind": "listen_choice", "spoken": "we", "choices": ["they", "to", "we"], "answer": "we"},
	{"part": 1, "kind": "listen_choice", "spoken": "they", "choices": ["the", "they", "went"], "answer": "they"},
	{"part": 1, "kind": "listen_choice", "spoken": "to", "choices": ["to", "we", "the"], "answer": "to"},
	{"part": 1, "kind": "listen_choice", "spoken": "went", "choices": ["they", "went", "we"], "answer": "went"},
	{"part": 1, "kind": "listen_choice", "spoken": "we", "choices": ["went", "the", "we"], "answer": "we"},
	{"part": 1, "kind": "listen_choice", "spoken": "the", "choices": ["to", "the", "they"], "answer": "the"},
]

# Part 2 - exact client sequence; Item 5 uses corrected sentence "We went to the church."
const PART2: Array[Dictionary] = [
	{"part": 2, "kind": "find_sentence", "sentence": "They went to the church.", "target": "they", "choices": ["went", "they", "church"], "answer": "they"},
	{"part": 2, "kind": "find_sentence", "sentence": "They went to the church.", "target": "went", "choices": ["to", "went", "the"], "answer": "went"},
	{"part": 2, "kind": "find_sentence", "sentence": "They went to the church.", "target": "to", "choices": ["they", "church", "to"], "answer": "to"},
	{"part": 2, "kind": "find_sentence", "sentence": "They went to the church.", "target": "the", "choices": ["went", "the", "they"], "answer": "the"},
	{"part": 2, "kind": "find_sentence", "sentence": "We went to the church.", "target": "we", "choices": ["the", "we", "went"], "answer": "we"},
]

static var suppress_navigation: bool = false
## Test hook: resolve each spoken line on the next tick instead of waiting for
## real clip length (headless runs must never wait in real time).
static var fast_audio: bool = false

var item_index: int = 0  # 0-14 across both parts
var answered: bool = false
var completed: bool = false
var completion_recorded: bool = false
var score: int = 0
var stars_earned: int = 0
var part1_score: int = 0
var part2_score: int = 0
var home_press_count: int = 0
var next_press_count: int = 0
var listen_press_count: int = 0
var replay_press_count: int = 0
var last_audio_request: String = ""
var last_audio_ok: bool = false
## Ordered record of every spoken line actually started (test hook).
## Part 2 entry logs [sentence, "Find the word <target>."] in that order.
var audio_log: Array[String] = []
## True while a prompt sequence is speaking; choices and LISTEN/REPLAY are
## locked then. Never alters attempts or scoring.
var audio_busy: bool = false
## True once a spoken line could not sound (no recording, no female TTS).
var voice_unavailable: bool = false

# Per-item authoritative log.
var item_results: Array[Dictionary] = []
# missed words for review (words that needed retry or had wrong attempts) - final incorrect not possible as we require correct to advance; track words needing practice by attempts.
var _status_label: Label = null
var _score_label: Label = null
var _star_label: Label = null
var _question_label: Label = null
var _feedback_label: Label = null
var _next_button: Button = null
var _listen_button: Button = null
var _replay_button: Button = null
var _choice_buttons: Array[Button] = []
var _character_container: SubViewportContainer = null
var _character_viewport: SubViewport = null
var _character_avatar: Player3D = null

## Speech queue (one utterance at a time; see _tick_speech).
var _speech_queue: Array = []
var _speech_waiting: bool = false
var _speech_recorded: bool = false
var _speech_elapsed: float = 0.0
var _speech_grace: float = 0.0
var _speech_cap: float = 0.0
var _speech_saw_playing: bool = false
var _speech_gap_frames: int = 0
var _speech_generation: int = 0

const WOOD_DARK: Color = Color(0.43, 0.28, 0.13)
const CREAM: Color = Color(0.99, 0.97, 0.92)
const GREEN: Color = Color(0.30, 0.66, 0.30)
func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	_init_item_results()
	_rebuild()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func _exit_tree() -> void:
	_cancel_audio()


## Android can pause or back out with the activity still in the tree.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_cancel_audio()
		_refresh_controls()


func _process(delta: float) -> void:
	_tick_speech(delta)


func _on_viewport_resized() -> void:
	# A resize must not kill narration mid-word or restart it.
	_rebuild(true)


func _layout_size() -> Vector2:
	var view: Vector2 = get_viewport().get_visible_rect().size
	if view.length_squared() <= 1.0:
		view = UIKit.DESIGN_SIZE
	return view


func _portrait() -> bool:
	var view: Vector2 = _layout_size()
	return view.y > view.x


func _fs(desktop: int, _mobile: int) -> int:
	# UIKit.sfont scales with the window and never drops below 20px.
	return UIKit.sfont(desktop)


func _init_item_results() -> void:
	item_results.clear()
	for i: int in range(PART1.size() + PART2.size()):
		item_results.append({
			"attempts": 0,
			"wrong_attempts": 0,
			"correct": false,
			"first_try_correct": false,
			"wrong_choices": [],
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
	return 2 if item_index >= PART1.size() else 1


func _current_part_title() -> String:
	return "Part 2 — Sentence Practice" if _current_part() == 2 else "Part 1 — Listen and Choose"


func _total_items() -> int:
	return PART1.size() + PART2.size()


func _part_item_index() -> int:
	if _current_part() == 2:
		return item_index - PART1.size()
	return item_index


func _part_total() -> int:
	return PART2.size() if _current_part() == 2 else PART1.size()


func _question_counter_text() -> String:
	if completed:
		return "%d / %d" % [_total_items(), _total_items()]
	return "%d / %d" % [item_index + 1, _total_items()]


func _score_text() -> String:
	return "Score: %d / %d" % [score, _total_items()]


func _star_text() -> String:
	return "Stars: %d / %d" % [stars_earned, _total_items()]


func _target_for_item(item: Dictionary) -> String:
	if str(item.get("kind", "")) == "find_sentence":
		return str(item.get("target", ""))
	return str(item.get("spoken", item.get("answer", "")))


func _clear(preserve_audio: bool = false) -> void:
	if not preserve_audio:
		_cancel_audio()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_status_label = null
	_score_label = null
	_star_label = null
	_question_label = null
	_feedback_label = null
	_next_button = null
	_listen_button = null
	_replay_button = null
	_choice_buttons.clear()
	_character_container = null
	_character_viewport = null
	_character_avatar = null


func _rebuild(preserve_audio: bool = false) -> void:
	if not is_inside_tree():
		return
	_clear(preserve_audio)
	var size: Vector2 = _layout_size()
	UIKit.begin(size)

	var backdrop: Control = _build_backdrop()
	backdrop.name = "ChurchMatchBackdrop"
	add_child(backdrop)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "PageScroll"
	UIKit.full_rect(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Landscape must fit without scrolling; portrait (unsupported orientation)
	# keeps the scroll safety net.
	scroll.vertical_scroll_mode = (ScrollContainer.SCROLL_MODE_AUTO if _portrait()
		else ScrollContainer.SCROLL_MODE_DISABLED)
	add_child(scroll)

	var page: MarginContainer = MarginContainer.new()
	page.name = "Page"
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var side: float = clampf(UIKit.safe_inset(size.x, true), 12.0, 64.0)
	var top: float = clampf(UIKit.safe_inset(size.y, false), 8.0, 36.0)
	page.add_theme_constant_override("margin_left", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_right", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_top", int(round(UIKit.px(top))))
	page.add_theme_constant_override("margin_bottom", int(round(UIKit.px(8.0))))
	scroll.add_child(page)

	var root_col: VBoxContainer = VBoxContainer.new()
	root_col.name = "RootColumn"
	root_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_col.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	page.add_child(root_col)

	root_col.add_child(_build_header())

	if completed:
		root_col.add_child(_build_completion_panel())
	else:
		root_col.add_child(_build_main_panel())

func _build_backdrop() -> Control:
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var sky: ColorRect = ColorRect.new()
	sky.color = Color(0.72, 0.89, 1.0)
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sky)

	var sun: ColorRect = ColorRect.new()
	sun.color = Color(1.0, 0.96, 0.72, 0.9)
	sun.set_anchors_preset(Control.PRESET_TOP_LEFT)
	sun.position = Vector2(30, 24)
	sun.size = Vector2(84, 84)
	sun.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sun)

	var grass: ColorRect = ColorRect.new()
	grass.color = Color(0.56, 0.80, 0.42)
	grass.set_anchors_preset(Control.PRESET_FULL_RECT)
	grass.anchor_top = 0.46
	grass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(grass)

	var grass2: ColorRect = ColorRect.new()
	grass2.color = Color(0.50, 0.74, 0.38, 0.45)
	grass2.set_anchors_preset(Control.PRESET_FULL_RECT)
	grass2.anchor_top = 0.66
	grass2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(grass2)

	# Simple flowers/trees
	for spec: Dictionary in [
		{"pos": Vector2(40, 430), "size": Vector2(18, 34), "color": Color(0.95, 0.55, 0.70)},
		{"pos": Vector2(72, 450), "size": Vector2(14, 28), "color": Color(1.0, 0.86, 0.42)},
		{"pos": Vector2(1180, 440), "size": Vector2(18, 34), "color": Color(0.95, 0.60, 0.75)},
		{"pos": Vector2(1215, 455), "size": Vector2(14, 28), "color": Color(0.82, 0.72, 1.0)},
		{"pos": Vector2(18, 360), "size": Vector2(28, 90), "color": Color(0.28, 0.52, 0.26)},
		{"pos": Vector2(1230, 355), "size": Vector2(28, 90), "color": Color(0.26, 0.50, 0.25)},
	]:
		var d: ColorRect = ColorRect.new()
		d.color = spec["color"]
		d.set_anchors_preset(Control.PRESET_TOP_LEFT)
		d.position = UIKit.svec(spec["pos"])
		d.size = UIKit.svec(spec["size"])
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(d)

	var wash: ColorRect = ColorRect.new()
	wash.color = Color(1.0, 0.99, 0.95, 0.06)
	wash.set_anchors_preset(Control.PRESET_FULL_RECT)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(wash)
	return root


func _build_header() -> Control:
	var header: HBoxContainer = HBoxContainer.new()
	header.name = "HeaderRow"
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_theme_constant_override("separation", int(round(maxi(16, int(round(UIKit.px(16.0)))))))

	var back: Button = _pill_button("BACK", false, Vector2(132.0, 88.0))
	back.name = "BackButton"
	back.pressed.connect(_on_back_pressed)
	header.add_child(back)

	var title_wrap: VBoxContainer = VBoxContainer.new()
	title_wrap.name = "TitleWrap"
	title_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	title_wrap.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	header.add_child(title_wrap)

	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	title_wrap.add_child(title_row)

	var dest: Label = UIKit.display_label(DESTINATION_TEXT, 20, Color(0.93, 0.82, 0.52))
	dest.name = "DestinationLabel"
	dest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dest.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dest.add_theme_font_size_override("font_size", _fs(20, 20))
	dest.add_theme_constant_override("outline_size", 2)
	dest.add_theme_color_override("font_outline_color", WOOD_DARK)
	title_row.add_child(dest)

	var title: Label = UIKit.display_label(TITLE_TEXT, 48, CREAM)
	title.name = "TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(48, 48))
	title.add_theme_constant_override("outline_size", 4)
	title.add_theme_color_override("font_outline_color", WOOD_DARK)
	title_row.add_child(title)

	var part: Label = UIKit.display_label(_current_part_title(), 20, Color(0.20, 0.38, 0.18))
	part.name = "PartLabel"
	part.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	part.add_theme_font_size_override("font_size", _fs(20, 20))
	part.add_theme_constant_override("outline_size", 0)
	title_wrap.add_child(part)

	var stats: VBoxContainer = VBoxContainer.new()
	stats.name = "StatsColumn"
	stats.custom_minimum_size = Vector2(UIKit.px(210.0), 0)
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	header.add_child(stats)

	_question_label = UIKit.display_label(_question_counter_text(), 24, WOOD_DARK)
	_question_label.name = "QuestionCounter"
	_question_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_question_label.add_theme_font_size_override("font_size", _fs(24, 24))
	_question_label.add_theme_constant_override("outline_size", 0)
	stats.add_child(_question_label)

	_score_label = UIKit.display_label(_score_text(), 20, Color(0.24, 0.46, 0.22))
	_score_label.name = "ScoreLabel"
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_score_label.add_theme_font_size_override("font_size", _fs(20, 20))
	_score_label.add_theme_constant_override("outline_size", 0)
	stats.add_child(_score_label)

	_star_label = UIKit.display_label(_star_text(), 20, Color(0.66, 0.50, 0.08))
	_star_label.name = "StarLabel"
	_star_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_star_label.add_theme_font_size_override("font_size", _fs(20, 20))
	_star_label.add_theme_constant_override("outline_size", 0)
	stats.add_child(_star_label)

	return header

func _build_main_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "MainPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", WQStyles.card_elevated())

	var col: VBoxContainer = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	panel.add_child(col)

	var item: Dictionary = _current_item()
	if item.is_empty():
		return panel

	if _current_part() == 2:
		# Distinct Part 2 top: picture context beside the sentence panel.
		var top_row: HBoxContainer = HBoxContainer.new()
		top_row.name = "Part2TopRow"
		top_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_row.add_theme_constant_override("separation",
			int(round(maxi(16, int(round(UIKit.px(16.0)))))))
		var strip: Control = _build_scene_strip(item, true)
		strip.custom_minimum_size = Vector2(
			UIKit.px(300.0 if _layout_size().y > 560.0 else 220.0),
			UIKit.px(_top_height()))
		top_row.add_child(strip)
		var board: Control = _build_sentence_board(item)
		board.size_flags_vertical = Control.SIZE_EXPAND_FILL
		top_row.add_child(board)
		col.add_child(top_row)
	else:
		col.add_child(_build_scene_strip(item, false))
		col.add_child(_build_prompt_label())

	col.add_child(_build_controls_row())
	col.add_child(_build_choices_row(item))

	var bottom_row: HBoxContainer = HBoxContainer.new()
	bottom_row.name = "BottomRow"
	bottom_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_row.add_theme_constant_override("separation",
		int(round(maxi(16, int(round(UIKit.px(16.0)))))))
	col.add_child(bottom_row)

	_feedback_label = UIKit.body_medium_label("", 24, true, true)
	_feedback_label.name = "FeedbackLabel"
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_feedback_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.custom_minimum_size = Vector2(0, UIKit.px(48.0))
	_feedback_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_feedback_label.add_theme_font_size_override("font_size", _fs(24, 24))
	_feedback_label.add_theme_constant_override("outline_size", 0)
	bottom_row.add_child(_feedback_label)
	_apply_feedback_state()

	_next_button = _pill_button("NEXT", true, Vector2(200.0, 96.0))
	_next_button.name = "NextButton"
	_next_button.visible = true
	_next_button.disabled = not answered or completed
	_next_button.pressed.connect(_on_next_pressed)
	bottom_row.add_child(_next_button)

	return panel


## Compact context heights by logical canvas height: the church context stays
## recognizable at small sizes without pushing the task off screen.
func _strip_height() -> float:
	var h: float = _layout_size().y
	if _portrait():
		return 96.0
	if h <= 560.0:
		return 64.0
	if h <= 680.0:
		return 76.0
	return 88.0


func _top_height() -> float:
	var h: float = _layout_size().y
	if _portrait():
		return 150.0
	if h <= 560.0:
		return 112.0
	if h <= 680.0:
		return 140.0
	return 168.0


func _build_prompt_label() -> Label:
	# The one Part 1 instruction. Reserved height keeps choices from shifting
	# if it wraps to two lines at narrow widths.
	var label: Label = UIKit.body_medium_label(
		"Listen carefully and choose the word you hear.", 28, true, true)
	label.name = "PromptLabel"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(0, UIKit.px(40.0))
	label.add_theme_font_size_override("font_size", _fs(28, 28))
	label.add_theme_color_override("font_color", Color(0.22, 0.38, 0.22))
	label.add_theme_constant_override("outline_size", 0)
	return label


## Compact church context: the selected character and the church picture only.
## No text lives here in either part, so it can never compete with the task.
func _build_scene_strip(item: Dictionary, prominent: bool) -> Control:
	var strip: PanelContainer = PanelContainer.new()
	strip.name = "SceneStrip"
	var strip_h: float = _top_height() if prominent else _strip_height()
	strip.custom_minimum_size = Vector2(0, UIKit.px(strip_h))
	strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strip.size_flags_vertical = Control.SIZE_EXPAND_FILL if prominent else Control.SIZE_FILL
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.88, 0.95, 1.0, 0.85)
	sb.border_color = Color(0.70, 0.82, 0.66)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	strip.add_theme_stylebox_override("panel", sb)

	var row: HBoxContainer = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	strip.add_child(row)

	if prominent:
		var church: TextureRect = TextureRect.new()
		church.name = "ChurchArt"
		church.texture = CHURCH_TEX
		church.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		church.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		church.custom_minimum_size = Vector2(UIKit.px(150.0), UIKit.px(strip_h - 16.0))
		church.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		church.size_flags_vertical = Control.SIZE_EXPAND_FILL
		church.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(church)

	_character_container = _create_character_display()
	row.add_child(_character_container)

	if not prominent:
		var spacer: Control = Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(spacer)
		var church_small: TextureRect = TextureRect.new()
		church_small.name = "ChurchArt"
		church_small.texture = CHURCH_TEX
		church_small.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		church_small.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		church_small.custom_minimum_size = Vector2(UIKit.px(150.0), UIKit.px(72.0))
		church_small.size_flags_horizontal = Control.SIZE_SHRINK_END
		church_small.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(church_small)
	return strip


func _build_sentence_board(item: Dictionary) -> Control:
	var board: PanelContainer = PanelContainer.new()
	board.name = "SentenceBoard"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.88, 0.94, 1.0)
	sb.border_color = Color(0.52, 0.68, 0.86)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = UIKit.px(16.0)
	sb.content_margin_right = UIKit.px(16.0)
	sb.content_margin_top = UIKit.px(12.0)
	sb.content_margin_bottom = UIKit.px(12.0)
	board.add_theme_stylebox_override("panel", sb)
	var col: VBoxContainer = VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	board.add_child(col)
	var sentence: Label = UIKit.display_label(str(item.get("sentence", "")), 40, Color(0.16, 0.32, 0.20))
	sentence.name = "SentenceText"
	sentence.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sentence.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sentence.add_theme_font_size_override("font_size", _fs(40, 40))
	sentence.add_theme_constant_override("outline_size", 0)
	col.add_child(sentence)
	# Displayed target instruction (spoken after the sentence). No word in the
	# sentence itself is highlighted before answering.
	var instruction: Label = UIKit.body_medium_label(
		"Find the word \"%s\"." % str(item.get("target", "")), 28, true, true)
	instruction.name = "FindLabel"
	instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	instruction.add_theme_font_size_override("font_size", _fs(28, 28))
	instruction.add_theme_color_override("font_color", WOOD_DARK)
	instruction.add_theme_constant_override("outline_size", 0)
	col.add_child(instruction)
	return board

func _build_controls_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ControlsRow"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation",
		int(round(maxi(16, int(round(UIKit.px(16.0)))))))

	_listen_button = _pill_button("LISTEN", true, Vector2(210.0, 96.0))
	_listen_button.name = "ListenButton"
	_listen_button.icon = ArtLibrary.UI_ACTIVITY_SOUND
	_listen_button.add_theme_constant_override("icon_max_width", int(round(UIKit.px(28.0))))
	_listen_button.add_theme_constant_override("h_separation", int(round(UIKit.px(8.0))))
	_listen_button.disabled = completed or audio_busy
	_listen_button.pressed.connect(_on_listen_pressed)
	row.add_child(_listen_button)

	_replay_button = _pill_button("REPLAY", false, Vector2(180.0, 88.0))
	_replay_button.name = "ReplayButton"
	_replay_button.icon = ArtLibrary.UI_ACTIVITY_SOUND
	_replay_button.add_theme_constant_override("icon_max_width", int(round(UIKit.px(28.0))))
	_replay_button.add_theme_constant_override("h_separation", int(round(UIKit.px(8.0))))
	_replay_button.disabled = completed or audio_busy
	_replay_button.pressed.connect(_on_replay_pressed)
	row.add_child(_replay_button)

	# Dynamic audio status only (never a second instruction): empty until the
	# learner listens, then short state lines, or the honest no-voice notice.
	_status_label = UIKit.body_medium_label("", 20, true, true)
	_status_label.name = "AudioStatus"
	_status_label.custom_minimum_size = Vector2(UIKit.px(200.0), 0)
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", _fs(20, 20))
	_status_label.add_theme_color_override("font_color", Color(0.30, 0.38, 0.28))
	_status_label.add_theme_constant_override("outline_size", 0)
	row.add_child(_status_label)
	if voice_unavailable:
		_status_label.text = NO_VOICE
	return row


func _build_choices_row(item: Dictionary) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ChoicesRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation",
		int(round(maxi(16, int(round(UIKit.px(16.0)))))))
	_choice_buttons.clear()
	var choices: Array = item.get("choices", []) as Array
	for i: int in choices.size():
		var word: String = str(choices[i])
		var btn: Button = _create_choice_card(word, CHOICE_COLORS[i % CHOICE_COLORS.size()])
		btn.name = "Choice_%s" % word.to_lower()
		row.add_child(btn)
		_choice_buttons.append(btn)
	_repaint_choices()
	return row


func _create_choice_card(word: String, fill: Color) -> Button:
	var btn: Button = Button.new()
	btn.text = word
	btn.set_meta("base_fill", fill)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.custom_minimum_size = Vector2(
		maxf(UIKit.px(220.0), UIKit.px(88.0)),
		maxf(UIKit.px(104.0), UIKit.px(88.0)))
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_override("font", UIKit.font_display_face())
	btn.add_theme_font_size_override("font_size", _fs(36, 36))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		btn.add_theme_color_override(state, WOOD_DARK)
	_style_choice(btn, fill, "normal")
	btn.pressed.connect(_on_choice_pressed.bind(word, btn, fill))
	return btn


func _style_choice(btn: Button, fill: Color, state: String) -> void:
	if btn == null or not is_instance_valid(btn):
		return
	var bg: Color = fill
	var border: Color = Color(0.56, 0.44, 0.28)
	if state == "correct":
		bg = Color(0.70, 0.90, 0.66)
		border = Color(0.24, 0.58, 0.24)
	elif state == "wrong":
		bg = Color(1.0, 0.76, 0.78)
		border = Color(0.78, 0.30, 0.34)
	elif state == "disabled":
		bg = fill.lerp(Color(0.82, 0.82, 0.82), 0.35)
		border = Color(0.60, 0.56, 0.52)
	elif state == "hover":
		bg = fill.lightened(0.04)
	for state_name: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = bg
		box.border_color = border
		box.set_border_width_all(3)
		box.set_corner_radius_all(18)
		box.shadow_color = Color(0.2, 0.16, 0.1, 0.12)
		box.shadow_size = 4
		box.shadow_offset = Vector2(0, 3)
		btn.add_theme_stylebox_override(state_name, box)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

func _on_listen_pressed() -> void:
	if completed or audio_busy:
		return
	listen_press_count += 1
	_play_current_prompt()


func _on_replay_pressed() -> void:
	if completed or audio_busy:
		return
	replay_press_count += 1
	_play_current_prompt()


func _speak_word_female(word: String) -> bool:
	# Female-consistent pattern (Road/Simulate precedent): Zira recording
	# first, else fail-closed female-selected TTS. Never generic TTS.
	WordTrailAudio.stop()
	if Session1Audio.has_simulate_word(word):
		var stream: AudioStream = Session1Audio.simulate_word_stream(word)
		return stream != null and AudioManager.play_voice(stream)
	return WordTrailAudio.speak_female_word(word)


func _speak_sentence_female(sentence: String) -> bool:
	WordTrailAudio.stop()
	if Session1Audio.has_simulate_sentence(sentence):
		return Session1Audio.play_simulate_sentence(sentence)
	return WordTrailAudio.speak_female_sentence(sentence)


func _speak_text(text: String, kind: String) -> bool:
	if kind == "word":
		return _speak_word_female(text)
	return _speak_sentence_female(text)


func _queue_speech(text: String, kind: String = "text", stage: String = "") -> void:
	_speech_queue.append({
		"text": text, "kind": kind, "stage": stage,
		"generation": _speech_generation,
	})


## Stops every speech backend and drops anything still queued.
func _cancel_audio() -> void:
	_speech_queue.clear()
	_speech_waiting = false
	_speech_gap_frames = 0
	_speech_generation += 1
	audio_busy = false
	Session1Audio.stop_voice()
	WordTrailAudio.stop()


## Queues the current prompt and starts it immediately. Part 1 speaks only the
## isolated word; Part 2 speaks the sentence, then the find instruction. One
## utterance at a time, never overlapping. Autoplay (Part 2 entry) goes through
## here too but is triggered only from item-change points, never from _rebuild.
func _play_current_prompt() -> void:
	var item: Dictionary = _current_item()
	if item.is_empty():
		return
	_cancel_audio()
	audio_busy = true
	if _current_part() == 2:
		_queue_speech(str(item.get("sentence", "")), "text", "sentence")
		_queue_speech("Find the word %s." % str(item.get("target", "")), "text", "find")
	else:
		_queue_speech(str(item.get("spoken", item.get("answer", ""))), "word", "word")
	_refresh_controls()
	_tick_speech(0.0)


## Runs the queued utterances one at a time and releases the controls once the
## last one finished (or honestly could not sound at all).
func _tick_speech(delta: float) -> void:
	if _speech_gap_frames > 0:
		_speech_gap_frames -= 1
		return
	if _speech_waiting:
		_speech_elapsed += delta
		var playing: bool = _line_is_playing()
		if playing:
			_speech_saw_playing = true
		if fast_audio \
				or (_speech_saw_playing and not playing and _speech_elapsed >= _speech_grace) \
				or _speech_elapsed >= _speech_cap:
			_speech_waiting = false
			_speech_gap_frames = 3
		return
	if _speech_queue.is_empty():
		if audio_busy:
			audio_busy = false
			_on_audio_finished()
		return
	while not _speech_queue.is_empty():
		var line: Dictionary = _speech_queue.pop_front() as Dictionary
		if int(line.get("generation", -1)) != _speech_generation:
			continue
		_start_speech_line(line)
		break


func _start_speech_line(line: Dictionary) -> void:
	var text: String = str(line.get("text", ""))
	var kind: String = str(line.get("kind", "text"))
	var stage: String = str(line.get("stage", ""))
	audio_log.append(text)
	last_audio_request = text
	_speech_recorded = (Session1Audio.has_simulate_word(text) if kind == "word"
		else Session1Audio.has_simulate_sentence(text))
	last_audio_ok = _speak_text(text, kind)
	_speech_waiting = last_audio_ok
	_speech_elapsed = 0.0
	_speech_saw_playing = false
	_speech_grace = 0.25 if _speech_recorded else 0.6
	var stream: AudioStream = null
	if _speech_recorded:
		stream = (Session1Audio.simulate_word_stream(text) if kind == "word"
			else Session1Audio.simulate_sentence_stream(text))
	_speech_cap = (maxf(1.5, stream.get_length() + 0.6) if stream != null
		else clampf(0.09 * float(text.length()) + 1.5, 1.5, 7.0))
	if not last_audio_ok:
		# Honest fallback: nothing sounded, so say so instead of pretending.
		# A 3-frame gap keeps the sequence (and therefore the choices) moving.
		voice_unavailable = true
		_set_status(NO_VOICE)
		_speech_gap_frames = 3
	elif stage == "sentence":
		_set_status("Listen to the sentence!")
	elif stage == "find":
		_set_status("Listen for the word.")
	else:
		_set_status("Listen carefully!")


func _line_is_playing() -> bool:
	if _speech_recorded:
		return AudioManager.is_voice_playing()
	return WordTrailAudio.is_tts_speaking()


func _on_audio_finished() -> void:
	if voice_unavailable:
		_set_status(NO_VOICE)
	elif _current_part() == 2:
		_set_status("Now choose a word.")
	_refresh_controls()


func _set_status(text: String) -> void:
	if _status_label != null and is_instance_valid(_status_label):
		_status_label.text = text


## Single funnel for derived control states: speech gates choices and the
## speaker buttons, answered gates NEXT. Never touches attempts or scoring.
func _refresh_controls() -> void:
	if _listen_button != null and is_instance_valid(_listen_button):
		_listen_button.disabled = completed or audio_busy
	if _replay_button != null and is_instance_valid(_replay_button):
		_replay_button.disabled = completed or audio_busy
	if _next_button != null and is_instance_valid(_next_button):
		_next_button.disabled = not answered or completed
	var wrong: Array[String] = _current_wrong_choices()
	for button: Button in _choice_buttons:
		if button == null or not is_instance_valid(button):
			continue
		button.disabled = completed or answered or audio_busy \
			or wrong.has(_normalise(button.text))


func _current_record() -> Dictionary:
	if item_index >= 0 and item_index < item_results.size():
		return item_results[item_index]
	return {}


func _current_wrong_choices() -> Array[String]:
	var out: Array[String] = []
	var raw: Variant = _current_record().get("wrong_choices", [])
	if raw is Array:
		for value: Variant in raw as Array:
			out.append(str(value))
	return out


func _record_wrong_choice(choice: String) -> void:
	if item_index < 0 or item_index >= item_results.size():
		return
	var rec: Dictionary = item_results[item_index]
	var wrong: Array[String] = _current_wrong_choices()
	var normalised: String = _normalise(choice)
	if not wrong.has(normalised):
		wrong.append(normalised)
	rec["wrong_choices"] = wrong
	item_results[item_index] = rec


## Rebuild-safe choice paints: a resize after answering must not lose the
## correct/wrong states or re-enable a sign that was already tried. Once the
## item is answered, only the correct sign keeps its feedback colour; every
## other sign (including previously wrong ones) goes neutral-disabled so the
## old incorrect state never outlives the correct answer.
func _repaint_choices() -> void:
	var wrong: Array[String] = _current_wrong_choices()
	var target: String = _normalise(_target_for_item(_current_item()))
	for button: Button in _choice_buttons:
		if button == null or not is_instance_valid(button):
			continue
		var fill: Color = button.get_meta("base_fill") as Color
		var word: String = _normalise(button.text)
		if answered and word == target:
			_style_choice(button, fill, "correct")
		elif answered:
			_style_choice(button, fill, "disabled")
		elif wrong.has(word):
			_style_choice(button, fill, "wrong")
		else:
			_style_choice(button, fill, "normal")
	_refresh_controls()


func _correct_feedback_text(target: String) -> String:
	if _current_part() == 2:
		return "Correct! You found \"%s\". Great job!" % target
	return "Correct! You heard \"%s\". Great job!" % target


func _wrong_feedback_text(target: String) -> String:
	if _current_part() == 2:
		return "Try again! Find the word \"%s\"." % target
	return "Try again! Listen carefully."


## Feedback is re-derived from the item record so a resize rebuild restores it.
func _apply_feedback_state() -> void:
	if _feedback_label == null or not is_instance_valid(_feedback_label):
		return
	var rec: Dictionary = _current_record()
	var target: String = _target_for_item(_current_item())
	if answered and bool(rec.get("correct", false)):
		_feedback_label.text = _correct_feedback_text(target)
		_feedback_label.add_theme_color_override("font_color", Color(0.18, 0.52, 0.22))
	elif int(rec.get("wrong_attempts", 0)) > 0:
		_feedback_label.text = _wrong_feedback_text(target)
		_feedback_label.add_theme_color_override("font_color", Color(0.72, 0.28, 0.28))
	else:
		_feedback_label.text = ""


func _on_choice_pressed(choice: String, chosen: Button, base_fill: Color) -> void:
	# Guards come first, before any attempt is counted: a tap during speech, a
	# tap on an already-tried wrong sign, or a duplicate tap after answering
	# must change nothing.
	if completed or answered or audio_busy:
		return
	if _current_wrong_choices().has(_normalise(choice)):
		return
	var item: Dictionary = _current_item()
	if item.is_empty():
		return
	var target: String = _target_for_item(item)
	var correct: bool = _normalise(choice) == _normalise(target)
	var rec: Dictionary = item_results[item_index] if item_index >= 0 and item_index < item_results.size() else {}
	rec["attempts"] = int(rec.get("attempts", 0)) + 1
	_cancel_audio()

	if correct:
		answered = true
		var was_first_try: bool = int(rec.get("wrong_attempts", 0)) == 0
		rec["correct"] = true
		rec["first_try_correct"] = was_first_try
		if item_index >= 0 and item_index < item_results.size():
			item_results[item_index] = rec
		score += 1
		stars_earned += 1
		if _current_part() == 1:
			part1_score += 1
		else:
			part2_score += 1
		_style_choice(chosen, base_fill, "correct")
		# The correct answer replaces all incorrect sign feedback: previously
		# wrong signs go neutral-disabled instead of staying pink.
		for button: Button in _choice_buttons:
			if button != chosen:
				_style_choice(button, button.get_meta("base_fill") as Color, "disabled")
		_update_stats_labels()
		_set_feedback(_correct_feedback_text(target), true)
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
	else:
		rec["wrong_attempts"] = int(rec.get("wrong_attempts", 0)) + 1
		if item_index >= 0 and item_index < item_results.size():
			item_results[item_index] = rec
		_record_wrong_choice(choice)
		_style_choice(chosen, base_fill, "wrong")
		chosen.mouse_default_cursor_shape = Control.CURSOR_ARROW
		_set_feedback(_wrong_feedback_text(target), false)
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		# allow retry - answered stays false
	_refresh_controls()


func _update_stats_labels() -> void:
	if _question_label != null and is_instance_valid(_question_label):
		_question_label.text = _question_counter_text()
	if _score_label != null and is_instance_valid(_score_label):
		_score_label.text = _score_text()
	if _star_label != null and is_instance_valid(_star_label):
		_star_label.text = _star_text()


func _set_feedback(text: String, success: bool) -> void:
	if _feedback_label == null or not is_instance_valid(_feedback_label):
		return
	_feedback_label.text = text
	_feedback_label.add_theme_color_override("font_color", Color(0.18, 0.52, 0.22) if success else Color(0.72, 0.28, 0.28))


func _on_next_pressed() -> void:
	if not answered or completed or audio_busy:
		return
	next_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_cancel_audio()
	item_index += 1
	answered = false
	if item_index >= _total_items():
		_finish()
		return
	_rebuild()
	# Part 2 speaks on entry: sentence first, then the find instruction.
	# Part 1 stays manual (tap LISTEN). Never triggered from _rebuild itself,
	# so a resize can never restart narration.
	if _current_part() == 2:
		_play_current_prompt()


func _finish() -> void:
	_cancel_audio()
	completed = true
	answered = true
	if not completion_recorded:
		completion_recorded = true
		var missed: Array[String] = _words_needing_practice()
		var gs: Node = get_node_or_null("/root/GameState")
		if gs != null and gs.has_method("record_word_trail_step"):
			gs.call("record_word_trail_step", "church", "step2", score, _total_items(), missed.duplicate())
		Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
	_rebuild()


func _words_needing_practice() -> Array[String]:
	# Words that were not eventually answered correctly in all appearances.
	var out: Array[String] = []
	for w: String in TARGET_WORDS:
		if _word_appeared(w) and not _word_all_correct(w) and not out.has(w):
			out.append(w)
	return out


func _words_mastered_after_retries() -> Array[String]:
	# Words answered correctly in all appearances but with at least one wrong attempt somewhere.
	var out: Array[String] = []
	for w: String in TARGET_WORDS:
		if _word_appeared(w) and _word_all_correct(w) and _word_had_wrong_attempt(w) and not out.has(w):
			out.append(w)
	return out


func _words_mastered_clean() -> Array[String]:
	var out: Array[String] = []
	for w: String in TARGET_WORDS:
		if _word_appeared(w) and _word_all_correct(w) and not _word_had_wrong_attempt(w) and not out.has(w):
			out.append(w)
	return out


func _word_appeared(word: String) -> bool:
	var wn: String = _normalise(word)
	for i: int in _all_items().size():
		var item: Dictionary = _all_items()[i]
		if _normalise(_target_for_item(item)) == wn:
			return true
	return false


func _word_all_correct(word: String) -> bool:
	var wn: String = _normalise(word)
	var found: bool = false
	for i: int in _all_items().size():
		var item: Dictionary = _all_items()[i]
		if _normalise(_target_for_item(item)) != wn:
			continue
		found = true
		var rec: Dictionary = item_results[i] if i < item_results.size() else {}
		if not bool(rec.get("correct", false)):
			return false
	return found


func _word_had_wrong_attempt(word: String) -> bool:
	var wn: String = _normalise(word)
	for i: int in _all_items().size():
		var item: Dictionary = _all_items()[i]
		if _normalise(_target_for_item(item)) != wn:
			continue
		var rec: Dictionary = item_results[i] if i < item_results.size() else {}
		if int(rec.get("wrong_attempts", 0)) > 0:
			return true
	return false

func _build_completion_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CompletionPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", WQStyles.card_elevated())

	var col: VBoxContainer = VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	panel.add_child(col)

	var heading: Label = UIKit.display_label("CHURCH WORD MATCH COMPLETED!", 36, GREEN)
	heading.name = "CompletionTitle"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_theme_font_size_override("font_size", _fs(36, 36))
	heading.add_theme_constant_override("outline_size", 0)
	col.add_child(heading)

	var msg: Label = UIKit.body_medium_label("Amazing! You completed Church Word Match!", 20, true, true)
	msg.name = "CompletionMessage"
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.add_theme_font_size_override("font_size", _fs(20, 20))
	msg.add_theme_color_override("font_color", Color(0.24, 0.48, 0.24))
	msg.add_theme_constant_override("outline_size", 0)
	col.add_child(msg)

	var stats: Array[String] = [
		"Final score: %d / %d" % [score, _total_items()],
		"Questions completed: %d / %d" % [_total_items(), _total_items()],
		"Part 1 score: %d / %d" % [part1_score, PART1.size()],
		"Part 2 score: %d / %d" % [part2_score, PART2.size()],
		"Stars earned: %d / %d" % [stars_earned, _total_items()],
		"Words practiced: %s" % ", ".join(TARGET_WORDS).to_upper(),
		"Words needing more practice: %s" % _format_word_list(_words_needing_practice()),
		"Words mastered after retries: %s" % _format_word_list(_words_mastered_after_retries()),
	]
	for i: int in stats.size():
		var lbl: Label = UIKit.body_medium_label(stats[i], 15, true, true)
		lbl.name = "CompletionStat_%d" % i
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", _fs(20, 20))
		lbl.add_theme_color_override("font_color", WOOD_DARK)
		lbl.add_theme_constant_override("outline_size", 0)
		col.add_child(lbl)

	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	col.add_child(btn_row)

	var replay: Button = _pill_button("REPLAY ACTIVITY", true, Vector2(220.0, 96.0))
	replay.name = "ReplayActivityButton"
	replay.pressed.connect(_on_replay_activity_pressed)
	btn_row.add_child(replay)

	var back: Button = _pill_button("BACK TO CHURCH", false, Vector2(220.0, 96.0))
	back.name = "BackToChurchButton"
	back.pressed.connect(_on_back_pressed)
	btn_row.add_child(back)

	return panel


func _format_word_list(words: Array[String]) -> String:
	if words.is_empty():
		return "None"
	var upper: Array[String] = []
	for w: String in words:
		upper.append(w.to_upper())
	return ", ".join(upper)

func _on_replay_activity_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_cancel_audio()
	item_index = 0
	answered = false
	completed = false
	completion_recorded = false
	score = 0
	stars_earned = 0
	part1_score = 0
	part2_score = 0
	last_audio_request = ""
	last_audio_ok = false
	audio_log.clear()
	voice_unavailable = false
	_init_item_results()
	_rebuild()


func _on_back_pressed() -> void:
	home_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_cancel_audio()
	if suppress_navigation:
		return
	var sr: Node = get_node_or_null("/root/SceneRouter")
	if sr != null and sr.has_method("goto_scene_faded"):
		sr.call("goto_scene_faded", WORD_TRAIL_SCENE)


func _normalise(value: String) -> String:
	return value.strip_edges().to_lower()


func _pill_button(text: String, primary: bool, min_size: Vector2) -> Button:
	var btn: Button = Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.custom_minimum_size = Vector2(
		maxf(UIKit.px(min_size.x), UIKit.px(88.0)),
		maxf(UIKit.px(min_size.y), UIKit.px(88.0)))
	btn.add_theme_font_override("font", UIKit.font_display_face())
	btn.add_theme_font_size_override("font_size", _fs(24, 24))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(state, CREAM if primary else WOOD_DARK)
	btn.add_theme_color_override("font_disabled_color", WOOD_DARK)
	var bg: Color = GREEN if primary else Color(0.97, 0.93, 0.84)
	var border: Color = Color(0.22, 0.50, 0.22) if primary else WOOD_DARK
	for state_name: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box: StyleBoxFlat = StyleBoxFlat.new()
		if state_name == "disabled":
			box.bg_color = Color(0.84, 0.83, 0.80)
		else:
			box.bg_color = bg.darkened(0.06) if state_name in ["pressed", "hover_pressed"] else (bg.lightened(0.04) if state_name == "hover" else bg)
		box.border_color = border
		box.set_border_width_all(2)
		box.set_corner_radius_all(14)
		box.content_margin_left = 10
		box.content_margin_right = 10
		btn.add_theme_stylebox_override(state_name, box)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return btn

func _create_character_display() -> SubViewportContainer:
	var container: SubViewportContainer = SubViewportContainer.new()
	container.name = "CharacterDisplay"
	container.custom_minimum_size = Vector2(UIKit.px(80.0), UIKit.px(106.0))
	container.size = container.custom_minimum_size
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var viewport: SubViewport = SubViewport.new()
	viewport.name = "CharacterViewport"
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.size = Vector2i(192, 256)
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
	camera.look_at(Vector3(0.0, 0.78, 0.0), Vector3.UP)
	camera.current = true
	viewport.add_child(camera)

	var avatar: Player3D = Player3D.new()
	var character_id: String = "boy"
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null:
		character_id = str(gs.get("character_id")).strip_edges().to_lower()
		if character_id.is_empty():
			character_id = "boy"
	VillageWorld.configure_avatar(avatar, character_id)
	avatar.control_enabled = false
	avatar.face_movement = false
	avatar.simulate_physics = false
	avatar.analyze_gait = false
	viewport.add_child(avatar)
	avatar.position = Vector3.ZERO
	# Three-quarter front view, facing toward the church (right side of screen).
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
	var w: float = UIKit.px(80.0)
	var h: float = UIKit.px(106.0)
	if view.y <= 560.0:
		w = UIKit.px(56.0)
		h = UIKit.px(74.0)
	elif view.y <= 680.0:
		w = UIKit.px(68.0)
		h = UIKit.px(92.0)
	if _portrait():
		w = UIKit.px(64.0)
		h = UIKit.px(86.0)
	container.custom_minimum_size = Vector2(w, h)
	container.size = Vector2(w, h)
	var px_w: int = clampi(int(round(w * 2.0)), 128, 256)
	var px_h: int = clampi(int(round(h * 2.0)), 160, 320)
	_character_viewport.size = Vector2i(px_w, px_h)

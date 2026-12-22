class_name ChurchKindnessPlay
extends Control
## CHURCH / Activity 4 - PLAY: The Kindness Words at Church.
##
## The final production CHURCH activity. A church-garden introduction leads into the
## client-locked twenty-item fill-in-the-blank sequence:
##   LISTEN -> LOOK -> CHOOSE -> COMPLETE -> REPLAY IF NEEDED -> NEXT.
##
## Every sentence, answer and item order is authored here exactly as supplied. Every item
## shows all five choices (they, went, to, the, we), speaks the complete intended sentence,
## and keeps the missing word blank on screen until the learner answers. A correct answer
## fills the outlined blank box, locks the choices, awards one point and one star, and
## reveals NEXT. A wrong answer never fills the blank, never scores, never advances and
## never reveals the answer, so the learner can listen again and retry.
##
## This is a presentation screen hosted by ActivityOverlay3D, exactly like CHURCH activities
## 1-3 and ROAD PLAY. It uses the shared UI kit, theme, audio and progression helpers; it does
## not introduce a second save system, router or activity framework. Completion goes through
## the existing authoritative `GameState.record_word_trail_step("church", "step4", ...)` path.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WQType = preload("res://resources/ui/theme/WordQuestTypography.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const Session1Audio = preload("res://scripts/ui/session1_audio.gd")

const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"
const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"

## Full-screen Church framing, carried over from the proven Activity 3 composition:
## the learning column covers the left, so the Church and child sit in the open right.
const CHURCH_CAMERA_OFFSET: Vector3 = Vector3(10.0, 3.8, 22.0)
const CHURCH_CAMERA_PITCH_DEGREES: float = -5.5
const CHURCH_CAMERA_YAW_DEGREES: float = 50.0
const CHURCH_AVATAR_OFFSET: Vector3 = Vector3(7.2, 0.0, 16.3)
const CHURCH_CAMERA_OFFSET_PORTRAIT: Vector3 = Vector3(8.0, 3.4, 18.0)
const CHURCH_CAMERA_PITCH_PORTRAIT: float = -3.0
const CHURCH_CAMERA_YAW_PORTRAIT: float = 24.0
const CHURCH_AVATAR_OFFSET_PORTRAIT: Vector3 = Vector3(6.0, 0.0, 10.0)

const LOCATION_ID: String = "church"
const STEP_ID: String = "step4"
const SAVE_KEY: String = "church_activity4_play"
const DESTINATION_TEXT: String = "CHURCH · ACTIVITY 4"
const TITLE_TEXT: String = "THE KINDNESS WORDS AT CHURCH"
const BADGE_TEXT: String = "PLAY"
const TOTAL_ITEMS: int = 20
const COMPLETION_TITLE: String = "THE KINDNESS WORDS AT CHURCH COMPLETED!"
const COMPLETION_MESSAGE: String = (
	"Wonderful! You used kindness words to complete every sentence at church.")
const SUCCESS: String = "Great job! That word completes the sentence!"
const RETRY: String = "Good try! Think about the sentence and choose another word."

const TARGET_WORDS: Array[String] = ["they", "went", "to", "the", "we"]

const INTRO_INSTRUCTION: String = "Listen. Look. Choose the word that fits."
const INTRO_STEPS: Array[String] = [
	"Listen as the app reads the complete sentence.",
	"Look at the sentence and the missing word box.",
	"Choose the correct word from the five choices.",
	"Tap the word to complete the sentence.",
	"Tap REPLAY if you need help.",
	"Use they, went, to, the, and we.",
]
const CHALLENGE: String = (
	"Challenge: Complete all 20 sentences and collect 20 gold stars!")

## Exact client sequence (items 1-20). `sentence` is verbatim with one blank;
## `answer` is the single predetermined correct word (capitalised only when it
## opens the sentence). Every item offers the same five choices in the same
## order, so the learner always sees they · went · to · the · we.
const ITEMS: Array[Dictionary] = [
	{"sentence": "_____ went to the church.", "answer": "They"},
	{"sentence": "They _____ to the church.", "answer": "went"},
	{"sentence": "They went _____ the church.", "answer": "to"},
	{"sentence": "They went to _____ church.", "answer": "the"},
	{"sentence": "_____ can help others.", "answer": "They"},
	{"sentence": "_____ went to pray together.", "answer": "They"},
	{"sentence": "We _____ to the church.", "answer": "went"},
	{"sentence": "We went _____ the church.", "answer": "to"},
	{"sentence": "We went to _____ church.", "answer": "the"},
	{"sentence": "_____ can show kindness.", "answer": "We"},
	{"sentence": "They went _____ pray.", "answer": "to"},
	{"sentence": "_____ went with their family.", "answer": "They"},
	{"sentence": "We _____ to pray.", "answer": "went"},
	{"sentence": "They went to _____ altar.", "answer": "the"},
	{"sentence": "_____ can help clean the church.", "answer": "We"},
	{"sentence": "We went _____ the church together.", "answer": "to"},
	{"sentence": "_____ went to listen to the story.", "answer": "They"},
	{"sentence": "They _____ to the church on Sunday.", "answer": "went"},
	{"sentence": "We went to _____ church to pray.", "answer": "the"},
	{"sentence": "_____ can be kind to everyone.", "answer": "We"},
]

const WORD_COLORS: Dictionary = {
	"they": Color(1.0, 0.84, 0.52),
	"went": Color(0.66, 0.85, 1.0),
	"to": Color(1.0, 0.72, 0.66),
	"the": Color(0.72, 0.88, 0.62),
	"we": Color(0.84, 0.74, 0.98),
}

## Test hook: keep navigation inside the harness and make timing deterministic.
static var suppress_navigation: bool = false

var phase: String = "intro"
var item_index: int = 0
var score: int = 0
var stars_earned: int = 0
var answered: bool = false
var completed: bool = false
var completion_recorded: bool = false
var recorded_best_score: int = -1
var item_results: Dictionary = {}
var attempts_by_item: Dictionary = {}
var missed: Array[String] = []
var mastered_words: Array[String] = []
var practice_words: Array[String] = []
var retried_words: Array[String] = []
var first_try_words: Array[String] = []
var last_audio_request: String = ""
var last_audio_ok: bool = false
var last_tapped: String = ""
var start_press_count: int = 0
var listen_count: int = 0
var replay_count: int = 0
var next_press_count: int = 0
var home_press_count: int = 0
var replay_activity_count: int = 0

var _status_label: Label = null
var _score_label: Label = null
var _star_label: Label = null
var _question_label: Label = null
var _next_button: Button = null
var _blank_panel: PanelContainer = null
var _blank_label: Label = null
var _sentence_flow: HFlowContainer = null
var _trail: KindnessTrail = null
var _choice_buttons: Array[Button] = []
var _locked_choices: Array[Button] = []
var _church_scene: SubViewportContainer = null
var _church_viewport: SubViewport = null
var _church_world: Node3D = null
var _church_camera: Camera3D = null
var _church_avatar: Player3D = null
var _church_idle_timer: Timer = null
var _sky_fallback: ColorRect = null
var church_ready: bool = false


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	_init_result_state()
	_read_recorded_best()
	_rebuild()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func _exit_tree() -> void:
	WordTrailAudio.stop()


func _on_viewport_resized() -> void:
	_rebuild()


# -----------------------------------------------------------------------------
# Layout helpers
# -----------------------------------------------------------------------------

func _layout_size() -> Vector2:
	var view: Vector2 = get_viewport().get_visible_rect().size
	if view.length_squared() <= 1.0:
		view = UIKit.DESIGN_SIZE
	return view


func _portrait() -> bool:
	var view: Vector2 = _layout_size()
	return view.y > view.x


func _compact_landscape() -> bool:
	return not _portrait() and _layout_size().y < 720.0


## Width of the learning column. Zero means full width (portrait or very narrow);
## otherwise the right side stays open for the full-screen 3D Church.
func _panel_width() -> float:
	var view: Vector2 = _layout_size()
	if _portrait() or view.x < 700.0:
		return 0.0
	return view.x * 0.62


func _narrow_landscape() -> bool:
	return _compact_landscape() and _layout_size().x <= 900.0


func _lv(normal: float, compact: float, narrow: float) -> float:
	var value: float = normal
	if _narrow_landscape():
		value = narrow
	elif _compact_landscape():
		value = compact
	return value * (1.25 if _portrait() else 1.0)


func _fs(desktop: int, mobile: int) -> int:
	var view: Vector2 = _layout_size()
	var base: int = desktop
	if view.x < 1100.0:
		base = (maxi(mobile, int(round(float(desktop) * 0.95)))
			if view.x >= 900.0 else mobile)
	# AGENTS.md section 6: no text in this activity renders below 20 px.
	if _portrait():
		return mini(48, maxi(20, int(round(float(base) * 1.10))))
	if _compact_landscape():
		var ratio: float = clampf(view.y / 680.0, 0.80, 1.0)
		if _narrow_landscape():
			ratio *= 0.92
		return maxi(20, int(round(float(base) * ratio)))
	return maxi(20, base)


func _sentence_font_size() -> int:
	if _portrait():
		return 30
	if _narrow_landscape():
		return 28
	if _compact_landscape():
		return 32
	return 38


func _blank_font_size() -> int:
	return maxi(24, _fs(34, 28))


func _clear() -> void:
	WordTrailAudio.stop()
	# The full-screen 3D Church background and its sky fallback are permanent
	# children: never detached, rebuilt or freed here, so exactly one
	# VillageWorld lives for the whole activity entry.
	for child: Node in get_children():
		if child == _church_scene or child == _sky_fallback:
			continue
		remove_child(child)
		child.queue_free()
	_status_label = null
	_score_label = null
	_star_label = null
	_question_label = null
	_next_button = null
	_blank_panel = null
	_blank_label = null
	_sentence_flow = null
	_trail = null
	_choice_buttons.clear()
	_locked_choices.clear()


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
	page.size_flags_vertical = Control.SIZE_FILL
	# AGENTS.md section 6: critical UI stays out of the outer 5% of the viewport.
	var side: float = clampf(UIKit.safe_inset(_layout_size().x, true), 10.0, 80.0)
	var vert: float = clampf(UIKit.safe_inset(_layout_size().y, false), 4.0, 6.0)
	page.add_theme_constant_override("margin_left", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_right", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_top", int(round(UIKit.px(vert))))
	page.add_theme_constant_override("margin_bottom", int(round(UIKit.px(vert))))
	scroll.add_child(page)

	var root: VBoxContainer = VBoxContainer.new()
	root.name = "RootColumn"
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	page.add_child(root)

	root.add_child(_build_header())
	if phase == "intro":
		root.add_child(_build_intro())
	elif phase == "complete":
		root.add_child(_build_completion())
	else:
		root.add_child(_build_play_panel())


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


func add_child_with_name(node: Node, node_name: String) -> void:
	node.name = node_name
	add_child(node)


# -----------------------------------------------------------------------------
# Header and introduction
# -----------------------------------------------------------------------------


func _build_header() -> Control:
	var board: PanelContainer = PanelContainer.new()
	board.name = "HeaderSign"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.add_theme_stylebox_override("panel", WQStyles.wooden_sign_compact())

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "HeaderRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	board.add_child(row)

	var back: Button = _pill_button("BACK", false, Vector2(110.0, 88.0))
	back.name = "BackButton"
	back.add_theme_font_size_override("font_size", _fs(28, 22))
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_on_back_pressed)
	row.add_child(back)

	var titles: VBoxContainer = VBoxContainer.new()
	titles.name = "HeaderTitles"
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	titles.add_theme_constant_override("separation", 0)
	row.add_child(titles)

	var dest: Label = UIKit.display_label(DESTINATION_TEXT, 13, Color(1.0, 0.86, 0.48))
	dest.name = "DestinationLabel"
	dest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dest.add_theme_font_size_override("font_size", _fs(22, 20))
	dest.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	dest.add_theme_constant_override("outline_size", 2)
	titles.add_child(dest)

	var title: Label = UIKit.display_label(TITLE_TEXT, 26, Color(1.0, 0.97, 0.86))
	title.name = "TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(36, 26))
	title.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	title.add_theme_constant_override("outline_size", 3)
	titles.add_child(title)

	var badge: Label = UIKit.display_label(
		"%s · FILL IN THE BLANK" % BADGE_TEXT, 13, Color(0.98, 0.93, 0.78))
	badge.name = "PartLabel"
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", _fs(22, 20))
	badge.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	badge.add_theme_constant_override("outline_size", 2)
	titles.add_child(badge)

	var stats: VBoxContainer = VBoxContainer.new()
	stats.name = "StatsColumn"
	stats.custom_minimum_size = Vector2(UIKit.px(_lv(190.0, 160.0, 160.0)), 0.0)
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	# Nothing is scored in the intro and the completion card repeats every result.
	stats.visible = phase == "play"
	# Keeps the right-aligned labels clear of the sign's decorative nails.
	var stats_holder: MarginContainer = MarginContainer.new()
	stats_holder.name = "StatsHolder"
	stats_holder.add_theme_constant_override("margin_right", int(round(UIKit.px(10.0))))
	stats_holder.add_child(stats)
	row.add_child(stats_holder)

	_question_label = UIKit.display_label(
		_question_counter_text(), 15, Color(1.0, 0.96, 0.82))
	_question_label.name = "QuestionCounter"
	_question_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_question_label.add_theme_font_size_override("font_size", _fs(22, 20))
	_question_label.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	_question_label.add_theme_constant_override("outline_size", 2)
	stats.add_child(_question_label)

	_score_label = UIKit.display_label(_score_text(), 14, Color(0.92, 1.0, 0.84))
	_score_label.name = "ScoreLabel"
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_score_label.add_theme_font_size_override("font_size", _fs(22, 20))
	_score_label.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	_score_label.add_theme_constant_override("outline_size", 2)
	stats.add_child(_score_label)

	_star_label = UIKit.display_label(_star_text(), 14, Color(1.0, 0.90, 0.40))
	_star_label.name = "StarLabel"
	_star_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_star_label.add_theme_font_size_override("font_size", _fs(22, 20))
	_star_label.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	_star_label.add_theme_constant_override("outline_size", 2)
	stats.add_child(_star_label)
	return board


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
	column.add_theme_constant_override("separation", int(round(UIKit.px(_lv(6.0, 4.0, 4.0)))))
	panel.add_child(column)

	var instruction: Label = _body(INTRO_INSTRUCTION, 28, WQColors.GREEN_DEEP,
		"IntroInstruction", true)
	column.add_child(instruction)

	var steps_panel: PanelContainer = PanelContainer.new()
	steps_panel.name = "InstructionsPanel"
	steps_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var steps_box: StyleBoxFlat = WQStyles.card_soft()
	steps_box.bg_color = Color(1.0, 0.985, 0.94, 0.98)
	steps_box.content_margin_left = UIKit.px(12.0)
	steps_box.content_margin_right = UIKit.px(12.0)
	steps_box.content_margin_top = UIKit.px(8.0)
	steps_box.content_margin_bottom = UIKit.px(8.0)
	steps_panel.add_theme_stylebox_override("panel", steps_box)
	var steps_col: VBoxContainer = VBoxContainer.new()
	steps_col.name = "InstructionsColumn"
	steps_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	steps_col.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	steps_panel.add_child(steps_col)
	for i: int in INTRO_STEPS.size():
		var row: HBoxContainer = HBoxContainer.new()
		row.name = "InstructionRow_%d" % (i + 1)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
		var num: Label = Label.new()
		num.name = "InstructionNumber_%d" % (i + 1)
		num.text = "%d." % (i + 1)
		num.custom_minimum_size.x = UIKit.px(32.0)
		num.add_theme_font_override("font", UIKit.font_display_face())
		num.add_theme_font_size_override("font_size", _fs(26, 20))
		num.add_theme_color_override("font_color", WQColors.WOOD_DARK)
		num.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		row.add_child(num)
		var step_label: Label = _body(INTRO_STEPS[i], 26, WQColors.INK,
			"InstructionText_%d" % (i + 1), true)
		step_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(step_label)
		steps_col.add_child(row)
	column.add_child(steps_panel)

	var challenge: Label = _body(CHALLENGE, 26, WQColors.GREEN_DEEP, "ChallengeText", true)
	column.add_child(challenge)

	var preview: HFlowContainer = HFlowContainer.new()
	preview.name = "WordPreview"
	preview.alignment = FlowContainer.ALIGNMENT_CENTER
	preview.add_theme_constant_override("h_separation", int(round(UIKit.px(8.0))))
	preview.add_theme_constant_override("v_separation", int(round(UIKit.px(4.0))))
	column.add_child(preview)
	for word: String in TARGET_WORDS:
		var chip: PanelContainer = PanelContainer.new()
		chip.name = "WordChip_%s" % word
		var chip_box: StyleBoxFlat = WQStyles.answer(
			WORD_COLORS.get(word, WQColors.CREAM), WQColors.WOOD_DARK)
		chip_box.content_margin_left = UIKit.px(12.0)
		chip_box.content_margin_right = UIKit.px(12.0)
		chip_box.content_margin_top = UIKit.px(3.0)
		chip_box.content_margin_bottom = UIKit.px(3.0)
		chip.add_theme_stylebox_override("panel", chip_box)
		var chip_label: Label = UIKit.display_label(word.to_upper(), 28, WQColors.INK)
		chip_label.name = "WordPreview_%s" % word
		chip_label.add_theme_constant_override("outline_size", 0)
		chip.add_child(chip_label)
		preview.add_child(chip)

	var start: Button = _pill_button("START ACTIVITY", true, Vector2(280.0, 96.0))
	start.name = "StartButton"
	start.add_theme_font_size_override("font_size", _fs(30, 22))
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.pressed.connect(_on_start_pressed)
	column.add_child(start)
	return panel
func _build_play_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "PlayPanel"
	panel.size_flags_horizontal = (Control.SIZE_EXPAND_FILL if _panel_width() <= 0.0
		else Control.SIZE_SHRINK_BEGIN)
	panel.custom_minimum_size = Vector2(_panel_width(), 0.0)
	panel.add_theme_stylebox_override("panel", WQStyles.card_elevated())

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "PlayColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	panel.add_child(column)

	var work: VBoxContainer = VBoxContainer.new()
	work.name = "WorkColumn"
	work.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	work.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	column.add_child(work)

	work.add_child(_build_sentence_board())
	work.add_child(_build_choice_row())
	work.add_child(_build_controls_row())

	column.add_child(_build_feedback_row())
	column.add_child(_build_progress_trail())
	return panel


func _build_sentence_board() -> Control:
	var board: PanelContainer = PanelContainer.new()
	board.name = "SentenceBoard"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = WQStyles.instruction()
	box.bg_color = Color(1.0, 0.99, 0.93, 0.98)
	box.border_color = Color(0.82, 0.66, 0.36)
	box.set_border_width_all(3)
	box.set_corner_radius_all(18)
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(6.0)
	box.content_margin_bottom = UIKit.px(6.0)
	board.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	board.add_child(column)

	_sentence_flow = HFlowContainer.new()
	_sentence_flow.name = "SentenceFlow"
	_sentence_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	_sentence_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sentence_flow.add_theme_constant_override("h_separation", int(round(UIKit.px(8.0))))
	_sentence_flow.add_theme_constant_override("v_separation", int(round(UIKit.px(4.0))))
	column.add_child(_sentence_flow)
	_fill_sentence_flow()
	return board


func _fill_sentence_flow() -> void:
	if _sentence_flow == null or not is_instance_valid(_sentence_flow):
		return
	for child: Node in _sentence_flow.get_children():
		_sentence_flow.remove_child(child)
		child.queue_free()
	var parts: PackedStringArray = str(_item().get("sentence", "")).split("_____", true)
	var word_number: int = 0
	for part_index: int in parts.size():
		var part: String = parts[part_index]
		for token: String in part.split(" ", false):
			var clean: String = token.strip_edges()
			if clean.is_empty():
				continue
			word_number += 1
			var word: Label = UIKit.display_label(
				clean, _sentence_font_size(), WQColors.GREEN_DEEP)
			word.name = "SentenceWord_%d" % word_number
			word.add_theme_font_size_override("font_size", _sentence_font_size())
			word.add_theme_constant_override("outline_size", 0)
			word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_sentence_flow.add_child(word)
		if part_index < parts.size() - 1:
			_sentence_flow.add_child(_build_blank_box())


func _build_blank_box() -> Control:
	_blank_panel = PanelContainer.new()
	_blank_panel.name = "BlankBox"
	_blank_panel.custom_minimum_size = Vector2(
		maxf(UIKit.px(_lv(150.0, 120.0, 110.0)), 100.0),
		maxf(UIKit.px(_lv(62.0, 54.0, 50.0)), 48.0))
	_blank_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_blank_panel.add_theme_stylebox_override("panel", _blank_style("empty"))
	_blank_label = UIKit.display_label("?", _blank_font_size(), WQColors.INK_SOFT)
	_blank_label.name = "BlankLabel"
	_blank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_blank_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_blank_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_blank_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_blank_label.add_theme_font_size_override("font_size", _blank_font_size())
	_blank_label.add_theme_constant_override("outline_size", 0)
	_blank_panel.add_child(_blank_label)
	# An answered item can be rebuilt (resize): restore its completed look.
	if answered:
		_blank_label.text = _display_answer()
		_blank_label.add_theme_color_override("font_color", WQColors.GREEN_DEEP)
		_blank_panel.add_theme_stylebox_override("panel", _blank_style("correct"))
	return _blank_panel


func _blank_style(state: String) -> StyleBoxFlat:
	var box: StyleBoxFlat = WQStyles.answer(
		WQColors.CREAM_LIGHT, WQColors.WOOD_DARK, "normal")
	box.set_border_width_all(3)
	box.set_corner_radius_all(10)
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(2.0)
	if state == "correct":
		box.bg_color = WQColors.GREEN_LIGHT
		box.border_color = WQColors.GREEN_DEEP
		box.set_border_width_all(4)
	elif state == "wrong":
		box.bg_color = WQColors.CORAL
		box.border_color = WQColors.CORAL_EDGE
		box.set_border_width_all(4)
	return box


func _build_choice_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ChoiceRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))
	_choice_buttons.clear()
	for word: String in TARGET_WORDS:
		var button: Button = _word_button(word)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)
		_choice_buttons.append(button)
	# An answered item can be rebuilt (resize): keep its choices locked.
	if answered:
		for button: Button in _choice_buttons:
			if _normalise(button.text) == _normalise(_display_answer()):
				_style_choice(button, "correct")
			else:
				_style_choice(button, "disabled")
			button.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_locked_choices.append(button)
	return row


func _word_button(word: String) -> Button:
	var button: Button = Button.new()
	button.name = "Choice_%s" % word.to_lower()
	button.text = word
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = false
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(
		maxf(UIKit.px(_lv(128.0, 104.0, 96.0)), 88.0),
		maxf(UIKit.px(_lv(100.0, 84.0, 80.0)), 88.0))
	button.add_theme_font_override("font", UIKit.font_display_face())
	button.add_theme_font_size_override("font_size", _fs(34, 26))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(state, WQColors.INK)
	_style_choice(button, "normal")
	button.pressed.connect(_on_choice_pressed.bind(word, button))
	return button


func _style_choice(button: Button, state: String) -> void:
	if button == null or not is_instance_valid(button):
		return
	var fill: Color = WORD_COLORS.get(button.text.to_lower(), WQColors.CREAM)
	var edge: Color = WQColors.BORDER_WOOD
	if state == "correct":
		fill = WQColors.GREEN_LIGHT
		edge = WQColors.GREEN_DEEP
	elif state == "wrong":
		fill = WQColors.CORAL
		edge = WQColors.CORAL_EDGE
	elif state == "disabled":
		fill = fill.lerp(Color(0.82, 0.82, 0.82), 0.45)
		edge = Color(0.60, 0.56, 0.52)
	for state_name: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var state_fill: Color = fill
		if state == "normal":
			if state_name == "hover" or state_name == "focus":
				state_fill = fill.lightened(0.05)
			elif state_name == "pressed" or state_name == "hover_pressed":
				state_fill = fill.darkened(0.08)
		button.add_theme_stylebox_override(state_name,
			WQStyles.answer(state_fill, edge,
				state if state in ["correct", "wrong"] else "normal"))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _build_controls_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ControlsRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))

	var listen: Button = _pill_button("LISTEN", true, Vector2(150.0, 96.0))
	listen.name = "ListenButton"
	listen.icon = ArtLibrary.UI_ACTIVITY_SOUND
	listen.add_theme_constant_override("icon_max_width", int(round(UIKit.px(28.0))))
	listen.pressed.connect(_on_listen_pressed)
	row.add_child(listen)

	var replay: Button = _pill_button("REPLAY", false, Vector2(150.0, 96.0))
	replay.name = "ReplayButton"
	replay.icon = ArtLibrary.UI_ACTIVITY_SOUND
	replay.add_theme_constant_override("icon_max_width", int(round(UIKit.px(26.0))))
	replay.pressed.connect(_on_replay_pressed)
	row.add_child(replay)

	_status_label = _body(
		"", 22, WQColors.INK_SOFT, "AudioStatus", true)
	_status_label.add_theme_font_size_override("font_size", _fs(22, 20))
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_status_label)
	return row


func _build_feedback_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ActionRegion"
	row.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(96.0), 48.0))
	row.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))

	var feedback: PanelContainer = PanelContainer.new()
	feedback.name = "FeedbackPanel"
	feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feedback.size_flags_vertical = Control.SIZE_EXPAND_FILL
	feedback.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	row.add_child(feedback)

	_next_button = _pill_button("NEXT", true, Vector2(160.0, 96.0))
	_next_button.name = "NextButton"
	_next_button.add_theme_font_size_override("font_size", _fs(30, 22))
	# `answered` survives a rebuild (e.g. a resize after a correct answer), so
	# the rebuilt NEXT must stay reachable or the item soft-locks.
	_next_button.visible = answered
	_next_button.pressed.connect(_on_next_pressed)
	row.add_child(_next_button)
	return row


# -----------------------------------------------------------------------------
# Progress trail
# -----------------------------------------------------------------------------

func _build_progress_trail() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ProgressTrail"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", WQStyles.card_soft())

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	panel.add_child(column)

	var summary: HBoxContainer = HBoxContainer.new()
	summary.name = "ProgressSummaryRow"
	summary.alignment = BoxContainer.ALIGNMENT_CENTER
	summary.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	column.add_child(summary)

	var caption: Label = UIKit.display_label("PROGRESS", 12, WQColors.INK_SOFT)
	caption.name = "ProgressCaption"
	caption.add_theme_font_size_override("font_size", _fs(12, 11))
	caption.add_theme_constant_override("outline_size", 0)
	summary.add_child(caption)

	var text: Label = UIKit.body_medium_label(_progress_text(), 12, true, false)
	text.name = "ProgressSummary"
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.add_theme_font_size_override("font_size", _fs(12, 11))
	text.add_theme_color_override("font_color", WQColors.GREEN_DEEP)
	text.add_theme_constant_override("outline_size", 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary.add_child(text)

	var stars: Label = UIKit.display_label("★ %d" % stars_earned, 12, WQColors.GOLD_EDGE)
	stars.name = "ProgressStars"
	stars.add_theme_font_size_override("font_size", _fs(12, 11))
	stars.add_theme_constant_override("outline_size", 0)
	summary.add_child(stars)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ProgressTrailRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	column.add_child(row)

	_trail = KindnessTrail.new()
	_trail.name = "ProgressTrailDraw"
	_trail.current = _trail_current()
	_trail.completed = completed
	_trail.custom_minimum_size = Vector2(
		0.0, maxf(UIKit.px(_lv(64.0, 52.0, 56.0)), 44.0))
	_trail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_trail)

	var finish: VBoxContainer = VBoxContainer.new()
	finish.name = "FinishMarker"
	finish.alignment = BoxContainer.ALIGNMENT_CENTER
	finish.custom_minimum_size = Vector2(UIKit.px(46.0), 0.0)
	row.add_child(finish)
	var finish_label: Label = UIKit.display_label("FINISH", 10, WQColors.GREEN_DEEP)
	finish_label.name = "FinishLabel"
	finish_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	finish_label.add_theme_font_size_override("font_size", _fs(10, 9))
	finish_label.add_theme_constant_override("outline_size", 0)
	finish.add_child(finish_label)
	return panel


func _trail_current() -> int:
	if completed:
		return TOTAL_ITEMS
	return clampi(item_index + (1 if answered else 0), 0, TOTAL_ITEMS)


func _progress_text() -> String:
	if phase == "intro":
		return "20 sentences · ready to begin"
	if completed:
		return "20 of 20 sentences completed"
	return "Question %d of %d · %d correct" % [
		clampi(item_index + 1, 1, TOTAL_ITEMS), TOTAL_ITEMS, score]


# -----------------------------------------------------------------------------
# Completion
# -----------------------------------------------------------------------------

func _build_completion() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CompletionPanel"
	panel.size_flags_horizontal = (Control.SIZE_EXPAND_FILL if _panel_width() <= 0.0
		else Control.SIZE_SHRINK_BEGIN)
	panel.custom_minimum_size = Vector2(_panel_width(), 0.0)
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel.add_theme_stylebox_override("panel", WQStyles.card_elevated())

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "CompletionColumn"
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	panel.add_child(column)

	var rating: int = 3 if score >= 18 else 2 if score >= 14 else 1 if score >= 8 else 0
	var star_row: HBoxContainer = UIKit.star_row(rating, 3, 44)
	star_row.name = "CompletionStarsRow"
	column.add_child(star_row)

	var heading: Label = UIKit.display_label(COMPLETION_TITLE, 36, WQColors.GREEN_DEEP)
	heading.name = "CompletionTitle"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_theme_font_size_override("font_size", _fs(36, 26))
	heading.add_theme_constant_override("outline_size", 0)
	column.add_child(heading)

	var message: Label = UIKit.body_medium_label(COMPLETION_MESSAGE, 26, true, true)
	message.name = "CompletionMessage"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.add_theme_font_size_override("font_size", _fs(26, 20))
	message.add_theme_color_override("font_color", WQColors.GREEN_DEEP)
	message.add_theme_constant_override("outline_size", 0)
	column.add_child(message)

	var stats: Array = [
		["CompletionScore", "Final score: %d / %d" % [score, TOTAL_ITEMS]],
		["CompletionCompleted", "Sentence items: %d / %d" % [TOTAL_ITEMS, TOTAL_ITEMS]],
		["CompletionStars", "Stars earned: %d / %d" % [stars_earned, TOTAL_ITEMS]],
		["CompletionFirstTry", "Right the first time: %s" % _format_word_list(
			first_try_words)],
		["CompletionPractice", "Still needs practice: %s" % _format_word_list(
			practice_words)],
		["CompletionMastered", "Tried again and got it right: %s" % _format_word_list(
			retried_words)],
	]
	var stats_grid: GridContainer = GridContainer.new()
	stats_grid.name = "CompletionStats"
	stats_grid.columns = 1 if _portrait() else 2
	stats_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_grid.add_theme_constant_override("h_separation", int(round(UIKit.px(12.0))))
	stats_grid.add_theme_constant_override("v_separation", int(round(UIKit.px(1.0))))
	column.add_child(stats_grid)
	for entry: Array in stats:
		var label: Label = _body(str(entry[1]), 24, WQColors.INK, str(entry[0]), true)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", _fs(24, 20))
		stats_grid.add_child(label)

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.name = "CompletionButtons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))
	column.add_child(buttons)

	var replay: Button = _pill_button("REPLAY ACTIVITY", true, Vector2(240.0, 96.0))
	replay.name = "ReplayActivityButton"
	replay.add_theme_font_size_override("font_size", _fs(28, 22))
	replay.pressed.connect(_on_replay_activity_pressed)
	buttons.add_child(replay)

	var back: Button = _pill_button("BACK TO CHURCH", false, Vector2(240.0, 96.0))
	back.name = "BackToChurchButton"
	back.add_theme_font_size_override("font_size", _fs(28, 22))
	back.pressed.connect(_on_back_pressed)
	buttons.add_child(back)
	return panel


# -----------------------------------------------------------------------------
# Gameplay handlers
# -----------------------------------------------------------------------------

func total_questions() -> int:
	return ITEMS.size()


func _item() -> Dictionary:
	if ITEMS.is_empty():
		return {}
	return ITEMS[clampi(item_index, 0, ITEMS.size() - 1)] as Dictionary


func _target() -> String:
	return str(_item().get("answer", ""))


func _display_answer() -> String:
	return str(_item().get("answer", ""))


func _complete_sentence() -> String:
	return str(_item().get("sentence", "")).replace("_____", _display_answer())


func _question_counter_text() -> String:
	if completed:
		return "%d / %d" % [TOTAL_ITEMS, TOTAL_ITEMS]
	if phase == "intro":
		return "%d QUESTIONS" % TOTAL_ITEMS
	return "%d / %d" % [clampi(item_index + 1, 1, TOTAL_ITEMS), TOTAL_ITEMS]


func _score_text() -> String:
	return "Score: %d / %d" % [score, TOTAL_ITEMS]


func _star_text() -> String:
	return "Stars: %d / %d" % [stars_earned, TOTAL_ITEMS]


func _normalise(value: String) -> String:
	return value.strip_edges().to_lower().trim_suffix(".").trim_suffix(",") \
		.trim_suffix("!").trim_suffix("?")


func _init_result_state() -> void:
	item_results.clear()
	attempts_by_item.clear()
	missed.clear()
	mastered_words.clear()
	practice_words.clear()
	retried_words.clear()
	first_try_words.clear()
	answered = false


func _read_recorded_best() -> void:
	recorded_best_score = -1
	var step: Dictionary = GameState.word_trail_step(LOCATION_ID, STEP_ID)
	if not step.is_empty():
		recorded_best_score = int(step.get("correct", -1))
	var stored: Variant = GameState.word_trail.get(SAVE_KEY, {})
	if typeof(stored) == TYPE_DICTIONARY:
		recorded_best_score = maxi(
			recorded_best_score, int((stored as Dictionary).get("score", -1)))


func _record_result(key: String, expected: String, correct: bool) -> void:
	var record: Dictionary = item_results.get(key, {
		"target": _normalise(expected), "attempts": 0, "correct": false,
		"first_try": false,
	}) as Dictionary
	record["attempts"] = int(record.get("attempts", 0)) + 1
	if correct:
		record["correct"] = true
		record["first_try"] = int(record["attempts"]) == 1
	item_results[key] = record
	attempts_by_item[key] = int(record["attempts"])


func _record_miss(word: String) -> void:
	var normalised: String = _normalise(word)
	for existing: String in missed:
		if _normalise(existing) == normalised:
			return
	missed.append(normalised)


func _play_sentence() -> void:
	WordTrailAudio.stop()
	last_audio_request = _complete_sentence()
	last_audio_ok = WordTrailAudio.speak_sentence(last_audio_request)
	if _status_label != null and is_instance_valid(_status_label):
		_status_label.text = ("Listen to the complete sentence!" if last_audio_ok
			else "No voice yet - read the sentence aloud yourself.")


func _on_start_pressed() -> void:
	start_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	_init_result_state()
	phase = "play"
	item_index = 0
	score = 0
	stars_earned = 0
	answered = false
	completed = false
	completion_recorded = false
	last_audio_request = ""
	last_audio_ok = false
	last_tapped = ""
	_rebuild()
	call_deferred("_play_sentence")


func _on_listen_pressed() -> void:
	if completed:
		return
	listen_count += 1
	_play_sentence()


func _on_replay_pressed() -> void:
	if completed:
		return
	replay_count += 1
	_play_sentence()


func _on_choice_pressed(choice: String, chosen: Button) -> void:
	if completed or answered or _locked_choices.has(chosen):
		return
	var expected: String = _display_answer()
	var correct: bool = _normalise(choice) == _normalise(expected)
	last_tapped = choice
	_record_result(str(item_index), expected, correct)
	WordTrailAudio.stop()

	if correct:
		answered = true
		score += 1
		stars_earned += 1
		for button: Button in _choice_buttons:
			if button == chosen:
				_style_choice(button, "correct")
			else:
				_style_choice(button, "disabled")
				button.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if not _locked_choices.has(button):
				_locked_choices.append(button)
		_fill_blank_correct()
		_refresh_stats()
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_show_feedback(SUCCESS, true)
		if _next_button != null and is_instance_valid(_next_button):
			_next_button.visible = true
	else:
		_record_miss(expected)
		_style_choice(chosen, "wrong")
		chosen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not _locked_choices.has(chosen):
			_locked_choices.append(chosen)
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_show_feedback(RETRY, false)
		# A wrong answer is a learning attempt: NEXT stays hidden and the learner may retry.
		if _next_button != null and is_instance_valid(_next_button):
			_next_button.visible = false


func _fill_blank_correct() -> void:
	if _blank_panel == null or not is_instance_valid(_blank_panel):
		return
	if _blank_label == null or not is_instance_valid(_blank_label):
		return
	_blank_label.text = _display_answer()
	_blank_label.add_theme_color_override("font_color", WQColors.GREEN_DEEP)
	_blank_panel.add_theme_stylebox_override("panel", _blank_style("correct"))
	var tween: Tween = create_tween()
	tween.tween_property(_blank_panel, "scale", Vector2(1.06, 1.06), 0.10)
	tween.tween_property(_blank_panel, "scale", Vector2.ONE, 0.12)


func _refresh_stats() -> void:
	if _score_label != null and is_instance_valid(_score_label):
		_score_label.text = _score_text()
	if _star_label != null and is_instance_valid(_star_label):
		_star_label.text = _star_text()
	if _question_label != null and is_instance_valid(_question_label):
		_question_label.text = _question_counter_text()
	var summary: Label = find_child("ProgressSummary", true, false) as Label
	if summary != null:
		summary.text = _progress_text()
	var stars: Label = find_child("ProgressStars", true, false) as Label
	if stars != null:
		stars.text = "★ %d" % stars_earned
	if _trail != null and is_instance_valid(_trail):
		_trail.current = _trail_current()
		_trail.completed = completed
		_trail.queue_redraw()


func _show_feedback(message: String, success: bool) -> void:
	var panel: PanelContainer = find_child("FeedbackPanel", true, false) as PanelContainer
	if panel == null:
		return
	for child: Node in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	panel.add_theme_stylebox_override("panel", WQStyles.feedback(success))
	var label: Label = _body(message, 15,
		WQColors.GREEN_DEEP if success else WQColors.CORAL_EDGE, "Feedback", true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", _fs(15, 13))
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(label)


func _on_next_pressed() -> void:
	if not answered or completed:
		return
	next_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	item_index += 1
	answered = false
	if item_index >= TOTAL_ITEMS:
		_finish()
		return
	_rebuild()
	call_deferred("_play_sentence")


func _finish() -> void:
	if completed:
		return
	completed = true
	phase = "complete"
	var results: Dictionary = _compute_results()
	mastered_words = results["mastered"] as Array[String]
	practice_words = results["practice"] as Array[String]
	retried_words = results["retried"] as Array[String]
	first_try_words = results["first_try"] as Array[String]
	var worth_recording: bool = recorded_best_score < 0 or score > recorded_best_score
	if worth_recording:
		recorded_best_score = score
		var trail: Dictionary = GameState.word_trail.duplicate(true)
		trail[SAVE_KEY] = {
			"score": score,
			"total": TOTAL_ITEMS,
			"stars": stars_earned,
			"missed": practice_words.duplicate(),
			"mastered": mastered_words.duplicate(),
			"practice": practice_words.duplicate(),
			"retried": retried_words.duplicate(),
			"first_try": first_try_words.duplicate(),
			"attempts": attempts_by_item.duplicate(true),
			"item_results": item_results.duplicate(true),
			"attempt_history": missed.duplicate(),
			"word_stats": (results["stats"] as Dictionary).duplicate(true),
			"completed": true,
		}
		GameState.word_trail = trail
		# The authoritative step4 path unlocks the next destination and awards stars once
		# per improved attempt, never from a presentation-layer guess.
		GameState.record_word_trail_step(
			LOCATION_ID, STEP_ID, score, TOTAL_ITEMS, practice_words)
		GameState.record_attempt(LOCATION_ID, score, TOTAL_ITEMS)
		GameState.record_competency(
			"EN3VWK-I-1", float(score) / float(maxi(TOTAL_ITEMS, 1)))
		GameState.save_progress()
		Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
	completion_recorded = true
	_rebuild()


func _on_replay_activity_pressed() -> void:
	replay_activity_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	_init_result_state()
	phase = "play"
	item_index = 0
	score = 0
	stars_earned = 0
	answered = false
	completed = false
	completion_recorded = false
	last_audio_request = ""
	last_audio_ok = false
	last_tapped = ""
	_rebuild()
	call_deferred("_play_sentence")


func _on_back_pressed() -> void:
	home_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if suppress_navigation:
		return
	GameState.active_session_id = LOCATION_ID
	SceneRouter.goto_scene_faded(WORD_TRAIL_SCENE)


# -----------------------------------------------------------------------------
# Result calculation
# -----------------------------------------------------------------------------

## Authoritative result calculation. Every word result comes from the per-item answer log
## (attempts, final correctness and first-try correctness), reconciled with the number of
## questions that actually target that word.
func _compute_results() -> Dictionary:
	var stats: Dictionary = {}
	for word: String in TARGET_WORDS:
		stats[word] = {
			"presented": 0, "correct": 0, "attempts": 0, "first_try": 0,
			"retried_ok": 0,
		}
	for index: int in ITEMS.size():
		var word: String = _normalise(str((ITEMS[index] as Dictionary).get("answer", "")))
		if stats.has(word):
			var slot: Dictionary = stats[word] as Dictionary
			slot["presented"] = int(slot["presented"]) + 1
	for key: String in item_results:
		var record: Dictionary = item_results[key] as Dictionary
		var word: String = _normalise(str(record.get("target", "")))
		if not stats.has(word):
			continue
		var slot: Dictionary = stats[word] as Dictionary
		var attempts: int = int(record.get("attempts", 0))
		var correct: bool = bool(record.get("correct", false))
		slot["attempts"] = int(slot["attempts"]) + attempts
		if correct:
			slot["correct"] = int(slot["correct"]) + 1
			if attempts > 1:
				slot["retried_ok"] = int(slot["retried_ok"]) + 1
		if bool(record.get("first_try", false)):
			slot["first_try"] = int(slot["first_try"]) + 1

	var mastered: Array[String] = []
	var practice: Array[String] = []
	var retried: Array[String] = []
	var first_try_all: Array[String] = []
	for word: String in TARGET_WORDS:
		var slot: Dictionary = stats[word] as Dictionary
		var presented: int = int(slot["presented"])
		var correct: int = int(slot["correct"])
		if presented > 0 and correct >= presented:
			mastered.append(word)
		else:
			practice.append(word)
		if int(slot["retried_ok"]) > 0 and correct >= presented:
			# Only a fully resolved word counts as "retried": otherwise it would
			# be reported both as mastered after a retry and as needing practice.
			retried.append(word)
		if presented > 0 and int(slot["first_try"]) >= presented:
			first_try_all.append(word)
	return {
		"stats": stats,
		"mastered": mastered,
		"practice": practice,
		"retried": retried,
		"first_try": first_try_all,
	}


func _review_text() -> String:
	if practice_words.is_empty() and mastered_words.size() == TARGET_WORDS.size():
		if retried_words.is_empty():
			return "All 5 words mastered!"
		return "All 5 words mastered! Needed a retry: %s" % ", ".join(retried_words)
	var text: String = "Words to practice: %s" % (
		", ".join(practice_words) if not practice_words.is_empty() else "none")
	if not retried_words.is_empty():
		text += " | Mastered after retries: %s" % ", ".join(retried_words)
	return text


func _format_word_list(words: Array[String]) -> String:
	if words.is_empty():
		return "None"
	var upper: Array[String] = []
	for word: String in words:
		upper.append(word.to_upper())
	return ", ".join(upper)


# -----------------------------------------------------------------------------
# Shared UI helpers
# -----------------------------------------------------------------------------

func _body(text: String, size: int, colour: Color, node_name: String,
		wrap: bool = false) -> Label:
	var label: Label = UIKit.body_medium_label(text, size, true, wrap)
	label.name = node_name
	label.add_theme_font_size_override("font_size", _fs(size, maxi(11, size - 1)))
	label.add_theme_color_override("font_color", colour)
	label.add_theme_constant_override("outline_size", 0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _pill_button(text: String, primary: bool, min_size: Vector2) -> Button:
	var node: Button = Button.new()
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(min_size.x), 88.0),
		maxf(UIKit.px(min_size.y), 44.0))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override(
		"font_size", _fs(WQType.BUTTON - 1, WQType.BUTTON))
	var ink: Color = WQColors.CREAM_LIGHT if primary else WQColors.INK
	for state: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color"]:
		node.add_theme_color_override(state, ink)
	var kind: String = "primary" if primary else "secondary"
	node.add_theme_stylebox_override("normal", WQStyles.button(kind))
	node.add_theme_stylebox_override("hover", WQStyles.button(kind, "hover"))
	node.add_theme_stylebox_override("focus", WQStyles.button(kind, "focus"))
	node.add_theme_stylebox_override("pressed", WQStyles.button(kind, "pressed"))
	node.add_theme_stylebox_override("hover_pressed", WQStyles.button(kind, "pressed"))
	node.add_theme_stylebox_override("disabled", WQStyles.button("disabled"))
	return node


# -----------------------------------------------------------------------------
# Selected production 3D character
# -----------------------------------------------------------------------------

# -----------------------------------------------------------------------------
# Full-screen 3D Church presentation
# -----------------------------------------------------------------------------

## Builds the real production VillageWorld in hub mode once, with the real
## ParishChurch and the selected learner, plus the camera that frames them.
## Returns the same SubViewportContainer every call: every phase shares one 3D
## world instead of rebuilding it.
func _ensure_church_scene() -> SubViewportContainer:
	if _church_scene != null and is_instance_valid(_church_scene):
		return _church_scene

	var container: SubViewportContainer = SubViewportContainer.new()
	container.name = "ChurchScene"
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Revealed once the village build and its deferred batch settle.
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
		# The full-screen 3D is fill-bound on Android. The only moving content is
		# the idle avatar, so render it at a low steady rate instead of every frame.
		_church_idle_timer = Timer.new()
		_church_idle_timer.name = "ChurchIdleTimer"
		_church_idle_timer.wait_time = 0.2
		_church_idle_timer.timeout.connect(_on_church_idle_tick)
		viewport.add_child(_church_idle_timer)
		_church_idle_timer.start()

	var packed: PackedScene = load(VILLAGE_SCENE) as PackedScene
	if packed == null:
		push_error("ChurchKindnessPlay: %s could not be loaded." % VILLAGE_SCENE)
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


func _on_church_idle_tick() -> void:
	if _church_viewport == null or not is_instance_valid(_church_viewport):
		return
	if _church_scene == null or not _church_scene.is_visible_in_tree():
		_church_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	_church_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


# -----------------------------------------------------------------------------
# 20-step trail
# -----------------------------------------------------------------------------

## Twenty numbered garden stepping stones with a finish flag. `current` is the number of
## completed sentences, so 0 shows the first step as active and 20 shows the flag reached.
class KindnessTrail extends Control:
	var current: int = 0
	var completed: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 40.0 or r.size.y <= 18.0:
			return
		var count: int = 20
		var left: float = 6.0
		var right: float = r.size.x - 8.0
		var usable: float = maxf(1.0, right - left)
		var step: float = usable / float(count - 1)
		var y: float = r.size.y * 0.46
		var line_color: Color = Color(0.72, 0.52, 0.26, 0.80)
		var dash: float = maxf(6.0, step * 0.34)
		var x: float = left
		while x < right:
			draw_line(Vector2(x, y), Vector2(minf(x + dash, right), y),
				line_color, maxf(1.5, minf(3.0, step * 0.09)))
			x += dash * 2.0

		var radius: float = clampf(step * 0.30, 4.0, 9.0)
		var font: Font = get_theme_default_font()
		for i: int in count:
			var cx: float = left + step * float(i)
			var done: bool = i < current or completed
			var active: bool = i == current and not completed
			var fill: Color = Color(0.99, 0.96, 0.87)
			var edge: Color = Color(0.62, 0.52, 0.36)
			if done:
				fill = Color(0.42, 0.76, 0.36)
				edge = Color(0.20, 0.48, 0.18)
			elif active:
				fill = Color(1.0, 0.82, 0.30)
				edge = Color(0.72, 0.46, 0.08)
			draw_circle(Vector2(cx, y), radius + 2.0, Color(1.0, 0.99, 0.94))
			draw_circle(Vector2(cx, y), radius, fill)
			draw_arc(Vector2(cx, y), radius, 0.0, TAU, 18, edge, 2.0, true)
			if done:
				draw_line(Vector2(cx - radius * 0.42, y),
					Vector2(cx - radius * 0.10, y + radius * 0.34),
					Color(1.0, 1.0, 1.0), 2.0, true)
				draw_line(Vector2(cx - radius * 0.10, y + radius * 0.34),
					Vector2(cx + radius * 0.46, y - radius * 0.32),
					Color(1.0, 1.0, 1.0), 2.0, true)
			elif font != null and radius >= 6.0:
				var label: String = str(i + 1)
				var font_size: int = maxi(7, int(round(radius * 1.15)))
				var measured: Vector2 = font.get_string_size(
					label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
				draw_string(font, Vector2(cx - measured.x * 0.5,
					y + font_size * 0.34), label, HORIZONTAL_ALIGNMENT_LEFT,
					-1.0, font_size, Color(0.30, 0.20, 0.10))

		# Finish flag at the end of the trail.
		var flag_x: float = right + maxf(4.0, step * 0.24)
		var pole_top: float = y - radius * 2.2
		var pole_bottom: float = y + radius * 1.8
		draw_line(Vector2(flag_x, pole_bottom), Vector2(flag_x, pole_top),
			Color(0.42, 0.26, 0.14), maxf(2.0, radius * 0.28), true)
		var flag_w: float = maxf(10.0, radius * 1.7)
		var flag_h: float = maxf(7.0, radius * 1.15)
		draw_colored_polygon(PackedVector2Array([
			Vector2(flag_x, pole_top),
			Vector2(flag_x + flag_w, pole_top + flag_h * 0.5),
			Vector2(flag_x, pole_top + flag_h),
		]), Color(0.30, 0.66, 0.30))

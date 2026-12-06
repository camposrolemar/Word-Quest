class_name SafeRoadWordTrail
extends Control
## Session 2 - ROAD / Activity 1 LEARN: The Safe Road Word Trail.
##
## A village-road learning screen: five interactive word signposts along a safe pedestrian
## path, then two ten-item assessments. All content below is the client-supplied sequence;
## the existing Day 2 JSON is deliberately not modified because it belongs to the shipped
## WordTrailSession flow and its own tests.
##
## Results are stored additively in `GameState.word_trail["road_activity1_learn"]` so no
## Session 1 record and no existing Word Trail step record is overwritten.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WQType = preload("res://resources/ui/theme/WordQuestTypography.gd")
const StorybookBackdrop = preload("res://scripts/ui/components/road_storybook_backdrop.gd")

const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"

const ART_ROAD: Texture2D = preload("res://assets/art/locations/road.svg")
const ART_STAR: Texture2D = preload("res://assets/art/word_corner/clue_star.svg")
const ART_BOOK: Texture2D = preload("res://assets/art/word_corner/clue_book.svg")
const ART_ARROW: Texture2D = preload("res://assets/art/word_corner/clue_arrow.svg")
const ART_VILLAGERS: Texture2D = preload("res://assets/art/words/villagers.svg")
const ART_GUARDIANS: Texture2D = preload("res://assets/art/words/guardians.svg")

const TARGETS: Array[String] = ["we", "can", "help", "said", "and"]
const DESTINATION_TEXT: String = "DESTINATION: ROAD"
const TITLE_TEXT: String = "The Safe Road Word Trail"
const HOME_TEXT: String = "HOME"

const INTRO_STEPS: Array[String] = [
	"1. Look at the word signposts along the village road.",
	"2. Tap each signpost to hear the word.",
	"3. Read the word aloud or repeat it after the app.",
	"4. Practice all five target words: we, can, help, said, and and.",
	"5. Follow the progress path to see how many words you have practiced.",
	"6. Complete the activity and do your best to learn all five words.",
]
const REMINDER: String = (
	"Stay on the safe walking path while learning new words. Enjoy your word adventure!")
const CHALLENGE: String = (
	"Can you practice all five words and help Jeljan and her friends "
	+ "reach the finish line safely?")
const LEARN_INSTRUCTION: String = (
	"Look at the word signposts along the village road. Tap each signpost to hear the word. "
	+ "Read the word aloud or repeat it after the app.")
const PART1_INSTRUCTION: String = (
	"Listen to the word spoken by the app. Tap the matching word signpost from the two choices.")
const PART2_INSTRUCTION: String = (
	"Look at the word signposts. Tap the requested word and repeat it after the app.")
const COMPLETION_MESSAGE: String = (
	"Great job! Keep practicing your road words. You're ready to begin the Safe Road Word Trail!")

## Exact client Part 1 sequence and choice order.
const PART1: Array = [
	{"target": "we", "choices": ["we", "can"]},
	{"target": "can", "choices": ["help", "can"]},
	{"target": "help", "choices": ["help", "said"]},
	{"target": "said", "choices": ["and", "said"]},
	{"target": "and", "choices": ["and", "we"]},
	{"target": "can", "choices": ["can", "help"]},
	{"target": "we", "choices": ["said", "we"]},
	{"target": "and", "choices": ["and", "can"]},
	{"target": "said", "choices": ["said", "help"]},
	{"target": "help", "choices": ["we", "help"]},
]
## Exact client Part 2 sequence.
const PART2: Array[String] = [
	"we", "can", "help", "said", "and", "we", "help", "and", "can", "said",
]

## Meaningful picture cue per word: a group for "we", a star for "can", guardians for
## "help", a book for "said" and a joining arrow for "and".
const PICTURES: Dictionary = {
	"road": ART_ROAD,
	"we": ART_VILLAGERS, "can": ART_STAR, "help": ART_GUARDIANS,
	"said": ART_BOOK, "and": ART_ARROW,
}
const PICTURE_CAPTIONS: Dictionary = {
	"road": "safe village road",
	"we": "we are friends", "can": "I can do it!", "help": "helpers",
	"said": "said aloud", "and": "and",
}
## Distinct but harmonious wood-inspired sign faces, dark carved edges supplied by WQStyles.
const SIGNPOST_COLORS: Array[Color] = [
	Color(1.0, 0.75, 0.38), Color(0.55, 0.78, 0.95), Color(1.0, 0.57, 0.52),
	Color(0.60, 0.81, 0.52), Color(0.76, 0.62, 0.92),
]

const INK: Color = Color(0.18, 0.12, 0.07)
const CREAM: Color = Color(1.0, 0.98, 0.92)
const WOOD: Color = Color(0.66, 0.44, 0.24)
const WOOD_DARK: Color = Color(0.27, 0.15, 0.07)
const GREEN: Color = Color(0.20, 0.58, 0.30)
const RED: Color = Color(0.72, 0.26, 0.24)
const GOLD: Color = Color(1.0, 0.86, 0.40)
const CHOICE_COLOR: Color = Color(1.0, 0.96, 0.84)

## Test hooks.
static var suppress_navigation: bool = false

## Public state for regression tests.
var phase: String = "intro"
var practiced: Array[String] = []
var item_index: int = 0
## The client Progress Record is "Score: ____ / 10" for each 10-item part. Both part scores
## are kept separately; `score` is the accurate combined total used by the save record.
var part1_score: int = 0
var part2_score: int = 0
var score: int = 0
var missed: Array[String] = []
var answered: bool = false
var tried: bool = false
var completed: bool = false
var completion_recorded: bool = false
var practice_complete: bool = false
var hint_shown: bool = false
var home_press_count: int = 0
var next_press_count: int = 0
var last_audio_word: String = ""
var last_audio_ok: bool = false
var last_tapped: String = ""

var _status_label: Label = null
var _score_label: Label = null
var _practice_count_label: Label = null
var _hint_panel: PanelContainer = null
var _signposts: Array[Button] = []
var _choice_buttons: Array[Button] = []
var _markers: Array[Control] = []


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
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
	WordTrailAudio.stop()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_status_label = null
	_score_label = null
	_practice_count_label = null
	_hint_panel = null
	_signposts.clear()
	_choice_buttons.clear()
	_markers.clear()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	_clear()
	var size: Vector2 = _layout_size()
	UIKit.begin(size)

	# One shared illustrated storybook environment for the ROAD activity.
	var backdrop: Control = StorybookBackdrop.create()
	backdrop.name = "RoadStorybookBackdrop"
	add_child(backdrop)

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
	var side: float = clampf(UIKit.safe_inset(size.x, true), 12.0, 28.0)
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
	column.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	page.add_child(column)

	column.add_child(_build_header(phase == "intro"))
	column.add_child(_build_road_scene(phase == "intro"))
	if phase == "intro":
		pass
	elif phase == "complete":
		column.add_child(_build_completion())
	else:
		column.add_child(_build_question_panel())
		if phase == "signposts" and practice_complete:
			var continue_button: Button = _pill_button(
				"CONTINUE TO PRACTICE", true, Vector2(240.0, 48.0))
			continue_button.name = "ContinueButton"
			continue_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			continue_button.pressed.connect(_on_continue_pressed)
			column.add_child(continue_button)


# -----------------------------------------------------------------------------
# Header and road environment
# -----------------------------------------------------------------------------

func _build_header(include_intro: bool) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TopRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))

	# A real illustrated roadside signboard carries the destination and activity title.
	var sign: PanelContainer = PanelContainer.new()
	sign.name = "DestinationSign"
	sign.custom_minimum_size = Vector2(
		UIKit.px(_lv(360.0, 300.0, 240.0)), UIKit.px(_lv(104.0, 86.0, 72.0)))
	sign.add_theme_stylebox_override("panel", WQStyles.wooden_sign_compact())
	var sign_col: VBoxContainer = VBoxContainer.new()
	sign_col.alignment = BoxContainer.ALIGNMENT_CENTER
	sign_col.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	sign.add_child(sign_col)
	var dest: Label = UIKit.display_label(DESTINATION_TEXT, 14, Color(1.0, 0.94, 0.76))
	dest.name = "DestinationLabel"
	dest.add_theme_font_size_override("font_size", _fs(14, 15))
	dest.add_theme_color_override("font_outline_color", WOOD_DARK)
	dest.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(2.0)))))
	sign_col.add_child(dest)
	var title: Label = UIKit.display_label(TITLE_TEXT, 22, Color(1.0, 0.96, 0.80))
	title.name = "ActivityTitle"
	title.add_theme_font_size_override("font_size", _fs(22, 23))
	title.add_theme_color_override("font_outline_color", WOOD_DARK)
	title.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(3.0)))))
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sign_col.add_child(title)
	row.add_child(sign)

	if include_intro:
		var right: VBoxContainer = VBoxContainer.new()
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right.add_child(_build_intro())
		var home_row: HBoxContainer = HBoxContainer.new()
		home_row.alignment = BoxContainer.ALIGNMENT_END
		home_row.add_child(_home_button())
		right.add_child(home_row)
		row.add_child(right)
		return row

	var spacer: Control = Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var counter: PanelContainer = PanelContainer.new()
	counter.name = "PracticeCounter"
	counter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var cb: StyleBoxFlat = WQStyles.wooden()
	counter.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(54.0, 44.0, 38.0)))
	counter.add_theme_stylebox_override("panel", cb)
	var count: Label = UIKit.display_label(
		"Words Practiced: %d / %d" % [practiced.size(), TARGETS.size()], 15, Color(1.0, 0.96, 0.82))
	count.name = "PracticeCount"
	count.add_theme_font_size_override("font_size", _fs(15, 16))
	count.add_theme_color_override("font_outline_color", WOOD_DARK)
	count.add_theme_constant_override("outline_size", 1)
	_practice_count_label = count
	counter.add_child(count)
	row.add_child(counter)
	row.add_child(_home_button())
	return row


func _home_button() -> Button:
	var home: Button = _pill_button(HOME_TEXT, true, Vector2(120.0, 52.0))
	home.name = "HomeButton"
	home.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	home.icon = ArtLibrary.UI_ICON_HOME
	home.add_theme_constant_override("icon_max_width", int(round(UIKit.px(22.0))))
	home.add_theme_constant_override("h_separation", int(round(UIKit.px(6.0))))
	if _compact_landscape():
		home.custom_minimum_size = Vector2(
			maxf(UIKit.px(120.0), 104.0), maxf(UIKit.px(52.0), 44.0))
	home.pressed.connect(_on_home_pressed)
	return home


func _build_road_scene(show_intro: bool) -> Control:
	var scene: PanelContainer = PanelContainer.new()
	scene.name = "RoadScene"
	scene.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var holder_h: float = (_lv(300.0, 240.0, 200.0) if show_intro
		else _lv(214.0, 172.0, 144.0))
	scene.custom_minimum_size = Vector2(0.0, UIKit.px(holder_h + 16.0))
	var frame: StyleBoxFlat = WQStyles.card_soft()
	frame.bg_color = Color(1.0, 0.99, 0.94, 0.45)
	scene.add_theme_stylebox_override("panel", frame)

	var holder: Control = Control.new()
	holder.name = "RoadHolder"
	holder.custom_minimum_size = Vector2(0.0, UIKit.px(holder_h))
	scene.add_child(holder)
	# road.svg is a 256px square emblem, not a wide backdrop. Keep it at its natural aspect
	# on the left instead of cropping it across the whole panel.
	var road: TextureRect = TextureRect.new()
	road.name = "RoadBackdrop"
	road.texture = ART_ROAD
	road.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	road.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	road.mouse_filter = Control.MOUSE_FILTER_IGNORE
	road.set_anchors_preset(Control.PRESET_TOP_LEFT)
	road.offset_left = UIKit.px(8.0)
	road.offset_right = UIKit.px(8.0 + 96.0)
	road.offset_top = UIKit.px(6.0)
	road.offset_bottom = UIKit.px(6.0 + 96.0)
	holder.add_child(road)
	var road_note: Label = UIKit.display_label("SAFE VILLAGE ROAD", 12, Color(0.44, 0.28, 0.10))
	road_note.name = "RoadCaption"
	road_note.add_theme_font_size_override("font_size", _fs(12, 12))
	road_note.add_theme_constant_override("outline_size", 0)
	road_note.set_anchors_preset(Control.PRESET_TOP_LEFT)
	road_note.offset_left = UIKit.px(6.0)
	road_note.offset_right = UIKit.px(140.0)
	road_note.offset_top = UIKit.px(108.0)
	road_note.offset_bottom = UIKit.px(126.0)
	road_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(road_note)
	var path: WalkingPath = WalkingPath.new()
	path.name = "WalkingPath"
	UIKit.full_rect(path)
	holder.add_child(path)

	# Jeljan and her friends: existing approved character art along the safe path.
	var friend_ids: Array[String] = ["ana", "bino", "carlo", "daisy"]
	var friend_w: float = _lv(82.0, 64.0, 52.0)
	for index: int in friend_ids.size():
		var ground: GroundShadow = GroundShadow.new()
		ground.name = "Shadow_%s" % friend_ids[index]
		ground.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		ground.offset_left = UIKit.px(float(index) * 84.0 + 60.0)
		ground.offset_right = UIKit.px(float(index) * 84.0 + 60.0 + friend_w)
		ground.offset_top = -UIKit.px(42.0)
		ground.offset_bottom = -UIKit.px(32.0)
		holder.add_child(ground)
		var friend: TextureRect = ArtLibrary.sprite(
			ArtLibrary.character(friend_ids[index]),
			Vector2(UIKit.px(friend_w), UIKit.px(friend_w)))
		friend.name = "Friend_%s" % friend_ids[index]
		friend.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		friend.offset_left = UIKit.px(float(index) * 84.0 + 60.0)
		friend.offset_right = UIKit.px(float(index) * 84.0 + 60.0 + friend_w)
		friend.offset_top = -UIKit.px(friend_w + 36.0)
		friend.offset_bottom = -UIKit.px(36.0)
		holder.add_child(friend)

	_signposts.clear()
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "SignpostRow"
	row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	row.offset_left = UIKit.px(6.0)
	row.offset_right = -UIKit.px(6.0)
	var signs_top: float = (_lv(66.0, 54.0, 44.0) if show_intro
		else _lv(34.0, 28.0, 22.0))
	row.offset_top = UIKit.px(signs_top)
	row.offset_bottom = UIKit.px(signs_top + _lv(134.0, 108.0, 88.0))
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(14.0, 8.0, 4.0)))))
	holder.add_child(row)
	for index: int in TARGETS.size():
		var mount: Control = Control.new()
		mount.name = "SignpostMount_%s" % TARGETS[index]
		mount.custom_minimum_size = Vector2(
			UIKit.px(_lv(150.0, 116.0, 92.0)),
			UIKit.px(_lv(134.0, 108.0, 88.0)))
		var post: SignpostPost = SignpostPost.new()
		post.name = "Post_%s" % TARGETS[index]
		UIKit.full_rect(post)
		mount.add_child(post)
		var button: Button = _signpost_button(TARGETS[index], index)
		button.set_anchors_preset(Control.PRESET_TOP_WIDE)
		button.offset_top = 0.0
		button.offset_bottom = -UIKit.px(_lv(44.0, 36.0, 30.0))
		mount.add_child(button)
		row.add_child(mount)
		_signposts.append(button)

	# Picture cues are practice-only: they support meaning during the walk but must not
	# reveal an answer during either assessment.
	var cue_row: HBoxContainer = HBoxContainer.new()
	cue_row.name = "PracticeCues"
	cue_row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	cue_row.offset_left = UIKit.px(6.0)
	cue_row.offset_right = -UIKit.px(6.0)
	cue_row.offset_top = UIKit.px(holder_h - _lv(96.0, 78.0, 64.0))
	cue_row.offset_bottom = UIKit.px(holder_h - _lv(64.0, 52.0, 42.0))
	cue_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cue_row.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(14.0, 8.0, 4.0)))))
	cue_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cue_row.visible = (phase == "signposts")
	holder.add_child(cue_row)
	for word: String in TARGETS:
		var slot: CenterContainer = CenterContainer.new()
		slot.custom_minimum_size = Vector2(
			UIKit.px(_lv(150.0, 116.0, 92.0)), 0.0)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cue: TextureRect = ArtLibrary.sprite(
			PICTURES.get(word, ART_ROAD) as Texture2D,
			Vector2(UIKit.px(_lv(30.0, 24.0, 20.0)), UIKit.px(_lv(30.0, 24.0, 20.0))))
		cue.name = "PracticePicture_%s" % word
		slot.add_child(cue)
		cue_row.add_child(slot)

	_markers.clear()
	var trail_line: ProgressLine = ProgressLine.new()
	trail_line.name = "ProgressLine"
	trail_line.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	trail_line.offset_left = UIKit.px(6.0)
	trail_line.offset_right = -UIKit.px(6.0)
	trail_line.offset_top = -UIKit.px(_lv(66.0, 54.0, 44.0))
	trail_line.offset_bottom = -UIKit.px(2.0)
	holder.add_child(trail_line)
	var progress_row: HBoxContainer = HBoxContainer.new()
	progress_row.name = "ProgressPath"
	progress_row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	progress_row.offset_left = UIKit.px(6.0)
	progress_row.offset_right = -UIKit.px(6.0)
	progress_row.offset_top = -UIKit.px(_lv(66.0, 54.0, 44.0))
	progress_row.offset_bottom = -UIKit.px(2.0)
	progress_row.alignment = BoxContainer.ALIGNMENT_CENTER
	progress_row.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(10.0, 6.0, 3.0)))))
	holder.add_child(progress_row)
	for index: int in TARGETS.size():
		var marker: ProgressNode = ProgressNode.new()
		marker.name = "ProgressMarker_%s" % TARGETS[index]
		marker.word = TARGETS[index]
		marker.step = index + 1
		marker.practiced = practiced.has(TARGETS[index])
		marker.set_meta("word", TARGETS[index])
		marker.set_meta("practiced", marker.practiced)
		marker.custom_minimum_size = Vector2(
			UIKit.px(_lv(88.0, 72.0, 58.0)), UIKit.px(_lv(56.0, 46.0, 38.0)))
		_style_marker(marker, marker.practiced)
		progress_row.add_child(marker)
		_markers.append(marker)
	return scene


func _style_marker(marker: Control, is_practiced: bool) -> void:
	if marker == null or not is_instance_valid(marker):
		return
	marker.set_meta("practiced", is_practiced)
	if marker is ProgressNode:
		(marker as ProgressNode).practiced = is_practiced
		marker.queue_redraw()
	else:
		var box: StyleBoxFlat = WQStyles.marker(is_practiced)
		box.corner_radius_top_left = 16
		box.corner_radius_top_right = 16
		box.corner_radius_bottom_left = 16
		box.corner_radius_bottom_right = 16
		marker.add_theme_stylebox_override("panel", box)


func _signpost_button(word: String, index: int) -> Button:
	var node: Button = Button.new()
	node.name = "Signpost_%s" % word
	node.text = word
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.icon = ArtLibrary.UI_ACTIVITY_SOUND
	node.add_theme_constant_override("icon_max_width", int(round(UIKit.px(20.0))))
	node.add_theme_constant_override("h_separation", int(round(UIKit.px(5.0))))
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(_lv(150.0, 116.0, 92.0)), 80.0),
		maxf(UIKit.px(_lv(76.0, 58.0, 46.0)), 44.0))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override(
		"font_size", _fs(WQType.SIGNPOST, WQType.SIGNPOST + 1))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color"]:
		node.add_theme_color_override(state, INK)
	node.set_meta("signpost_index", index)
	_style_signpost(node, practiced.has(word))
	node.pressed.connect(_on_signpost_pressed.bind(word, node))
	return node


func _style_signpost(button: Button, is_practiced: bool) -> void:
	if button == null or not is_instance_valid(button):
		return
	var index: int = int(button.get_meta("signpost_index", 0))
	var fill: Color = SIGNPOST_COLORS[index % SIGNPOST_COLORS.size()]
	var normal_state: String = "practiced" if is_practiced else "normal"
	var normal: StyleBoxFlat = WQStyles.signpost(fill, normal_state)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", WQStyles.signpost(fill, "hover"))
	button.add_theme_stylebox_override("pressed", WQStyles.signpost(fill, "pressed"))
	button.add_theme_stylebox_override("hover_pressed", WQStyles.signpost(fill, "pressed"))
	button.add_theme_stylebox_override("disabled", WQStyles.signpost(fill, "disabled"))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _signpost_box(fill: Color, _edge: Color) -> StyleBoxFlat:
	return WQStyles.signpost(fill)


# -----------------------------------------------------------------------------
# Intro, question panels and completion
# -----------------------------------------------------------------------------

func _build_intro() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "IntroPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var box: StyleBoxFlat = WQStyles.instruction()
	box.border_color = Color(0.20, 0.58, 0.30)
	panel.add_theme_stylebox_override("panel", box)
	var grid: HBoxContainer = HBoxContainer.new()
	grid.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))
	panel.add_child(grid)
	var steps: VBoxContainer = VBoxContainer.new()
	steps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	steps.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	grid.add_child(steps)
	for step: String in INTRO_STEPS:
		steps.add_child(_body(step, 16, INK, "IntroStep"))
	var notes: VBoxContainer = VBoxContainer.new()
	notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	grid.add_child(notes)
	notes.add_child(_body(REMINDER, 16, Color(0.72, 0.26, 0.24), "ReminderText", true))
	notes.add_child(_body(CHALLENGE, 17, Color(0.24, 0.48, 0.24), "ChallengeText", true))
	var start: Button = _pill_button("START LEARNING", true, Vector2(190.0, 52.0))
	start.name = "StartButton"
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.pressed.connect(_on_start_pressed)
	notes.add_child(start)
	return panel


func _build_question_panel() -> Control:
	if phase == "signposts":
		var guide: PanelContainer = PanelContainer.new()
		guide.name = "QuestionPanel"
		guide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var guid_box: StyleBoxFlat = WQStyles.instruction()
		guid_box.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
		guid_box.border_color = Color(0.84, 0.60, 0.28)
		guid_box.content_margin_left = UIKit.px(12.0)
		guid_box.content_margin_right = UIKit.px(12.0)
		guid_box.content_margin_top = UIKit.px(7.0)
		guid_box.content_margin_bottom = UIKit.px(7.0)
		guide.add_theme_stylebox_override("panel", guid_box)
		var guide_col: VBoxContainer = VBoxContainer.new()
		guide_col.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
		guide.add_child(guide_col)
		guide_col.add_child(_body("Tap each signpost and say the word aloud.", 17,
			Color(0.34, 0.18, 0.07), "InstructionText", true))
		_status_label = UIKit.body_medium_label("", 15, true, true)
		_status_label.name = "AudioStatus"
		_status_label.add_theme_font_size_override("font_size", _fs(15, 16))
		_status_label.add_theme_color_override("font_color", Color(0.36, 0.22, 0.07))
		_status_label.add_theme_constant_override("outline_size", 0)
		guide_col.add_child(_status_label)
		return guide

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "QuestionPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var box: StyleBoxFlat = WQStyles.instruction()
	box.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	box.border_color = Color(0.84, 0.60, 0.28)
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(5.0)
	box.content_margin_bottom = UIKit.px(5.0)
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	panel.add_child(column)
	var progress_row: HBoxContainer = HBoxContainer.new()
	progress_row.name = "ProgressRow"
	progress_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var progress: Label = UIKit.display_label(_progress_text(), 17, Color(0.36, 0.24, 0.10))
	progress.name = "ProgressText"
	progress.add_theme_font_size_override("font_size", _fs(17, 18))
	progress.add_theme_constant_override("outline_size", 0)
	progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_row.add_child(progress)
	var score: Label = UIKit.display_label(
		"Score: %d / %d" % [_part_score(), PART1.size()], 17, Color(0.42, 0.28, 0.08))
	score.name = "ScoreCount"
	score.add_theme_font_size_override("font_size", _fs(17, 18))
	score.add_theme_constant_override("outline_size", 0)
	_score_label = score
	progress_row.add_child(score)
	column.add_child(progress_row)

	var request: Label = UIKit.display_label(_request_text(), 23, Color(0.34, 0.18, 0.07))
	request.name = "RequestedWord"
	request.add_theme_font_size_override("font_size", _fs(23, 24))
	request.add_theme_constant_override("outline_size", 0)
	request.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	request.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(request)
	column.add_child(_body(
		PART1_INSTRUCTION if phase == "part1" else PART2_INSTRUCTION,
		14, Color(0.40, 0.26, 0.12), "InstructionText", true))

	var body: HBoxContainer = HBoxContainer.new()
	body.name = "QuestionBody"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(body)
	var clue: PanelContainer = PanelContainer.new()
	clue.name = "PictureCluePanel"
	var clue_box: StyleBoxFlat = WQStyles.card_soft()
	clue.add_theme_stylebox_override("panel", clue_box)
	var clue_col: VBoxContainer = VBoxContainer.new()
	clue_col.alignment = BoxContainer.ALIGNMENT_CENTER
	clue.add_child(clue_col)
	# Assessments use a neutral road picture; word-specific picture cues stay in the
	# practice phase so they never give away an answer.
	var key: String = "road"
	var clue_px: float = _lv(78.0, 62.0, 52.0)
	var image: TextureRect = ArtLibrary.sprite(
		PICTURES.get(key, ART_VILLAGERS) as Texture2D,
		Vector2(UIKit.px(clue_px), UIKit.px(clue_px)))
	image.name = "PictureClue"
	image.set_meta("picture_key", key)
	image.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	clue_col.add_child(image)
	var caption: Label = UIKit.body_medium_label(
		str(PICTURE_CAPTIONS.get(key, "safe village road")), 13, true)
	caption.add_theme_font_size_override("font_size", _fs(13, 14))
	caption.add_theme_color_override("font_color", INK)
	caption.add_theme_constant_override("outline_size", 0)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clue_col.add_child(caption)
	body.add_child(clue)

	var right: VBoxContainer = VBoxContainer.new()
	right.name = "AnswerColumn"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	body.add_child(right)
	var controls: HBoxContainer = HBoxContainer.new()
	controls.name = "ControlsRow"
	controls.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	right.add_child(controls)
	var listen: Button = _pill_button("LISTEN", true, Vector2(140.0, 50.0))
	listen.name = "ListenButton"
	listen.icon = ArtLibrary.UI_ACTIVITY_SOUND
	listen.add_theme_constant_override("icon_max_width", int(round(UIKit.px(20.0))))
	listen.add_theme_constant_override("h_separation", int(round(UIKit.px(6.0))))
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

	var hint_reserve: Control = Control.new()
	hint_reserve.name = "HintReserve"
	hint_reserve.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(30.0), 26.0))
	hint_reserve.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_reserve.visible = not hint_shown
	right.add_child(hint_reserve)
	_hint_panel = _build_hint_panel()
	_hint_panel.visible = hint_shown
	right.add_child(_hint_panel)

	_choice_buttons.clear()
	if phase == "part1":
		var choice_row: HBoxContainer = HBoxContainer.new()
		choice_row.name = "ChoiceRow"
		choice_row.alignment = BoxContainer.ALIGNMENT_CENTER
		choice_row.add_theme_constant_override("separation", int(
			round(UIKit.px(_lv(14.0, 8.0, 4.0)))))
		right.add_child(choice_row)
		for choice: String in (PART1[_item()]["choices"] as Array):
			var button: Button = _choice_button(choice)
			button.pressed.connect(_on_choice_pressed.bind(choice, button))
			choice_row.add_child(button)
			_choice_buttons.append(button)
	else:
		# Part 2 reuses the single authoritative signpost row on the road scene. There are
		# never two sets of identically named signposts, and feedback paints the real choice.
		_choice_buttons.clear()
		for button: Button in _signposts:
			_choice_buttons.append(button)

	var action: HBoxContainer = HBoxContainer.new()
	action.name = "ActionRegion"
	action.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(46.0), 44.0))
	action.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	right.add_child(action)
	var feedback: PanelContainer = PanelContainer.new()
	feedback.name = "FeedbackPanel"
	feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feedback.size_flags_vertical = Control.SIZE_EXPAND_FILL
	feedback.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	action.add_child(feedback)
	var next: Button = _pill_button("NEXT", true, Vector2(120.0, 48.0))
	next.name = "NextButton"
	next.visible = false
	next.custom_minimum_size = Vector2(
		maxf(UIKit.px(120.0), 100.0), maxf(UIKit.px(48.0), 44.0))
	next.pressed.connect(_on_next_pressed)
	action.add_child(next)
	return panel


func _build_completion() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CompletionPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel.add_theme_stylebox_override("panel", WQStyles.card_elevated())
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	panel.add_child(column)
	var heading: Label = UIKit.display_label("Word Trail Complete!", 24, GREEN)
	heading.name = "CompletionTitle"
	heading.add_theme_font_size_override("font_size", _fs(24, 25))
	heading.add_theme_constant_override("outline_size", 0)
	column.add_child(heading)
	var total: Label = UIKit.display_label(
		"Score: %d / %d" % [part1_score, PART1.size()], 21, INK)
	total.name = "CompletionScore"
	total.add_theme_font_size_override("font_size", _fs(21, 22))
	total.add_theme_constant_override("outline_size", 0)
	column.add_child(total)
	var total2: Label = UIKit.body_medium_label(
		"Part 2 Score: %d / %d" % [part2_score, PART2.size()], 15, true)
	total2.name = "CompletionScorePart2"
	total2.add_theme_font_size_override("font_size", _fs(15, 16))
	total2.add_theme_constant_override("outline_size", 0)
	column.add_child(total2)
	var overall: Label = UIKit.body_medium_label(
		"Total score: %d / %d" % [score, PART1.size() + PART2.size()], 15, true)
	overall.name = "CompletionTotal"
	overall.add_theme_font_size_override("font_size", _fs(15, 16))
	overall.add_theme_constant_override("outline_size", 0)
	column.add_child(overall)
	var practiced_label: Label = UIKit.body_medium_label(
		"Words Practiced: %d / %d" % [practiced.size(), TARGETS.size()], 15, true)
	practiced_label.name = "CompletionPracticed"
	practiced_label.add_theme_font_size_override("font_size", _fs(15, 16))
	practiced_label.add_theme_constant_override("outline_size", 0)
	column.add_child(practiced_label)
	var missed_text: String = ", ".join(missed) if not missed.is_empty() else "none"
	var review: Label = UIKit.body_medium_label(
		"Words to practice: %s" % missed_text, 15, true, true)
	review.name = "MissedReview"
	review.add_theme_font_size_override("font_size", _fs(15, 16))
	review.add_theme_color_override("font_color", Color(0.45, 0.24, 0.10))
	review.add_theme_constant_override("outline_size", 0)
	column.add_child(review)
	column.add_child(_body(COMPLETION_MESSAGE, 15, Color(0.24, 0.48, 0.24), "CompletionMessage", true))
	var back: Button = _pill_button("BACK TO ROAD", true, Vector2(200.0, 50.0))
	back.name = "BackToRoad"
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_on_home_pressed)
	column.add_child(back)
	return panel


func _build_hint_panel() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "HintPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(30.0), 26.0))
	var hint_box: StyleBoxFlat = WQStyles.card_soft()
	hint_box.bg_color = GOLD
	hint_box.border_color = Color(0.80, 0.52, 0.10)
	hint_box.content_margin_left = 6.0
	hint_box.content_margin_right = 6.0
	hint_box.content_margin_top = 2.0
	hint_box.content_margin_bottom = 2.0
	panel.add_theme_stylebox_override("panel", hint_box)
	var text: Label = UIKit.body_medium_label(_hint_text(), 13, true, true)
	text.name = "HintText"
	text.add_theme_font_size_override("font_size", _fs(13, 14))
	text.add_theme_color_override("font_color", Color(0.36, 0.22, 0.07))
	text.add_theme_constant_override("outline_size", 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(text)
	return panel


func _hint_text() -> String:
	if phase == "part1":
		return "Listen to the word. Look at the two signs. Tap the one you hear."
	return "Look at the five signposts. Tap the word the app asks for, then say it aloud."


# -----------------------------------------------------------------------------
# Gameplay
# -----------------------------------------------------------------------------

func _item() -> int:
	return clampi(item_index, 0, PART1.size() - 1)


func _expected_word() -> String:
	if phase == "part1":
		return str(PART1[_item()]["target"])
	if phase == "part2":
		return PART2[_item()]
	return ""


func _part_score() -> int:
	return part1_score if phase == "part1" else part2_score


func _progress_text() -> String:
	var total: int = PART1.size()
	if phase == "signposts":
		return "Practice the Words"
	return "%s - Item %d of %d" % [
		"Part 1" if phase == "part1" else "Part 2", item_index + 1, total]


func _request_text() -> String:
	if phase == "part1":
		# The word is spoken, not printed: printing it would remove the listening task.
		return "Tap the word you heard."
	return "Find the word: %s" % _expected_word()


func _normalise(value: String) -> String:
	return value.strip_edges().to_lower().trim_suffix(".").trim_suffix(",")


func _record_miss(word: String) -> void:
	var normalised: String = _normalise(word)
	for existing: String in missed:
		if _normalise(existing) == normalised:
			return
	missed.append(normalised)


func _play_word(word: String) -> void:
	WordTrailAudio.stop()
	last_audio_word = word
	last_audio_ok = WordTrailAudio.speak_word(word)
	if _status_label != null and is_instance_valid(_status_label):
		_status_label.text = ("Listen carefully and repeat '%s' aloud!" % word
			if last_audio_ok else "No voice for '%s' yet - read it aloud yourself." % word)


func _on_start_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	phase = "signposts"
	_rebuild()


func _on_signpost_pressed(word: String, button: Button) -> void:
	last_tapped = word
	if phase == "signposts":
		if not practiced.has(word):
			practiced.append(word)
			_style_signpost(button, true)
			_refresh_progress()
			if _practice_count_label != null and is_instance_valid(_practice_count_label):
				_practice_count_label.text = "Words Practiced: %d / %d" % [
					practiced.size(), TARGETS.size()]
		_play_word(word)
		if practiced.size() >= TARGETS.size() and not practice_complete:
			practice_complete = true
			_rebuild()
		return
	if phase == "part2":
		_play_word(word)
		_on_choice_pressed(word, button)


func _refresh_progress() -> void:
	for marker: Control in _markers:
		_style_marker(marker, practiced.has(str(marker.get_meta("word", ""))))


func _on_continue_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	phase = "part1"
	item_index = 0
	answered = false
	tried = false
	hint_shown = false
	_rebuild()


func _on_hint_pressed() -> void:
	if completed:
		return
	hint_shown = not hint_shown
	if _hint_panel != null and is_instance_valid(_hint_panel):
		_hint_panel.visible = hint_shown
	var reserve: Control = find_child("HintReserve", true, false) as Control
	if reserve != null:
		reserve.visible = not hint_shown


func _on_listen_pressed() -> void:
	if completed:
		return
	_play_word(_expected_word())


func _on_choice_pressed(choice: String, chosen: Button) -> void:
	if answered or completed:
		return
	var expected: String = _expected_word()
	last_tapped = choice
	answered = true
	var correct: bool = _normalise(choice) == _normalise(expected)
	for button: Button in _choice_buttons:
		_set_choice_state(button, "normal")
	if correct:
		score += 1
		if phase == "part1":
			part1_score += 1
		else:
			part2_score += 1
		if _score_label != null and is_instance_valid(_score_label):
			_score_label.text = "Score: %d / %d" % [_part_score(), PART1.size()]
		_set_choice_state(chosen, "correct")
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_show_feedback("Great job! Correct answer!", true)
		_reveal_next()
	else:
		tried = true
		_record_miss(expected)
		_set_choice_state(chosen, "wrong")
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_show_feedback("Try again! Listen carefully.", false)
		answered = false


func _set_choice_state(button: Button, state: String) -> void:
	if button == null or not is_instance_valid(button):
		return
	if button.name.begins_with("Signpost_"):
		# Part 2 answers ARE the road signposts, so keep their wooden identity and only
		# change the accent colour for feedback.
		_style_signpost(button, practiced.has(button.text) or state == "correct")
		if state == "correct" or state == "wrong":
			var index: int = int(button.get_meta("signpost_index", 0))
			var face: Color = SIGNPOST_COLORS[index % SIGNPOST_COLORS.size()]
			var box: StyleBoxFlat = WQStyles.signpost(face, state)
			for state_name: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
				button.add_theme_stylebox_override(state_name, box.duplicate())
		return
	var fill: Color = CHOICE_COLOR
	var edge: Color = Color(0.72, 0.48, 0.22)
	if state == "correct":
		fill = Color(0.84, 0.96, 0.87)
		edge = GREEN
	elif state == "wrong":
		fill = Color(1.0, 0.82, 0.85)
		edge = RED
	var normal: StyleBoxFlat = _choice_box(fill, edge)
	for state_name: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(state_name, normal.duplicate())
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _choice_box(fill: Color, edge: Color) -> StyleBoxFlat:
	return WQStyles.answer(fill, edge)


func _choice_button(text: String) -> Button:
	var node: Button = Button.new()
	node.name = "Choice_%s" % text
	node.text = text
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(_lv(132.0, 104.0, 86.0)), 72.0),
		maxf(UIKit.px(_lv(60.0, 48.0, 44.0)), 44.0))
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override(
		"font_size", _fs(WQType.SIGNPOST, WQType.SIGNPOST + 1))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color"]:
		node.add_theme_color_override(state, INK)
	_set_choice_state(node, "normal")
	return node


func _show_feedback(message: String, success: bool) -> void:
	var panel: PanelContainer = find_child("FeedbackPanel", true, false) as PanelContainer
	if panel == null:
		return
	for child: Node in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	panel.add_theme_stylebox_override("panel", WQStyles.feedback(success))
	var label: Label = UIKit.body_medium_label(message, 15, true, true)
	label.name = "Feedback"
	label.add_theme_font_size_override("font_size", _fs(15, 16))
	label.add_theme_color_override("font_color", GREEN if success else RED)
	label.add_theme_constant_override("outline_size", 0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(label)


func _reveal_next() -> void:
	var next: Button = find_child("NextButton", true, false) as Button
	if next != null:
		next.visible = true


func _on_next_pressed() -> void:
	next_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	item_index += 1
	answered = false
	tried = false
	hint_shown = false
	if phase == "part1" and item_index >= PART1.size():
		phase = "part2"
		item_index = 0
	elif phase == "part2" and item_index >= PART2.size():
		_finish()
		return
	_rebuild()


func _finish() -> void:
	completed = true
	phase = "complete"
	if not completion_recorded:
		completion_recorded = true
		var d: Dictionary = GameState.word_trail.duplicate(true)
		d["road_activity1_learn"] = {
			"score": score,
			"part1_score": part1_score,
			"part2_score": part2_score,
			"total": PART1.size() + PART2.size(),
			"missed": missed.duplicate(),
			"practiced": practiced.duplicate(),
			"completed": true,
		}
		GameState.word_trail = d
		# The canonical record is what every hub card, progress view and Daily Task gate reads.
		# Without it the additive key above saved the result where nothing looks, so LEARN read
		# as unplayed as soon as the learner came back to the Road hub.
		GameState.record_word_trail_step(
			"road", "step1", score, PART1.size() + PART2.size(), missed.duplicate())
		GameState.save_progress()
		Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
	_rebuild()


func _on_home_pressed() -> void:
	home_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if suppress_navigation:
		return
	GameState.active_session_id = "road"
	SceneRouter.goto_scene_faded(WORD_TRAIL_SCENE)


# -----------------------------------------------------------------------------
# Helpers
# -----------------------------------------------------------------------------

func _body(text: String, size: int, colour: Color, node_name: String, wrap: bool = false) -> Label:
	var label: Label = UIKit.body_medium_label(text, size, true, wrap)
	label.name = node_name
	label.add_theme_font_size_override("font_size", _fs(size, size + 1))
	label.add_theme_color_override("font_color", colour)
	label.add_theme_constant_override("outline_size", 0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _flat_box(fill: Color, radius: int) -> StyleBoxFlat:
	return WQStyles.flat(fill, radius)


func _pill_button(text: String, primary: bool, min_size: Vector2) -> Button:
	var node: Button = Button.new()
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(min_size.x), UIKit.px(88.0)),
		maxf(UIKit.px(min_size.y), 44.0))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override(
		"font_size", _fs(WQType.BUTTON - 1, WQType.BUTTON))
	var ink: Color = CREAM if primary else INK
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, ink)
	var kind: String = "primary" if primary else "secondary"
	node.add_theme_stylebox_override("normal", WQStyles.button(kind))
	node.add_theme_stylebox_override("hover", WQStyles.button(kind, "hover"))
	node.add_theme_stylebox_override("focus", WQStyles.button(kind, "focus"))
	node.add_theme_stylebox_override("pressed", WQStyles.button(kind, "pressed"))
	node.add_theme_stylebox_override("hover_pressed", WQStyles.button(kind, "pressed"))
	node.add_theme_stylebox_override("disabled", WQStyles.button("disabled"))
	return node


func _hint_button() -> Button:
	var node: Button = _pill_button("HINT", false, Vector2(110.0, 50.0))
	node.name = "HintButton"
	node.icon = ArtLibrary.UI_ICON_TASK
	node.add_theme_constant_override("icon_max_width", int(round(UIKit.px(18.0))))
	node.add_theme_constant_override("h_separation", int(round(UIKit.px(5.0))))
	node.add_theme_stylebox_override("normal", WQStyles.button("hint"))
	node.add_theme_stylebox_override("hover", WQStyles.button("hint", "hover"))
	node.add_theme_stylebox_override("focus", WQStyles.button("hint", "focus"))
	node.add_theme_stylebox_override("pressed", WQStyles.button("hint", "pressed"))
	node.add_theme_stylebox_override("hover_pressed", WQStyles.button("hint", "pressed"))
	node.add_theme_stylebox_override("disabled", WQStyles.button("disabled"))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, Color(0.42, 0.24, 0.04))
	return node


## Painted safe walking path beneath the signposts and companions.
class WalkingPath extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 1.0 or r.size.y <= 1.0:
			return
		var y: float = r.size.y * 0.78
		var h: float = r.size.y * 0.18
		draw_rect(Rect2(0.0, y, r.size.x, h), Color(1.0, 0.93, 0.76, 0.92))
		draw_line(Vector2(0.0, y), Vector2(r.size.x, y), Color(0.78, 0.55, 0.26), 2.0)
		draw_line(Vector2(0.0, y + h), Vector2(r.size.x, y + h), Color(0.78, 0.55, 0.26), 2.0)
		var step: float = maxf(18.0, UIKit.px(26.0))
		var x: float = step * 0.5
		while x < r.size.x - step * 0.5:
			draw_line(Vector2(x, y + h * 0.5), Vector2(x + step * 0.45, y + h * 0.5),
				Color(0.86, 0.62, 0.28, 0.75), maxf(1.0, UIKit.px(2.0)))
			x += step


## Soft contact shadow that grounds each learner on the safe path.
class GroundShadow extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 1.0 or r.size.y <= 1.0:
			return
		var points: PackedVector2Array = PackedVector2Array()
		for index: int in 16:
			var angle: float = TAU * float(index) / 16.0
			points.append(r.get_center() + Vector2(
				cos(angle) * r.size.x * 0.5, sin(angle) * r.size.y * 0.5))
		draw_colored_polygon(points, Color(0.28, 0.22, 0.12, 0.22))


## Dashed trail connecting the five progress markers.
class ProgressLine extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 1.0 or r.size.y <= 1.0:
			return
		var y: float = r.size.y * 0.42
		var step: float = maxf(12.0, UIKit.px(18.0))
		var x: float = 0.0
		while x < r.size.x:
			draw_line(Vector2(x, y), Vector2(minf(x + step * 0.55, r.size.x), y),
				Color(0.78, 0.56, 0.28, 0.85), maxf(2.0, UIKit.px(3.0)))
			x += step


## Wooden post beneath a word signboard, partially hidden by the board itself.
class SignpostPost extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 1.0 or r.size.y <= 1.0:
			return
		# A dark plate behind the board gives it thickness; the post tapers slightly.
		var board: Rect2 = Rect2(r.size.x * 0.03, 0.0, r.size.x * 0.94, r.size.y * 0.68)
		var plate: Rect2 = board.grow(2.0)
		plate.position.y += 2.0
		draw_rect(plate, Color(0.32, 0.19, 0.08, 0.28))
		var w: float = r.size.x * 0.13
		var x: float = r.get_center().x - w * 0.5
		draw_rect(Rect2(x, r.size.y * 0.24, w, r.size.y * 0.76), Color(0.50, 0.31, 0.14))
		draw_rect(Rect2(x + w * 0.16, r.size.y * 0.24, w * 0.26, r.size.y * 0.76),
			Color(0.74, 0.52, 0.28, 0.70))
		draw_rect(Rect2(x - w * 0.35, r.size.y * 0.86, w * 1.7, w * 0.35),
			Color(0.42, 0.25, 0.10, 0.45))


## Circular numbered marker on the illustrated progress trail.
class ProgressNode extends Control:
	var word: String = ""
	var step: int = 1
	var practiced: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 1.0 or r.size.y <= 1.0:
			return
		var colours: Array[Color] = [
			Color(1.0, 0.75, 0.38), Color(0.55, 0.78, 0.95), Color(1.0, 0.57, 0.52),
			Color(0.60, 0.81, 0.52), Color(0.76, 0.62, 0.92)]
		var fill: Color = colours[(step - 1) % colours.size()]
		if practiced:
			fill = Color(0.36, 0.70, 0.36)
		var centre: Vector2 = Vector2(r.size.x * 0.5, r.size.y * 0.42)
		var radius: float = minf(r.size.x, r.size.y) * 0.34
		draw_circle(centre, radius + 2.0, Color(1.0, 0.98, 0.92))
		draw_circle(centre, radius, fill)
		draw_arc(centre, radius, 0.0, TAU, 20, Color(0.38, 0.23, 0.10), 2.0, true)
		var font: Font = UIKit.font_display_face()
		if font != null:
			var fs: int = 13
			var measured: Vector2 = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs)
			draw_string(font, Vector2(centre.x - measured.x * 0.5, centre.y + fs * 0.34),
				word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, Color(0.18, 0.12, 0.07))
			var num: String = str(step)
			var nm: Vector2 = font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11)
			draw_string(font, Vector2(r.size.x * 0.5 - nm.x * 0.5, r.size.y - 4.0),
				num, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, Color(0.38, 0.23, 0.10))

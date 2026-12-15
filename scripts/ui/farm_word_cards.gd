class_name FarmWordCards
extends Control
## FARM / Activity 1 - LEARN: The Helpful Farm Mission.
##
## The dedicated Farm LEARN screen, opened from the Farm hub's LEARN card. It
## walks the learner through the exact 20-item Farm word-card sequence from
## `data/sessions/day_5_farm.json` (step1), one word and one meaningful farm
## sentence at a time:
##
##   * the large word card and the speaker button both speak the word;
##   * the five target cards (we, can, help, they, are) are always on the farm,
##     and the card that matches the item is highlighted;
##   * tapping a target card speaks it and shows one of its farm sentences;
##   * items 1-10 carry a full picture clue, items 11-20 put the clue away so
##     the printed word has to carry the reading (the source's round two);
##   * NEXT moves through all 20 items and a child-friendly completion card
##     closes the mission. There is no wrong-answer penalty: this is LEARN.
##
## Completion records through the existing convention only:
##   GameState.record_word_trail_step("farm", "step1", 20, 20, [])
## It deliberately never calls record_attempt(), so finishing LEARN cannot
## award stars, unlock another Farm activity or open the next location.
##
## Content is data, not code: every word, sentence and picture-clue flag comes
## from the session JSON. The screen only decides how to present it.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const Session1Audio = preload("res://scripts/ui/session1_audio.gd")
const FARM_BACKDROP = preload("res://scripts/ui/components/farm_storybook_backdrop.gd")
const FARM_CLUE = preload("res://scripts/ui/components/farm_clue_picture.gd")

const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"

const LOCATION_ID: String = "farm"
const STEP_ID: String = "step1"
const TOTAL_ITEMS: int = 20
const SESSION_TEXT: String = "SESSION 6: FARM"
const STEP_TEXT: String = "STEP 1 – LEARN"
const TITLE_TEXT: String = "The Helpful Farm Mission"

## The five target words, in the curriculum's order.
const TARGET_WORDS: Array[String] = ["we", "can", "help", "they", "are"]

## One identity colour per target word, shared by the word card, the palette and
## the sentence highlight. Warm, distinct and all readable with dark ink on top.
const WORD_COLORS: Dictionary = {
	"we": Color(1.0, 0.72, 0.36),
	"can": Color(0.56, 0.82, 1.0),
	"help": Color(1.0, 0.88, 0.40),
	"they": Color(1.0, 0.66, 0.79),
	"are": Color(0.78, 0.67, 1.0),
}

## The six learner instructions, from the activity's own instruction set.
const INSTRUCTIONS: Array[String] = [
	"Look at the word card on the farm.",
	"Tap the card to hear the word.",
	"Listen and repeat the word aloud.",
	"Read the example sentence.",
	"Practice all five target words.",
	"Complete all 20 learning items.",
]

const INSTRUCTION_COLORS: Array[Color] = [
	Color(0.91, 0.35, 0.31),
	Color(0.28, 0.62, 0.90),
	Color(0.30, 0.68, 0.36),
	Color(0.95, 0.62, 0.18),
	Color(0.62, 0.40, 0.84),
	Color(0.90, 0.40, 0.62),
]

## Picture-clue vignette for each of the 20 items. The clue kind follows what the
## sentence is about, not the target word, so repeated words still get a fresh
## image in round one.
const CLUE_KINDS: Array[String] = [
	"work", "seeds", "help", "vegetables", "busy",
	"water", "carry", "help_farmer", "pick", "ready",
	"grow", "gather", "help_farmer", "working", "green",
	"help", "seeds", "help_them", "carrying", "farm_helpers",
]

## Set by a test harness so navigation can be exercised without leaving the tree.
static var suppress_navigation: bool = false

var items: Array[Dictionary] = []
var item_index: int = 0
## When a target card is tapped, the board previews one of that word's items.
## -1 means the board follows the 20-item sequence.
var preview_index: int = -1
var completed: bool = false
var completion_recorded: bool = false
var last_audio_request: String = ""
var last_audio_ok: bool = false
var last_tapped: String = ""
var next_press_count: int = 0
var previous_press_count: int = 0
var speaker_press_count: int = 0
var word_card_press_count: int = 0
var palette_press_count: int = 0
var home_press_count: int = 0
var layout_metrics: Dictionary = {}

var _progress_label: Label = null
var _progress_seeds: Control = null
var _board_prompt: Label = null
var _word_card_button: Button = null
var _speaker_button: Button = null
var _clue_frame: PanelContainer = null
var _clue_picture: Control = null
var _no_clue_frame: PanelContainer = null
var _sentence_tokens: HFlowContainer = null
var _palette_buttons: Dictionary = {}
var _audio_status: Label = null
var _next_button: Button = null
var _prev_button: Button = null
var _prev_chevron: Control = null
var _next_chevron: Control = null
var _speaker_tween: Tween = null
var _character_viewport: SubViewport = null
var _character_avatar: Player3D = null


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	items = _load_items()
	_rebuild()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func _exit_tree() -> void:
	WordTrailAudio.stop()


func _on_viewport_resized() -> void:
	_rebuild()


# -----------------------------------------------------------------------------
# Data
# -----------------------------------------------------------------------------

## Reads the exact Farm LEARN sequence from the session JSON. Returns an empty
## list -- and the screen shows an honest "mission not available" panel -- if the
## data is missing or unreadable, rather than inventing vocabulary.
func _load_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not WordTrailContent.has_content(LOCATION_ID):
		return out
	var content: WordTrailContent = WordTrailContent.load_content(LOCATION_ID)
	if content == null or not content.loaded:
		return out
	for item: Dictionary in content.flat_items(STEP_ID):
		if str(item.get("kind", "")) != "learn_card":
			continue
		var word: String = str(item.get("word", "")).strip_edges().to_lower()
		var sentence: String = str(item.get("sentence", "")).strip_edges()
		if word.is_empty() or sentence.is_empty():
			continue
		out.append({
			"word": word,
			"sentence": sentence,
			"picture_clue": bool(item.get("picture_clue", true)),
		})
	if out.size() != TOTAL_ITEMS:
		push_error("[FarmWordCards] Farm LEARN expected %d items, got %d." % [TOTAL_ITEMS, out.size()])
	return out


func _display_index() -> int:
	if preview_index >= 0 and preview_index < items.size():
		return preview_index
	return clampi(item_index, 0, maxi(items.size() - 1, 0))


func _display_item() -> Dictionary:
	if items.is_empty():
		return {}
	return items[_display_index()]


## The first item carrying `word`, starting at the current item and wrapping, so
## a target-card tap previews the nearest real sentence instead of jumping away.
func _matching_item_index(word: String) -> int:
	if items.is_empty():
		return -1
	for offset: int in items.size():
		var index: int = (item_index + offset) % items.size()
		if str(items[index].get("word", "")) == word:
			return index
	return -1


# -----------------------------------------------------------------------------
# Responsive helpers
# -----------------------------------------------------------------------------

func _layout_size() -> Vector2:
	var view: Vector2 = get_viewport().get_visible_rect().size
	if view.length_squared() <= 1.0:
		view = UIKit.DESIGN_SIZE
	return view


func _portrait() -> bool:
	var view: Vector2 = _layout_size()
	return view.y > view.x


func _compact() -> bool:
	return not _portrait() and _layout_size().y <= 620.0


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
		return maxi(12, int(round(float(base) * 0.92)))
	return base


# -----------------------------------------------------------------------------
# Page
# -----------------------------------------------------------------------------

func _clear() -> void:
	WordTrailAudio.stop()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_progress_label = null
	_progress_seeds = null
	_board_prompt = null
	_word_card_button = null
	_speaker_button = null
	_clue_frame = null
	_clue_picture = null
	_no_clue_frame = null
	_sentence_tokens = null
	_palette_buttons.clear()
	_audio_status = null
	_next_button = null
	_prev_button = null
	_prev_chevron = null
	_next_chevron = null
	_speaker_tween = null
	_character_viewport = null
	_character_avatar = null
	last_audio_request = ""


func _rebuild() -> void:
	if not is_inside_tree():
		return
	_clear()
	UIKit.begin(_layout_size())

	var backdrop: Control = FARM_BACKDROP.new() as Control
	backdrop.name = "FarmBackdrop"
	UIKit.full_rect(backdrop)
	add_child(backdrop)

	var page: MarginContainer = MarginContainer.new()
	page.name = "Page"
	UIKit.full_rect(page)
	var side: float = clampf(UIKit.safe_inset(_layout_size().x, true), UIKit.px(10.0), UIKit.px(24.0))
	var vert: float = clampf(UIKit.safe_inset(_layout_size().y, false), UIKit.px(4.0), UIKit.px(10.0))
	page.add_theme_constant_override("margin_left", int(round(side)))
	page.add_theme_constant_override("margin_right", int(round(side)))
	page.add_theme_constant_override("margin_top", int(round(vert)))
	page.add_theme_constant_override("margin_bottom", int(round(vert)))
	add_child(page)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "PageScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	page.add_child(scroll)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "PageColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	scroll.add_child(column)

	column.add_child(_build_header())
	if items.is_empty():
		column.add_child(_build_missing())
	elif completed:
		column.add_child(_build_completion())
	else:
		column.add_child(_build_body())
	call_deferred("_capture_layout_metrics")


# -----------------------------------------------------------------------------
# Header
# -----------------------------------------------------------------------------

func _build_header() -> Control:
	var board: PanelContainer = PanelContainer.new()
	board.name = "HeaderSign"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var wood: StyleBoxTexture = WQStyles.wooden_sign_compact()
	wood.content_margin_left = UIKit.px(14.0)
	wood.content_margin_right = UIKit.px(14.0)
	wood.content_margin_top = UIKit.px(8.0)
	wood.content_margin_bottom = UIKit.px(8.0)
	board.add_theme_stylebox_override("panel", wood)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "HeaderRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(9.0))))
	board.add_child(row)

	var home: Button = _pill_button("FARM", false, Vector2(92.0, 50.0))
	home.name = "HomeButton"
	home.icon = ArtLibrary.UI_ICON_HOME
	home.add_theme_constant_override("icon_max_width", int(round(UIKit.px(19.0))))
	home.add_theme_constant_override("h_separation", int(round(UIKit.px(3.0))))
	home.add_theme_font_size_override("font_size", _fs(15, 12, 12))
	home.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	home.tooltip_text = "Back to the Farm activity selection"
	home.pressed.connect(_on_back_pressed)
	row.add_child(home)

	if not _portrait() and _layout_size().x >= 760.0:
		var session: PanelContainer = PanelContainer.new()
		session.name = "SessionPlaque"
		session.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		session.add_theme_stylebox_override("panel", _plaque_box(
			Color(1.0, 0.84, 0.36), Color(0.62, 0.40, 0.10), 12))
		var session_label: Label = UIKit.display_label(SESSION_TEXT, 15, WQColors.WOOD_DARK)
		session_label.name = "SessionLabel"
		session_label.add_theme_font_size_override("font_size", _fs(15, 12, 12))
		session_label.add_theme_constant_override("outline_size", 0)
		session.add_child(session_label)
		row.add_child(session)

	var title_panel: PanelContainer = PanelContainer.new()
	title_panel.name = "TitlePlaque"
	title_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title_box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.93), Color(0.27, 0.60, 0.31), 18)
	title_box.set_border_width_all(3)
	title_box.content_margin_left = UIKit.px(14.0)
	title_box.content_margin_right = UIKit.px(14.0)
	title_box.content_margin_top = UIKit.px(3.0)
	title_box.content_margin_bottom = UIKit.px(4.0)
	title_panel.add_theme_stylebox_override("panel", title_box)
	row.add_child(title_panel)

	var title_column: VBoxContainer = VBoxContainer.new()
	title_column.add_theme_constant_override("separation", int(round(UIKit.px(1.0))))
	title_panel.add_child(title_column)

	var step: Label = UIKit.display_label(STEP_TEXT, 32, WQColors.GREEN_DEEP)
	step.name = "StepLabel"
	step.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	step.add_theme_font_size_override("font_size", _fs(32, 22, 25))
	step.add_theme_constant_override("outline_size", 0)
	title_column.add_child(step)

	var title: Label = UIKit.body_medium_label(TITLE_TEXT, 17, true, false)
	title.name = "TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(17, 13, 14))
	title.add_theme_color_override("font_color", WQColors.GREEN_DEEP)
	title.add_theme_constant_override("outline_size", 0)
	title_column.add_child(title)

	var progress: PanelContainer = PanelContainer.new()
	progress.name = "ProgressPlaque"
	progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	progress.add_theme_stylebox_override("panel", _plaque_box(
		Color(1.0, 0.97, 0.86), Color(0.82, 0.56, 0.12), 14))
	var progress_row: HBoxContainer = HBoxContainer.new()
	progress_row.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	progress.add_child(progress_row)

	var star: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR,
		Vector2(UIKit.px(32.0), UIKit.px(32.0)))
	star.name = "ProgressStar"
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	progress_row.add_child(star)

	var progress_column: VBoxContainer = VBoxContainer.new()
	progress_column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	progress_row.add_child(progress_column)

	_progress_label = UIKit.display_label(_progress_text(), 21, WQColors.WOOD_DARK)
	_progress_label.name = "ProgressLabel"
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_progress_label.add_theme_font_size_override("font_size", _fs(21, 16, 17))
	_progress_label.add_theme_constant_override("outline_size", 0)
	progress_column.add_child(_progress_label)

	_progress_seeds = ProgressSeeds.new()
	_progress_seeds.name = "ProgressSeeds"
	_progress_seeds.custom_minimum_size = Vector2(UIKit.px(112.0), UIKit.px(12.0))
	_progress_seeds.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress_seeds.call("set_progress", 1, TOTAL_ITEMS)
	progress_column.add_child(_progress_seeds)
	row.add_child(progress)
	return board


# -----------------------------------------------------------------------------
# Body
# -----------------------------------------------------------------------------

func _build_body() -> Control:
	var row: BoxContainer = VBoxContainer.new() if _portrait() else HBoxContainer.new()
	row.name = "ActivityRow"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	row.add_child(_build_instructions_panel())

	var main: VBoxContainer = VBoxContainer.new()
	main.name = "MainColumn"
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	main.add_child(_build_learning_board())
	main.add_child(_build_word_palette())
	main.add_child(_build_footer())
	row.add_child(main)
	return row


# -----------------------------------------------------------------------------
# Instructions panel
# -----------------------------------------------------------------------------

func _build_instructions_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "InstructionsPanel"
	if _portrait():
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		panel.custom_minimum_size = Vector2(UIKit.px(292.0), 0.0)
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.91), Color(0.27, 0.58, 0.30), 18)
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(9.0)
	box.content_margin_bottom = UIKit.px(9.0)
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	panel.add_child(column)

	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	column.add_child(title_row)

	var sprig_left: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE,
		Vector2(UIKit.px(38.0), UIKit.px(20.0)))
	sprig_left.flip_h = true
	title_row.add_child(sprig_left)
	var title: Label = UIKit.display_label("Instructions:", 22, WQColors.GREEN_DEEP)
	title.name = "InstructionsTitle"
	title.add_theme_font_size_override("font_size", _fs(22, 16, 17))
	title.add_theme_constant_override("outline_size", 0)
	title_row.add_child(title)
	title_row.add_child(ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE,
		Vector2(UIKit.px(38.0), UIKit.px(20.0))))

	var rows: VBoxContainer = VBoxContainer.new()
	rows.name = "InstructionRows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	column.add_child(rows)
	for index: int in INSTRUCTIONS.size():
		rows.add_child(_instruction_row(index + 1, INSTRUCTIONS[index], INSTRUCTION_COLORS[index]))

	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)
	column.add_child(_build_farm_guide())
	return panel


func _instruction_row(number: int, text: String, colour: Color) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "InstructionRow%d" % number
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))

	var badge: PanelContainer = PanelContainer.new()
	badge.name = "InstructionBadge%d" % number
	badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var side: float = maxf(UIKit.px(24.0), 22.0)
	badge.custom_minimum_size = Vector2(side, side)
	var badge_box: StyleBoxFlat = _flat_box(colour, colour.darkened(0.28), int(round(side * 0.5)))
	badge_box.set_border_width_all(2)
	badge_box.content_margin_left = 0.0
	badge_box.content_margin_right = 0.0
	badge_box.content_margin_top = 0.0
	badge_box.content_margin_bottom = 0.0
	badge.add_theme_stylebox_override("panel", badge_box)
	var number_label: Label = UIKit.display_label(str(number), 13, Color(1.0, 0.99, 0.94))
	number_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number_label.add_theme_font_size_override("font_size", _fs(13, 11, 11))
	number_label.add_theme_constant_override("outline_size", 0)
	badge.add_child(number_label)
	row.add_child(badge)

	var label: Label = UIKit.body_medium_label(text, 14, true, true)
	label.name = "InstructionText%d" % number
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", _fs(15, 13, 13))
	label.add_theme_color_override("font_color", WQColors.INK)
	label.add_theme_constant_override("outline_size", 0)
	row.add_child(label)
	return row


## The learner's real avatar as the farm guide.
##
## The character in this portrait is a live `Player3D` configured through
## `VillageWorld.configure_avatar` -- the same model, skin, hair, skirt,
## backpack, cap/sombrero and idle animation the 3D village spawns. It is a
## dedicated presentation camera in a SubViewport, not a second character and
## not a modified model. The surrounding farm vignette is presentation-only
## geometry; the avatar itself is the production rig, untouched.
func _build_farm_guide() -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "FarmGuide"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var frame: PanelContainer = PanelContainer.new()
	frame.name = "CharacterFrame"
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var frame_box: StyleBoxFlat = _flat_box(Color(1.0, 0.98, 0.88), Color(0.27, 0.58, 0.30), 18)
	frame_box.set_border_width_all(3)
	frame_box.content_margin_left = UIKit.px(6.0)
	frame_box.content_margin_right = UIKit.px(6.0)
	frame_box.content_margin_top = UIKit.px(6.0)
	frame_box.content_margin_bottom = UIKit.px(6.0)
	frame.add_theme_stylebox_override("panel", frame_box)
	column.add_child(frame)

	var holder: Control = Control.new()
	holder.name = "CharacterHolder"
	holder.custom_minimum_size = Vector2(
		UIKit.px(_lv(206.0, 116.0, 164.0)),
		UIKit.px(_lv(188.0, 126.0, 168.0)))
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(holder)

	var display: SubViewportContainer = _create_character_display()
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(display)

	var caption: PanelContainer = PanelContainer.new()
	caption.name = "CharacterCaption"
	caption.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	caption.add_theme_stylebox_override("panel", _plaque_box(
		Color(0.24, 0.55, 0.28), Color(0.14, 0.38, 0.18), 9))
	var caption_label: Label = UIKit.display_label(_guide_caption(), 12, Color(1.0, 0.98, 0.90))
	caption_label.name = "CharacterCaptionLabel"
	caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption_label.add_theme_font_size_override("font_size", _fs(12, 10, 10))
	caption_label.add_theme_constant_override("outline_size", 0)
	caption.add_child(caption_label)
	column.add_child(caption)
	return column


## A friendly line from the learner's own avatar. Uses the saved learner name
## when it is short enough to fit the plaque, otherwise a generic welcome.
func _guide_caption() -> String:
	var learner: String = str(GameState.player_name).strip_edges()
	if learner.is_empty() or learner.length() > 14:
		return "LET'S READ!"
	return "HI, %s!" % learner.to_upper()


## The live production avatar in its own small 3D world, following the same
## presentation contract as the Church and Sari-Sari character displays:
## a dedicated camera, two cheap lights, idle animation, and no gameplay
## simulation. Nothing here touches the production model or its animations.
func _create_character_display() -> SubViewportContainer:
	var container: SubViewportContainer = SubViewportContainer.new()
	container.name = "CharacterDisplay"
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var viewport: SubViewport = SubViewport.new()
	viewport.name = "CharacterViewport"
	viewport.own_world_3d = true
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.size = Vector2i(428, 392)
	container.add_child(viewport)
	_character_viewport = viewport

	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.70, 0.88, 0.98)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.85, 0.91, 0.97)
	environment.ambient_light_energy = 0.85
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.environment = environment
	viewport.add_child(world_environment)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -30.0, 0.0)
	sun.light_energy = 1.05
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = false
	viewport.add_child(sun)

	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-18.0, 140.0, 0.0)
	fill.light_energy = 0.35
	fill.light_color = Color(0.88, 0.93, 1.0)
	fill.shadow_enabled = false
	viewport.add_child(fill)

	var warm: OmniLight3D = OmniLight3D.new()
	warm.name = "FaceLight"
	warm.position = Vector3(0.9, 1.7, 1.8)
	warm.light_color = Color(1.0, 0.90, 0.72)
	warm.light_energy = 0.55
	warm.omni_range = 6.0
	warm.shadow_enabled = false
	viewport.add_child(warm)

	var camera: Camera3D = Camera3D.new()
	camera.name = "CharacterCamera"
	camera.fov = 40.0
	camera.position = Vector3(0.55, 1.05, 3.0)
	camera.look_at_from_position(camera.position, Vector3(0.0, 0.82, 0.0), Vector3.UP)
	camera.current = true
	viewport.add_child(camera)

	var set_root: Node3D = Node3D.new()
	set_root.name = "FarmVignette"
	viewport.add_child(set_root)
	_build_farm_vignette(set_root)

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
	# Three-quarter front view: the learner sees the character's face, not its back.
	avatar.rotation.y = atan2(1.0, 0.72)
	_character_avatar = avatar
	if avatar.has_method("play_idle"):
		avatar.play_idle()
	return container


## A handful of low-poly farm props so the portrait is a little farm window
## rather than an avatar floating in a void. Presentation only.
func _build_farm_vignette(root: Node3D) -> void:
	var grass: Material = WorldBuildingKit.flat_material(Color(0.50, 0.76, 0.36))
	var soil: Material = WorldBuildingKit.flat_material(Color(0.55, 0.38, 0.20))
	var wood: Material = WorldBuildingKit.flat_material(Color(0.76, 0.54, 0.26))
	var wood_dark: Material = WorldBuildingKit.flat_material(Color(0.40, 0.25, 0.11))
	var leaf: Material = WorldBuildingKit.flat_material(Color(0.24, 0.58, 0.24))
	var tomato: Material = WorldBuildingKit.flat_material(Color(0.88, 0.25, 0.20))

	_vignette_cylinder(root, "Grass", Vector3(0.0, -0.07, 0.0), 1.75, 0.14, grass, 40)
	_vignette_cylinder(root, "SoilBed", Vector3(0.0, -0.01, -0.35), 0.90, 0.05, soil, 28)
	# Crop row behind the avatar, clear of the face.
	for index: int in 4:
		var x: float = -0.90 + 0.60 * float(index)
		_vignette_sphere(root, "CropLeaves%d" % index, Vector3(x, 0.12, -0.55), 0.13, leaf)
		_vignette_sphere(root, "CropFruit%d" % index, Vector3(x, 0.24, -0.55), 0.06, tomato)
	# Fence line at the back of the little plot.
	for index: int in 5:
		var x: float = -1.10 + 0.55 * float(index)
		_vignette_box(root, "FencePost%d" % index,
			Vector3(x, 0.30, -0.95), Vector3(0.09, 0.60, 0.09), wood)
	for rail: int in 2:
		_vignette_box(root, "FenceRail%d" % rail,
			Vector3(0.0, 0.22 + 0.20 * float(rail), -0.95), Vector3(2.35, 0.07, 0.06), wood_dark)
	# A small basket of harvest beside the learner.
	_vignette_cylinder(root, "Basket", Vector3(0.95, 0.10, 0.25), 0.16, 0.20, wood, 12)

	# Soft contact shadow: a flat, unshaded disc so the avatar is grounded
	# without turning on real shadows in GL Compatibility.
	var shadow_material: StandardMaterial3D = StandardMaterial3D.new()
	shadow_material.albedo_color = Color(0.12, 0.07, 0.03, 0.26)
	shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_vignette_cylinder(root, "AvatarShadow", Vector3(0.0, 0.012, 0.0), 0.42, 0.01,
		shadow_material, 24)


func _vignette_box(root: Node3D, node_name: String, pos: Vector3, box_size: Vector3,
		material: Material) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = box_size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	root.add_child(instance)
	return instance


func _vignette_cylinder(root: Node3D, node_name: String, pos: Vector3, radius: float,
		height: float, material: Material, segments: int = 24) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	root.add_child(instance)
	return instance


func _vignette_sphere(root: Node3D, node_name: String, pos: Vector3, radius: float,
		material: Material) -> MeshInstance3D:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	root.add_child(instance)
	return instance


# -----------------------------------------------------------------------------
# Learning board
# -----------------------------------------------------------------------------

func _build_learning_board() -> Control:
	var board: PanelContainer = PanelContainer.new()
	board.name = "LearningBoard"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var wood: StyleBoxFlat = _wood_box()
	board.add_theme_stylebox_override("panel", wood)

	var inset: PanelContainer = PanelContainer.new()
	inset.name = "BoardInset"
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inset.add_theme_stylebox_override("panel", _board_inset_box())
	board.add_child(inset)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "BoardColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	inset.add_child(column)

	var prompt_plaque: PanelContainer = PanelContainer.new()
	prompt_plaque.name = "PromptPlaque"
	prompt_plaque.add_theme_stylebox_override("panel", _plaque_box(
		Color(1.0, 0.88, 0.44), Color(0.62, 0.40, 0.08), 10))
	_board_prompt = UIKit.display_label("Tap the card to hear and read the word:", 16,
		WQColors.WOOD_DARK)
	_board_prompt.name = "BoardPrompt"
	_board_prompt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_board_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_board_prompt.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	_board_prompt.add_theme_constant_override("outline_size", 0)
	var prompt_row: HBoxContainer = HBoxContainer.new()
	prompt_row.alignment = BoxContainer.ALIGNMENT_CENTER
	prompt_row.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	prompt_plaque.add_child(prompt_row)
	var prompt_icon: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_ACTIVITY_SOUND,
		Vector2(UIKit.px(20.0), UIKit.px(20.0)))
	prompt_icon.name = "PromptAudioIcon"
	prompt_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prompt_row.add_child(prompt_icon)
	prompt_row.add_child(_board_prompt)
	column.add_child(prompt_plaque)

	var word_row: HBoxContainer = HBoxContainer.new()
	word_row.name = "WordRow"
	word_row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	column.add_child(word_row)

	_word_card_button = Button.new()
	_word_card_button.name = "WordCard"
	_word_card_button.text = ""
	_word_card_button.focus_mode = Control.FOCUS_NONE
	_word_card_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_word_card_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_word_card_button.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(_lv(100.0, 82.0, 88.0)), 64.0))
	_word_card_button.add_theme_font_override("font", UIKit.font_display_face())
	_word_card_button.add_theme_font_size_override("font_size", _fs(60, 44, 50))
	_word_card_button.add_theme_color_override("font_color", WQColors.INK)
	_word_card_button.add_theme_color_override("font_hover_color", WQColors.INK)
	_word_card_button.add_theme_color_override("font_pressed_color", WQColors.INK)
	_word_card_button.add_theme_color_override("font_focus_color", WQColors.INK)
	_word_card_button.pressed.connect(_on_word_card_pressed)
	PressFeedback.attach(_word_card_button, 20, false)
	word_row.add_child(_word_card_button)

	_speaker_button = Button.new()
	_speaker_button.name = "SpeakerButton"
	_speaker_button.focus_mode = Control.FOCUS_NONE
	_speaker_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_speaker_button.icon = ArtLibrary.UI_ACTIVITY_SOUND
	_speaker_button.expand_icon = true
	_speaker_button.custom_minimum_size = Vector2(
		maxf(UIKit.px(_lv(82.0, 66.0, 72.0)), 58.0),
		maxf(UIKit.px(_lv(82.0, 66.0, 72.0)), 58.0))
	_speaker_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_speaker_button.tooltip_text = "Hear the word"
	_speaker_button.add_theme_constant_override("icon_max_width",
		int(round(UIKit.px(_lv(62.0, 48.0, 54.0)))))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_speaker_button.add_theme_stylebox_override(state, _speaker_box(state))
	_speaker_button.pressed.connect(_on_speaker_pressed)
	word_row.add_child(_speaker_button)

	var clue_row: HBoxContainer = HBoxContainer.new()
	clue_row.name = "ClueRow"
	clue_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	clue_row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	column.add_child(clue_row)

	_clue_frame = PanelContainer.new()
	_clue_frame.name = "PictureClueFrame"
	_clue_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clue_frame.size_flags_stretch_ratio = 1.12
	_clue_frame.custom_minimum_size = Vector2(
		UIKit.px(_lv(300.0, 230.0, 0.0)),
		UIKit.px(_lv(172.0, 122.0, 140.0)))
	var clue_box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.93), Color(0.36, 0.60, 0.26), 14)
	clue_box.set_border_width_all(3)
	clue_box.content_margin_left = UIKit.px(4.0)
	clue_box.content_margin_right = UIKit.px(4.0)
	clue_box.content_margin_top = UIKit.px(4.0)
	clue_box.content_margin_bottom = UIKit.px(4.0)
	_clue_frame.add_theme_stylebox_override("panel", clue_box)
	clue_row.add_child(_clue_frame)

	_clue_picture = FARM_CLUE.new() as Control
	_clue_picture.name = "PictureClue"
	_clue_picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clue_picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_clue_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clue_frame.add_child(_clue_picture)

	_no_clue_frame = PanelContainer.new()
	_no_clue_frame.name = "NoPictureClue"
	_no_clue_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_no_clue_frame.size_flags_stretch_ratio = 1.12
	_no_clue_frame.custom_minimum_size = Vector2(
		UIKit.px(_lv(300.0, 230.0, 0.0)),
		UIKit.px(_lv(172.0, 122.0, 140.0)))
	var no_clue_box: StyleBoxFlat = _flat_box(Color(1.0, 0.97, 0.86), Color(0.78, 0.58, 0.26), 12)
	no_clue_box.set_border_width_all(2)
	no_clue_box.content_margin_left = UIKit.px(8.0)
	no_clue_box.content_margin_right = UIKit.px(8.0)
	no_clue_box.content_margin_top = UIKit.px(6.0)
	no_clue_box.content_margin_bottom = UIKit.px(6.0)
	_no_clue_frame.add_theme_stylebox_override("panel", no_clue_box)
	clue_row.add_child(_no_clue_frame)

	var no_clue_column: VBoxContainer = VBoxContainer.new()
	no_clue_column.alignment = BoxContainer.ALIGNMENT_CENTER
	no_clue_column.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	_no_clue_frame.add_child(no_clue_column)
	var no_clue_title: Label = UIKit.display_label("Read the word!", 17, WQColors.GREEN_DEEP)
	no_clue_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	no_clue_title.add_theme_font_size_override("font_size", _fs(17, 13, 14))
	no_clue_title.add_theme_constant_override("outline_size", 0)
	no_clue_column.add_child(no_clue_title)
	var no_clue_body: Label = UIKit.body_medium_label(
		"The picture is resting. You can read it!", 12, true, true)
	no_clue_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	no_clue_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	no_clue_body.add_theme_font_size_override("font_size", _fs(12, 11, 11))
	no_clue_body.add_theme_color_override("font_color", WQColors.INK_SOFT)
	no_clue_body.add_theme_constant_override("outline_size", 0)
	no_clue_column.add_child(no_clue_body)

	var sentence_panel: PanelContainer = PanelContainer.new()
	sentence_panel.name = "SentencePanel"
	sentence_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sentence_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sentence_box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.93), Color(0.72, 0.50, 0.22), 14)
	sentence_box.set_border_width_all(2)
	sentence_box.content_margin_left = UIKit.px(10.0)
	sentence_box.content_margin_right = UIKit.px(10.0)
	sentence_box.content_margin_top = UIKit.px(5.0)
	sentence_box.content_margin_bottom = UIKit.px(5.0)
	sentence_panel.add_theme_stylebox_override("panel", sentence_box)
	clue_row.add_child(sentence_panel)

	var sentence_row: HBoxContainer = HBoxContainer.new()
	sentence_row.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	sentence_panel.add_child(sentence_row)
	var sentence_accent: ColorRect = ColorRect.new()
	sentence_accent.name = "SentenceAccent"
	sentence_accent.color = Color(0.31, 0.62, 0.31)
	sentence_accent.custom_minimum_size = Vector2(UIKit.px(4.0), 0.0)
	sentence_accent.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sentence_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sentence_row.add_child(sentence_accent)

	var sentence_column: VBoxContainer = VBoxContainer.new()
	sentence_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sentence_column.alignment = BoxContainer.ALIGNMENT_CENTER
	sentence_column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	sentence_row.add_child(sentence_column)

	var read_caption: Label = UIKit.body_medium_label("Read the sentence:", 13, true, false)
	read_caption.name = "SentenceCaption"
	read_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	read_caption.add_theme_font_size_override("font_size", _fs(13, 10, 11))
	read_caption.add_theme_color_override("font_color", WQColors.INK_SOFT)
	read_caption.add_theme_constant_override("outline_size", 0)
	sentence_column.add_child(read_caption)

	_sentence_tokens = HFlowContainer.new()
	_sentence_tokens.name = "SentenceTokens"
	_sentence_tokens.alignment = FlowContainer.ALIGNMENT_CENTER
	_sentence_tokens.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sentence_tokens.add_theme_constant_override("h_separation", int(round(UIKit.px(2.0))))
	_sentence_tokens.add_theme_constant_override("v_separation", int(round(UIKit.px(1.0))))
	sentence_column.add_child(_sentence_tokens)

	_refresh_item()
	return board


# -----------------------------------------------------------------------------
# Word palette
# -----------------------------------------------------------------------------

func _build_word_palette() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "WordPalette"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = _flat_box(Color(0.46, 0.30, 0.14, 0.92), Color(0.26, 0.15, 0.06), 16)
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(6.0)
	box.content_margin_bottom = UIKit.px(6.0)
	panel.add_theme_stylebox_override("panel", box)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "WordCardsRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	panel.add_child(row)

	_palette_buttons.clear()
	for word: String in TARGET_WORDS:
		var button: Button = Button.new()
		button.name = "WordCard_%s" % word
		button.text = word
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(
			maxf(UIKit.px(86.0), 72.0), maxf(UIKit.px(_lv(66.0, 50.0, 56.0)), 44.0))
		button.add_theme_font_override("font", UIKit.font_display_face())
		button.add_theme_font_size_override("font_size", _fs(28, 20, 23))
		button.add_theme_color_override("font_color", WQColors.INK)
		button.add_theme_color_override("font_hover_color", WQColors.INK)
		button.add_theme_color_override("font_pressed_color", WQColors.INK)
		button.add_theme_color_override("font_focus_color", WQColors.INK)
		button.tooltip_text = "Practice the word '%s'" % word
		button.pressed.connect(_on_palette_pressed.bind(word))
		PressFeedback.attach(button, 13, false)
		row.add_child(button)
		_palette_buttons[word] = button
	return panel


# -----------------------------------------------------------------------------
# Footer
# -----------------------------------------------------------------------------

func _build_footer() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Footer"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))

	_prev_button = _pill_button("PREVIOUS", false, Vector2(142.0, 64.0))
	_prev_button.name = "PreviousButton"
	_prev_button.add_theme_font_size_override("font_size", _fs(15, 12, 13))
	_pad_nav_button(_prev_button, false)
	_prev_chevron = _add_nav_chevron(_prev_button, false, WQColors.INK)
	_prev_button.pressed.connect(_on_previous_pressed)
	row.add_child(_prev_button)

	_audio_status = UIKit.body_medium_label(
		"Tap the word card or the speaker to hear the word.", 13, true, true)
	_audio_status.name = "AudioStatus"
	_audio_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_audio_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_audio_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_audio_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_audio_status.add_theme_font_size_override("font_size", _fs(14, 12, 13))
	_audio_status.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90))
	_audio_status.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	_audio_status.add_theme_constant_override("outline_size", 2)
	row.add_child(_audio_status)

	_next_button = _pill_button("NEXT", true, Vector2(180.0, 72.0))
	_next_button.name = "NextButton"
	_next_button.add_theme_font_size_override("font_size", _fs(22, 17, 18))
	_pad_nav_button(_next_button, true)
	_next_chevron = _add_nav_chevron(_next_button, true, Color(1.0, 0.98, 0.92))
	_next_button.pressed.connect(_on_next_pressed)
	row.add_child(_next_button)
	return row


## Reserves room for the drawn chevron inside a pill button's text area.
func _pad_nav_button(button: Button, arrow_right: bool) -> void:
	if button == null:
		return
	var pad: float = UIKit.px(20.0)
	for state: String in ["normal", "hover", "focus", "pressed", "hover_pressed", "disabled"]:
		var source: StyleBox = button.get_theme_stylebox(state)
		if not (source is StyleBoxFlat):
			continue
		var box: StyleBoxFlat = (source as StyleBoxFlat).duplicate() as StyleBoxFlat
		if arrow_right:
			box.content_margin_right += pad
		else:
			box.content_margin_left += pad
		button.add_theme_stylebox_override(state, box)


## A crisp vector chevron instead of an arrow glyph the display font may not
## carry. Mouse-transparent, so the whole pill stays one touch target.
func _add_nav_chevron(button: Button, right: bool, colour: Color) -> Control:
	var chevron: Chevron = Chevron.new()
	chevron.name = "NextChevron" if right else "PreviousChevron"
	chevron.points_right = right
	chevron.colour = colour
	button.add_child(chevron)
	if right:
		chevron.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
		chevron.offset_left = -UIKit.px(26.0)
		chevron.offset_right = -UIKit.px(10.0)
	else:
		chevron.set_anchors_preset(Control.PRESET_LEFT_WIDE)
		chevron.offset_left = UIKit.px(10.0)
		chevron.offset_right = UIKit.px(26.0)
	return chevron


# -----------------------------------------------------------------------------
# Item rendering
# -----------------------------------------------------------------------------

func _refresh_item() -> void:
	var item: Dictionary = _display_item()
	if item.is_empty():
		return
	var word: String = str(item.get("word", ""))
	var previewing: bool = preview_index >= 0

	if _word_card_button != null and is_instance_valid(_word_card_button):
		_word_card_button.text = word
		_style_word_card(word)
	if _speaker_button != null and is_instance_valid(_speaker_button):
		_speaker_button.disabled = false
	if _board_prompt != null and is_instance_valid(_board_prompt):
		_board_prompt.text = ("Practice word: %s" % word.to_upper()) if previewing \
			else "Tap the card to hear and read the word:"
	_refresh_clue(item)
	_refresh_sentence(item)
	_refresh_palette(word)
	_refresh_progress()
	if _prev_button != null and is_instance_valid(_prev_button):
		_prev_button.disabled = item_index <= 0
		if _prev_chevron != null and is_instance_valid(_prev_chevron):
			_prev_chevron.modulate = Color(1.0, 1.0, 1.0, 0.40) if _prev_button.disabled else Color.WHITE
	if _next_button != null and is_instance_valid(_next_button):
		_next_button.text = "FINISH" if item_index >= items.size() - 1 else "NEXT"
	if _audio_status != null and is_instance_valid(_audio_status) and last_audio_request.is_empty():
		_audio_status.text = "Tap the word card or the speaker to hear the word."


func _style_word_card(word: String) -> void:
	if _word_card_button == null or not is_instance_valid(_word_card_button):
		return
	var fill: Color = _word_color(word)
	var normal: StyleBoxFlat = _word_card_box(fill, "normal")
	var hover: StyleBoxFlat = _word_card_box(fill, "hover")
	var pressed: StyleBoxFlat = _word_card_box(fill, "pressed")
	_word_card_button.add_theme_stylebox_override("normal", normal)
	_word_card_button.add_theme_stylebox_override("hover", hover)
	_word_card_button.add_theme_stylebox_override("pressed", pressed)
	_word_card_button.add_theme_stylebox_override("hover_pressed", pressed)
	_word_card_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _word_card_box(fill: Color, state: String) -> StyleBoxFlat:
	var face: Color = fill.lightened(0.62)
	var edge: Color = fill.darkened(0.34)
	if state == "hover":
		face = fill.lightened(0.70)
	elif state == "pressed":
		face = fill.lightened(0.50)
	var box: StyleBoxFlat = _flat_box(face, edge, 20)
	box.set_border_width_all(4)
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(4.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.22)
	box.shadow_size = 5
	box.shadow_offset = Vector2(0.0, 3.0)
	return box


func _refresh_clue(item: Dictionary) -> void:
	var has_clue: bool = bool(item.get("picture_clue", true))
	if _clue_frame != null and is_instance_valid(_clue_frame):
		_clue_frame.visible = has_clue
	if _no_clue_frame != null and is_instance_valid(_no_clue_frame):
		_no_clue_frame.visible = not has_clue
	if has_clue and _clue_picture != null and is_instance_valid(_clue_picture):
		var kind_index: int = clampi(_display_index(), 0, CLUE_KINDS.size() - 1)
		_clue_picture.set("kind", CLUE_KINDS[kind_index])
		_clue_picture.queue_redraw()


func _refresh_sentence(item: Dictionary) -> void:
	if _sentence_tokens == null or not is_instance_valid(_sentence_tokens):
		return
	for child: Node in _sentence_tokens.get_children():
		_sentence_tokens.remove_child(child)
		child.queue_free()
	var target: String = str(item.get("word", "")).to_lower()
	var sentence: String = str(item.get("sentence", ""))
	var pieces: PackedStringArray = sentence.split(" ", false)
	for piece_index: int in pieces.size():
		var token: String = pieces[piece_index]
		var label: Label = Label.new()
		label.name = "Token%d" % piece_index
		label.text = token if piece_index == pieces.size() - 1 else token + " "
		label.add_theme_font_override("font", UIKit.font_body_medium())
		label.add_theme_font_size_override("font_size", _fs(25, 20, 22))
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if _core_word(token) == target:
			label.add_theme_color_override("font_color", Color(0.72, 0.14, 0.14))
			var highlight: StyleBoxFlat = _flat_box(
				Color(1.0, 0.85, 0.85), Color(0.86, 0.40, 0.40), 7)
			highlight.set_border_width_all(1)
			highlight.content_margin_left = UIKit.px(4.0)
			highlight.content_margin_right = UIKit.px(4.0)
			highlight.content_margin_top = 0.0
			highlight.content_margin_bottom = 0.0
			label.add_theme_stylebox_override("normal", highlight)
			label.name = "TargetToken%d" % piece_index
		else:
			label.add_theme_color_override("font_color", WQColors.INK)
		_sentence_tokens.add_child(label)


func _core_word(token: String) -> String:
	var text: String = token.to_lower()
	while not text.is_empty() and not _is_letter(text.substr(0, 1)):
		text = text.substr(1)
	while not text.is_empty() and not _is_letter(text.substr(text.length() - 1, 1)):
		text = text.substr(0, text.length() - 1)
	return text


func _is_letter(character: String) -> bool:
	if character.is_empty():
		return false
	return (character >= "a" and character <= "z") or (character >= "A" and character <= "Z")


func _refresh_palette(selected_word: String) -> void:
	for word: String in TARGET_WORDS:
		var button: Button = _palette_buttons.get(word) as Button
		if button == null or not is_instance_valid(button):
			continue
		var selected: bool = word == selected_word
		var normal: StyleBoxFlat = _palette_box(word, selected, "normal")
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("hover", _palette_box(word, selected, "hover"))
		button.add_theme_stylebox_override("pressed", _palette_box(word, selected, "pressed"))
		button.add_theme_stylebox_override("hover_pressed", _palette_box(word, selected, "pressed"))
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _palette_box(word: String, selected: bool, state: String) -> StyleBoxFlat:
	var fill: Color = _word_color(word)
	if state == "hover":
		fill = fill.lightened(0.10)
	elif state == "pressed":
		fill = fill.darkened(0.08)
	var edge: Color = Color(0.30, 0.18, 0.07) if selected else fill.darkened(0.38)
	var box: StyleBoxFlat = _flat_box(fill, edge, 13)
	box.set_border_width_all(5 if selected else 3)
	box.content_margin_left = UIKit.px(4.0)
	box.content_margin_right = UIKit.px(4.0)
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(3.0)
	if selected:
		box.shadow_color = Color(1.0, 0.86, 0.30, 0.70)
		box.shadow_size = 6
		box.shadow_offset = Vector2.ZERO
	return box


func _refresh_progress() -> void:
	if _progress_label != null and is_instance_valid(_progress_label):
		_progress_label.text = _progress_text()
	if _progress_seeds != null and is_instance_valid(_progress_seeds):
		_progress_seeds.call("set_progress", clampi(item_index + 1, 1, maxi(items.size(), 1)), maxi(items.size(), 1))


func _progress_text() -> String:
	if items.is_empty():
		return "0 / %d" % TOTAL_ITEMS
	var total: int = items.size()
	return "%d / %d" % [clampi(item_index + 1, 1, total), total]


func _on_word_card_pressed() -> void:
	word_card_press_count += 1
	_speak_word(str(_display_item().get("word", "")))


func _on_speaker_pressed() -> void:
	speaker_press_count += 1
	_speak_word(str(_display_item().get("word", "")))


func _on_palette_pressed(word: String) -> void:
	palette_press_count += 1
	last_tapped = word
	var match_index: int = _matching_item_index(word)
	if match_index >= 0:
		preview_index = match_index
	_speak_word(word)
	_refresh_item()


func _speak_word(word: String) -> void:
	if word.is_empty():
		return
	last_audio_request = word
	last_audio_ok = WordTrailAudio.speak_word(word)
	if _audio_status != null and is_instance_valid(_audio_status):
		if last_audio_ok:
			_audio_status.text = "Listen: %s" % word.to_upper()
		else:
			_audio_status.text = "Voice is not available here. Read the word aloud!"
	_pulse_speaker()


## A short scale pulse on the speaker, the visible half of "the audio played".
## It never pretends to know how long the utterance lasts.
func _pulse_speaker() -> void:
	if _speaker_button == null or not is_instance_valid(_speaker_button):
		return
	if _speaker_tween != null and _speaker_tween.is_valid():
		_speaker_tween.kill()
	_speaker_button.pivot_offset = _speaker_button.size * 0.5
	_speaker_button.scale = Vector2.ONE
	_speaker_tween = create_tween()
	_speaker_tween.tween_property(_speaker_button, "scale", Vector2(1.12, 1.12), 0.10) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_speaker_tween.tween_property(_speaker_button, "scale", Vector2.ONE, 0.18) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _on_next_pressed() -> void:
	next_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	preview_index = -1
	if item_index >= items.size() - 1:
		_finish_mission()
		return
	item_index += 1
	last_audio_request = ""
	_refresh_item()


func _on_previous_pressed() -> void:
	previous_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	preview_index = -1
	item_index = maxi(0, item_index - 1)
	last_audio_request = ""
	_refresh_item()


# -----------------------------------------------------------------------------
# Completion
# -----------------------------------------------------------------------------

## Records the finished LEARN step through the canonical word-trail record.
## LEARN has no wrong answers, so every presented item counts as practiced;
## the record can never award stars or unlock a location (record_attempt is
## deliberately not called).
func _finish_mission() -> void:
	completed = true
	preview_index = -1
	if not completion_recorded:
		completion_recorded = true
		GameState.record_word_trail_step(LOCATION_ID, STEP_ID, items.size(), items.size(), [])
		Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
	_rebuild()


func _build_completion() -> Control:
	var centre: CenterContainer = CenterContainer.new()
	centre.name = "CompletionCentre"
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CompletionPanel"
	panel.custom_minimum_size = Vector2(UIKit.px(560.0), 0.0)
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.92), Color(0.27, 0.58, 0.30), 24)
	box.set_border_width_all(4)
	box.content_margin_left = UIKit.px(24.0)
	box.content_margin_right = UIKit.px(24.0)
	box.content_margin_top = UIKit.px(16.0)
	box.content_margin_bottom = UIKit.px(16.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.24)
	box.shadow_size = 8
	box.shadow_offset = Vector2(0.0, 4.0)
	panel.add_theme_stylebox_override("panel", box)
	centre.add_child(panel)

	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	panel.add_child(column)

	var stars: HBoxContainer = HBoxContainer.new()
	stars.alignment = BoxContainer.ALIGNMENT_CENTER
	stars.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	column.add_child(stars)
	for index: int in 3:
		var star: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR,
			Vector2(UIKit.px(54.0 - float(index) * 6.0), UIKit.px(54.0 - float(index) * 6.0)))
		stars.add_child(star)

	var title: Label = UIKit.display_label("Great Job, Farm Helper!", 40, WQColors.GREEN_DEEP)
	title.name = "CompletionTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(40, 28, 32))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var subtitle: Label = UIKit.body_medium_label(
		"You have practiced all 20 learning items!", 20, true, true)
	subtitle.name = "CompletionSubtitle"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", _fs(20, 15, 17))
	subtitle.add_theme_color_override("font_color", WQColors.INK_SOFT)
	subtitle.add_theme_constant_override("outline_size", 0)
	column.add_child(subtitle)

	var words: HBoxContainer = HBoxContainer.new()
	words.name = "CompletionWords"
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	column.add_child(words)
	for word: String in TARGET_WORDS:
		var chip: PanelContainer = PanelContainer.new()
		chip.custom_minimum_size = Vector2(UIKit.px(74.0), UIKit.px(40.0))
		var chip_box: StyleBoxFlat = _flat_box(_word_color(word), _word_color(word).darkened(0.38), 11)
		chip_box.set_border_width_all(2)
		chip.add_theme_stylebox_override("panel", chip_box)
		var chip_label: Label = UIKit.display_label(word, 20, WQColors.INK)
		chip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		chip_label.add_theme_font_size_override("font_size", _fs(20, 16, 17))
		chip_label.add_theme_constant_override("outline_size", 0)
		chip.add_child(chip_label)
		words.add_child(chip)

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.name = "CompletionButtons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(buttons)

	var again: Button = _pill_button("PRACTICE AGAIN", true, Vector2(210.0, 56.0))
	again.name = "PracticeAgainButton"
	again.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	again.pressed.connect(_on_practice_again_pressed)
	buttons.add_child(again)

	var back: Button = _pill_button("BACK TO FARM", false, Vector2(210.0, 56.0))
	back.name = "BackToFarmButton"
	back.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	back.pressed.connect(_on_back_pressed)
	buttons.add_child(back)
	return centre


func _on_practice_again_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	item_index = 0
	preview_index = -1
	completed = false
	last_audio_request = ""
	_rebuild()


# -----------------------------------------------------------------------------
# Missing content
# -----------------------------------------------------------------------------

func _build_missing() -> Control:
	var centre: CenterContainer = CenterContainer.new()
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _flat_box(
		Color(1.0, 0.98, 0.90), Color(0.72, 0.50, 0.24), 20))
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	panel.add_child(column)
	centre.add_child(panel)

	var title: Label = UIKit.display_label("MISSION NOT AVAILABLE", 30, WQColors.WOOD_DARK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(30, 22, 24))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var body: Label = UIKit.body_medium_label(
		"The Farm word cards could not be read. Please go back and try again.", 16, true, true)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	body.add_theme_color_override("font_color", WQColors.INK_SOFT)
	body.add_theme_constant_override("outline_size", 0)
	column.add_child(body)

	var back: Button = _pill_button("BACK TO FARM", true, Vector2(200.0, 52.0))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_on_back_pressed)
	column.add_child(back)
	return centre


# -----------------------------------------------------------------------------
# Navigation
# -----------------------------------------------------------------------------

func _on_back_pressed() -> void:
	home_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if suppress_navigation:
		return
	GameState.active_session_id = LOCATION_ID
	SceneRouter.goto_scene_faded(WORD_TRAIL_SCENE)


# -----------------------------------------------------------------------------
# Shared widgets
# -----------------------------------------------------------------------------

func _pill_button(text: String, primary: bool, min_size: Vector2) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = false
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(
		maxf(UIKit.px(min_size.x), 88.0), maxf(UIKit.px(min_size.y), 44.0))
	button.add_theme_font_override("font", UIKit.font_display_face())
	button.add_theme_font_size_override("font_size", _fs(16, 13, 14))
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
	PressFeedback.attach(button)
	return button


func _flat_box(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	return box


func _plaque_box(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(fill, edge, radius)
	box.set_border_width_all(2)
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(2.0)
	return box


func _wood_box() -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(
		Color(0.60, 0.38, 0.19), Color(0.27, 0.15, 0.06), 18)
	box.set_border_width_all(4)
	box.content_margin_left = UIKit.px(11.0)
	box.content_margin_right = UIKit.px(11.0)
	box.content_margin_top = UIKit.px(8.0)
	box.content_margin_bottom = UIKit.px(8.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.26)
	box.shadow_size = 7
	box.shadow_offset = Vector2(0.0, 4.0)
	return box


## The lighter carved plank inset inside the main wooden board. Two wood tones
## give the board a frame depth a single flat panel cannot.
func _board_inset_box() -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(
		Color(0.67, 0.45, 0.23), Color(0.35, 0.20, 0.08), 14)
	box.set_border_width_all(2)
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(7.0)
	box.content_margin_bottom = UIKit.px(7.0)
	return box


## Round cream speaker control with a gold carved rim. `state` covers the states
## Godot can ask for; "focus" is intentionally empty because the control is touch-first.
func _speaker_box(state: String) -> StyleBoxFlat:
	var fill: Color = Color(1.0, 0.97, 0.86)
	var edge: Color = Color(0.78, 0.56, 0.18)
	if state == "hover":
		fill = Color(1.0, 0.99, 0.92)
		edge = Color(0.88, 0.66, 0.20)
	elif state == "pressed" or state == "hover_pressed":
		fill = Color(1.0, 0.86, 0.45)
		edge = Color(0.60, 0.38, 0.08)
	elif state == "disabled":
		fill = Color(0.88, 0.86, 0.80)
		edge = Color(0.58, 0.54, 0.46)
	var box: StyleBoxFlat = _flat_box(fill, edge, 48)
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(7.0)
	box.content_margin_right = UIKit.px(7.0)
	box.content_margin_top = UIKit.px(7.0)
	box.content_margin_bottom = UIKit.px(7.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.24)
	box.shadow_size = 4
	box.shadow_offset = Vector2(0.0, 2.0)
	return box


func _word_color(word: String) -> Color:
	return WORD_COLORS.get(word.to_lower(), WQColors.CREAM_WARM) as Color


# -----------------------------------------------------------------------------
# Layout metrics (QA aid: proves the 1280x720 screen fits without a scrollbar)
# -----------------------------------------------------------------------------

func _capture_layout_metrics() -> void:
	for _i: int in 3:
		await get_tree().process_frame
	if not is_inside_tree():
		return
	var scroll: ScrollContainer = find_child("PageScroll", true, false) as ScrollContainer
	var page: Control = scroll.get_child(0) as Control if scroll != null and scroll.get_child_count() > 0 else null
	var content: float = page.get_combined_minimum_size().y if page != null else 0.0
	var available: float = scroll.size.y if scroll != null else 0.0
	layout_metrics = {
		"viewport": _layout_size(),
		"content_height": content,
		"available_height": available,
		"fits": content <= available + 1.0,
	}


# -----------------------------------------------------------------------------
# Small drawn widgets
# -----------------------------------------------------------------------------

## The 20-item progress meter: one little seed per learning item -- green once
## practiced, gold for the current one, cream for the rest. A segmented meter
## stays legible in the compact header where a continuous bar reads as a smudge.
class ProgressSeeds extends Control:
	var value: int = 1
	var total: int = 20

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func set_progress(current: int, count: int) -> void:
		value = current
		total = maxi(count, 1)
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 4.0 or h < 2.0:
			return
		var gap: float = maxf(1.0, w * 0.004)
		var segment: float = (w - gap * float(total - 1)) / float(total)
		for index: int in total:
			var x: float = float(index) * (segment + gap)
			var top: float = h * 0.18
			var height: float = h * 0.64
			var colour: Color = Color(0.86, 0.79, 0.62)
			if index < value - 1:
				colour = Color(0.38, 0.66, 0.30)
			elif index == value - 1:
				top = 0.0
				height = h
				colour = Color(1.0, 0.76, 0.20)
			draw_rect(Rect2(x, top, maxf(segment, 1.0), height), colour, true)


## A vector chevron for the navigation pills, drawn rather than typed so it
## cannot turn into a missing-glyph box at large display sizes.
class Chevron extends Control:
	var points_right: bool = true
	var colour: Color = Color(1.0, 1.0, 1.0)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 2.0 or h < 2.0:
			return
		var direction: float = 1.0 if points_right else -1.0
		var reach: float = clampf(minf(h * 0.16, w * 0.9), 4.0, 10.0)
		var centre: Vector2 = Vector2(w * 0.5, h * 0.5)
		var points: PackedVector2Array = PackedVector2Array([
			centre + Vector2(-direction * reach * 0.6, -reach),
			centre + Vector2(direction * reach * 0.6, 0.0),
			centre + Vector2(-direction * reach * 0.6, reach),
		])
		draw_polyline(points, colour, maxf(2.0, h * 0.045), true)

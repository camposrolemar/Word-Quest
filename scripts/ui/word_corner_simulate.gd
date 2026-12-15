class_name WordCornerSimulate
extends Control
## Session 1 - HOME / SIMULATE: Sentence Listening and Guided Word Identification.
##
## This is the third Session 1 activity. It teaches high-frequency words INSIDE meaningful
## sentences: the learner sees a picture, hears the sentence, follows the highlighted words,
## and taps the requested word in the displayed sentence. It is not a two-card matching
## game (EXPLORE) and not the five-card introduction (LEARN).
##
## It is hosted by ActivityOverlay3D over the live village and returns to the Session 1
## four-activity hub. Results are stored in the separate `home_word_corner["step3"]` record.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const HomePresentation = preload("res://scripts/ui/components/home_word_corner_presentation.gd")

const HUB_SCENE: String = "res://scenes/ui/HomeWordCorner.tscn"
const ART_BAG: Texture2D = preload("res://assets/art/word_corner/bag_picture.svg")
const ART_BOOK: Texture2D = preload("res://assets/art/word_corner/clue_book.svg")
const ART_TOY: Texture2D = preload("res://assets/art/word_corner/toy_picture.svg")
const ART_RED_BAG: Texture2D = preload("res://assets/art/word_corner/red_bag_picture.svg")
const ART_BAG_HERE: Texture2D = preload("res://assets/art/word_corner/bag_here_picture.svg")
const ART_CHILD_ROOM: Texture2D = preload("res://assets/art/word_corner/child_room_picture.svg")
const ART_CHILD_DOOR: Texture2D = preload("res://assets/art/word_corner/child_door_picture.svg")
const ART_BOOK_HERE: Texture2D = preload("res://assets/art/word_corner/book_here_picture.svg")

## Picture key -> illustration. Every item gets a picture that matches its sentence.
const PICTURES: Dictionary = {
	"bag": ART_BAG,
	"toy": ART_TOY,
	"book": ART_BOOK,
	"red_bag": ART_RED_BAG,
	"bag_here": ART_BAG_HERE,
	"child_room": ART_CHILD_ROOM,
	"child_door": ART_CHILD_DOOR,
	"book_here": ART_BOOK_HERE,
}
const PICTURE_CAPTIONS: Dictionary = {
	"bag": "a bag",
	"toy": "a toy",
	"book": "a book",
	"red_bag": "a red bag",
	"bag_here": "the bag is here",
	"child_room": "going to the room",
	"child_door": "going to the door",
	"book_here": "the book is here",
}

const TARGET_WORDS: Array[String] = ["the", "a", "to", "is", "it"]
const ITEMS: Array = [
	{"sentence": "It is a bag.", "source": "Listen to \"It is a bag.\" Tap it.", "target": "IT", "prompt": "Tap the word you hear.", "answer": "it", "mode": "listen", "picture": "bag"},
	{"sentence": "It is a bag.", "source": "Listen to \"It is a bag.\" Tap is.", "target": "IS", "prompt": "Tap the word you hear.", "answer": "is", "mode": "listen", "picture": "bag"},
	{"sentence": "It is a bag.", "source": "Listen to \"It is a bag.\" Tap a.", "target": "A", "prompt": "Tap the word you hear.", "answer": "a", "mode": "listen", "picture": "bag"},
	{"sentence": "The bag is here.", "source": "Listen to \"The bag is here.\" Tap the.", "target": "THE", "prompt": "Tap the word you hear.", "answer": "the", "mode": "listen", "picture": "bag_here"},
	{"sentence": "I go to the room.", "source": "Listen to \"I go to the room.\" Tap to.", "target": "TO", "prompt": "Tap the word you hear.", "answer": "to", "mode": "listen", "picture": "child_room"},
	{"sentence": "It is a toy.", "source": "Listen to \"It is a toy.\" Tap it.", "target": "IT", "prompt": "Tap the word you hear.", "answer": "it", "mode": "listen", "picture": "toy"},
	{"sentence": "It is a toy.", "source": "Listen to \"It is a toy.\" Tap is.", "target": "IS", "prompt": "Tap the word you hear.", "answer": "is", "mode": "listen", "picture": "toy"},
	{"sentence": "It is a book.", "source": "Listen to \"It is a book.\" Tap a.", "target": "A", "prompt": "Tap the word you hear.", "answer": "a", "mode": "listen", "picture": "book"},
	{"sentence": "The bag is red.", "source": "Listen to \"The bag is red.\" Tap the.", "target": "THE", "prompt": "Tap the word you hear.", "answer": "the", "mode": "listen", "picture": "red_bag"},
	{"sentence": "I go to the door.", "source": "Listen to \"I go to the door.\" Tap to.", "target": "TO", "prompt": "Tap the word you hear.", "answer": "to", "mode": "listen", "picture": "child_door"},
	{"sentence": "It is a bag.", "source": "Look at \"It is a bag.\" Tap the first word.", "target": "IT", "prompt": "Look at the sentence. Tap the first word.", "answer": "It", "mode": "look", "picture": "bag"},
	{"sentence": "It is a bag.", "source": "Look at \"It is a bag.\" Tap is.", "target": "IS", "prompt": "Look at the sentence. Find and tap the word IS.", "answer": "is", "mode": "look", "picture": "bag"},
	{"sentence": "It is a bag.", "source": "Look at \"It is a bag.\" Tap a.", "target": "A", "prompt": "Look at the sentence. Find and tap the word A.", "answer": "a", "mode": "look", "picture": "bag"},
	{"sentence": "The bag is red.", "source": "Look at \"The bag is red.\" Tap the first word.", "target": "THE", "prompt": "Look at the sentence. Tap the first word.", "answer": "The", "mode": "look", "picture": "red_bag"},
	{"sentence": "The bag is red.", "source": "Look at \"The bag is red.\" Tap is.", "target": "IS", "prompt": "Look at the sentence. Find and tap the word IS.", "answer": "is", "mode": "look", "picture": "red_bag"},
	{"sentence": "I go to the room.", "source": "Look at \"I go to the room.\" Tap to.", "target": "TO", "prompt": "Look at the sentence. Find and tap the word TO.", "answer": "to", "mode": "look", "picture": "child_room"},
	{"sentence": "It is a toy.", "source": "Look at \"It is a toy.\" Tap the first word.", "target": "IT", "prompt": "Look at the sentence. Tap the first word.", "answer": "It", "mode": "look", "picture": "toy"},
	{"sentence": "It is a toy.", "source": "Look at \"It is a toy.\" Tap a.", "target": "A", "prompt": "Look at the sentence. Find and tap the word A.", "answer": "a", "mode": "look", "picture": "toy"},
	{"sentence": "The book is here.", "source": "Look at \"The book is here.\" Tap the.", "target": "THE", "prompt": "Look at the sentence. Find and tap the word THE.", "answer": "the", "mode": "look", "picture": "book_here"},
	{"sentence": "I go to the door.", "source": "Look at \"I go to the door.\" Tap to.", "target": "TO", "prompt": "Look at the sentence. Find and tap the word TO.", "answer": "to", "mode": "look", "picture": "child_door"},
]

## Measured word-onset fractions (of speech extent) per sentence from envelope
## analysis of the shipped Zira sentence clips; "l" is the trimmed clip length
## used as a drift guard (fallback: character-weighted pacing). Approximate
## by design (~±50-100 ms) -- never claimed as sample-accurate sync.
const SENTENCE_ONSETS: Dictionary = {
	"It is a bag.": {"l": 0.818, "f": [0.0, 0.141, 0.296, 0.493]},
	"The bag is here.": {"l": 1.088, "f": [0.0, 0.112, 0.337, 0.602]},
	"I go to the room.": {"l": 1.058, "f": [0.0, 0.158, 0.337, 0.484, 0.600]},
	"It is a toy.": {"l": 0.783, "f": [0.0, 0.147, 0.324, 0.588]},
	"It is a book.": {"l": 0.793, "f": [0.0, 0.145, 0.304, 0.522]},
	"The bag is red.": {"l": 1.048, "f": [0.0, 0.116, 0.347, 0.611]},
	"I go to the door.": {"l": 1.063, "f": [0.0, 0.158, 0.337, 0.484, 0.600]},
	"The book is here.": {"l": 1.023, "f": [0.0, 0.154, 0.352, 0.582]},
}

const INSTRUCTIONS: Array[String] = [
	"Listen to the sentence.",
	"Look at the picture.",
	"Tap the word the app asks for.",
	"Follow the glowing words as you listen again.",
	"Read the whole sentence with the app.",
]
const CARD_TITLES: Array[String] = ["LISTEN", "LOOK", "FIND", "FOLLOW", "READ"]
const REMINDER: String = "Listen, look, find the word, and read!"
## Discussion body is built at runtime with the active player's name
## (see _display_name); the guide's sample name is never hardcoded.
const DISCUSSION_QUESTIONS: Array[String] = [
	"Who is at home?",
	"Which word tells us what the sentence is about?",
]
const DISCUSSION_MODEL: String = "It is a bag."
const STEP_TEXT: String = "STEP 3 · SIMULATE"
const PART1_TEXT: String = "PART 1 – LISTEN AND TAP"
const PART2_TEXT: String = "PART 2 – FOLLOW THE WORDS"
const CORRECT_FEEDBACK: String = "Excellent! You found the word!"
const WRONG_FEEDBACK: String = "Try again! Listen carefully and find the word."
const COMPLETION_TITLE: String = "WORD CORNER COMPLETED!"
const DESTINATION_TEXT: String = "DESTINATION: HOME"
const HOME_TEXT: String = "BACK"
const FALLBACK_NAME: String = "Learner"

## Strategy hints teach WHAT TO DO without naming the requested word. Part 1 listen
## prompts no longer print the target (the learner must hear it); the hint explains
## the action instead of repeating any answer.
const LISTEN_HINT: String = "Listen carefully. Find the same word in the sentence."
const LOOK_HINT: String = "Look closely at the sentence. Find the word being asked for."
## Progressive hints (HINT button / repeated mistakes): more specific strategy,
## never naming the Part 1 target word the learner must hear.
const HINT_LISTEN_1: String = "Listen to the sentence again. Find the same word you heard."
const HINT_LISTEN_2: String = "Look at the picture. It tells what the sentence is about. Then listen for the word."
const HINT_LOOK_FIRST_1: String = "Look at the beginning of the sentence."
const HINT_LOOK_FIRST_2: String = "The first word is at the very beginning. Tap it."
const HINT_LOOK_1: String = "Look at the sentence. Which word matches the word the app asked for?"
const HINT_LOOK_2: String = "Say each word in your head. Tap the word the app asked for."
const WRONG_FEEDBACK_2: String = "Almost! Look at the sentence. You can do it!"
const HINT_TITLE: String = "HINT"

## Short, encouraging reactions reuse the guide's existing speech bubble.
const GUIDE_CORRECT_TEXT: String = "Great job! Well done!"
const GUIDE_WRONG_TEXT: String = "Good try! Listen again."

const INK: Color = Color(0.18, 0.12, 0.07)
const CREAM: Color = Color(1.0, 0.98, 0.92)
const WOOD: Color = Color(0.66, 0.44, 0.24)
const WOOD_DARK: Color = Color(0.27, 0.15, 0.07)
const LEAF: Color = Color(0.20, 0.55, 0.28)
const LEAF_DEEP: Color = Color(0.12, 0.36, 0.18)
const BLUE: Color = Color(0.17, 0.46, 0.82)
const GREEN: Color = Color(0.20, 0.58, 0.30)
const RED: Color = Color(0.72, 0.26, 0.24)
const HINT_GOLD: Color = Color(1.0, 0.94, 0.72)
const HINT_EDGE: Color = Color(0.82, 0.56, 0.12)

## Answer-card colours describe only state, never the identity of the word. Every
## unanswered card is the same warm cream; feedback and read-along use distinct hues.
const WORD_NORMAL_COLOR: Color = Color(1.0, 0.96, 0.84)
const WORD_HOVER_COLOR: Color = Color(1.0, 0.99, 0.93)
const WORD_PRESSED_COLOR: Color = Color(0.94, 0.88, 0.72)
const WORD_READALONG_COLOR: Color = Color(1.0, 0.88, 0.55)
const WORD_CORRECT_COLOR: Color = Color(0.84, 0.96, 0.87)
const WORD_WRONG_COLOR: Color = Color(1.0, 0.82, 0.85)
## Target-word chip colours (same five-card palette as LEARN).
const CARD_COLORS: Array[Color] = [
	Color(0.62, 0.82, 0.98), Color(0.99, 0.88, 0.55), Color(0.70, 0.91, 0.64),
	Color(0.96, 0.74, 0.86), Color(0.82, 0.75, 0.97),
]
const CARD_BORDERS: Array[Color] = [
	Color(0.20, 0.44, 0.65), Color(0.62, 0.45, 0.14), Color(0.28, 0.55, 0.26),
	Color(0.62, 0.30, 0.48), Color(0.43, 0.36, 0.68),
]
const BADGE_COLORS: Array[Color] = [
	Color(0.95, 0.48, 0.66), Color(0.97, 0.66, 0.25), Color(0.36, 0.69, 0.38),
	Color(0.62, 0.44, 0.83), Color(0.27, 0.58, 0.86),
]

## Test hook: keeps the navigation test's SubViewport tree intact when HOME is pressed.
static var suppress_navigation: bool = false
## Test hook to shorten the word-following animation in automated tests.
static var highlight_seconds: float = 0.42
## Test seam (Gate 4B): when true, picture clues always use the SVG fallback.
static var force_svg_pictures: bool = false

## Public state for regression tests.
var item_index: int = 0
var stars: int = 0
var missed: Array[String] = []
var answered: bool = false
var completed: bool = false
var home_press_count: int = 0
var last_sentence_request: String = ""
var last_sentence_play_ok: bool = false
var last_tapped_word: String = ""
var last_highlight_word: String = ""
var read_along_done: bool = false
## True once the learner has submitted a wrong answer for the CURRENT item.
## Scoring is first-try only (approved D2): a later correct tap completes the
## item but earns no star retroactively. Reset by _start_item().
var tried_item: bool = false
## Per-item hint escalation: 0 = generic card, 1-2 = more specific (HINT button
## or repeated wrong taps). Reset by _start_item().
var _hint_level: int = 0
var _wrong_taps: int = 0
## Part 1 listen-first gate: word buttons stay disabled until the first full
## listen pass completes (Gate 7). Cleared by _finish_follow.
var _listen_gate_pending: bool = false
var _prompt_label: Label = null
var _listen_pulse: Tween = null
## True when the most recent sequential listen/read-along pass has finished.
var follow_done: bool = false
## "intro" (discussion + instruction cards + START) or "gameplay".
var phase: String = "intro"
## True between Part 1 completion and the learner tapping CONTINUE TO PART 2.
var part_transition_pending: bool = false
## True between START SIMULATION and the learner tapping START PART 1.
var _part1_intro_pending: bool = false

var _presentation: HomeWordCornerPresentation = null
var _generation: int = 0
## Set by the viewport-resize handler so the rebuild it triggers restores a
## just-answered item instead of resetting it (see _rebuild).
var _preserve_answer_once: bool = false
var _correct_button: Button = null
var _feedback_label: Label = null
var _word_buttons: Array[Button] = []
var _word_tokens: Array[String] = []
var _status_label: Label = null
var _welcome_label: Label = null
var _star_label: Label = null


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	# Live 3D HOME backdrop, built ONCE as the first child behind the 2D page
	# (same contract as LEARN/EXPLORE). _rebuild() on resize/item change spares
	# it, so the room and girl are never rebuilt during play.
	_presentation = HomePresentation.new()
	_presentation.name = "HomePresentation"
	add_child(_presentation)
	_presentation.build()
	_rebuild()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


## (Girl/bag keep presentation defaults: the shared SE camera already faces
## the girl squarely at the learner. SIMULATE-only staging was removed when
## the presentation camera moved -- see _stage_guide_visibility below.)
## Portrait windows crop the girl at the frame edge behind full-width panels
## (sibling screens hide the rail there too); hide her + face light cleanly
## instead of leaving a cropped sliver, restore on landscape rebuilds.
func _stage_guide_visibility() -> void:
	if _presentation == null or _presentation.guide_avatar == null \
			or not is_instance_valid(_presentation.guide_avatar):
		return
	var show_guide: bool = not _portrait()
	_presentation.guide_avatar.visible = show_guide
	if _presentation.home_root != null:
		var face: OmniLight3D = _presentation.home_root.get_node_or_null(
			"GirlFaceLight") as OmniLight3D
		if face != null:
			face.visible = show_guide
		var bag: Node3D = _presentation.home_root.get_node_or_null(
			"BlueSchoolBag") as Node3D
		if bag != null:
			bag.visible = show_guide





func _layout_size() -> Vector2:
	var view: Vector2 = get_viewport().get_visible_rect().size
	if view.length_squared() <= 1.0:
		view = UIKit.DESIGN_SIZE
	return view


## Responsive font size in actual canvas pixels. UIKit's global scale alone makes Grade 3
## support text unreadably small on 800x600 windows, so supporting copy gets a mobile floor.
## Physical-pixel touch floor (Home-only): 88 design px is NOT 88 physical px
## on a small window under expand stretch, so convert via UIKit's helper.
func _touch_floor() -> float:
	var converted: float
	if UIKit.forced_viewport_size.length_squared() > 1.0:
		converted = 88.0 * (_layout_size().y / 720.0)
	else:
		var physical_height: float = float(DisplayServer.window_get_size().y)
		var raw: float = 88.0 * 720.0 / maxf(physical_height, 1.0)
		converted = clampf(raw, 88.0, 144.0) * (_layout_size().y / 720.0)
		if physical_height > 0.0 and physical_height <= 540.0:
			converted = minf(converted, 140.0)
	return maxf(UIKit.px(88.0), converted)


## Small-height mode: real (non-forced) windows at most 540 physical px tall.
func _small_physical() -> bool:
	return UIKit.forced_viewport_size.length_squared() <= 1.0 \
		and DisplayServer.window_get_size().y > 0 \
		and DisplayServer.window_get_size().y <= 540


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
		base = (
			maxi(mobile, int(round(float(desktop) * 0.95))) if width >= 900.0
			else mobile)
	if _compact_landscape():
		# Scale supporting type with the available height, with a hard floor that keeps
		# Grade-3 text legible on an 800x450 landscape window.
		var ratio: float = clampf(view.y / 680.0, 0.66, 1.0)
		if _narrow_landscape():
			ratio *= 0.84
		return maxi(14, int(round(float(base) * ratio)))
	return base


func _mobile() -> bool:
	return _layout_size().x < 900.0


func _portrait() -> bool:
	var view: Vector2 = _layout_size()
	return view.y > view.x


## Landscape phones are short; a deliberately compact layout keeps the whole lesson on
## one screen instead of relying on vertical scrolling.
func _compact_landscape() -> bool:
	# y<=800 (not 720): shipping expand logical heights 750/960 must also take
	# the compact tier, or 1024x600/800x600 overflow unscrolled at 720p+.
	return not _portrait() and _layout_size().y <= 800.0


## Very narrow landscape windows need tighter type and spacing even though they are short.
func _narrow_landscape() -> bool:
	return _compact_landscape() and _layout_size().x <= 900.0


## Greeting bubble text: dynamic learner name when a profile exists, the
## generic young-learner greeting otherwise (tests use the saved fixture name).
## Active player's display name from the existing profile system (never a
## hardcoded sample name, never an OS account name).
func _display_name() -> String:
	var profile_name: String = GameState.player_name.strip_edges()
	return profile_name if not profile_name.is_empty() else FALLBACK_NAME


func _welcome_text() -> String:
	var profile_name: String = GameState.player_name.strip_edges()
	var who: String = profile_name if not profile_name.is_empty() else "young learner"
	return "Hello, %s! Let's read sentences together!" % who


func _current_part_text() -> String:
	return PART1_TEXT if item_index < 10 else PART2_TEXT


func _on_viewport_resized() -> void:
	_preserve_answer_once = true
	_rebuild()


func _same_word_state(left: String, right: String) -> bool:
	return _normalise_word(left) == _normalise_word(right)


func _exit_tree() -> void:
	_generation += 1
	WordTrailAudio.stop()


func _clear() -> void:
	_generation += 1
	WordTrailAudio.stop()
	for child: Node in get_children():
		if child == _presentation:
			continue
		remove_child(child)
		child.queue_free()
	_stop_listen_pulse()
	_prompt_label = null
	_feedback_label = null
	_word_buttons.clear()
	_word_tokens.clear()
	_status_label = null
	_welcome_label = null
	_star_label = null
	_correct_button = null


func _rebuild() -> void:
	if not is_inside_tree():
		return
	# Resize rebuilds must not lose a just-earned star: capture the answered
	# state before _clear/_start_item reset it, then restore + replay below.
	var restore_index: int = -1
	if _preserve_answer_once and answered and _correct_button != null \
			and phase == "gameplay" and not completed:
		restore_index = _word_buttons.find(_correct_button)
	_preserve_answer_once = false
	_clear()
	var size: Vector2 = _layout_size()
	UIKit.begin(size)

	# The backdrop itself is the live 3D HOME (HomePresentation, first child,
	# built once in _ready and spared by _clear). A whisper-light wash keeps
	# cream panels readable over it during gameplay.
	var wash: ColorRect = UIKit.rect(Color(1.0, 0.97, 0.90, 0.03))
	wash.name = "RoomWash"
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(wash)
	add_child(wash)

	# Portrait always scrolls; the intro also scrolls on short windows (its
	# content cannot shrink below Grade-3 type sizes). Gameplay landscape
	# never scrolls -- everything must fit at once there.
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "PageScroll"
	UIKit.full_rect(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var intro_short: bool = phase == "intro" and not completed and size.y < 620.0
	scroll.vertical_scroll_mode = (
		ScrollContainer.SCROLL_MODE_AUTO if (_portrait() or intro_short)
		else ScrollContainer.SCROLL_MODE_DISABLED)
	var scroll_bar: VScrollBar = scroll.get_v_scroll_bar()
	var track: StyleBoxFlat = _flat_box(
		Color(0.95, 0.89, 0.76, 0.65), int(round(UIKit.px(6.0))))
	track.content_margin_left = UIKit.px(4.0)
	track.content_margin_right = UIKit.px(4.0)
	scroll_bar.add_theme_stylebox_override("scroll", track)
	var thumb: StyleBoxFlat = _flat_box(
		Color(0.70, 0.48, 0.22, 0.85), int(round(UIKit.px(6.0))))
	thumb.content_margin_left = UIKit.px(4.0)
	thumb.content_margin_right = UIKit.px(4.0)
	scroll_bar.add_theme_stylebox_override("grabber", thumb)
	scroll_bar.add_theme_stylebox_override("grabber_highlight", thumb.duplicate())
	add_child(scroll)

	var page: MarginContainer = MarginContainer.new()
	page.name = "Page"
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var side: float = UIKit.safe_inset(size.x, true)
	var vertical: float = UIKit.safe_inset(size.y, false)
	page.add_theme_constant_override("margin_left", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_right", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_top", int(round(UIKit.px(vertical))))
	page.add_theme_constant_override("margin_bottom", int(round(UIKit.px(vertical))))
	scroll.add_child(page)

	var outer: VBoxContainer = VBoxContainer.new()
	outer.name = "PageColumn"
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = (
		Control.SIZE_EXPAND_FILL if not _portrait() else Control.SIZE_SHRINK_BEGIN)
	outer.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(4.0, 2.0, 0.0)))))
	page.add_child(outer)
	outer.add_child(_build_top_row())

	var main: HBoxContainer = HBoxContainer.new()
	main.name = "MainArea"
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	outer.add_child(main)
	if not _portrait():
		main.add_child(_build_guide_rail())

	var content: VBoxContainer = VBoxContainer.new()
	content.name = "ContentColumn"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(6.0, 1.0, 1.0)))))
	main.add_child(content)
	content.add_child(_build_header())

	# Three balance spacers distribute spare landscape height (header gap,
	# teaching-to-strip gap, floor gap); they collapse to zero when the
	# compact layout already fills the viewport.
	var header_balance: Control = UIKit.spacer(0.0, true)
	header_balance.name = "HeaderBalance"
	content.add_child(header_balance)
	if completed:
		content.add_child(_build_completion())
	elif part_transition_pending:
		content.add_child(_build_part_transition())
	elif _part1_intro_pending:
		content.add_child(_build_part1_intro())
	elif phase == "intro":
		content.add_child(_build_intro())
	else:
		content.add_child(_build_teaching())
		var mid_balance: Control = UIKit.spacer(0.0, true)
		mid_balance.name = "FloorBalance"
		content.add_child(mid_balance)
		# Very small phone heights (<=540 physical px): the duplicate instruction
		# strip would push NEXT off-screen behind the 120px-capped control rows.
		# The intro cards already taught these steps and the in-card hint remains,
		# so the strip yields. Headless harnesses (forced viewport) keep it.
		var small_physical: bool = UIKit.forced_viewport_size.length_squared() <= 1.0 \
			and DisplayServer.window_get_size().y > 0 \
			and DisplayServer.window_get_size().y <= 540
		# Narrow landscape (<1100 logical px) also yields the strip: the teaching
		# column cannot fit it beside the guide rail at those widths. The intro
		# cards already taught the steps; the in-card hint remains.
		var narrow_landscape: bool = not _portrait() and _layout_size().x < 1100.0
		if not small_physical and not narrow_landscape:
			content.add_child(_build_instructions())
	var bottom_balance: Control = UIKit.spacer(0.0, true)
	bottom_balance.name = "BottomBalance"
	content.add_child(bottom_balance)
	if phase != "intro" and not completed:
		_start_item(false)
	_stage_guide_visibility()
	if completed:
		_set_guide_reaction("WORD CORNER COMPLETED! Great reading!")
	if restore_index >= 0 and phase == "gameplay" and not completed \
			and not part_transition_pending and restore_index < _word_buttons.size():
		answered = true
		_correct_button = _word_buttons[restore_index]
		_style_answer_button(_correct_button, "correct")
		for button: Button in _word_buttons:
			if is_instance_valid(button):
				button.disabled = true
		_show_feedback(true, "")
		_read_sentence_again()


## Transparent rail over the live 3D girl at the left of the HOME presentation.
## All content lives in the right-hand column so she is never covered
## (landscape only; in portrait full-width panels may cover her, as in LEARN).
func _build_guide_rail() -> Control:
	var rail: Control = Control.new()
	rail.name = "GuideSlot"
	rail.custom_minimum_size = Vector2(UIKit.px(_lv(220.0, 200.0, 150.0)), 0.0)
	rail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rail


# -----------------------------------------------------------------------------
# Header
# -----------------------------------------------------------------------------

func _build_top_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TopRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))

	var home_w: float = _lv(148.0, 120.0, 108.0)
	var home_h: float = _lv(88.0, 88.0, 88.0)
	var home: Button = _pill_button(HOME_TEXT, false, Vector2(home_w, home_h))
	if _compact_landscape():
		home.custom_minimum_size = Vector2(
			maxf(UIKit.px(home_w), 104.0), maxf(UIKit.px(home_h), _touch_floor()))
	if _small_physical():
		home.custom_minimum_size = Vector2(
			home.custom_minimum_size.x, UIKit.px(88.0))
	home.name = "HomeButton"
	home.pressed.connect(_on_home_pressed)
	row.add_child(home)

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
	label.add_theme_font_size_override("font_size", _fs(18, 18))
	label.name = "DestinationLabel"
	label.add_theme_color_override("font_outline_color", WOOD_DARK)
	label.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(2.0)))))
	sign_row.add_child(label)
	row.add_child(sign)

	# Centre ribbon: step indicator + target words (moved out of the header so
	# the sign owns the full header height).
	var ribbon: PanelContainer = PanelContainer.new()
	ribbon.name = "TargetWords"
	ribbon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ribbon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var wb: StyleBoxFlat = _flat_box(Color(1.0, 0.97, 0.88), int(round(UIKit.px(10.0))))
	wb.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	wb.border_color = Color(0.88, 0.62, 0.26)
	wb.content_margin_left = UIKit.px(16.0)
	wb.content_margin_right = UIKit.px(16.0)
	wb.content_margin_top = UIKit.px(7.0)
	wb.content_margin_bottom = UIKit.px(7.0)
	ribbon.add_theme_stylebox_override("panel", wb)
	var ribbon_row: HBoxContainer = HBoxContainer.new()
	ribbon_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ribbon_row.add_theme_constant_override("separation", int(round(UIKit.px(18.0))))
	ribbon.add_child(ribbon_row)
	var step_label: Label = UIKit.display_label(STEP_TEXT, 16, LEAF_DEEP)
	step_label.name = "StepLabel"
	step_label.add_theme_font_size_override("font_size", _fs(26, 24))
	step_label.add_theme_constant_override("outline_size", 0)
	step_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ribbon_row.add_child(step_label)
	var caption: Label = UIKit.body_medium_label("Target words:", 14, true)
	caption.add_theme_font_size_override("font_size", _fs(19, 18))
	caption.add_theme_color_override("font_color", Color(0.55, 0.32, 0.12))
	caption.add_theme_constant_override("outline_size", 0)
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ribbon_row.add_child(caption)
	var list: Label = UIKit.display_label("the,  a,  to,  is,  it", 19, Color(0.72, 0.20, 0.20))
	list.name = "TargetWordList"
	list.add_theme_font_size_override("font_size", _fs(27, 25))
	list.add_theme_constant_override("outline_size", 0)
	list.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ribbon_row.add_child(list)
	row.add_child(ribbon)

	return row


func _build_header() -> Control:
	if _portrait():
		var stack: VBoxContainer = VBoxContainer.new()
		stack.name = "HeaderRow"
		stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stack.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
		stack.add_child(_build_title_centre())
		stack.add_child(_build_welcome_host())
		return stack
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "HeaderRow"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(162.0, 56.0, 48.0)))
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	row.add_child(_build_title_centre())
	row.add_child(_build_welcome_host())
	return row


func _build_title_centre() -> Control:
	var centre: VBoxContainer = VBoxContainer.new()
	centre.name = "TitleCentre"
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.alignment = BoxContainer.ALIGNMENT_CENTER
	centre.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))

	# Same two-line cream-inset sign as LEARN (Explore/Play idiom): brass bolts
	# and foliage come from the texture; pink name over blue "Word Corner".
	var sign_size: Vector2 = UIKit.svec(Vector2(
		_lv(300.0, 300.0, 240.0), _lv(158.0, 56.0, 48.0)))
	var sign: TextureRect = TextureRect.new()
	sign.name = "TitleSign"
	sign.texture = ArtLibrary.UI_LOGO_SIGN
	sign.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sign.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign.custom_minimum_size = sign_size
	if _small_physical() or _compact_landscape():
		# Decorative sign yields at small heights and in compact landscape
		# (approved restructuring): the 300x56 compact box cannot hold the
		# two-line inset, so hide the whole sign cleanly instead of letting
		# its labels overflow behind the discussion/teaching panels. The
		# empty TitleCentre keeps pinning the welcome bubble to the right.
		sign.visible = false
		sign.custom_minimum_size = Vector2.ZERO
	sign.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	centre.add_child(sign)

	var unit: float = minf(sign_size.x / 800.0, sign_size.y / 420.0)
	var drawn: Vector2 = Vector2(800.0, 420.0) * unit
	var drawn_origin: Vector2 = (sign_size - drawn) * 0.5
	var inner: Rect2 = Rect2(
		drawn_origin + ArtLibrary.LOGO_INNER.position * unit,
		ArtLibrary.LOGO_INNER.size * unit)
	var inset_rect: Rect2 = inner.grow(-UIKit.px(7.0))

	var profile_name: String = GameState.player_name.strip_edges()
	if profile_name.is_empty():
		profile_name = FALLBACK_NAME
	var text: String = "%s's Word Corner" % profile_name
	var title: Label = Label.new()
	title.name = "PlayerTitle"
	title.text = text
	title.visible = false
	title.position = inner.position
	title.size = inner.size
	sign.add_child(title)

	var inset: PanelContainer = PanelContainer.new()
	inset.name = "TitleInset"
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var inset_box: StyleBoxFlat = _flat_box(CREAM, int(round(UIKit.px(10.0))))
	inset_box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	inset_box.border_color = WOOD_DARK
	inset_box.content_margin_left = UIKit.px(10.0)
	inset_box.content_margin_right = UIKit.px(10.0)
	inset_box.content_margin_top = UIKit.px(6.0)
	inset_box.content_margin_bottom = UIKit.px(6.0)
	inset.add_theme_stylebox_override("panel", inset_box)
	inset.position = inset_rect.position
	inset.size = inset_rect.size
	sign.add_child(inset)
	var lines: VBoxContainer = VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	inset.add_child(lines)
	var name_line: Label = UIKit.display_label("%s's" % profile_name, 22, Color(0.92, 0.38, 0.58))
	name_line.name = "TitleName"
	name_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_line.add_theme_constant_override("outline_size", 0)
	var word_line: Label = UIKit.display_label("Word Corner", 22, Color(0.15, 0.40, 0.76))
	word_line.name = "TitleWords"
	word_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	word_line.add_theme_constant_override("outline_size", 0)
	lines.add_child(name_line)
	lines.add_child(word_line)
	var face: Font = UIKit.font_display_face()
	if face != null:
		var max_line: Vector2 = Vector2(
			inset_rect.size.x - UIKit.px(32.0),
			inset_rect.size.y * 0.5 - UIKit.px(8.0))
		var fit_min: int = 22 if _layout_size().y >= 660.0 else (11 if _narrow_landscape() else 15)
		var fitted: int = mini(
			ArtLibrary.fit_font_size_box(face, "%s's" % profile_name, max_line, 44, fit_min),
			ArtLibrary.fit_font_size_box(face, "Word Corner", max_line, 44, fit_min))
		name_line.add_theme_font_size_override("font_size", fitted)
		word_line.add_theme_font_size_override("font_size", fitted)
	return centre


## In-flow welcome bubble at the header's right; the guide girl stands in the
## left rail, so the tail points down-left toward her.
func _build_welcome_host() -> Control:
	var host: Control = Control.new()
	host.name = "BubbleHost"
	host.custom_minimum_size = Vector2(
		UIKit.px(_lv(300.0, 250.0, 200.0)),
		UIKit.px(_lv(74.0, 64.0, 56.0)))
	if _small_physical():
		host.custom_minimum_size.y = UIKit.px(44.0)
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _portrait():
		host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		host.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bubble: PanelContainer = PanelContainer.new()
	bubble.name = "WelcomeBubble"
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(bubble)
	var bb: StyleBoxFlat = _flat_box(CREAM, 16.0)
	bb.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	bb.border_color = Color(0.92, 0.66, 0.28)
	bb.content_margin_left = UIKit.px(10.0)
	bb.content_margin_right = UIKit.px(10.0)
	bb.content_margin_top = UIKit.px(4.0)
	bb.content_margin_bottom = UIKit.px(4.0)
	bb.shadow_color = Color(0.10, 0.05, 0.02, 0.16)
	bb.shadow_size = int(round(UIKit.px(4.0)))
	bb.shadow_offset = Vector2(0.0, UIKit.px(2.0))
	bubble.add_theme_stylebox_override("panel", bb)
	var bubble_text: Label = UIKit.body_medium_label(_welcome_text(), 14, true, true)
	bubble_text.name = "WelcomeText"
	bubble_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble_text.add_theme_font_size_override("font_size", _fs(15, 16))
	bubble_text.add_theme_color_override("font_color", INK)
	bubble_text.add_theme_constant_override("outline_size", 0)
	bubble_text.custom_minimum_size = Vector2(UIKit.px(200.0), 0.0)
	bubble_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bubble.add_child(bubble_text)
	host.add_child(bubble)
	_welcome_label = bubble_text
	var tail: BubbleTail = BubbleTail.new()
	tail.name = "BubbleTail"
	tail.apex_fraction = 0.18
	tail.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	tail.offset_left = UIKit.px(24.0)
	tail.offset_right = UIKit.px(56.0)
	tail.offset_top = -UIKit.px(17.0)
	tail.offset_bottom = UIKit.px(2.0)
	host.add_child(tail)
	return host


# -----------------------------------------------------------------------------

## A warm, self-contained HINT card sits directly above the sentence and word cards.
## Its lightbulb and label make the guidance unmistakable before the learner taps.
func _build_hint() -> Control:
	var listening: bool = str(_current_item().get("mode", "listen")) == "listen"
	var guidance: String = LISTEN_HINT if listening else LOOK_HINT
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "HintPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = _flat_box(HINT_GOLD, int(round(UIKit.px(14.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	box.border_color = HINT_EDGE
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(_lv(3.0, 2.0, 2.0))
	box.content_margin_bottom = UIKit.px(_lv(3.0, 2.0, 2.0))
	box.shadow_color = Color(0.36, 0.24, 0.06, 0.20)
	box.shadow_size = int(round(UIKit.px(4.0)))
	box.shadow_offset = Vector2(0.0, UIKit.px(2.0))
	panel.add_theme_stylebox_override("panel", box)
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "HintRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	panel.add_child(row)

	var bulb_px: float = _lv(26.0, 22.0, 18.0)
	var bulb: HintBulb = HintBulb.new()
	bulb.name = "HintBulb"
	bulb.custom_minimum_size = Vector2(UIKit.px(bulb_px), UIKit.px(bulb_px))
	bulb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bulb)

	var tag: Label = UIKit.display_label(HINT_TITLE, 15, Color(0.50, 0.28, 0.04))
	tag.name = "HintLabel"
	tag.add_theme_font_size_override("font_size", _fs(15, 16))
	tag.add_theme_constant_override("outline_size", 0)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tag)

	var body: Label = UIKit.body_medium_label(guidance, 14, true, true)
	body.name = "HintText"
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	body.add_theme_font_size_override("font_size", _fs(16, 18))
	body.add_theme_color_override("font_color", Color(0.36, 0.22, 0.07))
	body.add_theme_constant_override("outline_size", 0)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(body)
	return panel


## True when the requested answer is the first token of the sentence.
func _is_first_word_target() -> bool:
	var tokens: PackedStringArray = str(_current_item().get("sentence", "")).split(" ")
	if tokens.is_empty():
		return false
	return _normalise_word(tokens[0]) == _normalise_word(str(_current_item().get("answer", "")))


func _hint_text_for_level(level: int) -> String:
	var listening: bool = str(_current_item().get("mode", "listen")) == "listen"
	if level <= 0:
		return LISTEN_HINT if listening else LOOK_HINT
	if listening:
		return HINT_LISTEN_1 if level == 1 else HINT_LISTEN_2
	if _is_first_word_target():
		return HINT_LOOK_FIRST_1 if level == 1 else HINT_LOOK_FIRST_2
	return HINT_LOOK_1 if level == 1 else HINT_LOOK_2


func _apply_hint_level() -> void:
	var body: Label = find_child("HintText", true, false) as Label
	if body != null:
		body.text = _hint_text_for_level(_hint_level)


func _start_listen_pulse(target: Control) -> void:
	_stop_listen_pulse()
	if target == null:
		return
	_listen_pulse = create_tween()
	_listen_pulse.set_loops()
	_listen_pulse.tween_property(target, "modulate:a", 0.6, 0.45)
	_listen_pulse.tween_property(target, "modulate:a", 1.0, 0.45)


func _stop_listen_pulse() -> void:
	if _listen_pulse != null and _listen_pulse.is_valid():
		_listen_pulse.kill()
	_listen_pulse = null


## First full listen finished: enable word buttons and swap the prompt.
func _enable_word_input() -> void:
	for b: Button in _word_buttons:
		if is_instance_valid(b):
			b.disabled = answered
	if _prompt_label != null and is_instance_valid(_prompt_label) and not answered:
		_prompt_label.text = "Now tap the word you heard."


func _on_hint_pressed() -> void:
	if phase != "gameplay" or answered:
		return
	_hint_level = mini(2, _hint_level + 1)
	_apply_hint_level()
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)


func _build_teaching() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "TeachingPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var box: StyleBoxFlat = _flat_box(CREAM, int(round(UIKit.px(16.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	box.border_color = Color(0.84, 0.60, 0.28)
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(_lv(6.0, 2.0, 2.0))
	box.content_margin_bottom = UIKit.px(_lv(6.0, 12.0, 12.0))
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.16)
	box.shadow_size = int(round(UIKit.px(5.0)))
	box.shadow_offset = Vector2(0.0, UIKit.px(3.0))
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(8.0, 4.0, 2.0)))))
	panel.add_child(column)

	var top: HBoxContainer = HBoxContainer.new()
	top.name = "ProgressRow"
	top.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(top)
	var progress: Label = UIKit.display_label(
		"ITEM %d OF %d" % [item_index + 1, ITEMS.size()], 19, INK)
	progress.name = "ProgressText"
	progress.add_theme_font_size_override("font_size", _fs(19, 18))
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(progress)
	var part_label: Label = UIKit.display_label(_current_part_text(), 15, LEAF_DEEP)
	part_label.name = "PartLabel"
	part_label.add_theme_font_size_override("font_size", _fs(18, 17))
	part_label.add_theme_color_override("font_outline_color", Color(1.0, 0.99, 0.94, 0.9))
	part_label.add_theme_constant_override("outline_size", maxi(1, int(round(UIKit.px(2.0)))))
	part_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	top.add_child(part_label)
	var star_row: HBoxContainer = HBoxContainer.new()
	star_row.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	top.add_child(star_row)
	star_row.add_child(ArtLibrary.sprite(
		ArtLibrary.UI_STAR, Vector2(UIKit.px(20.0), UIKit.px(20.0))))
	var star_label: Label = UIKit.display_label("Stars: %d / %d" % [stars, ITEMS.size()], 19,
		Color(0.48, 0.30, 0.08))
	star_label.name = "StarCount"
	star_label.add_theme_font_size_override("font_size", _fs(19, 18))
	star_row.add_child(star_label)
	_star_label = star_label

	var body: BoxContainer = (
		VBoxContainer.new() if _portrait() else HBoxContainer.new())
	body.name = "TeachingBody"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(14.0, 8.0, 4.0)))))
	column.add_child(body)

	var picture: PanelContainer = PanelContainer.new()
	picture.name = "PicturePanel"
	picture.custom_minimum_size = Vector2(
		UIKit.px(_lv(170.0, 170.0, 140.0)),
		UIKit.px(_lv(184.0, 168.0, 140.0)))
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if _portrait():
		picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var pic_box: StyleBoxFlat = _flat_box(Color(1.0, 0.97, 0.88), int(round(UIKit.px(18.0))))
	pic_box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	pic_box.border_color = Color(0.70, 0.50, 0.24)
	pic_box.shadow_color = Color(0.10, 0.05, 0.02, 0.14)
	pic_box.shadow_size = int(round(UIKit.px(4.0)))
	pic_box.shadow_offset = Vector2(0.0, UIKit.px(2.0))
	picture.add_theme_stylebox_override("panel", pic_box)
	var pic_col: VBoxContainer = VBoxContainer.new()
	pic_col.alignment = BoxContainer.ALIGNMENT_CENTER
	picture.add_child(pic_col)
	var picture_key: String = str(_current_item().get("picture", "bag"))
	var picture_px: float = _lv(150.0, 140.0, 110.0)
	var toy_viewer: WordClue3D = null
	# 3D clue when the viewer maps this picture key and its GLB loads; the
	# pre-check keeps a missing/broken model on the SVG fallback below.
	var clue_model_path: String = str(WordClue3D.MODEL_PATHS.get(picture_key, ""))
	if not force_svg_pictures and clue_model_path != "" \
			and ResourceLoader.exists(clue_model_path) \
			and load(clue_model_path) is PackedScene:
		toy_viewer = WordClue3D.new()
		toy_viewer.name = "BagPicture"
		toy_viewer.set_meta("picture_key", picture_key)
		toy_viewer.custom_minimum_size = Vector2(UIKit.px(picture_px), UIKit.px(picture_px))
		toy_viewer.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		toy_viewer.setup(picture_key, 256)
		pic_col.add_child(toy_viewer)
	if toy_viewer == null:
		var picture_texture: Texture2D = PICTURES.get(picture_key, ART_BAG) as Texture2D
		var bag: TextureRect = ArtLibrary.sprite(
			picture_texture, Vector2(UIKit.px(picture_px), UIKit.px(picture_px)))
		bag.name = "BagPicture"
		bag.set_meta("picture_key", picture_key)
		bag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pic_col.add_child(bag)
	var pic_caption: Label = UIKit.body_medium_label(
		str(PICTURE_CAPTIONS.get(picture_key, "a bag")), 14, true)
	pic_caption.add_theme_font_size_override("font_size", _fs(16, 16))
	pic_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pic_caption.add_theme_color_override("font_color", INK)
	pic_caption.add_theme_constant_override("outline_size", 0)
	pic_col.add_child(pic_caption)
	body.add_child(picture)

	var right: VBoxContainer = VBoxContainer.new()
	right.name = "SentenceColumn"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(4.0, 2.0, 1.0)))))
	body.add_child(right)

	var prompt: Label = UIKit.body_medium_label(_current_item()["prompt"], 18, true, true)
	prompt.name = "PromptText"
	prompt.add_theme_font_size_override("font_size", _fs(20, 20))
	prompt.add_theme_color_override("font_color", Color(0.34, 0.18, 0.07))
	prompt.add_theme_constant_override("outline_size", 0)
	right.add_child(prompt)

	# One cream card holds the listening control and the sentence so they read as a
	# single teaching action rather than separate unrelated controls.
	var sentence_card: PanelContainer = PanelContainer.new()
	sentence_card.name = "SentenceCard"
	var card_box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.94), int(round(UIKit.px(18.0))))
	card_box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	card_box.border_color = Color(0.80, 0.58, 0.28)
	card_box.shadow_color = Color(0.10, 0.05, 0.02, 0.14)
	card_box.shadow_size = int(round(UIKit.px(5.0)))
	card_box.shadow_offset = Vector2(0.0, UIKit.px(3.0))
	card_box.content_margin_left = UIKit.px(14.0)
	card_box.content_margin_right = UIKit.px(14.0)
	card_box.content_margin_top = UIKit.px(_lv(10.0, 2.0, 2.0))
	card_box.content_margin_bottom = UIKit.px(_lv(10.0, 2.0, 2.0))
	sentence_card.add_theme_stylebox_override("panel", card_box)
	var card_column: VBoxContainer = VBoxContainer.new()
	card_column.name = "SentenceCardColumn"
	card_column.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(4.0, 2.0, 1.0)))))
	sentence_card.add_child(card_column)
	right.add_child(sentence_card)

	var listen_row: HBoxContainer = HBoxContainer.new()
	listen_row.alignment = BoxContainer.ALIGNMENT_CENTER
	listen_row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	card_column.add_child(listen_row)
	var listen: Button = _listen_button()
	listen.name = "ListenButton"
	listen.pressed.connect(_on_listen_pressed)
	listen_row.add_child(listen)
	_status_label = UIKit.body_medium_label("", 13, true, true)
	_status_label.name = "AudioStatus"
	_status_label.add_theme_font_size_override("font_size", _fs(20, 20))
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_status_label.add_theme_color_override("font_color", Color(0.40, 0.30, 0.18))
	_status_label.add_theme_constant_override("outline_size", 0)
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	listen_row.add_child(_status_label)

	# The strategy hint shares the listen row (approved D8 vertical recovery):
	# the 88px speaker button drives that row's height, so the hint costs no
	# extra vertical space. It still belongs with the listening action.
	listen_row.add_child(_build_hint())
	var hint_btn: Button = _pill_button("HINT", false, Vector2(120.0, 64.0))
	hint_btn.name = "HintButton"
	hint_btn.custom_minimum_size = Vector2(
		maxf(UIKit.px(120.0), 104.0), maxf(UIKit.px(88.0), _touch_floor()))
	hint_btn.pressed.connect(_on_hint_pressed)
	listen_row.add_child(hint_btn)

	# Sentence and answer cards share one tight group so they read as a single task.
	var group: VBoxContainer = VBoxContainer.new()
	group.name = "SentenceWordGroup"
	group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(8.0, 6.0, 4.0)))))
	card_column.add_child(group)

	if str(_current_item().get("mode", "listen")) != "listen" \
			and _is_first_word_target():
		# Looking-first position cue (Gate 7): mark where the sentence begins
		# without spelling or highlighting the word itself.
		var cue: Label = UIKit.body_medium_label("Start here >>", 15, true, true)
		cue.name = "FirstWordCue"
		cue.add_theme_font_size_override("font_size", _fs(17, 17))
		cue.add_theme_color_override("font_color", LEAF_DEEP)
		cue.add_theme_constant_override("outline_size", 0)
		cue.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		cue.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		group.add_child(cue)
	# Inline tappable sentence (Gate 7 Option B): each word of the sentence is
	# its own large button in reading order, punctuation preserved for display.
	var sentence_flow := FlowContainer.new()
	sentence_flow.name = "SentenceText"
	sentence_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	sentence_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Reserve the old label+row height so the teaching panel keeps its size.
	sentence_flow.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(132.0, 128.0, 120.0)))
	sentence_flow.add_theme_constant_override(
		"h_separation", int(round(UIKit.px(6.0))))
	sentence_flow.add_theme_constant_override(
		"v_separation", int(round(UIKit.px(4.0))))
	group.add_child(sentence_flow)
	_word_buttons.clear()
	_word_tokens.clear()
	for raw: Variant in str(_current_item()["sentence"]).split(" "):
		var token: String = str(raw).strip_edges()
		if token.is_empty():
			continue
		_word_tokens.append(token)
		var button: Button = _word_button(token, _word_buttons.size())
		button.pressed.connect(_on_word_pressed.bind(token, button))
		sentence_flow.add_child(button)
		_word_buttons.append(button)
	_prompt_label = prompt
	if str(_current_item().get("mode", "listen")) == "listen":
		# Listening-first (Gate 7): no tapping until the sentence has been heard
		# once; the speaker pulses as the "listen now" cue. Replay also opens it.
		_listen_gate_pending = true
		for wb: Button in _word_buttons:
			wb.disabled = true
		_start_listen_pulse(listen)
	else:
		_listen_gate_pending = false

	# One fixed-height region reserves the feedback message and NEXT action slot so the
	# teaching panel, picture, word row and instructions never move between states.
	var action_region: HBoxContainer = HBoxContainer.new()
	action_region.name = "ActionRegion"
	action_region.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Min width reserves feedback label + star + NEXT + separation so revealing
	# NEXT never widens the column (geometry must not jump on answer).
	action_region.custom_minimum_size = Vector2(
		UIKit.px(790.0), maxf(UIKit.px(88.0), _touch_floor()))
	action_region.alignment = BoxContainer.ALIGNMENT_CENTER
	action_region.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))
	right.add_child(action_region)

	var feedback: PanelContainer = PanelContainer.new()
	feedback.name = "FeedbackPanel"
	feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feedback.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Initially transparent: the space is reserved, but no empty coloured strip shows.
	feedback.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_feedback_label = null
	action_region.add_child(feedback)

	var next: Button = _pill_button("NEXT", true, Vector2(160.0, 64.0))
	next.name = "NextButton"
	next.visible = false
	next.custom_minimum_size = Vector2(
		maxf(UIKit.px(160.0), 120.0),
		maxf(UIKit.px(88.0), _touch_floor()))
	next.pressed.connect(_on_next_pressed)
	action_region.add_child(next)
	return panel


func _build_intro() -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "IntroColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(8.0, 2.0, 2.0)))))
	column.add_child(_build_discussion())
	column.add_child(_build_instruction_cards())
	column.add_child(_build_remember_panel())
	var start_row: HBoxContainer = HBoxContainer.new()
	start_row.name = "StartRow"
	start_row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(start_row)
	var start_button: Button = _pill_button("START SIMULATION", true, Vector2(320.0, 72.0))
	start_button.name = "StartSimulationButton"
	start_button.custom_minimum_size = Vector2(
		UIKit.px(320.0), maxf(UIKit.px(88.0), _touch_floor()))
	if _small_physical():
		# Intro-only advance: cap at 120 logical px (~75 physical @450p) so the
		# intro column fits without scrolling; gameplay primaries keep 88+.
		start_button.custom_minimum_size = Vector2(
			start_button.custom_minimum_size.x, UIKit.px(120.0))
	start_button.pressed.connect(_on_start_pressed)
	start_row.add_child(start_button)
	return column


## Intro example picture: the 3D blue backpack beside the model sentence, with
## the same SVG fallback contract as the gameplay picture.
func _intro_bag_picture() -> Control:
	var px: float = UIKit.px(110.0)
	var model_path: String = str(WordClue3D.MODEL_PATHS.get("bag", ""))
	if not force_svg_pictures and model_path != "" \
			and ResourceLoader.exists(model_path) \
			and load(model_path) is PackedScene:
		var viewer: WordClue3D = WordClue3D.new()
		viewer.name = "IntroBagPicture"
		viewer.set_meta("picture_key", "bag")
		viewer.custom_minimum_size = Vector2(px, px)
		viewer.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		viewer.setup("bag", 256)
		return viewer
	var bag: TextureRect = ArtLibrary.sprite(ART_BAG, Vector2(px, px))
	bag.name = "IntroBagPicture"
	bag.set_meta("picture_key", "bag")
	bag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return bag


func _build_discussion() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "DiscussionPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = _flat_box(CREAM, int(round(UIKit.px(16.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	box.border_color = Color(0.86, 0.62, 0.26)
	box.content_margin_left = UIKit.px(14.0)
	box.content_margin_right = UIKit.px(14.0)
	box.content_margin_top = UIKit.px(_lv(8.0, 2.0, 2.0))
	box.content_margin_bottom = UIKit.px(_lv(8.0, 2.0, 2.0))
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.16)
	box.shadow_size = int(round(UIKit.px(5.0)))
	box.shadow_offset = Vector2(0.0, UIKit.px(3.0))
	panel.add_theme_stylebox_override("panel", box)
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "DiscussionColumn"
	column.add_theme_constant_override("separation", int(round(UIKit.px(_lv(6.0, 2.0, 2.0)))))
	panel.add_child(column)

	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(title_row)
	var title: Label = UIKit.display_label("Let's read a sentence together!", 22, LEAF_DEEP)
	title.name = "DiscussionTitle"
	title.add_theme_font_size_override("font_size", _fs(24, 20))
	title.add_theme_constant_override("outline_size", 0)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(title)
	var title_spacer: Control = Control.new()
	title_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title_spacer)
	var model_pill: PanelContainer = PanelContainer.new()
	model_pill.name = "DiscussionModelPill"
	var pill_box: StyleBoxFlat = _flat_box(WORD_READALONG_COLOR, int(round(UIKit.px(12.0))))
	pill_box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	pill_box.border_color = Color(0.78, 0.46, 0.08)
	pill_box.content_margin_left = UIKit.px(12.0)
	pill_box.content_margin_right = UIKit.px(12.0)
	pill_box.content_margin_top = UIKit.px(2.0)
	pill_box.content_margin_bottom = UIKit.px(2.0)
	model_pill.add_theme_stylebox_override("panel", pill_box)
	var model_text: Label = UIKit.display_label(DISCUSSION_MODEL, 22, INK)
	model_text.name = "DiscussionModelText"
	model_text.add_theme_font_size_override("font_size", _fs(20, 19))
	model_text.add_theme_constant_override("outline_size", 0)
	model_pill.add_child(model_text)
	title_row.add_child(model_pill)

	var body: BoxContainer = (
		VBoxContainer.new() if _portrait() else HBoxContainer.new())
	body.name = "DiscussionBody"
	body.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	column.add_child(body)
	var discussion_text: String = (
		"Let's read a sentence together! %s is at home. "
		+ "We will find small words in the sentence.") % _display_name()
	var discussion: Label = UIKit.body_medium_label(discussion_text, 17, true, true)
	discussion.name = "DiscussionText"
	discussion.add_theme_font_size_override("font_size", _fs(17, 17))
	discussion.add_theme_color_override("font_color", INK)
	discussion.add_theme_constant_override("outline_size", 0)
	# Wrap labels need an explicit min width or they collapse to per-char lines.
	discussion.custom_minimum_size = Vector2(UIKit.px(420.0), 0.0)
	discussion.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	discussion.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	discussion.size_flags_vertical = Control.SIZE_EXPAND_FILL
	discussion.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	body.add_child(discussion)
	var questions: VBoxContainer = VBoxContainer.new()
	questions.alignment = BoxContainer.ALIGNMENT_CENTER
	questions.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	body.add_child(questions)
	for qi: int in DISCUSSION_QUESTIONS.size():
		var question: Label = UIKit.body_medium_label(DISCUSSION_QUESTIONS[qi], 16, true, true)
		question.name = "DiscussionQuestion_%d" % (qi + 1)
		question.add_theme_font_size_override("font_size", _fs(16, 16))
		question.add_theme_color_override("font_color", INK)
		question.add_theme_constant_override("outline_size", 0)
		question.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		question.custom_minimum_size = Vector2(UIKit.px(400.0), 0.0)
		questions.add_child(question)
	body.add_child(_intro_bag_picture())

	var chips: HBoxContainer = HBoxContainer.new()
	chips.name = "DiscussionChips"
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	column.add_child(chips)
	for ci: int in TARGET_WORDS.size():
		var chip: PanelContainer = PanelContainer.new()
		chip.name = "TargetChip_%s" % TARGET_WORDS[ci]
		var chip_box: StyleBoxFlat = _flat_box(CARD_COLORS[ci], int(round(UIKit.px(10.0))))
		chip_box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
		chip_box.border_color = CARD_BORDERS[ci]
		chip_box.content_margin_left = UIKit.px(14.0)
		chip_box.content_margin_right = UIKit.px(14.0)
		chip_box.content_margin_top = UIKit.px(2.0)
		chip_box.content_margin_bottom = UIKit.px(3.0)
		chip.add_theme_stylebox_override("panel", chip_box)
		var chip_text: Label = UIKit.display_label(TARGET_WORDS[ci], 20, INK)
		chip_text.add_theme_font_size_override("font_size", _fs(18, 18))
		chip_text.add_theme_constant_override("outline_size", 0)
		chip.add_child(chip_text)
		chips.add_child(chip)
	return panel


func _build_instruction_cards() -> Control:
	if _portrait():
		var stack: VBoxContainer = VBoxContainer.new()
		stack.name = "InstructionCards"
		stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stack.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
		for row_start: int in [0, 3]:
			var row_box: HBoxContainer = HBoxContainer.new()
			row_box.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
			stack.add_child(row_box)
			for offset: int in 3:
				var card_index: int = row_start + offset
				if card_index >= INSTRUCTIONS.size():
					break
				row_box.add_child(_instruction_card(card_index))
		return stack
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "InstructionCards"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	for index: int in INSTRUCTIONS.size():
		row.add_child(_instruction_card(index))
	return row


func _instruction_card(index: int) -> Control:
	var card: PanelContainer = PanelContainer.new()
	card.name = "InstructionCard_%d" % (index + 1)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	card.custom_minimum_size = Vector2(UIKit.px(150.0), UIKit.px(_lv(150.0, 120.0, 110.0)))
	var box: StyleBoxFlat = _flat_box(CARD_COLORS[index], int(round(UIKit.px(18.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	box.border_color = CARD_BORDERS[index]
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(5.0)
	box.content_margin_bottom = UIKit.px(5.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.16)
	box.shadow_size = int(round(UIKit.px(5.0)))
	box.shadow_offset = Vector2(0.0, UIKit.px(3.0))
	card.add_theme_stylebox_override("panel", box)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(round(UIKit.px(_lv(8.0, 4.0, 4.0)))))
	card.add_child(column)
	var badge_row: HBoxContainer = HBoxContainer.new()
	badge_row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	column.add_child(badge_row)
	var badge: NumberBadge = NumberBadge.new()
	badge.number = index + 1
	badge.badge_color = CARD_BORDERS[index]
	badge.custom_minimum_size = Vector2(UIKit.px(24.0), UIKit.px(24.0))
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge_row.add_child(badge)
	var title: Label = UIKit.display_label(CARD_TITLES[index], 20, INK)
	title.name = "InstructionTitle_%d" % (index + 1)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(21, 19))
	title.add_theme_constant_override("outline_size", 0)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge_row.add_child(title)
	column.add_child(_card_icon(index))
	var text: Label = UIKit.body_medium_label(INSTRUCTIONS[index], 16, true, true)
	text.name = "InstructionText_%d" % (index + 1)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.add_theme_font_size_override("font_size", maxi(14, _fs(16, 16)))
	text.add_theme_color_override("font_color", INK)
	text.add_theme_constant_override("outline_size", 0)
	# Fixed text block so short cards centre their text instead of leaving a
	# dead band at the bottom (all five cards share one height).
	text.custom_minimum_size = Vector2(UIKit.px(100.0), UIKit.px(_lv(56.0, 44.0, 40.0)))
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(text)
	return card


## Centred icon strip for one instruction card (speaker / bag picture / mini
## sentence pills / highlighted sentence / gold star).
func _card_icon(index: int) -> Control:
	if index == 1:
		# LOOK: the bag SVG has wide transparent padding; crop it by clipping
		# an oversized covered texture inside a fixed host so the bag itself
		# renders at speaker/star scale instead of ~25px wide.
		var clip_host: Control = Control.new()
		clip_host.custom_minimum_size = Vector2(UIKit.px(28.0), UIKit.px(28.0))
		clip_host.clip_contents = true
		clip_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bag: TextureRect = TextureRect.new()
		bag.name = "LookPicture"
		bag.texture = ART_BAG
		bag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bag.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bag.set_anchors_preset(Control.PRESET_FULL_RECT)
		bag.offset_left = -UIKit.px(16.0)
		bag.offset_right = UIKit.px(16.0)
		bag.offset_top = 0.0
		bag.offset_bottom = 0.0
		clip_host.add_child(bag)
		return clip_host
	var host: CenterContainer = CenterContainer.new()
	host.custom_minimum_size = Vector2(0.0, UIKit.px(28.0))
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	match index:
		0:
			var glyph: SpeakerGlyph = SpeakerGlyph.new()
			glyph.custom_minimum_size = Vector2(UIKit.px(28.0), UIKit.px(28.0))
			host.add_child(glyph)
		1:
			pass
		2:
			var pills: HBoxContainer = HBoxContainer.new()
			pills.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
			host.add_child(pills)
			for pi: int in ["It", "is", "a"].size():
				pills.add_child(_mini_word_pill(["It", "is", "a"][pi], false))
		3:
			var follow_row: HBoxContainer = HBoxContainer.new()
			follow_row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
			host.add_child(follow_row)
			var head: Label = UIKit.display_label("It", 19, INK)
			head.add_theme_font_size_override("font_size", _fs(24, 22))
			head.add_theme_constant_override("outline_size", 0)
			follow_row.add_child(head)
			follow_row.add_child(_mini_word_pill("is", true))
			var tail: Label = UIKit.display_label("a bag.", 19, INK)
			tail.add_theme_font_size_override("font_size", _fs(24, 22))
			tail.add_theme_constant_override("outline_size", 0)
			follow_row.add_child(tail)
		_:
			var star: TextureRect = ArtLibrary.sprite(
				ArtLibrary.UI_STAR, Vector2(UIKit.px(36.0), UIKit.px(36.0)))
			host.add_child(star)
	return host


func _mini_word_pill(word: String, highlighted: bool) -> Control:
	var pill: PanelContainer = PanelContainer.new()
	var fill: Color = WORD_READALONG_COLOR if highlighted else Color(1.0, 0.99, 0.94)
	var edge: Color = Color(0.78, 0.46, 0.08) if highlighted else Color(0.72, 0.48, 0.22)
	var pill_box: StyleBoxFlat = _flat_box(fill, int(round(UIKit.px(8.0))))
	pill_box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	pill_box.border_color = edge
	pill_box.content_margin_left = UIKit.px(12.0)
	pill_box.content_margin_right = UIKit.px(12.0)
	pill_box.content_margin_top = UIKit.px(3.0)
	pill_box.content_margin_bottom = UIKit.px(4.0)
	pill.add_theme_stylebox_override("panel", pill_box)
	var label: Label = UIKit.display_label(word, 18, INK)
	label.add_theme_font_size_override("font_size", _fs(24, 22))
	label.add_theme_constant_override("outline_size", 0)
	pill.add_child(label)
	return pill


func _build_remember_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "RememberPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.93, 0.76), int(round(UIKit.px(16.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	box.border_color = Color(0.84, 0.54, 0.18)
	box.content_margin_left = UIKit.px(14.0)
	box.content_margin_right = UIKit.px(14.0)
	box.content_margin_top = UIKit.px(4.0)
	box.content_margin_bottom = UIKit.px(4.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.16)
	box.shadow_size = int(round(UIKit.px(4.0)))
	box.shadow_offset = Vector2(0.0, UIKit.px(2.0))
	panel.add_theme_stylebox_override("panel", box)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	panel.add_child(row)
	var bulb: HintBulb = HintBulb.new()
	bulb.name = "RememberBulb"
	bulb.custom_minimum_size = Vector2(UIKit.px(32.0), UIKit.px(32.0))
	bulb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bulb)
	var reminder: Label = UIKit.body_medium_label(REMINDER, 15, true, true)
	reminder.name = "ReminderText"
	reminder.add_theme_font_size_override("font_size", _fs(16, 16))
	reminder.add_theme_color_override("font_color", Color(0.45, 0.24, 0.10))
	reminder.add_theme_constant_override("outline_size", 0)
	reminder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reminder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	reminder.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(reminder)
	return panel


func _on_start_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	part_transition_pending = false
	# Gate 7: announce listening-first Part 1 before the first scored item.
	_part1_intro_pending = true
	_rebuild()


func _on_part1_start_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_part1_intro_pending = false
	phase = "gameplay"
	item_index = 0
	stars = 0
	missed.clear()
	answered = false
	completed = false
	_rebuild()
	_start_item(true)


func _build_part1_intro() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "Part1IntroPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.96, 0.84), int(round(UIKit.px(16.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	box.border_color = Color(0.86, 0.58, 0.22)
	box.content_margin_left = UIKit.px(20.0)
	box.content_margin_right = UIKit.px(20.0)
	box.content_margin_top = UIKit.px(16.0)
	box.content_margin_bottom = UIKit.px(16.0)
	panel.add_theme_stylebox_override("panel", box)
	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	panel.add_child(column)
	var ear: SpeakerGlyph = SpeakerGlyph.new()
	ear.custom_minimum_size = Vector2(UIKit.px(72.0), UIKit.px(72.0))
	ear.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(ear)
	var heading: Label = UIKit.display_label(PART1_TEXT, 28, Color(0.22, 0.48, 0.24))
	heading.name = "Part1IntroTitle"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", _fs(29, 25))
	heading.add_theme_constant_override("outline_size", 0)
	column.add_child(heading)
	var body: Label = UIKit.body_medium_label(
		"Listen carefully. Find the word you hear.", 17, true, true)
	body.name = "Part1IntroBody"
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_theme_font_size_override("font_size", _fs(19, 18))
	body.add_theme_color_override("font_color", INK)
	body.add_theme_constant_override("outline_size", 0)
	column.add_child(body)
	var start_btn: Button = _pill_button("START PART 1", true, Vector2(290.0, 64.0))
	start_btn.name = "Part1StartButton"
	start_btn.custom_minimum_size = Vector2(
		UIKit.px(290.0), maxf(UIKit.px(64.0), _touch_floor()))
	start_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start_btn.pressed.connect(_on_part1_start_pressed)
	column.add_child(start_btn)
	return panel


## Short, durable Part 1 -> Part 2 announcement shown instead of item 11 until
## the learner taps CONTINUE. Earned stars and the item counter are untouched.
func _build_part_transition() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "PartTransitionPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.96, 0.84), int(round(UIKit.px(16.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	box.border_color = Color(0.86, 0.58, 0.22)
	box.content_margin_left = UIKit.px(20.0)
	box.content_margin_right = UIKit.px(20.0)
	box.content_margin_top = UIKit.px(16.0)
	box.content_margin_bottom = UIKit.px(16.0)
	panel.add_theme_stylebox_override("panel", box)
	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	panel.add_child(column)
	var star: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_STAR, Vector2(UIKit.px(72.0), UIKit.px(72.0)))
	star.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(star)
	var heading: Label = UIKit.display_label(
		"Great job, %s!" % _display_name(), 28, Color(0.22, 0.48, 0.24))
	heading.name = "PartTransitionTitle"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", _fs(29, 25))
	heading.add_theme_constant_override("outline_size", 0)
	column.add_child(heading)
	var body: Label = UIKit.body_medium_label(
		"You finished Listen and Tap! Stars so far: %d / 10\n\n"
		% stars + "Part 2 — Look and Find\n"
		+ "Look at the picture and sentence. Find the word.", 17, true, true)
	body.name = "PartTransitionBody"
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_theme_font_size_override("font_size", _fs(18, 18))
	body.add_theme_color_override("font_color", INK)
	body.add_theme_constant_override("outline_size", 0)
	column.add_child(body)
	var continue_btn: Button = _pill_button("CONTINUE TO PART 2", true, Vector2(290.0, 64.0))
	continue_btn.name = "ContinueToPart2Button"
	continue_btn.custom_minimum_size = Vector2(UIKit.px(290.0), UIKit.px(64.0))
	continue_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	continue_btn.pressed.connect(_on_continue_to_part2_pressed)
	column.add_child(continue_btn)
	return panel


func _on_continue_to_part2_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	part_transition_pending = false
	_rebuild()
	_start_item(false)


func _build_completion() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CompletionPanel"
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.custom_minimum_size = Vector2(
		UIKit.px(_lv(720.0, 600.0, 480.0)), UIKit.px(340.0))
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.96, 0.84), int(round(UIKit.px(16.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	box.border_color = Color(0.86, 0.58, 0.22)
	box.content_margin_left = UIKit.px(16.0)
	box.content_margin_right = UIKit.px(16.0)
	box.content_margin_top = UIKit.px(12.0)
	box.content_margin_bottom = UIKit.px(12.0)
	panel.add_theme_stylebox_override("panel", box)
	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	panel.add_child(column)
	var holder: Control = Control.new()
	holder.custom_minimum_size = Vector2(UIKit.px(170.0), UIKit.px(150.0))
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(holder)
	var burst: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_STARBURST, Vector2(UIKit.px(170.0), UIKit.px(150.0)))
	burst.mouse_filter = Control.MOUSE_FILTER_IGNORE
	burst.modulate = Color(1.0, 0.95, 0.75, 0.75)
	UIKit.full_rect(burst)
	holder.add_child(burst)
	var trophy: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_ICON_REWARD, Vector2(UIKit.px(96.0), UIKit.px(96.0)))
	trophy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trophy.set_anchors_preset(Control.PRESET_CENTER)
	trophy.offset_left = -UIKit.px(48.0)
	trophy.offset_right = UIKit.px(48.0)
	trophy.offset_top = -UIKit.px(48.0)
	trophy.offset_bottom = UIKit.px(48.0)
	holder.add_child(trophy)
	var heading: Label = UIKit.display_label(COMPLETION_TITLE, 30, Color(0.22, 0.48, 0.24))
	heading.name = "CompletionTitle"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", _fs(30, 26))
	heading.add_theme_constant_override("outline_size", 0)
	column.add_child(heading)
	var greeting: Label = UIKit.display_label(
		"Congratulations, %s!" % _display_name(), 24, LEAF_DEEP)
	greeting.name = "CompletionGreeting"
	greeting.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	greeting.add_theme_font_size_override("font_size", _fs(25, 22))
	greeting.add_theme_constant_override("outline_size", 0)
	column.add_child(greeting)
	var score: Label = UIKit.display_label(
		"Stars earned: %d / %d" % [stars, ITEMS.size()], 22, INK)
	score.name = "CompletionScore"
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score.add_theme_constant_override("outline_size", 0)
	column.add_child(score)
	var cheers: Label = UIKit.body_medium_label(
		"Great reading! You found the words in the sentences.", 16, true, true)
	cheers.name = "CompletionMessage"
	cheers.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cheers.add_theme_font_size_override("font_size", _fs(17, 17))
	cheers.add_theme_color_override("font_color", Color(0.45, 0.24, 0.10))
	cheers.add_theme_constant_override("outline_size", 0)
	column.add_child(cheers)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	column.add_child(buttons)
	var practice: Button = _pill_button("PRACTICE AGAIN", true, Vector2(240.0, 64.0))
	practice.name = "PracticeAgainButton"
	practice.pressed.connect(_on_practice_again_pressed)
	buttons.add_child(practice)
	var back: Button = _pill_button("BACK TO HOME", false, Vector2(240.0, 64.0))
	back.name = "BackToHub"
	back.pressed.connect(_on_home_pressed)
	buttons.add_child(back)
	return panel


func _on_practice_again_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	part_transition_pending = false
	phase = "gameplay"
	item_index = 0
	stars = 0
	missed.clear()
	answered = false
	completed = false
	_rebuild()
	_start_item(true)


func _build_instructions() -> Control:
	# Gameplay strip in the LEARN style: blue "Instructions:" tab overlapping a
	# near-white surface. One row of five at wide/tall sizes; three columns on
	# compact landscape; one stacked column in portrait (scrollable there).
	var view: Vector2 = _layout_size()
	var one_row: bool = view.x >= 1180.0 and view.y >= 660.0 and not _portrait()
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "InstructionsPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var shell: VBoxContainer = VBoxContainer.new()
	shell.name = "InstructionShell"
	shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shell.add_theme_constant_override("separation", -int(round(UIKit.px(_lv(22.0, 18.0, 18.0)))))
	panel.add_child(shell)

	var tab_row: HBoxContainer = HBoxContainer.new()
	tab_row.name = "InstructionTabRow"
	tab_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab_row.z_index = 10
	shell.add_child(tab_row)
	var tab: PanelContainer = PanelContainer.new()
	tab.name = "InstructionTab"
	tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tab_box: StyleBoxFlat = _flat_box(Color(0.18, 0.46, 0.78), int(round(UIKit.px(12.0))))
	tab_box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	tab_box.border_color = Color(0.10, 0.28, 0.52)
	tab_box.content_margin_left = UIKit.px(14.0)
	tab_box.content_margin_right = UIKit.px(14.0)
	tab_box.content_margin_top = UIKit.px(0.0)
	tab_box.content_margin_bottom = UIKit.px(0.0)
	tab.add_theme_stylebox_override("panel", tab_box)
	var tab_label: Label = UIKit.display_label("Instructions:", 15, CREAM)
	tab_label.name = "InstructionTabLabel"
	tab_label.add_theme_color_override("font_outline_color", Color(0.08, 0.20, 0.38))
	tab_label.add_theme_constant_override("outline_size", maxi(1, int(round(UIKit.px(2.0)))))
	tab_label.add_theme_font_size_override("font_size", maxi(12, int(round(18.0 * UIKit.scale))))
	tab.add_child(tab_label)
	var lead: Control = Control.new()
	lead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lead.custom_minimum_size = Vector2(UIKit.px(18.0), 0.0)
	tab_row.add_child(lead)
	tab_row.add_child(tab)

	var surface: PanelContainer = PanelContainer.new()
	surface.name = "InstructionSurface"
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: StyleBoxFlat = _flat_box(Color(0.995, 0.99, 0.97), 18.0)
	box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	box.border_color = Color(0.86, 0.62, 0.26)
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(_lv(28.0, 16.0, 12.0))
	box.content_margin_bottom = UIKit.px(_lv(8.0, 1.0, 1.0))
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.16)
	box.shadow_size = int(round(UIKit.px(4.0)))
	box.shadow_offset = Vector2(0.0, UIKit.px(2.0))
	surface.add_theme_stylebox_override("panel", box)
	shell.add_child(surface)

	var grid: VBoxContainer = VBoxContainer.new()
	grid.name = "InstructionGrid"
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("separation", int(round(UIKit.px(_lv(9.0, 2.0, 2.0)))))
	surface.add_child(grid)

	var columns: int = 5 if one_row else (1 if _portrait() else 3)
	var row: HBoxContainer = null
	for index: int in INSTRUCTIONS.size():
		if index % columns == 0:
			row = HBoxContainer.new()
			row.name = "InstructionRow_%d" % (index / columns + 1)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_theme_constant_override("separation", int(round(UIKit.px(6.0 if one_row else 16.0))))
			grid.add_child(row)
		elif one_row:
			row.add_child(_instruction_separator())
		var cell: HBoxContainer = HBoxContainer.new()
		cell.name = "Instruction_%d" % (index + 1)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", int(round(UIKit.px(9.0))))
		var badge: NumberBadge = NumberBadge.new()
		badge.number = index + 1
		badge.badge_color = BADGE_COLORS[index]
		var badge_px: float = 36.0 if _portrait() else (32.0 if one_row else (24.0 if view.x < 900.0 else 28.0))
		badge.custom_minimum_size = Vector2(UIKit.px(badge_px), UIKit.px(badge_px))
		badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(badge)
		var text: Label = UIKit.body_medium_label(INSTRUCTIONS[index], 16, true, true)
		text.name = "InstructionText_%d" % (index + 1)
		text.custom_minimum_size = Vector2(UIKit.px(100.0), 0.0)
		if one_row:
			text.add_theme_font_size_override("font_size", maxi(16, int(round(16.0 * UIKit.scale))))
		else:
			text.add_theme_font_size_override("font_size", maxi(14, _fs(16, 16)))
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.size_flags_vertical = Control.SIZE_EXPAND_FILL
		text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		text.add_theme_color_override("font_color", INK)
		text.add_theme_constant_override("outline_size", 0)
		text.add_theme_constant_override("line_spacing", int(round(UIKit.px(2.0))))
		cell.add_child(text)
		row.add_child(cell)
	if columns == 3 and row != null:
		# Pad the short last row so its cells match row-1 widths.
		var cells_in_row: int = 0
		for sibling: Node in row.get_children():
			if str(sibling.name).begins_with("Instruction_"):
				cells_in_row += 1
		while cells_in_row < 3:
			var placeholder: Control = Control.new()
			placeholder.name = "InstructionPlaceholder"
			placeholder.mouse_filter = Control.MOUSE_FILTER_IGNORE
			placeholder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(placeholder)
			cells_in_row += 1
	return panel


func _instruction_separator() -> Control:
	var sep: VSeparator = VSeparator.new()
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sep_box: StyleBoxFlat = StyleBoxFlat.new()
	sep_box.bg_color = Color(0.86, 0.62, 0.26, 0.45)
	sep_box.content_margin_left = 1.0
	sep_box.content_margin_right = 1.0
	sep.add_theme_stylebox_override("separator", sep_box)
	sep.custom_minimum_size = Vector2(UIKit.px(3.0), 0.0)
	sep.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return sep


# -----------------------------------------------------------------------------

func _current_item() -> Dictionary:
	return ITEMS[clampi(item_index, 0, ITEMS.size() - 1)] as Dictionary


func _start_item(autoplay: bool) -> void:
	_generation += 1
	answered = false
	tried_item = false
	_hint_level = 0
	_wrong_taps = 0
	_correct_button = null
	last_highlight_word = ""
	read_along_done = false
	follow_done = false
	last_sentence_play_ok = false
	_clear_feedback()
	if autoplay:
		_on_listen_pressed()


func _on_listen_pressed() -> void:
	if completed:
		return
	_generation += 1
	var generation: int = _generation
	WordTrailAudio.stop()
	var sentence: String = str(_current_item()["sentence"])
	last_sentence_request = sentence
	last_sentence_play_ok = false
	follow_done = false
	if _status_label != null and is_instance_valid(_status_label):
		_status_label.text = _listen_status_text()
	_follow_words(generation, answered)


## Sequential read-along: each word is highlighted WHILE its own utterance plays
## (recorded clip where one exists, platform TTS otherwise via WordTrailAudio),
## so the highlight is derived from the audio instead of guessed from a timer.
## highlight_seconds <= 0.01 keeps the legacy fixed-timer path for fast tests;
## any word that cannot be spoken also falls back to that timer silently.
## Continuous-sentence read-along. The whole sentence plays as ONE uninterrupted
## utterance (SIMULATE female bank first, then female-selected TTS, then a
## silent timer sweep) while words light left-to-right on a paced schedule
## derived from the clip length -- never per-word stop/start churn.
## Highlight timing is approximate by design (no word timestamps exist):
## measured onset fractions from the shipped clips when the clip length
## matches the table, character-weighted pacing otherwise; completion is
## backstopped by the playback-end poll so NEXT never lags audio by >~0.15s.
## The highlight_seconds <= 0.01 fast path keeps the legacy timer stepping
## (tests depend on it) but still dispatches the single sentence utterance.
func _follow_words(generation: int, restore_correct: bool = false) -> void:
	var tokens: Array[String] = _word_tokens.duplicate()
	var sentence: String = str(_current_item()["sentence"])
	follow_done = false
	if highlight_seconds <= 0.01:
		var fast_played: bool = _speak_simulate_sentence(sentence)
		for index: int in tokens.size():
			if generation != _generation or not is_inside_tree():
				return
			last_highlight_word = tokens[index]
			_paint_word(index, true)
			await get_tree().create_timer(maxf(0.01, highlight_seconds)).timeout
			if generation != _generation or not is_inside_tree():
				return
			_paint_word(index, false)
		_finish_follow(generation, fast_played, restore_correct)
		return

	# Capture the backend BEFORE speaking (same anti-race lesson as Phase 2):
	# the bool alone cannot tell the waiter which player to poll.
	var recorded: bool = Session1Audio.has_simulate_sentence(sentence)
	var stream: AudioStream = Session1Audio.simulate_sentence_stream(sentence) if recorded else null
	var played: bool = _speak_simulate_sentence(sentence)
	if not played:
		# Silent sweep: no bank clip and no female TTS -- highlights still step
		# left-to-right on the fixed timer so the read-along can complete.
		for index: int in tokens.size():
			if generation != _generation or not is_inside_tree():
				return
			last_highlight_word = tokens[index]
			_paint_word(index, true)
			await get_tree().create_timer(maxf(0.01, highlight_seconds)).timeout
			if generation != _generation or not is_inside_tree():
				return
			_paint_word(index, false)
		_finish_follow(generation, false, restore_correct)
		return

	var total: float = stream.get_length() if (recorded and stream != null) 		else clampf(0.08 * float(sentence.replace(".", "").length()), 0.6, 3.0)
	var cap: float = total + 0.3 if recorded else maxf(total * 1.75, total + 0.6)
	var onsets: Array[float] = _sentence_onsets(sentence, tokens, total, recorded, stream)
	var lit: int = -1
	var idx: int = 0
	var elapsed: float = 0.0
	var saw_playing: bool = false
	while true:
		await get_tree().create_timer(0.025).timeout
		elapsed += 0.025
		if generation != _generation or not is_inside_tree():
			return
		var playing_now: bool = AudioManager.is_voice_playing() if recorded 			else WordTrailAudio.is_tts_speaking()
		saw_playing = saw_playing or playing_now
		var ended: bool = saw_playing and not playing_now
		if ended:
			# Backstop flush: step through remaining words one frame apart so
			# every highlight is observable, finishing with the audio.
			while idx < tokens.size():
				if lit >= 0:
					_paint_word(lit, false)
				last_highlight_word = tokens[idx]
				_paint_word(idx, true)
				lit = idx
				idx += 1
				await get_tree().process_frame
				if generation != _generation or not is_inside_tree():
					return
			break
		while idx < tokens.size() and elapsed >= onsets[idx]:
			if lit >= 0:
				_paint_word(lit, false)
			last_highlight_word = tokens[idx]
			_paint_word(idx, true)
			lit = idx
			idx += 1
			await get_tree().process_frame
			if generation != _generation or not is_inside_tree():
				return
		if idx >= tokens.size() and (ended or elapsed >= cap or (not saw_playing and elapsed >= total)):
			break
	if lit >= 0:
		_paint_word(lit, false)
	_finish_follow(generation, played, restore_correct)


## Shared completion block for every follow path (only reached generation-valid).
func _finish_follow(generation: int, played: bool, restore_correct: bool) -> void:
	if generation != _generation or not is_inside_tree():
		return
	if _listen_gate_pending:
		_listen_gate_pending = false
		_stop_listen_pulse()
		if not restore_correct:
			_enable_word_input()
	last_sentence_play_ok = played
	follow_done = true
	if restore_correct:
		_style_answer_button(_correct_button, "correct")
		read_along_done = true
		_reveal_next()
	if _status_label != null and is_instance_valid(_status_label):
		# Keep the status line for listening / read-along only. The main prompt already
		# tells the learner what to tap, so no second tapping instruction is repeated.
		_status_label.text = (
			"Now read the sentence aloud with the app!" if restore_correct else "")


## Word onset times (seconds from utterance start) for one sentence.
## Measured onset fractions from the shipped Zira clips when the clip length
## matches the table within 50 ms; otherwise character-weighted pacing.
## Head/tail pads (40/55 ms) come from the bank generation pipeline.
func _sentence_onsets(sentence: String, tokens: Array[String], total: float,
		recorded: bool, stream: AudioStream) -> Array[float]:
	var onsets: Array[float] = []
	if tokens.is_empty():
		return onsets
	var extent: float = maxf(0.05, total - 0.040 - 0.055)
	var table: Dictionary = SENTENCE_ONSETS.get(sentence, {}) as Dictionary
	var use_table: bool = recorded and stream != null and not table.is_empty() \
		and absf(stream.get_length() - float(table.get("l", 0.0))) <= 0.05
	if use_table:
		var fracs: Array = table.get("f", []) as Array
		for i: int in tokens.size():
			var frac: float = float(fracs[i]) if i < fracs.size() else float(i) / float(tokens.size())
			onsets.append(0.040 + frac * extent)
	else:
		var total_w: float = 0.0
		for token: String in tokens:
			total_w += float(token.length() + 1)
		var cum: float = 0.0
		for token: String in tokens:
			onsets.append(0.040 + extent * cum / maxf(total_w, 1.0))
			cum += float(token.length() + 1)
	for i: int in range(1, onsets.size()):
		onsets[i] = maxf(onsets[i], onsets[i - 1] + 0.10)
	return onsets


## SIMULATE speech policy (Phase 2.3): continuous sentence from the SIMULATE
## female bank, else female-selected TTS, else silence (timer sweep). Never
## the shared Joanna clips and never an arbitrary device voice -- one
## consistent female voice throughout SIMULATE.
func _speak_simulate_sentence(sentence: String) -> bool:
	WordTrailAudio.stop()
	if Session1Audio.has_simulate_sentence(sentence):
		# Shared gain-aware helper: the narration standard covers this path too.
		return Session1Audio.play_simulate_sentence(sentence)
	return WordTrailAudio.speak_female_sentence(sentence)


func _can_speak_simulate_sentence(sentence: String) -> bool:
	if Session1Audio.has_simulate_sentence(sentence) and AudioManager.is_voice_enabled():
		return true
	return WordTrailAudio.can_speak_female_sentence(sentence)


## Honest listen status at sentence level: the single utterance can sound in
## the SIMULATE female voice, or nothing can sound right now.
func _listen_status_text() -> String:
	if _can_speak_simulate_sentence(str(_current_item()["sentence"])):
		return "Listening—follow the highlighted words."
	return "No voice available right now—read along as the words light up."


func _reveal_next() -> void:
	var next: Button = find_child("NextButton", true, false) as Button
	if next != null:
		next.visible = true
		next.disabled = false


## Short visual acknowledgement only. Every tween is created on its target node so it
## dies with that node on rebuild; none of these transforms affect layout or scoring.
func _animate_word_feedback(button: Button, correct: bool) -> void:
	if button == null or not is_instance_valid(button):
		return
	button.pivot_offset = button.size * 0.5
	var tween: Tween = button.create_tween()
	if correct:
		tween.tween_property(button, "scale", Vector2(1.08, 1.08), 0.09) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(button, "scale", Vector2.ONE, 0.15) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		var origin: float = button.position.x
		var shake: float = UIKit.px(5.0)
		tween.tween_property(button, "position:x", origin + shake, 0.06)
		tween.tween_property(button, "position:x", origin - shake, 0.10)
		tween.tween_property(button, "position:x", origin, 0.08)


func _animate_reward(star: Control) -> void:
	if star == null or not is_instance_valid(star):
		return
	star.pivot_offset = star.size * 0.5
	star.scale = Vector2(0.55, 0.55)
	var tween: Tween = star.create_tween()
	tween.tween_property(star, "scale", Vector2(1.16, 1.16), 0.15) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(star, "scale", Vector2.ONE, 0.12) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _animate_feedback_panel(panel: Control) -> void:
	if panel == null or not is_instance_valid(panel):
		return
	panel.modulate.a = 0.55
	var tween: Tween = panel.create_tween()
	tween.tween_property(panel, "modulate:a", 1.0, 0.20) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_guide_reaction(message: String) -> void:
	if _welcome_label != null and is_instance_valid(_welcome_label):
		_welcome_label.text = message


## The counter is built once per item, so it must be refreshed the moment a star is
## awarded. Without this the visible label lags one answer behind the stored score.
func _refresh_star_count() -> void:
	if _star_label != null and is_instance_valid(_star_label):
		_star_label.text = "Stars: %d / %d" % [stars, ITEMS.size()]


func _read_sentence_again() -> void:
	_generation += 1
	read_along_done = false
	var generation: int = _generation
	WordTrailAudio.stop()
	var sentence: String = str(_current_item()["sentence"])
	last_sentence_request = sentence
	last_sentence_play_ok = false
	if _status_label != null and is_instance_valid(_status_label):
		if _can_speak_simulate_sentence(sentence):
			_status_label.text = "Listen again and read along: \"%s\"." % sentence
		else:
			_status_label.text = "— read along as the words light up: \"%s\"." % sentence
	_follow_words(generation, true)


func _word_style(fill: Color, edge: Color, border_px: float = 3.0) -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(fill, int(round(UIKit.px(18.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(border_px)))))
	box.border_color = edge
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.14)
	box.shadow_size = int(round(UIKit.px(4.0)))
	box.shadow_offset = Vector2(0.0, UIKit.px(2.0))
	return box


## One place defines every answer-card state: normal, hover, pressed, read-along
## selection ("highlight"), correct and incorrect. Pressed always darkens immediately.
func _apply_word_style(button: Button, state: String) -> void:
	if button == null or not is_instance_valid(button):
		return
	var fill: Color = button.get_meta("base_fill", WORD_NORMAL_COLOR) as Color
	var hover_fill: Color = WORD_HOVER_COLOR
	var pressed_fill: Color = WORD_PRESSED_COLOR
	var edge: Color = Color(0.72, 0.48, 0.22)
	var border: float = 3.0
	if state == "highlight":
		# Read-along is a soft gold cue, deliberately unlike the pink retry colour.
		fill = WORD_READALONG_COLOR
		hover_fill = Color(1.0, 0.91, 0.65)
		pressed_fill = Color(0.96, 0.82, 0.48)
		edge = Color(0.78, 0.46, 0.08)
		border = 4.0
	elif state == "correct":
		fill = WORD_CORRECT_COLOR
		hover_fill = fill.lightened(0.05)
		pressed_fill = fill.darkened(0.10)
		edge = Color(0.24, 0.58, 0.28)
		border = 4.0
	elif state == "wrong":
		fill = WORD_WRONG_COLOR
		hover_fill = fill.lightened(0.05)
		pressed_fill = fill.darkened(0.10)
		edge = Color(0.74, 0.28, 0.34)
		border = 4.0
	button.add_theme_stylebox_override("normal", _word_style(fill, edge, border))
	button.add_theme_stylebox_override("hover", _word_style(hover_fill, edge, border))
	button.add_theme_stylebox_override(
		"pressed", _word_style(pressed_fill, edge.darkened(0.12), border))
	button.add_theme_stylebox_override(
		"hover_pressed", _word_style(pressed_fill, edge.darkened(0.12), border))
	button.add_theme_stylebox_override("disabled", _word_style(fill, edge, border))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _style_answer_button(button: Button, state: String) -> void:
	_apply_word_style(button, state)


func _paint_word(index: int, active: bool) -> void:
	if index < 0 or index >= _word_buttons.size():
		return
	_apply_word_style(_word_buttons[index], "highlight" if active else "normal")


func _normalise_word(value: String) -> String:
	# Displayed tokens keep sentence capitalization ("It", "The") while the approved
	# answer keys use the target-word form ("it", "the"). Compare the WORD, not the
	# rendered spelling: strip surrounding punctuation and case-fold both sides.
	return value.strip_edges().to_lower().trim_suffix(".").trim_suffix(",") \
		.trim_suffix("!").trim_suffix("?")


func _on_word_pressed(word: String, chosen: Button) -> void:
	if answered or completed or phase != "gameplay":
		return
	var cue_node: Control = find_child("FirstWordCue", true, false) as Control
	if cue_node != null:
		cue_node.visible = false
	last_tapped_word = word
	var answer: String = str(_current_item()["answer"])
	var correct: bool = _normalise_word(word) == _normalise_word(answer)
	answered = true
	_generation += 1
	WordTrailAudio.stop()
	for button: Button in _word_buttons:
		_style_answer_button(button, "neutral")
	if correct:
		# First-try scoring (approved D2): only a first-attempt correct earns a star.
		if not tried_item:
			stars += 1
		_refresh_star_count()
		_correct_button = chosen
		_style_answer_button(chosen, "correct")
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
	else:
		tried_item = true
		# Case-insensitive dedup: the same word missed in both parts
		# ("it" vs "It") must not be recorded twice.
		var already_missed: bool = false
		for missed_word: String in missed:
			if _same_word_state(missed_word, answer):
				already_missed = true
				break
		if not already_missed:
			missed.append(answer)
		_style_answer_button(chosen, "wrong")
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_wrong_taps += 1
		if _wrong_taps >= 2:
			# Repeated mistake: offer the more specific hint (never the answer).
			_hint_level = mini(2, _hint_level + 1)
			_apply_hint_level()
	_set_guide_reaction(GUIDE_CORRECT_TEXT if correct else GUIDE_WRONG_TEXT)
	_show_feedback(correct, answer, _wrong_taps)
	_animate_word_feedback(chosen, correct)
	for button: Button in _word_buttons:
		if is_instance_valid(button):
			button.disabled = correct
	if correct:
		# NEXT appears immediately (dimmed/disabled) so the learner sees where
		# to go next; it enables only when the read-along finishes.
		var next_btn: Button = find_child("NextButton", true, false) as Button
		if next_btn != null:
			next_btn.visible = true
			next_btn.disabled = true
		# NEXT is revealed only after the required second reading / read-along finishes.
		_read_sentence_again()
	else:
		answered = false


func _clear_feedback() -> void:
	var panel: PanelContainer = find_child("FeedbackPanel", true, false) as PanelContainer
	if panel == null:
		return
	for child: Node in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	_feedback_label = null
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())


func _show_feedback(correct: bool, answer: String, wrong_taps: int = 0) -> void:
	_clear_feedback()
	var panel: PanelContainer = find_child("FeedbackPanel", true, false) as PanelContainer
	if panel == null:
		return
	var box: StyleBoxFlat = _flat_box(
		Color(0.86, 0.97, 0.88) if correct else Color(1.0, 0.86, 0.88), int(round(UIKit.px(12.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	box.border_color = Color(0.30, 0.62, 0.32) if correct else Color(0.78, 0.36, 0.40)
	panel.add_theme_stylebox_override("panel", box)
	panel.visible = true
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	var reward: Control = null
	if correct:
		reward = ArtLibrary.sprite(
			ArtLibrary.UI_STAR, Vector2(UIKit.px(28.0), UIKit.px(28.0)))
		reward.name = "RewardStar"
		row.add_child(reward)
	else:
		# Supportive, not punishing: a hint bulb instead of a red star.
		var bulb: HintBulb = HintBulb.new()
		bulb.name = "WrongHint"
		bulb.custom_minimum_size = Vector2(UIKit.px(28.0), UIKit.px(28.0))
		reward = bulb
		row.add_child(reward)
	var feedback_text: String = WRONG_FEEDBACK_2 if wrong_taps >= 2 else WRONG_FEEDBACK
	if correct:
		feedback_text = "Great job! You found '%s': %s" % [
			answer, str(_current_item().get("sentence", ""))]
	var label: Label = UIKit.body_medium_label(feedback_text, 16, true, true)
	label.name = "Feedback"
	label.add_theme_font_size_override("font_size", int(round(22.0 * UIKit.scale)))
	label.add_theme_color_override("font_color", GREEN if correct else RED)
	label.add_theme_constant_override("outline_size", 0)
	# Explicit min width: a shrink-center wrap label would otherwise collapse
	# to its longest word and wrap to dozens of lines, exploding the panel.
	label.custom_minimum_size = Vector2(UIKit.px(560.0), 0.0)
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	panel.add_child(row)
	_feedback_label = label
	_animate_feedback_panel(panel)
	if reward != null:
		_animate_reward(reward)


func _on_next_pressed() -> void:
	# NEXT is only legitimate after the read-along completes. Physical taps
	# already obey the hidden/disabled button, but stale or synthetic emits
	# must not skip items or overflow the counter past completion.
	if completed or phase != "gameplay" or not read_along_done:
		return
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	# Log the boundary state so a field report of a Part-2 exit can be matched
	# against the exact transition that ran (see Phase 2 investigation).
	print("SIMULATE next item_index=%d->%d stars=%d phase=%s" % [
		item_index, item_index + 1, stars, phase])
	item_index += 1
	if item_index >= ITEMS.size():
		_finish()
		return
	if item_index == 10:
		part_transition_pending = true
		_rebuild()
		return
	_rebuild()
	_start_item(str(_current_item().get("mode", "listen")) == "listen")


func _finish() -> void:
	if completed:
		return
	completed = true
	Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
	# Step-3 record (approved D7): existing keys preserved, correct max-merged
	# (weaker replay never lowers stored best), attempts increments once.
	var data: Dictionary = GameState.home_word_corner.duplicate(true)
	var existing: Dictionary = {}
	var previous: Variant = data.get("step3", {})
	if typeof(previous) == TYPE_DICTIONARY:
		existing = (previous as Dictionary).duplicate(true)
	data["step3"] = {
		"correct": maxi(int(existing.get("correct", 0)), stars),
		"total": ITEMS.size(),
		"attempts": int(existing.get("attempts", 0)) + 1,
		"missed": missed.duplicate(),
		"completed": true,
	}
	GameState.home_word_corner = data
	GameState.save_progress()
	_rebuild()


func _on_home_pressed() -> void:
	home_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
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


func _pill_button(text: String, primary: bool, min_size: Vector2) -> Button:
	var node: Button = Button.new()
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(min_size.x), UIKit.px(UIKit.MIN_TOUCH.x)),
		maxf(UIKit.px(min_size.y), _touch_floor()))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override("font_size", _fs(18, 18))
	var ink: Color = CREAM if primary else INK
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, ink)
	var fill: Color = LEAF if primary else CREAM
	var edge: Color = LEAF_DEEP if primary else WOOD_DARK
	var radius: int = int(round(UIKit.px(20.0)))
	var normal: StyleBoxFlat = _flat_box(fill, radius)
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
	pressed.bg_color = fill.darkened(0.10)
	node.add_theme_stylebox_override("pressed", pressed)
	node.add_theme_stylebox_override("hover_pressed", pressed.duplicate())
	var disabled_box: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	disabled_box.bg_color = fill.darkened(0.35)
	node.add_theme_stylebox_override("disabled", disabled_box)
	node.add_theme_color_override(
		"font_disabled_color", Color(ink, 0.6))
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return node


## Circular blue speaker button (transparent hit area, drawn glyph disc inside)
## used for sentence playback and replay, in the LEARN reference style.
func _listen_button() -> Button:
	var node: Button = Button.new()
	node.text = ""
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var btn_px: float = _lv(88.0, 88.0, 88.0)
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(btn_px), _touch_floor()),
		maxf(UIKit.px(btn_px), _touch_floor()))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		node.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var glyph: SpeakerGlyph = SpeakerGlyph.new()
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(glyph)
	node.add_child(glyph)
	return node


func _word_button(text: String, index: int = 0) -> Button:
	var node: Button = Button.new()
	node.name = "Word_%d_%s" % [index, text]
	node.set_meta("base_fill", WORD_NORMAL_COLOR)
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var word_w: float = clampf(
		58.0 + float(text.length()) * 13.0, _lv(104.0, 86.0, 78.0), 150.0)
	var word_h: float = _lv(88.0, 88.0, 88.0)
	# Width floor: full physical floor at normal widths; at narrow widths the
	# five-token sentence row cannot fit five 88px-physical buttons, so keep the
	# authored tier widths there (height floor still applies everywhere).
	var width_floor: float = _touch_floor() if _layout_size().x >= 1100.0 \
		else _lv(100.0, 88.0, 80.0)
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(word_w), width_floor),
		maxf(UIKit.px(word_h), _touch_floor()))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override("font_size", _fs(32, 30))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		node.add_theme_color_override(state, INK)
	_paint_word_button(node, false)
	return node


func _paint_word_button(node: Button, _active: bool) -> void:
	_apply_word_style(node, "normal")


## Blue replay disc drawn on a transparent button (LEARN SpeakerGlyph), so the
## speaker reads at reference size while the hit area stays a full touch target.
class SpeakerGlyph extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 1.0 or r.size.y <= 1.0:
			return
		var radius: float = minf(r.size.x, r.size.y) * 0.42
		var centre: Vector2 = r.get_center()
		var ink: Color = Color(0.10, 0.22, 0.40)
		draw_circle(centre, radius, Color(0.12, 0.37, 0.74))
		draw_arc(centre, radius, 0.0, TAU, 32, ink, maxf(2.0, UIKit.px(3.0)), true)
		draw_arc(centre, radius * 0.78, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, 0.16), maxf(2.0, UIKit.px(3.0)), true)
		var s: float = radius * 0.55
		var speaker: PackedVector2Array = PackedVector2Array([
			centre + Vector2(-s * 1.15, -s * 0.42), centre + Vector2(-s * 0.50, -s * 0.42),
			centre + Vector2(s * 0.25, -s), centre + Vector2(s * 0.25, s),
			centre + Vector2(-s * 0.50, s * 0.42), centre + Vector2(-s * 1.15, s * 0.42)])
		speaker.append(speaker[0])
		draw_colored_polygon(speaker, CREAM)
		draw_polyline(speaker, ink, maxf(1.0, UIKit.px(1.5)), true)
		draw_arc(centre + Vector2(s * 0.18, 0.0), s * 0.62, -0.9, 0.9, 12, CREAM,
			maxf(2.0, UIKit.px(4.0)), true)
		draw_arc(centre + Vector2(s * 0.18, 0.0), s * 1.02, -0.8, 0.8, 12, CREAM,
			maxf(2.0, UIKit.px(4.0)), true)


## Hand-drawn lightbulb that reads clearly at every supported landscape size.
## Drawing it in code avoids adding a new asset and keeps the warm wood/gold palette.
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
		var ray_colour: Color = Color(0.90, 0.60, 0.10)
		for index: int in 8:
			var angle: float = TAU * float(index) / 8.0
			var direction: Vector2 = Vector2(cos(angle), sin(angle))
			draw_line(centre + direction * radius * 1.24,
				centre + direction * radius * 1.58, ray_colour, ray_width, true)
		draw_circle(centre, radius, Color(1.0, 0.85, 0.28))
		draw_arc(centre, radius, 0.0, TAU, 24, Color(0.62, 0.38, 0.06),
			maxf(1.5, UIKit.px(2.0)), true)
		var filament: float = maxf(1.5, UIKit.px(2.0))
		var tip: Vector2 = centre + Vector2(0.0, -radius * 0.32)
		var foot: float = radius * 0.36
		draw_line(centre + Vector2(-foot, foot), tip, Color(0.76, 0.40, 0.08), filament, true)
		draw_line(tip, centre + Vector2(foot, foot), Color(0.76, 0.40, 0.08), filament, true)
		var base_y: float = centre.y + radius * 0.86
		var base_h: float = r.size.y * 0.13
		var base_w: float = radius * 0.52
		var base: PackedVector2Array = PackedVector2Array([
			Vector2(centre.x - base_w, base_y), Vector2(centre.x + base_w, base_y),
			Vector2(centre.x + base_w * 0.72, base_y + base_h),
			Vector2(centre.x - base_w * 0.72, base_y + base_h)])
		draw_colored_polygon(base, Color(0.70, 0.44, 0.14))
		draw_line(Vector2(base[0].x, base_y + base_h * 0.5),
			Vector2(base[1].x, base_y + base_h * 0.5),
			Color(0.42, 0.24, 0.06), filament, true)


## Small tail connecting the guide's speech bubble to her illustration.
class BubbleTail extends Control:
	var apex_fraction: float = 0.35

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 1.0 or r.size.y <= 1.0:
			return
		var points: PackedVector2Array = PackedVector2Array([
			Vector2(0.0, 0.0), Vector2(r.size.x, 0.0), Vector2(r.size.x * apex_fraction, r.size.y)])
		draw_colored_polygon(points, CREAM)
		points.append(points[0])
		draw_polyline(points, Color(0.92, 0.66, 0.28), maxf(1.0, UIKit.px(2.0)), true)


## Numbered badge for the teaching instructions.
class NumberBadge extends Control:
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
		draw_arc(centre, radius, 0.0, TAU, 20, Color(0.30, 0.16, 0.06), maxf(1.0, UIKit.px(1.5)), true)
		var font: Font = UIKit.font_display_face()
		if font == null:
			return
		var font_size: int = clampi(int(minf(r.size.x, r.size.y) * 0.55), 10, 20)
		var text: String = str(number)
		var measured: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
		draw_string(font, centre - Vector2(measured.x * 0.5, -font_size * 0.32), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color.WHITE)

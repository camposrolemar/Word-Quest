extends Node
## Focused regression test for Session 1 HOME / SIMULATE (Word Corner, Activity 3).
##
## Run standalone:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 7200 \
##       scenes/ui/test_word_corner_simulate_harness.tscn \
##       -- --test-save-dir=user://__test_saves__/word_corner_simulate/local
##
## Flow: route -> intro (discussion, five instruction cards, remember, START,
## live 3D HOME presentation) -> content/capitalization -> layouts at 7 sizes
## -> all 20 items (Part 1 listen / Part 2 follow, sequential highlighting,
## exact feedback, one-star + duplicate protection) -> completion save,
## PRACTICE AGAIN, BACK TO HOME.

const SCREEN: String = "res://scenes/ui/WordCornerSimulate.tscn"
const HUB_SCREEN: String = "res://scenes/ui/HomeWordCorner.tscn"
const EXPECTED: Array = [
	["It is a bag.", "it", "listen", "IT", "bag"],
	["It is a bag.", "is", "listen", "IS", "bag"],
	["It is a bag.", "a", "listen", "A", "bag"],
	["The bag is here.", "the", "listen", "THE", "bag_here"],
	["I go to the room.", "to", "listen", "TO", "child_room"],
	["It is a toy.", "it", "listen", "IT", "toy"],
	["It is a toy.", "is", "listen", "IS", "toy"],
	["It is a book.", "a", "listen", "A", "book"],
	["The bag is red.", "the", "listen", "THE", "red_bag"],
	["I go to the door.", "to", "listen", "TO", "child_door"],
	["It is a bag.", "It", "look", "IT", "bag"],
	["It is a bag.", "is", "look", "IS", "bag"],
	["It is a bag.", "a", "look", "A", "bag"],
	["The bag is red.", "The", "look", "THE", "red_bag"],
	["The bag is red.", "is", "look", "IS", "red_bag"],
	["I go to the room.", "to", "look", "TO", "child_room"],
	["It is a toy.", "It", "look", "IT", "toy"],
	["It is a toy.", "a", "look", "A", "toy"],
	["The book is here.", "the", "look", "THE", "book_here"],
	["I go to the door.", "to", "look", "TO", "child_door"],
]
## Gate 4B: picture key -> resolved 3D model path (WordClue3D.MODEL_PATHS).
const EXPECTED_3D_MODELS: Dictionary = {
	"bag": "res://assets/models/word_corner/backpack_blue_final.glb",
	"red_bag": "res://assets/models/word_corner/backpack_red_final.glb",
	"bag_here": "res://assets/models/word_corner/backpack_here_final.glb",
	"book": "res://assets/models/story_props/book2_open_quaternius.glb",
	"book_here": "res://assets/models/word_corner/book_here_final.glb",
	"child_room": "res://assets/models/word_corner/child_room_final.glb",
	"child_door": "res://assets/models/word_corner/child_door_final.glb",
	"toy": "res://assets/models/word_corner/word_quest_teddy_bear.glb",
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
const LISTEN_HINT: String = "Listen carefully. Find the same word in the sentence."
const LOOK_HINT: String = "Look closely at the sentence. Find the word being asked for."
const HINT_LISTEN_1: String = "Listen to the sentence again. Find the same word you heard."
const HINT_LISTEN_2: String = "Look at the picture. It tells what the sentence is about. Then listen for the word."
const HINT_LOOK_FIRST_1: String = "Look at the beginning of the sentence."
const HINT_LOOK_FIRST_2: String = "The first word is at the very beginning. Tap it."
const HINT_LOOK_1: String = "Look at the sentence. Which word matches the word the app asked for?"
const HINT_LOOK_2: String = "Say each word in your head. Tap the word the app asked for."
const INTRO_TITLE: String = "Let's read a sentence together!"
const EMPTY_FEEDBACK_TEXT: String = "Tap the word in the sentence. You can listen again."
const WELCOME_TEXT: String = "Hello, AWD! Let's read sentences together!"
const GUIDE_CORRECT_TEXT: String = "Great job! Well done!"
const GUIDE_WRONG_TEXT: String = "Good try! Listen again."
const CORRECT_FEEDBACK: String = "Excellent! You found the word!"
const WRONG_FEEDBACK: String = "Try again! Listen carefully and find the word."
const WRONG_FEEDBACK_2: String = "Almost! Look at the sentence. You can do it!"
const WORD_NORMAL_COLOR: Color = Color(1.0, 0.96, 0.84)
const WORD_CORRECT_COLOR: Color = Color(0.84, 0.96, 0.87)
const WORD_WRONG_COLOR: Color = Color(1.0, 0.82, 0.85)
## Logical canvas sizes under canvas_items+expand (approved D8): landscape
## windows always produce a 720-tall logical canvas whose width follows the
## aspect (16:9=1280, 16:10=1229, 20:9=1600, 4:3=960); portrait 600x800 physical
## expands to 1280x1707 logical. Physical-pixel compliance on small windows is
## verified by windowed captures, not by these logical-size harnesses.
const SIZES: Array = [
	Vector2(1280, 720), Vector2(1229, 720), Vector2(1600, 720),
	Vector2(960, 720), Vector2(1280, 1707)]

var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_word_corner_simulate")
	get_tree().current_scene = null
	WordCornerSimulate.suppress_navigation = true
	WordCornerSimulate.highlight_seconds = 0.01
	GameState.reset_progress()
	GameState.set_profile("AWD", "girl")
	await get_tree().process_frame

	await _check_route()
	await _check_intro_and_presentation()
	await _check_voice_bank()
	await _check_content()
	await _check_capitalization()
	for size: Vector2 in SIZES:
		await _check_layout(size)
	await _check_items()
	await _check_svg_fallback()
	await _check_sequential_playthrough()
	await _check_interruptions()
	await _check_production_timing()
	await _check_completion_and_home()

	WordCornerSimulate.suppress_navigation = false
	WordCornerSimulate.force_svg_pictures = false
	WordCornerSimulate.highlight_seconds = 0.42
	if not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - SIMULATE teaches 20 sentence items with stars and hub return.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d SIMULATE error(s)." % _failures)
	get_tree().quit(1)


func _build(size: Vector2) -> Array:
	UIKit.forced_viewport_size = size
	UIKit.begin(size)
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(int(size.x), int(size.y))
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var screen: Control = (load(SCREEN) as PackedScene).instantiate() as Control
	viewport.add_child(screen)
	for frame: int in 6:
		await get_tree().process_frame
	return [viewport, screen]


func _release(viewport: SubViewport) -> void:
	viewport.queue_free()
	await get_tree().process_frame
	UIKit.forced_viewport_size = Vector2.ZERO


## Drives the real START SIMULATION transition into gameplay.
func _start_gameplay(screen: Control) -> void:
	var start: Button = screen.find_child(
		"StartSimulationButton", true, false) as Button
	if start != null:
		start.pressed.emit()
	for frame: int in 3:
		await get_tree().process_frame
	var part1_btn: Button = screen.find_child(
		"Part1StartButton", true, false) as Button
	_check(part1_btn != null, "Part 1 introduction shows its start button")
	if part1_btn != null:
		part1_btn.pressed.emit()
	for frame: int in 3:
		await get_tree().process_frame


## Gate 4B fallback seam: with force_svg_pictures on, a mapped 3D clue must
## degrade to its original SVG TextureRect (assets are never deleted/moved).
func _check_svg_fallback() -> void:
	WordCornerSimulate.force_svg_pictures = true
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	await _start_gameplay(screen)
	await get_tree().process_frame
	await get_tree().process_frame
	var picture: Control = screen.find_child("BagPicture", true, false) as Control
	_check(picture is TextureRect and picture.get_meta("picture_key", "") == "bag",
		"SVG fallback seam: bag clue uses the SVG TextureRect")
	WordCornerSimulate.force_svg_pictures = false
	await _release(viewport)


func _check_route() -> void:
	var hub: Control = (load(HUB_SCREEN) as PackedScene).instantiate() as Control
	add_child(hub)
	await get_tree().process_frame
	var card: Control = hub.find_child("Card_step3", true, false) as Control
	_check(card != null, "hub has a third activity card")
	if card != null:
		var wired: bool = false
		var shows_simulate: bool = false
		for label: Label in _labels(card):
			if label.text == "SIMULATE":
				shows_simulate = true
		_check(shows_simulate, "third card shows the SIMULATE action")
		for child: Node in card.get_children():
			if child is Button:
				for connection: Dictionary in (child as Button).pressed.get_connections():
					var callback: Callable = connection.get("callable", Callable()) as Callable
					if callback.is_valid() and callback.get_method() == "_open_word_corner_simulate":
						wired = true
		_check(wired, "third card opens the SIMULATE activity")
	var overlay_script: Script = load("res://scripts/gameplay/activity_overlay.gd") as Script
	var hosted: Array = overlay_script.get_script_constant_map().get("HOSTED_SCREENS", []) as Array
	_check(hosted.has(SCREEN), "SIMULATE is registered as a hosted screen")
	hub.queue_free()
	await get_tree().process_frame


func _check_intro_and_presentation() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control

	# Default phase is the intro; gameplay has not started yet.
	_check(str(screen.get("phase")) == "intro", "screen opens on the intro phase")
	_check(screen.find_child("TeachingPanel", true, false) == null,
		"no teaching panel before START")
	var discussion: Control = screen.find_child("DiscussionPanel", true, false) as Control
	_check(discussion != null and discussion.visible, "discussion panel is shown first")
	var dtitle: Label = screen.find_child("DiscussionTitle", true, false) as Label
	_check(dtitle != null and dtitle.text == INTRO_TITLE,
		"discussion title is exact (got '%s')" % ("null" if dtitle == null else dtitle.text))
	var dtext: Label = screen.find_child("DiscussionText", true, false) as Label
	_check(dtext != null and dtext.text.contains("find small words")
		and dtext.text.contains("AWD is at home."),
		"discussion explains the activity in simple words and the home setting")
	var intro_bag: Control = screen.find_child("IntroBagPicture", true, false) as Control
	_check(intro_bag is WordClue3D
		and str(intro_bag.get_meta("model_path", ""))
			== "res://assets/models/word_corner/backpack_blue_final.glb",
		"intro shows the 3D blue backpack beside the model sentence")
	var model: Label = screen.find_child("DiscussionModelText", true, false) as Label
	_check(model != null and model.text == "It is a bag.",
		"discussion model sentence is exact (got '%s')" % ("null" if model == null else model.text))
	var q1: Label = screen.find_child("DiscussionQuestion_1", true, false) as Label
	var q2: Label = screen.find_child("DiscussionQuestion_2", true, false) as Label
	_check(q1 != null and q1.text == "Who is at home?", "discussion question 1 is exact")
	_check(q2 != null and q2.text == "Which word tells us what the sentence is about?",
		"discussion question 2 is exact")
	for word: String in ["the", "a", "to", "is", "it"]:
		var chip: Control = screen.find_child("TargetChip_%s" % word, true, false) as Control
		_check(chip != null, "target chip '%s' is shown" % word)

	# Five titled instruction cards in exact order with exact texts.
	var order: Array[int] = []
	var card_nodes: Array[Control] = []
	for index: int in 5:
		var card: Control = screen.find_child(
			"InstructionCard_%d" % (index + 1), true, false) as Control
		_check(card != null, "instruction card %d exists" % (index + 1))
		if card != null:
			card_nodes.append(card)
			var title: Label = screen.find_child(
				"InstructionTitle_%d" % (index + 1), true, false) as Label
			_check(title != null and title.text == CARD_TITLES[index],
				"card %d title is '%s'" % [index + 1, CARD_TITLES[index]])
			var body: Label = screen.find_child(
				"InstructionText_%d" % (index + 1), true, false) as Label
			_check(body != null and body.text == INSTRUCTIONS[index],
				"card %d body is exact" % (index + 1))
	card_nodes.sort_custom(func(a: Control, b: Control) -> bool:
		return a.get_global_rect().position.x < b.get_global_rect().position.x \
			or (a.get_global_rect().position.y < b.get_global_rect().position.y
			and absf(a.get_global_rect().position.x - b.get_global_rect().position.x) < 4.0))
	for c: Control in card_nodes:
		order.append(int(str(c.name).substr(15)))
	_check(order == [1, 2, 3, 4, 5],
		"instruction cards run LISTEN/LOOK/FIND/FOLLOW/READ (got %s)" % str(order))
	_check(screen.find_child("LookPicture", true, false) != null,
		"LOOK card shows the blue backpack picture")

	var reminder: Label = screen.find_child("ReminderText", true, false) as Label
	_check(reminder != null and reminder.text == REMINDER,
		"remember panel text is exact")
	var step: Label = screen.find_child("StepLabel", true, false) as Label
	_check(step != null and step.text.contains("STEP 3") and step.text.contains("SIMULATE"),
		"step ribbon reads STEP 3 - SIMULATE")
	var targets: Label = screen.find_child("TargetWordList", true, false) as Label
	_check(targets != null and targets.text.contains("the") and targets.text.contains("it"),
		"target word ribbon lists the five words")

	var start_btn: Button = screen.find_child(
		"StartSimulationButton", true, false) as Button
	_check(start_btn != null and start_btn.size.x >= 44.0 and start_btn.size.y >= 44.0,
		"START SIMULATION is a comfortable touch target")

	# Live 3D HOME presentation (same contract as LEARN/EXPLORE).
	var backdrop: SubViewportContainer = screen.find_child(
		"RoomBackdrop", true, false) as SubViewportContainer
	_check(backdrop != null, "RoomBackdrop is the live 3D SubViewport container")
	var inner: SubViewport = screen.find_child(
		"RoomBackdropViewport", true, false) as SubViewport
	_check(inner != null and inner.own_world_3d, "presentation viewport uses its own 3D world")
	var home_root: Node3D = screen.find_child("HomeRoot", true, false) as Node3D
	_check(home_root != null, "production Filipino HOME is built in the presentation")
	if home_root != null:
		_check(home_root.find_child("SofaBase", true, false) != null, "HOME interior has the sofa")
		_check(home_root.find_child("HomeDoorHinge", true, false) != null,
			"HOME interior has the wooden door")
		_check(home_root.find_child("BlueSchoolBag", true, false) != null,
			"blue school bag prop is present")
		_check(home_root.find_child("HomeInteriorZone", true, false) == null,
			"village camera interior zone is pruned from the presentation copy")
	var girl: Node = screen.find_child("WordCornerGuide", true, false)
	_check(girl != null, "existing Player3D girl avatar guides SIMULATE")
	if girl != null:
		_check(not bool(girl.get("simulate_physics")), "girl avatar physics is disabled")
		_check(not bool(girl.get("control_enabled")), "girl avatar controls are disabled")
		_check(bool(girl.get("visible")), "girl avatar is visible")
		var player: Node = girl.get_node_or_null("Model/PrototypeAnimPlayer")
		_check(player != null and bool(player.call("is_playing")),
			"girl avatar idle animation is playing")
	_check(screen.find_child("GuideFigure", true, false) == null,
		"no 2D guide figure substitutes for the 3D girl")
	_check(screen.find_child("GuideSlot", true, false) != null
		and screen.find_child("GuideSlot", true, false).visible,
		"guide rail reserves the girl's space in landscape")

	# START transitions to gameplay; the presentation is NOT rebuilt.
	var roots_before: int = _count_named(screen, "HomeRoot")
	await _start_gameplay(screen)
	_check(str(screen.get("phase")) == "gameplay", "START enters the gameplay phase")
	_check(screen.find_child("TeachingPanel", true, false) != null,
		"teaching panel appears after START")
	_check(screen.find_child("DiscussionPanel", true, false) == null,
		"discussion panel is gone during gameplay")
	_check(_count_named(screen, "HomeRoot") == roots_before and roots_before == 1,
		"3D HOME is built exactly once across START rebuild")
	viewport.size = Vector2i(1024, 600)
	for frame: int in 6:
		await get_tree().process_frame
	_check(_count_named(screen, "HomeRoot") == 1,
		"3D HOME is still built exactly once after a resize rebuild")
	await _release(viewport)


func _check_content() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	await _start_gameplay(screen)
	var title: Label = screen.find_child("PlayerTitle", true, false) as Label
	_check(title != null and title.text == "AWD's Word Corner",
		"dynamic player name is shown (got '%s')" % [
			"null" if title == null else title.text])
	_check(_font_at_least(
		screen.find_child("TitleName", true, false) as Label, 22),
		"main title uses a readable display font")
	_check(_star_text(screen) == "Stars: 0 / 20",
		"initial counter reads 'Stars: 0 / 20'")
	_check(screen.find_child("BagPicture", true, false) != null, "bag picture is shown")
	_check(screen.find_child("SentenceText", true, false) != null, "sentence is shown")
	_check(screen.find_child("DiscussionPanel", true, false) == null,
		"discussion panel is absent during gameplay")
	for index: int in INSTRUCTIONS.size():
		var label: Label = screen.find_child(
			"InstructionText_%d" % (index + 1), true, false) as Label
		_check(label != null and label.text == INSTRUCTIONS[index],
			"gameplay strip instruction %d has the exact wording" % (index + 1))
	_check(screen.find_child("Feedback", true, false) == null,
		"no permanent feedback is shown before answering")
	var prompt: Label = screen.find_child("PromptText", true, false) as Label
	_check(prompt != null and not prompt.text.is_empty(),
		"main prompt remains visible above the activity")
	_check(not _collect_text(screen).contains("Now tap the word you heard."),
		"redundant secondary tapping text is absent")
	var part: Label = screen.find_child("PartLabel", true, false) as Label
	_check(part != null and part.text.contains("PART 1"),
		"part label starts at PART 1 (got '%s')" % ("null" if part == null else part.text))

	var hint_panel: PanelContainer = screen.find_child("HintPanel", true, false) as PanelContainer
	var hint_text: Label = screen.find_child("HintText", true, false) as Label
	var hint_label: Label = screen.find_child("HintLabel", true, false) as Label
	var bulb: Control = screen.find_child("HintBulb", true, false) as Control
	_check(hint_panel != null and hint_panel.visible, "a dedicated HINT panel is visible")
	_check(bulb != null and bulb.size.x > 0.0 and bulb.size.y > 0.0,
		"a large lightbulb icon is drawn inside the hint")
	_check(hint_label != null and hint_label.text == "HINT" and hint_label.visible,
		"the HINT label is clearly visible")
	_check(hint_text != null and hint_text.text == LISTEN_HINT,
		"the first item teaches the LISTEN strategy in its hint")
	_check(_font_at_least(hint_text, 13), "hint text is readable for Grade 3")
	if hint_panel != null:
		var hint_style: StyleBoxFlat = hint_panel.get_theme_stylebox("panel") as StyleBoxFlat
		_check(hint_style != null and hint_style.bg_color.r > 0.9
			and hint_style.bg_color.g > 0.85 and hint_style.bg_color.b < 0.85,
			"hint uses a warm yellow/gold background")
		var teaching: Control = screen.find_child("TeachingPanel", true, false) as Control
		_check(teaching == null or teaching.get_global_rect().encloses(
			hint_panel.get_global_rect()), "hint sits inside the teaching activity")
	var sentence: Control = screen.find_child("SentenceText", true, false) as Control
	_check(hint_panel != null and sentence != null and
		hint_panel.get_global_rect().end.y <= sentence.get_global_rect().position.y + 1.0,
		"hint is placed directly above the sentence")

	var feedback_panel: PanelContainer = screen.find_child(
		"FeedbackPanel", true, false) as PanelContainer
	_check(feedback_panel != null and feedback_panel.get_child_count() == 0
		and feedback_panel.get_theme_stylebox("panel") is StyleBoxEmpty,
		"the reserved feedback region is empty and uncoloured initially")
	_check(_feedback_region_geometry(screen) != Rect2(),
		"a reserved feedback/action region exists in the activity")
	_check(not _collect_text(screen).contains(EMPTY_FEEDBACK_TEXT),
		"the neutral 'tap the word' placeholder has been removed")

	var group: Control = screen.find_child("SentenceWordGroup", true, false) as Control
	_check(group != null and sentence != null
		and group.get_global_rect().encloses(sentence.get_global_rect()),
		"tappable sentence sits inside the learning group")
	var first_btn: Button = _word_buttons(screen)[0] \
		if not _word_buttons(screen).is_empty() else null
	_check(first_btn != null and sentence != null
		and sentence.get_global_rect().encloses(first_btn.get_global_rect()),
		"sentence words are tappable inside the sentence")
	_check(sentence != null and group != null and absf(
		sentence.get_global_rect().get_center().x - group.get_global_rect().get_center().x) <= 2.0,
		"sentence is centred with the answer cards")
	for button: Button in _buttons(screen):
		if button.name.begins_with("Word_"):
			var normal: StyleBoxFlat = button.get_theme_stylebox("normal") as StyleBoxFlat
			var pressed: StyleBoxFlat = button.get_theme_stylebox("pressed") as StyleBoxFlat
			_check(normal != null and pressed != null and normal.bg_color != pressed.bg_color,
				"answer card has a distinct pressed state")

	var guide: Label = screen.find_child("WelcomeText", true, false) as Label
	_check(guide != null and guide.text == WELCOME_TEXT,
		"guide starts with the welcome prompt (got '%s')" % (
			"null" if guide == null else guide.text))
	await _release(viewport)


## Explicit capitalization coverage: sentence-initial words ("It", "The") must be
## accepted for lowercase answer keys and vice versa.
func _check_capitalization() -> void:
	var normalise_built: Array = await _build(Vector2(1280, 720))
	var normalise_screen: Control = normalise_built[1] as Control
	for pair: Array in [["It", "it"], ["The", "the"], ["it", "it"], ["the", "the"]]:
		var normalised: String = str(normalise_screen.call("_normalise_word", str(pair[0])))
		_check(normalised == str(pair[1]),
			"normalisation maps '%s' to '%s' (got '%s')" % [
				str(pair[0]), str(pair[1]), normalised])
	await _release(normalise_built[0] as SubViewport)

	for spec: Array in [[0, "It"], [3, "The"], [10, "It"], [13, "The"], [16, "It"], [18, "the"]]:
		var built: Array = await _build(Vector2(1280, 720))
		var viewport: SubViewport = built[0] as SubViewport
		var screen: Control = built[1] as Control
		screen.set("phase", "gameplay")
		screen.set("item_index", int(spec[0]))
		screen.set("stars", 0)
		screen.call("_rebuild")
		await get_tree().process_frame
		var button: Button = _find_word_button(screen, str(spec[1]))
		_check(button != null, "capitalization case: visible word '%s' exists" % str(spec[1]))
		if button != null:
			button.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("stars")) == 1,
				"capitalization case: tapping '%s' is accepted" % button.text)
		await _release(viewport)


func _check_layout(size: Vector2) -> void:
	var built: Array = await _build(size)
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var tag: String = "%dx%d" % [int(size.x), int(size.y)]
	var landscape: bool = size.x > size.y
	var scroll: ScrollContainer = screen.find_child("PageScroll", true, false) as ScrollContainer
	var scrollable: bool = (scroll != null
		and scroll.get_v_scroll_bar().max_value > scroll.get_v_scroll_bar().page)

	# --- Intro phase at this size -------------------------------------------
	var tier_a: bool = size.x >= 1180.0 and size.y >= 660.0
	if landscape and tier_a:
		_check(scroll != null
			and scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED,
			"%s: intro needs no scrolling at the largest size" % tag)
	for section_name: String in ["DiscussionPanel", "InstructionCards", "RememberPanel", "StartRow"]:
		var section: Control = screen.find_child(section_name, true, false) as Control
		_check(section != null, "%s: intro section %s exists" % [tag, section_name])
	var reminder_intro: Label = screen.find_child("ReminderText", true, false) as Label
	_check(_font_at_least(reminder_intro, _font_floor(size, 15, 12, 11)),
		"%s: intro reminder font is readable" % tag)
	var start_btn: Button = screen.find_child(
		"StartSimulationButton", true, false) as Button
	_check(start_btn != null and start_btn.size.x >= 44.0 and start_btn.size.y >= 44.0,
		"%s: START SIMULATION is a comfortable touch target" % tag)
	if scroll != null and scrollable:
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
		await get_tree().process_frame
		await get_tree().process_frame
	var view_rect: Rect2 = scroll.get_global_rect() if scroll != null else Rect2(
		Vector2.ZERO, size)
	_check(reminder_intro != null and _rect_inside(reminder_intro.get_global_rect(), view_rect),
		"%s: REMEMBER is fully visible (after scrolling if needed)" % tag)
	_check(start_btn != null and _rect_inside(start_btn.get_global_rect(), view_rect),
		"%s: START SIMULATION is fully reachable" % tag)
	if landscape and tier_a:
		for section_name: String in ["TopRow", "HeaderRow", "DiscussionPanel", "InstructionCards", "RememberPanel", "StartRow"]:
			var section: Control = screen.find_child(section_name, true, false) as Control
			_check(section != null and _rect_inside(
				section.get_global_rect(), Rect2(Vector2.ZERO, size)),
				"%s: intro %s fits inside the Tier A viewport" % [tag, section_name])

	# --- Gameplay phase at this size ----------------------------------------
	await _start_gameplay(screen)
	scroll = screen.find_child("PageScroll", true, false) as ScrollContainer
	scrollable = (scroll != null
		and scroll.get_v_scroll_bar().max_value > scroll.get_v_scroll_bar().page)
	if landscape:
		_check(scroll != null and scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED,
			"%s: gameplay landscape never requires vertical scrolling" % tag)
	# Title sign yields cleanly in compact landscape: nothing of the sign paints,
	# while the sibling welcome bubble is unaffected (header is bubble-driven).
	var title_sign: Control = screen.find_child("TitleSign", true, false) as Control
	_check(title_sign != null, "%s: TitleSign node still exists" % tag)
	if landscape and size.y <= 800.0:
		_check(not title_sign.is_visible_in_tree(),
			"%s: title sign hidden in compact landscape" % tag)
		for sign_child_name: String in ["TitleInset", "TitleName", "TitleWords"]:
			var sign_child: Control = screen.find_child(
				sign_child_name, true, false) as Control
			_check(sign_child != null and not sign_child.is_visible_in_tree(),
				"%s: %s not painted in compact landscape" % [tag, sign_child_name])
	else:
		_check(title_sign.is_visible_in_tree(),
			"%s: title sign visible outside compact landscape" % tag)
	var bubble_host: Control = screen.find_child("BubbleHost", true, false) as Control
	_check(bubble_host != null and bubble_host.is_visible_in_tree()
		and _rect_inside(bubble_host.get_global_rect(), Rect2(Vector2.ZERO, size)),
		"%s: welcome bubble unaffected by title-sign yield" % tag)
	var instructions_panel: Control = screen.find_child("InstructionsPanel", true, false) as Control
	if instructions_panel == null:
		_check(landscape and size.x < 1100.0,
			"%s: instruction strip hidden by design at narrow landscape width" % tag)
	for index: int in 5:
		var instruction: Label = screen.find_child(
			"InstructionText_%d" % (index + 1), true, false) as Label
		if instruction != null and instructions_panel != null:
			_check(instructions_panel.get_global_rect().encloses(instruction.get_global_rect()),
				"%s: instruction %d fits inside its panel" % [tag, index + 1])
			_check(_font_at_least(
				instruction, _font_floor(size, 16, 13, 11)),
				"%s: instruction %d uses a readable font" % [tag, index + 1])
	_check(screen.find_child("DiscussionPanel", true, false) == null,
		"%s: no discussion panel during gameplay" % tag)
	var words: int = 0
	for button: Button in _buttons(screen):
		if button.name.begins_with("Word_") or button.text in ["It", "is", "a", "bag", "bag.", "The", "here", "here.", "I", "go", "to", "the", "room", "room.", "toy", "toy.", "book", "book.", "red", "door", "door."]:
			words += 1
			var rect: Rect2 = button.get_global_rect()
			_check(rect.position.x >= -1.0 and rect.end.x <= size.x + 1.0
				and rect.position.y >= -1.0 and rect.end.y <= size.y + 1.0,
				"%s: word '%s' is on screen" % [tag, button.text])
	_check(words >= 4, "%s: sentence words are tappable (%d)" % [tag, words])
	_check(_font_at_least(
		screen.find_child("PromptText", true, false) as Label,
		_font_floor(size, 18, 13, 11)),
		"%s: prompt font is readable" % tag)
	var first_word_btn: Button = _word_buttons(screen)[0] \
		if not _word_buttons(screen).is_empty() else null
	_check(first_word_btn != null
		and first_word_btn.get_theme_font_size("font_size") >= _font_floor(size, 26, 20, 12),
		"%s: sentence word font is readable" % tag)
	_check(_font_at_least(
		screen.find_child("ProgressText", true, false) as Label,
		_font_floor(size, 18, 13, 11)),
		"%s: item counter font is readable" % tag)
	_check(_font_at_least(
		screen.find_child("StarCount", true, false) as Label,
		_font_floor(size, 18, 13, 11)),
		"%s: star counter font is readable" % tag)
	_check(_star_text(screen) == "Stars: 0 / 20",
		"%s: star counter starts at zero" % tag)
	for button: Button in _buttons(screen):
		if button.text in ["It", "is", "a", "bag", "bag.", "The", "here", "here.", "I", "go", "to", "the", "room", "room.", "toy", "toy.", "book", "book.", "red", "door", "door."]:
			_check(button.get_theme_font_size("font_size") >= _font_floor(size, 28, 21, 12),
				"%s: answer '%s' has a readable font" % [tag, button.text])
	var listen_button: Button = screen.find_child("ListenButton", true, false) as Button
	_check(listen_button != null and listen_button.size.x >= 44.0
		and listen_button.size.y >= 44.0,
		"%s: LISTEN is a comfortable touch target" % tag)
	for button: Button in _buttons(screen):
		if button.text in ["It", "is", "a", "bag", "bag.", "The", "here", "here.", "I", "go", "to", "the", "room", "room.", "toy", "toy.", "book", "book.", "red", "door", "door."]:
			_check(button.size.x >= 44.0 and button.size.y >= 44.0,
				"%s: answer '%s' is a comfortable touch target" % [tag, button.text])
	var panel: Control = screen.find_child("TeachingPanel", true, false) as Control
	_check(panel != null and panel.get_global_rect().end.y <= size.y + 1.0,
		"%s: teaching panel is on screen" % tag)
	var home: Button = screen.find_child("HomeButton", true, false) as Button
	var home_min: float = 44.0 if landscape else 50.0
	_check(home != null and home.size.x >= home_min and home.size.y >= home_min,
		"%s: HOME button is accessible" % tag)

	if landscape:
		for section_name: String in [
			"TopRow", "HeaderRow", "TeachingPanel", "InstructionsPanel"]:
			var section: Control = screen.find_child(section_name, true, false) as Control
			if section_name == "InstructionsPanel" and size.x < 1100.0:
				# Approved narrow-landscape yield: strip hidden by design below
				# 1100 logical px (intro cards + in-card hint carry the guidance).
				_check(section == null,
					"%s: InstructionsPanel is hidden by design at narrow width" % tag)
			else:
				_check(section != null and _rect_inside(
					section.get_global_rect(), Rect2(Vector2.ZERO, size)),
					"%s: %s fits inside the landscape viewport" % [tag, section_name])
		var header_row: Control = screen.find_child("HeaderRow", true, false) as Control
		var activity: Control = screen.find_child("TeachingPanel", true, false) as Control
		var guidance: Control = screen.find_child("InstructionsPanel", true, false) as Control
		if header_row != null and activity != null:
			var header_gap: float = (activity.get_global_rect().position.y
				- header_row.get_global_rect().end.y)
			_check(header_gap >= -1.0 and header_gap <= 50.0,
				"%s: header-to-activity gap is balanced" % tag)
		if activity != null and guidance != null:
			var activity_gap: float = (guidance.get_global_rect().position.y
				- activity.get_global_rect().end.y)
			_check(activity_gap >= -1.0 and activity_gap <= 50.0,
				"%s: activity-to-instructions gap is balanced" % tag)
			var floor_gap: float = size.y - guidance.get_global_rect().end.y
			_check(floor_gap >= -1.0 and floor_gap <= 50.0,
				"%s: the illustrated floor area is not a large empty band" % tag)

	if scroll != null and scrollable:
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
		await get_tree().process_frame
		await get_tree().process_frame
	view_rect = scroll.get_global_rect() if scroll != null else Rect2(
		Vector2.ZERO, size)
	for index: int in 5:
		var instruction: Label = screen.find_child(
			"InstructionText_%d" % (index + 1), true, false) as Label
		if instruction != null:
			_check(_rect_inside(
				instruction.get_global_rect(), view_rect),
				"%s: instruction %d is fully visible after scrolling" % [tag, index + 1])
	_check(instructions_panel == null or _rect_inside(
		instructions_panel.get_global_rect(), view_rect),
		"%s: instruction panel is fully reachable" % tag)

	var hint_panel: Control = screen.find_child("HintPanel", true, false) as Control
	var hint_text: Label = screen.find_child("HintText", true, false) as Label
	var bulb: Control = screen.find_child("HintBulb", true, false) as Control
	var sentence_label: Control = screen.find_child("SentenceText", true, false) as Control
	_check(hint_panel != null and hint_panel.visible and bulb != null and bulb.size.x > 0.0,
		"%s: hint card with lightbulb is visible" % tag)
	_check(_font_at_least(hint_text, _font_floor(size, 14, 12, 10)),
		"%s: hint text is readable" % tag)
	_check(hint_panel != null and sentence_label != null and
		hint_panel.get_global_rect().end.y <= sentence_label.get_global_rect().position.y + 1.0,
		"%s: hint sits above the sentence" % tag)
	if landscape:
		_check(hint_panel != null and _rect_inside(
			hint_panel.get_global_rect(), Rect2(Vector2.ZERO, size)),
			"%s: hint is fully on screen" % tag)
	else:
		_check(hint_panel != null and hint_panel.size.x > 0.0 and hint_panel.size.y > 0.0,
			"%s: hint is laid out in the portrait fallback" % tag)

	var feedback_panel: PanelContainer = screen.find_child(
		"FeedbackPanel", true, false) as PanelContainer
	var next_button: Button = screen.find_child("NextButton", true, false) as Button
	var initial_region: Rect2 = _feedback_region_geometry(screen)
	var initial_teaching: Rect2 = _section_rect(screen, "TeachingPanel")
	var initial_instructions: Rect2 = _section_rect(screen, "InstructionsPanel")
	var initial_picture: Rect2 = _section_rect(screen, "PicturePanel")
	var initial_words: Rect2 = _section_rect(screen, "WordRow")
	_check(feedback_panel != null and feedback_panel.get_child_count() == 0
		and feedback_panel.get_theme_stylebox("panel") is StyleBoxEmpty,
		"%s: reserved feedback region is empty initially" % tag)
	_check(initial_region.size.y >= 40.0 and next_button != null and not next_button.visible,
		"%s: feedback/action region reserves space with NEXT hidden" % tag)
	var answer_word: String = str(EXPECTED[0][1])
	var wrong_word: String = ""
	for token: Variant in (screen.get("_word_tokens") as Array):
		if not _same_word(str(token), answer_word):
			wrong_word = str(token)
			break
	var wrong_button: Button = _find_word_button(screen, wrong_word)
	if wrong_button != null:
		wrong_button.pressed.emit()
		await get_tree().process_frame
		_check(feedback_panel.get_child_count() > 0
			and screen.find_child("Feedback", true, false) != null,
			"%s: retry feedback appears inside the reserved region" % tag)
		_check(_feedback_region_geometry(screen) == initial_region,
			"%s: feedback region geometry is unchanged after a wrong answer" % tag)
		_check(_section_rect(screen, "TeachingPanel") == initial_teaching
			and _section_rect(screen, "InstructionsPanel") == initial_instructions
			and _section_rect(screen, "PicturePanel") == initial_picture
			and _section_rect(screen, "WordRow") == initial_words,
			"%s: gameplay sections do not jump after a wrong answer" % tag)
		_check(not (screen.find_child("NextButton", true, false) as Button).visible,
			"%s: wrong answer never shows NEXT" % tag)
		_check(_star_text(screen) == "Stars: 0 / 20",
			"%s: wrong answer keeps the counter at zero" % tag)
		if landscape:
			_check(_sections_fit(screen, size),
				"%s: retry feedback does not push content off screen" % tag)
	screen.call("_rebuild")
	await get_tree().process_frame
	feedback_panel = screen.find_child("FeedbackPanel", true, false) as PanelContainer
	next_button = screen.find_child("NextButton", true, false) as Button
	initial_region = _feedback_region_geometry(screen)
	initial_teaching = _section_rect(screen, "TeachingPanel")
	initial_instructions = _section_rect(screen, "InstructionsPanel")
	var right_button: Button = _find_word_button(screen, answer_word)
	if right_button != null:
		right_button.pressed.emit()
		await get_tree().process_frame
		_check(feedback_panel != null and feedback_panel.get_child_count() > 0,
			"%s: success feedback appears inside the reserved region" % tag)
		_check(_feedback_region_geometry(screen) == initial_region,
			"%s: feedback region geometry is unchanged after a correct answer" % tag)
		_check(_section_rect(screen, "TeachingPanel") == initial_teaching
			and _section_rect(screen, "InstructionsPanel") == initial_instructions,
			"%s: gameplay sections do not jump after a correct answer" % tag)
		_check(_star_text(screen) == "Stars: 1 / 20",
			"%s: correct answer shows one star at every resolution" % tag)
		await get_tree().create_timer(0.2).timeout
		_check(next_button != null and next_button.visible,
			"%s: NEXT appears in the reserved action area" % tag)
		_check(_feedback_region_geometry(screen) == initial_region
			and _section_rect(screen, "TeachingPanel") == initial_teaching
			and _section_rect(screen, "InstructionsPanel") == initial_instructions,
			"%s: NEXT does not change the surrounding geometry" % tag)
		if landscape:
			_check(_sections_fit(screen, size),
				"%s: success feedback does not push content off screen" % tag)
	await _release(viewport)


## Records the highlight sequence during one LISTEN pass at a slowed timer.
func _record_highlight_sequence(screen: Control) -> Array[String]:
	var sequence: Array[String] = []
	var last_seen: String = ""
	var listen: Button = screen.find_child("ListenButton", true, false) as Button
	if listen != null:
		listen.pressed.emit()
	for frame: int in 600:
		await get_tree().process_frame
		var current: String = str(screen.get("last_highlight_word"))
		if current != last_seen and not current.is_empty():
			sequence.append(current)
			last_seen = current
		if bool(screen.get("follow_done")):
			break
	return sequence


func _check_items() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	await _start_gameplay(screen)
	var table: Array = screen.get_script().get_script_constant_map().get("ITEMS", []) as Array
	_check(table.size() == EXPECTED.size(), "twenty items are loaded (%d)" % table.size())
	for index: int in mini(table.size(), EXPECTED.size()):
		var row: Dictionary = table[index]
		var expected: Array = EXPECTED[index]
		_check(str(row["sentence"]) == str(expected[0])
			and str(row["answer"]) == str(expected[1])
			and str(row["mode"]) == str(expected[2])
			and str(row["target"]) == str(expected[3])
			and str(row["picture"]) == str(expected[4]),
			"item %d matches sentence, answer, mode, target and picture" % (index + 1))
		_check(_same_word(str(row["target"]), str(row["answer"])),
			"item %d target instruction matches its answer key" % (index + 1))

	# Sequential highlight order on representative items (slowed timer).
	WordCornerSimulate.highlight_seconds = 0.08
	for seq_index: int in [0, 4, 10, 18]:
		screen.set("item_index", seq_index)
		screen.set("stars", seq_index)
		screen.set("answered", false)
		screen.call("_rebuild")
		await get_tree().process_frame
		var tokens: Array = (screen.get("_word_tokens") as Array).duplicate()
		var sequence: Array[String] = await _record_highlight_sequence(screen)
		_check(sequence == tokens,
			"item %d highlights every word once, left to right (got %s)" % [
				seq_index + 1, str(sequence)])
	WordCornerSimulate.highlight_seconds = 0.01

	for index: int in EXPECTED.size():
		screen.set("phase", "gameplay")
		screen.set("part_transition_pending", false)
		screen.set("item_index", index)
		screen.set("stars", index)
		screen.set("answered", false)
		(screen.get("missed") as Array).clear()
		screen.call("_rebuild")
		await get_tree().process_frame
		var expected: Array = EXPECTED[index]
		var part_expected: String = "PART 1" if index < 10 else "PART 2"
		var part_label: Label = screen.find_child("PartLabel", true, false) as Label
		_check(part_label != null and part_label.text.contains(part_expected),
			"item %d belongs to %s (got '%s')" % [
				index + 1, part_expected, "null" if part_label == null else part_label.text])
		if index in [10, 13, 16]:
			var first_prompt: Label = screen.find_child("PromptText", true, false) as Label
			_check(first_prompt != null and first_prompt.text.contains("first word"),
				"item %d asks for the first word" % (index + 1))
			var first_tokens: Array = screen.get("_word_tokens") as Array
			_check(not first_tokens.is_empty()
				and _same_word(str(first_tokens[0]), str(expected[1])),
				"item %d answer is the actual first token" % (index + 1))
		_check(_star_text(screen) == "Stars: %d / %d" % [index, EXPECTED.size()],
			"item %d starts with the accumulated star count shown" % (index + 1))
		var sentence_words: Array[String] = []
		for wb: Button in _word_buttons(screen):
			sentence_words.append(wb.text)
		_check(" ".join(PackedStringArray(sentence_words)) == str(expected[0]),
			"item %d displays the full sentence as tappable words" % (index + 1))
		var prompt: Label = screen.find_child("PromptText", true, false) as Label
		if str(expected[2]) == "listen":
			_check(prompt != null and prompt.text.contains("Tap the word you hear"),
				"item %d listen prompt asks for the heard word without printing it" % (index + 1))
		elif index in [10, 13, 16]:
			_check(prompt != null and prompt.text.contains("first word")
				and not prompt.text.contains(": " + str(expected[3])),
				"item %d look prompt cues position without printing the first word" % (index + 1))
			_check(screen.find_child("FirstWordCue", true, false) != null,
				"item %d shows the start-here cue for the first word" % (index + 1))
		else:
			_check(prompt != null and prompt.text.contains(str(expected[3])),
				"item %d target '%s' is stated clearly" % [index + 1, str(expected[3])])
		_check(prompt == null or not prompt.text.begins_with("Tap it"),
			"item %d avoids the ambiguous 'Tap it' direction" % (index + 1))
		var expected_hint: String = (
			LISTEN_HINT if str(expected[2]) == "listen" else LOOK_HINT)
		var hint: Label = screen.find_child("HintText", true, false) as Label
		_check(hint != null and hint.text == expected_hint,
			"item %d hint teaches the %s strategy" % [index + 1, str(expected[2]).to_upper()])
		_check(hint == null or not hint.text.contains(str(expected[3])),
			"item %d hint never names the target word '%s'" % [index + 1, str(expected[3])])
		_check(hint == null or prompt == null or hint.text != prompt.text,
			"item %d hint explains the action instead of repeating the prompt" % (index + 1))
		var hint_card: Control = screen.find_child("HintPanel", true, false) as Control
		var hint_sentence: Control = screen.find_child("SentenceText", true, false) as Control
		_check(hint_card != null and hint_sentence != null and
			hint_card.get_global_rect().end.y <= hint_sentence.get_global_rect().position.y + 1.0,
			"item %d hint stays beside the sentence" % (index + 1))
		var initial_feedback: Control = screen.find_child(
			"FeedbackPanel", true, false) as Control
		_check(initial_feedback != null and initial_feedback.get_child_count() == 0
			and initial_feedback.get_theme_stylebox("panel") is StyleBoxEmpty,
			"item %d starts with an empty reserved feedback region" % (index + 1))
		var normal_colours: Array[Color] = []
		for card: Button in _word_buttons(screen):
			var style: StyleBoxFlat = card.get_theme_stylebox("normal") as StyleBoxFlat
			if style != null:
				normal_colours.append(style.bg_color)
		_check(normal_colours.size() >= 4 and _all_equal(normal_colours),
			"item %d shows identical cream answer cards before answering" % (index + 1))
		var picture: Control = screen.find_child("BagPicture", true, false) as Control
		_check(picture != null and picture.get_meta("picture_key", "") == str(expected[4]),
			"item %d shows picture '%s'" % [index + 1, str(expected[4])])
		if EXPECTED_3D_MODELS.has(str(expected[4])):
			_check(picture is WordClue3D,
				"item %d '%s' clue uses the 3D viewer" % [index + 1, str(expected[4])])
			_check(str(picture.get_meta("model_path", ""))
				== str(EXPECTED_3D_MODELS[str(expected[4])]),
				"item %d '%s' clue model path resolves correctly" % [index + 1, str(expected[4])])
			var clue_vp: SubViewport = picture.get("clue_viewport") as SubViewport
			_check(clue_vp != null and clue_vp.size == Vector2i(256, 256),
				"item %d '%s' viewport is 256x256" % [index + 1, str(expected[4])])
			await get_tree().process_frame
			await get_tree().process_frame
			await get_tree().process_frame
			_check(clue_vp != null
				and clue_vp.render_target_update_mode == SubViewport.UPDATE_DISABLED,
				"item %d '%s' viewport parks after rendering" % [index + 1, str(expected[4])])
		else:
			_check(picture is TextureRect,
				"item %d unmapped clue still uses the SVG texture" % (index + 1))
		_check(screen.get("_correct_button") == null,
			"item %d does not reveal the answer before responding" % (index + 1))
		if str(expected[2]) == "listen":
			var gated: bool = true
			for wb0: Button in _word_buttons(screen):
				gated = gated and wb0.disabled
			_check(gated, "item %d word buttons wait for the first listen" % (index + 1))
		var listen: Button = screen.find_child("ListenButton", true, false) as Button
		if listen != null:
			listen.pressed.emit()
			for wait_frame: int in 120:
				await get_tree().process_frame
				if bool(screen.get("follow_done")):
					break
			if str(expected[2]) == "listen":
				var enabled_after: bool = true
				for wb1: Button in _word_buttons(screen):
					enabled_after = enabled_after and not wb1.disabled
				_check(enabled_after,
					"item %d word buttons enable after listening" % (index + 1))
			_check(screen.get("last_sentence_request") == str(expected[0]),
				"item %d requests its sentence audio" % (index + 1))
			_check(bool(screen.get("last_sentence_play_ok")) == _any_token_audible(screen),
				"item %d reports audio availability honestly" % (index + 1))
			_check(_star_text(screen) == "Stars: %d / %d" % [index, EXPECTED.size()],
				"item %d replay before answering does not change the counter" % (index + 1))

		var tokens: Array = screen.get("_word_tokens") as Array
		_check(tokens.size() >= 4, "item %d exposes the full sentence as words" % (index + 1))
		var wrong: String = ""
		for token: Variant in tokens:
			if not _same_word(str(token), str(expected[1])):
				wrong = str(token)
				break
		var wrong_button: Button = _find_word_button(screen, wrong, listen)
		_check(wrong_button != null, "item %d has a visible incorrect word '%s'" % [
			index + 1, wrong])
		var stars_before: int = int(screen.get("stars"))
		var is_listen: bool = str(expected[2]) == "listen"
		var first_tok: String = str(expected[0]).split(" ")[0].trim_suffix(".").to_lower()
		var is_first: bool = first_tok == str(expected[1]).to_lower()
		var hint_1: String = HINT_LISTEN_1 if is_listen else (HINT_LOOK_FIRST_1 if is_first else HINT_LOOK_1)
		var hint_2: String = HINT_LISTEN_2 if is_listen else (HINT_LOOK_FIRST_2 if is_first else HINT_LOOK_2)
		var hint_button: Button = screen.find_child("HintButton", true, false) as Button
		_check(hint_button != null and hint_button.visible,
			"item %d offers a HINT button" % (index + 1))
		if hint_button != null:
			hint_button.pressed.emit()
			await get_tree().process_frame
			var ht1: Label = screen.find_child("HintText", true, false) as Label
			_check(ht1 != null and ht1.text == hint_1,
				"item %d HINT button shows the specific clue (got '%s')" % [
					index + 1, "null" if ht1 == null else ht1.text])
		if wrong_button != null:
			wrong_button.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("stars")) == stars_before,
				"item %d wrong word awards no star" % (index + 1))
			_check(int(screen.get("item_index")) == index,
				"item %d wrong answer does not advance" % (index + 1))
			_check(_star_text(screen) == "Stars: %d / %d" % [index, EXPECTED.size()],
				"item %d wrong answer leaves the visible counter unchanged" % (index + 1))
			_check((screen.get("missed") as Array).count(str(expected[1])) == 1,
				"item %d wrong answer records the miss once" % (index + 1))
			var retry1: Label = screen.find_child("Feedback", true, false) as Label
			_check(retry1 != null and retry1.text == WRONG_FEEDBACK,
				"item %d first wrong shows the gentle retry feedback (got '%s')" % [
					index + 1, "null" if retry1 == null else retry1.text])
			wrong_button.pressed.emit()
			await get_tree().process_frame
			_check((screen.get("missed") as Array).count(str(expected[1])) == 1
				and int(screen.get("stars")) == stars_before,
				"item %d repeated wrong taps stay deduped and starless" % (index + 1))
			var retry: Label = screen.find_child("Feedback", true, false) as Label
			_check(retry != null and retry.text == WRONG_FEEDBACK_2,
				"item %d repeated wrong shows the encouraging escalated feedback (got '%s')" % [
					index + 1, "null" if retry == null else retry.text])
			var ht2: Label = screen.find_child("HintText", true, false) as Label
			_check(ht2 != null and ht2.text == hint_2,
				"item %d repeated mistakes escalate to the most specific hint (got '%s')" % [
					index + 1, "null" if ht2 == null else ht2.text])
			var retry_panel: PanelContainer = screen.find_child(
				"FeedbackPanel", true, false) as PanelContainer
			_check(retry_panel != null and retry_panel.visible,
				"item %d wrong answer reveals the pink feedback panel" % (index + 1))
			var retry_style: StyleBoxFlat = (retry_panel.get_theme_stylebox("panel") as StyleBoxFlat)
			_check(retry_style != null and retry_style.bg_color.r > 0.9
				and retry_style.bg_color.g < 0.9,
				"item %d wrong feedback panel is pink/red" % (index + 1))
			_check(screen.get("_correct_button") == null,
				"item %d wrong answer does not reveal the correct word" % (index + 1))
			var wrong_style: StyleBoxFlat = wrong_button.get_theme_stylebox("normal") as StyleBoxFlat
			_check(wrong_style != null and wrong_style.bg_color == WORD_WRONG_COLOR,
				"item %d wrong word uses the incorrect colour" % (index + 1))
			var other_colours: Array[Color] = []
			for card: Button in _word_buttons(screen):
				if card == wrong_button:
					continue
				var card_style: StyleBoxFlat = card.get_theme_stylebox("normal") as StyleBoxFlat
				if card_style != null:
					other_colours.append(card_style.bg_color)
			_check(_all_equal(other_colours) and other_colours.has(WORD_NORMAL_COLOR),
				"item %d wrong answer changes only the selected card" % (index + 1))
			_check(screen.find_child("NextButton", true, false) == null
				or not (screen.find_child("NextButton", true, false) as Button).visible,
				"item %d wrong word does not offer NEXT" % (index + 1))
			var guide_wrong: Label = screen.find_child("WelcomeText", true, false) as Label
			_check(guide_wrong != null and guide_wrong.text == GUIDE_WRONG_TEXT,
				"item %d guide gives a gentle encouraging response" % (index + 1))
			_check(wrong_button.pivot_offset.length() > 0.0,
				"item %d wrong word runs its brief visual acknowledgement" % (index + 1))
			_check(not wrong_button.disabled,
				"item %d wrong answer keeps retrying enabled" % (index + 1))

		var right_button: Button = _find_word_button(screen, str(expected[1]), listen)
		_check(right_button != null,
			"item %d has a visible correct word '%s'" % [index + 1, str(expected[1])])
		if right_button != null:
			right_button.pressed.emit()
			await get_tree().process_frame
			# Approved D2 first-try rule: this item already had wrong taps, so the
			# eventual correct answer completes it but awards NO star.
			_check(int(screen.get("stars")) == stars_before,
				"item %d correct-after-retry awards no star (first-try rule)" % (index + 1))
			_check(_star_text(screen) == "Stars: %d / %d" % [index, EXPECTED.size()],
				"item %d visible counter unchanged by a retry-correct" % (index + 1))
			var success: Label = screen.find_child("Feedback", true, false) as Label
			_check(success != null and success.text == "Great job! You found '%s': %s" % [
					str(expected[1]), str(expected[0])],
				"item %d correct word shows word+sentence success feedback (got '%s')" % [
					index + 1, "null" if success == null else success.text])
			var success_panel: PanelContainer = screen.find_child(
				"FeedbackPanel", true, false) as PanelContainer
			_check(success_panel != null and success_panel.visible,
				"item %d correct answer reveals the green feedback panel" % (index + 1))
			var success_style: StyleBoxFlat = (success_panel.get_theme_stylebox("panel") as StyleBoxFlat)
			_check(success_style != null and success_style.bg_color.g > 0.9
				and success_style.bg_color.r < 0.9,
				"item %d correct feedback panel is green" % (index + 1))
			var reward: Control = screen.find_child("RewardStar", true, false) as Control
			_check(reward != null and reward.pivot_offset.length() > 0.0,
				"item %d gold star reward runs its brief animation" % (index + 1))
			var guide_correct: Label = screen.find_child("WelcomeText", true, false) as Label
			_check(guide_correct != null and guide_correct.text == GUIDE_CORRECT_TEXT,
				"item %d guide celebrates a correct answer" % (index + 1))
			_check(success == null or not success.text.contains("Try again"),
				"item %d correct answer clears any earlier retry feedback" % (index + 1))
			_check(screen.get("last_tapped_word") == right_button.text,
				"item %d callback receives the visible word '%s'" % [
					index + 1, right_button.text])
			var correct_button: Button = screen.get("_correct_button") as Button
			_check(correct_button == right_button,
				"item %d highlights the learner's correct selection" % (index + 1))
			_check(screen.get("last_sentence_request") == str(expected[0]),
				"item %d replays the sentence after a correct answer" % (index + 1))
			_check(str(screen.get("last_highlight_word")) != "",
				"item %d starts word-following after a correct answer" % (index + 1))
			var status: Label = screen.find_child("AudioStatus", true, false) as Label
			_check(status != null and status.text.contains("read along"),
				"item %d invites the learner to read along" % (index + 1))
			var next: Button = screen.find_child("NextButton", true, false) as Button
			_check(next != null and next.visible and next.disabled,
				"item %d shows NEXT dimmed (disabled) during the read-along" % (index + 1))
			_check(right_button.disabled,
				"item %d locks the word cards after a correct answer" % (index + 1))
			# Bounded wait on the read-along instead of a fixed 0.2 s sleep: the
			# pass costs one timer resume per word and overran under suite load.
			# The assertion below still fails if it never completes.
			var waited: int = 0
			while not bool(screen.get("read_along_done")) and waited < 240:
				await get_tree().process_frame
				waited += 1
			_check(bool(screen.get("read_along_done")),
				"item %d completes the second reading before NEXT" % (index + 1))
			_check(next != null and next.visible and not next.disabled,
				"item %d correct word enables NEXT after the read-along" % (index + 1))
			var selected_style: StyleBoxFlat = right_button.get_theme_stylebox("normal") as StyleBoxFlat
			_check(selected_style != null and selected_style.bg_color == WORD_CORRECT_COLOR,
				"item %d selected word uses the correct colour after read-along" % (index + 1))
			var untouched: Array[Color] = []
			for card: Button in _word_buttons(screen):
				if card == right_button:
					continue
				var card_style: StyleBoxFlat = card.get_theme_stylebox("normal") as StyleBoxFlat
				if card_style != null:
					untouched.append(card_style.bg_color)
			_check(_all_equal(untouched) and untouched.has(WORD_NORMAL_COLOR),
				"item %d read-along leaves every other card unchanged" % (index + 1))
			right_button.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("stars")) == stars_before,
				"item %d cannot award a duplicate star" % (index + 1))
			_check(_star_text(screen) == "Stars: %d / %d" % [index, EXPECTED.size()],
				"item %d duplicate tap leaves the visible counter unchanged" % (index + 1))
			if listen != null:
				listen.pressed.emit()
				await get_tree().process_frame
				_check(int(screen.get("stars")) == stars_before
					and _star_text(screen) == "Stars: %d / %d" % [index, EXPECTED.size()],
					"item %d replay after answering does not award another star" % (index + 1))
			if next != null and index < EXPECTED.size() - 1:
				next.pressed.emit()
				await get_tree().process_frame
				_check(int(screen.get("item_index")) == index + 1,
					"item %d NEXT advances to item %d" % [index + 1, index + 2])
				if index == 9:
					var transition: Control = screen.find_child(
						"PartTransitionPanel", true, false) as Control
					_check(transition != null and transition.visible,
						"Part 2 transition announcement appears after item 10")
					var cont: Button = screen.find_child(
						"ContinueToPart2Button", true, false) as Button
					_check(cont != null, "transition offers CONTINUE TO PART 2")
					if cont != null:
						cont.pressed.emit()
						await get_tree().process_frame
				_check(_star_text(screen) == "Stars: %d / %d" % [index, EXPECTED.size()],
					"item %d NEXT preserves the accumulated score on screen" % (index + 1))
	await _release(viewport)


func _any_token_audible(screen: Control) -> bool:
	# SIMULATE sentence semantics: bank sentence recording, else female TTS --
	# never the shared Joanna clips and never an arbitrary device voice.
	var sentence: String = str((screen.call("_current_item") as Dictionary)["sentence"])
	if Session1Audio.has_simulate_sentence(sentence):
		return AudioManager.is_voice_enabled()
	return WordTrailAudio.can_speak_female_sentence(sentence)


## Phase 2.2 voice consistency: the SIMULATE female bank covers all 14 words,
## takes precedence over the shared Joanna clips inside SIMULATE only, and the
## female TTS picker never falls back to a known-male/arbitrary voice.
func _check_voice_bank() -> void:
	var bank_words: Array[String] = [
		"the", "a", "to", "is", "it", "bag", "here", "i", "go", "room",
		"toy", "book", "red", "door"]
	for word: String in bank_words:
		var stream: AudioStream = Session1Audio.simulate_word_stream(word)
		_check(Session1Audio.has_simulate_word(word) and stream != null
			and stream.get_length() > 0.0,
			"SIMULATE voice bank has a playable clip for '%s'" % word)
	for sentence: String in [
		"It is a bag.", "The bag is here.", "I go to the room.", "It is a toy.",
		"It is a book.", "The bag is red.", "I go to the door.", "The book is here."]:
		var sstream: AudioStream = Session1Audio.simulate_sentence_stream(sentence)
		_check(Session1Audio.has_simulate_sentence(sentence) and sstream != null
			and sstream.get_length() > 0.0,
			"SIMULATE voice bank has a continuous clip for '%s'" % sentence)
	_check(Session1Audio.has_word("the") and not Session1Audio.has_word("bag"),
		"shared Joanna bank semantics are unchanged (the yes, bag no)")
	_check(WordTrailAudio.find_female_voice_id([
		{"id": "david", "name": "Microsoft David", "language": "en_US"},
		{"id": "zira", "name": "Microsoft Zira", "language": "en_US"}]) == "zira",
		"female picker chooses Zira over male David (voices[0] regression)")
	_check(WordTrailAudio.find_female_voice_id([
		{"id": "mstts_enus_ziram", "name": "Microsoft Zira", "language": "en-US"}]) == "mstts_enus_ziram",
		"female picker handles OneCore glued ids")
	_check(WordTrailAudio.find_female_voice_id([
		{"id": "david", "name": "Microsoft David", "language": "en_US"}]) == "",
		"female picker returns empty for male-only voices (never voices[0])")
	_check(WordTrailAudio.find_female_voice_id([
		{"id": "en-us-x-sfg-local", "name": "en-us-x-sfg-local", "language": "en_US"}]) == "en-us-x-sfg-local",
		"female picker accepts unknown-gender English voices (Android best effort)")
	_check(WordTrailAudio.find_female_voice_id([]) == "",
		"female picker returns empty for no voices")

	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	# Probe on the untouched intro screen: no autoplay follow is in flight to
	# overwrite the voice player's stream between speak and assert.
	for sentence: String in ["It is a bag.", "The bag is red."]:
		var played: bool = bool(screen.call("_speak_simulate_sentence", sentence))
		await get_tree().process_frame
		_check(played and _voice_stream() == Session1Audio.simulate_sentence_stream(sentence),
			"SIMULATE speaks '%s' as one female-bank utterance" % sentence)
		_check(_voice_stream() != Session1Audio.sentence_stream(sentence),
			"SIMULATE '%s' does not use the shared Joanna sentence clip" % sentence)
	await _release(viewport)


## The stream currently loaded on the dedicated narration player (identity proof).
func _voice_stream() -> AudioStream:
	for child: Node in AudioManager.get_children():
		if child is AudioStreamPlayer and (child as AudioStreamPlayer).bus == &"Voice":
			return (child as AudioStreamPlayer).stream
	return null


## True sequential playthrough: START, then answer items 0..19 pressing real
## NEXT buttons only (never setting item_index/stars directly). Covers the
## Part 1 -> Part 2 transition organically, accumulated stars, deduped misses
## from one wrong branch per part, and organic completion.
func _check_sequential_playthrough() -> void:
	GameState.reset_progress()
	GameState.set_profile("AWD", "girl")
	await get_tree().process_frame
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	await _start_gameplay(screen)
	# Approved D2 first-try rule: items 0 and 10 take a wrong branch first, so
	# they earn no star; every other item is answered first-try and earns one.
	var expected_stars: int = 0
	for index: int in EXPECTED.size():
		var expected: Array = EXPECTED[index]
		_check(int(screen.get("item_index")) == index
			and int(screen.get("stars")) == expected_stars
			and str(screen.get("phase")) == "gameplay"
			and not bool(screen.get("completed")),
			"walk item %d state is carried over, not reseeded" % (index + 1))
		if index == 0 or index == 10:
			var wrong_tok: String = ""
			for token: Variant in (screen.get("_word_tokens") as Array):
				if not _same_word(str(token), str(expected[1])):
					wrong_tok = str(token)
					break
			var wrong_btn: Button = _find_word_button(screen, wrong_tok)
			if wrong_btn != null:
				wrong_btn.pressed.emit()
				await get_tree().process_frame
				wrong_btn.pressed.emit()
				await get_tree().process_frame
				var next_btn: Button = screen.find_child(
					"NextButton", true, false) as Button
				var tally: int = 0
				for missed_word: Variant in (screen.get("missed") as Array):
					if _same_word(str(missed_word), str(expected[1])):
						tally += 1
				_check(int(screen.get("item_index")) == index
					and int(screen.get("stars")) == expected_stars
					and (next_btn == null or not next_btn.visible)
					and tally == 1,
					"walk item %d wrong branch retries in place, miss recorded once" % (index + 1))
		var right: Button = _find_word_button(screen, str(expected[1]))
		_check(right != null, "walk item %d correct word '%s' exists" % [index + 1, str(expected[1])])
		if right == null:
			break
		right.pressed.emit()
		await get_tree().process_frame
		if index not in [0, 10]:
			expected_stars += 1
		_check(int(screen.get("stars")) == expected_stars,
			"walk item %d awards its star only on first try (expected %d)" % [index + 1, expected_stars])
		var waited: int = 0
		while not bool(screen.get("read_along_done")) and waited < 600:
			await get_tree().process_frame
			waited += 1
		_check(bool(screen.get("read_along_done")),
			"walk item %d read-along completes" % (index + 1))
		var next: Button = screen.find_child("NextButton", true, false) as Button
		_check(next != null and next.visible and not next.disabled,
			"walk item %d NEXT enables after read-along" % (index + 1))
		if next == null:
			break
		next.pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
		if index == 9:
			var transition: Control = screen.find_child(
				"PartTransitionPanel", true, false) as Control
			_check(transition != null and not bool(screen.get("completed")),
				"walk Part 2 transition appears instead of completing")
			var cont: Button = screen.find_child(
				"ContinueToPart2Button", true, false) as Button
			_check(cont != null, "walk transition offers CONTINUE TO PART 2")
			if cont != null:
				cont.pressed.emit()
				await get_tree().process_frame
				await get_tree().process_frame
			var part_label: Label = screen.find_child("PartLabel", true, false) as Label
			_check(part_label != null and part_label.text.contains("PART 2"),
				"walk Part 2 label shows after transition")
	_check(bool(screen.get("completed")), "walk finishes the activity exactly once")
	_check(_star_text(screen) == "<missing>"
		or screen.find_child("CompletionScore", true, false) != null,
		"walk completion panel replaces teaching")
	var saved: Dictionary = GameState.home_word_corner.get("step3", {}) as Dictionary
	_check(int(saved.get("correct", -1)) == 18 and int(saved.get("total", -1)) == 20,
		"walk save records first-try 18/20 (items 1 and 11 needed retries)")
	_check(int(saved.get("attempts", -1)) == 1,
		"walk save records exactly one attempt")
	_check((saved.get("missed", []) as Array) == ["it"],
		"walk missed list holds the deduped wrong answers (got %s)" % str(saved.get("missed", [])))
	await _release(viewport)


## Audio interruption behaviour: HOME / wrong-tap / resize during a follow pass
## must cancel cleanly (no stuck read-along, no duplicate star after resize).
func _check_interruptions() -> void:
	# HOME mid-follow (right after a correct tap starts the read-along).
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	await _start_gameplay(screen)
	var right: Button = _find_word_button(screen, "It")
	_check(right != null, "interrupt: item 1 correct word exists")
	if right != null:
		right.pressed.emit()
		var home: Button = screen.find_child("HomeButton", true, false) as Button
		if home != null:
			home.pressed.emit()
		for frame: int in 10:
			await get_tree().process_frame
		_check(int(screen.get("home_press_count")) == 1
			and not bool(screen.get("read_along_done"))
			and int(screen.get("stars")) == 1
			and int(screen.get("item_index")) == 0,
			"interrupt: HOME during read-along cancels follow, star already earned kept")
	await _release(viewport)

	# Resize mid-follow: answered state must survive (no duplicate star, NEXT
	# recovers via the restarted read-along).
	WordCornerSimulate.highlight_seconds = 0.42
	built = await _build(Vector2(1280, 720))
	viewport = built[0] as SubViewport
	screen = built[1] as Control
	await _start_gameplay(screen)
	right = _find_word_button(screen, "It")
	if right != null:
		right.pressed.emit()
		for frame: int in 2:
			await get_tree().process_frame
		viewport.size = Vector2i(1024, 600)
		for frame: int in 6:
			await get_tree().process_frame
		_check(_count_named(screen, "HomeRoot") == 1
			and int(screen.get("stars")) == 1
			and int(screen.get("item_index")) == 0,
			"interrupt: resize during follow preserves score and single 3D HOME")
		var waited: int = 0
		while not bool(screen.get("read_along_done")) and waited < 900:
			await get_tree().process_frame
			waited += 1
		var next_btn: Button = screen.find_child("NextButton", true, false) as Button
		_check(bool(screen.get("read_along_done")) and next_btn != null
			and next_btn.visible and not next_btn.disabled,
			"interrupt: read-along recovers after resize and enables NEXT")
		var again: Button = _find_word_button(screen, "It")
		if again != null:
			again.pressed.emit()
			await get_tree().process_frame
		_check(int(screen.get("stars")) == 1,
			"interrupt: re-tapping after resize awards no duplicate star")
	WordCornerSimulate.highlight_seconds = 0.01
	await _release(viewport)

	# Wrong tap during a listen follow cancels the pass.
	WordCornerSimulate.highlight_seconds = 0.08
	built = await _build(Vector2(1280, 720))
	viewport = built[0] as SubViewport
	screen = built[1] as Control
	await _start_gameplay(screen)
	var wrong_btn: Button = _find_word_button(screen, "is")
	if wrong_btn != null:
		wrong_btn.pressed.emit()
	for frame: int in 10:
		await get_tree().process_frame
	_check(not bool(screen.get("follow_done")) and int(screen.get("stars")) == 0
		and int(screen.get("item_index")) == 0,
		"interrupt: wrong tap during follow cancels it without progress")
	WordCornerSimulate.highlight_seconds = 0.01
	await _release(viewport)


## Production-timing pass at the default 0.42s: bank tokens poll their clip.
## Proves the non-fast path terminates with the full left-to-right sequence.
## NOTE: with the Phase 2.2 bank every token is a recording, so the female-TTS
## fallback arm remains windowed/Android-only; this asserts completion +
## sequence + honesty.
func _check_production_timing() -> void:
	WordCornerSimulate.highlight_seconds = 0.42
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	await _start_gameplay(screen)
	var tokens: Array = (screen.get("_word_tokens") as Array).duplicate()
	var sequence: Array[String] = []
	var last_seen: String = ""
	var frames: int = 0
	while frames < 1200 and not bool(screen.get("follow_done")):
		await get_tree().process_frame
		frames += 1
		var current: String = str(screen.get("last_highlight_word"))
		if current != last_seen and not current.is_empty():
			sequence.append(current)
			last_seen = current
	_check(bool(screen.get("follow_done")),
		"production timing: listen follow completes within its caps (%d frames)" % frames)
	_check(sequence == tokens,
		"production timing: highlight sequence is exact (got %s)" % str(sequence))
	_check(bool(screen.get("last_sentence_play_ok")),
		"production timing: recorded target words report audible playback")
	WordCornerSimulate.highlight_seconds = 0.01
	await _release(viewport)


func _check_completion_and_home() -> void:
	GameState.home_word_corner = {
		"step1": {"explored": ["the"], "completed": true},
		"step2": {"correct": 3, "total": 10, "completed": true},
	}
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	screen.set("phase", "gameplay")
	screen.set("item_index", 19)
	screen.set("stars", 19)
	screen.call("_rebuild")
	await get_tree().process_frame
	var right: Button = _find_word_button(screen, "to")
	_check(right != null, "final item exposes the visible word 'to'")
	if right != null:
		right.pressed.emit()
	await get_tree().create_timer(0.2).timeout
	_check(_star_text(screen) == "Stars: 20 / 20",
		"final item shows the twentieth star before completion")
	var results_before: Dictionary = GameState.session_results.duplicate(true)
	var next: Button = screen.find_child("NextButton", true, false) as Button
	if next != null:
		next.pressed.emit()
	await get_tree().process_frame
	_check(bool(screen.get("completed")), "completion screen is shown")
	var ctitle: Label = screen.find_child("CompletionTitle", true, false) as Label
	_check(ctitle != null and ctitle.text == "WORD CORNER COMPLETED!",
		"completion title is exact (got '%s')" % ("null" if ctitle == null else ctitle.text))
	var score: Label = screen.find_child("CompletionScore", true, false) as Label
	_check(score != null and score.text == "Stars earned: 20 / 20",
		"completion shows the final score (got '%s')" % [
			"null" if score == null else score.text])
	var saved: Dictionary = GameState.home_word_corner.get("step3", {}) as Dictionary
	_check(bool(saved.get("completed", false)) and int(saved.get("correct", 0)) == 20
		and int(saved.get("total", 0)) == 20 and saved.get("missed") is Array,
		"step3 completion is saved separately with total and missed")
	_check((GameState.home_word_corner.get("step1", {}) as Dictionary).get("completed", false) == true
		and int((GameState.home_word_corner.get("step2", {}) as Dictionary).get("correct", -1)) == 3,
		"step1/step2 records are preserved by finishing SIMULATE")
	_check(GameState.session_results == results_before,
		"finishing SIMULATE never records a generic session attempt")

	# PRACTICE AGAIN resets cleanly and cannot carry stars forward.
	var practice: Button = screen.find_child(
		"PracticeAgainButton", true, false) as Button
	_check(practice != null and practice.text == "PRACTICE AGAIN",
		"PRACTICE AGAIN button is shown")
	if practice != null:
		practice.pressed.emit()
		for frame: int in 4:
			await get_tree().process_frame
		_check(not bool(screen.get("completed")) and int(screen.get("item_index")) == 0
			and int(screen.get("stars")) == 0 and (screen.get("missed") as Array).is_empty(),
			"PRACTICE AGAIN resets score, misses and progress")
		_check(_star_text(screen) == "Stars: 0 / 20",
			"PRACTICE AGAIN shows a fresh star counter")
		var again_right: Button = _find_word_button(screen, "It")
		if again_right != null:
			again_right.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("stars")) == 1,
				"PRACTICE AGAIN scores the replayed first item once")

	# Completion was left via PRACTICE AGAIN above; re-finish instantly to
	# exercise the completion BACK path on a fresh completion screen.
	if not bool(screen.get("completed")):
		screen.set("stars", 20)
		screen.call("_finish")
		await get_tree().process_frame
	var back: Button = screen.find_child("BackToHub", true, false) as Button
	_check(back != null and back.text == "BACK TO HOME",
		"completion BACK button reads BACK TO HOME")
	var presses_before: int = int(screen.get("home_press_count"))
	if back != null:
		back.pressed.emit()
	await get_tree().process_frame
	_check(int(screen.get("home_press_count")) == presses_before + 1,
		"completion BACK returns toward the hub")
	_check(ResourceLoader.exists("res://scenes/ui/HomeWordCorner.tscn"),
		"hub destination scene exists")
	var home_btn: Button = screen.find_child("HomeButton", true, false) as Button
	if home_btn != null:
		home_btn.pressed.emit()
	await get_tree().process_frame
	_check(int(screen.get("home_press_count")) == presses_before + 2,
		"top HOME button returns toward the hub")
	await _release(viewport)


func _count_named(root: Node, node_name: String) -> int:
	var count: int = 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back() as Node
		if str(node.name) == node_name:
			count += 1
		for child: Node in node.get_children():
			stack.append(child)
	return count


func _collect_text(node: Node) -> String:
	var out: String = ""
	if node is Label:
		out += str((node as Label).text) + "\n"
	elif node is Button:
		out += str((node as Button).text) + "\n"
	for child: Node in node.get_children():
		out += _collect_text(child)
	return out


func _same_word(left: String, right: String) -> bool:
	return left.strip_edges().to_lower() == right.strip_edges().to_lower()


func _find_word_button(screen: Control, word: String, exclude: Button = null) -> Button:
	for button: Button in _buttons(screen):
		if button != exclude and _same_word(button.text, word):
			return button
	return null


func _font_floor(size: Vector2, desktop: int, compact: int, tight: int) -> int:
	if size.x <= size.y or size.y >= 700.0:
		return desktop
	if size.y >= 580.0:
		return compact
	return tight


func _star_text(screen: Control) -> String:
	var label: Label = screen.find_child("StarCount", true, false) as Label
	return label.text if label != null else "<missing>"


func _feedback_region_geometry(screen: Control) -> Rect2:
	var region: Control = screen.find_child("ActionRegion", true, false) as Control
	return region.get_global_rect() if region != null else Rect2()


func _section_rect(screen: Control, node_name: String) -> Rect2:
	var node: Control = screen.find_child(node_name, true, false) as Control
	return node.get_global_rect() if node != null else Rect2()


func _word_buttons(screen: Control) -> Array[Button]:
	var out: Array[Button] = []
	for button: Button in _buttons(screen):
		if button.name.begins_with("Word_"):
			out.append(button)
	return out


func _all_equal(values: Array[Color]) -> bool:
	if values.is_empty():
		return false
	for value: Color in values:
		if value != values[0]:
			return false
	return true


func _rect_inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x - 1.0 \
		and inner.position.y >= outer.position.y - 1.0 \
		and inner.end.x <= outer.end.x + 1.0 \
		and inner.end.y <= outer.end.y + 1.0


## Required sections stay inside the viewport and never overlap after feedback appears.
func _sections_fit(screen: Control, size: Vector2) -> bool:
	var view: Rect2 = Rect2(Vector2.ZERO, size)
	var section_names: Array[String] = ["TopRow", "HeaderRow", "TeachingPanel", "HintPanel"]
	if size.x >= 1100.0 or size.x <= size.y:
		section_names.append("InstructionsPanel")
	for node_name: String in section_names:
		var node: Control = screen.find_child(node_name, true, false) as Control
		if node == null or not _rect_inside(node.get_global_rect(), view):
			return false
	var feedback: Control = screen.find_child("FeedbackPanel", true, false) as Control
	if feedback != null and feedback.visible and not _rect_inside(
		feedback.get_global_rect(), view):
		return false
	var teaching: Control = screen.find_child("TeachingPanel", true, false) as Control
	var instructions: Control = screen.find_child("InstructionsPanel", true, false) as Control
	if teaching != null and instructions != null and teaching.get_global_rect().end.y > (
		instructions.get_global_rect().position.y + 1.0):
		return false
	return true


func _font_at_least(node: Label, minimum: int) -> bool:
	return node != null and node.get_theme_font_size("font_size") >= minimum


func _labels(node: Node) -> Array[Label]:
	var out: Array[Label] = []
	if node == null:
		return out
	for child: Node in node.get_children():
		if child is Label:
			out.append(child as Label)
		out.append_array(_labels(child))
	return out


func _buttons(node: Node) -> Array[Button]:
	var out: Array[Button] = []
	if node == null:
		return out
	for child: Node in node.get_children():
		if child is Button:
			out.append(child as Button)
		out.append_array(_buttons(child))
	return out


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
		return
	_failures += 1
	print("   FAIL %s" % message)

extends Node
## Focused regression test for Session 1 HOME / SIMULATE.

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
const INSTRUCTIONS: Array[String] = [
	"Listen carefully as the app reads the sentence.",
	"Look at the picture to understand what the sentence is about.",
	"When asked, tap the correct word: it, is, or a.",
	"Listen again and follow the highlighted words as the sentence is read aloud.",
	"Read the sentence aloud with the app and earn a star for each correct answer.",
]
const REMINDER: String = (
	"Listen carefully, look at the picture, and use the words in the sentence "
	+ "to help you understand its meaning. Have fun learning!"
)
const LISTEN_HINT: String = "Listen carefully. Find the same word in the sentence."
const LOOK_HINT: String = "Look closely at the sentence. Find the word being asked for."
const EMPTY_FEEDBACK_TEXT: String = "Tap the word in the sentence. You can listen again."
const WELCOME_TEXT: String = "Listen to the sentence, then find the word in the sentence!"
const GUIDE_CORRECT_TEXT: String = "Great job! Well done!"
const GUIDE_WRONG_TEXT: String = "Good try! Listen again."
const WORD_NORMAL_COLOR: Color = Color(1.0, 0.96, 0.84)
const WORD_CORRECT_COLOR: Color = Color(0.84, 0.96, 0.87)
const WORD_WRONG_COLOR: Color = Color(1.0, 0.82, 0.85)
const SIZES: Array = [
	Vector2(1280, 720), Vector2(1024, 600), Vector2(960, 540),
	Vector2(854, 480), Vector2(800, 450), Vector2(800, 600), Vector2(600, 800)]

var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_word_corner_simulate")
	get_tree().current_scene = null
	WordCornerSimulate.suppress_navigation = true
	WordCornerSimulate.highlight_seconds = 0.01
	GameState.reset_progress()
	GameState.set_profile("AWD", "boy")
	await get_tree().process_frame

	await _check_route()
	await _check_content()
	await _check_capitalization()
	for size: Vector2 in SIZES:
		await _check_layout(size)
	await _check_items()
	await _check_completion_and_home()

	WordCornerSimulate.suppress_navigation = false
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
	for frame: int in 4:
		await get_tree().process_frame
	return [viewport, screen]


func _release(viewport: SubViewport) -> void:
	viewport.queue_free()
	await get_tree().process_frame
	UIKit.forced_viewport_size = Vector2.ZERO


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


func _check_content() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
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
		"the middle DISCUSSION section has been removed")
	_check(screen.find_child("DiscussionText", true, false) == null,
		"no discussion paragraph remains")
	_check(screen.find_child("DiscussionExample", true, false) == null,
		"no discussion example or guide questions remain")
	var reminder: Label = screen.find_child("ReminderText", true, false) as Label
	_check(reminder != null and reminder.text == REMINDER, "reminder wording is exact")
	for index: int in INSTRUCTIONS.size():
		var label: Label = screen.find_child(
			"InstructionText_%d" % (index + 1), true, false) as Label
		_check(label != null and label.text == INSTRUCTIONS[index],
			"instruction %d has the exact wording" % (index + 1))
	_check(screen.find_child("Feedback", true, false) == null,
		"no permanent feedback is shown before answering")
	var prompt: Label = screen.find_child("PromptText", true, false) as Label
	_check(prompt != null and not prompt.text.is_empty(),
		"main prompt remains visible above the activity")
	_check(not _collect_text(screen).contains("Now tap the word you heard."),
		"redundant secondary tapping text is absent")

	# Dedicated HINT component: recognisable bulb + label + warm gold card, placed
	# immediately above the sentence and word cards.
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
	var sentence: Label = screen.find_child("SentenceText", true, false) as Label
	_check(hint_panel != null and sentence != null and
		hint_panel.get_global_rect().end.y <= sentence.get_global_rect().position.y + 1.0,
		"hint is placed directly above the sentence")

	# No empty feedback strip in the initial state.
	var feedback_panel: PanelContainer = screen.find_child(
		"FeedbackPanel", true, false) as PanelContainer
	_check(feedback_panel != null and feedback_panel.get_child_count() == 0
		and feedback_panel.get_theme_stylebox("panel") is StyleBoxEmpty,
		"the reserved feedback region is empty and uncoloured initially")
	_check(_feedback_region_geometry(screen) != Rect2(),
		"a reserved feedback/action region exists in the activity")
	_check(not _collect_text(screen).contains(EMPTY_FEEDBACK_TEXT),
		"the neutral 'tap the word' placeholder has been removed")

	# Sentence and answer cards form one tight, centred learning group.
	var group: Control = screen.find_child("SentenceWordGroup", true, false) as Control
	var word_row: Control = screen.find_child("WordRow", true, false) as Control
	_check(group != null and sentence != null and word_row != null
		and group.get_global_rect().encloses(sentence.get_global_rect())
		and group.get_global_rect().encloses(word_row.get_global_rect()),
		"sentence and word cards share one learning group")
	_check(sentence != null and word_row != null
		and sentence.get_global_rect().end.y <= word_row.get_global_rect().position.y + 1.0
		and word_row.get_global_rect().position.y - sentence.get_global_rect().end.y <= 14.0,
		"sentence sits close above the answer cards")
	_check(sentence != null and group != null and absf(
		sentence.get_global_rect().get_center().x - group.get_global_rect().get_center().x) <= 2.0,
		"sentence is centred with the answer cards")
	for button: Button in _buttons(screen):
		if button.name.begins_with("Word_"):
			var normal: StyleBoxFlat = button.get_theme_stylebox("normal") as StyleBoxFlat
			var pressed: StyleBoxFlat = button.get_theme_stylebox("pressed") as StyleBoxFlat
			_check(normal != null and pressed != null and normal.bg_color != pressed.bg_color,
				"answer card has a distinct pressed state")

	# The guide starts with the welcome line and reacts without new assets.
	var guide: Label = screen.find_child("WelcomeText", true, false) as Label
	_check(guide != null and guide.text == WELCOME_TEXT,
		"guide starts with the welcome prompt")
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

	for spec: Array in [[0, "It"], [3, "The"], [10, "It"], [13, "The"], [18, "the"]]:
		var built: Array = await _build(Vector2(1280, 720))
		var viewport: SubViewport = built[0] as SubViewport
		var screen: Control = built[1] as Control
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
	if landscape:
		_check(scroll != null and scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED,
			"%s: landscape never requires vertical scrolling" % tag)
	var instructions_panel: Control = screen.find_child("InstructionsPanel", true, false) as Control
	for index: int in 5:
		var instruction: Label = screen.find_child(
			"InstructionText_%d" % (index + 1), true, false) as Label
		if instruction != null and instructions_panel != null:
			_check(instructions_panel.get_global_rect().encloses(instruction.get_global_rect()),
				"%s: instruction %d fits inside its panel" % [tag, index + 1])
		_check(_font_at_least(
			instruction, _font_floor(size, 16, 13, 11)),
			"%s: instruction %d uses a readable font" % [tag, index + 1])
	var reminder: Label = screen.find_child("ReminderText", true, false) as Label
	_check(_font_at_least(reminder, _font_floor(size, 15, 12, 11)),
		"%s: reminder font is readable" % tag)
	_check(screen.find_child("DiscussionPanel", true, false) == null,
		"%s: no discussion panel occupies the layout" % tag)
	var words: int = 0
	for button: Button in _buttons(screen):
		if button.name.begins_with("Word_") or button.text in ["It", "is", "a", "bag", "The", "here", "I", "go", "to", "the", "room", "toy", "book", "red", "door"]:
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
	_check(_font_at_least(
		screen.find_child("SentenceText", true, false) as Label,
		_font_floor(size, 26, 20, 12)),
		"%s: sentence font is readable" % tag)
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
		if button.text in ["It", "is", "a", "bag", "The", "here", "I", "go", "to", "the", "room", "toy", "book", "red", "door"]:
			_check(button.get_theme_font_size("font_size") >= _font_floor(size, 28, 21, 12),
				"%s: answer '%s' has a readable font" % [tag, button.text])
	var listen_button: Button = screen.find_child("ListenButton", true, false) as Button
	_check(listen_button != null and listen_button.size.x >= 44.0
		and listen_button.size.y >= 44.0,
		"%s: LISTEN is a comfortable touch target" % tag)
	for button: Button in _buttons(screen):
		if button.text in ["It", "is", "a", "bag", "The", "here", "I", "go", "to", "the", "room", "toy", "book", "red", "door"]:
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

	# Scroll to the very bottom and verify the final teaching content is genuinely
	# reachable, not merely present in the scene tree.
	if scroll != null and scrollable:
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
		await get_tree().process_frame
		await get_tree().process_frame
	var view_rect: Rect2 = scroll.get_global_rect() if scroll != null else Rect2(
		Vector2.ZERO, size)
	for index: int in 5:
		var instruction: Label = screen.find_child(
			"InstructionText_%d" % (index + 1), true, false) as Label
		_check(instruction != null and _rect_inside(
			instruction.get_global_rect(), view_rect),
			"%s: instruction %d is fully visible after scrolling" % [tag, index + 1])
	_check(reminder != null and _rect_inside(reminder.get_global_rect(), view_rect),
		"%s: REMEMBER is fully visible after scrolling" % tag)
	_check(instructions_panel == null or _rect_inside(
		instructions_panel.get_global_rect(), view_rect),
		"%s: instruction panel is fully reachable" % tag)

	# The HINT component is present, readable and anchored to the sentence everywhere.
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

	# Feedback and NEXT share one reserved region; its geometry must never change.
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


func _check_items() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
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

	for index: int in EXPECTED.size():
		screen.set("item_index", index)
		screen.set("stars", index)
		screen.set("answered", false)
		screen.call("_rebuild")
		await get_tree().process_frame
		var expected: Array = EXPECTED[index]
		_check(_star_text(screen) == "Stars: %d / %d" % [index, EXPECTED.size()],
			"item %d starts with the accumulated star count shown" % (index + 1))
		var sentence: Label = screen.find_child("SentenceText", true, false) as Label
		_check(sentence != null and sentence.text == str(expected[0]),
			"item %d displays the full sentence" % (index + 1))
		var prompt: Label = screen.find_child("PromptText", true, false) as Label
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
		var picture: TextureRect = screen.find_child("BagPicture", true, false) as TextureRect
		_check(picture != null and picture.get_meta("picture_key", "") == str(expected[4]),
			"item %d shows picture '%s'" % [index + 1, str(expected[4])])
		_check(screen.get("_correct_button") == null,
			"item %d does not reveal the answer before responding" % (index + 1))
		var listen: Button = screen.find_child("ListenButton", true, false) as Button
		if listen != null:
			listen.pressed.emit()
			await get_tree().process_frame
			_check(screen.get("last_sentence_request") == str(expected[0]),
				"item %d requests its sentence audio" % (index + 1))
			_check(bool(screen.get("last_sentence_play_ok")) ==
				Session1Audio.has_sentence(str(expected[0])),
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
		if wrong_button != null:
			wrong_button.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("stars")) == stars_before,
				"item %d wrong word awards no star" % (index + 1))
			_check(_star_text(screen) == "Stars: %d / %d" % [index, EXPECTED.size()],
				"item %d wrong answer leaves the visible counter unchanged" % (index + 1))
			var retry: Label = screen.find_child("Feedback", true, false) as Label
			_check(retry != null and retry.text.begins_with("Try again!"),
				"item %d wrong word shows retry feedback" % (index + 1))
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

		var right_button: Button = _find_word_button(screen, str(expected[1]), listen)
		_check(right_button != null,
			"item %d has a visible correct word '%s'" % [index + 1, str(expected[1])])
		if right_button != null:
			right_button.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("stars")) == stars_before + 1,
				"item %d correct word awards exactly one star" % (index + 1))
			_check(_star_text(screen) == "Stars: %d / %d" % [index + 1, EXPECTED.size()],
				"item %d visible counter updates immediately on the correct answer" % (index + 1))
			var success: Label = screen.find_child("Feedback", true, false) as Label
			_check(success != null and success.text.begins_with("Great job!"),
				"item %d correct word shows success feedback" % (index + 1))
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
			_check(next != null and not next.visible,
				"item %d keeps NEXT hidden until the read-along finishes" % (index + 1))
			await get_tree().create_timer(0.2).timeout
			_check(bool(screen.get("read_along_done")),
				"item %d completes the second reading before NEXT" % (index + 1))
			_check(next != null and next.visible, "item %d correct word offers NEXT" % (index + 1))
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
			# A second tap on the disabled button must not award a second star.
			right_button.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("stars")) == stars_before + 1,
				"item %d cannot award a duplicate star" % (index + 1))
			_check(_star_text(screen) == "Stars: %d / %d" % [index + 1, EXPECTED.size()],
				"item %d duplicate tap leaves the visible counter unchanged" % (index + 1))
			if listen != null:
				listen.pressed.emit()
				await get_tree().process_frame
				_check(int(screen.get("stars")) == stars_before + 1
					and _star_text(screen) == "Stars: %d / %d" % [index + 1, EXPECTED.size()],
					"item %d replay after answering does not award another star" % (index + 1))
			if next != null and index < EXPECTED.size() - 1:
				next.pressed.emit()
				await get_tree().process_frame
				_check(int(screen.get("item_index")) == index + 1,
					"item %d NEXT advances to item %d" % [index + 1, index + 2])
				_check(_star_text(screen) == "Stars: %d / %d" % [index + 1, EXPECTED.size()],
					"item %d NEXT preserves the accumulated score on screen" % (index + 1))
	await _release(viewport)


func _check_completion_and_home() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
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
	var next: Button = screen.find_child("NextButton", true, false) as Button
	if next != null:
		next.pressed.emit()
	await get_tree().process_frame
	_check(bool(screen.get("completed")), "completion screen is shown")
	var score: Label = screen.find_child("CompletionScore", true, false) as Label
	_check(score != null and score.text == "Stars earned: 20 / 20",
		"completion shows the final score (got '%s')" % [
			"null" if score == null else score.text])
	var saved: Dictionary = GameState.home_word_corner.get("step3", {}) as Dictionary
	_check(bool(saved.get("completed", false)) and int(saved.get("correct", 0)) == 20,
		"step3 completion is saved separately")
	var back: Button = screen.find_child("BackToHub", true, false) as Button
	if back != null:
		back.pressed.emit()
	await get_tree().process_frame
	_check(int(screen.get("home_press_count")) >= 1, "completion BACK returns toward the hub")
	await _release(viewport)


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
	for node_name: String in [
		"TopRow", "HeaderRow", "TeachingPanel", "InstructionsPanel", "HintPanel"]:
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

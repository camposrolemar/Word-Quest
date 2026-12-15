extends Node
## Production regression test for Session 1 HOME / EXPLORE: Word Corner Listen and Tap.
##
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 3600 \
##       scenes/ui/test_word_corner_explore_harness.tscn \
##       -- --test-save-dir=user://__test_saves__/word_corner_explore/local
##
## Verifies the introduction (five target chips, five instruction cards, challenge, START),
## the LIVE 3D HOME + Player3D girl presentation, the exact ten approved items with TWO
## choices each, star scoring (one per item, never duplicated), retry after a wrong answer,
## speaker replay, completion, the step-2 progression record, PRACTICE AGAIN, HOME return
## and layout at the supported resolutions plus one portrait window.

const SCREEN: String = "res://scenes/ui/WordCornerExplore.tscn"
const HUB: String = "res://scenes/ui/HomeWordCorner.tscn"
const EXPECTED: Array = [
	["the", "the", "a", "the"],
	["a", "to", "a", "a"],
	["to", "to", "a", "to"],
	["is", "it", "is", "is"],
	["it", "it", "the", "it"],
	["the", "a", "the", "the"],
	["to", "is", "to", "to"],
	["it", "it", "a", "it"],
	["is", "is", "the", "is"],
	["a", "a", "it", "a"],
]
const TARGET_WORDS: Array[String] = ["the", "a", "to", "is", "it"]
const INSTRUCTIONS: Array[String] = [
	"Listen carefully to the word spoken by the app.",
	"Read the two word cards displayed on the screen.",
	"Tap the word that matches the word you heard.",
	"Get a star when you tap the right word first.",
	"If your answer is incorrect, listen again, check the choices, and try once more.",
]
const CHALLENGE: String = "Can you correctly identify all five target words: the, a, to, is, it? Listen carefully and do your best!"
## Logical canvas sizes under canvas_items+expand (approved D8): landscape
## windows always produce a 720-tall logical canvas (width follows aspect);
## portrait 720x1280 physical expands to 1280x2276 logical. Physical-pixel
## compliance on small windows is verified by windowed captures.
const SIZES: Array = [
	Vector2(1280, 720), Vector2(1229, 720), Vector2(1600, 720), Vector2(960, 720),
]
const PORTRAIT: Vector2 = Vector2(1280, 2276)
const MIN_TOUCH: float = 88.0

var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_word_corner_explore")
	get_tree().current_scene = null
	WordCornerExplore.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("AWD", "girl")
	await get_tree().process_frame

	_reset_layout_overrides()
	await _check_content_and_presentation()
	await _check_name_cases()
	for size: Vector2 in SIZES:
		await _check_layout(size)
	await _check_gameplay_fit_cases()
	await _check_portrait()
	await _check_items()
	await _check_completion_progression_and_navigation()

	WordCornerExplore.suppress_navigation = false
	if not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - Explore follows the approved ten-item listen-and-match spec over the live 3D HOME.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d Explore error(s)." % _failures)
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


func _check_content_and_presentation() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control

	var title: Label = screen.find_child("PlayerTitle", true, false) as Label
	_check(title != null and title.text == "AWD's Word Corner",
		"title uses the saved name verbatim (got '%s')" % [
			"null" if title == null else title.text])
	var sign: Label = screen.find_child("DestinationLabel", true, false) as Label
	_check(sign != null and sign.text == "DESTINATION: HOME",
		"destination sign reads DESTINATION: HOME")
	var welcome: Label = screen.find_child("WelcomeText", true, false) as Label
	_check(welcome != null and welcome.text ==
		"Hello, Grade 3 learners! Let's play a word-matching game!",
		"guide bubble carries the approved welcome line")

	for word: String in TARGET_WORDS:
		var chip: Control = screen.find_child("TargetChip_%s" % word, true, false) as Control
		var label: Label = screen.find_child("TargetChipLabel_%s" % word, true, false) as Label
		_check(chip != null and label != null and label.text == word,
			"target chip '%s' is displayed" % word)
	_check(_count_prefixed(screen, "TargetChip_") == 5, "exactly five target chips")

	# The wooden plaque shares the target-word axis and its lettering sits in the
	# middle of the sign's usable face, not against the bottom rim.
	var title_sign: Control = screen.find_child("TitleSign", true, false) as Control
	var targets: Control = screen.find_child("TargetWords", true, false) as Control
	_check(title_sign != null and targets != null
		and absf(title_sign.get_global_rect().get_center().x
			- targets.get_global_rect().get_center().x) <= 2.0,
		"title plaque is centred on the target-word axis")
	if title_sign != null and title != null:
		var sign_rect: Rect2 = title_sign.get_global_rect()
		var title_rect: Rect2 = title.get_global_rect()
		_check(absf(title_rect.get_center().x - sign_rect.get_center().x) <= 2.0,
			"title text is horizontally centred in the plaque")
		_check(absf(title_rect.get_center().y - (sign_rect.position.y
				+ sign_rect.size.y * 0.544)) <= sign_rect.size.y * 0.12,
			"title text is vertically centred on the sign face (y %.1f of %.1f..%.1f)" % [
				title_rect.get_center().y, sign_rect.position.y, sign_rect.end.y])
	# The sign is now SIMULATE's two-line cream inset, not one outlined label.
	var title_inset: Control = screen.find_child("TitleInset", true, false) as Control
	var title_name: Label = screen.find_child("TitleName", true, false) as Label
	var title_words: Label = screen.find_child("TitleWords", true, false) as Label
	_check(title_inset != null, "the plaque carries SIMULATE's cream inset")
	_check(title_name != null and title_name.text == "AWD's",
		"the inset's first line is the learner's name")
	_check(title_words != null and title_words.text == "Word Corner",
		"the inset's second line is Word Corner")
	if title_name != null:
		var fitted: int = title_name.get_theme_font_size("font_size")
		_check(fitted >= 14, "the inset lettering stays readable (%d px)" % fitted)

	for index: int in INSTRUCTIONS.size():
		var card: Control = screen.find_child(
			"InstructionCard_%d" % (index + 1), true, false) as Control
		var text: Label = screen.find_child(
			"InstructionText_%d" % (index + 1), true, false) as Label
		_check(card != null, "instruction card %d exists" % (index + 1))
		_check(text != null and text.text == INSTRUCTIONS[index],
			"instruction %d has the exact wording" % (index + 1))

	# The START screen teaches with the five cards only: listen / choose /
	# correct / incorrect are live gameplay feedback, never static examples.
	_check(screen.find_child("DemoPanels", true, false) == null,
		"no demonstration panel row on the START screen")
	for index: int in 4:
		_check(screen.find_child("DemoPanel_%d" % (index + 1), true, false) == null,
			"demonstration panel %d is absent from START" % (index + 1))
	_check(screen.find_child("DemoWord_the", true, false) == null
		and screen.find_child("TapHand", true, false) == null,
		"no static sample cards or pointing hand on START")

	var banner: Control = screen.find_child("ChallengeBanner", true, false) as Control
	var challenge: Label = screen.find_child("ChallengeText", true, false) as Label
	_check(banner != null and challenge != null and challenge.text == CHALLENGE,
		"challenge banner carries the exact challenge text")
	var start: Button = screen.find_child("StartButton", true, false) as Button
	_check(start != null, "START button is offered")
	_check(screen.find_child("DemoStrip", true, false) == null,
		"no static demonstration infographic substitutes for the cards")
	_check(screen.find_child("GuideFigure", true, false) == null,
		"no 2D guide figure substitutes for the 3D girl")

	# Before START: introduction only, no answer cards and no result.
	_check(_choice_buttons(screen).is_empty(), "no answer cards before START")
	_check(screen.find_child("NextButton", true, false) == null, "no NEXT before START")
	_check(screen.find_child("Feedback", true, false) == null, "no result before START")

	# Live 3D HOME presentation: container + own-world viewport + house + girl.
	var backdrop: SubViewportContainer = screen.find_child(
		"RoomBackdrop", true, false) as SubViewportContainer
	_check(backdrop != null, "RoomBackdrop is the live 3D SubViewport container")
	var inner: SubViewport = screen.find_child("RoomBackdropViewport", true, false) as SubViewport
	_check(inner != null and inner.own_world_3d, "presentation viewport uses its own 3D world")
	var home_root: Node3D = screen.find_child("HomeRoot", true, false) as Node3D
	_check(home_root != null, "production Filipino HOME is built in the presentation viewport")
	if home_root != null:
		_check(home_root.find_child("SofaBase", true, false) != null,
			"HOME interior has the sala sofa")
		_check(home_root.find_child("HomeDoorHinge", true, false) != null,
			"HOME interior has the wooden door")
		_check(home_root.find_child("HomeInteriorZone", true, false) == null,
			"village camera interior zone is pruned from the presentation copy")
	var girl: Node = screen.find_child("WordCornerGuide", true, false)
	_check(girl != null, "existing Player3D girl avatar is present in the presentation")
	if girl != null:
		_check(not bool(girl.get("simulate_physics")), "girl avatar physics is disabled")
		_check(not bool(girl.get("control_enabled")), "girl avatar controls are disabled")
		_check(bool(girl.get("visible")), "girl avatar is visible")
		var player: Node = girl.get_node_or_null("Model/PrototypeAnimPlayer")
		_check(player != null and bool(player.call("is_playing")),
			"girl avatar idle animation is playing")

	# START opens the first item and speaks it.
	if start != null:
		start.pressed.emit()
		await get_tree().process_frame
	var choices: Array[Button] = _choice_buttons(screen)
	_check(choices.size() == 2, "exactly two answer cards after START (%d)" % choices.size())
	var progress: Label = screen.find_child("ProgressText", true, false) as Label
	_check(progress != null and progress.text == "Item 1 of 10", "START opens item 1")
	var hint: Label = screen.find_child("FeedbackHint", true, false) as Label
	_check(hint != null, "feedback area starts neutral")
	_check(screen.get("last_spoken_word") == "the", "item 1 asks for 'the'")
	_check(bool(screen.get("last_play_ok")) == Session1Audio.has_word("the"),
		"item 1 uses the real pronunciation asset")
	var replay: Button = screen.find_child("ReplayWord", true, false) as Button
	_check(replay != null, "speaker replay control exists")
	if replay != null:
		screen.set("last_spoken_word", "")
		replay.pressed.emit()
		await get_tree().process_frame
		_check(screen.get("last_spoken_word") == "the", "speaker replays the current word")

	await _release(viewport)


## The entered name must survive unchanged all the way to the Explore title.
func _check_name_cases() -> void:
	for name_case: String in ["AWD", "Maria", "Juan Miguel"]:
		GameState.set_profile(name_case, "girl")
		await get_tree().process_frame
		var built: Array = await _build(Vector2(1280, 720))
		var viewport: SubViewport = built[0] as SubViewport
		var screen: Control = built[1] as Control
		var title: Label = screen.find_child("PlayerTitle", true, false) as Label
		_check(title != null and title.text == "%s's Word Corner" % name_case,
			"name '%s' keeps its capitalization in the title (got '%s')" % [
				name_case, "null" if title == null else title.text])
		await _release(viewport)
	GameState.set_profile("AWD", "girl")
	await get_tree().process_frame


func _check_layout(size: Vector2) -> void:
	var built: Array = await _build(size)
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var tag: String = "%dx%d" % [int(size.x), int(size.y)]

	# Header contract at every supported window: the plaque shares the target
	# strip's axis and the lettering never leaves the wooden board.
	_check_header_alignment(screen, tag)

	# Introduction layout: all five cards exist with real, non-zero surfaces.
	for index: int in 5:
		var card: Control = screen.find_child(
			"InstructionCard_%d" % (index + 1), true, false) as Control
		_check(card != null and card.size.x > 10.0 and card.size.y > 10.0,
			"%s: instruction card %d is laid out (%.0fx%.0f)" % [
				tag, index + 1, 0.0 if card == null else card.size.x,
				0.0 if card == null else card.size.y])
	var start: Button = screen.find_child("StartButton", true, false) as Button
	_check(start != null, "%s: START exists" % tag)
	if start == null:
		await _release(viewport)
		return
	start.pressed.emit()
	for frame: int in 3:
		await get_tree().process_frame

	var choices: Array[Button] = _choice_buttons(screen)
	_check(choices.size() == 2, "%s: exactly two answer cards (%d)" % [tag, choices.size()])
	var rects: Array[Rect2] = []
	for button: Button in choices:
		var rect: Rect2 = button.get_global_rect()
		rects.append(rect)
		_check(rect.size.x >= MIN_TOUCH and rect.size.y >= MIN_TOUCH,
			"%s: '%s' is a real touch target (%.0fx%.0f)" % [
				tag, button.text, rect.size.x, rect.size.y])
		_check(rect.position.x >= -1.0 and rect.end.x <= size.x + 1.0
			and rect.position.y >= -1.0 and rect.end.y <= size.y + 1.0,
			"%s: '%s' is on screen (x %.0f..%.0f y %.0f..%.0f of %.0f) " % [
				tag, button.text, rect.position.x, rect.end.x,
				rect.position.y, rect.end.y, size.y])
	var overlaps: int = 0
	for i: int in rects.size():
		for j: int in range(i + 1, rects.size()):
			var hit: Rect2 = rects[i].intersection(rects[j])
			if hit.size.x > 1.0 and hit.size.y > 1.0:
				overlaps += 1
	_check(overlaps == 0, "%s: the two word cards do not overlap (%d)" % [tag, overlaps])

	var game: Control = screen.find_child("GamePanel", true, false) as Control
	_check(game != null and game.get_global_rect().end.y <= size.y + 1.0,
		"%s: game panel is on screen (y %.0f..%.0f of %.0f)" % [
			tag,
			game.get_global_rect().position.y if game != null else -1.0,
			game.get_global_rect().end.y if game != null else -1.0,
			size.y])
	var home: Button = screen.find_child("HomeButton", true, false) as Button
	_check(home != null and home.size.x >= MIN_TOUCH and home.size.y >= MIN_TOUCH,
		"%s: HOME button is a real touch target" % tag)
	await _release(viewport)


func _check_header_alignment(screen: Control, tag: String) -> void:
	var sign: Control = screen.find_child("TitleSign", true, false) as Control
	var targets: Control = screen.find_child("TargetWords", true, false) as Control
	var title: Label = screen.find_child("PlayerTitle", true, false) as Label
	_check(sign != null and targets != null
		and absf(sign.get_global_rect().get_center().x
			- targets.get_global_rect().get_center().x) <= 2.0,
		"%s: title plaque is centred on the target-word axis" % tag)
	if sign == null or title == null:
		return
	var sign_rect: Rect2 = sign.get_global_rect()
	var title_rect: Rect2 = title.get_global_rect()
	_check(title_rect.position.x >= sign_rect.position.x - 1.0
		and title_rect.end.x <= sign_rect.end.x + 1.0
		and title_rect.position.y >= sign_rect.position.y - 1.0
		and title_rect.end.y <= sign_rect.end.y + 1.0,
		"%s: title text stays inside the plaque" % tag)


## Real-window configurations for the gameplay-fit check: the forced canvas the
## harness builds at, the physical height a device would report, and whether it is
## a phone. Under canvas_items+expand the logical canvas stays about 720 tall in
## landscape, so the physical height is what inflates the touch floor.
const GAMEPLAY_FIT_CASES: Array = [
	{"size": Vector2(1280, 720), "physical": 720.0, "mobile": false},
	{"size": Vector2(1229, 720), "physical": 720.0, "mobile": false},
	{"size": Vector2(1600, 720), "physical": 720.0, "mobile": false},
	{"size": Vector2(960, 720), "physical": 720.0, "mobile": false},
	{"size": Vector2(1280, 720), "physical": 1080.0, "mobile": false},
	{"size": Vector2(1280, 720), "physical": 480.0, "mobile": true},
	{"size": Vector2(1280, 720), "physical": 540.0, "mobile": true},
	{"size": Vector2(1280, 720), "physical": 720.0, "mobile": true},
	{"size": Vector2(1280, 720), "physical": 1080.0, "mobile": true},
]
## A control at exactly the 88 px floor can read 87.999 after float scaling.
const PHYSICAL_TOUCH: float = 87.5


func _reset_layout_overrides() -> void:
	WordCornerExplore.test_physical_height = 0.0
	WordCornerExplore.test_mobile_override = -1


## One logical px is physical_height / 720 physical px: a landscape canvas stays
## about 720 logical units tall under canvas_items + expand.
func _physical(rect_size: Vector2, physical_height: float) -> Vector2:
	return rect_size * (physical_height / 720.0)


func _check_gameplay_fit_cases() -> void:
	for case: Dictionary in GAMEPLAY_FIT_CASES:
		await _check_gameplay_fit(case)
	_reset_layout_overrides()


## Answers a real EXPLORE item and proves the whole activity panel -- including
## the dynamically added NEXT row and the feedback panel -- stays inside the
## viewport, and that the physical pixel sizes hold, at desktop and mobile sizes.
## The mobile branch is driven by the injectable overrides, not by OS.has_feature().
func _check_gameplay_fit(case: Dictionary) -> void:
	var size: Vector2 = case["size"] as Vector2
	var physical_height: float = float(case["physical"])
	var mobile: bool = bool(case["mobile"])
	var tag: String = "%.0fx%.0f canvas @ %.0fpx physical (%s)" % [
		size.x, size.y, physical_height, "mobile" if mobile else "desktop"]
	WordCornerExplore.test_physical_height = physical_height
	WordCornerExplore.test_mobile_override = 1 if mobile else 0
	var built: Array = await _build(size)
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control

	_check(bool(screen.get("mobile_layout_active")) == mobile,
		"%s: mobile layout branch executed = %s" % [tag, str(mobile)])
	var start: Button = screen.find_child("StartButton", true, false) as Button
	if start == null:
		_check(false, "%s: START exists" % tag)
		_reset_layout_overrides()
		await _release(viewport)
		return
	start.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(screen.find_child("NextButton", true, false) == null,
		"%s: no NEXT before answering" % tag)

	var right: Button = screen.find_child("Choice_the", true, false) as Button
	_check(right != null, "%s: the first answer card exists" % tag)
	if right != null:
		right.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame

	var safe_y: float = UIKit.safe_inset(size.y, false)
	var inner_rect: Rect2 = Rect2(Vector2(0.0, safe_y), size - Vector2(0.0, safe_y * 2.0))
	var next: Button = screen.find_child("NextButton", true, false) as Button
	var feedback: Control = screen.find_child("FeedbackPanel", true, false) as Control
	var panel: Control = screen.find_child("GamePanel", true, false) as Control
	var scroll: ScrollContainer = screen.find_child("QuestionScroll", true, false) as ScrollContainer
	_check(next != null, "%s: NEXT appears after the correct answer" % tag)
	_check(feedback != null, "%s: the feedback panel exists" % tag)
	if panel != null:
		_check(panel.get_global_rect().end.y <= size.y - safe_y + 1.0,
			"%s: the complete activity panel is inside the viewport (end %.1f of %.1f)" % [
				tag, panel.get_global_rect().end.y, size.y - safe_y])
	if next != null:
		var next_rect: Rect2 = next.get_global_rect()
		_check(inner_rect.encloses(next_rect),
			"%s: NEXT is fully inside the viewport (y %.1f..%.1f of %.1f)" % [
				tag, next_rect.position.y, next_rect.end.y, size.y - safe_y])
		_check(next_rect.position.x >= -1.0 and next_rect.end.x <= size.x + 1.0,
			"%s: NEXT has no horizontal overflow" % tag)
	if feedback != null:
		_check(inner_rect.encloses(feedback.get_global_rect()),
			"%s: the feedback panel is fully inside the viewport" % tag)
	if scroll != null and not mobile:
		_check(not scroll.get_v_scroll_bar().visible,
			"%s: the question area needs no scrollbar on desktop" % tag)

	var controls: Array[Control] = []
	var back: Button = screen.find_child("HomeButton", true, false) as Button
	var replay: Button = screen.find_child("ReplayWord", true, false) as Button
	if back != null:
		controls.append(back)
	if next != null:
		controls.append(next)
	if replay != null:
		controls.append(replay)
	for button: Button in _choice_buttons(screen):
		controls.append(button)
	for control: Control in controls:
		var phys: Vector2 = _physical(control.get_global_rect().size, physical_height)
		_check(phys.x >= PHYSICAL_TOUCH and phys.y >= PHYSICAL_TOUCH,
			"%s: '%s' is %.0fx%.0f physical px (floor 88)" % [
				tag, control.name, phys.x, phys.y])
	_reset_layout_overrides()
	await _release(viewport)


func _check_portrait() -> void:
	var built: Array = await _build(PORTRAIT)
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	_check_header_alignment(screen, "portrait")
	for index: int in 5:
		_check(screen.find_child(
			"InstructionCard_%d" % (index + 1), true, false) != null,
			"portrait: instruction card %d exists" % (index + 1))
	var start: Button = screen.find_child("StartButton", true, false) as Button
	_check(start != null, "portrait: START exists")
	if start != null:
		var rect: Rect2 = start.get_global_rect()
		_check(rect.position.y >= -1.0 and rect.end.y <= PORTRAIT.y + 1.0,
			"portrait: START stays on screen (y %.0f..%.0f of %.0f)" % [
				rect.position.y, rect.end.y, PORTRAIT.y])
		start.pressed.emit()
		await get_tree().process_frame
	var choices: Array[Button] = _choice_buttons(screen)
	_check(choices.size() == 2, "portrait: two answer cards (%d)" % choices.size())
	for button: Button in choices:
		var rect: Rect2 = button.get_global_rect()
		_check(rect.position.x >= -1.0 and rect.end.x <= PORTRAIT.x + 1.0,
			"portrait: '%s' stays inside the width (%.0f..%.0f)" % [
				button.text, rect.position.x, rect.end.x])
	await _release(viewport)


func _check_items() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var table: Array = screen.get_script().get_script_constant_map().get("ITEMS", []) as Array
	_check(table.size() == EXPECTED.size(), "ten approved items are loaded (%d)" % table.size())
	for index: int in mini(table.size(), EXPECTED.size()):
		var row: Dictionary = table[index]
		var expected: Array = EXPECTED[index]
		_check(str(row["spoken"]) == str(expected[0])
			and (row["choices"] as Array)[0] == expected[1]
			and (row["choices"] as Array)[1] == expected[2]
			and str(row["answer"]) == expected[3],
			"item %d matches the approved spoken word, choices and answer" % (index + 1))

	for index: int in EXPECTED.size():
		var expected: Array = EXPECTED[index]
		screen.set("item_index", index)
		screen.set("answered", false)
		screen.set("tried", false)
		screen.call("_render_game", true)
		await get_tree().process_frame
		_check(screen.get("last_spoken_word") == str(expected[0]),
			"item %d asks for the right recording (%s)" % [index + 1, str(expected[0])])
		_check(screen.get("last_play_ok") == Session1Audio.has_word(str(expected[0])),
			"item %d uses the real pronunciation asset" % (index + 1))
		var progress: Label = screen.find_child("ProgressText", true, false) as Label
		_check(progress != null and progress.text == "Item %d of 10" % (index + 1),
			"item %d progress is correct" % (index + 1))
		var choices: Array[Button] = _choice_buttons(screen)
		_check(choices.size() == 2, "item %d shows exactly two choices (%d)" % [
			index + 1, choices.size()])

		var wrong: String = str(expected[2] if str(expected[1]) == str(expected[3]) else expected[1])
		var wrong_button: Button = screen.find_child("Choice_%s" % wrong, true, false) as Button
		var stars_before: int = int(screen.get("stars"))
		if wrong_button != null:
			wrong_button.pressed.emit()
			await get_tree().process_frame
			_check(bool(screen.get("tried")) and int(screen.get("item_index")) == index
				and not bool(screen.get("answered")),
				"item %d wrong answer does not advance and stays tappable" % (index + 1))
			_check(int(screen.get("stars")) == stars_before,
				"item %d wrong answer awards no star" % (index + 1))
			var feedback: Label = screen.find_child("Feedback", true, false) as Label
			_check(feedback != null and feedback.text.begins_with("Try again!"),
				"item %d shows retry feedback" % (index + 1))
			_check(feedback == null or not feedback.text.contains("Great job"),
				"item %d never shows success after a wrong answer" % (index + 1))
			_check(screen.find_child("NextButton", true, false) == null,
				"item %d offers no NEXT after a wrong answer" % (index + 1))
			_check(screen.get("last_spoken_word") == str(expected[0]),
				"item %d replays the word after a wrong answer" % (index + 1))
			var still_live: bool = true
			for button: Button in _choice_buttons(screen):
				if button.disabled:
					still_live = false
			_check(still_live, "item %d keeps both cards active for a retry" % (index + 1))
		var right_button: Button = screen.find_child(
			"Choice_%s" % str(expected[3]), true, false) as Button
		if right_button != null:
			right_button.pressed.emit()
			await get_tree().process_frame
			var success: Label = screen.find_child("Feedback", true, false) as Label
			_check(success != null and success.text.begins_with("Great job!"),
				"item %d shows one success state after the correct answer" % (index + 1))
			_check(success == null or not success.text.contains("Try again"),
				"item %d never shows retry after the correct answer" % (index + 1))
			_check(screen.find_child("NextButton", true, false) != null,
				"item %d offers NEXT after the correct answer" % (index + 1))
			# Approved D2 first-try rule: this item already had a wrong tap, so the
			# eventual correct answer completes it but pops no star and pays none.
			_check(screen.find_child("StarPop", true, false) == null,
				"item %d retry-correct pops no star reward" % (index + 1))
			_check(int(screen.get("stars")) == stars_before,
				"item %d correct-after-retry awards no star (%d -> %d)" % [
					index + 1, stars_before, int(screen.get("stars"))])
			# A manual repeat of the same signal must never pay twice.
			var after_first: int = int(screen.get("stars"))
			right_button.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("stars")) == after_first,
				"item %d repeated tap cannot duplicate the star" % (index + 1))
	await _release(viewport)


func _check_completion_progression_and_navigation() -> void:
	GameState.reset_progress()
	GameState.set_profile("AWD", "girl")
	await get_tree().process_frame
	var results_before: Dictionary = GameState.session_results.duplicate(true)
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control

	screen.set("item_index", 9)
	screen.set("answered", false)
	screen.set("tried", false)
	screen.set("stars", 9)
	screen.set("scored_items", {})
	screen.call("_render_game", true)
	await get_tree().process_frame
	var right: Button = screen.find_child("Choice_a", true, false) as Button
	if right != null:
		right.pressed.emit()
	await get_tree().process_frame
	var next: Button = screen.find_child("NextButton", true, false) as Button
	if next != null:
		next.pressed.emit()
	await get_tree().process_frame
	_check(bool(screen.get("completed")), "completion screen is shown")
	var title: Label = screen.find_child("CompletionTitle", true, false) as Label
	_check(title != null and title.text == "Congratulations!", "completion congratulates")
	var subtitle: Label = screen.find_child("CompletionSubtitle", true, false) as Label
	_check(subtitle != null and subtitle.text == "You completed Word Corner!",
		"completion names the activity")
	var score: Label = screen.find_child("CompletionScore", true, false) as Label
	_check(score != null and score.text == "Stars earned: 10 / 10",
		"completion shows the earned stars (got '%s')" % [
			"null" if score == null else score.text])

	var step2: Dictionary = GameState.home_word_corner.get("step2", {}) as Dictionary
	_check(int(step2.get("correct", -1)) == 10 and int(step2.get("total", -1)) == 10
		and bool(step2.get("completed", false)),
		"step-2 progression record stores 10/10 completed (%s)" % str(step2))
	_check(GameState.session_results == results_before,
		"finishing Explore does not record an unrelated session attempt")

	# PRACTICE AGAIN restarts the same activity from item 1.
	var again: Button = screen.find_child("PracticeAgain", true, false) as Button
	_check(again != null, "PRACTICE AGAIN is offered")
	if again != null:
		again.pressed.emit()
		await get_tree().process_frame
		_check(not bool(screen.get("completed")), "PRACTICE AGAIN leaves the completion screen")
		_check(int(screen.get("item_index")) == 0 and int(screen.get("stars")) == 0,
			"PRACTICE AGAIN resets item and stars")
		var progress: Label = screen.find_child("ProgressText", true, false) as Label
		_check(progress != null and progress.text == "Item 1 of 10",
			"PRACTICE AGAIN speaks item 1 again")

	# Complete once more so the completion screen's own BACK TO WORD CORNER can be used.
	screen.set("item_index", 9)
	screen.set("answered", false)
	screen.set("tried", false)
	screen.set("stars", 9)
	screen.set("scored_items", {})
	screen.call("_render_game", true)
	await get_tree().process_frame
	var final_right: Button = screen.find_child("Choice_a", true, false) as Button
	if final_right != null:
		final_right.pressed.emit()
	await get_tree().process_frame
	var final_next: Button = screen.find_child("NextButton", true, false) as Button
	if final_next != null:
		final_next.pressed.emit()
	await get_tree().process_frame
	var step2_second: Dictionary = GameState.home_word_corner.get("step2", {}) as Dictionary
	_check(int(step2_second.get("correct", -1)) == 10
		and int(step2_second.get("attempts", -1)) == 2,
		"second completion increments attempts exactly once, best stays 10 (%s)" % str(step2_second))

	# Weaker replay (approved D7): wrong-first then correct on the last item
	# scores 9 in-memory; the stored best must stay 10, attempts becomes 3.
	var again2: Button = screen.find_child("PracticeAgain", true, false) as Button
	if again2 != null:
		again2.pressed.emit()
		await get_tree().process_frame
	screen.set("item_index", 9)
	screen.set("answered", false)
	screen.set("tried", false)
	screen.set("stars", 9)
	screen.set("scored_items", {})
	screen.call("_render_game", true)
	await get_tree().process_frame
	var wrong_last: Button = null
	for choice_btn: Button in _choice_buttons(screen):
		if choice_btn.name != "Choice_a":
			wrong_last = choice_btn
			break
	if wrong_last != null:
		wrong_last.pressed.emit()
		await get_tree().process_frame
	var weak_right: Button = screen.find_child("Choice_a", true, false) as Button
	if weak_right != null:
		weak_right.pressed.emit()
	await get_tree().process_frame
	_check(int(screen.get("stars")) == 9,
		"weaker replay retry-correct earns no star (first-try rule)")
	var weak_next: Button = screen.find_child("NextButton", true, false) as Button
	if weak_next != null:
		weak_next.pressed.emit()
	await get_tree().process_frame
	var step2_weak: Dictionary = GameState.home_word_corner.get("step2", {}) as Dictionary
	_check(int(step2_weak.get("correct", -1)) == 10
		and int(step2_weak.get("attempts", -1)) == 3,
		"weaker replay preserves stored best 10 and increments attempts (%s)" % str(step2_weak))

	screen.set("home_press_count", 0)
	var back: Button = screen.find_child("BackToHub", true, false) as Button
	_check(back != null, "BACK TO WORD CORNER is offered on completion")
	if back != null:
		back.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("home_press_count")) == 1, "BACK TO WORD CORNER handles a tap")
	var hub_path: String = str(screen.get_script().get_script_constant_map().get("HUB_SCENE", ""))
	_check(hub_path == HUB and ResourceLoader.exists(hub_path),
		"BACK destination is the Session 1 hub (%s)" % hub_path)
	await _release(viewport)


func _choice_buttons(node: Node) -> Array[Button]:
	var out: Array[Button] = []
	for button: Button in _buttons(node):
		if button.name.begins_with("Choice_"):
			out.append(button)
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


func _count_prefixed(root: Node, prefix: String) -> int:
	var count: int = 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back() as Node
		if str(node.name).begins_with(prefix):
			count += 1
		for child: Node in node.get_children():
			stack.append(child)
	return count


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
		return
	_failures += 1
	print("   FAIL %s" % message)

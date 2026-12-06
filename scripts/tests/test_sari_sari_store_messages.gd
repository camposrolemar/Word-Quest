extends Node
## Focused regression test for SARI-SARI STORE / Activity 2 - EXPLORE:
## Complete the Store Messages.
##
## Checks the client's exact five target words and 20-item fill-blank sequence
## (sentence, blank position, choice order and answer), the listen / replay /
## retry / completed-sentence / star / next flow, missed-word review,
## completion recording through GameState.record_word_trail_step, replay, back
## navigation, and the no-scroll budget at every required viewport size.

const SCREEN: String = "res://scenes/ui/SariSariStoreMessages.tscn"
const TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"
const SAVE_KEY: String = "sari_sari_store"
const STEP: String = "step2"

const TARGETS: Array[String] = ["is", "this", "your", "yes", "it"]
const EXPECTED: Array = [
	{"sentence": "_____ this your purse?", "choices": ["Is", "Yes", "It"], "answer": "Is"},
	{"sentence": "Is ___ your purse?", "choices": ["your", "this", "it"], "answer": "this"},
	{"sentence": "Is this ___ purse?", "choices": ["yes", "it", "your"], "answer": "your"},
	{"sentence": "Yes, ___ is!", "choices": ["it", "this", "your"], "answer": "it"},
	{"sentence": "___ is a snack.", "choices": ["This", "Your", "Yes"], "answer": "This"},
	{"sentence": "___ this your bag?", "choices": ["Is", "It", "Yes"], "answer": "Is"},
	{"sentence": "Yes, ___ is my bag.", "choices": ["this", "it", "your"], "answer": "this"},
	{"sentence": "Is this ___ notebook?", "choices": ["your", "it", "yes"], "answer": "your"},
	{"sentence": "___ is your pencil.", "choices": ["It", "Yes", "Your"], "answer": "It"},
	{"sentence": "Is ___ your book?", "choices": ["this", "yes", "it"], "answer": "this"},
	{"sentence": "Yes, it ___.", "choices": ["your", "is", "this"], "answer": "is"},
	{"sentence": "___ this your coin?", "choices": ["Is", "Your", "It"], "answer": "Is"},
	{"sentence": "___ is a bottle.", "choices": ["This", "Yes", "Your"], "answer": "This"},
	{"sentence": "Is this ___ wallet?", "choices": ["your", "it", "yes"], "answer": "your"},
	{"sentence": "Yes, ___ is.", "choices": ["your", "this", "it"], "answer": "it"},
	{"sentence": "___ is my snack.", "choices": ["It", "Your", "Yes"], "answer": "It"},
	{"sentence": "Is ___ your bag?", "choices": ["it", "this", "yes"], "answer": "this"},
	{"sentence": "___, it is!", "choices": ["Yes", "Your", "This"], "answer": "Yes"},
	{"sentence": "This ___ a pencil.", "choices": ["yes", "is", "your"], "answer": "is"},
	{"sentence": "Is this ___ purse?", "choices": ["it", "your", "yes"], "answer": "your"},
]
const SIZES: Array[Vector2] = [
	Vector2(1280, 720), Vector2(1024, 600), Vector2(854, 480), Vector2(600, 800),
]

var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_sari_sari_store_messages")
	get_tree().current_scene = null
	SariSariStoreMessages.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("TEST_PLAYER_ONLY", "boy")
	await get_tree().process_frame

	await _check_route()
	await _check_content_and_layout()
	await _check_gameplay()
	await _check_completion_and_save()
	await _check_character_switch()
	for size: Vector2 in SIZES:
		await _check_responsive(size)

	SariSariStoreMessages.suppress_navigation = false
	if _save != null and not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - Complete the Store Messages delivers the five target words and 20 exact items without scrolling.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d Complete the Store Messages error(s)." % _failures)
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
	for _i: int in 6:
		await get_tree().process_frame
	return [viewport, screen]


func _release(viewport: SubViewport) -> void:
	viewport.queue_free()
	await get_tree().process_frame
	UIKit.forced_viewport_size = Vector2.ZERO


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   " + message)
	else:
		_failures += 1
		print("   FAIL " + message)


func _text_of(screen: Node, node_name: String) -> String:
	var node: Node = screen.find_child(node_name, true, false)
	if node is Label:
		return (node as Label).text
	if node is Button:
		return (node as Button).text
	return ""


func _find_choice(screen: Node, word: String) -> Button:
	for child: Node in screen.find_children("*", "Button", true, false):
		var button: Button = child as Button
		if button != null and button.name.begins_with("Choice_") \
				and button.text.strip_edges().to_lower() == word.strip_edges().to_lower():
			return button
	return null


func _check_route() -> void:
	var overlay: Script = load("res://scripts/gameplay/activity_overlay.gd") as Script
	for key: String in ["HOSTED_SCREENS", "SELF_NAVIGATING_SCREENS"]:
		var listed: Array = overlay.get_script_constant_map().get(key, []) as Array
		_check(listed.has(SCREEN), "Complete the Store Messages is registered in %s" % key)
	if not GameState.unlocked_locations.has("sari_sari_store"):
		GameState.unlocked_locations.append("sari_sari_store")
	var trail: Control = (load(TRAIL_SCENE) as PackedScene).instantiate() as Control
	trail.set("entry_location", "sari_sari_store")
	add_child(trail)
	await get_tree().process_frame
	var card: Control = trail.find_child("StepCard_step2", true, false) as Control
	var wired: bool = false
	if card != null:
		for child: Node in card.get_children():
			if child is Button:
				for connection: Dictionary in (child as Button).pressed.get_connections():
					var cb: Callable = connection.get("callable", Callable()) as Callable
					if cb.is_valid() and cb.get_method() == "_open_step":
						wired = true
	_check(wired, "Store EXPLORE card routes through _open_step")
	var path: String = str(trail.get_script().get_script_constant_map().get(
		"SARI_SARI_STORE_MESSAGES_SCENE", ""))
	_check(ResourceLoader.exists(path), "Complete the Store Messages destination exists")
	trail.queue_free()
	await get_tree().process_frame


func _check_content_and_layout() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var table: Dictionary = screen.get_script().get_script_constant_map()
	_check(str(table.get("TARGET_WORDS", [])) == str(TARGETS),
		"five target words are exact and ordered")
	var embedded: Array = table.get("CLIENT_ITEMS", []) as Array
	_check(embedded.size() == 20, "the embedded client list has 20 items")
	var loaded: Array = screen.get("items") as Array
	_check(loaded.size() == 20, "the activity loads exactly 20 items")
	for i: int in mini(20, loaded.size()):
		var row: Dictionary = loaded[i] as Dictionary
		var exp: Dictionary = EXPECTED[i] as Dictionary
		_check(str(row.get("sentence", "")) == str(exp.get("sentence", "")),
			"item %d sentence and blank position match" % (i + 1))
		_check(str(row.get("answer", "")) == str(exp.get("answer", "")),
			"item %d answer matches" % (i + 1))
		_check(str(row.get("choices", [])) == str(exp.get("choices", [])),
			"item %d choice order matches" % (i + 1))
		if i < embedded.size():
			var src: Dictionary = embedded[i] as Dictionary
			_check(str(src.get("sentence", "")) == str(exp.get("sentence", "")),
				"embedded item %d matches the client sentence" % (i + 1))
			_check(str(src.get("choices", [])) == str(exp.get("choices", [])),
				"embedded item %d matches the client choices" % (i + 1))
	_check(_text_of(screen, "DestinationLabel") == "DESTINATION: SARI-SARI STORE",
		"destination header is shown")
	_check(_text_of(screen, "StepLabel") == "STEP 2: EXPLORE", "step sign is shown")
	_check(_text_of(screen, "TitleLabel") == "COMPLETE THE STORE MESSAGES", "title is shown")
	_check(screen.find_child("SentenceBoard", true, false) != null,
		"sentence board exists")
	_check(_text_of(screen, "SentenceText") == "_____ this your purse?",
		"item 1 incomplete sentence is shown with its blank")
	_check(_text_of(screen, "TargetWordsCaption") == "TARGET WORDS:",
		"target words caption is shown")
	_check(screen.find_child("TargetWordPanel", true, false) != null,
		"target word panel is shown")
	for w: String in TARGETS:
		_check(screen.find_child("TargetWord_%s" % w, true, false) != null,
			"target word %s is visible" % w)
	_check(screen.find_child("ListenButton", true, false) != null, "LISTEN button exists")
	_check(screen.find_child("ReplayButton", true, false) != null, "REPLAY button exists")
	_check(screen.find_child("ChoicesRow", true, false) != null, "three answer cards exist")
	_check(screen.find_child("InstructionsPanel", true, false) != null,
		"instructions panel exists")
	var instructions: Control = screen.find_child("InstructionsPanel", true, false) as Control
	_check(instructions != null and instructions.size.x > 800.0,
		"instructions panel expands across the freed lower width")
	_check(screen.find_child("SampleItemPanel", true, false) == null,
		"sample item panel is completely removed")
	_check(screen.find_child("SampleTitle", true, false) == null \
			and screen.find_child("SampleSentence", true, false) == null \
			and screen.find_child("SampleFeedback", true, false) == null \
			and screen.find_child("SampleCompletedSentence", true, false) == null,
		"no sample-only nodes remain")
	var sample_controls: int = 0
	for child: Node in screen.find_children("*", "Button", true, false):
		if (child as Button).name.begins_with("Sample"):
			sample_controls += 1
	_check(sample_controls == 0, "no sample-only audio or answer controls are present")
	_check(screen.find_child("MoreExamplesPanel", true, false) == null,
		"more examples panel is completely removed")
	_check(screen.find_child("ExamplesTitle", true, false) == null \
			and screen.find_child("ExampleRow1", true, false) == null,
		"no example rows or titles remain")
	_check(screen.find_child("StoreDisplay", true, false) != null,
		"3D store display exists")
	_check(screen.find_child("Avatar", true, false) != null,
		"the selected 3D avatar is in the store display")
	for wall_name: String in ["StoreWallEastRear", "StoreWallSouth", "StoreWallNorth",
			"StoreWallWestSouth", "StoreWallWestNorth", "StoreLintel",
			"StoreCornerPost0", "StoreSkirtWest", "StoreSkirtSouth",
			"StoreShutter0", "StoreRoof"]:
		_check(screen.find_child(wall_name, true, false) != null,
			"complete store wall node %s exists" % wall_name)
	for collider_name: String in ["StoreWallEastRearCollider", "StoreWallSouthCollider",
			"StoreWallNorthCollider"]:
		_check(screen.find_child(collider_name, true, false) != null,
			"wall collider %s exists" % collider_name)
	_check(_text_of(screen, "QuestionCounter") == "Item 1 of 20",
		"initial question counter is Item 1 of 20")
	_check(_text_of(screen, "ScoreLabel") == "Score: 0 / 20", "initial score is 0 / 20")
	_check(_text_of(screen, "StarLabel") == "Stars: 0 / 20", "initial stars are 0 / 20")
	_check(not (screen.find_child("NextButton", true, false) as Button).visible,
		"NEXT starts hidden")
	_check(not (screen.find_child("StarReward", true, false) as Control).visible,
		"star reward starts hidden")
	await _release(viewport)


func _check_gameplay() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control

	var listen: Button = screen.find_child("ListenButton", true, false) as Button
	var replay: Button = screen.find_child("ReplayButton", true, false) as Button
	if listen != null:
		listen.pressed.emit()
		await get_tree().process_frame
		_check(str(screen.get("last_audio_request")) == "_____ this your purse?",
			"LISTEN requests the item 1 incomplete sentence")
	if replay != null:
		replay.pressed.emit()
		await get_tree().process_frame
		_check(str(screen.get("last_audio_request")) == "_____ this your purse?",
			"REPLAY requests the item 1 incomplete sentence")
		_check(int(screen.get("replay_press_count")) == 1, "REPLAY press is counted")

	var wrong: Button = _find_choice(screen, "Yes")
	if wrong != null:
		wrong.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("score")) == 0, "wrong answer does not increase score")
	_check(int(screen.get("item_index")) == 0, "wrong answer does not advance item")
	_check(not bool(screen.get("answered")), "wrong answer keeps the item open")
	_check(str(screen.get("last_feedback")).begins_with("Try again!"),
		"wrong answer shows supportive feedback")
	_check(not (screen.find_child("StarReward", true, false) as Control).visible,
		"wrong answer awards no star")
	_check(not (screen.find_child("NextButton", true, false) as Button).visible,
		"NEXT stays hidden after a wrong answer")
	_check(_text_of(screen, "ScoreLabel") == "Score: 0 / 20", "score label unchanged")
	_check(_text_of(screen, "SentenceText") == "_____ this your purse?",
		"wrong answer does not fill the sentence")
	_check(str(screen.get("missed")) == str(["is"]),
		"wrong answer records the missed word for review")

	var right: Button = _find_choice(screen, "Is")
	if right != null:
		right.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("score")) == 1, "correct answer increases score")
	_check(int(screen.get("stars_earned")) == 1, "correct answer awards one star")
	_check(bool(screen.get("answered")), "correct answer locks the item")
	_check(str(screen.get("last_feedback")).contains("Is this your purse?"),
		"correct answer shows the completed sentence in feedback")
	_check(_text_of(screen, "SentenceText") == "Is this your purse?",
		"sentence board shows the completed sentence")
	_check(str(screen.get("completed_sentence")) == "Is this your purse?",
		"completed sentence is recorded")
	_check(str(screen.get("last_audio_request")) == "Is this your purse?",
		"correct answer reads the completed sentence aloud")
	_check((screen.find_child("StarReward", true, false) as Control).visible,
		"star reward is shown")
	_check((screen.find_child("NextButton", true, false) as Button).visible,
		"NEXT is revealed")
	_check(_text_of(screen, "ScoreLabel") == "Score: 1 / 20", "score label updates")
	_check(_text_of(screen, "StarLabel") == "Stars: 1 / 20", "star label updates")

	if right != null and is_instance_valid(right):
		right.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("score")) == 1, "duplicate tap does not double-score")
	_check(int(screen.get("stars_earned")) == 1, "duplicate tap does not double-award")

	if replay != null and is_instance_valid(replay):
		replay.pressed.emit()
		await get_tree().process_frame
		_check(str(screen.get("last_audio_request")) == "Is this your purse?",
			"REPLAY after a correct answer repeats the completed sentence")
		_check(int(screen.get("score")) == 1, "REPLAY does not change the score")
		_check(int(screen.get("item_index")) == 0, "REPLAY does not change the item")

	var next: Button = screen.find_child("NextButton", true, false) as Button
	if next != null:
		next.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("item_index")) == 1, "NEXT advances to item 2")
	_check(_text_of(screen, "QuestionCounter") == "Item 2 of 20",
		"question counter updates to item 2")
	await _release(viewport)


func _check_completion_and_save() -> void:
	GameState.reset_progress()
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	for i: int in 20:
		var expected: String = str((EXPECTED[i] as Dictionary).get("answer", ""))
		var btn: Button = _find_choice(screen, expected)
		if btn != null:
			btn.pressed.emit()
			await get_tree().process_frame
		var n: Button = screen.find_child("NextButton", true, false) as Button
		if n != null:
			_check(n.visible, "NEXT is available after item %d" % (i + 1))
			if i == 19:
				_check(n.text == "FINISH", "the final item offers FINISH")
			n.pressed.emit()
			await get_tree().process_frame
	_check(bool(screen.get("completed")), "activity completes after 20 correct answers")
	_check(int(screen.get("score")) == 20, "final score is 20")
	_check(int(screen.get("stars_earned")) == 20, "final stars are 20")
	_check(screen.find_child("CompletionPanel", true, false) != null,
		"completion panel shown")
	_check(_text_of(screen, "CompletionTitle") == "STORE MESSAGES COMPLETE!",
		"completion heading is shown")
	_check(_text_of(screen, "CompletionScore").find("20 / 20") != -1,
		"completion score shows 20 / 20")
	_check(screen.find_child("ReplayActivityButton", true, false) != null,
		"REPLAY ACTIVITY exists")
	_check(screen.find_child("BackToWordTrailButton", true, false) != null,
		"BACK TO WORD TRAIL exists")
	_check(_text_of(screen, "CompletionMissed").begins_with("Words to review:"),
		"missed-word review is shown on completion")
	_check(GameState.word_trail_step_completed(SAVE_KEY, STEP),
		"step2 recorded as completed")
	var record: Dictionary = GameState.word_trail_step(SAVE_KEY, STEP)
	_check(int(record.get("correct", 0)) == 20, "step2 correct saved as 20")
	_check(int(record.get("total", 0)) == 20, "step2 total saved as 20")
	_check((record.get("missed", []) as Array).is_empty(),
		"step2 missed list saved (empty when every item was first-try correct)")

	var replay: Button = screen.find_child("ReplayActivityButton", true, false) as Button
	if replay != null:
		replay.pressed.emit()
		await get_tree().process_frame
	_check(not bool(screen.get("completed")), "replay resets completion state")
	_check(int(screen.get("item_index")) == 0, "replay resets to item 1")
	_check(int(screen.get("score")) == 0, "replay resets score")
	_check(int(screen.get("stars_earned")) == 0, "replay resets stars")

	var back: Button = screen.find_child("HomeButton", true, false) as Button
	if back != null:
		back.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("home_press_count")) >= 1, "BACK navigation is wired")
	await _release(viewport)


func _check_character_switch() -> void:
	GameState.set_profile("TEST_PLAYER_ONLY", "girl")
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	_check(str(GameState.character_id) == "girl", "the Girl profile is active")
	_check(screen.find_child("Avatar", true, false) != null,
		"the Girl avatar is built in the store display")
	await _release(viewport)
	GameState.set_profile("TEST_PLAYER_ONLY", "boy")
	built = await _build(Vector2(1280, 720))
	viewport = built[0] as SubViewport
	screen = built[1] as Control
	_check(str(GameState.character_id) == "boy", "the Boy profile is active")
	_check(screen.find_child("Avatar", true, false) != null,
		"the Boy avatar is built in the store display")
	await _release(viewport)


func _check_responsive(size: Vector2) -> void:
	var built: Array = await _build(size)
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var tag: String = "%dx%d" % [int(size.x), int(size.y)]
	var required: Array[String] = [
		"HeaderSign", "MainPanel", "ScenePanel", "StoreDisplay", "TargetWordPanel",
		"SentenceBoard", "SentenceText",
		"ListenButton", "ReplayButton", "ChoicesRow", "ProgressPanel",
	]
	# The instructional panels are secondary: they are allowed to drop out on a
	# very short landscape window, never the learning interaction itself.
	if size.y > 520.0 or size.y > size.x:
		required.append("InstructionsPanel")
	_check(screen.find_child("SampleItemPanel", true, false) == null,
		"%s: sample panel stays removed" % tag)
	for node_name: String in required:
		_check(screen.find_child(node_name, true, false) != null,
			"%s: %s exists" % [tag, node_name])
	for w: String in TARGETS:
		_check(screen.find_child("TargetWord_%s" % w, true, false) != null,
			"%s: target %s exists" % [tag, w])
	for button: Button in _choice_buttons(screen):
		_check(button.size.x >= 44.0 and button.size.y >= 44.0,
			"%s: choice '%s' is tappable" % [tag, button.text])
	var board: Control = screen.find_child("MainPanel", true, false) as Control
	if board != null:
		_check(board.get_global_rect().size.x <= size.x + 120.0,
			"%s: main panel fits the width" % tag)

	# No-scroll proof: the page's natural minimum height must fit the scroll
	# viewport and the vertical scrollbar must stay hidden.
	var metrics: Dictionary = screen.get("layout_metrics") as Dictionary
	var scroll_h: float = float(metrics.get("scroll_height", 0.0))
	var natural_h: float = float(metrics.get("scroll_natural_min_height", 0.0))
	var bar_visible: bool = bool(metrics.get("scrollbar_visible", true))
	var logical: Vector2 = metrics.get("viewport", Vector2.ZERO) as Vector2
	if scroll_h > 0.0:
		_check(natural_h <= scroll_h + 2.0,
			"%s: no vertical scroll needed (natural %.0f <= viewport %.0f, logical %dx%d)" % [
				tag, natural_h, scroll_h, int(logical.x), int(logical.y)])
		_check(not bar_visible, "%s: vertical scrollbar stays hidden" % tag)
	else:
		_check(false, "%s: layout metrics were captured" % tag)

	await _release(viewport)


func _choice_buttons(screen: Node) -> Array[Button]:
	var out: Array[Button] = []
	for child: Node in screen.find_children("*", "Button", true, false):
		var button: Button = child as Button
		if button != null and button.name.begins_with("Choice_"):
			out.append(button)
	return out

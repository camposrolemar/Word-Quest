extends Node
## Focused regression test for SARI-SARI STORE / Activity 3 - SIMULATE:
## Customer and Storekeeper Dialogue.
##
## Checks the client's exact five target words and 20-item two-role dialogue
## (speaker, sentence, blank position, choice order, answer), customer /
## storekeeper alternation, punctuation preservation, the listen / replay /
## retry / completed-line / star / next flow, missed-word review, completion
## recording through GameState.record_word_trail_step, the final challenge,
## replay, back navigation and the no-scroll budget at every required size.

const SCREEN: String = "res://scenes/ui/SariSariStoreDialogue.tscn"
const TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"
const SAVE_KEY: String = "sari_sari_store"
const STEP: String = "step3"
const CHALLENGE: String = "Complete the conversation and read it with a partner or along with the app."

const TARGETS: Array[String] = ["is", "this", "your", "yes", "it"]
const EXPECTED: Array = [
	{"speaker": "Customer", "sentence": "___ this your purse?", "choices": ["Is", "Yes", "It"], "answer": "Is", "punct": "?"},
	{"speaker": "Storekeeper", "sentence": "Yes, ___ is!", "choices": ["this", "it", "your"], "answer": "it", "punct": "!"},
	{"speaker": "Customer", "sentence": "Is ___ your bag?", "choices": ["this", "yes", "it"], "answer": "this", "punct": "?"},
	{"speaker": "Storekeeper", "sentence": "Yes, it ___.", "choices": ["your", "is", "this"], "answer": "is", "punct": "."},
	{"speaker": "Customer", "sentence": "Is this ___ notebook?", "choices": ["it", "your", "yes"], "answer": "your", "punct": "?"},
	{"speaker": "Storekeeper", "sentence": "___, it is!", "choices": ["Yes", "Your", "This"], "answer": "Yes", "punct": "!"},
	{"speaker": "Customer", "sentence": "___ this your coin?", "choices": ["Is", "It", "Your"], "answer": "Is", "punct": "?"},
	{"speaker": "Storekeeper", "sentence": "Yes, ___ is.", "choices": ["your", "it", "this"], "answer": "it", "punct": "."},
	{"speaker": "Customer", "sentence": "Is ___ your pencil?", "choices": ["this", "it", "yes"], "answer": "this", "punct": "?"},
	{"speaker": "Storekeeper", "sentence": "Yes, it ___.", "choices": ["this", "is", "your"], "answer": "is", "punct": "."},
	{"speaker": "Customer", "sentence": "Is this ___ snack?", "choices": ["your", "yes", "it"], "answer": "your", "punct": "?"},
	{"speaker": "Storekeeper", "sentence": "___, it is my snack!", "choices": ["This", "Yes", "Your"], "answer": "Yes", "punct": "!"},
	{"speaker": "Customer", "sentence": "___ this your bottle?", "choices": ["It", "Is", "Yes"], "answer": "Is", "punct": "?"},
	{"speaker": "Storekeeper", "sentence": "Yes, ___ is!", "choices": ["your", "this", "it"], "answer": "it", "punct": "!"},
	{"speaker": "Customer", "sentence": "Is ___ your book?", "choices": ["this", "yes", "it"], "answer": "this", "punct": "?"},
	{"speaker": "Storekeeper", "sentence": "Yes, it ___.", "choices": ["your", "this", "is"], "answer": "is", "punct": "."},
	{"speaker": "Customer", "sentence": "Is this ___ wallet?", "choices": ["it", "your", "yes"], "answer": "your", "punct": "?"},
	{"speaker": "Storekeeper", "sentence": "___, it is!", "choices": ["Yes", "Is", "Your"], "answer": "Yes", "punct": "!"},
	{"speaker": "Customer", "sentence": "___ this your bag?", "choices": ["Is", "It", "Your"], "answer": "Is", "punct": "?"},
	{"speaker": "Storekeeper", "sentence": "Yes, ___ is!", "choices": ["this", "your", "it"], "answer": "it", "punct": "!"},
]
const SIZES: Array[Vector2] = [
	Vector2(1280, 720), Vector2(1024, 600), Vector2(854, 480), Vector2(600, 800),
]

var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_sari_sari_store_dialogue")
	get_tree().current_scene = null
	SariSariStoreDialogue.suppress_navigation = true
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

	SariSariStoreDialogue.suppress_navigation = false
	if _save != null and not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - Store Dialogue delivers the two-role 20-item sequence with punctuation preserved.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d Store Dialogue error(s)." % _failures)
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


func _completed(sentence: String, answer: String) -> String:
	return sentence.replace("___", answer)


func _punctuation(text: String) -> String:
	var out: String = ""
	for i: int in text.length():
		var c: String = text.substr(i, 1)
		if "?!.,".contains(c):
			out += c
	return out


func _check_route() -> void:
	var overlay: Script = load("res://scripts/gameplay/activity_overlay.gd") as Script
	for key: String in ["HOSTED_SCREENS", "SELF_NAVIGATING_SCREENS"]:
		var listed: Array = overlay.get_script_constant_map().get(key, []) as Array
		_check(listed.has(SCREEN), "Store Dialogue is registered in %s" % key)
	if not GameState.unlocked_locations.has("sari_sari_store"):
		GameState.unlocked_locations.append("sari_sari_store")
	var trail: Control = (load(TRAIL_SCENE) as PackedScene).instantiate() as Control
	trail.set("entry_location", "sari_sari_store")
	add_child(trail)
	await get_tree().process_frame
	var card: Control = trail.find_child("StepCard_step3", true, false) as Control
	var wired: bool = false
	if card != null:
		for child: Node in card.get_children():
			if child is Button:
				for connection: Dictionary in (child as Button).pressed.get_connections():
					var cb: Callable = connection.get("callable", Callable()) as Callable
					if cb.is_valid() and cb.get_method() == "_open_step":
						wired = true
	_check(wired, "Store SIMULATE card routes through _open_step")
	var path: String = str(trail.get_script().get_script_constant_map().get(
		"SARI_SARI_STORE_DIALOGUE_SCENE", ""))
	_check(ResourceLoader.exists(path), "Store Dialogue destination exists")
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
	_check(loaded.size() == 20, "the activity loads exactly 20 dialogue items")
	for i: int in mini(20, loaded.size()):
		var row: Dictionary = loaded[i] as Dictionary
		var exp: Dictionary = EXPECTED[i] as Dictionary
		_check(str(row.get("speaker", "")) == str(exp.get("speaker", "")),
			"item %d speaker matches" % (i + 1))
		_check(str(row.get("sentence", "")) == str(exp.get("sentence", "")),
			"item %d sentence and blank position match" % (i + 1))
		_check(str(row.get("choices", [])) == str(exp.get("choices", [])),
			"item %d choice order matches" % (i + 1))
		_check(str(row.get("answer", "")) == str(exp.get("answer", "")),
			"item %d answer matches" % (i + 1))
		# Speaker alternation: odd items are the customer, even items the storekeeper.
		var customer: bool = str(row.get("speaker", "")).to_lower().begins_with("customer")
		_check(customer == (i % 2 == 0), "item %d alternates the speaker" % (i + 1))
		# Punctuation is preserved when the blank is filled.
		var done: String = _completed(str(row.get("sentence", "")), str(row.get("answer", "")))
		_check(_punctuation(done) == _punctuation(str(row.get("sentence", ""))),
			"item %d keeps its punctuation (%s)" % [i + 1, _punctuation(done)])
		_check(done.ends_with(str(exp.get("punct", ""))),
			"item %d ends with the supplied %s" % [i + 1, exp.get("punct", "")])
		if i < embedded.size():
			var src: Dictionary = embedded[i] as Dictionary
			_check(str(src.get("speaker", "")) == str(exp.get("speaker", "")),
				"embedded item %d matches the client speaker" % (i + 1))
			_check(str(src.get("sentence", "")) == str(exp.get("sentence", "")),
				"embedded item %d matches the client sentence" % (i + 1))
			_check(str(src.get("choices", [])) == str(exp.get("choices", [])),
				"embedded item %d matches the client choices" % (i + 1))
	_check(_text_of(screen, "DestinationLabel") == "DESTINATION: SARI-SARI STORE",
		"destination header is shown")
	_check(_text_of(screen, "StepLabel") == "STEP 3: SIMULATE", "step sign is shown")
	_check(_text_of(screen, "TitleLabel") == "CUSTOMER AND STOREKEEPER DIALOGUE",
		"title is shown")
	for w: String in TARGETS:
		_check(screen.find_child("TargetWord_%s" % w, true, false) != null,
			"target word %s is visible" % w)
	_check(screen.find_child("DialoguePanel", true, false) != null, "dialogue panel exists")
	_check(screen.find_child("ActiveBubble", true, false) != null, "active bubble exists")
	_check(_text_of(screen, "ActiveRoleLabel") == "CUSTOMER",
		"item 1 is the customer's line")
	_check(_text_of(screen, "ActiveSentence") == "___ this your purse?",
		"item 1 shows the incomplete question with the exact punctuation")
	_check(_text_of(screen, "PreviousSentence") == "...",
		"the first item has no previous line")
	_check(screen.find_child("ListenButton", true, false) != null, "LISTEN button exists")
	_check(screen.find_child("ReplayButton", true, false) != null, "REPLAY button exists")
	_check(screen.find_child("ChoicesRow", true, false) != null, "three answer cards exist")
	_check(screen.find_child("CustomerAvatar", true, false) != null,
		"the customer avatar is in the store display")
	_check(screen.find_child("StorekeeperAvatar", true, false) != null,
		"the storekeeper avatar is in the store display")
	_check(screen.find_child("InstructionsPanel", true, false) != null,
		"instructions panel exists")
	for removed: String in ["SampleItemPanel", "SampleTitle", "SampleSpeaker",
			"SampleDialogue", "SampleChoice_Is", "SampleChoice_Yes",
			"SampleChoice_It", "SampleFeedback", "MoreExamplesPanel",
			"ExamplesTitle", "ExampleRow1", "ExampleRow2", "ExampleRow3",
			"ExampleRow4"]:
		_check(screen.find_child(removed, true, false) == null,
			"%s was removed" % removed)
	var example_labels: int = 0
	for child: Node in screen.find_children("*", "Label", true, false):
		var text: String = (child as Label).text
		if text.begins_with("Storekeeper: ") or text.begins_with("Customer: "):
			example_labels += 1
	_check(example_labels == 0, "no example dialogue rows or chips remain")
	var learning: Control = screen.find_child("LearningPanels", true, false) as Control
	_check(learning != null and learning.get_child_count() == 1,
		"the lower row holds only the Instructions panel")
	if learning != null and learning.get_child_count() == 1:
		var instructions: Control = learning.get_child(0) as Control
		_check(instructions != null and instructions.name == "InstructionsPanel",
			"Instructions is the only lower-row panel")
		if instructions != null:
			var row_width: float = learning.size.x
			_check(instructions.size.x >= row_width * 0.95,
				"Instructions fills the available lower-row width")
			_check(instructions.get_global_rect().end.x
				<= learning.get_global_rect().end.x + 1.0,
				"no empty panel is left on the right")
	_check(_choice_buttons(screen).size() == 3, "exactly three answer choices exist")
	var main_board: Control = screen.find_child("DialoguePanel", true, false) as Control
	_check(main_board != null and main_board.is_visible_in_tree(),
		"the main dialogue stays visible")
	var main_choices: Control = screen.find_child("ChoicesRow", true, false) as Control
	_check(main_choices != null and main_choices.is_visible_in_tree(),
		"all three main answer choices stay visible")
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
		_check(str(screen.get("last_audio_request")) == "___ this your purse?",
			"LISTEN requests item 1 line")
	if replay != null:
		replay.pressed.emit()
		await get_tree().process_frame
		_check(str(screen.get("last_audio_request")) == "___ this your purse?",
			"REPLAY requests the same line")
		_check(int(screen.get("replay_press_count")) == 1, "REPLAY press is counted")

	var wrong: Button = _find_choice(screen, "Yes")
	if wrong != null:
		wrong.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("score")) == 0, "wrong answer does not increase score")
	_check(int(screen.get("item_index")) == 0, "wrong answer does not advance item")
	_check(not bool(screen.get("answered")), "wrong answer keeps the item open")
	_check(_text_of(screen, "ActiveSentence") == "___ this your purse?",
		"wrong answer does not fill the blank")
	_check(str(screen.get("last_feedback")).begins_with("Try again!"),
		"wrong answer shows supportive feedback")
	_check((screen.get("missed") as Array).has("is"),
		"wrong answer keeps the word for the review list")
	_check(not (screen.find_child("StarReward", true, false) as Control).visible,
		"wrong answer awards no star")
	_check(not (screen.find_child("NextButton", true, false) as Button).visible,
		"NEXT stays hidden after a wrong answer")

	var right: Button = _find_choice(screen, "Is")
	if right != null:
		right.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("score")) == 1, "correct answer increases score")
	_check(int(screen.get("stars_earned")) == 1, "correct answer awards one star")
	_check(bool(screen.get("answered")), "correct answer locks the item")
	_check(_text_of(screen, "ActiveSentence") == "Is this your purse?",
		"correct answer fills the blank with the exact word")
	_check(str(screen.get("last_audio_request")) == "Is this your purse?",
		"the completed dialogue is read aloud")
	_check((screen.find_child("StarReward", true, false) as Control).visible,
		"star reward is shown")
	_check((screen.find_child("NextButton", true, false) as Button).visible,
		"NEXT is revealed")
	_check(_text_of(screen, "ProgressLabel") == "Progress: 1 / 20",
		"footer progress updates with the first completed line")

	if right != null and is_instance_valid(right):
		right.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("score")) == 1, "duplicate tap does not double-score")
	_check(int(screen.get("stars_earned")) == 1, "duplicate tap does not double-award")

	var next: Button = screen.find_child("NextButton", true, false) as Button
	if next != null:
		next.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("item_index")) == 1, "NEXT advances to item 2")
	_check(_text_of(screen, "ActiveRoleLabel") == "STOREKEEPER",
		"item 2 is the storekeeper's line")
	_check(_text_of(screen, "PreviousSentence") == "Is this your purse?",
		"the customer question stays visible as context")
	_check(_text_of(screen, "ActiveSentence") == "Yes, ___ is!",
		"item 2 shows the incomplete answer")
	await _release(viewport)


func _check_completion_and_save() -> void:
	GameState.reset_progress()
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	for i: int in 20:
		var expected: String = str((EXPECTED[i] as Dictionary).get("answer", ""))
		if i == 0:
			# One retry on the first line proves the review list survives to the end.
			var wrong: Button = _find_choice(screen, "Yes")
			if wrong != null:
				wrong.pressed.emit()
				await get_tree().process_frame
		var btn: Button = _find_choice(screen, expected)
		if btn != null:
			btn.pressed.emit()
			await get_tree().process_frame
		var n: Button = screen.find_child("NextButton", true, false) as Button
		if n != null:
			_check(n.visible, "NEXT is available after line %d" % (i + 1))
			if i == 19:
				_check(n.text == "FINISH", "the final line offers FINISH")
			n.pressed.emit()
			await get_tree().process_frame
	_check(bool(screen.get("completed")), "activity completes after 20 correct lines")
	_check(int(screen.get("score")) == 20, "final score is 20")
	_check(int(screen.get("stars_earned")) == 20, "final stars are 20")
	_check(screen.find_child("CompletionPanel", true, false) != null,
		"completion panel shown")
	_check(_text_of(screen, "CompletionTitle") == "CONVERSATION COMPLETE!",
		"completion heading is shown")
	_check(_text_of(screen, "FinalChallenge") == CHALLENGE,
		"the client final challenge is shown exactly")
	_check(_text_of(screen, "CompletionScore").find("20 / 20") != -1,
		"completion score shows 20 / 20")
	_check(_text_of(screen, "CompletionMissed").contains("IS"),
		"completion review lists the word that needed a retry")
	_check(screen.find_child("ReplayActivityButton", true, false) != null,
		"REPLAY ACTIVITY exists")
	_check(screen.find_child("BackToMapButton", true, false) != null,
		"BACK TO MAP exists")
	_check(GameState.word_trail_step_completed(SAVE_KEY, STEP),
		"step3 recorded as completed")
	var record: Dictionary = GameState.word_trail_step(SAVE_KEY, STEP)
	_check(int(record.get("correct", 0)) == 20, "step3 correct saved as 20")
	_check(int(record.get("total", 0)) == 20, "step3 total saved as 20")
	_check((record.get("missed", []) as Array).has("is"),
		"step3 saved the missed word for review")

	var replay: Button = screen.find_child("ReplayActivityButton", true, false) as Button
	if replay != null:
		replay.pressed.emit()
		await get_tree().process_frame
	_check(not bool(screen.get("completed")), "replay resets completion state")
	_check(int(screen.get("item_index")) == 0, "replay resets to item 1")
	_check(int(screen.get("score")) == 0, "replay resets score")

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
	_check(screen.find_child("CustomerAvatar", true, false) != null,
		"the Girl customer is built in the store display")
	_check(screen.find_child("StorekeeperAvatar", true, false) != null,
		"the storekeeper partner is built")
	await _release(viewport)
	GameState.set_profile("TEST_PLAYER_ONLY", "boy")
	built = await _build(Vector2(1280, 720))
	viewport = built[0] as SubViewport
	screen = built[1] as Control
	_check(str(GameState.character_id) == "boy", "the Boy profile is active")
	_check(screen.find_child("CustomerAvatar", true, false) != null,
		"the Boy customer is built in the store display")
	await _release(viewport)


func _check_responsive(size: Vector2) -> void:
	var built: Array = await _build(size)
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var tag: String = "%dx%d" % [int(size.x), int(size.y)]
	var required: Array[String] = [
		"HeaderSign", "MainPanel", "ScenePanel", "StoreDisplay", "CustomerAvatar",
		"StorekeeperAvatar", "TargetWordPanel", "DialoguePanel", "ActiveBubble",
		"ActiveSentence", "ListenButton", "ReplayButton", "ChoicesRow", "ProgressPanel",
	]
	if size.y > 520.0 or size.y > size.x:
		required.append("InstructionsPanel")
	for node_name: String in required:
		_check(screen.find_child(node_name, true, false) != null,
			"%s: %s exists" % [tag, node_name])
	_check(screen.find_child("SampleItemPanel", true, false) == null,
		"%s: Sample Item stays removed" % tag)
	_check(screen.find_child("SampleFeedback", true, false) == null,
		"%s: sample feedback stays removed" % tag)
	_check(screen.find_child("MoreExamplesPanel", true, false) == null,
		"%s: More Examples stays removed" % tag)
	_check(screen.find_child("ExampleRow1", true, false) == null,
		"%s: example rows stay removed" % tag)
	_check(_choice_buttons(screen).size() == 3,
		"%s: exactly three answer choices exist" % tag)
	for button: Button in _choice_buttons(screen):
		_check(button.size.x >= 44.0 and button.size.y >= 44.0,
			"%s: choice '%s' is tappable" % [tag, button.text])
	var board: Control = screen.find_child("DialoguePanel", true, false) as Control
	_check(board != null and board.is_visible_in_tree(),
		"%s: the dialogue stays visible" % tag)
	if board != null:
		_check(board.get_global_rect().size.x <= size.x + 120.0,
			"%s: dialogue panel fits the width" % tag)
	var choices: Control = screen.find_child("ChoicesRow", true, false) as Control
	_check(choices != null and choices.is_visible_in_tree(),
		"%s: the answer choices stay visible" % tag)
	var learning: Control = screen.find_child("LearningPanels", true, false) as Control
	if learning != null and learning.is_visible_in_tree():
		_check(learning.get_child_count() == 1,
			"%s: only Instructions remains in the lower row" % tag)
		for child: Node in learning.get_children():
			var panel: Control = child as Control
			if panel != null and panel.visible:
				_check(panel.size.x >= learning.size.x * 0.95,
					"%s: %s fills the lower row" % [tag, panel.name])
				_check(panel.get_global_rect().end.x <= size.x + 1.0,
					"%s: %s fits the width" % [tag, panel.name])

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

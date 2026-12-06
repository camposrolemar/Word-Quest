extends Node
## Focused regression test for SARI-SARI STORE / Activity 1 - LEARN: Store Word Cards.
##
## Checks the client's exact five target words and 20-item sequence, the
## listen / replay / retry / star / next flow, completion recording through
## GameState.record_word_trail_step, replay, back navigation, and the no-scroll
## budget at every required viewport size.

const SCREEN: String = "res://scenes/ui/SariSariWordCards.tscn"
const TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"
const SAVE_KEY: String = "sari_sari_store"
const STEP: String = "step1"

const TARGETS: Array[String] = ["is", "this", "your", "yes", "it"]
const EXPECTED: Array = [
	{"spoken": "is", "choices": ["is", "it", "yes"], "answer": "is"},
	{"spoken": "this", "choices": ["your", "this", "yes"], "answer": "this"},
	{"spoken": "your", "choices": ["it", "is", "your"], "answer": "your"},
	{"spoken": "yes", "choices": ["yes", "this", "your"], "answer": "yes"},
	{"spoken": "it", "choices": ["this", "it", "is"], "answer": "it"},
	{"spoken": "this", "choices": ["it", "your", "this"], "answer": "this"},
	{"spoken": "is", "choices": ["yes", "is", "your"], "answer": "is"},
	{"spoken": "your", "choices": ["your", "this", "it"], "answer": "your"},
	{"spoken": "it", "choices": ["is", "yes", "it"], "answer": "it"},
	{"spoken": "yes", "choices": ["this", "yes", "is"], "answer": "yes"},
	{"spoken": "is", "choices": ["your", "it", "is"], "answer": "is"},
	{"spoken": "this", "choices": ["this", "yes", "it"], "answer": "this"},
	{"spoken": "it", "choices": ["your", "it", "this"], "answer": "it"},
	{"spoken": "your", "choices": ["yes", "your", "is"], "answer": "your"},
	{"spoken": "yes", "choices": ["is", "it", "yes"], "answer": "yes"},
	{"spoken": "this", "choices": ["your", "this", "is"], "answer": "this"},
	{"spoken": "your", "choices": ["it", "your", "yes"], "answer": "your"},
	{"spoken": "is", "choices": ["is", "this", "it"], "answer": "is"},
	{"spoken": "yes", "choices": ["your", "yes", "this"], "answer": "yes"},
	{"spoken": "it", "choices": ["it", "is", "your"], "answer": "it"},
]
const SIZES: Array[Vector2] = [
	Vector2(1280, 720), Vector2(1024, 600), Vector2(854, 480), Vector2(600, 800),
]

var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_sari_sari_word_cards")
	get_tree().current_scene = null
	SariSariWordCards.suppress_navigation = true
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

	SariSariWordCards.suppress_navigation = false
	if _save != null and not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - Store Word Cards delivers the five target words and 20 exact items without scrolling.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d Store Word Cards error(s)." % _failures)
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
		_check(listed.has(SCREEN), "Store Word Cards is registered in %s" % key)
	if not GameState.unlocked_locations.has("sari_sari_store"):
		GameState.unlocked_locations.append("sari_sari_store")
	var trail: Control = (load(TRAIL_SCENE) as PackedScene).instantiate() as Control
	trail.set("entry_location", "sari_sari_store")
	add_child(trail)
	await get_tree().process_frame
	var card: Control = trail.find_child("StepCard_step1", true, false) as Control
	var wired: bool = false
	if card != null:
		for child: Node in card.get_children():
			if child is Button:
				for connection: Dictionary in (child as Button).pressed.get_connections():
					var cb: Callable = connection.get("callable", Callable()) as Callable
					if cb.is_valid() and cb.get_method() == "_open_step":
						wired = true
	_check(wired, "Store LEARN card routes through _open_step")
	var path: String = str(trail.get_script().get_script_constant_map().get(
		"SARI_SARI_WORD_CARDS_SCENE", ""))
	_check(ResourceLoader.exists(path), "Store Word Cards destination exists")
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
		_check(str(row.get("spoken", "")) == str(exp.get("spoken", "")),
			"item %d spoken word matches" % (i + 1))
		_check(str(row.get("answer", "")) == str(exp.get("answer", "")),
			"item %d answer matches" % (i + 1))
		_check(str(row.get("choices", [])) == str(exp.get("choices", [])),
			"item %d choice order matches" % (i + 1))
		if i < embedded.size():
			var src: Dictionary = embedded[i] as Dictionary
			_check(str(src.get("spoken", "")) == str(exp.get("spoken", "")),
				"embedded item %d matches the client spoken word" % (i + 1))
			_check(str(src.get("choices", [])) == str(exp.get("choices", [])),
				"embedded item %d matches the client choices" % (i + 1))
	_check(_text_of(screen, "DestinationLabel") == "DESTINATION: SARI-SARI STORE",
		"destination header is shown")
	_check(_text_of(screen, "StepLabel") == "STEP 1: LEARN", "step sign is shown")
	_check(_text_of(screen, "TitleLabel") == "STORE WORD CARDS", "title is shown")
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
	_check(screen.find_child("SampleItemPanel", true, false) != null,
		"sample item panel exists")
	_check(screen.find_child("MoreExamplesPanel", true, false) != null,
		"more examples panel exists")
	_check(screen.find_child("StoreDisplay", true, false) != null,
		"3D store display exists")
	_check(screen.find_child("Avatar", true, false) != null,
		"the selected 3D avatar is in the store display")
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
		_check(str(screen.get("last_audio_request")) == "is", "LISTEN requests item 1 word")
	if replay != null:
		replay.pressed.emit()
		await get_tree().process_frame
		_check(str(screen.get("last_audio_request")) == "is", "REPLAY requests item 1 word")
		_check(int(screen.get("replay_press_count")) == 1, "REPLAY press is counted")

	var wrong: Button = _find_choice(screen, "it")
	if wrong != null:
		wrong.pressed.emit()
		await get_tree().process_frame
	_check(_text_of(screen, "ProgressLabel") == "Progress: 0 / 20",
		"footer progress stays 0 after a wrong answer")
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

	var right: Button = _find_choice(screen, "is")
	if right != null:
		right.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("score")) == 1, "correct answer increases score")
	_check(int(screen.get("stars_earned")) == 1, "correct answer awards one star")
	_check(bool(screen.get("answered")), "correct answer locks the item")
	_check(str(screen.get("last_feedback")).contains("is"),
		"correct answer names the word")
	_check((screen.find_child("StarReward", true, false) as Control).visible,
		"star reward is shown")
	_check((screen.find_child("NextButton", true, false) as Button).visible,
		"NEXT is revealed")
	_check(_text_of(screen, "ScoreLabel") == "Score: 1 / 20", "score label updates")
	_check(_text_of(screen, "StarLabel") == "Stars: 1 / 20", "star label updates")
	_check(_text_of(screen, "ProgressLabel") == "Progress: 1 / 20",
		"footer progress updates with the first completed item")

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
	_check(_text_of(screen, "QuestionCounter") == "Item 2 of 20",
		"question counter updates to item 2")
	_check(_text_of(screen, "ProgressLabel") == "Progress: 1 / 20",
		"footer progress keeps counting completed items, not the item index")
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
	_check(_text_of(screen, "CompletionTitle") == "STORE WORD CARDS COMPLETE!",
		"completion heading is shown")
	_check(_text_of(screen, "CompletionScore").find("20 / 20") != -1,
		"completion score shows 20 / 20")
	_check(screen.find_child("ReplayActivityButton", true, false) != null,
		"REPLAY ACTIVITY exists")
	_check(screen.find_child("BackToMapButton", true, false) != null,
		"BACK TO MAP exists")
	_check(GameState.word_trail_step_completed(SAVE_KEY, STEP),
		"step1 recorded as completed")
	var record: Dictionary = GameState.word_trail_step(SAVE_KEY, STEP)
	_check(int(record.get("correct", 0)) == 20, "step1 correct saved as 20")
	_check(int(record.get("total", 0)) == 20, "step1 total saved as 20")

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
		"ListenButton", "ReplayButton", "ChoicesRow", "ProgressPanel",
	]
	# The instructional panels are secondary: they are allowed to drop out on a
	# very short landscape window, never the learning interaction itself.
	if size.y > 520.0 or size.y > size.x:
		required.append("InstructionsPanel")
		required.append("SampleItemPanel")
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

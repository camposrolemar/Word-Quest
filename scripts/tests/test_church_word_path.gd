extends Node
## Focused regression test for Church / Activity 1 - LEARN: Church Word Path.

const SCREEN: String = "res://scenes/ui/ChurchWordPath.tscn"
const TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"
const EXPECTED: Array = [
	{"spoken":"they", "choices":["went","they","we"], "answer":"they"},
	{"spoken":"went", "choices":["to","went","the"], "answer":"went"},
	{"spoken":"to", "choices":["they","the","to"], "answer":"to"},
	{"spoken":"the", "choices":["we","went","the"], "answer":"the"},
	{"spoken":"we", "choices":["they","to","we"], "answer":"we"},
	{"spoken":"they", "choices":["the","they","went"], "answer":"they"},
	{"spoken":"to", "choices":["to","we","the"], "answer":"to"},
	{"spoken":"went", "choices":["they","went","we"], "answer":"went"},
	{"spoken":"we", "choices":["went","the","we"], "answer":"we"},
	{"spoken":"the", "choices":["to","the","they"], "answer":"the"},
]
const TARGETS: Array = ["they", "went", "to", "the", "we"]
const SIZES: Array = [
	Vector2(1280, 720), Vector2(1024, 600), Vector2(854, 480), Vector2(800, 600),
]

var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_church_word_path")
	get_tree().current_scene = null
	ChurchWordPath.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")
	await get_tree().process_frame

	await _check_route()
	await _check_content_and_layout()
	await _check_gameplay()
	await _check_completion_and_save()
	for size: Vector2 in SIZES:
		await _check_responsive(size)

	ChurchWordPath.suppress_navigation = false
	if not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - Church Word Path teaches 5 words across 10 stepping-stone questions.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d Church Word Path error(s)." % _failures)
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
	for _i: int in 5:
		await get_tree().process_frame
	return [viewport, screen]


func _release(viewport: SubViewport) -> void:
	viewport.queue_free()
	await get_tree().process_frame
	UIKit.forced_viewport_size = Vector2.ZERO


func _check_route() -> void:
	var overlay: Script = load("res://scripts/gameplay/activity_overlay.gd") as Script
	for key: String in ["HOSTED_SCREENS", "SELF_NAVIGATING_SCREENS"]:
		var listed: Array = overlay.get_script_constant_map().get(key, []) as Array
		_check(listed.has(SCREEN), "Church Word Path is registered in %s" % key)
	if not GameState.unlocked_locations.has("church"):
		GameState.unlocked_locations.append("church")
	var trail: Control = (load(TRAIL_SCENE) as PackedScene).instantiate() as Control
	trail.set("entry_location", "church")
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
	_check(wired, "Church LEARN card routes through _open_step")
	var path: String = str(trail.get_script().get_script_constant_map().get("CHURCH_WORD_PATH_SCENE", ""))
	_check(ResourceLoader.exists(path), "Church Word Path destination exists")
	trail.queue_free()
	await get_tree().process_frame


func _check_content_and_layout() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var table: Dictionary = screen.get_script().get_script_constant_map()
	_check(str(table.get("TARGETS", [])) == str(TARGETS), "five target words are exact and ordered")
	var items: Array = table.get("ITEMS", []) as Array
	_check(items.size() == 10, "exactly 10 questions exist")
	for i: int in mini(10, items.size()):
		var row: Dictionary = items[i] as Dictionary
		var exp: Dictionary = EXPECTED[i] as Dictionary
		_check(str(row.get("spoken", "")) == str(exp.get("spoken", "")),
			"item %d spoken word matches" % (i + 1))
		_check(str(row.get("answer", "")) == str(exp.get("answer", "")),
			"item %d answer matches" % (i + 1))
		_check(str(row.get("choices", [])) == str(exp.get("choices", [])),
			"item %d choice order matches" % (i + 1))
	_check(screen.find_child("ActivityTitle", true, false) != null, "title is shown")
	_check(_text_of(screen, "ActivityTitle").find("Church Word Path") != -1, "title text is Church Word Path")
	_check(screen.find_child("DestinationLabel", true, false) != null, "destination is shown")
	_check(screen.find_child("TargetWordPanel", true, false) != null, "target word panel is shown")
	for w: String in TARGETS:
		_check(screen.find_child("TargetWord_%s" % w, true, false) != null,
			"target word %s is visible" % w)
	_check(screen.find_child("ListenButton", true, false) != null, "LISTEN button exists")
	_check(screen.find_child("ReplayButton", true, false) != null, "REPLAY button exists")
	_check(screen.find_child("CharacterMarker", true, false) != null, "character marker exists")
	_check(screen.find_child("ChurchGoal", true, false) != null, "church goal exists")
	_check(_text_of(screen, "QuestionCounter") == "1 / 10", "initial question counter is 1 / 10")
	_check(_text_of(screen, "ScoreLabel") == "Score: 0 / 10", "initial score is 0 / 10")
	await _release(viewport)

func _check_gameplay() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control

	# Listen / Replay
	var listen: Button = screen.find_child("ListenButton", true, false) as Button
	var replay: Button = screen.find_child("ReplayButton", true, false) as Button
	if listen != null:
		listen.pressed.emit()
		await get_tree().process_frame
		_check(str(screen.get("last_audio_request")) == "they", "LISTEN requests current word")
	if replay != null:
		replay.pressed.emit()
		await get_tree().process_frame
		_check(str(screen.get("last_audio_request")) == "they", "REPLAY requests current word")

	# Question 1 wrong then correct
	var wrong1: Button = _find_choice(screen, "went")
	if wrong1 != null:
		wrong1.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("score")) == 0, "wrong answer does not increase score")
	_check(int(screen.get("path_position")) == 0, "wrong answer does not advance character")
	_check(int(screen.get("item_index")) == 0, "wrong answer does not advance question")
	_check(str(screen.get("last_feedback")) == "Try again! Listen carefully.",
		"wrong answer shows supportive feedback")
	_check(_text_of(screen, "ScoreLabel") == "Score: 0 / 10", "score label unchanged after wrong")

	var right1: Button = _find_choice(screen, "they")
	if right1 != null:
		right1.pressed.emit()
		await get_tree().process_frame
	await _wait_move(screen)
	_check(int(screen.get("score")) == 1, "correct answer increases score")
	_check(int(screen.get("path_position")) == 1, "correct answer advances one step")
	_check(str(screen.get("last_feedback")) == "Correct! Move forward one step!",
		"correct answer shows positive feedback")
	_check(_text_of(screen, "ScoreLabel") == "Score: 1 / 10", "score label updates")

	# Duplicate tap on correct should not double-score
	if right1 != null and is_instance_valid(right1):
		right1.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("score")) == 1, "duplicate tap does not double-score")
	_check(int(screen.get("path_position")) == 1, "duplicate tap does not double-advance")

	# Advance to question 2
	var next: Button = screen.find_child("NextButton", true, false) as Button
	_check(next != null and next.visible, "NEXT visible after correct")
	if next != null:
		next.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("item_index")) == 1, "NEXT advances to question 2")
	_check(_text_of(screen, "QuestionCounter") == "2 / 10", "question counter updates to 2 / 10 (got %s, idx=%d)" % [_text_of(screen, "QuestionCounter"), int(screen.get("item_index"))])

	# Answer remaining questions correctly
	for i: int in range(1, 10):
		var expected: String = str((EXPECTED[i] as Dictionary).get("answer", ""))
		_check(int(screen.get("item_index")) == i, "at question %d" % (i + 1))
		var btn: Button = _find_choice(screen, expected)
		if btn != null:
			btn.pressed.emit()
			await get_tree().process_frame
		await _wait_move(screen)
		_check(int(screen.get("path_position")) == i + 1, "path position is %d after question %d" % [i + 1, i + 1])
		if i < 9:
			var n: Button = screen.find_child("NextButton", true, false) as Button
			if n != null:
				n.pressed.emit()
				await get_tree().process_frame

	_check(bool(screen.get("completed")), "activity completes after 10 correct answers")
	_check(int(screen.get("score")) == 10, "final score is 10")
	_check(int(screen.get("path_position")) == 10, "character reaches final position")
	await _release(viewport)


func _check_completion_and_save() -> void:
	GameState.reset_progress()
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	# Play through all 10 correctly
	for i: int in 10:
		var expected: String = str((EXPECTED[i] as Dictionary).get("answer", ""))
		var btn: Button = _find_choice(screen, expected)
		if btn != null:
			btn.pressed.emit()
			await get_tree().process_frame
		await _wait_move(screen)
		if i < 9:
			var n: Button = screen.find_child("NextButton", true, false) as Button
			if n != null:
				n.pressed.emit()
				await get_tree().process_frame
	_check(bool(screen.get("completed")), "completion reached")
	_check(screen.find_child("CompletionPanel", true, false) != null, "completion panel shown")
	_check(_text_of(screen, "CompletionTitle") == "YOU REACHED THE CHURCH!", "completion heading matches")
	_check(_text_of(screen, "CompletionScore").find("10 / 10") != -1, "completion score shows 10 / 10")
	_check(_text_of(screen, "CompletionCompleted").find("10 / 10") != -1, "completion questions completed shown")
	_check(screen.find_child("ReplayActivityButton", true, false) != null, "REPLAY ACTIVITY exists")
	_check(screen.find_child("BackToChurchButton", true, false) != null, "BACK TO CHURCH exists")

	# Save/progression integration
	_check(GameState.word_trail_step_completed("church", "step1"), "step1 recorded as completed")
	var record: Dictionary = GameState.word_trail_step("church", "step1")
	_check(int(record.get("correct", 0)) == 10, "step1 correct saved as 10")
	_check(int(record.get("total", 0)) == 10, "step1 total saved as 10")
	_check(int(record.get("attempts", 0)) >= 1, "step1 attempts recorded")

	# Replay
	var replay: Button = screen.find_child("ReplayActivityButton", true, false) as Button
	if replay != null:
		replay.pressed.emit()
		await get_tree().process_frame
	_check(not bool(screen.get("completed")), "replay resets completion state")
	_check(int(screen.get("item_index")) == 0, "replay resets to question 1")
	_check(int(screen.get("score")) == 0, "replay resets score")
	_check(int(screen.get("path_position")) == 0, "replay resets character position")

	# Back button
	var back: Button = screen.find_child("BackToChurchButton", true, false) as Button
	# on completion screen after replay we need to finish again or find back on screen
	# Back button exists in header too
	var back_header: Button = screen.find_child("BackButton", true, false) as Button
	if back_header != null:
		back_header.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("home_press_count")) >= 1, "BACK navigation is wired")
	await _release(viewport)


func _check_responsive(size: Vector2) -> void:
	var built: Array = await _build(size)
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var tag: String = "%dx%d" % [int(size.x), int(size.y)]
	var required: Array[String] = [
		"TitleSign", "TargetWordPanel", "PathPanel", "QuestionPanel",
		"ListenButton", "ReplayButton", "ChoiceRow", "CharacterMarker", "ChurchGoal",
	]
	for name: String in required:
		var node: Control = screen.find_child(name, true, false) as Control
		_check(node != null, "%s: %s exists" % [tag, name])
		if node != null and size.x > size.y:
			_check(_inside(node.get_global_rect(), Rect2(Vector2.ZERO, size)),
				"%s: %s inside viewport" % [tag, name])
	for btn_name: String in ["ListenButton", "ReplayButton", "BackButton"]:
		var btn: Button = screen.find_child(btn_name, true, false) as Button
		if btn != null:
			_check(btn.size.x >= 44.0 and btn.size.y >= 44.0, "%s: %s tappable" % [tag, btn_name])
	for btn: Button in _choices(screen):
		_check(btn.size.x >= 44.0 and btn.size.y >= 44.0,
			"%s: choice %s tappable" % [tag, btn.text])
	await _release(viewport)


func _wait_move(screen: Control) -> void:
	for _i: int in 80:
		await get_tree().process_frame
		if not bool(screen.get("character_moving")) and not bool(screen.get("_pending_advance")):
			# give one more frame for after-movement logic
			await get_tree().process_frame
			await get_tree().process_frame
			break


func _choices(screen: Control) -> Array[Button]:
	var out: Array[Button] = []
	for child: Node in screen.find_children("*", "Button", true, false):
		var b: Button = child as Button
		if b != null and b.name.begins_with("Choice_"):
			out.append(b)
	return out


func _find_choice(screen: Control, word: String) -> Button:
	for b: Button in _choices(screen):
		if _same(b.text, word):
			return b
	return null


func _text_of(screen: Control, node_name: String) -> String:
	var label: Label = screen.find_child(node_name, true, false) as Label
	return label.text if label != null else "<missing>"


func _inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x - 2.0 \
		and inner.position.y >= outer.position.y - 2.0 \
		and inner.end.x <= outer.end.x + 2.0 \
		and inner.end.y <= outer.end.y + 2.0


func _same(a: String, b: String) -> bool:
	return a.strip_edges().to_lower() == b.strip_edges().to_lower()


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
		return
	_failures += 1
	print("   FAIL %s" % message)

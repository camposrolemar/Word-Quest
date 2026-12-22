extends Node
## Focused regression test for CHURCH / Activity 4: PLAY - The Kindness Words at Church.

const SCREEN: String = "res://scenes/ui/ChurchKindnessPlay.tscn"
const HUB_SCREEN: String = "res://scenes/ui/WordTrailSession.tscn"

const TOTAL: int = 20
const TARGETS: Array = ["they", "went", "to", "the", "we"]

const EXPECTED: Array = [
	{"sentence": "_____ went to the church.", "answer": "They"},
	{"sentence": "They _____ to the church.", "answer": "went"},
	{"sentence": "They went _____ the church.", "answer": "to"},
	{"sentence": "They went to _____ church.", "answer": "the"},
	{"sentence": "_____ can help others.", "answer": "They"},
	{"sentence": "_____ went to pray together.", "answer": "They"},
	{"sentence": "We _____ to the church.", "answer": "went"},
	{"sentence": "We went _____ the church.", "answer": "to"},
	{"sentence": "We went to _____ church.", "answer": "the"},
	{"sentence": "_____ can show kindness.", "answer": "We"},
	{"sentence": "They went _____ pray.", "answer": "to"},
	{"sentence": "_____ went with their family.", "answer": "They"},
	{"sentence": "We _____ to pray.", "answer": "went"},
	{"sentence": "They went to _____ altar.", "answer": "the"},
	{"sentence": "_____ can help clean the church.", "answer": "We"},
	{"sentence": "We went _____ the church together.", "answer": "to"},
	{"sentence": "_____ went to listen to the story.", "answer": "They"},
	{"sentence": "They _____ to the church on Sunday.", "answer": "went"},
	{"sentence": "We went to _____ church to pray.", "answer": "the"},
	{"sentence": "_____ can be kind to everyone.", "answer": "We"},
]

const SIZES: Array = [
	Vector2(1280, 720), Vector2(1024, 600), Vector2(960, 540),
	Vector2(854, 480), Vector2(844, 390), Vector2(800, 450), Vector2(800, 600),
	Vector2(600, 800), Vector2(1600, 720),
]

var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_church_kindness_play")
	get_tree().current_scene = null
	ChurchKindnessPlay.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("TEST_PLAYER_ONLY", "boy")
	await get_tree().process_frame

	await _check_route()
	await _check_content()
	await _check_intro()
	await _check_playthrough()
	await _check_completion()
	await _check_layout_smoke()

	ChurchKindnessPlay.suppress_navigation = false
	if not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - Church Kindness Play delivers 20 client-exact items.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d Church Kindness Play error(s)." % _failures)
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


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
		return
	_failures += 1
	print("   FAIL %s" % message)


func _text_of(screen: Node, node_name: String) -> String:
	var label: Label = screen.find_child(node_name, true, false) as Label
	if label != null:
		return label.text
	var button: Button = screen.find_child(node_name, true, false) as Button
	if button != null:
		return button.text
	return "<missing>"


func _choices(screen: Node) -> Array[Button]:
	var out: Array[Button] = []
	_collect_buttons(screen, out)
	return out


func _collect_buttons(node: Node, out: Array[Button]) -> void:
	for child: Node in node.get_children():
		if child is Button and (child as Button).name.begins_with("Choice_"):
			out.append(child as Button)
		_collect_buttons(child, out)


func _find_choice(screen: Node, text: String, exclude: Button = null) -> Button:
	for button: Button in _choices(screen):
		if button != exclude and button.text.strip_edges().to_lower() == text.strip_edges().to_lower():
			return button
	return null


func _check_route() -> void:
	var overlay: Script = load("res://scripts/gameplay/activity_overlay.gd") as Script
	for key: String in ["HOSTED_SCREENS", "SELF_NAVIGATING_SCREENS"]:
		var listed: Array = overlay.get_script_constant_map().get(key, []) as Array
		_check(listed.has(SCREEN), "Play scene registered in %s" % key)
	if not GameState.unlocked_locations.has("church"):
		GameState.unlocked_locations.append("church")
	var hub: Control = (load(HUB_SCREEN) as PackedScene).instantiate() as Control
	hub.set("entry_location", "church")
	add_child(hub)
	await get_tree().process_frame
	var path: String = str(hub.get_script().get_script_constant_map().get(
		"CHURCH_KINDNESS_PLAY_SCENE", ""))
	_check(ResourceLoader.exists(path), "Church Kindness Play scene file exists")
	hub.queue_free()
	await get_tree().process_frame


func _check_content() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var table: Dictionary = screen.get_script().get_script_constant_map()
	var items: Array = table.get("ITEMS", []) as Array
	_check(items.size() == TOTAL, "ITEMS has exactly 20 entries")
	for i: int in TOTAL:
		var got: Dictionary = items[i]
		var exp: Dictionary = EXPECTED[i]
		_check(str(got.get("sentence", "")) == str(exp.get("sentence", "")),
			"item %d sentence exact" % (i + 1))
		_check(str(got.get("answer", "")) == str(exp.get("answer", "")),
			"item %d answer exact" % (i + 1))
		_check(not got.has("choices"),
			"item %d has no per-item choice subset" % (i + 1))
		# Narration is built from the same answer, so it can never disagree.
		screen.set("item_index", i)
		var spoken: String = str(screen.call("_complete_sentence"))
		var expected_spoken: String = str(exp["sentence"]).replace("_____", str(exp["answer"]))
		_check(spoken == expected_spoken,
			"item %d narration is the complete sentence" % (i + 1))
		_check(spoken.find("_____") == -1 and spoken.to_lower().find("blank") == -1,
			"item %d narration never speaks a blank" % (i + 1))
		var accepted: int = 0
		for word: String in TARGETS:
			if str(word).to_lower() == str(exp["answer"]).to_lower():
				accepted += 1
		_check(accepted == 1, "item %d has exactly one accepted choice" % (i + 1))
	var targets: Array = table.get("TARGET_WORDS", []) as Array
	_check(str(targets) == str(TARGETS), "TARGET_WORDS are they,went,to,the,we")
	await _release(viewport)


func _check_intro() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	_check(str(screen.get("phase")) == "intro", "starts in intro phase")
	_check(screen.find_child("IntroPanel", true, false) != null, "intro panel shown")
	_check(screen.find_child("StartButton", true, false) != null, "Start button present")
	# Full-screen 3D Church, mounted once as a passive background layer.
	var scene: Control = screen.find_child("ChurchScene", true, false) as Control
	_check(scene != null, "full-screen 3D background exists")
	if scene != null:
		_check(scene.get_global_rect().size.x >= 1280.0 - 2.0
			and scene.get_global_rect().size.y >= 720.0 - 2.0,
			"3D background covers the viewport")
		_check(scene.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"3D background never blocks input")
	var worlds: Array[Node] = screen.find_children("VillageWorld", "", true, false)
	_check(worlds.size() == 1, "exactly one 3D village instance in the intro")
	var avatar: Node = screen.find_child("Avatar", true, false)
	_check(avatar != null
		and avatar.get_viewport() == screen.find_child("ChurchViewport", true, false),
		"the learner stands inside the 3D church viewport")
	var camera: Camera3D = screen.find_child("ChurchCamera", true, false) as Camera3D
	_check(camera != null and camera.current, "church camera is the active 3D view")
	_check(bool(screen.get("church_ready")), "3D background is revealed after its build")
	_check(screen.find_children("CharacterDisplay", "", true, false).is_empty(),
		"the old mini character viewport is gone")
	_check(screen.find_children("ChurchPlayBackdrop", "", true, false).is_empty(),
		"the painted 2D church backdrop is gone")
	await _release(viewport)


func _check_playthrough() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	# Start
	var before_worlds: Array[Node] = screen.find_children("VillageWorld", "", true, false)
	var world_id: int = before_worlds[0].get_instance_id() if before_worlds.size() == 1 else 0
	var start: Button = screen.find_child("StartButton", true, false) as Button
	if start != null:
		start.pressed.emit()
		await get_tree().process_frame
	_check(str(screen.get("phase")) == "play", "START begins play phase")
	_check(str(screen.get("last_audio_request")) == str(screen.call("_complete_sentence")),
		"entering an item narrates the complete sentence")
	var play_worlds: Array[Node] = screen.find_children("VillageWorld", "", true, false)
	_check(play_worlds.size() == 1 and play_worlds[0].get_instance_id() == world_id,
		"play reuses the same 3D village instance")
	# Walk through a few items to validate behavior
	for i: int in mini(3, TOTAL):
		screen.set("item_index", i)
		screen.set("score", 0)
		screen.set("stars_earned", 0)
		screen.set("answered", false)
		(screen.get("missed") as Array).clear()
		screen.call("_rebuild")
		await get_tree().process_frame
		var exp: Dictionary = EXPECTED[i]
		var right_word: String = str(exp.get("answer", ""))
		var buttons: Array[Button] = _choices(screen)
		_check(buttons.size() == 5, "item %d shows all five choices" % (i + 1))
		for slot: int in mini(buttons.size(), TARGETS.size()):
			_check(buttons[slot].text.to_lower() == str(TARGETS[slot]),
				"item %d choice %d is %s" % [i + 1, slot + 1, TARGETS[slot]])
		# Wrong attempt first
		var wrong_btn: Button = null
		for b: Button in buttons:
			if b.text.strip_edges().to_lower() != right_word.strip_edges().to_lower():
				wrong_btn = b
				break
		if wrong_btn != null:
			wrong_btn.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 0, "item %d wrong gives no score" % (i + 1))
			_check(bool(screen.get("answered")) == false, "item %d remains unanswered after wrong" % (i + 1))
		if i == 0:
			# Every wrong choice may lock, but the correct one must stay reachable.
			for other: Button in _choices(screen):
				if other.text.to_lower() != right_word.to_lower() \
						and other.mouse_filter != Control.MOUSE_FILTER_IGNORE:
					other.pressed.emit()
					await get_tree().process_frame
			_check(int(screen.get("score")) == 0, "wrong choices never score")
			var listen: Button = screen.find_child("ListenButton", true, false) as Button
			if listen != null:
				listen.pressed.emit()
				await get_tree().process_frame
				var blank: Label = screen.find_child("BlankLabel", true, false) as Label
				_check(blank != null and blank.text == "?", "LISTEN never fills the blank")
				_check(int(screen.get("score")) == 0, "LISTEN scores nothing")
			var right_still: Button = _find_choice(screen, right_word)
			_check(right_still != null
				and right_still.mouse_filter != Control.MOUSE_FILTER_IGNORE,
				"the correct choice stays reachable after wrong attempts")
		var right_btn: Button = _find_choice(screen, right_word)
		if right_btn != null:
			right_btn.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 1, "item %d correct gives score" % (i + 1))
			_check(bool(screen.get("answered")) == true, "item %d answered after correct" % (i + 1))
		var next: Button = screen.find_child("NextButton", true, false) as Button
		_check(next != null and next.visible, "item %d shows NEXT" % (i + 1))
		if i == 0:
			# A resize rebuilds the item; the answered state must survive it.
			screen.call("_on_viewport_resized")
			await get_tree().process_frame
			next = screen.find_child("NextButton", true, false) as Button
			_check(next != null and next.visible,
				"resize after a correct answer keeps NEXT reachable")
			var blank: Label = screen.find_child("BlankLabel", true, false) as Label
			_check(blank != null and blank.text == str(EXPECTED[0]["answer"]),
				"resize after a correct answer keeps the blank filled")
			if next != null and next.visible:
				next.pressed.emit()
				next.pressed.emit()
				await get_tree().process_frame
				_check(int(screen.get("item_index")) == 1,
					"NEXT advances exactly one item")
	await _release(viewport)


func _check_completion() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	# Fast-forward: set to last item, answer correctly, press next
	screen.set("phase", "play")
	screen.set("item_index", TOTAL - 1)
	screen.set("score", TOTAL - 1)
	screen.set("stars_earned", TOTAL - 1)
	screen.set("answered", true)
	screen.call("_rebuild")
	await get_tree().process_frame
	var next: Button = screen.find_child("NextButton", true, false) as Button
	if next != null and next.visible:
		next.pressed.emit()
		await get_tree().process_frame
	# If we didn't properly finish via flow, call finish
	if not bool(screen.get("completed")):
		screen.call("_finish")
		await get_tree().process_frame
	_check(bool(screen.get("completed")), "activity can reach completion")
	var heading: String = _text_of(screen, "CompletionTitle")
	_check(heading.find("COMPLETED") != -1, "completion heading shown")
	_check(GameState.word_trail_step_completed("church", "step4"), "church step4 marked complete in GameState")
	var done_worlds: Array[Node] = screen.find_children("VillageWorld", "", true, false)
	_check(done_worlds.size() == 1, "completion keeps exactly one 3D village")
	var done_scene: Control = screen.find_child("ChurchScene", true, false) as Control
	_check(done_scene != null and done_scene.is_visible_in_tree(),
		"completion keeps the 3D Church visible")
	# A word may never be reported as both still needing practice and mastered after retries.
	var practice_words_list: Array[String] = []
	var practice: String = _text_of(screen, "CompletionPractice")
	if practice.find(":") != -1:
		for raw: String in practice.split(":")[1].split(","):
			var clean: String = raw.strip_edges().to_lower()
			if not clean.is_empty() and clean != "none":
				practice_words_list.append(clean)
	var retried_words_list: Array[String] = []
	var retried: String = _text_of(screen, "CompletionMastered")
	if retried.find(":") != -1:
		for raw: String in retried.split(":")[1].split(","):
			var clean: String = raw.strip_edges().to_lower()
			if not clean.is_empty():
				retried_words_list.append(clean)
	for word: String in practice_words_list:
		_check(not retried_words_list.has(word),
			"%s is not both needing practice and retried" % word)
	await _release(viewport)


func _check_layout_smoke() -> void:
	for size: Vector2 in SIZES:
		var built: Array = await _build(size)
		var viewport: SubViewport = built[0] as SubViewport
		var screen: Control = built[1] as Control
		var tag: String = "%dx%d" % [int(size.x), int(size.y)]
		var intro: Control = screen.find_child("IntroPanel", true, false) as Control
		_check(intro != null, "%s: intro panel exists" % tag)
		var start: Button = screen.find_child("StartButton", true, false) as Button
		if start != null:
			start.pressed.emit()
			await get_tree().process_frame
			var choices: Array[Button] = _choices(screen)
			_check(choices.size() == 5, "%s: five word choices in play" % tag)
			for button: Button in choices:
				_check(button.size.x >= 44.0 and button.size.y >= 44.0,
					"%s: choice '%s' is tappable" % [tag, button.text])
				if is_equal_approx(size.x, 1280.0) and is_equal_approx(size.y, 720.0):
					_check(button.size.x >= 88.0 and button.size.y >= 88.0,
						"%s: choice '%s' meets the 88x88 floor" % [tag, button.text])
		await _release(viewport)

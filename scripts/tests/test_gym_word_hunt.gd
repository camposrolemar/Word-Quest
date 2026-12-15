extends Node
## Headless regression checks for GYM / Activity 2 - EXPLORE: Gym Word Hunt.
##
## Verifies the exact supplied 20-item dataset (spoken word, choice order and
## answer), the production 3D Gymnasium presentation (real GymnasiumInterior in
## a SubViewport with the learner's Player3D guide), one-star-per-correct-item
## scoring with retry on a wrong tap, no duplicate scoring, all-20 completion,
## and that step2 records through GameState without awarding location stars or
## touching Gym LEARN's step1 record.

const SCREEN_SCENE: String = "res://scenes/ui/GymWordHunt.tscn"
const HUB_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"
const TOTAL: int = 20

## The exact supplied assessment: target word, choices in presentation order,
## and the correct answer.
const EXPECTED: Array = [
	{"word": "her", "choices": ["she", "her", "you"]},
	{"word": "she", "choices": ["said", "she", "thank"]},
	{"word": "said", "choices": ["you", "her", "said"]},
	{"word": "thank", "choices": ["thank", "she", "her"]},
	{"word": "you", "choices": ["said", "you", "thank"]},
	{"word": "she", "choices": ["her", "you", "she"]},
	{"word": "her", "choices": ["thank", "her", "said"]},
	{"word": "you", "choices": ["you", "she", "her"]},
	{"word": "said", "choices": ["she", "thank", "said"]},
	{"word": "thank", "choices": ["her", "thank", "you"]},
	{"word": "her", "choices": ["said", "she", "her"]},
	{"word": "she", "choices": ["she", "thank", "you"]},
	{"word": "you", "choices": ["her", "said", "you"]},
	{"word": "thank", "choices": ["you", "she", "thank"]},
	{"word": "said", "choices": ["said", "her", "thank"]},
	{"word": "she", "choices": ["you", "she", "said"]},
	{"word": "her", "choices": ["her", "thank", "she"]},
	{"word": "you", "choices": ["said", "you", "her"]},
	{"word": "thank", "choices": ["thank", "said", "she"]},
	{"word": "said", "choices": ["her", "said", "you"]},
]

var _errors: Array[String] = []
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_gym_word_hunt")
	GymWordHunt.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("TEST_PLAYER_ONLY", "girl")
	await get_tree().process_frame

	_test_route_wiring()
	await _test_content()
	await _test_3d_presentation()
	await _test_answer_flow()
	await _test_completion_and_save()
	await _test_replay_reset()
	await _test_responsive()

	GymWordHunt.suppress_navigation = false
	if not _save.finish():
		_errors.append("the isolated save directory was not handed back cleanly")
	if _errors.is_empty():
		print("RESULT: PASS - Gym Word Hunt runs the exact 20 items with retry, stars and the real 3D gym.")
		get_tree().quit(0)
	else:
		for err: String in _errors:
			print("   FAIL %s" % err)
		print("RESULT: FAIL - %d Gym Word Hunt error(s)." % _errors.size())
		get_tree().quit(1)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_errors.append(msg)


func _text_of(screen: Node, node_name: String) -> String:
	var n: Node = screen.find_child(node_name, true, false)
	if n is Label:
		return (n as Label).text
	if n is Button:
		return (n as Button).text
	return ""


func _find_placard(screen: Node, word: String) -> Node3D:
	return screen.find_child("Placard_%s" % word.strip_edges().to_lower(), true, false) as Node3D


func _placard_word_of(placard: Node3D) -> String:
	var label: Label3D = placard.find_child("WordLabel", true, false) as Label3D
	return "" if label == null else label.text


## The words actually rendered on the 3D placards, left to right on screen.
func _placard_words(screen: Node) -> Array[String]:
	var out: Array[String] = []
	var viewport: SubViewport = screen.find_child("GymBackdropViewport", true, false) as SubViewport
	var camera: Camera3D = screen.find_child("GymCamera", true, false) as Camera3D
	if viewport == null or camera == null:
		return out
	var found: Array = []
	for node: Node in viewport.find_children("Placard_*", "Node3D", true, false):
		var placard: Node3D = node as Node3D
		if placard == null:
			continue
		var word: String = _placard_word_of(placard)
		if word.is_empty():
			continue
		found.append({"x": camera.unproject_position(placard.global_position).x, "word": word})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("x", 0.0)) < float(b.get("x", 0.0)))
	for entry: Dictionary in found:
		out.append(str(entry.get("word", "")))
	return out


## The canvas point where a placard's board actually renders.
func _placard_canvas_point(screen: Node, word: String) -> Vector2:
	var placard: Node3D = _find_placard(screen, word)
	if placard == null:
		return Vector2(-1.0, -1.0)
	var board: Node3D = placard.find_child("Board", true, false) as Node3D
	var point3: Vector3 = board.global_position if board != null else placard.global_position
	var viewport: SubViewport = screen.find_child("GymBackdropViewport", true, false) as SubViewport
	var camera: Camera3D = screen.find_child("GymCamera", true, false) as Camera3D
	var container: SubViewportContainer = screen.find_child("GymBackdrop", true, false) as SubViewportContainer
	if viewport == null or camera == null or container == null:
		return Vector2(-1.0, -1.0)
	var vp_point: Vector2 = camera.unproject_position(point3)
	return container.get_global_rect().position + Vector2(
		vp_point.x / maxf(float(viewport.size.x), 1.0) * container.size.x,
		vp_point.y / maxf(float(viewport.size.y), 1.0) * container.size.y)


## Projects the placard hit box to canvas space, for touch-target checks.
func _placard_screen_rect(screen: Node, word: String) -> Rect2:
	var placard: Node3D = _find_placard(screen, word)
	var viewport: SubViewport = screen.find_child("GymBackdropViewport", true, false) as SubViewport
	var camera: Camera3D = screen.find_child("GymCamera", true, false) as Camera3D
	var container: SubViewportContainer = screen.find_child("GymBackdrop", true, false) as SubViewportContainer
	if placard == null or viewport == null or camera == null or container == null:
		return Rect2()
	var board: Node3D = placard.find_child("Board", true, false) as Node3D
	var centre: Vector3 = board.global_position if board != null else placard.global_position
	var shape: CollisionShape3D = placard.find_child("HitShape", true, false) as CollisionShape3D
	var box: BoxShape3D = shape.shape as BoxShape3D if shape != null else null
	var hit_size: Vector3 = box.size if box != null else GymWordHunt.PLACARD_HIT_SIZE
	var half: Vector3 = Vector3(
		hit_size.x * placard.scale.x, hit_size.y * placard.scale.y, 0.0) * 0.5
	var a: Vector2 = camera.unproject_position(centre + Vector3(-half.x, half.y, 0.0))
	var b: Vector2 = camera.unproject_position(centre + Vector3(half.x, -half.y, 0.0))
	var scale: Vector2 = Vector2(container.size.x / maxf(float(viewport.size.x), 1.0),
		container.size.y / maxf(float(viewport.size.y), 1.0))
	var pa: Vector2 = a * scale
	var pb: Vector2 = b * scale
	return Rect2(Vector2(minf(pa.x, pb.x), minf(pa.y, pb.y)),
		Vector2(absf(pa.x - pb.x), absf(pa.y - pb.y)))


## Drives the real 3D pick path: project the placard, raycast the SubViewport
## world through the production picking function, then submit the picked word.
func _click_choice(screen: Node, word: String) -> bool:
	var point: Vector2 = _placard_canvas_point(screen, word)
	if point.x < 0.0:
		return false
	var picked: String = str(screen.call("_pick_placard_at", point))
	if picked != word.strip_edges().to_lower():
		return false
	screen.call("_on_choice_pressed", picked)
	await get_tree().process_frame
	return true


func _click_named(screen: Node, node_name: String) -> bool:
	var button: Button = screen.find_child(node_name, true, false) as Button
	if button == null:
		return false
	button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	return true


func _make_screen() -> Control:
	var screen: Control = load(SCREEN_SCENE).instantiate() as Control
	add_child(screen)
	for _i: int in 5:
		await get_tree().process_frame
	# The placard hit boxes live in the SubViewport's own physics world; give
	# the physics server time to register them before any ray query.
	await get_tree().physics_frame
	await get_tree().physics_frame
	return screen


func _free_screen(screen: Control) -> void:
	if screen != null and is_instance_valid(screen):
		screen.queue_free()
		for _i: int in 3:
			await get_tree().process_frame


func _reset_player(character: String = "girl") -> void:
	GameState.reset_progress()
	GameState.set_profile("TEST_PLAYER_ONLY", character)


func _current_target(screen: Node) -> String:
	var items: Array = screen.get("items") as Array
	var index: int = int(screen.get("item_index"))
	if index < 0 or index >= items.size():
		return ""
	return str((items[index] as Dictionary).get("answer", ""))


func _answer_current_correctly(screen: Node) -> bool:
	var target: String = _current_target(screen)
	if target.is_empty():
		return false
	return await _click_choice(screen, target)


func _test_route_wiring() -> void:
	_check(ActivityOverlay3D.HOSTED_SCREENS.has(SCREEN_SCENE),
		"Gym EXPLORE registered in HOSTED_SCREENS")
	_check(ActivityOverlay3D.SELF_NAVIGATING_SCREENS.has(SCREEN_SCENE),
		"Gym EXPLORE registered in SELF_NAVIGATING_SCREENS")
	_check(ResourceLoader.exists(SCREEN_SCENE), "Gym EXPLORE scene file exists")
	var session: Node = load(HUB_SCENE).instantiate()
	_check(session.has_method("_open_gym_explore"), "WordTrailSession has the gym step2 route method")
	_check(str(session.get("GYM_EXPLORE_SCENE")) == SCREEN_SCENE,
		"WordTrailSession GYM_EXPLORE_SCENE points at the new screen")
	session.free()


func _test_content() -> void:
	_reset_player()
	var screen: Control = await _make_screen()
	var loaded: Array = screen.get("items") as Array
	_check(loaded.size() == TOTAL, "exactly 20 items loaded (got %d)" % loaded.size())
	var used: Dictionary = {}
	for i: int in mini(loaded.size(), TOTAL):
		var item: Dictionary = loaded[i] as Dictionary
		var exp: Dictionary = EXPECTED[i] as Dictionary
		var choices: Array = item.get("choices", []) as Array
		_check(str(item.get("spoken", "")) == str(exp.get("word", "")),
			"item %d target word" % (i + 1))
		_check(str(item.get("answer", "")) == str(exp.get("word", "")),
			"item %d answer key" % (i + 1))
		_check(choices.size() == 3, "item %d has exactly three choices" % (i + 1))
		_check(str(choices) == str(exp.get("choices", [])),
			"item %d choices keep the supplied order" % (i + 1))
		var found: bool = false
		for choice: Variant in choices:
			if str(choice).to_lower() == str(exp.get("word", "")).to_lower():
				found = true
		_check(found, "item %d answer is among its choices" % (i + 1))
		used[str(exp.get("word", ""))] = true
	_check(used.size() == 5, "exactly five target words are used (got %d)" % used.size())
	for word: String in ["her", "she", "said", "thank", "you"]:
		_check(used.has(word), "target word '%s' is used" % word)
	_check(_text_of(screen, "StepLabel").find("STEP 2") != -1, "header shows STEP 2")
	_check(_text_of(screen, "TitleLabel") == "Gym Word Hunt", "header shows the activity title")
	_check(_text_of(screen, "ScoreLabel") == "0 / 20", "score starts at 0 / 20")
	_check(_text_of(screen, "ItemLabel") == "Item 1 of 20", "item counter starts at 1 of 20")
	_check(_text_of(screen, "TargetWordLabel") == "her", "item 1 shows the target word")
	_check(_text_of(screen, "PromptLabel") == "Find the word:", "prompt says Find the word")
	await _free_screen(screen)


func _test_3d_presentation() -> void:
	_reset_player("girl")
	var screen: Control = await _make_screen()
	var backdrop: SubViewportContainer = screen.find_child("GymBackdrop", true, false) as SubViewportContainer
	_check(backdrop != null, "the 3D gym backdrop exists")
	if backdrop != null:
		_check(backdrop.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the 3D backdrop ignores mouse input")
		_check(backdrop.size.x > 0.0 and backdrop.size.y > 0.0, "the 3D backdrop fills the screen")
	var viewport: SubViewport = screen.find_child("GymBackdropViewport", true, false) as SubViewport
	_check(viewport != null, "the 3D SubViewport exists")
	if viewport != null:
		_check(viewport.own_world_3d, "the 3D viewport owns its world")
		_check(viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
			"the 3D viewport renders continuously")
		_check(viewport.size.x > 0 and viewport.size.y > 0, "the 3D viewport has a size")
	_check(screen.find_child("GymInterior", true, false) != null, "the real GymnasiumInterior is built")
	_check(screen.find_child("BasketballGoalEast", true, false) != null, "the east basketball goal exists")
	_check(screen.find_child("BasketballGoalWest", true, false) != null, "the west basketball goal exists")
	_check(screen.find_child("GymCamera", true, false) is Camera3D, "the presentation camera exists")
	_check(screen.find_child("TrafficCone00", true, false) != null, "traffic cone props are added")
	_check(screen.find_child("BlueMatLeft", true, false) != null, "blue gym mats are added")
	_check(screen.find_child("WordStandLeft", true, false) != null, "word display stands are added")

	var avatar: Player3D = screen.find_child("GymGuideAvatar", true, false) as Player3D
	_check(avatar != null, "the learner's Player3D guide exists")
	var reference: Player3D = Player3D.new()
	VillageWorld.configure_avatar(reference, "girl")
	var girl_skin: String = reference.skin_key
	reference.free()
	if avatar != null:
		_check(not avatar.control_enabled, "the guide does not take control input")
		_check(not avatar.simulate_physics, "the guide does not simulate physics")
		_check(not avatar.face_movement, "the guide does not steer to movement")
		_check(not avatar.analyze_gait, "the guide skips gait analysis")
		_check(viewport != null and viewport.is_ancestor_of(avatar),
			"the guide lives in the 3D backdrop")
		_check(avatar.skin_key == girl_skin,
			"the guide uses the reference schoolgirl rig")
		_check(avatar.visible, "the guide is visible at the desktop size")
		var arm_pose: Node = avatar.find_child("GuideArmPose", true, false)
		_check(arm_pose != null, "the guide has the pointing pose controller")
		if arm_pose != null:
			_check(int(arm_pose.get("_arm")) >= 0 and int(arm_pose.get("_forearm")) >= 0,
				"the pointing pose resolves the girl's arm bones")
	await _free_screen(screen)


func _test_answer_flow() -> void:
	_reset_player()
	var screen: Control = await _make_screen()
	_check(str(screen.get("last_audio_request")) == "her", "item 1 target is spoken on load")
	_check(_placard_words(screen) == ["she", "her", "you"], "item 1 choices are she / her / you")
	var next: Button = screen.find_child("NextButton", true, false) as Button
	_check(next != null and not next.visible, "NEXT is unavailable before a correct answer")

	var speaker: Button = screen.find_child("SpeakerButton", true, false) as Button
	_check(speaker != null, "the speaker control exists")
	if speaker != null:
		speaker.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("speaker_press_count")) == 1, "the speaker counts one press")
	_check(str(screen.get("last_audio_request")) == "her", "the speaker replays the target word")
	var replay: Button = screen.find_child("ReplayButton", true, false) as Button
	_check(replay != null, "the REPLAY control exists")
	if replay != null:
		replay.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("replay_press_count")) == 1, "REPLAY counts one press")

	# Wrong tap: no star, no advance, item stays open, only that card locks.
	await _click_choice(screen, "she")
	_check(int(screen.get("stars")) == 0, "a wrong tap awards no star")
	_check(not bool(screen.get("answered")), "a wrong tap does not answer the item")
	_check(int(screen.get("item_index")) == 0, "a wrong tap does not advance")
	_check(_text_of(screen, "TargetWordLabel") == "her", "a wrong tap keeps the same target word")
	var missed: Array = screen.get("missed") as Array
	_check(missed.has("her"), "a wrong tap records the word for practice")
	next = screen.find_child("NextButton", true, false) as Button
	_check(next != null and not next.visible, "NEXT stays hidden after a wrong tap")
	_check(_text_of(screen, "FeedbackLabel").to_lower().find("try again") != -1,
		"wrong feedback invites another try")
	var disabled: Dictionary = screen.get("_placard_disabled") as Dictionary
	_check(disabled.has("she"), "the wrong placard locks")
	var target_point: Vector2 = _placard_canvas_point(screen, "her")
	_check(target_point.x >= 0.0
		and str(screen.call("_pick_placard_at", target_point)) == "her",
		"the target placard stays tappable")
	var submissions_after_wrong: int = int(screen.get("submission_count"))
	await _click_choice(screen, "she")
	_check(int(screen.get("submission_count")) == submissions_after_wrong,
		"a locked placard cannot resubmit")

	# Correct on retry: one star, item answered, NEXT shown, no duplicate.
	await _click_choice(screen, "her")
	_check(int(screen.get("stars")) == 1, "a correct tap awards exactly one star")
	_check(bool(screen.get("answered")), "a correct tap answers the item")
	_check(_text_of(screen, "ScoreLabel") == "1 / 20", "the score counter updates")
	next = screen.find_child("NextButton", true, false) as Button
	_check(next != null and next.visible, "NEXT appears after a correct answer")
	var submissions: int = int(screen.get("submission_count"))
	await _click_choice(screen, "her")
	_check(int(screen.get("stars")) == 1, "a repeated tap cannot award a second star")
	_check(int(screen.get("submission_count")) == submissions, "a locked item cannot resubmit")

	await _click_named(screen, "NextButton")
	_check(int(screen.get("item_index")) == 1, "NEXT advances to item 2")
	_check(_text_of(screen, "TargetWordLabel") == "she", "item 2 shows she")
	_check(_placard_words(screen) == ["said", "she", "thank"], "item 2 choices keep the supplied order")
	_check(_text_of(screen, "ItemLabel") == "Item 2 of 20", "the item counter advances")
	_check(str(screen.get("last_audio_request")) == "she", "item 2 is spoken on load")
	await _free_screen(screen)


func _test_completion_and_save() -> void:
	_reset_player()
	# Gym LEARN must survive the EXPLORE run untouched.
	GameState.record_word_trail_step("gymnasium", "step1", 20, 20, [])
	var stars_before: int = GameState.stars

	var screen: Control = await _make_screen()
	for item_number: int in range(1, TOTAL + 1):
		_check(int(screen.get("item_index")) == item_number - 1, "on item %d" % item_number)
		await _answer_current_correctly(screen)
		_check(int(screen.get("stars")) == item_number, "stars after item %d" % item_number)
		await _click_named(screen, "NextButton")

	_check(bool(screen.get("completed")), "the activity completes after item 20")
	_check(bool(screen.get("completion_recorded")), "completion is recorded once")
	_check(screen.find_child("CompletionPanel", true, false) != null, "the completion panel is shown")
	_check(_text_of(screen, "CompletionTitle").find("GYM WORD HUNT COMPLETE!") != -1,
		"the completion title is celebratory")
	_check(_text_of(screen, "CompletionScore").find("20 / 20") != -1,
		"the completion shows the final star score")
	for word: String in ["her", "she", "said", "thank", "you"]:
		_check(screen.find_child("CompletionWord_%s" % word, true, false) != null,
			"the completion shows the practiced word '%s'" % word)
	_check(screen.find_child("BackToGymButton", true, false) != null, "BACK TO GYM exists")

	# Progression: step2 recorded, step1 preserved, no location stars.
	_check(GameState.word_trail_step_completed("gymnasium", "step2"), "step2 recorded as completed")
	var rec: Dictionary = GameState.word_trail_step("gymnasium", "step2")
	_check(int(rec.get("correct", 0)) == 20, "step2 stored 20 correct")
	_check(int(rec.get("total", 0)) == 20, "step2 stored 20 total")
	_check(int(rec.get("attempts", 0)) == 1, "step2 recorded one attempt")
	var step1: Dictionary = GameState.word_trail_step("gymnasium", "step1")
	_check(int(step1.get("correct", 0)) == 20 and int(step1.get("total", 0)) == 20,
		"Gym LEARN keeps its own 20 / 20 record")
	_check(GameState.stars == stars_before, "EXPLORE awards no location stars")
	_check(GameState.attempts_for("gymnasium") == 0, "EXPLORE never records a location attempt")
	_check(not GameState.is_mission_completed("gymnasium"), "EXPLORE does not complete the Gym")

	# A second finish call must not record again.
	screen.call("_finish")
	for _i: int in 2:
		await get_tree().process_frame
	var rec2: Dictionary = GameState.word_trail_step("gymnasium", "step2")
	_check(int(rec2.get("attempts", 0)) == 1, "final completion triggers exactly once")
	await _free_screen(screen)


func _test_replay_reset() -> void:
	_reset_player()
	var screen: Control = await _make_screen()
	for _i: int in TOTAL:
		await _answer_current_correctly(screen)
		await _click_named(screen, "NextButton")
	_check(bool(screen.get("completed")), "a full run completes")
	await _click_named(screen, "PracticeAgainButton")
	_check(not bool(screen.get("completed")), "replay clears completion")
	_check(int(screen.get("stars")) == 0, "replay resets the stars")
	_check(int(screen.get("item_index")) == 0, "replay returns to item 1")
	_check(_text_of(screen, "ItemLabel") == "Item 1 of 20", "replay resets the item counter")
	await _free_screen(screen)


func _test_responsive() -> void:
	var resolutions: Array[Vector2] = [
		Vector2(1280, 720), Vector2(1024, 600), Vector2(854, 480), Vector2(800, 600),
	]
	for res: Vector2 in resolutions:
		get_viewport().content_scale_size = Vector2i(int(res.x), int(res.y))
		await get_tree().process_frame
		await get_tree().process_frame
		_reset_player()
		var screen: Control = await _make_screen()
		for node_name: String in ["HomeButton", "ScoreLabel", "InstructionsPanel", "PromptCard",
				"TargetWordLabel", "SpeakerButton", "ReplayButton", "PlacardInputArea",
				"PlacardsRoot", "ItemLabel", "ProgressBar", "NextButton", "GymBackdrop",
				"GymBackdropViewport", "GymGuideAvatar"]:
			_check(screen.find_child(node_name, true, false) != null,
				"%dx%d: %s exists" % [int(res.x), int(res.y), node_name])
		_check(_placard_words(screen).size() == 3,
			"%dx%d: three 3D placards are shown" % [int(res.x), int(res.y)])
		var interiors: Array[Node] = screen.find_children("GymInterior", "", true, false)
		_check(interiors.size() == 1,
			"%dx%d: exactly one GymInterior is built" % [int(res.x), int(res.y)])
		var containers: Array[Node] = screen.find_children("GymBackdrop", "", true, false)
		_check(containers.size() == 1,
			"%dx%d: exactly one 3D backdrop exists" % [int(res.x), int(res.y)])
		var speaker: Button = screen.find_child("SpeakerButton", true, false) as Button
		if speaker != null:
			_check(speaker.custom_minimum_size.x >= 88.0 and speaker.custom_minimum_size.y >= 88.0,
				"%dx%d: speaker meets the 88px touch target" % [int(res.x), int(res.y)])
		var choice_rect: Rect2 = _placard_screen_rect(screen, "her")
		_check(choice_rect.size.x >= 88.0 and choice_rect.size.y >= 88.0,
			"%dx%d: 3D placard hit area meets the 88px touch target (%.0fx%.0f)" % [
				int(res.x), int(res.y), choice_rect.size.x, choice_rect.size.y])
		if res == Vector2(1280, 720):
			for _i: int in 3:
				await get_tree().process_frame
			var metrics: Dictionary = screen.get("layout_metrics")
			_check(not metrics.is_empty(), "1280x720 layout metrics captured")
			_check(bool(metrics.get("fits", false)),
				"1280x720 layout fits without scrolling (content %.0f / available %.0f)" % [
					float(metrics.get("content_height", 0.0)),
					float(metrics.get("available_height", 0.0))])
		await _free_screen(screen)
	get_viewport().content_scale_size = Vector2i(1280, 720)

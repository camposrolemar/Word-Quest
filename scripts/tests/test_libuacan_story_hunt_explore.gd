extends Node
## Headless regression checks for SESSION 7 LIBUACAN / Activity 2 - EXPLORE:
## Libuacan Community Story Hunt.
##
## Verifies the exact 20 sentence-choice items from
## `data/sessions/day_7_libuacan_cold_spring.json` (step2), the approved
## five-word vocabulary, word-boundary answer validation, the deterministic
## choice rotation with a recomputed answer key, the header/instructions/
## challenge, auto-spoken target plus speaker replay, wrong-answer retry without
## reveal, correct-answer progress, double-press protection, the completion
## panel, and that finishing records step2 through GameState without stars,
## location completion or unlocking School. Also checks the production 3D
## cold-spring presentation + real Player3D guide and the responsive layouts.

const SCREEN_SCENE: String = "res://scenes/ui/LibuacanStoryHunt.tscn"
const HUB_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"
const TOTAL: int = 20
const TARGET_WORDS: Array[String] = ["we", "the", "was", "and", "said"]

var _errors: Array[String] = []


func _ready() -> void:
	print("Libuacan Story Hunt EXPLORE harness starting")
	ActivityReviewMode.set_test_override(false)
	LibuacanStoryHunt.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")
	await get_tree().process_frame

	_test_route_wiring()
	await _test_overlay_dispatch()
	await _test_content_and_layout()
	await _test_layout_geometry()
	await _test_answer_flow()
	await _test_completion_and_save()
	await _test_replay_reset()
	await _test_responsive()

	LibuacanStoryHunt.suppress_navigation = false
	ActivityReviewMode.clear_test_override()
	if _errors.is_empty():
		print("RESULT: PASS - Libuacan Story Hunt delivers the exact 20 items, retry answering, progress and step2 recording.")
		get_tree().quit(0)
	else:
		for err: String in _errors:
			print("   FAIL %s" % err)
		print("RESULT: FAIL - %d Libuacan Story Hunt error(s)." % _errors.size())
		get_tree().quit(1)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_errors.append(msg)


func _text_of(screen: Node, node_name: String) -> String:
	var node: Node = screen.find_child(node_name, true, false)
	if node is Label:
		return (node as Label).text
	if node is Button:
		return (node as Button).text
	return ""


func _reset_player() -> void:
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")


func _make_screen() -> Control:
	var screen: Control = load(SCREEN_SCENE).instantiate() as Control
	add_child(screen)
	for _i: int in 5:
		await get_tree().process_frame
	return screen


func _free_screen(screen: Control) -> void:
	if screen != null and is_instance_valid(screen):
		screen.queue_free()
		for _i: int in 3:
			await get_tree().process_frame


func _click(screen: Node, node_name: String) -> bool:
	var button: Button = screen.find_child(node_name, true, false) as Button
	if button == null:
		return false
	button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	return true


func _choice(screen: Node, index: int) -> Button:
	return screen.find_child("ChoiceCard_%s" % ["A", "B", "C"][index], true, false) as Button


func _press_choice(screen: Control, index: int) -> void:
	var button: Button = _choice(screen, index)
	if button != null:
		button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame


func _press_next(screen: Control) -> void:
	var button: Button = screen.find_child("NextButton", true, false) as Button
	if button != null:
		button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame


func _source_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var content: WordTrailContent = WordTrailContent.load_content("libuacan_cold_spring")
	if content == null or not content.loaded:
		return out
	for item: Dictionary in content.flat_items("step2"):
		if str(item.get("kind", "")) == "sentence_choice":
			out.append(item)
	return out


func _sentence_has_word(sentence: String, word: String) -> bool:
	var needle: String = word.strip_edges().to_lower()
	if needle.is_empty():
		return false
	var token: String = ""
	for index: int in sentence.length() + 1:
		var character: String = sentence[index] if index < sentence.length() else " "
		if _is_letter(character):
			token += character.to_lower()
			continue
		if not token.is_empty():
			if token == needle:
				return true
			token = ""
	return false


func _is_letter(character: String) -> bool:
	if character.is_empty():
		return false
	return (character >= "a" and character <= "z") or (character >= "A" and character <= "Z")


# -----------------------------------------------------------------------------
# Routing
# -----------------------------------------------------------------------------

func _test_route_wiring() -> void:
	_check(ActivityOverlay3D.HOSTED_SCREENS.has(SCREEN_SCENE),
		"Libuacan Story Hunt registered in HOSTED_SCREENS")
	_check(ActivityOverlay3D.SELF_NAVIGATING_SCREENS.has(SCREEN_SCENE),
		"Libuacan Story Hunt registered in SELF_NAVIGATING_SCREENS")
	var session: Node = load(HUB_SCENE).instantiate()
	_check(session.has_method("_open_libuacan_story_hunt"),
		"WordTrailSession has the libuacan step2 route method")
	_check(str(session.get("LIBUACAN_STORY_HUNT_SCENE")) == SCREEN_SCENE,
		"WordTrailSession LIBUACAN_STORY_HUNT_SCENE points at the new screen")
	_check(session.has_method("_open_libuacan_word_cards"),
		"the existing libuacan step1 route is untouched")
	_check(str(session.get("LIBUACAN_WORD_CARDS_SCENE")) == "res://scenes/ui/LibuacanWordCards.tscn",
		"the existing libuacan step1 screen is untouched")
	session.free()


# -----------------------------------------------------------------------------
# End-to-end dispatch through the real ActivityOverlay3D
# -----------------------------------------------------------------------------

func _test_overlay_dispatch() -> void:
	_reset_player()
	GameState.unlock_location("libuacan_cold_spring")
	var overlay: ActivityOverlay3D = ActivityOverlay3D.new()
	overlay.name = "ActivityOverlayQA"
	add_child(overlay)
	await get_tree().process_frame

	_check(overlay.open("libuacan_cold_spring"), "the overlay opens the Libuacan hub")
	await _wait_for_hosted(overlay, HUB_SCENE)
	_check(overlay.hosted_screen() == HUB_SCENE, "the Libuacan hub is hosted")
	var hub: Control = overlay.get("_screen") as Control
	_check(hub != null, "the hosted hub control exists")
	if hub != null:
		_check(str(hub.get("_view")) == "hub", "the hub starts on its hub view")
		_check(_press_step_card(hub, "step2"), "the EXPLORE step card has a press target")
		# Synchronously after the press the hub must not have fallen through
		# into the generic renderer.
		_check(str(hub.get("_view")) == "hub",
			"EXPLORE does not fall through to generic step rendering (view='%s')"
			% str(hub.get("_view")))
		await _wait_for_hosted(overlay, SCREEN_SCENE)
		_check(overlay.hosted_screen() == SCREEN_SCENE,
			"EXPLORE opens LibuacanStoryHunt inside the overlay")
		var hosted: Control = overlay.get("_screen") as Control
		_check(hosted != null and hosted.scene_file_path == SCREEN_SCENE,
			"the Story Hunt is the hosted control")

	overlay.close()
	await _settle(3)
	_check(not SceneRouter.has_return_host(), "closing the overlay releases the router")
	overlay.queue_free()
	await _settle(2)


func _wait_for_hosted(overlay: ActivityOverlay3D, path: String) -> void:
	for _frame: int in 600:
		if overlay.hosted_screen() == path:
			return
		await get_tree().process_frame
	_check(false, "timed out waiting for %s" % path.get_file())


func _press_step_card(hub: Control, step_id: String) -> bool:
	var card: Control = hub.find_child("StepCard_%s" % step_id, true, false) as Control
	if card == null:
		return false
	for child: Node in card.get_children():
		if child is Button:
			(child as Button).pressed.emit()
			return true
	return false


func _settle(frames: int) -> void:
	for _frame: int in frames:
		await get_tree().process_frame


# -----------------------------------------------------------------------------
# Content, header and 3D presentation
# -----------------------------------------------------------------------------

func _check_spring_backdrop(screen: Node, label: String) -> void:
	var backdrop: Node = screen.find_child("LibuacanBackdrop", true, false)
	_check(backdrop is SubViewportContainer, "%s LibuacanBackdrop is a SubViewportContainer" % label)
	if backdrop is Control:
		_check((backdrop as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"%s LibuacanBackdrop ignores mouse input" % label)
	var viewport: SubViewport = screen.find_child("LibuacanBackdropViewport", true, false) as SubViewport
	_check(viewport != null, "%s spring viewport exists" % label)
	if viewport != null:
		_check(viewport.own_world_3d, "%s spring viewport owns its world" % label)
		_check(viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
			"%s spring viewport updates always (idle animation)" % label)
	_check(screen.find_child("ColdSpring", true, false) != null, "%s ColdSpring was built" % label)
	_check(screen.find_child("SpringPool", true, false) != null, "%s spring pool exists" % label)
	_check(screen.find_child("SpringWater", true, false) != null,
		"%s production spring-water shader exists" % label)
	_check(screen.find_child("LibuacanSign", true, false) != null,
		"%s wooden LIBUACAN sign exists" % label)
	var avatar: Node = screen.find_child("GuideAvatar", true, false)
	_check(avatar is Player3D, "%s GuideAvatar is a real Player3D" % label)
	if avatar is Player3D:
		_check(str(avatar.get("skin_key")).to_lower().contains("boy"),
			"%s GuideAvatar wears the chosen (boy) skin" % label)
		_check(bool(avatar.get("control_enabled")) == false,
			"%s GuideAvatar has control disabled" % label)
		_check(bool(avatar.get("face_movement")) == false,
			"%s GuideAvatar has face_movement disabled" % label)
		_check(bool(avatar.get("simulate_physics")) == false,
			"%s GuideAvatar has physics simulated off" % label)
		if viewport != null:
			_check(avatar.get_viewport() == viewport,
				"%s GuideAvatar lives inside the spring viewport" % label)


func _test_content_and_layout() -> void:
	_reset_player()
	var screen: Control = await _make_screen()

	_check(_text_of(screen, "SessionLabel") == "SESSION 7: LIBUACAN",
		"header shows SESSION 7: LIBUACAN")
	_check(_text_of(screen, "StepLabel").find("STEP 2") != -1, "header shows STEP 2")
	_check(_text_of(screen, "StepLabel").find("EXPLORE") != -1, "header shows EXPLORE")
	_check(_text_of(screen, "TitleLabel") == "Find the Word Clue",
		"header shows Find the Word Clue")
	var step_label: Label = screen.find_child("StepLabel", true, false) as Label
	_check(step_label != null and step_label.get_theme_color("font_color").get_luminance() > 0.8,
		"the Step 2 title uses a light, high-contrast fill")
	_check(step_label != null and step_label.get_theme_constant("outline_size") > 0,
		"the Step 2 title carries a dark outline")
	var title_label: Label = screen.find_child("TitleLabel", true, false) as Label
	_check(title_label != null
		and title_label.get_theme_color("font_color").get_luminance() > 0.8,
		"the subtitle uses the same high-contrast fill")
	_check(_text_of(screen, "ProgressLabel") == "0 / 20", "progress starts at 0 / 20")

	for index: int in 6:
		_check(screen.find_child("InstructionText%d" % (index + 1), true, false) != null,
			"instruction %d is shown" % (index + 1))
	_check(_text_of(screen, "ChallengeText") == "Can you find all five target words?",
		"challenge question is shown")
	_check(_text_of(screen, "ChallengeHint") == "Find the hidden word in every sentence!",
		"challenge hint is shown")

	var loaded: Array = screen.get("items") as Array
	var source: Array[Dictionary] = _source_items()
	_check(source.size() == TOTAL, "the session JSON supplies 20 EXPLORE items (got %d)" % source.size())
	_check(loaded.size() == TOTAL, "exactly 20 items loaded (got %d)" % loaded.size())
	var used: Dictionary = {}
	for index: int in mini(loaded.size(), source.size()):
		var item: Dictionary = loaded[index] as Dictionary
		var src: Dictionary = source[index]
		var spoken: String = str(src.get("spoken", "")).strip_edges().to_lower()
		used[spoken] = true
		_check(str(item.get("spoken", "")) == spoken, "item %d spoken word" % (index + 1))
		_check(str(item.get("answer", "")) == str(src.get("answer", "")).strip_edges(),
			"item %d answer preserved" % (index + 1))
		_check(TARGET_WORDS.has(spoken), "item %d speaks an approved word" % (index + 1))
		var src_choices: Array = src.get("choices", []) as Array
		var item_source: Array = item.get("source_choices", []) as Array
		_check(item_source.size() == 3, "item %d keeps three source choices" % (index + 1))
		for slot: int in 3:
			_check(str(item_source[slot]) == str(src_choices[slot]),
				"item %d source choice %d preserved" % [index + 1, slot + 1])
		var display: Array = item.get("choices", []) as Array
		var answer_index: int = int(item.get("answer_index", -1))
		_check(display.size() == 3, "item %d displays three sentences" % (index + 1))
		_check(answer_index >= 0 and answer_index < 3, "item %d answer key is valid" % (index + 1))
		if answer_index >= 0 and answer_index < 3:
			_check(str(display[answer_index]) == str(item.get("answer", "")),
				"item %d answer key points at the answer after rotation" % (index + 1))
		var matches: int = 0
		for choice: Variant in display:
			if _sentence_has_word(str(choice), spoken):
				matches += 1
		_check(matches == 1, "item %d has exactly one displayed sentence containing '%s' (got %d)"
			% [index + 1, spoken, matches])
		# The display order must be a pure rotation of the source order.
		var rotation_ok: bool = false
		for rotation: int in 3:
			var candidate_ok: bool = true
			for slot: int in 3:
				if str(display[slot]) != str(src_choices[(slot + rotation) % 3]):
					candidate_ok = false
			rotation_ok = rotation_ok or candidate_ok
		_check(rotation_ok, "item %d display order is a rotation of the source" % (index + 1))
	for word: String in TARGET_WORDS:
		_check(used.has(word), "target word '%s' is used" % word)

	var item8: Dictionary = source[7] if source.size() > 7 else {}
	if not item8.is_empty():
		_check(str((item8.get("choices", []) as Array)[0]) == "Our guide said welcome.",
			"item 8 option A is the revised unambiguous sentence")

	_check(_text_of(screen, "TargetWordLabel") == str((loaded[0] as Dictionary).get("spoken", "")),
		"target word label shows item 1")
	_check(screen.find_child("SpeakerButton", true, false) != null, "speaker button exists")
	var next_button: Button = screen.find_child("NextButton", true, false) as Button
	_check(next_button != null and not next_button.visible, "NEXT is hidden before answering")
	for index: int in 3:
		var card: Button = _choice(screen, index)
		_check(card != null, "choice card %s exists" % ["A", "B", "C"][index])
		if card != null:
			_check(card.custom_minimum_size.y >= 88.0,
				"choice card %s meets the 88px touch target" % ["A", "B", "C"][index])
	var speaker: Button = screen.find_child("SpeakerButton", true, false) as Button
	if speaker != null:
		_check(speaker.custom_minimum_size.x >= 88.0 and speaker.custom_minimum_size.y >= 88.0,
			"speaker meets the 88px touch target")
	_check(str(screen.get("last_audio_request")) == str((loaded[0] as Dictionary).get("spoken", "")),
		"item 1 target is spoken automatically")
	_check(int(screen.get("auto_speak_count")) == 1, "item 1 auto-speaks exactly once")
	for word: String in ["the", "we", "was", "and", "said"]:
		_check(screen.call("_voice_route", word) == "recording",
			"%s uses the recorded target-word bank, not platform TTS" % word)
	_check(str(screen.get("last_voice_route")) == "recording",
		"item 1 actually played the recorded bank")
	_check_spring_backdrop(screen, "explore:")
	_check(screen.find_child("GuideFlank", true, false) != null, "GuideFlank reserve exists")
	_check(screen.find_children("*", "SubViewportContainer", true, false).size() == 1,
		"exactly one presentation SubViewportContainer")
	var spring_count: int = 0
	for node: Node in screen.find_children("*", "Node3D", true, false):
		if str(node.name) == "ColdSpring":
			spring_count += 1
	_check(spring_count == 1, "exactly one ColdSpring presentation is built")
	await _free_screen(screen)


# -----------------------------------------------------------------------------
# Geometry: containment, overlap and the guide reserve
# -----------------------------------------------------------------------------

func _rect_of(screen: Node, node_name: String) -> Rect2:
	var control: Control = screen.find_child(node_name, true, false) as Control
	return control.get_global_rect() if control != null else Rect2()


func _check_no_overlap(first_name: String, first: Rect2,
		second_name: String, second: Rect2) -> void:
	_check(not first.intersects(second),
		"%s does not overlap %s (%s vs %s)" % [first_name, second_name, str(first), str(second)])


func _test_layout_geometry() -> void:
	get_window().size = Vector2i(1280, 720)
	get_viewport().content_scale_size = Vector2i(1280, 720)
	await get_tree().process_frame
	await get_tree().process_frame
	_reset_player()
	var screen: Control = await _make_screen()
	var view: Rect2 = Rect2(Vector2.ZERO, Vector2(1280, 720))
	var names: Array[String] = [
		"HeaderSign", "ActivityRow", "InstructionsPanel", "GuideFlank", "MainColumn",
		"ListeningBoard", "ChoicesColumn", "FeedbackColumn", "Footer",
		"ChoiceCard_A", "ChoiceCard_B", "ChoiceCard_C",
		"SpeakerButton", "TargetWordFrame", "ProgressPlaque",
	]
	var rects: Dictionary = {}
	for node_name: String in names:
		var rect: Rect2 = _rect_of(screen, node_name)
		rects[node_name] = rect
		_check(rect.size.x > 0.0 and rect.size.y > 0.0, "%s has a real rect" % node_name)
		_check(view.grow(1.0).encloses(rect),
			"%s stays inside the 1280x720 viewport (%s)" % [node_name, str(rect)])

	_check_no_overlap("HeaderSign", rects["HeaderSign"] as Rect2,
		"ActivityRow", rects["ActivityRow"] as Rect2)
	_check_no_overlap("InstructionsPanel", rects["InstructionsPanel"] as Rect2,
		"GuideFlank", rects["GuideFlank"] as Rect2)
	_check_no_overlap("GuideFlank", rects["GuideFlank"] as Rect2,
		"MainColumn", rects["MainColumn"] as Rect2)
	_check_no_overlap("ListeningBoard", rects["ListeningBoard"] as Rect2,
		"ChoicesColumn", rects["ChoicesColumn"] as Rect2)
	_check_no_overlap("ChoicesColumn", rects["ChoicesColumn"] as Rect2,
		"FeedbackColumn", rects["FeedbackColumn"] as Rect2)
	_check_no_overlap("FeedbackColumn", rects["FeedbackColumn"] as Rect2,
		"Footer", rects["Footer"] as Rect2)
	_check_no_overlap("ChoiceCard_A", rects["ChoiceCard_A"] as Rect2,
		"ChoiceCard_B", rects["ChoiceCard_B"] as Rect2)
	_check_no_overlap("ChoiceCard_B", rects["ChoiceCard_B"] as Rect2,
		"ChoiceCard_C", rects["ChoiceCard_C"] as Rect2)
	_check_no_overlap("SpeakerButton", rects["SpeakerButton"] as Rect2,
		"TargetWordFrame", rects["TargetWordFrame"] as Rect2)

	var flank: Rect2 = rects["GuideFlank"] as Rect2
	_check(flank.position.x >= (rects["InstructionsPanel"] as Rect2).end.x - 1.0,
		"the guide reserve starts beside the instructions panel")
	_check((rects["MainColumn"] as Rect2).position.x >= flank.end.x - 1.0,
		"the main column starts beside the guide reserve")

	var target_label: Label = screen.find_child("TargetWordLabel", true, false) as Label
	_check(target_label != null and target_label.get_theme_font_size("font_size") >= 40,
		"the target word is set at display size (>= 40)")
	var sentence_label: Label = screen.find_child("ChoiceSentence_A", true, false) as Label
	_check(sentence_label != null and sentence_label.get_theme_font_size("font_size") >= 16,
		"the sentence choices are set at a readable size (>= 16)")
	await _free_screen(screen)


# -----------------------------------------------------------------------------
# Answering
# -----------------------------------------------------------------------------

func _test_answer_flow() -> void:
	_reset_player()
	var screen: Control = await _make_screen()
	var item: Dictionary = (screen.get("items") as Array)[0] as Dictionary
	var answer_index: int = int(item.get("answer_index", 0))
	var wrong_index: int = (answer_index + 1) % 3

	await _press_choice(screen, wrong_index)
	_check(bool(screen.get("last_correct")) == false, "wrong tap is reported wrong")
	_check(int(screen.get("item_index")) == 0, "wrong tap stays on the item")
	_check(int(screen.get("stars")) == 0, "wrong tap earns no star")
	_check(int(screen.get("attempts_total")) == 1, "wrong tap counts one attempt")
	_check(_text_of(screen, "FeedbackLabel").to_lower().find("try again") != -1,
		"wrong tap shows friendly retry feedback")
	_check(_text_of(screen, "ProgressLabel") == "0 / 20", "wrong tap does not move progress")
	var next_button: Button = screen.find_child("NextButton", true, false) as Button
	_check(next_button != null and not next_button.visible, "wrong tap does not reveal NEXT")
	var wrong_card: Button = _choice(screen, wrong_index)
	_check(wrong_card != null and wrong_card.disabled, "the wrong card is locked")
	_check(_text_of(screen, "ChoiceStatus_%s" % ["A", "B", "C"][wrong_index]) == "TRY AGAIN",
		"the wrong card is labelled TRY AGAIN")
	_check(_text_of(screen, "ChoiceStatus_%s" % ["A", "B", "C"][answer_index]) == "",
		"the correct card is not revealed")
	_check(screen.find_child("FeedbackBanner", true, false) != null,
		"a wrong tap shows the reserved verdict banner")
	var glyph: Control = screen.find_child("FeedbackGlyph", true, false) as Control
	_check(glyph != null and bool(glyph.get("active")) and not bool(glyph.get("positive")),
		"a wrong tap shows an active retry glyph")

	await _press_choice(screen, wrong_index)
	_check(int(screen.get("choice_press_count")) == 1, "a locked wrong card cannot be pressed again")
	_check(int(screen.get("attempts_total")) == 1, "a locked wrong card adds no attempt")

	# The speaker keeps working after a wrong answer, and a manual replay is
	# never counted as automatic playback.
	var speaker_after_wrong: Button = screen.find_child("SpeakerButton", true, false) as Button
	_check(speaker_after_wrong != null and not speaker_after_wrong.disabled,
		"the speaker stays available after a wrong answer")
	await _click(screen, "SpeakerButton")
	_check(int(screen.get("speaker_press_count")) == 1, "speaker replay works after a wrong answer")
	_check(int(screen.get("auto_speak_count")) == 1,
		"a manual replay does not count as automatic playback")

	await _press_choice(screen, answer_index)
	_check(bool(screen.get("last_correct")), "correct tap is reported correct")
	_check(bool(screen.get("answered")), "correct tap marks the item answered")
	_check(int(screen.get("stars")) == 1, "correct tap earns exactly one star")
	_check(_text_of(screen, "ProgressLabel") == "1 / 20", "correct tap moves progress to 1 / 20")
	_check(_text_of(screen, "FeedbackLabel").find("Excellent") != -1,
		"correct tap shows success feedback")
	_check(_text_of(screen, "ReadAloudLabel").to_lower().find("read the sentence aloud") != -1,
		"correct tap asks the learner to read the sentence aloud")
	_check(_text_of(screen, "ChoiceStatus_%s" % ["A", "B", "C"][answer_index]) == "FOUND IT!",
		"the correct card is clearly identified")
	var correct_glyph: Control = screen.find_child("FeedbackGlyph", true, false) as Control
	_check(correct_glyph != null and bool(correct_glyph.get("active"))
		and bool(correct_glyph.get("positive")),
		"the correct tap shows an active success glyph")
	_check(_text_of(screen, "ChoiceStatus_%s" % ["A", "B", "C"][wrong_index]) == "",
		"the earlier wrong status is cleared once the item is solved")
	next_button = screen.find_child("NextButton", true, false) as Button
	_check(next_button != null and next_button.visible, "correct tap reveals NEXT")
	if next_button != null:
		_check(next_button.custom_minimum_size.y >= 88.0, "NEXT meets the 88px touch target")
	for index: int in 3:
		var card: Button = _choice(screen, index)
		_check(card != null and card.disabled, "all cards are locked after the correct answer")

	await _press_choice(screen, answer_index)
	_check(int(screen.get("stars")) == 1, "a second correct press cannot double-award")
	await _click(screen, "SpeakerButton")
	_check(int(screen.get("speaker_press_count")) == 2, "speaker replay works after the correct answer")
	_check(int(screen.get("auto_speak_count")) == 1,
		"the correct answer does not trigger a second automatic playback")

	# Two programmatic NEXT presses in one frame must advance exactly once.
	await _press_next(screen)
	next_button = screen.find_child("NextButton", true, false) as Button
	if next_button != null:
		next_button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(int(screen.get("item_index")) == 1, "double NEXT advances exactly one item (got %d)"
		% int(screen.get("item_index")))
	_check(int(screen.get("stars")) == 1, "NEXT keeps the earned star")
	_check(bool(screen.get("answered")) == false, "the next item starts unanswered")
	var loaded: Array = screen.get("items") as Array
	_check(_text_of(screen, "TargetWordLabel") == str((loaded[1] as Dictionary).get("spoken", "")),
		"item 2 target word is displayed")
	_check(str(screen.get("last_audio_request")) == str((loaded[1] as Dictionary).get("spoken", "")),
		"item 2 target is spoken automatically")
	_check(int(screen.get("auto_speak_count")) == 2, "item 2 auto-speaks exactly once")
	await _free_screen(screen)


# -----------------------------------------------------------------------------
# Completion, save and replay
# -----------------------------------------------------------------------------

func _answer_all(screen: Control) -> void:
	for index: int in TOTAL:
		var item: Dictionary = (screen.get("items") as Array)[index] as Dictionary
		await _press_choice(screen, int(item.get("answer_index", 0)))
		_check(int(screen.get("stars")) == index + 1,
			"item %d correct raises stars to %d (got %d)"
			% [index + 1, index + 1, int(screen.get("stars"))])
		if index < TOTAL - 1:
			await _press_next(screen)
			_check(int(screen.get("item_index")) == index + 1,
				"NEXT advances to item %d" % (index + 2))
		else:
			var next_button: Button = screen.find_child("NextButton", true, false) as Button
			_check(next_button != null and next_button.text == "FINISH",
				"item 20 offers FINISH")
			await _press_next(screen)


func _test_completion_and_save() -> void:
	_reset_player()
	GameState.record_word_trail_step("farm", "step1", 20, 20, [])
	GameState.record_word_trail_step("gymnasium", "step1", 20, 20, [])
	var stars_before: int = GameState.stars

	var screen: Control = await _make_screen()
	await _answer_all(screen)

	_check(bool(screen.get("completed")), "answering all 20 items completes the activity")
	_check(screen.find_child("CompletionPanel", true, false) != null,
		"completion panel is shown")
	_check(_text_of(screen, "CompletionTitle") == "LIBUACAN WORD HUNT COMPLETE!",
		"completion title")
	_check(_text_of(screen, "CompletionScore") == "20 / 20 sentences found!",
		"completion shows 20 / 20")
	_check(_text_of(screen, "CompletionStats").find("Correct answers: 20 / 20") != -1,
		"completion shows correct answers")
	_check(_text_of(screen, "CompletionStats").find("Total tries:") != -1,
		"completion shows total tries")
	for word: String in TARGET_WORDS:
		_check(screen.find_child("CompletionChip_%s" % word, true, false) != null,
			"completion chip '%s' exists" % word)
	_check(screen.find_child("PracticeAgainButton", true, false) != null,
		"PRACTICE AGAIN exists")
	_check(screen.find_child("BackToLibuacanButton", true, false) != null,
		"BACK TO LIBUACAN exists")

	var record: Dictionary = GameState.word_trail_step("libuacan_cold_spring", "step2")
	_check(bool(record.get("completed", false)), "libuacan step2 is recorded as completed")
	_check(int(record.get("correct", 0)) == 20, "libuacan step2 stored correct is 20")
	_check(int(record.get("total", 0)) == 20, "libuacan step2 stored total is 20")
	_check(int(record.get("attempts", 0)) >= 1, "libuacan step2 attempts recorded")
	_check(GameState.stars == stars_before, "EXPLORE awards no location stars")
	_check(not GameState.is_mission_completed("libuacan_cold_spring"),
		"EXPLORE does not complete Libuacan")
	_check(not GameState.is_location_unlocked("school"), "EXPLORE does not unlock School")
	var farm: Dictionary = GameState.word_trail_step("farm", "step1")
	_check(int(farm.get("correct", 0)) == 20, "Farm record untouched")
	var gym: Dictionary = GameState.word_trail_step("gymnasium", "step1")
	_check(int(gym.get("correct", 0)) == 20, "Gym record untouched")

	var home_before: int = int(screen.get("home_press_count"))
	var back: Button = screen.find_child("BackToLibuacanButton", true, false) as Button
	if back != null:
		back.pressed.emit()
	await get_tree().process_frame
	_check(int(screen.get("home_press_count")) == home_before + 1,
		"BACK TO LIBUACAN counted under suppression")
	_check(is_instance_valid(screen) and screen.find_child("CompletionPanel", true, false) != null,
		"suppressed navigation keeps the completion screen in the tree")
	await _free_screen(screen)


func _test_replay_reset() -> void:
	_reset_player()
	var screen: Control = await _make_screen()
	await _answer_all(screen)
	_check(bool(screen.get("completed")), "first run completes")
	var attempts_before: int = int(GameState.word_trail_step(
		"libuacan_cold_spring", "step2").get("attempts", 0))

	var again: Button = screen.find_child("PracticeAgainButton", true, false) as Button
	if again != null:
		again.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(bool(screen.get("completed")) == false, "replay clears completion")
	_check(int(screen.get("item_index")) == 0, "replay returns to item 1")
	_check(int(screen.get("stars")) == 0, "replay clears the star counter")
	_check(bool(screen.get("answered")) == false, "replay starts unanswered")
	_check(_text_of(screen, "ProgressLabel") == "0 / 20", "replay resets progress display")
	var replay_next: Button = screen.find_child("NextButton", true, false) as Button
	_check(replay_next != null and not replay_next.visible, "replay hides NEXT again")

	await _answer_all(screen)
	var record: Dictionary = GameState.word_trail_step("libuacan_cold_spring", "step2")
	_check(bool(record.get("completed", false)), "the replay completes too")
	_check(int(record.get("correct", 0)) == 20, "best stored correct stays 20")
	_check(int(record.get("attempts", 0)) >= attempts_before + 1,
		"replay increments stored attempts")
	await _free_screen(screen)


# -----------------------------------------------------------------------------
# Responsive
# -----------------------------------------------------------------------------

func _test_responsive() -> void:
	var resolutions: Array[Vector2] = [
		Vector2(1280, 720), Vector2(1024, 600), Vector2(960, 540),
		Vector2(854, 480), Vector2(800, 600), Vector2(480, 800),
	]
	for resolution: Vector2 in resolutions:
		# Both are needed headlessly: content_scale_size alone leaves the
		# visible rect square, so the real aspect ratio would never be tested.
		get_window().size = Vector2i(int(resolution.x), int(resolution.y))
		get_viewport().content_scale_size = Vector2i(int(resolution.x), int(resolution.y))
		await get_tree().process_frame
		await get_tree().process_frame
		_reset_player()
		var screen: Control = await _make_screen()
		var tag: String = "%dx%d" % [int(resolution.x), int(resolution.y)]
		var portrait: bool = resolution.y > resolution.x
		var tight: bool = not portrait and resolution.y <= 560.0
		var compact: bool = not portrait and resolution.y <= 620.0
		for node_name: String in ["SessionLabel", "StepLabel", "TitleLabel", "ProgressLabel",
				"HomeButton", "InstructionText1", "InstructionText6", "ChallengeText",
				"TargetWordLabel", "SpeakerButton", "ChoiceCard_A", "ChoiceCard_B",
				"ChoiceCard_C", "FeedbackLabel", "NextButton", "LibuacanBackdrop",
				"GuideAvatar", "ColdSpring", "SpringWater"]:
			_check(screen.find_child(node_name, true, false) != null,
				"%s: %s exists" % [tag, node_name])

		# Touch floors: 88 px on the full layout, with a documented landscape
		# compromise in the short band where three stacked cards must fit.
		var card_floor: float = 70.0 if tight else 88.0
		var speaker_floor: float = 64.0 if tight else (72.0 if compact else 88.0)
		var next_floor: float = 60.0 if tight else (72.0 if compact else 88.0)
		var card: Button = _choice(screen, 0)
		_check(card != null and card.custom_minimum_size.y >= card_floor,
			"%s: choice cards meet the %.0fpx floor" % [tag, card_floor])
		var speaker: Button = screen.find_child("SpeakerButton", true, false) as Button
		_check(speaker != null and speaker.custom_minimum_size.x >= speaker_floor
			and speaker.custom_minimum_size.y >= speaker_floor,
			"%s: speaker meets the %.0fpx floor" % [tag, speaker_floor])
		var next_button: Button = screen.find_child("NextButton", true, false) as Button
		_check(next_button != null and next_button.custom_minimum_size.y >= next_floor,
			"%s: NEXT meets the %.0fpx floor" % [tag, next_floor])

		_check(screen.find_children("*", "SubViewportContainer", true, false).size() == 1,
			"%s: exactly one presentation SubViewportContainer" % tag)
		var spring_count: int = 0
		for node: Node in screen.find_children("*", "Node3D", true, false):
			if str(node.name) == "ColdSpring":
				spring_count += 1
		_check(spring_count == 1, "%s: exactly one ColdSpring presentation" % tag)

		var scroll: ScrollContainer = screen.find_child("PageScroll", true, false) as ScrollContainer
		if portrait:
			_check(scroll != null
				and scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED,
				"%s: portrait keeps a vertical scroll container, horizontal disabled" % tag)
		else:
			_check(scroll == null, "%s: landscape uses the no-scroll composition" % tag)
			var column: Control = screen.find_child("PageColumn", true, false) as Control
			var available: float = column.size.y if column != null else 0.0
			var content: float = column.get_combined_minimum_size().y if column != null else 0.0
			_check(content <= available + 1.0,
				"%s: unanswered layout fits (%.1f <= %.1f)" % [tag, content, available])
			var items: Array = screen.get("items") as Array
			if not items.is_empty() and card != null:
				card = _choice(screen, int((items[0] as Dictionary).get("answer_index", 0)))
				if card != null:
					card.pressed.emit()
				await get_tree().process_frame
				await get_tree().process_frame
				content = column.get_combined_minimum_size().y
				_check(content <= available + 1.0,
					"%s: answered layout with NEXT fits (%.1f <= %.1f)" % [tag, content, available])
				if next_button != null:
					_check(Rect2(Vector2.ZERO, resolution).grow(1.0).encloses(
						next_button.get_global_rect()),
						"%s: NEXT is fully inside the viewport" % tag)
		await _free_screen(screen)
	get_window().size = Vector2i(1280, 720)
	get_viewport().content_scale_size = Vector2i(1280, 720)

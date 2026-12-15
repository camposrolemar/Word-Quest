extends Node
## Focused regression test for Session 1 HOME / Activity 4: PLAY.

const SCREEN: String = "res://scenes/ui/WordCornerPlay.tscn"
const HUB_SCREEN: String = "res://scenes/ui/HomeWordCorner.tscn"
const TARGETS: Array = ["the", "a", "to", "is", "it"]
const SENTENCE: String = "It is a bag."
const PART1_EXPECTED: Array = [
	["the", ["the", "a"]], ["a", ["to", "a"]], ["to", ["to", "it"]],
	["is", ["the", "is"]], ["it", ["it", "a"]], ["the", ["to", "the"]],
	["is", ["is", "it"]], ["a", ["a", "the"]], ["it", ["to", "it"]],
	["to", ["to", "is"]],
]
const PART2_EXPECTED: Array = [
	["it", true], ["is", true], ["a", true], ["the", false], ["to", false],
	["it", true], ["a", true], ["is", true], ["the", false], ["to", false],
]
const INTRO_STEPS: Array = [
	"Welcome to Home Word Hunt!",
	"Listen carefully.",
	"Find the five special words.",
	"Look at the sentence and find the words.",
	"Do your best and have fun!",
]
const PART2_INSTRUCTION: String = (
	"Look at the sentence and tap the requested word. "
	+ "If the word is not in the sentence, find it on the separate word cards.")
const ABSENT_DIRECTION: String = (
	"This word is not in the sentence. Tap it on the word cards below.")
const PICTURE_MODELS: Dictionary = {
	"bag": "res://assets/models/word_corner/backpack_blue_final.glb",
	"bag_here": "res://assets/models/word_corner/backpack_here_final.glb",
	"child_room": "res://assets/models/word_corner/child_room_final.glb",
}
const PICTURE_KEYS: Dictionary = {
	"the": "bag_here", "to": "child_room",
	"a": "bag", "is": "bag", "it": "bag",
}
## Logical canvas sizes under canvas_items+expand (approved D8): landscape
## windows always produce a 720-tall logical canvas (width follows aspect);
## portrait 600x800 physical expands to 1280x1707 logical. Physical-pixel
## compliance on small windows is verified by windowed captures.
const SIZES: Array = [
	Vector2(1280, 720), Vector2(1229, 720), Vector2(1600, 720),
	Vector2(960, 720), Vector2(1280, 1707),
]

var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_word_corner_play")
	get_tree().current_scene = null
	WordCornerPlay.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("AWD", "boy")
	await get_tree().process_frame

	await _check_route()
	await _check_content()
	await _check_audio_assets()
	await _check_3d_presentation()
	await _check_part1()
	await _check_part2()
	await _check_completion()
	await _check_results_values()
	await _check_learner_names()
	await _check_review_practice()
	for size: Vector2 in SIZES:
		await _check_layout(size)

	WordCornerPlay.suppress_navigation = false
	if not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - PLAY teaches both 10-item parts with scoring and review.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d PLAY error(s)." % _failures)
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


func _start(screen: Control) -> void:
	var start: Button = screen.find_child("StartButton", true, false) as Button
	if start != null:
		start.pressed.emit()
		await get_tree().process_frame


func _check_route() -> void:
	var hub: Control = (load(HUB_SCREEN) as PackedScene).instantiate() as Control
	add_child(hub)
	await get_tree().process_frame
	var card: Control = hub.find_child("Card_step4", true, false) as Control
	_check(card != null, "hub has a fourth activity card")
	if card != null:
		var wired: bool = false
		var shows_play: bool = false
		for label: Label in _labels(card):
			if label.text == "PLAY":
				shows_play = true
		_check(shows_play, "fourth card shows the PLAY action")
		for child: Node in card.get_children():
			if child is Button:
				for connection: Dictionary in (child as Button).pressed.get_connections():
					var callback: Callable = connection.get("callable", Callable()) as Callable
					if callback.is_valid() and callback.get_method() == "_open_word_corner_play":
						wired = true
		_check(wired, "fourth card opens the standalone PLAY activity")
	var screen_path: String = str(hub.get_script().get_script_constant_map().get("PLAY_SCENE", ""))
	_check(ResourceLoader.exists(screen_path), "PLAY destination scene exists")
	var overlay: Script = load("res://scripts/gameplay/activity_overlay.gd") as Script
	for key: String in ["HOSTED_SCREENS", "SELF_NAVIGATING_SCREENS"]:
		var listed: Array = overlay.get_script_constant_map().get(key, []) as Array
		_check(listed.has(screen_path), "PLAY is registered in %s" % key)
	hub.queue_free()
	await get_tree().process_frame


func _check_content() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var table: Dictionary = screen.get_script().get_script_constant_map()
	var targets: Array = table.get("TARGETS", []) as Array
	_check(str(targets) == str(TARGETS), "the five target words are exact and ordered")
	_check(str(table.get("SENTENCE", "")) == SENTENCE, "the sentence is exactly 'It is a bag.'")
	var part1: Array = table.get("PART1", []) as Array
	var part2: Array = table.get("PART2", []) as Array
	_check(part1.size() == 10 and part2.size() == 10, "two parts of ten items exist")
	for index: int in mini(part1.size(), 10):
		var row: Dictionary = part1[index]
		var expected: Array = PART1_EXPECTED[index]
		_check(str(row["target"]) == str(expected[0])
			and str(row["choices"]) == str(expected[1]),
			"part 1 item %d has the exact target and choice order" % (index + 1))
	for index: int in mini(part2.size(), 10):
		var row: Dictionary = part2[index]
		var expected: Array = PART2_EXPECTED[index]
		_check(str(row["target"]) == str(expected[0])
			and bool(row["in_sentence"]) == bool(expected[1]),
			"part 2 item %d has the exact target and location" % (index + 1))
	var steps: Array = table.get("INTRO_STEPS", []) as Array
	_check(steps.size() == INTRO_STEPS.size(), "five short introduction steps exist")
	for index: int in mini(steps.size(), INTRO_STEPS.size()):
		_check(str(steps[index]) == str(INTRO_STEPS[index]),
			"introduction step %d matches the client wording" % (index + 1))
	_check(str(table.get("PART2_INSTRUCTION", "")) == PART2_INSTRUCTION,
		"the part 2 instruction is exact")

	var intro: Control = screen.find_child("IntroPanel", true, false) as Control
	_check(intro != null and intro.visible, "the introduction is shown first")
	var seen: String = _collect_text(screen)
	for step_index: int in INTRO_STEPS.size():
		_check(seen.contains(str(INTRO_STEPS[step_index])),
			"introduction shows: %s" % str(INTRO_STEPS[step_index]))
		var step_label: Label = screen.find_child(
			"IntroStep%d" % step_index, true, false) as Label
		_check(step_label != null
			and step_label.get_theme_font_size("font_size") >= 20,
			"introduction step %d uses at least 20px text" % (step_index + 1))
	_check(screen.find_child("StartButton", true, false) != null,
		"START PLAY is visible on the introduction")
	var intro_listen: Button = screen.find_child(
		"IntroListenButton", true, false) as Button
	if Session1Audio.has_intro_welcome():
		_check(intro_listen != null,
			"intro LISTEN button appears when the welcome clip exists")
		if intro_listen != null:
			intro_listen.pressed.emit()
			await get_tree().process_frame
			_check(str(screen.get("last_listen_request")) == "intro_welcome"
				and bool(screen.get("last_listen_ok")),
				"intro LISTEN plays the welcome narration")
	else:
		_check(intro_listen == null,
			"intro LISTEN button stays absent until the welcome clip is recorded")
	_check(screen.find_child("ChoiceRow", true, false) == null,
		"no answer is revealed on the introduction")
	_check(screen.find_child("NextButton", true, false) == null,
		"NEXT is hidden on the introduction")
	_check(screen.find_child("PlayIdentity", true, false) != null,
		"PLAY identity is visible")
	_check(_text_of(screen, "TitleName") == "AWD's",
		"title sign shows the registered learner name (AWD)")
	_check(_text_of(screen, "IntroTitle") == "AWD'S WORD CORNER - PLAY",
		"intro heading shows the registered learner name (AWD)")
	var sign_label: Label3D = screen.find_child("CornerSignText", true, false) as Label3D
	_check(sign_label != null and sign_label.text == "AWD's Word Corner",
		"3D wall sign shows the registered learner name (AWD)")
	_check(screen.find_child("StagePreview", true, false) == null,
		"no gameplay-example preview is shown on the welcome screen")
	await _release(viewport)


## The live 3D HOME contract: the production house + Player3D girl render behind the
## page and the PLAY-only Word Corner props exist; START autoplays the first target
## and REPLAY re-speaks it without scoring.
func _check_3d_presentation() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	for _i: int in 6:
		await get_tree().process_frame
	var backdrop: SubViewportContainer = screen.find_child("RoomBackdrop", true, false) \
		as SubViewportContainer
	_check(backdrop != null and backdrop.size.x > 0.0 and backdrop.size.y > 0.0,
		"3D HOME backdrop fills the screen")
	_check(screen.find_child("HomeRoot", true, false) != null, "production HOME was built")
	_check(screen.find_child("FilipinoHouse", true, false) != null
		or screen.find_child("HomeInteriorZone", true, false) == null,
		"presentation copy is scenery only (no village interior zone)")
	var guide: Player3D = screen.find_child("WordCornerGuide", true, false) as Player3D
	_check(guide != null, "the production Player3D guide (selected character) is present")
	if guide != null:
		_check(guide.visible and not guide.control_enabled and not guide.simulate_physics,
			"the 3D guide is a visible presentation rig")
		var guide_viewport: SubViewport = screen.find_child("RoomBackdropViewport", true, false) \
			as SubViewport
		_check(guide_viewport != null and guide_viewport.is_ancestor_of(guide),
			"the 3D guide lives inside the HOME presentation viewport")
	for prop_name: String in ["CornerSignText", "Bookshelf", "BagPictureFrame", "WordStand_the", "WordStand_a"]:
		_check(screen.find_child(prop_name, true, false) != null,
			"Word Corner prop '%s' exists" % prop_name)
	_check(screen.find_child("GuideFigure", true, false) == null,
		"no 2D guide figure replaces the 3D guide")
	await _start(screen)
	for _i: int in 3:
		await get_tree().process_frame
	var expected_cue: String = "the"
	if Session1Audio.has_tap_prefix() and Session1Audio.has_word("the"):
		expected_cue = "tap_sequence_the"
	elif Session1Audio.has_instruction("tap_the_word", "the"):
		expected_cue = "tap_the_word_the"
	_check(str(screen.get("last_listen_request")) == expected_cue,
		"START autoplays the first target cue")
	_check(screen.find_child("ReplayButton", true, false) == null,
		"REPLAY button is absent from HOME PLAY")
	var listen_again: Button = screen.find_child("ListenButton", true, false) as Button
	_check(listen_again != null, "LISTEN control exists")
	if listen_again != null:
		listen_again.pressed.emit()
		await get_tree().process_frame
		_check(str(screen.get("last_listen_request")) == expected_cue
			and int(screen.get("score")) == 0,
			"LISTEN re-speaks the target cue without scoring")
	var clue_viewport: SubViewport = screen.find_child(
		"ClueViewport", true, false) as SubViewport
	_check(clue_viewport != null
		and clue_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED,
		"3D clue viewport parks after rendering (static picture)")
	await _release(viewport)


func _check_part1() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	await _start(screen)
	_check(_score_text(screen) == "Score: 0 / 20", "initial score is zero")
	for index: int in 10:
		screen.set("item_index", index)
		screen.set("score", 0)
		screen.set("answered", false)
		screen.set("tried", false)
		screen.set("hint_shown", false)
		screen.call("_rebuild")
		await get_tree().process_frame
		var expected: Array = PART1_EXPECTED[index]
		var request: Label = screen.find_child("RequestedWord", true, false) as Label
		_check(request != null and request.text == "Find the word you hear."
			and str(screen.call("_expected_answer")) == str(expected[0]),
			"item %d heading asks for the heard word without printing it" % (index + 1))
		var choices: Array[Button] = _choices(screen)
		_check(choices.size() == 2, "item %d shows exactly two choices" % (index + 1))
		if choices.size() == 2:
			_check(choices[0].text == str((expected[1] as Array)[0])
				and choices[1].text == str((expected[1] as Array)[1]),
				"item %d keeps the supplied choice order" % (index + 1))
		var clue: Control = screen.find_child("PictureClue", true, false) as Control
		var picture_key: String = str(PICTURE_KEYS.get(str(expected[0]), "bag"))
		_check(clue != null and clue.get_meta("picture_key", "") == picture_key,
			"item %d picture hint supports '%s' (%s)" % [index + 1, str(expected[0]), picture_key])
		_check(clue != null and clue is WordClue3D
			and clue.get_meta("model_path", "") ==
				str(PICTURE_MODELS.get(picture_key, "")),
			"item %d shows the 3D clue model for '%s'" % [index + 1, picture_key])
		if picture_key == "bag_here" and clue is WordClue3D:
			var pin: Node3D = (clue as WordClue3D).clue_model.find_child(
				"_Node3D_10", true, false) as Node3D
			_check(pin != null and not pin.visible,
				"item %d bag_here marker pin is hidden in PLAY" % (index + 1))
		var caption: Label = screen.find_child("PictureCaption", true, false) as Label
		_check(caption != null and not _caption_reveals(caption.text),
			"item %d picture caption reveals no target word" % (index + 1))
		_check(_score_text(screen) == "Score: 0 / 20",
			"item %d starts with a zero counter" % (index + 1))
		var listen: Button = screen.find_child("ListenButton", true, false) as Button
		var hint: Button = screen.find_child("HintButton", true, false) as Button
		_check(listen != null and hint != null, "item %d shows LISTEN and HINT" % (index + 1))
		if hint != null:
			hint.pressed.emit()
			await get_tree().process_frame
			var hint_panel: Control = screen.find_child("HintPanel", true, false) as Control
			var hint_text: Label = screen.find_child("HintText", true, false) as Label
			_check(hint_panel != null and hint_panel.visible and hint_text != null,
				"item %d HINT shows guidance" % (index + 1))
			_check(hint_text == null or not hint_text.text.contains(
				str(expected[0]).to_upper()), "item %d HINT does not name the answer" % (index + 1))
			_check(int(screen.get("score")) == 0
				and not (screen.find_child("NextButton", true, false) as Button).visible,
				"item %d HINT neither selects nor reveals" % (index + 1))
			hint.pressed.emit()
			await get_tree().process_frame
		if listen != null:
			listen.pressed.emit()
			await get_tree().process_frame
			var cue: String = str(expected[0])
			var cue_ok: bool = Session1Audio.has_word(cue)
			if Session1Audio.has_tap_prefix() and cue_ok:
				cue = "tap_sequence_" + cue
				cue_ok = true
			elif Session1Audio.has_instruction("tap_the_word", cue):
				cue = "tap_the_word_" + cue
				cue_ok = true
			_check(str(screen.get("last_listen_request")) == cue,
				"item %d LISTEN plays the spoken cue" % (index + 1))
			_check(bool(screen.get("last_listen_ok")) == cue_ok,
				"item %d reports cue audio honestly" % (index + 1))
			_check(int(screen.get("score")) == 0,
				"item %d replay never changes the score" % (index + 1))
			Session1Audio.stop_voice()
			screen.call("_process", 0.0)
			_check(_text_of(screen, "AudioStatus") == "",
				"item %d clears the listening status when audio stops" % (index + 1))
		var wrong: Button = null
		for button: Button in choices:
			if not _same(button.text, str(expected[0])):
				wrong = button
				break
		_check(wrong != null, "item %d has a wrong choice" % (index + 1))
		if wrong != null:
			wrong.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 0, "item %d wrong choice scores nothing" % (index + 1))
			var feedback: Label = screen.find_child("Feedback", true, false) as Label
			_check(feedback != null and feedback.text == "Try again! Listen to the word once more.",
				"item %d shows the retry message" % (index + 1))
			var wrong_style: StyleBoxFlat = wrong.get_theme_stylebox("normal") as StyleBoxFlat
			_check(wrong_style != null and wrong_style.bg_color.r > 0.9
				and wrong_style.bg_color.g < 0.9,
				"item %d marks only the wrong choice pink" % (index + 1))
			_check(not (screen.find_child("NextButton", true, false) as Button).visible,
				"item %d does not show NEXT after a wrong choice" % (index + 1))
			_check(AudioManager.is_voice_playing(),
				"item %d wrong tap replays the target word audio" % (index + 1))
			Session1Audio.stop_voice()
		var right: Button = _find_choice(screen, str(expected[0]), wrong)
		_check(right != null, "item %d has the correct choice visible" % (index + 1))
		if right != null:
			right.pressed.emit()
			await get_tree().process_frame
			# Approved D2 first-try rule: wrong tap came first, so no point.
			_check(int(screen.get("score")) == 0,
				"item %d correct-after-retry scores nothing (first-try rule)" % (index + 1))
			_check(_score_text(screen) == "Score: 0 / 20",
				"item %d visible score unchanged by a retry-correct" % (index + 1))
			var success: Label = screen.find_child("Feedback", true, false) as Label
			_check(success != null and success.text == "Great job! You found '%s'!" % str(expected[0]),
				"item %d shows the word-naming success message" % (index + 1))
			var right_style: StyleBoxFlat = right.get_theme_stylebox("normal") as StyleBoxFlat
			_check(right_style != null and right_style.bg_color.g > 0.9
				and right_style.bg_color.r < 0.9,
				"item %d marks the correct choice green" % (index + 1))
			_check((screen.find_child("NextButton", true, false) as Button).visible,
				"item %d shows NEXT after the correct choice" % (index + 1))
			right.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 0, "item %d duplicate tap scores once" % (index + 1))
			if listen != null:
				listen.pressed.emit()
				await get_tree().process_frame
				_check(int(screen.get("score")) == 0,
					"item %d replay after answering scores once" % (index + 1))
	var missed: Array = screen.get("missed") as Array
	_check(missed.size() == TARGETS.size(), "part 1 records the five distinct missed words once each")
	for word: String in TARGETS:
		var count: int = 0
		for entry: Variant in missed:
			if _same(str(entry), word):
				count += 1
		_check(count == 1, "part 1 records '%s' exactly once" % word)
	_check(screen.find_children("ClueViewport", "SubViewport", true, false).size() == 1,
		"no duplicate clue viewports accumulate across question rebuilds")
	await _release(viewport)


func _check_part2() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	await _start(screen)
	for index: int in 10:
		screen.set("item_index", 10 + index)
		screen.set("score", index)
		screen.set("answered", false)
		screen.set("tried", false)
		(screen.get("missed") as Array).clear()
		screen.call("_rebuild")
		await get_tree().process_frame
		var expected: Array = PART2_EXPECTED[index]
		var request: Label = screen.find_child("RequestedWord", true, false) as Label
		_check(request != null and request.text == "Find the word: %s" % str(expected[0])
			and str(screen.call("_expected_answer")) == str(expected[0]),
			"part 2 item %d heading is 'Find the word: %s' in lowercase" % [
				index + 1, str(expected[0])])
		_check(str(screen.call("_expected_answer")) == str(expected[0]),
			"part 2 item %d answer is the requested target" % (index + 1))
		var clue: Control = screen.find_child("PictureClue", true, false) as Control
		_check(clue != null and clue is WordClue3D
			and clue.get_meta("model_path", "") ==
				str(PICTURE_MODELS.get("bag", "")),
			"part 2 item %d shows the 3D blue backpack clue" % (index + 1))
		_check(clue != null and clue.get_meta("picture_key", "") == "bag",
			"part 2 item %d keeps the fixed-sentence bag picture" % (index + 1))
		var caption2: Label = screen.find_child("PictureCaption", true, false) as Label
		_check(caption2 != null and not _caption_reveals(caption2.text),
			"part 2 item %d picture caption reveals no target word" % (index + 1))
		var in_sentence: bool = bool(expected[1])
		var listen: Button = screen.find_child("ListenButton", true, false) as Button
		if listen != null:
			listen.pressed.emit()
			await get_tree().process_frame
			if in_sentence:
				var cue_a: String = SENTENCE
				var cue_a_ok: bool = Session1Audio.has_sentence(SENTENCE)
				if Session1Audio.has_find_in_sentence(str(expected[0])):
					cue_a = "find_in_sentence_" + str(expected[0])
					cue_a_ok = true
				elif Session1Audio.has_find_prefix() and Session1Audio.has_word(str(expected[0])):
					cue_a = "find_sequence_" + str(expected[0])
					cue_a_ok = true
				elif Session1Audio.has_instruction("find_the_word", str(expected[0])):
					cue_a = "find_the_word_" + str(expected[0])
					cue_a_ok = true
				_check(str(screen.get("last_listen_request")) == cue_a,
					"part 2 item %d plays the find cue then the sentence" % (index + 1))
				_check(bool(screen.get("last_listen_ok")) == cue_a_ok,
					"part 2 item %d reports sentence audio honestly" % (index + 1))
			else:
				var cue2: String = str(expected[0])
				var cue2_ok: bool = Session1Audio.has_word(cue2)
				if Session1Audio.has_find_in_sentence(cue2):
					cue2 = "find_in_sentence_" + cue2
					cue2_ok = true
				elif Session1Audio.has_find_prefix() and Session1Audio.has_word(cue2):
					cue2 = "find_sequence_" + cue2
					cue2_ok = true
				elif Session1Audio.has_instruction("find_the_word", cue2):
					cue2 = "find_the_word_" + cue2
					cue2_ok = true
				_check(str(screen.get("last_listen_request")) == cue2,
					"part 2 item %d speaks the absent target word" % (index + 1))
				_check(bool(screen.get("last_listen_ok")) == cue2_ok,
					"part 2 item %d reports target audio honestly" % (index + 1))
			Session1Audio.stop_voice()
			screen.call("_process", 0.0)
			_check(_text_of(screen, "AudioStatus") == "",
				"part 2 item %d clears the listening status when audio stops" % (index + 1))
		var sentence_row: Control = screen.find_child("SentenceWordRow", true, false) as Control
		var sentence_text: Label = screen.find_child("SentenceText", true, false) as Label
		var plain_sentence_ok: bool = (sentence_text != null and sentence_text.text == SENTENCE)
		if in_sentence:
			_check(sentence_row != null and _choices(screen).size() >= 4,
				"part 2 item %d offers the sentence words" % (index + 1))
			_check(screen.find_child("AbsentDirection", true, false) == null,
				"part 2 item %d keeps the word inside the sentence" % (index + 1))
		else:
			_check(plain_sentence_ok, "part 2 item %d keeps the exact sentence text" % (index + 1))
			var direction: Label = screen.find_child("AbsentDirection", true, false) as Label
			_check(direction != null and direction.text == ABSENT_DIRECTION,
				"part 2 item %d directs the learner to the word cards" % (index + 1))
			_check(screen.find_child("WordCardRow", true, false) != null,
				"part 2 item %d shows the separate word cards" % (index + 1))
			var absent_choices: Array[Button] = _choices(screen)
			var expected_distractor: String = "a" if str(expected[0]) == "the" else "it"
			_check(absent_choices.size() == 2
				and absent_choices[0].text == str(expected[0])
				and absent_choices[1].text == expected_distractor,
				"part 2 item %d offers exactly the '%s' / '%s' card pair" % [
					index + 1, str(expected[0]), expected_distractor])
		# The sentence must never be silently rewritten to contain 'the' or 'to'.
		_check(not _collect_text(screen).contains("The bag is here."),
			"part 2 item %d never changes the supplied sentence" % (index + 1))
		var wrong: Button = null
		for button: Button in _choices(screen):
			if not _same(button.text, str(expected[0])):
				wrong = button
				break
		if wrong != null:
			wrong.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == index,
				"part 2 item %d wrong choice scores nothing" % (index + 1))
			var missed: Array = screen.get("missed") as Array
			_check(missed.size() == 1 and _same(str(missed[0]), str(expected[0])),
				"part 2 item %d records the missed target once" % (index + 1))
			_check(AudioManager.is_voice_playing(),
				"part 2 item %d wrong tap replays the sentence audio" % (index + 1))
			Session1Audio.stop_voice()
		var right: Button = _find_choice(screen, str(expected[0]), wrong)
		_check(right != null, "part 2 item %d exposes the correct location" % (index + 1))
		if right != null:
			right.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == index,
				"part 2 item %d correct-after-retry scores nothing (first-try rule)" % (index + 1))
			_check(_score_text(screen) == "Score: %d / 20" % index,
				"part 2 item %d visible score unchanged by a retry-correct" % (index + 1))
			_check((screen.find_child("NextButton", true, false) as Button).visible,
				"part 2 item %d offers NEXT after success" % (index + 1))
			if listen != null:
				listen.pressed.emit()
				await get_tree().process_frame
				_check(int(screen.get("score")) == index,
					"part 2 item %d replay after answering scores once" % (index + 1))
	await _release(viewport)


func _check_completion() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	await _start(screen)
	screen.set("item_index", 19)
	screen.set("score", 19)
	screen.set("completed_items", 19)
	screen.set("first_attempt_errors", 0)
	(screen.get("missed") as Array).clear()
	screen.call("_rebuild")
	await get_tree().process_frame
	var right: Button = _find_choice(screen, "to")
	_check(right != null, "final item exposes the word 'to' on the word cards")
	if right != null:
		right.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("score")) == 20, "final item raises the score to 20")
	var next: Button = screen.find_child("NextButton", true, false) as Button
	if next != null:
		next.pressed.emit()
		await get_tree().process_frame
	_check(bool(screen.get("completed")), "completion state is reached")
	var panel: Control = screen.find_child("CompletionPanel", true, false) as Control
	_check(panel != null and panel.visible, "completion panel is shown")
	_check(_text_of(screen, "CompletionActivity") == "Activity: Home Word Hunt",
		"completion names the activity")
	_check(_text_of(screen, "CompletionLearner") == "Learner: AWD",
		"completion shows the registered learner name")
	_check(_text_of(screen, "CompletionFirstTry") == "First-attempt correct: 20 / 20",
		"perfect run shows 20/20 first-attempt correct")
	_check(_text_of(screen, "CompletionSummary") ==
		"Completed: 20 / 20 · Incorrect first attempts: 0 · Accuracy: 100%",
		"perfect run shows completed/errors/accuracy summary")
	_check(_text_of(screen, "CompletionMessage") ==
		"Perfect! You found every word on the first try!",
		"perfect run shows the perfect-run celebration")
	_check(_text_of(screen, "CompletionStars") == "Progression Stars: 3 / 3",
		"completion shows progression stars separately from the activity score")
	var review: Label = screen.find_child("MissedReview", true, false) as Label
	_check(review != null and review.text.contains("Words to Practice: 0")
		and review.text.contains("(none)"),
		"perfect run lists no words to practice")
	var saved: Dictionary = GameState.home_word_corner.get("step4_play", {}) as Dictionary
	_check(bool(saved.get("completed", false)) and int(saved.get("correct", 0)) == 20
		and (saved.get("missed", []) as Array).size() == 0,
		"Activity 4 saves its own completion record")
	for other: String in ["step1", "step2", "step3", "step4"]:
		_check(not (GameState.home_word_corner as Dictionary).has(other),
			"Activity 4 does not overwrite '%s'" % other)
	var attempts_before: int = GameState.attempts_for("home")
	screen.call("_finish")
	await get_tree().process_frame
	_check(GameState.attempts_for("home") == attempts_before,
		"repeated completion does not record another attempt")

	# Weaker replay (approved D2+D7): PRACTICE AGAIN, then a wrong-first final
	# item scoring 5 in-memory. Stored best (20) and competency are preserved;
	# exactly one more attempt is recorded.
	var again: Button = screen.find_child("PracticeAgainButton", true, false) as Button
	_check(again != null, "PRACTICE AGAIN is offered after completion")
	if again != null:
		again.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("completed_items")) == 0
		and int(screen.get("first_attempt_errors")) == 0,
		"PRACTICE AGAIN resets completed/error counters")
	screen.set("item_index", 19)
	screen.set("score", 5)
	screen.set("completed_items", 19)
	screen.set("first_attempt_errors", 14)
	screen.set("answered", false)
	screen.set("tried", false)
	(screen.get("missed") as Array).clear()
	for word: String in ["the", "a", "to", "is", "it"]:
		(screen.get("missed") as Array).append(word)
	screen.call("_rebuild")
	await get_tree().process_frame
	var weak_wrong: Button = _find_choice(screen, "it")
	if weak_wrong != null:
		weak_wrong.pressed.emit()
		await get_tree().process_frame
	var weak_right: Button = _find_choice(screen, "to", weak_wrong)
	if weak_right != null:
		weak_right.pressed.emit()
	await get_tree().process_frame
	_check(int(screen.get("score")) == 5,
		"weaker replay retry-correct earns no first-try point")
	var weak_next: Button = screen.find_child("NextButton", true, false) as Button
	if weak_next != null:
		weak_next.pressed.emit()
	await get_tree().process_frame
	var saved_weak: Dictionary = GameState.home_word_corner.get("step4_play", {}) as Dictionary
	_check(int(saved_weak.get("correct", -1)) == 20
		and int(saved_weak.get("attempts", -1)) == 2,
		"weaker replay preserves best 20 and counts one more attempt (%s)" % str(saved_weak))
	_check(GameState.best_correct("home") == 20 and GameState.best_stars("home") == 3,
		"weaker replay preserves session best and stars")
	_check(GameState.attempts_for("home") == attempts_before + 1,
		"weaker replay increments session attempts exactly once")
	_check(_text_of(screen, "CompletionFirstTry") == "First-attempt correct: 5 / 20",
		"weaker replay shows 5/20 first-attempt correct (not completed)")
	_check(_text_of(screen, "CompletionSummary") ==
		"Completed: 20 / 20 · Incorrect first attempts: 15 · Accuracy: 25%",
		"weaker replay shows completed/errors/accuracy summary")
	_check(_text_of(screen, "CompletionMessage").contains("needed retries"),
		"weaker replay keeps the retries encouragement")

	var back: Button = screen.find_child("BackToHub", true, false) as Button
	if back != null:
		back.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("home_press_count")) >= 1, "completion BACK returns toward the hub")
	await _release(viewport)


func _check_layout(size: Vector2) -> void:
	var built: Array = await _build(size)
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var tag: String = "%dx%d" % [int(size.x), int(size.y)]
	var landscape: bool = size.x > size.y
	var scroll: ScrollContainer = screen.find_child("PageScroll", true, false) as ScrollContainer
	if landscape:
		_check(scroll != null and scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED,
			"%s: landscape PLAY never needs vertical scrolling" % tag)
	else:
		_check(scroll != null and scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_AUTO,
			"%s: portrait keeps the scroll fallback" % tag)
	var intro: Control = screen.find_child("IntroPanel", true, false) as Control
	_check(intro != null and intro.size.x > 0.0 and intro.size.y > 0.0,
		"%s: introduction is laid out" % tag)
	if landscape and intro != null:
		_check(_rect_inside(intro.get_global_rect(), Rect2(Vector2.ZERO, size)),
			"%s: introduction fits the landscape viewport" % tag)
	var start: Button = screen.find_child("StartButton", true, false) as Button
	_check(start != null and start.size.x >= 88.0 and start.size.y >= 88.0,
		"%s: START is tappable" % tag)
	await _start(screen)
	var activity: Control = screen.find_child("ActivityPanel", true, false) as Control
	var picture: Control = screen.find_child("PicturePanel", true, false) as Control
	var listen: Button = screen.find_child("ListenButton", true, false) as Button
	var hint: Button = screen.find_child("HintButton", true, false) as Button
	var home: Button = screen.find_child("HomeButton", true, false) as Button
	_check(activity != null and picture != null and listen != null and hint != null and home != null,
		"%s: all essential controls exist" % tag)
	for control: Control in [listen, hint, home]:
		if control != null:
			_check(control.size.x >= 88.0 and control.size.y >= 88.0,
				"%s: %s is tappable" % [tag, control.name])
	if hint != null:
		var hint_style: StyleBoxFlat = hint.get_theme_stylebox("normal") as StyleBoxFlat
		_check(hint_style != null and hint_style.bg_color.r > 0.9
			and hint_style.bg_color.b < 0.9, "%s: HINT uses high-contrast gold" % tag)
	for button: Button in _choices(screen):
		_check(button.size.x >= 88.0 and button.size.y >= 88.0,
			"%s: choice '%s' is tappable" % [tag, button.text])
		if landscape:
			_check(_rect_inside(button.get_global_rect(), Rect2(Vector2.ZERO, size)),
				"%s: choice '%s' is on screen" % [tag, button.text])
	if landscape and activity != null:
		_check(_rect_inside(activity.get_global_rect(), Rect2(Vector2.ZERO, size)),
			"%s: activity panel fits the landscape viewport" % tag)

	# State changes must not move the surrounding layout.
	var activity_rect: Rect2 = _rect_of(screen, "ActivityPanel")
	var picture_rect: Rect2 = _rect_of(screen, "PicturePanel")
	var action_rect: Rect2 = _rect_of(screen, "ActionRegion")
	var bubble_rect: Rect2 = _rect_of(screen, "WelcomeBubble")
	var choice_rect: Rect2 = _rect_of(screen, "ChoiceRow")
	if landscape and bubble_rect != Rect2():
		_check(_rect_inside(bubble_rect, Rect2(Vector2.ZERO, size)),
			"%s: guide bubble stays inside the landscape screen" % tag)
	var bubble_text: Label = screen.find_child("WelcomeText", true, false) as Label
	if bubble_text != null and bubble_rect != Rect2():
		_check(_rect_inside(bubble_text.get_global_rect(), bubble_rect),
			"%s: guide message is centred inside its fixed bubble" % tag)

	if hint != null:
		hint.pressed.emit()
		await get_tree().process_frame
		_check(_rect_of(screen, "ActivityPanel") == activity_rect
			and _rect_of(screen, "ChoiceRow") == choice_rect
			and _rect_of(screen, "ActionRegion") == action_rect,
			"%s: showing the hint does not move the activity or choices" % tag)
		hint.pressed.emit()
		await get_tree().process_frame
		_check(_rect_of(screen, "ActivityPanel") == activity_rect,
			"%s: hiding the hint restores the same layout" % tag)
	var wrong: Button = null
	for button: Button in _choices(screen):
		if not _same(button.text, str(PART1_EXPECTED[0][0])):
			wrong = button
			break
	if wrong != null:
		wrong.pressed.emit()
		await get_tree().process_frame
		_check(_rect_of(screen, "ActivityPanel") == activity_rect
			and _rect_of(screen, "PicturePanel") == picture_rect
			and _rect_of(screen, "ActionRegion") == action_rect
			and _rect_of(screen, "WelcomeBubble") == bubble_rect,
			"%s: wrong feedback does not move the layout or guide bubble" % tag)
	var right: Button = _find_choice(screen, str(PART1_EXPECTED[0][0]), wrong)
	if right != null:
		right.pressed.emit()
		await get_tree().process_frame
		_check(_rect_of(screen, "ActivityPanel") == activity_rect
			and _rect_of(screen, "PicturePanel") == picture_rect
			and _rect_of(screen, "ActionRegion") == action_rect
			and _rect_of(screen, "WelcomeBubble") == bubble_rect,
			"%s: correct feedback does not move the layout or guide bubble" % tag)
		var next: Button = screen.find_child("NextButton", true, false) as Button
		_check(next != null and next.visible, "%s: NEXT is visible after success" % tag)
		if next != null and landscape:
			_check(_rect_inside(next.get_global_rect(), Rect2(Vector2.ZERO, size)),
				"%s: NEXT is on screen" % tag)

	# Both part 2 layouts must fit without scrolling.
	for idx: int in [3, 0]:
		screen.set("item_index", 10 + idx)
		screen.set("answered", false)
		screen.call("_rebuild")
		await get_tree().process_frame
		var sentence: Control = (screen.find_child("SentenceWordRow", true, false) as Control)
		if sentence == null:
			sentence = screen.find_child("WordCardRow", true, false) as Control
		_check(sentence != null, "%s: part 2 item %d has a visible answer area" % [tag, idx + 1])
		if sentence != null and landscape:
			_check(_rect_inside(sentence.get_global_rect(), Rect2(Vector2.ZERO, size)),
				"%s: part 2 item %d answer area is on screen" % [tag, idx + 1])

	# The completion/review state must fit too, without a scroll view.
	screen.set("item_index", 19)
	screen.set("score", 19)
	screen.call("_rebuild")
	await get_tree().process_frame
	var final_choice: Button = _find_choice(screen, "to")
	if final_choice != null:
		final_choice.pressed.emit()
		await get_tree().process_frame
	var finish_next: Button = screen.find_child("NextButton", true, false) as Button
	if finish_next != null:
		finish_next.pressed.emit()
		await get_tree().process_frame
	var completion_panel: Control = screen.find_child("CompletionPanel", true, false) as Control
	_check(completion_panel != null and completion_panel.visible,
		"%s: completion panel is shown" % tag)
	if landscape and completion_panel != null:
		_check(_rect_inside(completion_panel.get_global_rect(), Rect2(Vector2.ZERO, size)),
			"%s: completion panel fits the landscape viewport" % tag)
	await _release(viewport)


## L2 results values: a run with two first-attempt errors must read 18/20
## first-attempt correct, 20/20 completed, 2 incorrect, 90% - never conflated.
func _check_results_values() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	await _start(screen)
	screen.set("score", 18)
	screen.set("completed_items", 20)
	screen.set("first_attempt_errors", 2)
	screen.set("completed", true)
	(screen.get("missed") as Array).clear()
	(screen.get("missed") as Array).append("the")
	(screen.get("missed") as Array).append("it")
	screen.call("_rebuild")
	await get_tree().process_frame
	_check(_text_of(screen, "CompletionActivity") == "Activity: Home Word Hunt",
		"results name the activity")
	_check(_text_of(screen, "CompletionLearner") == "Learner: AWD",
		"results show the active learner name")
	_check(_text_of(screen, "CompletionFirstTry") == "First-attempt correct: 18 / 20",
		"results show 18/20 first-attempt correct")
	_check(_text_of(screen, "CompletionSummary") ==
		"Completed: 20 / 20 · Incorrect first attempts: 2 · Accuracy: 90%",
		"results show completed/errors/accuracy summary (18-range run)")
	_check(_text_of(screen, "CompletionMessage").contains("needed retries"),
		"two-error run keeps the retries encouragement")
	var review_button: Button = screen.find_child("ReviewButton", true, false) as Button
	_check(review_button != null, "REVIEW button exists on the results screen")
	if review_button != null:
		review_button.pressed.emit()
		await get_tree().process_frame
		_check(screen.find_child("CompletionReviewPanel", true, false) != null,
			"REVIEW opens the missed-word review")
		_check(screen.find_child("ReviewWord_the", true, false) != null
			and screen.find_child("ReviewWord_it", true, false) != null,
			"review shows speaker buttons for the and it")
		var back_results: Button = screen.find_child(
			"BackToResultsButton", true, false) as Button
		_check(back_results != null, "review has BACK TO RESULTS")
		if back_results != null:
			back_results.pressed.emit()
			await get_tree().process_frame
			_check(screen.find_child("CompletionPanel", true, false) != null,
				"BACK TO RESULTS returns to the results screen")
	await _release(viewport)


## L1 learner name: two synthetic profiles, an in-place profile switch, and the
## neutral fallback. Restores the suite profile (AWD) afterwards.
func _check_learner_names() -> void:
	GameState.set_profile("Ana", "girl")
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	await get_tree().process_frame
	var sign_ana: Label3D = screen.find_child("CornerSignText", true, false) as Label3D
	_check(sign_ana != null and sign_ana.text == "Ana's Word Corner",
		"3D wall sign shows Ana")
	_check(_text_of(screen, "TitleName") == "Ana's", "title sign shows Ana")
	_check(_text_of(screen, "PlayerTitle") == "Ana's Word Corner",
		"hidden title carries Ana's Word Corner")
	_check(_text_of(screen, "IntroTitle") == "ANA'S WORD CORNER - PLAY",
		"intro heading shows Ana")
	GameState.set_profile("Jose", "boy")
	screen.call("_rebuild")
	await get_tree().process_frame
	var sign_jose: Label3D = screen.find_child("CornerSignText", true, false) as Label3D
	_check(sign_jose != null and sign_jose.text == "Jose's Word Corner",
		"profile switch updates the 3D wall sign to Jose")
	_check(_text_of(screen, "TitleName") == "Jose's",
		"profile switch updates the title sign to Jose")
	_check(_text_of(screen, "IntroTitle") == "JOSE'S WORD CORNER - PLAY",
		"profile switch updates the intro heading to Jose")
	await _start(screen)
	screen.set("completed", true)
	screen.call("_rebuild")
	await get_tree().process_frame
	_check(_text_of(screen, "CompletionTitle") == "Jose's Word Corner Complete!",
		"completion heading shows Jose")
	_check(_text_of(screen, "CompletionLearner") == "Learner: Jose",
		"completion learner line shows Jose")
	GameState.player_name = ""
	screen.call("_rebuild")
	await get_tree().process_frame
	var sign_fallback: Label3D = screen.find_child("CornerSignText", true, false) as Label3D
	_check(sign_fallback != null and sign_fallback.text == "Learner's Word Corner",
		"empty profile name falls back to Learner on the 3D sign")
	GameState.set_profile("AWD", "boy")
	await _release(viewport)


## Audio asset inventory: the Joanna word/sentence clips PLAY depends on must
## exist. Instruction clips (tap_the_word_* / find_the_word_*) are Phase 2 required
## assets that do not exist yet - availability is printed honestly, and the cue
## checks elsewhere assert the exact behaviour both with and without them.
func _check_audio_assets() -> void:
	for word: String in TARGETS:
		_check(Session1Audio.has_word(word), "Joanna word clip exists for '%s'" % word)
	_check(Session1Audio.has_sentence(SENTENCE),
		"Joanna sentence clip exists for the Part 2 sentence")
	var availability: String = "AUDIO ASSETS instruction clips:"
	for word: String in TARGETS:
		availability += " tap:%s=%s find:%s=%s" % [word,
			str(Session1Audio.has_instruction("tap_the_word", word)), word,
			str(Session1Audio.has_instruction("find_the_word", word))]
	print(availability)
	print("AUDIO ASSETS intro_welcome present:", Session1Audio.has_intro_welcome())
	for word: String in TARGETS:
		_check(Session1Audio.has_find_in_sentence(word),
			"complete find-in-sentence clip exists for '%s'" % word)


## L3: interactive missed-word review + missed-only practice. Practice must
## never touch the original score, counters, attempts, or saved record.
func _check_review_practice() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	await _start(screen)
	screen.set("score", 18)
	screen.set("completed_items", 20)
	screen.set("first_attempt_errors", 2)
	screen.set("completed", true)
	(screen.get("missed") as Array).clear()
	(screen.get("missed") as Array).append("the")
	(screen.get("missed") as Array).append("it")
	screen.call("_rebuild")
	await get_tree().process_frame
	var saved_before: String = str(GameState.home_word_corner)
	var attempts_before: int = GameState.attempts_for("home")
	var review_button: Button = screen.find_child("ReviewButton", true, false) as Button
	_check(review_button != null, "results REVIEW button exists")
	if review_button != null:
		review_button.pressed.emit()
		await get_tree().process_frame
	_check(screen.find_child("ReviewCard_the", true, false) != null
		and screen.find_child("ReviewCard_it", true, false) != null,
		"review shows word cards for the missed words")
	var speaker: Button = screen.find_child("ReviewWord_the", true, false) as Button
	_check(speaker != null, "review word 'the' has a speaker button")
	if speaker != null:
		speaker.pressed.emit()
		await get_tree().process_frame
		_check(str(screen.get("last_listen_request")) == "the"
			and bool(screen.get("last_listen_ok")) == Session1Audio.has_word("the"),
			"speaker plays the Joanna pronunciation of 'the'")
		speaker.pressed.emit()
		await get_tree().process_frame
		_check(str(screen.get("last_listen_request")) == "the",
			"speaker replays the same pronunciation")
		Session1Audio.stop_voice()
	(screen.get("missed") as Array).clear()
	(screen.get("missed") as Array).append("to")
	screen.call("_rebuild")
	await get_tree().process_frame
	_check(screen.find_child("ReviewWord_to", true, false) != null
		and screen.find_child("ReviewWord_the", true, false) == null,
		"one-missed review shows only that word")
	(screen.get("missed") as Array).clear()
	(screen.get("missed") as Array).append("the")
	(screen.get("missed") as Array).append("it")
	screen.call("_rebuild")
	await get_tree().process_frame
	var practice_button: Button = screen.find_child(
		"PracticeMissedButton", true, false) as Button
	_check(practice_button != null, "review offers PRACTICE MISSED WORDS")
	if practice_button != null:
		practice_button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(screen.find_child("MissedPracticePanel", true, false) != null,
		"missed-only practice opens")
	_check(_text_of(screen, "PracticeProgress") == "Practice word 1 of 2",
		"practice contains only the missed words (1 of 2)")
	var practice_choices: Array[Button] = _choices(screen)
	_check(practice_choices.size() == 2, "practice item offers exactly two choices")
	var wrong_p: Button = null
	for entry: Button in practice_choices:
		if not _same(entry.text, "the"):
			wrong_p = entry
			break
	_check(wrong_p != null, "practice item 1 has a wrong choice")
	if wrong_p != null:
		wrong_p.pressed.emit()
		await get_tree().process_frame
		_check(_text_of(screen, "PracticeFeedback") ==
			"Try again! Listen to the word once more.",
			"practice wrong answer gives retry feedback")
		_check(int(screen.get("score")) == 18,
			"practice wrong answer leaves the original score unchanged")
	var right_p: Button = _find_choice(screen, "the", wrong_p)
	_check(right_p != null, "practice item 1 target 'the' is present")
	if right_p != null:
		right_p.pressed.emit()
		await get_tree().process_frame
	var practice_next: Button = screen.find_child(
		"PracticeNextButton", true, false) as Button
	_check(practice_next != null and practice_next.visible,
		"practice NEXT appears after a correct answer")
	if practice_next != null:
		practice_next.pressed.emit()
		await get_tree().process_frame
	_check(_text_of(screen, "PracticeProgress") == "Practice word 2 of 2",
		"practice advances to the second missed word")
	var right2: Button = _find_choice(screen, "it")
	_check(right2 != null, "practice item 2 target 'it' is present")
	if right2 != null:
		right2.pressed.emit()
		await get_tree().process_frame
	practice_next = screen.find_child("PracticeNextButton", true, false) as Button
	if practice_next != null:
		practice_next.pressed.emit()
		await get_tree().process_frame
	_check(screen.find_child("PracticeDoneTitle", true, false) != null
		and _text_of(screen, "PracticeDoneMessage").contains("finished practising"),
		"practice completion message shows")
	_check(int(screen.get("score")) == 18 and int(screen.get("completed_items")) == 20
		and int(screen.get("first_attempt_errors")) == 2,
		"practice leaves the original counters unchanged")
	_check(GameState.attempts_for("home") == attempts_before
		and str(GameState.home_word_corner) == saved_before,
		"practice does not overwrite the saved attempt or step4_play record")
	var back_results: Button = screen.find_child(
		"BackToResultsButton", true, false) as Button
	_check(back_results != null, "practice completion offers BACK TO RESULTS")
	if back_results != null:
		back_results.pressed.emit()
		await get_tree().process_frame
		_check(screen.find_child("CompletionPanel", true, false) != null
			and _text_of(screen, "CompletionFirstTry") == "First-attempt correct: 18 / 20",
			"BACK TO RESULTS restores the original results")
	(screen.get("missed") as Array).clear()
	screen.call("_rebuild")
	await get_tree().process_frame
	var review_again: Button = screen.find_child("ReviewButton", true, false) as Button
	if review_again != null:
		review_again.pressed.emit()
		await get_tree().process_frame
	_check(screen.find_child("ReviewEmpty", true, false) != null,
		"perfect run review shows the no-words-to-practice message")
	_check(screen.find_child("PracticeMissedButton", true, false) == null,
		"perfect run offers no empty practice")
	_check(screen.find_child("ReviewWord_the", true, false) == null,
		"perfect run shows no word cards")
	await _release(viewport)


# ---------- helpers ----------

## True when any whole word of the caption is one of the five target words.
func _caption_reveals(text: String) -> bool:
	for raw: String in text.to_lower().split(" "):
		var token: String = raw.strip_edges().trim_suffix(".").trim_suffix(",")
		for target: String in TARGETS:
			if token == target:
				return true
	return false


func _choice_buttons(node: Node) -> Array[Button]:
	var out: Array[Button] = []
	for child: Node in node.get_children():
		if child is Button:
			out.append(child as Button)
		out.append_array(_choice_buttons(child))
	return out


func _choices(screen: Control) -> Array[Button]:
	var out: Array[Button] = []
	for button: Button in _choice_buttons(screen):
		if button.name.begins_with("Choice_"):
			out.append(button)
	return out


func _find_choice(screen: Control, text: String, exclude: Button = null) -> Button:
	for button: Button in _choices(screen):
		if button != exclude and _same(button.text, text):
			return button
	return null


func _labels(node: Node) -> Array[Label]:
	var out: Array[Label] = []
	for child: Node in node.get_children():
		if child is Label:
			out.append(child as Label)
		out.append_array(_labels(child))
	return out


func _collect_text(node: Node) -> String:
	var out: String = ""
	if node is Label:
		out += str((node as Label).text) + "\n"
	elif node is Button:
		out += str((node as Button).text) + "\n"
	for child: Node in node.get_children():
		out += _collect_text(child)
	return out


func _text_of(screen: Control, node_name: String) -> String:
	var label: Label = screen.find_child(node_name, true, false) as Label
	return label.text if label != null else "<missing>"


func _score_text(screen: Control) -> String:
	return _text_of(screen, "ScoreCount")


func _rect_of(screen: Control, node_name: String) -> Rect2:
	var node: Control = screen.find_child(node_name, true, false) as Control
	return node.get_global_rect() if node != null else Rect2()


func _rect_inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x - 1.0 \
		and inner.position.y >= outer.position.y - 1.0 \
		and inner.end.x <= outer.end.x + 1.0 \
		and inner.end.y <= outer.end.y + 1.0


func _same(left: String, right: String) -> bool:
	return left.strip_edges().to_lower() == right.strip_edges().to_lower()


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
		return
	_failures += 1
	print("   FAIL %s" % message)

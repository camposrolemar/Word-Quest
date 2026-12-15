extends Node
## Headless regression checks for SESSION 8 SCHOOL / Activity 2 - EXPLORE:
## Maglambing Word Quest Final Challenge — Find the Word.
##
## Verifies: the deterministic 20-question sequence built from the ten
## authored Day 8 step2 items (pass 1 verbatim choice sets re-slotted on an
## A/B/C rotation, pass 2 cyclic-successor distractors; A7/B7/C6 balance, no
## duplicates, one correct answer each); Zira-only audio for all ten words
## (autoplay once per question, speaker replay purity, stream identity);
## wrong taps lock only that card, never reveal/speak the answer, and allow
## retry; correct taps score first-attempt only, hold, then auto-advance;
## missed-word practice after the main 20 (answer rotated +1 slot, one pass,
## main record written once at main completion and never duplicated);
## completion recording ("school","step2",first_attempt_correct,20,missed)
## with no stars, no mission completion and no premature final badge;
## Practice Again reset; the real SchoolCampus presentation + guide +
## classmates; and responsive fit. The generic entry_view step2 renderer is
## untouched and remains reachable for existing harnesses.

const SCREEN_SCENE: String = "res://scenes/ui/SchoolWordExplore.tscn"
const TOTAL: int = 20

const TARGET_WORDS: Array[String] = ["I", "a", "the", "we", "can", "help", "said", "they", "is", "it"]

## Authored Day 8 step2 choice sets, verbatim (day_8_school.json:95-104).
const AUTHORED_SETS: Array = [
	["I", "it", "a"],
	["a", "the", "is"],
	["the", "we", "a"],
	["we", "can", "they"],
	["can", "help", "we"],
	["help", "said", "can"],
	["said", "they", "help"],
	["they", "it", "said"],
	["is", "a", "it"],
	["it", "I", "the"],
]

var _errors: Array[String] = []


func _ready() -> void:
	ActivityReviewMode.set_test_override(false)
	SchoolWordExplore.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")
	await get_tree().process_frame

	_test_route_wiring()
	await _test_content_and_questions()
	await _test_word_vignettes()
	await _test_journey_board()
	await _test_question_flow()
	await _test_finish_practice_and_save()
	await _test_replay_reset()
	await _test_audio_unavailable()
	await _test_responsive()

	SchoolWordExplore.suppress_navigation = false
	ActivityReviewMode.clear_test_override()
	if _errors.is_empty():
		print("RESULT: PASS - School Explore finds all ten words in one female voice with missed-word practice.")
		get_tree().quit(0)
	else:
		for err: String in _errors:
			print("   FAIL %s" % err)
		print("RESULT: FAIL - %d School Explore error(s)." % _errors.size())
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


func _test_route_wiring() -> void:
	_check(ActivityOverlay3D.HOSTED_SCREENS.has(SCREEN_SCENE), "School Explore registered in HOSTED_SCREENS")
	_check(ActivityOverlay3D.SELF_NAVIGATING_SCREENS.has(SCREEN_SCENE), "School Explore registered in SELF_NAVIGATING_SCREENS")
	var session: Node = load("res://scenes/ui/WordTrailSession.tscn").instantiate()
	_check(session.has_method("_open_school_explore"), "WordTrailSession has school step2 route method")
	_check(str(session.get("SCHOOL_EXPLORE_SCENE")) == SCREEN_SCENE, "WordTrailSession SCHOOL_EXPLORE_SCENE points at the new screen")
	session.free()


func _make_screen() -> Control:
	var screen: Control = load(SCREEN_SCENE).instantiate() as Control
	add_child(screen)
	screen.set("correct_hold_seconds", 0.05)
	for _i: int in 8:
		await get_tree().process_frame
	return screen


func _free_screen(screen: Control) -> void:
	if screen != null and is_instance_valid(screen):
		screen.queue_free()
		for _i: int in 3:
			await get_tree().process_frame


func _click_named(screen: Node, node_name: String) -> bool:
	var button: Button = screen.find_child(node_name, true, false) as Button
	if button == null:
		return false
	button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	return true


func _voice_stream() -> AudioStream:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am == null:
		return null
	var player: Node = am.get_node_or_null("VoicePlayer")
	if player is AudioStreamPlayer:
		return (player as AudioStreamPlayer).stream
	return null


## Phase 5 SFX spy: the SFX pool players (bus "SFX") keep their assigned
## stream after playback, so stream identity proves a sound was triggered.
func _sfx_players() -> Array[AudioStreamPlayer]:
	var am: Node = get_node_or_null("/root/AudioManager")
	var players: Array[AudioStreamPlayer] = []
	if am == null:
		return players
	for child: Node in am.get_children():
		var player: AudioStreamPlayer = child as AudioStreamPlayer
		if player != null and player.bus == &"SFX":
			players.append(player)
	return players


func _clear_sfx_voices() -> void:
	AudioManager.stop_all_sfx()
	for player: AudioStreamPlayer in _sfx_players():
		player.stream = null


func _sfx_has_stream(key: String) -> bool:
	var target: AudioStream = Session1Audio.sfx_stream(key)
	if target == null:
		return false
	for player: AudioStreamPlayer in _sfx_players():
		if player.stream == target:
			return true
	return false


func _sfx_snapshot() -> Array:
	var snap: Array = []
	for player: AudioStreamPlayer in _sfx_players():
		snap.append(player.stream.get_instance_id() if player.stream != null else 0)
	return snap


func _reset_player() -> void:
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")


func _seed_journey_to_farm() -> void:
	for location_id: String in ["home", "road", "church", "sari_sari_store", "farm"]:
		GameState.record_attempt(location_id, 20, 20)


func _question(screen: Node) -> Dictionary:
	return screen.call("current_question") as Dictionary


func _answer_slot(screen: Node) -> int:
	return int(_question(screen).get("answer_index", -1))


func _wrong_slot(screen: Node) -> int:
	var answer: int = _answer_slot(screen)
	return (answer + 1) % 3


func _tap_slot(screen: Node, slot: int) -> bool:
	return await _click_named(screen, "ChoiceCard_%s" % ["A", "B", "C"][slot])


func _await_hold_clear(screen: Control) -> void:
	var guard: int = 0
	while bool(screen.get("_correct_hold_pending")) and guard < 20000:
		guard += 1
		await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame


## Answers the current question correctly (optionally missing first), then
## waits out the praise hold so the next question is on screen.
func _answer_current(screen: Control, miss_first: bool) -> void:
	if miss_first:
		await _tap_slot(screen, _wrong_slot(screen))
	await _tap_slot(screen, _answer_slot(screen))
	await _await_hold_clear(screen)


func _check_school_backdrop(screen: Node, label: String) -> void:
	var backdrop: Node = screen.find_child("SchoolBackdrop", true, false)
	_check(backdrop is SubViewportContainer, "%s SchoolBackdrop is a SubViewportContainer" % label)
	if backdrop is Control:
		_check((backdrop as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"%s SchoolBackdrop ignores mouse input" % label)
		_check((backdrop as Control).anchor_right == 1.0 and (backdrop as Control).anchor_bottom == 1.0,
			"%s SchoolBackdrop is full-rect" % label)
	var viewport: SubViewport = screen.find_child("SchoolBackdropViewport", true, false) as SubViewport
	_check(viewport != null, "%s school viewport exists" % label)
	if viewport != null:
		_check(viewport.own_world_3d, "%s school viewport owns its world" % label)
		_check(viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
			"%s school viewport updates always (idle animation)" % label)
	_check(screen.find_child("SchoolCampus", true, false) != null, "%s real SchoolCampus was built" % label)
	for rig_name: String in ["GuideAvatar", "Classmate1", "Classmate2", "Classmate3"]:
		var rig: Node = screen.find_child(rig_name, true, false)
		_check(rig != null, "%s %s exists" % [label, rig_name])
		if rig != null:
			_check(rig is Player3D, "%s %s is a Player3D" % [label, rig_name])
			_check(bool(rig.get("control_enabled")) == false, "%s %s control disabled" % [label, rig_name])
			if viewport != null:
				_check(rig.get_viewport() == viewport, "%s %s lives inside the school viewport" % [label, rig_name])
	var guide: Node = screen.find_child("GuideAvatar", true, false)
	if guide != null:
		_check(str(guide.get("skin_key")).to_lower().contains("boy"),
			"%s GuideAvatar wears the chosen (boy) skin" % label)
		_check(absf((guide as Node3D).position.z - (-128.0)) < 1.5,
			"%s GuideAvatar sits close to the camera (z=-128 opt-in)" % label)
		_check(absf((guide as Node3D).scale.x - 1.22) < 0.01,
			"%s GuideAvatar uses the enlarged root scale" % label)
		_check((guide as Node3D).scale.x > 1.1, "%s guide is visibly larger than Activity 1 framing" % label)
	_check(screen.find_child("GuideFlank", true, false) != null, "%s GuideFlank reserve exists" % label)


func _test_content_and_questions() -> void:
	_reset_player()
	var screen: Control = await _make_screen()

	_check(_text_of(screen, "SessionLabel") == "SESSION 8: MAGLAMBING INTEGRATED SCHOOL",
		"header shows the full Session 8 school name")
	_check(_text_of(screen, "StepLabel").find("STEP 2") != -1, "header shows STEP 2")
	_check(_text_of(screen, "TitleLabel") == "FINAL CHALLENGE: FIND THE WORD", "header subtitle is exact")
	_check(_text_of(screen, "ProgressLabel") == "1 / 20", "progress starts at 1 / 20")
	_check(_text_of(screen, "ScoreLabel") == "Score: 0", "score plaque starts at 0")
	_check(_text_of(screen, "QuestionPrompt") == "HEAR THE WORD!",
		"audio prompt is the short Phase 5 heading")
	_check(_text_of(screen, "AudioStatusLabel") == "Tap the speaker to listen again.",
		"audio sub-line teaches replay only (no repeated instruction)")
	_check(_text_of(screen, "FooterGuidance") == "You can do it!",
		"footer starts as encouragement, not a repeated instruction")
	for i: int in 4:
		_check(screen.find_child("InstructionText%d" % (i + 1), true, false) != null,
			"instruction %d is shown" % (i + 1))
	_check(screen.find_child("InstructionText5", true, false) == null,
		"old long instruction list is gone (4 short steps only)")
	_check(_text_of(screen, "ChallengeText") == "Can you match all the words? Keep trying and finish the Word Quest!",
		"challenge text is the shortened Phase 5 copy")
	for letter: String in ["A", "B", "C"]:
		var disc: Control = screen.find_child("VerdictDisc_%s" % letter, true, false) as Control
		_check(disc != null and not disc.visible,
			"verdict disc %s is hidden before answering (no pre-highlight)" % letter)
	_check(screen.find_child("NextButton", true, false) == null, "no NEXT button during questions")
	_check(screen.find_child("TutorialDemo", true, false) == null, "no tutorial demo")
	_check(screen.find_child("TutorialTapDot", true, false) == null, "no white tutorial circle")

	# Student vignettes: persistent per-slot 3D stages keyed by each card's
	# OWN printed word. Q1 choices are I (A) / it (B) / a (C): solo self-point,
	# solo ball cradle, solo book cradle respectively.
	var vignette_a: StudentVignette = screen.find_child("StudentVignette_A", true, false) as StudentVignette
	_check(vignette_a != null, "vignette A exists")
	if vignette_a != null:
		var vcfg: Dictionary = vignette_a.call("current_config") as Dictionary
		_check(str(vcfg.get("word", "")) == "i", "vignette A is keyed to its printed word 'i'")
		_check(int(vcfg.get("count", -1)) == 1, "'i' vignette shows one student (self-point)")
		_check(str(vcfg.get("prop", "")) == "none", "'i' vignette has no prop")
		_check(vignette_a.rig_visible(0) and not vignette_a.rig_visible(1) and not vignette_a.rig_visible(2),
			"'i' vignette shows rig 0 only")
	var vignette_b: StudentVignette = screen.find_child("StudentVignette_B", true, false) as StudentVignette
	if vignette_b != null:
		var bcfg: Dictionary = vignette_b.call("current_config") as Dictionary
		_check(str(bcfg.get("word", "")) == "it" and int(bcfg.get("count", -1)) == 1
			and str(bcfg.get("prop", "")) == "ball",
			"vignette B is keyed to 'it' (solo ball cradle)")
	var vignette_c: StudentVignette = screen.find_child("StudentVignette_C", true, false) as StudentVignette
	if vignette_c != null:
		var ccfg: Dictionary = vignette_c.call("current_config") as Dictionary
		_check(str(ccfg.get("word", "")) == "a" and int(ccfg.get("count", -1)) == 1
			and str(ccfg.get("prop", "")) == "book",
			"vignette C is keyed to 'a' (solo book cradle)")
	_check(not (screen.find_child("SpeechBubble_A", true, false) as Control).visible,
		"no speech bubble on the 'i' card")
	_check(not (screen.find_child("SpeechBubble_B", true, false) as Control).visible,
		"no speech bubble on the 'it' card")
	var viewport_a: SubViewport = screen.find_child("StudentVignetteViewport_A", true, false) as SubViewport
	_check(viewport_a != null and viewport_a.size.x > 0 and viewport_a.size.y > 0,
		"vignette A render target has a real size (stretch follows card)")
	_check(viewport_a != null and viewport_a.transparent_bg, "vignette A background is transparent")
	var word_label_a: Label = screen.find_child("ChoiceWord_A", true, false) as Label
	_check(word_label_a != null and word_label_a.get_theme_font_size("font_size") >= 52,
		"choice words are large (52px desktop)")

	# The built 20-question sequence: deterministic, balanced, valid.
	var questions: Array = screen.get("questions") as Array
	_check(questions.size() == TOTAL, "exactly 20 questions built (got %d)" % questions.size())
	var position_counts: Array[int] = [0, 0, 0]
	var seen_items: Dictionary = {}
	for index: int in questions.size():
		var q: Dictionary = questions[index] as Dictionary
		var target: String = str(q.get("target", ""))
		var choices: Array = q.get("choices", []) as Array
		var answer_index: int = int(q.get("answer_index", -1))
		_check(target == TARGET_WORDS[index % 10], "question %d target is %s" % [index + 1, TARGET_WORDS[index % 10]])
		_check(choices.size() == 3, "question %d has exactly 3 choices" % (index + 1))
		_check(answer_index >= 0 and answer_index < 3 and str(choices[answer_index]) == target,
			"question %d answer slot holds the target" % (index + 1))
		position_counts[answer_index] += 1
		var distinct: Dictionary = {}
		for choice: Variant in choices:
			var word: String = str(choice)
			_check(TARGET_WORDS.has(word), "question %d choice '%s' is a review word" % [index + 1, word])
			_check(not distinct.has(word.to_lower()), "question %d choices are distinct" % (index + 1))
			distinct[word.to_lower()] = true
		var item_key: String = "%s|%s" % [target, ",".join(PackedStringArray(choices))]
		_check(not seen_items.has(item_key), "question %d is not a duplicate arrangement" % (index + 1))
		seen_items[item_key] = true
		# Pass 1 keeps the authored choice SET; pass 2 uses cyclic successors.
		var expected_set: Array[String] = []
		if index < 10:
			for authored_word: Variant in AUTHORED_SETS[index]:
				expected_set.append(str(authored_word))
		else:
			var k: int = index - 10
			expected_set = [TARGET_WORDS[(k + 1) % 10], TARGET_WORDS[(k + 2) % 10], TARGET_WORDS[k]]
		for expected_word: String in expected_set:
			_check(distinct.has(expected_word.to_lower()),
				"question %d contains expected choice '%s'" % [index + 1, expected_word])
	_check(position_counts == [7, 7, 6], "answer positions balance A7 B7 C6 (got %s)" % str(position_counts))

	# Authored base items loaded verbatim from JSON (10, order preserved).
	var base_items: Array = screen.get("base_items") as Array
	_check(base_items.size() == 10, "exactly 10 authored items loaded (got %d)" % base_items.size())
	for index: int in mini(base_items.size(), 10):
		var base: Dictionary = base_items[index] as Dictionary
		_check(str(base.get("spoken", "")) == TARGET_WORDS[index], "authored item %d spoken" % (index + 1))
		_check((base.get("choices", []) as Array) == AUTHORED_SETS[index],
			"authored item %d choices verbatim" % (index + 1))

	# The three on-screen choice cards match question 1, lettered A/B/C, each
	# with a fixed-by-slot decorative picture (same picture per slot always).
	var q0: Dictionary = questions[0] as Dictionary
	var q0_choices: Array = q0.get("choices", []) as Array
	for slot: int in 3:
		var letter: String = ["A", "B", "C"][slot]
		var card: Button = screen.find_child("ChoiceCard_%s" % letter, true, false) as Button
		_check(card != null, "choice card %s exists" % letter)
		_check(_text_of(screen, "ChoiceWord_%s" % letter) == str(q0_choices[slot]),
			"choice %s shows the question word" % letter)
		_check(_text_of(screen, "ChoiceLetter_%s" % letter) == letter, "choice %s badge letter" % letter)
		var vignette: StudentVignette = screen.find_child("StudentVignette_%s" % letter, true, false) as StudentVignette
		_check(vignette != null, "choice %s has a student vignette" % letter)
		if vignette != null:
			_check(vignette.rig_visible(0), "vignette %s shows its first student" % letter)
		_check(screen.find_child("SpeakerButton_%s" % letter, true, false) == null,
			"no separate speaker button on choice %s" % letter)

	# Autoplay fired exactly once for question 1 with the Zira stream.
	_check(str(screen.get("last_audio_request")) == "I", "autoplay speaks the first target")
	_check(bool(screen.get("last_audio_ok")), "autoplay plays (Zira recording)")
	_check(int(screen.get("auto_speak_count")) == 1, "autoplay fired exactly once")
	_check(_voice_stream() == Session1Audio.simulate_word_stream("i"),
		"autoplay stream is the Zira clip for 'I'")
	_check(_voice_stream() != Session1Audio.word_stream("i"),
		"autoplay does not use a Joanna recording")

	# All ten words have Zira recordings (bank completeness).
	for word: String in TARGET_WORDS:
		_check(Session1Audio.has_simulate_word(word), "female (Zira) recording exists for '%s'" % word)
		var stream: AudioStream = Session1Audio.simulate_word_stream(word)
		_check(stream != null and stream.get_length() > 0.15, "female recording for '%s' loads" % word)

	_check(bool((screen.get("layout_metrics") as Dictionary).get("fits", false)),
		"question screen fits at design size without scrolling")
	_check_school_backdrop(screen, "explore:")
	await _free_screen(screen)


## Word-keyed vignettes at a later question: "said" (Q7, slot A) shows the
## talking pair with the empty speech bubble; "they" (slot B) shows the
## observer + group of three. Same word keeps its scene in any slot.
func _test_word_vignettes() -> void:
	_reset_player()
	var screen: Control = await _make_screen()
	for _index: int in 6:
		await _answer_current(screen, false)
	_check(int(screen.get("item_index")) == 6, "walked to question 7 (said/they/help)")
	var vignette_a: StudentVignette = screen.find_child("StudentVignette_A", true, false) as StudentVignette
	if vignette_a != null:
		var cfg: Dictionary = vignette_a.call("current_config") as Dictionary
		_check(str(cfg.get("word", "")) == "said" and int(cfg.get("count", -1)) == 2,
			"slot A vignette is keyed to 'said' (talking pair)")
	_check((screen.find_child("SpeechBubble_A", true, false) as Control).visible,
		"speech bubble shows on the 'said' card")
	_check(not (screen.find_child("SpeechBubble_B", true, false) as Control).visible,
		"no speech bubble on the 'they' card")
	_check(not (screen.find_child("SpeechBubble_C", true, false) as Control).visible,
		"no speech bubble on the 'help' card")
	var vignette_b: StudentVignette = screen.find_child("StudentVignette_B", true, false) as StudentVignette
	if vignette_b != null:
		var bcfg: Dictionary = vignette_b.call("current_config") as Dictionary
		_check(str(bcfg.get("word", "")) == "they" and int(bcfg.get("count", -1)) == 3,
			"slot B vignette is keyed to 'they' (observer + group of three)")
		_check(vignette_b.rig_visible(0) and vignette_b.rig_visible(1) and vignette_b.rig_visible(2),
			"'they' vignette shows all three students")
	var vignette_c: StudentVignette = screen.find_child("StudentVignette_C", true, false) as StudentVignette
	if vignette_c != null:
		var ccfg: Dictionary = vignette_c.call("current_config") as Dictionary
		_check(str(ccfg.get("word", "")) == "help" and int(ccfg.get("count", -1)) == 2
			and str(ccfg.get("prop", "")) == "book",
			"slot C vignette is keyed to 'help' (helping pair with book)")
	await _free_screen(screen)


func _test_journey_board() -> void:
	_reset_player()
	_seed_journey_to_farm()
	var screen: Control = await _make_screen()
	for location_id: String in ["home", "road", "church", "sari_sari_store", "farm", "gymnasium", "libuacan_cold_spring", "school"]:
		_check(screen.find_child("JourneyTile_%s" % location_id, true, false) != null,
			"journey tile exists for %s" % location_id)
	_check(_text_of(screen, "JourneyStatus_farm").find("Complete") != -1, "farm tile shows true completion")
	_check(_text_of(screen, "JourneyStatus_school") == "Locked", "school tile locked before its steps")
	await _free_screen(screen)


func _test_question_flow() -> void:
	_reset_player()
	var screen: Control = await _make_screen()

	var vignette_id_before: int = 0
	var vignette_first: StudentVignette = screen.find_child("StudentVignette_A", true, false) as StudentVignette
	if vignette_first != null:
		vignette_id_before = vignette_first.get_instance_id()
	# Q1 autoplay already fired for "I". Speaker replay: same stream, purity.
	await _click_named(screen, "SpeakerButton")
	_check(int(screen.get("speaker_press_count")) == 1, "speaker replay counted")
	_check(str(screen.get("last_audio_request")) == "I", "replay speaks the same target")
	_check(_voice_stream() == Session1Audio.simulate_word_stream("i"), "replay stream identity")
	_check(int(screen.get("item_index")) == 0 and int(screen.get("score")) == 0,
		"replay changes no question state")

	# Wrong tap: locked spent card, exact feedback, no reveal, no speech change,
	# no advance, missed recorded once.
	var answer_slot: int = _answer_slot(screen)
	var wrong_slot: int = _wrong_slot(screen)
	var request_before: String = str(screen.get("last_audio_request"))
	_clear_sfx_voices()
	await _tap_slot(screen, wrong_slot)
	_check(_text_of(screen, "FeedbackLabel") == "Try again! Listen carefully.", "wrong feedback text is exact")
	_check(_text_of(screen, "FooterGuidance") == "Good try!",
		"footer praises the effort without echoing the verdict")
	_check(_sfx_has_stream(Session1Audio.KEY_INCORRECT),
		"wrong tap plays the gentle incorrect sound exactly through the SFX pool")
	var wrong_disc: Control = screen.find_child("VerdictDisc_%s" % ["A", "B", "C"][wrong_slot], true, false) as Control
	_check(wrong_disc != null and wrong_disc.visible, "wrong card shows its verdict disc")
	var wrong_retry: Control = screen.find_child("VerdictRetry_%s" % ["A", "B", "C"][wrong_slot], true, false) as Control
	var wrong_check: Control = screen.find_child("VerdictCheck_%s" % ["A", "B", "C"][wrong_slot], true, false) as Control
	_check(wrong_retry != null and wrong_retry.visible and wrong_check != null and not wrong_check.visible,
		"wrong card shows the retry arrow, not a check")
	_check(int(screen.get("item_index")) == 0, "wrong tap does not advance")
	_check(int(screen.get("score")) == 0, "wrong tap scores nothing")
	_check((screen.get("missed") as Array) == ["I"], "missed records the target word once")
	_check(str(screen.get("last_audio_request")) == request_before, "wrong tap speaks nothing new")
	_check(_text_of(screen, "ProgressLabel") == "1 / 20", "progress unchanged by wrong tap")
	var spent_card: Button = screen.find_child("ChoiceCard_%s" % ["A", "B", "C"][wrong_slot], true, false) as Button
	_check(spent_card != null and spent_card.disabled, "wrong-tapped card locks")
	var presses_after_wrong: int = int(screen.get("choice_press_count"))
	var sfx_after_wrong: Array = _sfx_snapshot()
	await _tap_slot(screen, wrong_slot)
	_check(int(screen.get("choice_press_count")) == presses_after_wrong,
		"re-tapping a spent card is ignored")
	_check(_sfx_snapshot() == sfx_after_wrong,
		"re-tapping a spent card does not replay the incorrect sound")

	# Correct after a miss: hold shows praise + filled state, second tap during
	# hold ignored, score stays 0 for this item, then auto-advance clean.
	_clear_sfx_voices()
	await _tap_slot(screen, answer_slot)
	_check(_text_of(screen, "FeedbackLabel") == "Great job!", "correct feedback text is exact")
	_check(_text_of(screen, "FooterGuidance") == "You did it!",
		"footer celebrates without echoing the praise")
	_check(_sfx_has_stream(Session1Audio.KEY_CORRECT),
		"correct tap plays the cheerful confirmation sound")
	var correct_disc: Control = screen.find_child("VerdictDisc_%s" % ["A", "B", "C"][answer_slot], true, false) as Control
	_check(correct_disc != null and correct_disc.visible, "correct card shows its verdict disc")
	var correct_check: Control = screen.find_child("VerdictCheck_%s" % ["A", "B", "C"][answer_slot], true, false) as Control
	var correct_retry: Control = screen.find_child("VerdictRetry_%s" % ["A", "B", "C"][answer_slot], true, false) as Control
	_check(correct_check != null and correct_check.visible and correct_retry != null and not correct_retry.visible,
		"correct card shows the check, not the retry arrow")
	_check(not (screen.find_child("SpeakerButton", true, false) as Button).disabled,
		"speaker stays blue/enabled during the praise hold")
	_check(bool(screen.get("_correct_hold_pending")), "correct tap starts the praise hold")
	_check(int(screen.get("score")) == 0, "missed-first item scores zero (first-attempt scoring)")
	await _tap_slot(screen, (answer_slot + 1) % 3)
	await _await_hold_clear(screen)
	_check(int(screen.get("item_index")) == 1, "hold advances to item 2 by itself")
	_check(_text_of(screen, "ProgressLabel") == "2 / 20", "progress reads 2 / 20 after completion")
	_check(_text_of(screen, "FeedbackLabel") == "", "no stale praise on the next question")
	_check(int(screen.get("auto_speak_count")) >= 2, "next question autoplayed its target")
	_check(str(screen.get("last_audio_request")) == "a", "item 2 autoplay speaks 'a'")
	# Vignette persistence + word-keying: same instance, re-keyed to Q2's words
	# (A=the pair+stand, B=a solo book — same config as Q1's C-slot "a").
	var vignette_q2: StudentVignette = screen.find_child("StudentVignette_A", true, false) as StudentVignette
	_check(vignette_q2 != null and vignette_id_before != 0 and vignette_q2.get_instance_id() == vignette_id_before,
		"vignette A instance survives question advance (no rebuild)")
	if vignette_q2 != null:
		var cfg2: Dictionary = vignette_q2.call("current_config") as Dictionary
		_check(str(cfg2.get("word", "")) == "the" and int(cfg2.get("count", -1)) == 1,
			"question 2 slot A is keyed to 'the' (solo point at stand book)")
	var vignette_q2_b: StudentVignette = screen.find_child("StudentVignette_B", true, false) as StudentVignette
	if vignette_q2_b != null:
		var cfg2b: Dictionary = vignette_q2_b.call("current_config") as Dictionary
		_check(str(cfg2b.get("word", "")) == "a" and int(cfg2b.get("count", -1)) == 1
			and str(cfg2b.get("prop", "")) == "book",
			"'a' keeps its solo-book vignette in slot B too (same word, same scene)")

	# First-try correct on item 2 scores exactly once; double-tap cannot rescore.
	await _tap_slot(screen, _answer_slot(screen))
	_check(int(screen.get("score")) == 1, "first-try correct scores once")
	await _tap_slot(screen, _answer_slot(screen))
	await _await_hold_clear(screen)
	_check(int(screen.get("score")) == 1, "double-tap during/after hold cannot rescore")
	_check(int(screen.get("item_index")) == 2, "advanced exactly once")
	await _free_screen(screen)


func _test_finish_practice_and_save() -> void:
	_reset_player()
	_seed_journey_to_farm()
	GameState.record_word_trail_step("school", "step1", 10, 10, [])
	GameState.record_word_trail_step("libuacan_cold_spring", "step1", 20, 20, [])
	var stars_before: int = GameState.stars

	var screen: Control = await _make_screen()
	# Scripted main run: miss question 1 (I) and question 13 (the, pass 2);
	# everything else first-try correct.
	for index: int in TOTAL:
		await _answer_current(screen, index == 0 or index == 12)
		if index == TOTAL - 1:
			break
	# After main 20 the record is written and practice begins (2 missed words).
	_check(GameState.word_trail_step_completed("school", "step2"),
		"main completion records step2 before practice")
	var rec: Dictionary = GameState.word_trail_step("school", "step2")
	_check(int(rec.get("correct", 0)) == 18, "recorded first-attempt correct is 18/20")
	_check(int(rec.get("total", 0)) == 20, "recorded total is 20")
	_check((rec.get("missed", []) as Array) == ["I", "the"], "recorded missed words in first-missed order")
	_check(int(rec.get("attempts", 0)) == 1, "recorded exactly once")
	_check(str(screen.get("phase")) == "practice", "missed-word practice begins after the main pass")
	_check((screen.get("practice_queue") as Array).size() == 2, "practice queue holds the 2 missed words")
	_check(_text_of(screen, "ProgressLabel") == "PRACTICE 1 / 2", "practice progress label")
	_check(_text_of(screen, "ScoreLabel") == "Score: 18", "score plaque frozen during practice")
	_check(str(screen.get("last_audio_request")) == "I", "practice autoplays the missed word")
	_check(_text_of(screen, "QuestionPrompt") == "PRACTICE TIME!", "practice heading is practice-specific")
	_check(_text_of(screen, "TitleLabel") == "PRACTICE: FIND THE WORD",
		"header subtitle does not claim final challenge during practice")
	_check(_text_of(screen, "ChallengeText") == "Practice the words you missed. You can do it!",
		"challenge box switches to practice copy")

	# Practice item 1 (I): first-try correct. Item 2 (the): miss then correct.
	await _answer_current(screen, false)
	_check(int(screen.get("practice_first_try")) == 1, "practice first-try counted")
	_check(_text_of(screen, "ProgressLabel") == "PRACTICE 2 / 2", "practice progress advances")
	await _answer_current(screen, true)

	_check(bool(screen.get("completed")), "practice completion reaches the completion panel")
	_check(screen.find_child("CompletionPanel", true, false) != null, "completion panel shown")
	_check(_text_of(screen, "CompletionScore") == "Score: 18 / 20", "completion shows main first-attempt score")
	_check(_text_of(screen, "CompletionMissed").find("I, the") != -1, "completion lists practice words honestly")
	_check(_text_of(screen, "CompletionPractice").find("1 of 2") != -1, "completion shows practice result")
	_check(_text_of(screen, "CompletionSubtitle").find("recognized the words") != -1, "completion subtitle")
	for word: String in TARGET_WORDS:
		_check(screen.find_child("CompletionChip_%s" % word.to_lower(), true, false) != null,
			"completion chip '%s' exists" % word)
	# No second record from practice.
	var rec_after: Dictionary = GameState.word_trail_step("school", "step2")
	_check(int(rec_after.get("attempts", 0)) == 1, "practice does not re-record")
	_check(int(rec_after.get("correct", 0)) == 18, "practice does not change the main score")
	_check(GameState.stars == stars_before, "EXPLORE awards no stars")
	_check(not GameState.is_mission_completed("school"), "EXPLORE does not complete the School destination")
	_check(not GameState.is_journey_complete(), "journey not complete after step2")
	var libuacan_rec: Dictionary = GameState.word_trail_step("libuacan_cold_spring", "step1")
	_check(int(libuacan_rec.get("correct", 0)) == 20, "Libuacan record untouched")

	# Back navigation suppressed in tests.
	var home_before: int = int(screen.get("home_press_count"))
	await _click_named(screen, "BackToSchoolButton")
	_check(int(screen.get("home_press_count")) == home_before + 1, "BACK TO SCHOOL counted under suppression")
	_check(is_instance_valid(screen) and screen.find_child("CompletionPanel", true, false) != null,
		"suppressed navigation keeps the screen in the tree")
	await _free_screen(screen)


func _test_replay_reset() -> void:
	_reset_player()
	var first: Control = await _make_screen()
	for _index: int in TOTAL:
		await _answer_current(first, false)
	_check(bool(first.get("completed")), "perfect run completes with no practice queue")
	_check((first.get("practice_queue") as Array).is_empty(), "perfect run has no practice items")
	_check(not GameState.word_trail_step_completed("school", "step2") == false, "perfect run recorded")
	var perfect_rec: Dictionary = GameState.word_trail_step("school", "step2")
	_check(int(perfect_rec.get("correct", 0)) == 20, "perfect run records 20/20")
	await _free_screen(first)

	_reset_player()
	GameState.record_word_trail_step("school", "step1", 10, 10, [])
	GameState.record_word_trail_step("school", "step2", 18, 20, ["I", "the"])
	var attempts_before: int = int((GameState.word_trail_step("school", "step2") as Dictionary).get("attempts", 0))
	var screen: Control = await _make_screen()
	for _step: int in TOTAL:
		await _tap_slot(screen, _answer_slot(screen))
		await _await_hold_clear(screen)
	_check(bool(screen.get("completed")), "run completes for reset check")
	await _click_named(screen, "PracticeAgainButton")
	_check(bool(screen.get("completed")) == false, "replay clears completion")
	_check(str(screen.get("phase")) == "main", "replay returns to the main pass")
	_check(int(screen.get("item_index")) == 0, "replay resets to item 1")
	_check(int(screen.get("score")) == 0, "replay resets the score")
	_check((screen.get("missed") as Array).is_empty(), "replay clears missed words")
	_check(_text_of(screen, "JourneyStatus_school") == "Step 2 done",
		"journey board shows the true Step 2 mark, not a completed badge")
	_check(not GameState.is_mission_completed("school"), "still no destination completion")

	for _step: int in TOTAL:
		await _answer_current(screen, false)
	_check(bool(screen.get("completed")), "second run completes again")
	var rec_after: Dictionary = GameState.word_trail_step("school", "step2")
	_check(int(rec_after.get("attempts", 0)) >= attempts_before + 1,
		"second completion records a new attempt")
	await _free_screen(screen)


func _test_audio_unavailable() -> void:
	_reset_player()
	var screen: Control = await _make_screen()
	AudioManager.set_voice_enabled(false)
	await _click_named(screen, "SpeakerButton")
	_check(bool(screen.get("last_audio_ok")) == false, "voice-off speak fails honestly")
	_check(_text_of(screen, "AudioStatusLabel").find("No voice right now") != -1,
		"unavailable message is shown without naming the target")
	_check(_voice_stream() == null or not AudioManager.is_voice_playing(),
		"no voice plays while voice is off (no substitution)")
	# Choices remain answerable visually; correct tap still advances the item.
	var slot_before: int = int(screen.get("item_index"))
	await _tap_slot(screen, _answer_slot(screen))
	await _await_hold_clear(screen)
	_check(int(screen.get("item_index")) == slot_before + 1, "answering still works without audio")
	AudioManager.set_voice_enabled(true)
	await _free_screen(screen)


func _test_responsive() -> void:
	var resolutions: Array[Vector2] = [Vector2(1280, 720), Vector2(1024, 600), Vector2(960, 540), Vector2(854, 480), Vector2(800, 600), Vector2(720, 1280)]
	for res: Vector2 in resolutions:
		get_viewport().content_scale_size = Vector2i(int(res.x), int(res.y))
		await get_tree().process_frame
		await get_tree().process_frame
		_reset_player()
		var screen: Control = await _make_screen()
		for node_name: String in ["StepLabel", "TitleLabel", "ProgressLabel", "ScoreLabel", "HomeButton",
				"InstructionText1", "InstructionText4", "ChallengeText", "ChoiceCard_A", "ChoiceCard_C",
				"SpeakerButton", "AudioStatusLabel", "FeedbackLabel", "BackButton", "FooterGuidance",
				"JourneyTile_school", "GuideFlank", "SchoolBackdrop", "GuideAvatar", "Classmate1",
				"SchoolCampus"]:
			_check(screen.find_child(node_name, true, false) != null,
				"%dx%d: %s exists while exploring" % [int(res.x), int(res.y), node_name])
		var campus_count: int = 0
		for node: Node in screen.find_children("*", "Node3D", true, false):
			if str(node.name) == "SchoolCampus":
				campus_count += 1
		_check(campus_count == 1,
			"%dx%d: exactly one SchoolCampus presentation is built" % [int(res.x), int(res.y)])
		_check(screen.find_children("*", "SubViewportContainer", true, false).size() == 4,
			"%dx%d: backdrop + three student vignette SubViewportContainers" % [int(res.x), int(res.y)])
		var card: Button = screen.find_child("ChoiceCard_A", true, false) as Button
		if card != null:
			_check(card.custom_minimum_size.y >= 88.0 and card.custom_minimum_size.x >= 88.0,
				"%dx%d: choice card meets the 88px touch target" % [int(res.x), int(res.y)])
		var speaker: Button = screen.find_child("SpeakerButton", true, false) as Button
		if speaker != null:
			_check(speaker.custom_minimum_size.x >= 88.0 and speaker.custom_minimum_size.y >= 88.0,
				"%dx%d: speaker meets the 88px touch target" % [int(res.x), int(res.y)])
		var back: Button = screen.find_child("BackButton", true, false) as Button
		if back != null:
			_check(back.custom_minimum_size.y >= 88.0,
				"%dx%d: BACK meets the 88px touch target" % [int(res.x), int(res.y)])
		if res == Vector2(1280, 720):
			_check(bool((screen.get("layout_metrics") as Dictionary).get("fits", false)),
				"1280x720: explore screen fits without scrolling")
			# Rect-in-viewport guard (min-size alone proved a false fit in QA baseline).
			var viewport_size: Vector2 = get_viewport().get_visible_rect().size
			for slot_letter: String in ["A", "B", "C"]:
				var choice: Control = screen.find_child("ChoiceCard_%s" % slot_letter, true, false) as Control
				if choice != null:
					var rect: Rect2 = choice.get_global_rect()
					_check(rect.position.y >= 0.0 and rect.end.y <= viewport_size.y and rect.end.x <= viewport_size.x,
						"1280x720: choice %s rect fully inside viewport" % slot_letter)
		await _free_screen(screen)
	get_viewport().content_scale_size = Vector2i(1280, 720)

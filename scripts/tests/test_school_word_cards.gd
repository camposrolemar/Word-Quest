extends Node
## Headless regression checks for SESSION 8 SCHOOL / Activity 1 - LEARN:
## Maglambing Word Quest Final Challenge.
##
## Verifies: the exact ten Day 8 review words (I, a, the, we, can, help, said,
## they, is, it — denominator 10, matching day_8_school.json; the reference
## image's 1/20 is carry-over art and no items were invented), ten whole-card
## tap targets with mouse-ignore speaker chips, one consistent Zira female
## voice for every word (simulate-bank recordings generated for can/help/they;
## stream identity asserted, Joanna never used), NEXT-only counter progression
## to FINISH, sequential Replay All (highlights in order, stoppable, no
## counter/heard/save effects), the Our Journey board reading true records
## only, completion recording school step1 10/10 exactly once with no stars,
## no mission completion and no journey completion (the final badge belongs
## to step4 PLAY), PRACTICE AGAIN reset, the production school presentation
## (real SchoolCampus build + guide + classmates), and responsive fit.

const SCREEN_SCENE: String = "res://scenes/ui/SchoolWordCards.tscn"
const TOTAL: int = 10

## Exact Day 8 review sequence (display case preserved).
const TARGET_WORDS: Array[String] = ["I", "a", "the", "we", "can", "help", "said", "they", "is", "it"]

var _errors: Array[String] = []


func _ready() -> void:
	ActivityReviewMode.set_test_override(false)
	SchoolWordCards.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")
	await get_tree().process_frame

	_test_route_wiring()
	await _test_content_and_header()
	await _test_journey_board()
	await _test_card_audio_flow()
	await _test_replay_all()
	await _test_finish_and_save()
	await _test_replay_reset()
	await _test_responsive()

	SchoolWordCards.suppress_navigation = false
	ActivityReviewMode.clear_test_override()
	if _errors.is_empty():
		print("RESULT: PASS - School Word Cards review all ten words in one female voice with true journey badges.")
		get_tree().quit(0)
	else:
		for err: String in _errors:
			print("   FAIL %s" % err)
		print("RESULT: FAIL - %d School Word Cards error(s)." % _errors.size())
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
	_check(ActivityOverlay3D.HOSTED_SCREENS.has(SCREEN_SCENE), "School Word Cards registered in HOSTED_SCREENS")
	_check(ActivityOverlay3D.SELF_NAVIGATING_SCREENS.has(SCREEN_SCENE), "School Word Cards registered in SELF_NAVIGATING_SCREENS")
	var session: Node = load("res://scenes/ui/WordTrailSession.tscn").instantiate()
	_check(session.has_method("_open_school_word_cards"), "WordTrailSession has school step1 route method")
	_check(str(session.get("SCHOOL_WORD_CARDS_SCENE")) == SCREEN_SCENE, "WordTrailSession SCHOOL_WORD_CARDS_SCENE points at the new screen")
	session.free()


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


func _click_named(screen: Node, node_name: String) -> bool:
	var button: Button = screen.find_child(node_name, true, false) as Button
	if button == null:
		return false
	button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	return true


func _card(screen: Node, word: String) -> Button:
	return screen.find_child("WordCard_%s" % word.to_lower(), true, false) as Button


func _chip(screen: Node, word: String) -> Control:
	return screen.find_child("SpeakerChip_%s" % word.to_lower(), true, false) as Control


func _heard_star(screen: Node, word: String) -> Control:
	return screen.find_child("HeardStar_%s" % word.to_lower(), true, false) as Control


func _card_texts(screen: Node) -> Array[String]:
	var out: Array[String] = []
	for word: String in TARGET_WORDS:
		var card: Button = _card(screen, word)
		out.append(card.text.strip_edges() if card != null else "<missing>")
	return out


func _voice_stream() -> AudioStream:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am == null:
		return null
	var player: Node = am.get_node_or_null("VoicePlayer")
	if player is AudioStreamPlayer:
		return (player as AudioStreamPlayer).stream
	return null


func _reset_player() -> void:
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")


func _seed_journey_to_farm() -> void:
	for location_id: String in ["home", "road", "church", "sari_sari_store", "farm"]:
		GameState.record_attempt(location_id, 20, 20)


## The 3D presentation contract: real production campus in its own-world
## SubViewport, guide rig + classmates inside it, gameplay disabled.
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
		_check(viewport.size.x > 0 and viewport.size.y > 0, "%s school viewport has a render size" % label)
	_check(screen.find_child("SchoolCampus", true, false) != null, "%s real SchoolCampus was built" % label)
	for rig_name: String in ["GuideAvatar", "Classmate1", "Classmate2", "Classmate3"]:
		var rig: Node = screen.find_child(rig_name, true, false)
		_check(rig != null, "%s %s exists" % [label, rig_name])
		if rig != null:
			_check(rig is Player3D, "%s %s is a Player3D" % [label, rig_name])
			_check(bool(rig.get("control_enabled")) == false, "%s %s control disabled" % [label, rig_name])
			_check(bool(rig.get("simulate_physics")) == false, "%s %s physics simulated off" % [label, rig_name])
			if viewport != null:
				_check(rig.get_viewport() == viewport, "%s %s lives inside the school viewport" % [label, rig_name])
	var guide: Node = screen.find_child("GuideAvatar", true, false)
	if guide != null:
		_check(str(guide.get("skin_key")).to_lower().contains("boy"),
			"%s GuideAvatar wears the chosen (boy) skin" % label)
	_check(screen.find_child("GuideFlank", true, false) != null, "%s GuideFlank reserve exists" % label)


func _test_content_and_header() -> void:
	_reset_player()
	var screen: Control = await _make_screen()

	_check(_text_of(screen, "SessionLabel") == "SESSION 8: MAGLAMBING INTEGRATED SCHOOL",
		"header shows the full Session 8 school name")
	_check(_text_of(screen, "StepLabel").find("STEP 1") != -1, "header shows STEP 1")
	_check(_text_of(screen, "TitleLabel") == "FINAL CHALLENGE: REVIEW WORD CARDS", "header subtitle is exact")
	_check(_text_of(screen, "ProgressLabel") == "LEARN 1 / 10", "progress starts at LEARN 1 / 10 (Day 8 denominator)")
	_check(screen.find_child("ProgressBar", true, false) is ProgressBar, "progress bar exists")
	_check(_text_of(screen, "BoardPrompt") == "Tap a word card to hear it, then read the word aloud.",
		"prompt guidance is exact")

	for i: int in 6:
		_check(screen.find_child("InstructionText%d" % (i + 1), true, false) != null,
			"instruction %d is shown" % (i + 1))
	_check(_text_of(screen, "InstructionText4") == "Review all ten words: I, a, the, we, can, help, said, they, is, and it.",
		"instruction 4 lists all ten words exactly")
	_check(screen.find_child("ChallengePanel", true, false) != null, "Final Challenge panel exists")
	_check(_text_of(screen, "ChallengeText") == "Can you recognize all ten words? Collect your final badge and celebrate your progress!",
		"challenge text is exact")

	# Ten cards, five across at desktop, exact words incl. capital I.
	_check(_card_texts(screen) == TARGET_WORDS, "ten cards are I/a/the/we/can/help/said/they/is/it in order")
	var grid: GridContainer = screen.find_child("WordCardsGrid", true, false) as GridContainer
	_check(grid != null and grid.columns == 5, "desktop card grid is five across")
	for word: String in TARGET_WORDS:
		var key: String = word.to_lower()
		_check(screen.find_child("SpeakerButton_%s" % key, true, false) == null,
			"no separate speaker button for '%s'" % word)
		var chip: Control = _chip(screen, word)
		_check(chip != null, "speaker chip for '%s' exists" % word)
		if chip != null:
			_check(not (chip is Button), "speaker chip for '%s' is not a button" % word)
			_check(chip.mouse_filter == Control.MOUSE_FILTER_IGNORE,
				"speaker chip for '%s' ignores mouse" % word)
			_check(chip.get_parent() == _card(screen, word), "speaker chip for '%s' lives inside its card" % word)
		var star: Control = _heard_star(screen, word)
		_check(star != null and not star.visible, "heard star for '%s' starts hidden" % word)

	# No tutorial visual anywhere (Phase 4 removal regression guard).
	_check(screen.find_child("TutorialDemo", true, false) == null, "no tutorial demo")
	_check(screen.find_child("TutorialTapDot", true, false) == null, "no white tutorial circle")

	# One consistent female voice: Zira recordings for ALL ten words.
	for word: String in TARGET_WORDS:
		_check(Session1Audio.has_simulate_word(word), "female (Zira) recording exists for '%s'" % word)
		var stream: AudioStream = Session1Audio.simulate_word_stream(word)
		_check(stream != null and stream.get_length() > 0.15, "female recording for '%s' loads with audio" % word)
	_check(Session1Audio.has_simulate_word("I") == Session1Audio.has_simulate_word("i"),
		"capital I resolves to the same recording")

	# Exact content loaded from Day 8 data (10 items, no sentences invented).
	var loaded: Array = screen.get("items") as Array
	_check(loaded.size() == TOTAL, "exactly 10 items loaded (got %d)" % loaded.size())
	for i: int in mini(loaded.size(), TOTAL):
		var item: Dictionary = loaded[i] as Dictionary
		_check(str(item.get("word", "")) == TARGET_WORDS[i], "item %d word is '%s'" % [i + 1, TARGET_WORDS[i]])
		_check(not item.has("sentence"), "item %d carries no invented sentence" % (i + 1))

	_check(int(screen.get("item_index")) == 0, "starts at item 1")
	_check(str(screen.get("last_audio_request")) == "", "no auto-audio on load")
	_check(_text_of(screen, "ReviewWordLabel") == "I", "review strip starts on I")
	_check(_text_of(screen, "NextButton") == "NEXT", "NEXT is offered first")
	_check(_text_of(screen, "ReplayAllButton") == "REPLAY ALL", "REPLAY ALL is offered")
	_check(screen.find_child("PreviousButton", true, false) == null, "no PREVIOUS button in Session 8 footer")
	_check(bool((screen.get("layout_metrics") as Dictionary).get("fits", false)),
		"learning screen fits at design size without scrolling")
	_check_school_backdrop(screen, "learn:")
	await _free_screen(screen)


func _test_journey_board() -> void:
	_reset_player()
	_seed_journey_to_farm()
	var screen: Control = await _make_screen()
	var ids: Array[String] = ["home", "road", "church", "sari_sari_store", "farm", "gymnasium", "libuacan_cold_spring", "school"]
	for location_id: String in ids:
		_check(screen.find_child("JourneyTile_%s" % location_id, true, false) != null,
			"journey tile exists for %s" % location_id)
	_check(_text_of(screen, "JourneyStatus_farm").find("Complete") != -1,
		"farm tile shows true completion (record_attempt seeded)")
	_check(_text_of(screen, "JourneyStatus_gymnasium") == "Open", "gymnasium tile shows reached-but-open")
	_check(_text_of(screen, "JourneyStatus_school") == "Locked", "school tile shows locked before its session")
	_check(_text_of(screen, "JourneyStatus_libuacan_cold_spring") == "Locked", "libuacan tile shows locked at this journey point")
	_check(screen.find_child("JourneyLock_school", true, false) != null, "locked tile carries a padlock")
	await _free_screen(screen)


func _test_card_audio_flow() -> void:
	_reset_player()
	var screen: Control = await _make_screen()

	# Every card speaks its own word in the SAME Zira voice (stream identity),
	# marks itself heard, previews in the review strip, never moves NEXT.
	for word: String in TARGET_WORDS:
		await _click_named(screen, "WordCard_%s" % word.to_lower())
		_check(str(screen.get("last_audio_request")) == word, "card tap speaks '%s'" % word)
		_check(bool(screen.get("last_audio_ok")), "'%s' plays (Zira recording)" % word)
		_check(_voice_stream() == Session1Audio.simulate_word_stream(word),
			"'%s' stream is its Zira simulate clip" % word)
		_check(_voice_stream() != Session1Audio.word_stream(word),
			"'%s' does NOT use a Joanna recording" % word)
		_check(int(screen.get("item_index")) == 0, "'%s' tap does not advance the counter" % word)
		_check(_heard_star(screen, word).visible, "heard star appears on '%s'" % word)
		_check(_text_of(screen, "ReviewWordLabel") == word, "review strip previews '%s'" % word)
	_check(_text_of(screen, "ProgressLabel") == "LEARN 1 / 10", "card taps never move progress")
	_check(int((screen.get("heard_words") as Dictionary).size()) == TOTAL, "all ten words marked heard by taps")

	# Rapid taps: single voice player, last tap wins, no corruption.
	await _click_named(screen, "WordCard_the")
	await _click_named(screen, "WordCard_i")
	_check(_voice_stream() == Session1Audio.simulate_word_stream("i"),
		"rapid taps leave one voice: the last tapped word")

	# NEXT advances exactly one review item at a time, silently.
	await _click_named(screen, "NextButton")
	_check(int(screen.get("item_index")) == 1, "NEXT advances to item 2")
	_check(str(screen.get("last_audio_request")) == "", "NEXT stops audio and does not auto-speak")
	_check(_text_of(screen, "ProgressLabel") == "LEARN 2 / 10", "progress reads LEARN 2 / 10")
	_check(_text_of(screen, "ReviewWordLabel") == "a", "review strip follows NEXT to 'a'")
	await _free_screen(screen)


func _wait_replay_highlight(screen: Control, wanted: String, guard_frames: int = 60000) -> bool:
	var guard: int = 0
	while guard < guard_frames:
		if str(screen.get("replay_highlight_word")) == wanted:
			return true
		if not bool(screen.get("replay_playing")):
			return false
		guard += 1
		await get_tree().process_frame
	return false


func _wait_replay_end(screen: Control, guard_frames: int = 120000) -> void:
	var guard: int = 0
	while bool(screen.get("replay_playing")) and guard < guard_frames:
		guard += 1
		await get_tree().process_frame


func _test_replay_all() -> void:
	_reset_player()
	_seed_journey_to_farm()
	var stars_before: int = GameState.stars
	var screen: Control = await _make_screen()
	screen.set("replay_gap_seconds", 0.01)
	screen.set("replay_poll_seconds", 0.005)
	await _click_named(screen, "NextButton")
	await _click_named(screen, "NextButton")
	_check(int(screen.get("item_index")) == 2, "replay test starts at item 3")

	var heard_before: Dictionary = (screen.get("heard_words") as Dictionary).duplicate()
	await _click_named(screen, "ReplayAllButton")
	_check(bool(screen.get("replay_playing")), "REPLAY ALL starts playback")
	_check(_text_of(screen, "ReplayAllButton") == "STOP", "button shows STOP while playing")
	var reached_a: bool = await _wait_replay_highlight(screen, "a")
	_check(reached_a, "Replay All highlights in review order (reached 'a')")
	_check(_voice_stream() == Session1Audio.simulate_word_stream("a") or not bool(screen.get("replay_playing")),
		"Replay All audio matches the highlighted word's Zira clip")

	# A card tap stops the sequence and owns the voice.
	await _click_named(screen, "WordCard_said")
	_check(bool(screen.get("replay_playing")) == false, "card tap stops Replay All")
	_check(str(screen.get("replay_highlight_word")) == "", "tap clears the replay highlight")
	_check(_voice_stream() == Session1Audio.simulate_word_stream("said"),
		"tapped word owns the voice after stopping Replay All")
	_check(int(screen.get("item_index")) == 2, "Replay All + tap never move the counter")
	_check(bool((screen.get("heard_words") as Dictionary).get("said", false)),
		"deliberate tap still marks heard")

	# Full run to the end: no heard marking, no counter movement, no save.
	var heard_snapshot: Dictionary = (screen.get("heard_words") as Dictionary).duplicate()
	await _click_named(screen, "ReplayAllButton")
	await _wait_replay_end(screen)
	_check(bool(screen.get("replay_playing")) == false, "Replay All ends cleanly")
	_check(str(screen.get("replay_highlight_word")) == "", "highlight clears at sequence end")
	_check((screen.get("heard_words") as Dictionary) == heard_snapshot,
		"Replay All never marks words heard")
	_check(int(screen.get("item_index")) == 2, "full Replay All leaves the counter untouched")
	_check(GameState.stars == stars_before, "Replay All awards no stars")
	_check(not GameState.word_trail_step_completed("school", "step1"),
		"Replay All records no completion")

	# Toggle-stop and NEXT-stop.
	await _click_named(screen, "ReplayAllButton")
	_check(bool(screen.get("replay_playing")), "Replay All restarts")
	await _click_named(screen, "ReplayAllButton")
	_check(bool(screen.get("replay_playing")) == false, "second REPLAY ALL press stops playback")
	await _click_named(screen, "ReplayAllButton")
	await _click_named(screen, "NextButton")
	_check(bool(screen.get("replay_playing")) == false, "NEXT stops Replay All")
	_check(int(screen.get("item_index")) == 3, "NEXT still advances exactly once after Replay All")
	await _free_screen(screen)


func _test_finish_and_save() -> void:
	_reset_player()
	_seed_journey_to_farm()
	GameState.record_word_trail_step("libuacan_cold_spring", "step1", 20, 20, [])
	var stars_before: int = GameState.stars

	var screen: Control = await _make_screen()
	screen.set("replay_gap_seconds", 0.01)
	screen.set("replay_poll_seconds", 0.005)
	for _step: int in TOTAL - 1:
		await _click_named(screen, "NextButton")
	_check(int(screen.get("item_index")) == TOTAL - 1, "walked to the last review item")
	_check(_text_of(screen, "ProgressLabel") == "LEARN 10 / 10", "progress reads LEARN 10 / 10")
	_check(_text_of(screen, "NextButton") == "FINISH", "last NEXT becomes FINISH")
	_check(bool(screen.get("completed")) == false, "not complete before FINISH")
	_check(not GameState.word_trail_step_completed("school", "step1"),
		"opening/walking the screen alone records nothing")

	await _click_named(screen, "NextButton")
	_check(bool(screen.get("completed")), "FINISH completes the review")
	_check(screen.find_child("CompletionPanel", true, false) != null, "completion panel is shown")
	_check(_text_of(screen, "CompletionTitle").find("Great Job") != -1, "completion title")
	_check(_text_of(screen, "CompletionScore") == "10 / 10 WORDS", "completion shows 10 / 10 WORDS")
	_check(_text_of(screen, "CompletionSubtitle").find("reviewed all ten words") != -1,
		"completion subtitle is truthful (no final-badge claim)")
	for word: String in TARGET_WORDS:
		_check(screen.find_child("CompletionChip_%s" % word.to_lower(), true, false) != null,
			"completion chip '%s' exists" % word)
	_check(screen.find_child("PracticeAgainButton", true, false) != null, "PRACTICE AGAIN exists")
	_check(screen.find_child("BackToSchoolButton", true, false) != null, "BACK TO SCHOOL exists")

	_check(GameState.word_trail_step_completed("school", "step1"), "school step1 recorded")
	var rec: Dictionary = GameState.word_trail_step("school", "step1")
	_check(int(rec.get("correct", 0)) == 10, "school step1 stored correct is 10")
	_check(int(rec.get("total", 0)) == 10, "school step1 stored total is 10")
	_check(int(rec.get("attempts", 0)) >= 1, "school step1 attempts recorded")
	_check((rec.get("missed", []) as Array).is_empty(), "LEARN records no missed words")
	_check(GameState.stars == stars_before, "LEARN awards no stars")
	_check(not GameState.is_mission_completed("school"),
		"LEARN does not complete the School destination (final badge belongs to step4)")
	_check(not GameState.is_journey_complete(), "journey is not complete after step1 alone")
	var libuacan_rec: Dictionary = GameState.word_trail_step("libuacan_cold_spring", "step1")
	_check(int(libuacan_rec.get("correct", 0)) == 20 and int(libuacan_rec.get("total", 0)) == 20,
		"Libuacan record untouched by School LEARN")

	# Back navigation is suppressed in tests.
	var home_before: int = int(screen.get("home_press_count"))
	await _click_named(screen, "BackToSchoolButton")
	_check(int(screen.get("home_press_count")) == home_before + 1, "BACK TO SCHOOL counted under suppression")
	_check(is_instance_valid(screen) and screen.find_child("CompletionPanel", true, false) != null,
		"suppressed navigation keeps the screen in the tree")
	await _free_screen(screen)


func _test_replay_reset() -> void:
	_reset_player()
	var screen: Control = await _make_screen()
	for _step: int in TOTAL:
		await _click_named(screen, "NextButton")
	_check(bool(screen.get("completed")), "first run completes")
	var rec1: Dictionary = GameState.word_trail_step("school", "step1")
	var attempts1: int = int(rec1.get("attempts", 0))

	await _click_named(screen, "PracticeAgainButton")
	_check(bool(screen.get("completed")) == false, "replay clears completion")
	_check(int(screen.get("item_index")) == 0, "replay resets to item 1")
	_check(_text_of(screen, "ProgressLabel") == "LEARN 1 / 10", "replay progress resets")
	_check(int((screen.get("heard_words") as Dictionary).size()) == 0, "replay clears heard stars")
	_check(_text_of(screen, "JourneyStatus_school") == "Step 1 done",
		"journey board shows the true step-1 mark (not a completed badge)")
	_check(not GameState.is_mission_completed("school"), "still no destination completion after replay reset")

	for _step: int in TOTAL:
		await _click_named(screen, "NextButton")
	_check(bool(screen.get("completed")), "replay run completes again")
	var rec2: Dictionary = GameState.word_trail_step("school", "step1")
	_check(int(rec2.get("correct", 0)) == 10, "best stored score stays 10 after replay")
	_check(int(rec2.get("attempts", 0)) >= attempts1 + 1, "replay increments stored attempts")
	await _free_screen(screen)


func _test_responsive() -> void:
	var resolutions: Array[Vector2] = [Vector2(1280, 720), Vector2(1024, 600), Vector2(960, 540), Vector2(854, 480), Vector2(800, 600), Vector2(720, 1280)]
	for res: Vector2 in resolutions:
		get_viewport().content_scale_size = Vector2i(int(res.x), int(res.y))
		await get_tree().process_frame
		await get_tree().process_frame
		_reset_player()
		var screen: Control = await _make_screen()
		for node_name: String in ["StepLabel", "TitleLabel", "ProgressLabel", "ProgressBar", "HomeButton",
				"InstructionText1", "InstructionText6", "ChallengeText", "WordCard_i", "WordCard_it",
				"SpeakerChip_i", "ReviewWordLabel", "NextButton", "ReplayAllButton", "FooterGuidance",
				"JourneyTile_school", "GuideFlank", "SchoolBackdrop", "GuideAvatar", "Classmate1",
				"SchoolCampus"]:
			_check(screen.find_child(node_name, true, false) != null,
				"%dx%d: %s exists while learning" % [int(res.x), int(res.y), node_name])
		_check(_card_texts(screen) == TARGET_WORDS,
			"%dx%d: all ten review cards are shown" % [int(res.x), int(res.y)])
		var campus_count: int = 0
		for node: Node in screen.find_children("*", "Node3D", true, false):
			if str(node.name) == "SchoolCampus":
				campus_count += 1
		_check(campus_count == 1,
			"%dx%d: exactly one SchoolCampus presentation is built" % [int(res.x), int(res.y)])
		_check(screen.find_children("*", "SubViewportContainer", true, false).size() == 1,
			"%dx%d: exactly one presentation SubViewportContainer" % [int(res.x), int(res.y)])
		var card: Button = _card(screen, "I")
		if card != null:
			_check(card.custom_minimum_size.y >= 88.0 and card.custom_minimum_size.x >= 88.0,
				"%dx%d: word card meets the 88px touch target" % [int(res.x), int(res.y)])
		var next_button: Button = screen.find_child("NextButton", true, false) as Button
		if next_button != null:
			_check(next_button.custom_minimum_size.y >= 88.0,
				"%dx%d: NEXT meets the 88px touch target" % [int(res.x), int(res.y)])
		var replay_button: Button = screen.find_child("ReplayAllButton", true, false) as Button
		if replay_button != null:
			_check(replay_button.custom_minimum_size.y >= 88.0,
				"%dx%d: REPLAY ALL meets the 88px touch target" % [int(res.x), int(res.y)])
		if res == Vector2(1280, 720):
			_check(bool((screen.get("layout_metrics") as Dictionary).get("fits", false)),
				"1280x720: learning screen fits without scrolling")
		await _free_screen(screen)
	get_viewport().content_scale_size = Vector2i(1280, 720)

extends Node
## Headless regression checks for SESSION 7 LIBUACAN / Activity 3 - SIMULATE:
## Libuacan Community Story Hunt ("The Lost Purse").
##
## Verifies the exact supplied 20-item sequence (7 find-the-word blanks derived
## from the JSON sentences/targets + 13 questions), section prompts, retry
## semantics (wrong tap spends one choice, item stays open, first-try-only
## scoring, no reveal on a wrong tap), completed-sentence display and read-aloud
## after a correct tap, the story-sequence timeline aid, progress 1/20 -> 20/20,
## and that completion records step3 through GameState (best-kept, attempts++)
## without stars, location completion or unlocking School.

const SCREEN_SCENE: String = "res://scenes/ui/LibuacanLostPurse.tscn"
const TOTAL: int = 20
const PASSAGE: String = "We found a purse near the Libuacan Cold Spring. The purse was wet, and a visitor said it belonged to her. We gave it to the caretaker, who helped return it to its owner."

## The exact supplied assessment: kind, section, sentence/question text, choices
## in presentation order, answer, the derived blanked sentence (find items), and
## the completed response (full sentence for find items, answer text otherwise).
const EXPECTED: Array = [
	{"kind": "find_sentence", "section": "find_the_word", "text": "We found a purse near the Libuacan Cold Spring.", "answer": "we", "choices": ["found", "we", "purse"], "blanked": "_____ found a purse near the Libuacan Cold Spring.", "completed": "We found a purse near the Libuacan Cold Spring."},
	{"kind": "find_sentence", "section": "find_the_word", "text": "We found a purse near the Libuacan Cold Spring.", "answer": "the", "choices": ["near", "found", "the"], "blanked": "We found a purse near _____ Libuacan Cold Spring.", "completed": "We found a purse near the Libuacan Cold Spring."},
	{"kind": "find_sentence", "section": "find_the_word", "text": "The purse was wet, and a visitor said it belonged to her.", "answer": "was", "choices": ["visitor", "was", "said"], "blanked": "The purse _____ wet, and a visitor said it belonged to her.", "completed": "The purse was wet, and a visitor said it belonged to her."},
	{"kind": "find_sentence", "section": "find_the_word", "text": "The purse was wet, and a visitor said it belonged to her.", "answer": "and", "choices": ["the", "and", "purse"], "blanked": "The purse was wet, _____ a visitor said it belonged to her.", "completed": "The purse was wet, and a visitor said it belonged to her."},
	{"kind": "find_sentence", "section": "find_the_word", "text": "The purse was wet, and a visitor said it belonged to her.", "answer": "said", "choices": ["wet", "visitor", "said"], "blanked": "The purse was wet, and a visitor _____ it belonged to her.", "completed": "The purse was wet, and a visitor said it belonged to her."},
	{"kind": "find_sentence", "section": "find_the_word", "text": "We gave it to the caretaker.", "answer": "we", "choices": ["gave", "caretaker", "we"], "blanked": "_____ gave it to the caretaker.", "completed": "We gave it to the caretaker."},
	{"kind": "find_sentence", "section": "find_the_word", "text": "We gave it to the caretaker.", "answer": "the", "choices": ["gave", "the", "it"], "blanked": "We gave it to _____ caretaker.", "completed": "We gave it to the caretaker."},
	{"kind": "question", "section": "understand_the_story", "text": "What did we find?", "answer": "A purse", "choices": ["A purse", "A hat", "A book"], "blanked": "", "completed": "A purse"},
	{"kind": "question", "section": "understand_the_story", "text": "Where was the purse found?", "answer": "Near the cold spring", "choices": ["Near the cold spring", "Inside a classroom", "On a farm"], "blanked": "", "completed": "Near the cold spring"},
	{"kind": "question", "section": "understand_the_story", "text": "What was the problem?", "answer": "The purse was lost.", "choices": ["The purse was lost.", "The water was dirty.", "The path was closed."], "blanked": "", "completed": "The purse was lost."},
	{"kind": "question", "section": "understand_the_story", "text": "Who said the purse belonged to her?", "answer": "A visitor", "choices": ["A visitor", "A farmer", "A teacher"], "blanked": "", "completed": "A visitor"},
	{"kind": "question", "section": "understand_the_story", "text": "What did we do with the purse?", "answer": "We gave it to the caretaker.", "choices": ["We kept it.", "We threw it away.", "We gave it to the caretaker."], "blanked": "", "completed": "We gave it to the caretaker."},
	{"kind": "question", "section": "story_sequence", "text": "What happened first?", "answer": "We found a purse.", "choices": ["We gave the purse to the caretaker.", "We found a purse.", "The caretaker returned it."], "blanked": "", "completed": "We found a purse."},
	{"kind": "question", "section": "story_sequence", "text": "What happened next?", "answer": "A visitor explained that the purse belonged to her.", "choices": ["A visitor explained that the purse belonged to her.", "We went home immediately.", "We bought a new purse."], "blanked": "", "completed": "A visitor explained that the purse belonged to her."},
	{"kind": "question", "section": "story_sequence", "text": "What happened last?", "answer": "The caretaker helped return it to its owner.", "choices": ["We found the purse.", "We left it on the path.", "The caretaker helped return it to its owner."], "blanked": "", "completed": "The caretaker helped return it to its owner."},
	{"kind": "question", "section": "solve_the_mystery", "text": "What is the solution to the problem?", "answer": "Return the purse to its owner.", "choices": ["Return the purse to its owner.", "Hide the purse.", "Leave the purse on the path."], "blanked": "", "completed": "Return the purse to its owner."},
	{"kind": "question", "section": "solve_the_mystery", "text": "Which action shows honesty?", "answer": "Giving the purse to the caretaker.", "choices": ["Keeping something that belongs to someone else.", "Giving the purse to the caretaker.", "Hiding the purse from others."], "blanked": "", "completed": "Giving the purse to the caretaker."},
	{"kind": "question", "section": "solve_the_mystery", "text": "How might the owner feel when the purse is returned?", "answer": "Happy and relieved.", "choices": ["Happy and relieved.", "Angry because it was returned.", "Confused about everything."], "blanked": "", "completed": "Happy and relieved."},
	{"kind": "question", "section": "solve_the_mystery", "text": "What does the action in the story show?", "answer": "Honesty and kindness.", "choices": ["Honesty and kindness.", "Carelessness.", "Selfishness."], "blanked": "", "completed": "Honesty and kindness."},
	{"kind": "question", "section": "final_challenge", "text": "Which sentence uses and?", "answer": "The purse was wet, and a visitor said it belonged to her.", "choices": ["The purse was wet, and a visitor said it belonged to her.", "We found a purse.", "We gave it to the caretaker."], "blanked": "", "completed": "The purse was wet, and a visitor said it belonged to her."},
]

var _errors: Array[String] = []


func _ready() -> void:
	LibuacanLostPurse.suppress_navigation = true
	ActivityReviewMode.set_test_override(false)
	_reset_player()
	await get_tree().process_frame

	_test_route_wiring()
	await _test_intro_and_content()
	await _test_mechanics_flow()
	await _test_completion_and_save()
	await _test_replay_reset()
	await _test_responsive()
	await _test_landscape_question_no_scroll()

	LibuacanLostPurse.suppress_navigation = false
	ActivityReviewMode.clear_test_override()
	if _errors.is_empty():
		print("RESULT: PASS - Libuacan Story Hunt delivers all 20 supplied items with retry answering, sequence aid and step3 recording.")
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
	var n: Node = screen.find_child(node_name, true, false)
	if n is Label:
		return (n as Label).text
	if n is Button:
		return (n as Button).text
	return ""


func _test_route_wiring() -> void:
	_check(ActivityOverlay3D.HOSTED_SCREENS.has(SCREEN_SCENE), "Story Hunt registered in HOSTED_SCREENS")
	_check(ActivityOverlay3D.SELF_NAVIGATING_SCREENS.has(SCREEN_SCENE), "Story Hunt registered in SELF_NAVIGATING_SCREENS")
	var session: Node = load("res://scenes/ui/WordTrailSession.tscn").instantiate()
	_check(session.has_method("_open_libuacan_lost_purse"), "WordTrailSession has libuacan step3 route method")
	_check(str(session.get("LIBUACAN_LOST_PURSE_SCENE")) == SCREEN_SCENE, "WordTrailSession LIBUACAN_LOST_PURSE_SCENE points at the new screen")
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


func _choice_answer_text(b: Button) -> String:
	for node: Node in b.find_children("*", "Label", true, false):
		var lbl: Label = node as Label
		if lbl != null and lbl.name.begins_with("ChoiceText_"):
			return lbl.text.replace("\n", " ").strip_edges()
	return b.text.replace("\n", " ").strip_edges()


func _find_choice(screen: Node, word: String) -> Button:
	for child: Node in screen.find_children("*", "Button", true, false):
		var b: Button = child as Button
		if b == null:
			continue
		if b.name.begins_with("Choice_") and b.text.strip_edges().to_lower() == word.strip_edges().to_lower():
			return b
		if (b.name == "ChoiceA" or b.name == "ChoiceB" or b.name == "ChoiceC") and _choice_answer_text(b) == word.strip_edges():
			return b
	return null


func _check_letter_once(screen: Node, word: String, letter: String, tag: String) -> void:
	var b: Button = _find_choice(screen, word)
	_check(b != null, "%s: choice '%s' found" % [tag, word])
	if b == null:
		return
	var ans: String = _choice_answer_text(b)
	for p: String in ["A. ", "B. ", "C. "]:
		_check(not ans.begins_with(p) and not b.text.begins_with(p),
			"%s: answer text carries no '%s' letter prefix" % [tag, p])
	_check(ans == word.strip_edges(), "%s: answer text is exactly the stored choice" % tag)
	_check(b.text == "", "%s: choice button text is empty (letter lives in the badge)" % tag)
	var badge: Node = screen.find_child("ChoiceBadge_%s" % letter, true, false)
	_check(badge != null, "%s: letter badge exists" % tag)
	var bl: Label = badge.find_child("ChoiceLetter_*", true, false) as Label if badge != null else null
	_check(bl != null and bl.text == letter, "%s: badge label is exactly '%s'" % [tag, letter])


func _choice_texts(screen: Node) -> Array[String]:
	var out: Array[String] = []
	var words: Array = screen.get("_choice_words") as Array
	for entry: Variant in words:
		out.append(str(entry))
	return out


func _sentence_text(screen: Node) -> String:
	var tokens: Node = screen.find_child("SentenceTokens", true, false)
	if tokens == null:
		return ""
	var out: String = ""
	for child: Node in tokens.get_children():
		if child is Label:
			out += (child as Label).text
		elif child.name == "BlankToken":
			# The graphical blank slot reconstructs as the data-level blank token.
			out += "_____ "
	return out.strip_edges()


func _blank_chip_width(screen: Node) -> float:
	var chip: Node = screen.find_child("BlankChip", true, false)
	if chip is Control:
		return maxf((chip as Control).custom_minimum_size.x, (chip as Control).get_combined_minimum_size().x)
	return 0.0


func _has_underscore_glyphs(screen: Node) -> bool:
	var tokens: Node = screen.find_child("SentenceTokens", true, false)
	if tokens == null:
		return false
	for node: Node in tokens.find_children("*", "Label", true, false):
		if (node as Label).text.contains("_____"):
			return true
	return false


func _click_choice(screen: Node, word: String) -> bool:
	var b: Button = _find_choice(screen, word)
	if b == null:
		return false
	b.pressed.emit()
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


func _reset_player() -> void:
	GameState.reset_progress()
	GameState.set_profile("TEST_PLAYER_ONLY", "boy")


func _test_intro_and_content() -> void:
	_reset_player()
	var screen: Control = await _make_screen()

	# Introduction: session/step/title/subtitle, the Lost Purse passage with its
	# speaker, target-word chips, the challenge, six instructions, START.
	_check(screen.find_child("IntroSessionLabel", true, false) == null, "intro no longer repeats the header session line")
	_check(screen.find_child("IntroStepLabel", true, false) == null, "intro no longer repeats the header step line")
	_check(_text_of(screen, "IntroTitleLabel") == "LIBUACAN COMMUNITY STORY HUNT", "intro title is the hero heading")
	_check(_text_of(screen, "IntroSubtitleLabel") == "Help return the lost purse to its owner!", "intro tagline invites the story hunt")
	_check(_text_of(screen, "SessionLabel") == "SESSION 7: LIBUACAN", "header still shows the session")
	_check(_text_of(screen, "StepLabel").find("STEP 3") != -1, "header shows STEP 3")
	_check(_text_of(screen, "SubtitleLabel") == "Read, Find, and Solve", "header shows the subtitle")
	_check(_text_of(screen, "StoryTitleLabel") == "The Lost Purse", "story panel shows the passage title")
	_check(_text_of(screen, "PassageText") == PASSAGE, "intro shows the exact Lost Purse passage")
	for target_word: String in ["the", "we", "was", "and", "said"]:
		_check(screen.find_child("TargetWord_%s" % target_word, true, false) != null,
			"target word chip '%s' exists" % target_word)
	_check(_text_of(screen, "ChallengeText") == "Can you find the words and solve the mystery?", "challenge text shown")
	_check(_text_of(screen, "InstructionText1") == "Read and listen to the sentence.", "instruction 1 shown")
	_check(_text_of(screen, "InstructionText2") == "Look at the highlighted blank.", "instruction 2 shown")
	_check(_text_of(screen, "InstructionText6") == "Complete all 20 items.", "instruction 6 shown")
	_check(_text_of(screen, "StartButton") == "START STORY HUNT", "START STORY HUNT button exists")
	_check(bool(screen.get("started")) == false, "activity has not started before START")
	_check(_text_of(screen, "ProgressLabel") == "0 / 20", "intro progress reads 0 / 20")

	# The intro speaker reads the whole passage and changes nothing else.
	var intro_speaker: Button = screen.find_child("IntroSpeakerButton", true, false) as Button
	_check(intro_speaker != null, "intro speaker exists")
	if intro_speaker != null:
		intro_speaker.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("speaker_press_count")) == 1, "intro speaker counts one press")
	_check(str(screen.get("last_audio_request")) == PASSAGE, "intro speaker requests the full passage")
	_check(bool(screen.get("started")) == false, "intro speaker does not start the activity")

	# Exact content loaded from the session data, both kinds in source order.
	var loaded: Array = screen.get("items") as Array
	_check(loaded.size() == TOTAL, "exactly 20 items loaded (got %d)" % loaded.size())
	var find_count: int = 0
	var question_count: int = 0
	for i: int in mini(loaded.size(), TOTAL):
		var item: Dictionary = loaded[i] as Dictionary
		var exp: Dictionary = EXPECTED[i] as Dictionary
		var choices: Array = item.get("choices", []) as Array
		_check(str(item.get("kind", "")) == str(exp.get("kind", "")), "item %d kind" % (i + 1))
		_check(str(item.get("section", "")) == str(exp.get("section", "")), "item %d section" % (i + 1))
		_check(str(item.get("answer", "")) == str(exp.get("answer", "")), "item %d answer key" % (i + 1))
		_check(choices.size() == 3, "item %d has exactly three choices" % (i + 1))
		_check(str(choices) == str(exp.get("choices", [])), "item %d choices keep the exact supplied order" % (i + 1))
		var answer_in_choices: bool = false
		for choice: Variant in choices:
			if str(choice).strip_edges().to_lower() == str(exp.get("answer", "")).strip_edges().to_lower():
				answer_in_choices = true
		_check(answer_in_choices, "item %d answer is among its choices" % (i + 1))
		_check(str(screen.call("_completed_sentence_for", item)) == str(exp.get("completed", "")), "item %d completed response" % (i + 1))
		if str(item.get("kind", "")) == "find_sentence":
			find_count += 1
			_check(str(item.get("sentence", "")) == str(exp.get("text", "")), "item %d sentence preserved" % (i + 1))
			_check(str(item.get("sentence", "")).to_lower().contains(str(exp.get("answer", "")).to_lower()),
				"item %d target word occurs in its sentence" % (i + 1))
			_check(str(screen.call("_blanked_sentence_for", item)) == str(exp.get("blanked", "")), "item %d blank replaces the target token (first occurrence, case-safe)" % (i + 1))
		else:
			question_count += 1
			_check(str(item.get("question", "")) == str(exp.get("text", "")), "item %d question preserved" % (i + 1))
	_check(find_count == 7, "7 find-the-word items (got %d)" % find_count)
	_check(question_count == 13, "13 question items (got %d)" % question_count)
	await _free_screen(screen)


func _answer_current_correctly(screen: Control) -> bool:
	var items: Array = screen.get("items") as Array
	var idx: int = int(screen.get("item_index"))
	if idx < 0 or idx >= items.size():
		return false
	var answer: String = str((items[idx] as Dictionary).get("answer", ""))
	return await _click_choice(screen, answer)


func _go_to_item(screen: Control, number: int) -> bool:
	var guard: int = 0
	while int(screen.get("item_index")) < number - 1 and guard < 30:
		guard += 1
		if not await _answer_current_correctly(screen):
			return false
		await get_tree().process_frame
		if not await _click_named(screen, "NextButton"):
			return false
	return int(screen.get("item_index")) == number - 1


func _test_mechanics_flow() -> void:
	_reset_player()
	var screen: Control = await _make_screen()
	await _click_named(screen, "StartButton")

	# Item 1 (find): highlighted blank, section prompt, blanked sentence spoken,
	# no NEXT yet, speaker live, purse picture beside the sentence.
	_check(bool(screen.get("started")), "START STORY HUNT begins the activity")
	_check(_text_of(screen, "ProgressLabel") == "1 / 20", "progress starts at 1 / 20")
	_check(_text_of(screen, "BoardPrompt") == "Read the sentence and tap the correct word.", "find prompt is the section instruction")
	_check(_choice_texts(screen) == ["found", "we", "purse"], "item 1 choices found / we / purse")
	_check(screen.find_child("BlankToken", true, false) != null, "item 1 shows the highlighted blank")
	_check(_sentence_text(screen).contains("_____ found a purse"), "item 1 blank opens the sentence")
	_check(str(screen.get("last_audio_request")) == "_____ found a purse near the Libuacan Cold Spring.", "item 1 blanked sentence is spoken on load")
	var next: Button = screen.find_child("NextButton", true, false) as Button
	_check(next != null and not next.visible, "NEXT is unavailable before a correct answer")
	var speaker: Button = screen.find_child("SpeakerButton", true, false) as Button
	_check(speaker != null and not speaker.disabled, "speaker replay is available before answering")
	_check(screen.find_child("PursePicture", true, false) != null, "purse picture is beside the sentence (landscape)")
	var purse_viewport: Node = screen.find_child("PurseViewport", true, false)
	_check(purse_viewport is SubViewport and (purse_viewport as SubViewport).own_world_3d and (purse_viewport as SubViewport).transparent_bg, "purse renders in its own transparent 3D viewport")
	_check(screen.find_child("LostPurseModel", true, false) != null or screen.find_child("LostPurseBody", true, false) != null, "a 3D purse object is built (model or procedural fallback)")
	_check(not _has_underscore_glyphs(screen), "the blank is graphical, with no underscore glyphs in any label")
	var chip_node: Node = screen.find_child("BlankChip", true, false)
	_check(chip_node is Control and not (chip_node is Panel) and not (chip_node is PanelContainer), "blank slot is a custom-drawn control, not a Panel")
	if chip_node is Control:
		_check(not (chip_node as Control).has_theme_stylebox_override("panel"), "underline carries no filled panel stylebox override (no rectangular fill)")
	var blank_w_we: float = _blank_chip_width(screen)
	_check(blank_w_we > 0.0, "item 1 ('we') blank slot has a measured width")
	var banner_node: Node = screen.find_child("FeedbackBanner", true, false)
	_check(banner_node != null and (banner_node as Control).custom_minimum_size.y > 0.0, "feedback banner reserves its slot before answering")
	_check(_text_of(screen, "FeedbackHeadline") == "", "feedback headline is empty while idle")
	_check(screen.find_child("GuideFlank", true, false) != null, "GuideFlank reserve exists in play")
	_check(screen.find_child("SpringWater", true, false) != null, "production spring water backdrop exists")

	# Speaker replay re-reads the blanked sentence.
	if speaker != null:
		speaker.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("speaker_press_count")) == 1, "speaker replay counts one press")
	_check(str(screen.get("last_audio_request")) == "_____ found a purse near the Libuacan Cold Spring.", "speaker replay speaks the blanked sentence again")

	# Wrong tap: retry semantics -- item stays open, nothing revealed, only that
	# choice is spent, first-try scoring is lost for this item.
	await _click_choice(screen, "found")
	_check(not bool(screen.get("answered")), "a wrong tap does not answer the item")
	_check(bool(screen.get("tried_wrong")), "a wrong tap marks the item tried")
	_check(int(screen.get("score")) == 0, "a wrong answer scores nothing")
	_check(int(screen.get("incorrect")) == 1, "the missed item counts once as incorrect")
	_check(str(screen.get("displayed_sentence")) == "", "no completed sentence is revealed after a wrong tap")
	_check(str(screen.get("last_audio_request")) == "_____ found a purse near the Libuacan Cold Spring.", "wrong tap does not speak the answer")
	var feedback: String = _text_of(screen, "FeedbackLabel")
	_check(feedback.find("Try again") != -1 and feedback.find("found") != -1, "wrong feedback is gentle retry naming the tap")
	_check(_text_of(screen, "FeedbackHeadline") == "NOT QUITE! TRY AGAIN!", "wrong headline invites another try")
	_check(_text_of(screen, "FeedbackBadgeLabel") == "✕", "wrong badge shows the cross indicator")
	var spent: Button = _find_choice(screen, "found")
	_check(spent != null and spent.disabled, "the tapped wrong choice is spent")
	_check(_find_choice(screen, "we") != null and not _find_choice(screen, "we").disabled, "the correct choice stays live after a wrong tap")
	next = screen.find_child("NextButton", true, false) as Button
	_check(next != null and not next.visible, "NEXT stays hidden after a wrong tap")

	# Re-tapping the spent choice cannot submit twice.
	await _click_choice(screen, "found")
	_check(int(screen.get("submission_count")) == 1, "a spent choice cannot resubmit the item")
	_check(int(screen.get("incorrect")) == 1, "re-tapping a spent choice cannot double-count the miss")

	# Correct tap after a wrong one: locks, reveals the capitalised completed
	# sentence, reads it aloud, but scores nothing (not first try).
	await _click_choice(screen, "we")
	_check(bool(screen.get("answered")), "a correct tap answers the item")
	_check(int(screen.get("score")) == 0, "correct after a wrong tap does not score")
	_check(str(screen.get("displayed_sentence")) == "We found a purse near the Libuacan Cold Spring.", "completed sentence capitalises the sentence-opening word")
	_check(_sentence_text(screen) == "We found a purse near the Libuacan Cold Spring.", "completed sentence is displayed with its case")
	_check(screen.find_child("BlankToken", true, false) == null, "blank is replaced after the correct tap")
	_check(screen.find_child("TargetToken0", true, false) != null, "inserted word is highlighted")
	_check(str(screen.get("last_audio_request")) == "We found a purse near the Libuacan Cold Spring.", "completed sentence is read aloud")
	_check(_text_of(screen, "FeedbackLabel").find("correct") != -1, "correct feedback is shown after retry")
	_check(_text_of(screen, "FeedbackHeadline") == "EXCELLENT! CORRECT ANSWER!", "correct headline celebrates the answer")
	_check(_text_of(screen, "FeedbackBadgeLabel") == "✓", "correct badge shows the checkmark")
	for word: String in ["found", "we", "purse"]:
		var board: Button = _find_choice(screen, word)
		_check(board != null and board.disabled, "choice '%s' locks after the correct tap" % word)

	# Further taps cannot change the locked item; speaker replays the completion.
	await _click_choice(screen, "purse")
	_check(int(screen.get("submission_count")) == 2, "locked taps cannot resubmit the item")
	_check(int(screen.get("score")) == 0, "locked taps cannot change the score")

	# Item 2 first-try correct scores; item 3 blanks the middle token.
	await _click_named(screen, "NextButton")
	await _click_choice(screen, "the")
	_check(int(screen.get("score")) == 1, "first-try correct answer scores")
	await _click_named(screen, "NextButton")
	_check(int(screen.get("item_index")) == 2, "advanced to item 3")
	_check(_text_of(screen, "ProgressLabel") == "3 / 20", "progress reads 3 / 20")
	_check(_sentence_text(screen).contains("_____") and _sentence_text(screen).contains("wet,"), "item 3 blank sits before 'wet,' (comma kept on its word)")
	_check(str(screen.get("last_audio_request")) == "The purse _____ wet, and a visitor said it belonged to her.", "item 3 blanked sentence is spoken on load")
	await _click_choice(screen, "was")
	_check(int(screen.get("score")) == 2, "item 3 first-try correct scores")
	_check(screen.find_child("TargetToken2", true, false) != null, "item 3 inserted word is highlighted at token 2")

	# Item 5's blank (said) is wider than item 1's (we): the slot is measured.
	_check(await _go_to_item(screen, 5), "reached item 5 through item 4")
	_check(_blank_chip_width(screen) > blank_w_we, "the 'said' blank slot is wider than the 'we' blank slot")
	_check(await _go_to_item(screen, 8), "reached item 8 through items 5-7")

	# Item 8 (question): question layout, story hint, retry then correct.
	_check(_text_of(screen, "BoardPrompt") == "Read the question and tap the correct answer.", "comprehension prompt is the section instruction")
	_check(_text_of(screen, "QuestionLabel") == "What did we find?", "item 8 shows the question")
	_check(_text_of(screen, "StoryHintLabel").find("We found a purse near the Libuacan Cold Spring.") != -1, "item 8 shows its story sentence hint")
	_check(screen.find_child("SentenceTokens", true, false) == null, "question items use the question layout, not sentence tokens")
	_check(_choice_texts(screen) == ["A purse", "A hat", "A book"], "item 8 choices in source order")
	_check(screen.find_child("ChoicesRow", true, false) is HBoxContainer, "item 8: landscape question choices are three-across")
	_check_letter_once(screen, "A purse", "A", "item 8")
	_check(str(screen.get("last_audio_request")) == "What did we find?", "item 8 question is spoken on load")
	var score_before_q: int = int(screen.get("score"))
	await _click_choice(screen, "A hat")
	_check(not bool(screen.get("answered")), "a wrong question tap keeps the item open")
	_check(_text_of(screen, "FeedbackLabel").find("Try again") != -1, "question wrong feedback invites a retry")
	_check(str(screen.get("displayed_sentence")) == "", "wrong question tap reveals nothing")
	await _click_choice(screen, "A purse")
	_check(bool(screen.get("answered")), "correct question tap answers the item")
	_check(int(screen.get("score")) == score_before_q, "question correct after a wrong tap does not score")
	_check(str(screen.get("displayed_sentence")) == "A purse", "correct answer text is the completed response")
	_check(_text_of(screen, "FeedbackLabel").find("A purse") != -1, "question feedback names the correct answer")
	_check(str(screen.get("last_audio_request")) == "What did we find? A purse", "question and answer are read aloud")

	# Item 13 (sequence): timeline strip present, nothing lit before answering.
	_check(await _go_to_item(screen, 12), "reached item 12 through items 9-11")
	_check_letter_once(screen, "We gave it to the caretaker.", "C", "item 12")
	_check(await _go_to_item(screen, 13), "reached item 13 (sequence) through items 9-12")
	_check(_text_of(screen, "BoardPrompt").find("first, next, last") != -1, "sequence prompt names the order words")
	_check(screen.find_child("SequenceStrip", true, false) != null, "sequence timeline strip is shown")
	_check(_text_of(screen, "SequenceLabel1") == "We found a purse.", "sequence event 1 text")
	_check(_text_of(screen, "SequenceLabel2") == "A visitor said it belonged to her.", "sequence event 2 text")
	_check(_text_of(screen, "SequenceLabel3") == "The caretaker helped return it to its owner.", "sequence event 3 text")
	_check(int(screen.get("sequence_progress")) == 0, "no sequence event is lit before item 13 is answered")
	await _click_choice(screen, "We gave the purse to the caretaker.")
	await _click_choice(screen, "We found a purse.")
	_check(int(screen.get("sequence_progress")) == 1, "first event lights after item 13")
	_check(bool(screen.get("answered")), "item 13 answered after retry")

	# Item 20 (final): special prompt, no story hint (choices are the sentences).
	await _click_named(screen, "NextButton")
	_check(await _go_to_item(screen, 20), "reached item 20 through items 14-19")
	_check(_text_of(screen, "BoardPrompt").find("Final Challenge") != -1, "final prompt announces the last challenge")
	_check(screen.find_child("StoryHintLabel", true, false) == null, "final item has no story hint that would give the answer away")
	_check(screen.find_child("SequenceStrip", true, false) == null, "sequence strip is gone after the sequence section")
	_check_letter_once(screen, "The purse was wet, and a visitor said it belonged to her.", "A", "item 20")
	await _click_choice(screen, "The purse was wet, and a visitor said it belonged to her.")
	_check(_text_of(screen, "FeedbackLabel").find("solved the mystery") != -1, "final correct feedback celebrates solving the mystery")
	next = screen.find_child("NextButton", true, false) as Button
	_check(next != null and next.visible and next.text == "FINISH", "item 20 offers FINISH after answering")
	await _free_screen(screen)


func _test_completion_and_save() -> void:
	_reset_player()
	GameState.record_word_trail_step("libuacan_cold_spring", "step1", 20, 20, [])
	GameState.record_word_trail_step("libuacan_cold_spring", "step2", 19, 20, ["we"])
	var stars_before: int = GameState.stars

	var screen: Control = await _make_screen()
	await _click_named(screen, "StartButton")

	# Item 1 wrong-then-correct (no score), items 2-20 first-try correct: 19/20.
	await _click_choice(screen, "found")
	await _click_choice(screen, "we")
	for item_number: int in range(2, TOTAL + 1):
		await _click_named(screen, "NextButton")
		_check(_text_of(screen, "ProgressLabel") == "%d / 20" % item_number,
			"progress reads %d / 20" % item_number)
		var ok: bool = await _answer_current_correctly(screen)
		_check(ok, "item %d correct choice tapped" % item_number)

	_check(bool(screen.get("completed")) == false, "not complete before item 20 is finished")
	await _click_named(screen, "NextButton")

	_check(bool(screen.get("completed")), "completed after item 20")
	_check(int(screen.get("score")) == 19, "final score is 19 with the item-1 retry")
	_check(int(screen.get("incorrect")) == 1, "final incorrect total is 1")
	_check(screen.find_child("CompletionPanel", true, false) != null, "completion panel is shown")
	_check(_text_of(screen, "CompletionTitle") == "MISSION COMPLETED!", "completion title")
	_check(_text_of(screen, "CompletionActivityTitle") == "Libuacan Community Story Hunt", "completion shows the activity title")
	_check(_text_of(screen, "CompletionMessage").find("Story Detective") != -1, "completion message celebrates the story detective")
	_check(_text_of(screen, "CompletionProgress") == "20 / 20", "completion progress reads 20 / 20")
	_check(_text_of(screen, "CompletionScore").find("19 / 20") != -1, "completion shows the final score")
	_check(_text_of(screen, "CompletionCorrect").find("19") != -1, "completion shows the correct total")
	_check(_text_of(screen, "CompletionIncorrect").find("1") != -1, "completion shows the missed total")
	_check(_text_of(screen, "CompletionPractice") == "Answers to practice: we", "completion lists the missed word to practice")
	_check(screen.find_child("BackToLibuacanButton", true, false) != null, "BACK TO LIBUACAN return action exists")
	_check(screen.find_child("PracticeAgainButton", true, false) != null, "PRACTICE AGAIN action exists")

	# Save/progression integration: step3 recorded, nothing else changed.
	_check(GameState.word_trail_step_completed("libuacan_cold_spring", "step3"), "step3 recorded as completed")
	var rec: Dictionary = GameState.word_trail_step("libuacan_cold_spring", "step3")
	_check(int(rec.get("correct", 0)) == 19, "step3 stored correct is 19")
	_check(int(rec.get("total", 0)) == 20, "step3 stored total is 20")
	_check(int(rec.get("attempts", 0)) >= 1, "step3 attempts recorded")
	var missed_stored: Array = rec.get("missed", []) as Array
	_check(missed_stored.has("we"), "step3 stored missed names the wrong target word")
	_check(GameState.stars == stars_before, "SIMULATE awards no stars")
	_check(not GameState.is_mission_completed("libuacan_cold_spring"), "SIMULATE does not complete Libuacan")
	_check(not GameState.is_location_unlocked("school"), "SIMULATE does not unlock School")
	var step1: Dictionary = GameState.word_trail_step("libuacan_cold_spring", "step1")
	_check(int(step1.get("correct", 0)) == 20 and int(step1.get("total", 0)) == 20, "LEARN record keeps its 20 / 20")
	var step2: Dictionary = GameState.word_trail_step("libuacan_cold_spring", "step2")
	_check(int(step2.get("correct", 0)) == 19 and int(step2.get("total", 0)) == 20, "EXPLORE record keeps its 19 / 20")
	await _free_screen(screen)


func _test_replay_reset() -> void:
	_reset_player()
	var screen: Control = await _make_screen()
	await _click_named(screen, "StartButton")
	for item_number: int in TOTAL:
		await _answer_current_correctly(screen)
		await _click_named(screen, "NextButton")
	_check(bool(screen.get("completed")), "perfect run completes")
	_check(int(screen.get("score")) == 20, "perfect run scores 20")
	_check(int(screen.get("sequence_progress")) == 3, "perfect run lights all three sequence events")
	var rec1_sim: Dictionary = GameState.word_trail_step("libuacan_cold_spring", "step3")
	_check(int(rec1_sim.get("correct", 0)) == 20, "step3 stored 20 on the perfect run")
	_check(int(rec1_sim.get("attempts", 0)) >= 1, "step3 attempts recorded on the perfect run")
	var attempts1: int = int(rec1_sim.get("attempts", 0))

	await _click_named(screen, "PracticeAgainButton")
	_check(bool(screen.get("completed")) == false, "replay clears completion")
	_check(int(screen.get("item_index")) == 0, "replay resets to item 1")
	_check(int(screen.get("score")) == 0, "replay resets the score")
	_check(int(screen.get("incorrect")) == 0, "replay resets the miss count")
	_check(int(screen.get("sequence_progress")) == 0, "replay resets the sequence timeline")
	_check(bool(screen.get("tried_wrong")) == false, "replay resets retry state")
	_check(_text_of(screen, "ProgressLabel") == "1 / 20", "replay progress restarts at 1 / 20")

	for item_number: int in TOTAL:
		await _answer_current_correctly(screen)
		await _click_named(screen, "NextButton")
	var rec2: Dictionary = GameState.word_trail_step("libuacan_cold_spring", "step3")
	_check(int(rec2.get("correct", 0)) == 20, "best stored score stays 20 after replay")
	_check(int(rec2.get("attempts", 0)) >= attempts1 + 1, "replay increments stored attempts")
	await _free_screen(screen)


## The landscape no-scroll guarantee: on the tallest question boards (items
## 12/13/14/20) at every landscape size, after a correct answer the NEXT/FINISH
## button's rendered rect sits fully inside the viewport height -- no PageScroll
## needed to reach it. Portrait intentionally keeps its stacked scrolling
## layout and is excluded, exactly as in _test_responsive.
func _test_landscape_question_no_scroll() -> void:
	var resolutions: Array[Vector2] = [Vector2(1280, 720), Vector2(1024, 600), Vector2(800, 600)]
	for res: Vector2 in resolutions:
		get_window().size = Vector2i(int(res.x), int(res.y))
		get_viewport().content_scale_size = Vector2i(int(res.x), int(res.y))
		await get_tree().process_frame
		await get_tree().process_frame
		_reset_player()
		var screen: Control = await _make_screen()
		var label: String = "%dx%d" % [int(res.x), int(res.y)]
		await _click_named(screen, "StartButton")
		for item_number: int in [12, 13, 14, 20]:
			_check(await _go_to_item(screen, item_number),
				"%s: reached item %d" % [label, item_number])
			_check(await _answer_current_correctly(screen),
				"%s: item %d answered correctly" % [label, item_number])
			for _i: int in 4:
				await get_tree().process_frame
			await get_tree().process_frame
			if item_number == 13:
				_check(screen.find_child("SequenceStrip", true, false) != null,
					"%s item 13: SequenceStrip still present at this height" % label)
			for letter: String in ["A", "B", "C"]:
				var qb: Button = screen.find_child("Choice" + letter, true, false) as Button
				_check(qb != null and qb.custom_minimum_size.x >= 88.0 and qb.custom_minimum_size.y >= 88.0,
					"%s item %d: question choice %s meets the 88px floor" % [label, item_number, letter])
			var next_b: Button = screen.find_child("NextButton", true, false) as Button
			_check(next_b != null and next_b.visible,
				"%s item %d: NEXT/FINISH visible after correct answer" % [label, item_number])
			if next_b != null:
				var vh: float = get_viewport().get_visible_rect().size.y
				var r: Rect2 = next_b.get_global_rect()
				_check(r.end.y <= vh + 1.0,
					"%s item %d: NEXT bottom %.0f <= viewport height %.0f (no scroll)" % [label, item_number, r.end.y, vh])
				_check(r.size.y >= 88.0,
					"%s item %d: NEXT rendered height %.0f >= 88" % [label, item_number, r.size.y])
			if item_number < 20:
				_check(await _click_named(screen, "NextButton"),
					"%s: advanced past item %d" % [label, item_number])
		await _free_screen(screen)
	get_window().size = Vector2i(1280, 720)
	get_viewport().content_scale_size = Vector2i(1280, 720)


func _test_responsive() -> void:
	var resolutions: Array[Vector2] = [Vector2(1280, 720), Vector2(1024, 600), Vector2(800, 600), Vector2(600, 800)]
	for res: Vector2 in resolutions:
		# Both are needed headlessly: content_scale_size alone leaves the
		# visible rect square, so portrait/compact branches would never run.
		get_window().size = Vector2i(int(res.x), int(res.y))
		get_viewport().content_scale_size = Vector2i(int(res.x), int(res.y))
		await get_tree().process_frame
		await get_tree().process_frame
		_reset_player()
		var screen: Control = await _make_screen()
		var label: String = "%dx%d" % [int(res.x), int(res.y)]
		for node_name: String in ["IntroTitleLabel", "StartButton", "ProgressLabel", "ScoreLabel",
				"HomeButton", "PassageText", "StoryTitleLabel", "IntroSpeakerButton", "ChallengeText"]:
			_check(screen.find_child(node_name, true, false) != null,
				"%s: %s exists on the intro" % [label, node_name])
		if res == Vector2(1280, 720):
			var metrics: Dictionary = screen.get("layout_metrics") as Dictionary
			_check(bool(metrics.get("fits", false)), "%s: intro fits the viewport without scrolling" % label)
		var passage_label: Node = screen.find_child("PassageText", true, false)
		var passage_min_fs: int = 22
		if res == Vector2(1024, 600):
			passage_min_fs = 20
		elif res == Vector2(800, 600):
			passage_min_fs = 15
		elif res == Vector2(600, 800):
			passage_min_fs = 19
		_check(passage_label is Label and (passage_label as Label).get_theme_font_size("font_size") >= passage_min_fs,
			"%s: story text stays large (font >= %d)" % [label, passage_min_fs])
		await _click_named(screen, "StartButton")
		for node_name: String in ["SpeakerButton", "NextButton", "BoardPrompt", "SentenceTokens",
				"InstructionsPanel", "GuideFlank", "LibuacanBackdrop", "SpringWater", "ColdSpring"]:
			_check(screen.find_child(node_name, true, false) != null,
				"%s: %s exists in play" % [label, node_name])
		_check(_choice_texts(screen).size() == 3,
			"%s: three choices are shown" % label)
		var speaker: Button = screen.find_child("SpeakerButton", true, false) as Button
		if speaker != null:
			_check(speaker.custom_minimum_size.x >= 88.0 and speaker.custom_minimum_size.y >= 88.0,
				"%s: speaker meets the 88px touch target" % label)
		var choice: Button = _find_choice(screen, "we")
		if choice != null:
			_check(choice.custom_minimum_size.x >= 88.0 and choice.custom_minimum_size.y >= 88.0,
				"%s: choice buttons meet the 88px touch target" % label)
		var next_button: Button = screen.find_child("NextButton", true, false) as Button
		if next_button != null:
			_check(next_button.custom_minimum_size.y >= 88.0,
				"%s: NEXT meets the 88px touch target" % label)
		if res == Vector2(600, 800):
			_check(screen.find_child("InstructionsToggleButton", true, false) != null,
				"%s: portrait instructions toggle exists" % label)
			var body_node: Node = screen.find_child("InstructionsBody", true, false)
			_check(body_node != null and not (body_node as Control).visible,
				"%s: portrait instructions start collapsed" % label)
			await _click_named(screen, "InstructionsToggleButton")
			body_node = screen.find_child("InstructionsBody", true, false)
			_check(body_node != null and (body_node as Control).visible,
				"%s: portrait instructions expand from the toggle" % label)
		await _free_screen(screen)
	get_window().size = Vector2i(1280, 720)
	get_viewport().content_scale_size = Vector2i(1280, 720)

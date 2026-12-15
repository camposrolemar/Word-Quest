extends Node
## Headless regression checks for SESSION 7 LIBUACAN / Activity 4 - PLAY:
## Libuacan Word Quest.
##
## Verifies the exact supplied 20-item sequence (5 listen_choice, 5
## find_sentence, 5 fill_blank, 4 question, 1 sequence_events B-A-C), the
## retry answering rules (wrong tap spends one choice, item stays open,
## first-try-only scoring), one water drop per first-try correct, separate
## Word Recognition (1-15) / Comprehension (16-20) counters, the 16/20 pass
## gate (canonical recording + Libuacan completion + School unlock ONLY on
## pass), Review Mistakes with non-scoring practice, and landscape boards
## fitting the viewport without scrolling after answering.

const SCREEN_SCENE: String = "res://scenes/ui/LibuacanWordQuest.tscn"
const TOTAL: int = 20
const STORY: String = "We found a purse near the Libuacan Cold Spring. The purse was wet, and a visitor said it belonged to her. We gave it to the caretaker."
const SEQ_ORDER_TEXT: String = "We found a purse near the spring. The purse was given to the caretaker. The purse was returned to its owner."

## The exact supplied assessment: kind, section, category, text (spoken /
## sentence / question), choices in presentation order, answer, completed form.
const EXPECTED: Array = [
	{"kind": "listen_choice", "section": "tap_the_word", "category": "word", "text": "the", "answer": "the", "choices": ["was", "the", "we"], "completed": "the"},
	{"kind": "listen_choice", "section": "tap_the_word", "category": "word", "text": "and", "answer": "and", "choices": ["said", "and", "the"], "completed": "and"},
	{"kind": "listen_choice", "section": "tap_the_word", "category": "word", "text": "was", "answer": "was", "choices": ["was", "we", "said"], "completed": "was"},
	{"kind": "listen_choice", "section": "tap_the_word", "category": "word", "text": "said", "answer": "said", "choices": ["and", "the", "said"], "completed": "said"},
	{"kind": "listen_choice", "section": "tap_the_word", "category": "word", "text": "we", "answer": "we", "choices": ["we", "was", "and"], "completed": "we"},
	{"kind": "find_sentence", "section": "find_the_word", "category": "word", "text": "We found a purse.", "answer": "we", "choices": ["found", "purse", "we"], "completed": "We found a purse."},
	{"kind": "find_sentence", "section": "find_the_word", "category": "word", "text": "The purse was wet.", "answer": "the", "choices": ["purse", "the", "wet"], "completed": "The purse was wet."},
	{"kind": "find_sentence", "section": "find_the_word", "category": "word", "text": "The purse was wet.", "answer": "was", "choices": ["was", "purse", "the"], "completed": "The purse was wet."},
	{"kind": "find_sentence", "section": "find_the_word", "category": "word", "text": "The purse was wet, and a visitor said it belonged to her.", "answer": "and", "choices": ["visitor", "and", "purse"], "completed": "The purse was wet, and a visitor said it belonged to her."},
	{"kind": "find_sentence", "section": "find_the_word", "category": "word", "text": "A visitor said it belonged to her.", "answer": "said", "choices": ["belonged", "visitor", "said"], "completed": "A visitor said it belonged to her."},
	{"kind": "fill_blank", "section": "complete_sentence", "category": "word", "text": "___ found a purse.", "answer": "We", "choices": ["We", "Was", "Said"], "completed": "We found a purse."},
	{"kind": "fill_blank", "section": "complete_sentence", "category": "word", "text": "The purse ___ wet.", "answer": "was", "choices": ["and", "was", "we"], "completed": "The purse was wet."},
	{"kind": "fill_blank", "section": "complete_sentence", "category": "word", "text": "The visitor ___ it belonged to her.", "answer": "said", "choices": ["said", "we", "the"], "completed": "The visitor said it belonged to her."},
	{"kind": "fill_blank", "section": "complete_sentence", "category": "word", "text": "The purse was wet, ___ a visitor explained.", "answer": "and", "choices": ["and", "was", "the"], "completed": "The purse was wet, and a visitor explained."},
	{"kind": "fill_blank", "section": "complete_sentence", "category": "word", "text": "___ purse was returned to its owner.", "answer": "The", "choices": ["We", "The", "Said"], "completed": "The purse was returned to its owner."},
	{"kind": "question", "section": "story_question", "category": "comprehension", "text": "What did we find?", "answer": "A purse", "choices": ["A purse", "A ball", "A book"], "completed": "A purse"},
	{"kind": "question", "section": "story_question", "category": "comprehension", "text": "What was the problem?", "answer": "A purse was lost.", "choices": ["A purse was lost.", "The spring disappeared.", "The cottages were closed."], "completed": "A purse was lost."},
	{"kind": "question", "section": "story_question", "category": "comprehension", "text": "Who helped return the purse?", "answer": "The caretaker", "choices": ["The caretaker", "A shopkeeper", "A farmer"], "completed": "The caretaker"},
	{"kind": "question", "section": "story_question", "category": "comprehension", "text": "Which action shows honesty?", "answer": "Returning the purse to its owner", "choices": ["Keeping the purse", "Returning the purse to its owner", "Hiding the purse"], "completed": "Returning the purse to its owner"},
	{"kind": "sequence_events", "section": "final_sequence", "category": "comprehension", "text": "Arrange the events in the correct order.", "answer": "", "choices": [], "completed": SEQ_ORDER_TEXT},
]

var _errors: Array[String] = []


func _ready() -> void:
	LibuacanWordQuest.suppress_navigation = true
	ActivityReviewMode.set_test_override(false)
	_reset_player()
	await get_tree().process_frame

	_test_route_wiring()
	await _test_intro_and_content()
	await _test_mechanics_flow()
	await _test_completion_pass_and_save()
	await _test_below_target_and_review()
	await _test_replay_reset()
	await _test_responsive()
	await _test_landscape_question_no_scroll()

	LibuacanWordQuest.suppress_navigation = false
	ActivityReviewMode.clear_test_override()
	if _errors.is_empty():
		print("RESULT: PASS - Libuacan Word Quest delivers all 20 supplied items, drops, categories, the 16 pass gate, review and recording.")
		get_tree().quit(0)
	else:
		for err: String in _errors:
			print("   FAIL %s" % err)
		print("RESULT: FAIL - %d Libuacan Word Quest error(s)." % _errors.size())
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
	_check(ActivityOverlay3D.HOSTED_SCREENS.has(SCREEN_SCENE), "Word Quest registered in HOSTED_SCREENS")
	_check(ActivityOverlay3D.SELF_NAVIGATING_SCREENS.has(SCREEN_SCENE), "Word Quest registered in SELF_NAVIGATING_SCREENS")
	var session: Node = load("res://scenes/ui/WordTrailSession.tscn").instantiate()
	_check(session.has_method("_open_libuacan_word_quest"), "WordTrailSession has libuacan step4 route method")
	_check(str(session.get("LIBUACAN_WORD_QUEST_SCENE")) == SCREEN_SCENE, "WordTrailSession LIBUACAN_WORD_QUEST_SCENE points at the new screen")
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

	_check(_text_of(screen, "IntroTitleLabel") == "LIBUACAN WORD QUEST", "intro hero title")
	_check(_text_of(screen, "StoryTitleLabel") == "The Lost Purse", "story title")
	_check(_text_of(screen, "PassageText") == STORY, "intro shows the exact PLAY short story")
	for target_word: String in ["the", "we", "was", "and", "said"]:
		_check(screen.find_child("TargetWord_%s" % target_word, true, false) != null,
			"target word chip '%s' exists" % target_word)
	_check(_text_of(screen, "ChallengeText") == "Earn 16 or more correct answers to complete the Cold Spring Word Quest!", "challenge states the 16 goal")
	_check(_text_of(screen, "InstructionText1") == "Read the instruction displayed on the screen.", "instruction 1 shown")
	_check(_text_of(screen, "InstructionText6") == "Earn one water-drop badge for every correct answer.", "instruction 6 (water drops) shown")
	_check(_text_of(screen, "InstructionText8") == "Complete all 20 items.", "instruction 8 shown")
	_check(screen.find_child("InstructionText9", true, false) == null, "exactly eight instructions")
	_check(_text_of(screen, "StartButton") == "START CHALLENGE", "START CHALLENGE button exists")
	_check(_text_of(screen, "ProgressLabel") == "0 / 20", "intro progress reads 0 / 20")
	_check(_text_of(screen, "DropCountLabel") == "0 / 20", "drop counter starts at 0 / 20")
	_check(screen.find_child("DropIcon", true, false) != null, "header shows the water-drop icon")

	var intro_speaker: Button = screen.find_child("IntroSpeakerButton", true, false) as Button
	_check(intro_speaker != null, "intro speaker exists")
	if intro_speaker != null:
		intro_speaker.pressed.emit()
		await get_tree().process_frame
	_check(str(screen.get("last_audio_request")) == STORY, "intro speaker requests the full short story")

	var loaded: Array = screen.get("items") as Array
	_check(loaded.size() == TOTAL, "exactly 20 items loaded (got %d)" % loaded.size())
	_check(int(screen.get("pass_threshold")) == 16, "pass threshold is 16")
	var kind_counts: Dictionary = {}
	for i: int in mini(loaded.size(), TOTAL):
		var item: Dictionary = loaded[i] as Dictionary
		var exp: Dictionary = EXPECTED[i] as Dictionary
		var kind: String = str(item.get("kind", ""))
		kind_counts[kind] = int(kind_counts.get(kind, 0)) + 1
		_check(kind == str(exp.get("kind", "")), "item %d kind" % (i + 1))
		_check(str(item.get("section", "")) == str(exp.get("section", "")), "item %d section" % (i + 1))
		_check(str(item.get("category", "")) == str(exp.get("category", "")), "item %d category" % (i + 1))
		_check(str(screen.call("_completed_sentence_for", item)) == str(exp.get("completed", "")), "item %d completed form" % (i + 1))
		if kind == "sequence_events":
			var order: Array = item.get("order", []) as Array
			_check(str(order) == str(["B", "A", "C"]), "item 20 correct order is B-A-C")
			var events: Array = item.get("events", []) as Array
			_check(events.size() == 3, "item 20 has three events")
			_check(str((events[0] as Dictionary).get("text", "")) == "The purse was given to the caretaker.", "item 20 event A text")
			_check(str((events[1] as Dictionary).get("text", "")) == "We found a purse near the spring.", "item 20 event B text")
			_check(str((events[2] as Dictionary).get("text", "")) == "The purse was returned to its owner.", "item 20 event C text")
		else:
			var field: String = "spoken" if kind == "listen_choice" else ("question" if kind == "question" else "sentence")
			_check(str(item.get(field, "")) == str(exp.get("text", "")), "item %d %s preserved" % [i + 1, field])
			_check(str(item.get("answer", "")) == str(exp.get("answer", "")), "item %d answer key" % (i + 1))
			var choices: Array = item.get("choices", []) as Array
			_check(choices.size() == 3, "item %d has exactly three choices" % (i + 1))
			_check(str(choices) == str(exp.get("choices", [])), "item %d choices keep exact supplied order" % (i + 1))
	_check(int(kind_counts.get("listen_choice", 0)) == 5, "5 listen items")
	_check(int(kind_counts.get("find_sentence", 0)) == 5, "5 find items")
	_check(int(kind_counts.get("fill_blank", 0)) == 5, "5 fill items")
	_check(int(kind_counts.get("question", 0)) == 4, "4 question items")
	_check(int(kind_counts.get("sequence_events", 0)) == 1, "1 sequence item")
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

	# Item 1 (listen): big word, word audio request, retry, drop only first-try.
	_check(_text_of(screen, "BoardPrompt") == "Tap the word: the", "item 1 prompt names the target")
	_check(_text_of(screen, "BigWordLabel") == "the", "item 1 shows the big target word")
	_check(_choice_texts(screen) == ["was", "the", "we"], "item 1 choices")
	_check(screen.find_child("Choice_the", true, false) != null, "listen choices are plain word pills, not illustrated cards")
	_check(str(screen.get("last_audio_request")) == "the", "item 1 speaks the target word on load")
	_check(screen.find_child("SentenceTokens", true, false) == null, "listen items show no sentence tokens")
	await _click_choice(screen, "was")
	_check(not bool(screen.get("answered")), "listen wrong tap keeps the item open")
	_check(int(screen.get("drops")) == 0, "wrong tap earns no drop")
	await _click_choice(screen, "the")
	_check(bool(screen.get("answered")), "listen correct tap locks the item")
	_check(int(screen.get("drops")) == 0 and int(screen.get("score")) == 0, "correct after retry earns no drop")
	_check(_text_of(screen, "FeedbackHeadline") == "EXCELLENT! CORRECT ANSWER!", "correct headline shows")
	_check(_text_of(screen, "DropCountLabel") == "0 / 20", "drop counter unchanged after retry correct")

	# Item 2 first-try correct earns the first drop.
	await _click_named(screen, "NextButton")
	_check(_text_of(screen, "BigWordLabel") == "and", "item 2 big word")
	await _click_choice(screen, "and")
	_check(int(screen.get("drops")) == 1 and int(screen.get("word_recognition")) == 1, "first-try correct awards one drop and one word point")
	_check(_text_of(screen, "DropCountLabel") == "1 / 20", "drop counter updates immediately")
	await _click_choice(screen, "the")
	_check(int(screen.get("drops")) == 1, "locked taps cannot duplicate the drop")

	# Item 6 (find): full sentence, target highlighted, blanked narration.
	_check(await _go_to_item(screen, 6), "reached item 6 through items 3-5")
	_check(_text_of(screen, "BoardPrompt") == "Find the word we in the sentence:", "find prompt names the word")
	_check(_sentence_text(screen) == "We found a purse.", "find item shows the full sentence")
	_check(screen.find_child("TargetToken0", true, false) != null, "find target word is highlighted")
	_check(str(screen.get("last_audio_request")) == "_____ found a purse.", "find narration blanks the target word")
	_check(screen.find_child("PursePicture", true, false) != null, "3D purse sits beside the find sentence (landscape)")

	# Item 11 (fill): continuous underline, no glyphs, capitalised answer lands.
	_check(await _go_to_item(screen, 11), "reached item 11 through items 7-10")
	_check(_text_of(screen, "BoardPrompt") == "Complete the sentence:", "fill prompt")
	_check(screen.find_child("BlankToken", true, false) != null, "fill blank slot exists")
	_check(not _has_underscore_glyphs(screen), "fill blank is graphical with no underscore glyphs")
	var chip_node: Node = screen.find_child("BlankChip", true, false)
	_check(chip_node != null and not (chip_node is Panel) and not (chip_node is PanelContainer), "blank slot is the drawn underline control")
	if chip_node is Control:
		_check(not (chip_node as Control).has_theme_stylebox_override("panel"), "underline has no filled panel stylebox")
	_check(str(screen.get("last_audio_request")) == "_____ found a purse.", "fill narration speaks the blanked sentence (blank spoken by the audio helper)")
	await _click_choice(screen, "We")
	_check(str(screen.get("displayed_sentence")) == "We found a purse.", "fill completion inserts the capitalised answer")
	_check(screen.find_child("TargetToken0", true, false) != null, "inserted capitalised word highlighted")

	# Item 16 (illustrated cards): badge letter once, verbatim answer text.
	_check(await _go_to_item(screen, 16), "reached item 16 through items 12-15")
	_check(screen.find_child("ChoicesRow", true, false) is HBoxContainer, "item 16 choices are three-across in landscape")
	var badge_a: Node = screen.find_child("ChoiceBadge_A", true, false)
	_check(badge_a != null, "item 16 choice A has a letter badge")
	var badge_label: Label = badge_a.find_child("ChoiceLetter_A", true, false) as Label if badge_a != null else null
	_check(badge_label != null and badge_label.text == "A", "badge label is exactly the letter A")
	var btn_a: Button = _find_choice(screen, "A purse")
	_check(btn_a != null and btn_a.text == "", "choice A button text is empty (letter lives in the badge)")
	_check(screen.find_child("ChoicePicture_A", true, false) != null, "choice A shows its purse picture")
	_check(screen.find_child("ChoicePicture_C", true, false) != null, "choice C shows its book picture")
	await _click_choice(screen, "A ball")
	_check(not bool(screen.get("answered")), "illustrated wrong tap keeps the item open")
	_check(_text_of(screen, "FeedbackHeadline") == "NOT QUITE! TRY AGAIN!", "wrong headline shows")
	var drops_before: int = int(screen.get("drops"))
	await _click_choice(screen, "A purse")
	_check(bool(screen.get("answered")), "illustrated correct tap locks")
	_check(int(screen.get("drops")) == drops_before, "retry correct on item 16 earns no drop")

	# Item 20 sequencing: place B-A-C, wrong check first, then correct without drop.
	_check(await _go_to_item(screen, 20), "reached item 20 through items 17-19")
	_check(_text_of(screen, "BoardPrompt").find("first, next, last") != -1, "sequence prompt")
	_check(screen.find_child("SequenceSlot1", true, false) != null, "sequence slots exist")
	_check(screen.find_child("EventCard_B", true, false) != null, "event cards exist")
	var check_btn: Button = screen.find_child("CheckButton", true, false) as Button
	_check(check_btn != null and check_btn.disabled, "CHECK disabled until three events placed")
	await _click_named(screen, "EventCard_A")
	await _click_named(screen, "EventCard_B")
	await _click_named(screen, "EventCard_C")
	_check(str(screen.get("_seq_placed")) == str(["A", "B", "C"]), "placed order A-B-C")
	_check(_text_of(screen, "SequenceSlotText1") == "The purse was given to the caretaker.", "slot 1 shows event A text")
	check_btn = screen.find_child("CheckButton", true, false) as Button
	_check(check_btn != null and not check_btn.disabled, "CHECK enables at three placed")
	var drops_before_check: int = int(screen.get("drops"))
	var comp_before: int = int(screen.get("comprehension"))
	await _click_named(screen, "CheckButton")
	_check(not bool(screen.get("answered")), "wrong sequence is not accepted")
	_check(int(screen.get("_seq_wrong_checks")) == 1, "wrong CHECK counted once")
	_check(int(screen.get("drops")) == drops_before_check, "wrong CHECK earns no drop")
	_check(_text_of(screen, "FeedbackHeadline") == "NOT QUITE! TRY AGAIN!", "wrong CHECK shows retry banner")
	_check(str(screen.get("_seq_placed")) == str(["A", "B", "C"]), "placements stay editable after a wrong CHECK")
	# Reorder to B-A-C: take A back ([B,C]), take C back ([B]), place A, then C.
	await _click_named(screen, "EventCard_A")
	await _click_named(screen, "EventCard_C")
	await _click_named(screen, "EventCard_A")
	await _click_named(screen, "EventCard_C")
	_check(str(screen.get("_seq_placed")) == str(["B", "A", "C"]), "reordered to B-A-C")
	await _click_named(screen, "CheckButton")
	_check(bool(screen.get("answered")), "correct sequence locks the item")
	_check(int(screen.get("drops")) == drops_before_check, "correct after a wrong CHECK earns no drop (first-try rule)")
	_check(int(screen.get("comprehension")) == comp_before, "comprehension unchanged by retry sequence")
	_check(_text_of(screen, "FeedbackLabel").find("put the story in order") != -1, "sequence success feedback")
	await _free_screen(screen)


func _run_full(screen: Control, wrong_first_items: Array[int]) -> void:
	# Drives items 1..20: wrong-first items tap a wrong choice then the correct
	# one (no drop), everything else first-try correct. Item 20 uses the
	# tap-to-place + CHECK path in correct order.
	await _click_named(screen, "StartButton")
	for number: int in range(1, TOTAL + 1):
		if number == 20:
			await _click_named(screen, "EventCard_B")
			await _click_named(screen, "EventCard_A")
			await _click_named(screen, "EventCard_C")
			await _click_named(screen, "CheckButton")
		elif wrong_first_items.has(number):
			var items: Array = screen.get("items") as Array
			var item: Dictionary = items[number - 1] as Dictionary
			var answer: String = str(item.get("answer", ""))
			var wrong_word: String = ""
			for choice: Variant in item.get("choices", []) as Array:
				if str(choice) != answer:
					wrong_word = str(choice)
					break
			await _click_choice(screen, wrong_word)
			await _click_choice(screen, answer)
		else:
			await _answer_current_correctly(screen)
		await _click_named(screen, "NextButton")
		await get_tree().process_frame


func _test_completion_pass_and_save() -> void:
	_reset_player()
	GameState.record_word_trail_step("libuacan_cold_spring", "step1", 20, 20, [])
	GameState.record_word_trail_step("libuacan_cold_spring", "step2", 19, 20, ["we"])
	GameState.record_word_trail_step("libuacan_cold_spring", "step3", 19, 20, ["we"])
	var screen: Control = await _make_screen()
	await _run_full(screen, [1])
	_check(bool(screen.get("completed")), "run completes after item 20 is finished")
	_check(bool(screen.get("passed")), "19/20 passes the 16 threshold")
	_check(int(screen.get("drops")) == 19, "drops 19 with only item 1 retried")
	_check(int(screen.get("word_recognition")) == 14, "word recognition 14/15")
	_check(int(screen.get("comprehension")) == 5, "comprehension 5/5")
	_check(_text_of(screen, "CompletionTitle").find("COMPLETED") != -1, "pass panel title")
	_check(_text_of(screen, "CompletionWordScore") == "Word Recognition: 14 / 15", "pass panel word score")
	_check(_text_of(screen, "CompletionCompScore") == "Comprehension: 5 / 5", "pass panel comprehension score")
	_check(_text_of(screen, "CompletionDrops") == "Water drops: 19 / 20", "pass panel drops")
	_check(screen.find_child("ReviewMistakesButton", true, false) != null, "pass panel offers Review Mistakes for the one miss")
	_check(GameState.word_trail_step_completed("libuacan_cold_spring", "step4"), "step4 recorded on pass")
	var rec: Dictionary = GameState.word_trail_step("libuacan_cold_spring", "step4")
	_check(int(rec.get("correct", 0)) == 19 and int(rec.get("total", 0)) == 20, "step4 stored 19/20")
	_check(GameState.is_mission_completed("libuacan_cold_spring"), "pass completes Libuacan")
	_check(GameState.is_location_unlocked("school"), "pass unlocks School")
	_check(GameState.stars == 3, "19/20 banks 3 stars (ratio table)")
	var step3: Dictionary = GameState.word_trail_step("libuacan_cold_spring", "step3")
	_check(int(step3.get("correct", 0)) == 19, "SIMULATE record untouched by PLAY pass")
	await _free_screen(screen)


func _test_below_target_and_review() -> void:
	_reset_player()
	var screen: Control = await _make_screen()
	await _run_full(screen, [1, 2, 3, 4, 5])
	_check(bool(screen.get("completed")), "below-target run still reaches the result panel")
	_check(not bool(screen.get("passed")), "15/20 is below the 16 threshold")
	_check(int(screen.get("drops")) == 15, "drops 15 in the below-target run")
	_check(_text_of(screen, "CompletionTitle").find("GOOD EFFORT") != -1, "below-target panel does not claim completion")
	_check(_text_of(screen, "CompletionGoal").find("16") != -1, "below-target panel states the goal")
	_check(not GameState.word_trail_step_completed("libuacan_cold_spring", "step4"), "below target records no canonical step4 completion")
	_check(not GameState.is_mission_completed("libuacan_cold_spring"), "below target does not complete Libuacan")
	_check(not GameState.is_location_unlocked("school"), "below target does not unlock School")
	_check(GameState.stars == 0, "below target banks no stars")

	# Review list: grouped misses with answers, speaker, and practice tries.
	await _click_named(screen, "ReviewMistakesButton")
	_check(screen.find_child("ReviewMistakesPanel", true, false) != null, "review mistakes panel opens")
	_check(screen.find_child("WordRecognitionGroup", true, false) != null, "word recognition group shown")
	_check(screen.find_child("ComprehensionGroup", true, false) != null, "comprehension group shown")
	_check(screen.find_child("ReviewRow_Item1", true, false) != null, "missed item 1 row listed")
	_check(screen.find_child("ReviewRow_Item5", true, false) != null, "missed item 5 row listed")
	_check(screen.find_child("ReviewNone_Comprehension", true, false) != null, "empty comprehension group reads no mistakes")
	_check(_text_of(screen, "MistakeAnswer1") == "the", "review row shows the correct answer for item 1")
	_check(_text_of(screen, "MistakePrompt1").find("the") != -1, "review row shows the prompt for item 1")
	await _click_named(screen, "MistakeSpeaker1")
	_check(str(screen.get("last_audio_request")) == "the", "review speaker reads the missed word")
	await _click_named(screen, "MistakeTry1")
	_check(bool(screen.get("in_practice")), "TRY enters practice mode")
	_check(_text_of(screen, "BigWordLabel") == "the", "practice shows item 1 again")
	await _click_choice(screen, "was")
	_check(int(screen.get("drops")) == 15, "practice wrong tap changes no drops")
	await _click_choice(screen, "the")
	_check(bool(screen.get("answered")), "practice correct tap locks the practice item")
	_check(int(screen.get("drops")) == 15 and int(screen.get("score")) == 15, "practice correct changes no score")
	_check(_text_of(screen, "NextButton") == "BACK TO LIST", "practice NEXT reads BACK TO LIST")
	await _click_named(screen, "NextButton")
	_check(screen.find_child("ReviewMistakesPanel", true, false) != null, "BACK TO LIST returns to the review list")
	_check(_text_of(screen, "ReviewItemBadgeLabel1") == "✓", "practiced row ticks green")
	_check(int(screen.get("drops")) == 15, "review practice preserved the original score")
	await _free_screen(screen)


func _test_replay_reset() -> void:
	_reset_player()
	var screen: Control = await _make_screen()
	await _run_full(screen, [])
	_check(bool(screen.get("completed")) and bool(screen.get("passed")), "perfect run passes")
	_check(int(screen.get("drops")) == 20 and int(screen.get("word_recognition")) == 15 and int(screen.get("comprehension")) == 5, "perfect run counters 20 = 15 + 5")
	var attempts1: int = int(GameState.word_trail_step("libuacan_cold_spring", "step4").get("attempts", 0))
	await _click_named(screen, "PracticeAgainButton")
	_check(not bool(screen.get("completed")) and int(screen.get("item_index")) == 0, "replay resets to item 1")
	_check(int(screen.get("drops")) == 0 and int(screen.get("word_recognition")) == 0 and int(screen.get("comprehension")) == 0, "replay resets counters")
	_check(_text_of(screen, "DropCountLabel") == "0 / 20", "replay resets the drop counter display")
	await _free_screen(screen)
	_check(int(GameState.word_trail_step("libuacan_cold_spring", "step4").get("attempts", 0)) >= attempts1, "stored attempts never decrease")


func _test_responsive() -> void:
	var resolutions: Array[Vector2] = [Vector2(1280, 720), Vector2(1024, 600), Vector2(800, 600), Vector2(600, 800)]
	for res: Vector2 in resolutions:
		get_window().size = Vector2i(int(res.x), int(res.y))
		get_viewport().content_scale_size = Vector2i(int(res.x), int(res.y))
		await get_tree().process_frame
		await get_tree().process_frame
		_reset_player()
		var screen: Control = await _make_screen()
		var label: String = "%dx%d" % [int(res.x), int(res.y)]
		for node_name: String in ["IntroTitleLabel", "StartButton", "ProgressLabel", "DropCountLabel",
				"HomeButton", "PassageText", "StoryTitleLabel", "IntroSpeakerButton", "ChallengeText"]:
			_check(screen.find_child(node_name, true, false) != null,
				"%s: %s exists on the intro" % [label, node_name])
		if res == Vector2(1280, 720):
			var metrics: Dictionary = screen.get("layout_metrics") as Dictionary
			_check(bool(metrics.get("fits", false)), "%s: intro fits the viewport without scrolling" % label)
		await _click_named(screen, "StartButton")
		for node_name: String in ["SpeakerButton", "NextButton", "BoardPrompt", "BigWordLabel",
				"InstructionsPanel", "GuideFlank", "LibuacanBackdrop", "SpringWater", "ColdSpring"]:
			_check(screen.find_child(node_name, true, false) != null,
				"%s: %s exists in play" % [label, node_name])
		var speaker: Button = screen.find_child("SpeakerButton", true, false) as Button
		if speaker != null:
			_check(speaker.custom_minimum_size.x >= 88.0 and speaker.custom_minimum_size.y >= 88.0,
				"%s: speaker meets the 88px touch target" % label)
		var choice: Button = _find_choice(screen, "the")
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


## Landscape no-scroll proof: on the tallest boards (long-choice questions and
## the sequence finale), after a correct answer NEXT/FINISH sits fully inside
## the viewport height at every landscape size -- no PageScroll needed.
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
		for item_number: int in [17, 19, 20]:
			_check(await _go_to_item(screen, item_number),
				"%s: reached item %d" % [label, item_number])
			if item_number == 20:
				await _click_named(screen, "EventCard_B")
				await _click_named(screen, "EventCard_A")
				await _click_named(screen, "EventCard_C")
				await _click_named(screen, "CheckButton")
			else:
				_check(await _answer_current_correctly(screen),
					"%s: item %d answered correctly" % [label, item_number])
			for _i: int in 4:
				await get_tree().process_frame
			await get_tree().process_frame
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
			if item_number == 20:
				_check(screen.find_child("SequenceSlotsPanel", true, false) != null,
					"%s item 20: sequence slots present at this height" % label)
			if item_number < 20:
				_check(await _click_named(screen, "NextButton"),
					"%s: advanced past item %d" % [label, item_number])
		await _free_screen(screen)
	get_window().size = Vector2i(1280, 720)
	get_viewport().content_scale_size = Vector2i(1280, 720)

class_name SentenceBuildActivity
extends ActivityBase
## Day 7 Libuacan Cold Spring: construct a sentence from word tiles.

func title() -> String:
	return "Sentence Construction"

func instruction() -> String:
	return "Build a meaningful sentence from the word tiles."

func is_choice_based() -> bool:
	return false

func uses_token_tray() -> bool:
	return true

func requires_all_tokens(item: Dictionary) -> bool:
	return true

func prompt(item: Dictionary) -> String:
	var clue: String = str(item.get("prompt", "Build the sentence."))
	return clue

func tokens(item: Dictionary) -> PackedStringArray:
	return _tokens_from(item)

func answer(item: Dictionary) -> String:
	return " ".join(PackedStringArray(item.get("correct_order", []) as Array))

func check(item: Dictionary, submission: Variant) -> bool:
	return _matches(item, submission)

func hint(item: Dictionary) -> String:
	var seed: String = str(item.get("expected_sentence", ""))
	if not seed.is_empty():
		return "It should read something like: %s" % seed
	return "Start with the word that begins the sentence, then build it in order."

func success_feedback(item: Dictionary) -> String:
	return "You built a proper sentence. Excellent work!"

func retry_feedback(item: Dictionary) -> String:
	return "That order does not read as a sentence yet. Try again!"
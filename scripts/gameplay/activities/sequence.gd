class_name SequenceActivity
extends ActivityBase
## Day 2 Road: order the jumbled word cards into the correct sentence.

func title() -> String:
	return "Sentence Sequencing"

func instruction() -> String:
	return "Tap the word cards in the right order to build the sentence."

func is_choice_based() -> bool:
	return false

func uses_token_tray() -> bool:
	return true

func requires_all_tokens(item: Dictionary) -> bool:
	return true

func prompt(item: Dictionary) -> String:
	return str(item.get("prompt", "Build this sentence:"))

func tokens(item: Dictionary) -> PackedStringArray:
	return _tokens_from(item)

func answer(item: Dictionary) -> String:
	return " ".join(PackedStringArray(item.get("correct_order", []) as Array))

func check(item: Dictionary, submission: Variant) -> bool:
	return _matches(item, submission)

func success_feedback(item: Dictionary) -> String:
	return "Great ordering! That reads like a real sentence."

func retry_feedback(item: Dictionary) -> String:
	return "That order is jumbled. Try starting with the word that begins the sentence."

func hint(item: Dictionary) -> String:
	return "It ends with: %s" % _last_token(item)
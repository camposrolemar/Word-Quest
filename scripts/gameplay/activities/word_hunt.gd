class_name WordHuntActivity
extends ActivityBase
## Day 5 Farm: find the target word inside a sentence.

func title() -> String:
	return "Word Hunt"

func instruction() -> String:
	return "Read the sentence, then pick the word hiding inside it."

func prompt(item: Dictionary) -> String:
	return str(item.get("sentence", ""))

func options(item: Dictionary) -> Array[String]:
	return _string_list(item, "distractors")

func answer(item: Dictionary) -> String:
	return str(item.get("target_word", ""))

func check(item: Dictionary, submission: Variant) -> bool:
	return str(submission).to_lower().strip_edges() == answer(item).to_lower().strip_edges()

func hint(item: Dictionary) -> String:
	return "Look for the word '%s' inside the sentence." % answer(item)

func success_feedback(item: Dictionary) -> String:
	return "You found it! Good hunting."

func retry_feedback(item: Dictionary) -> String:
	return "Not there this time. Read the sentence slowly and look again."
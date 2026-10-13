class_name MixedReviewActivity
extends ActivityBase
## Day 8 School: final mixed review across the skills taught earlier.
##
## The item may carry any of the choice-based shapes used by earlier days (a word hunt
## sentence, a meaning match, or a missing word in a sentence), so this mechanic
## normalises all three behind one interface.

func title() -> String:
	return "Final Review"

func instruction() -> String:
	return "Final review! Show what you have learned."

func prompt(item: Dictionary) -> String:
	if item.has("sentence") and not str(item.get("sentence", "")).is_empty():
		return "Find the word: %s" % str(item.get("sentence", ""))
	if item.has("word") and not str(item.get("word", "")).is_empty():
		return "Choose the meaning of '%s'." % str(item.get("word", ""))
	var sentence: String = str(item.get("prompt_sentence", "")).strip_edges()
	if not sentence.is_empty():
		return sentence
	return str(item.get("prompt", ""))

func options(item: Dictionary) -> Array[String]:
	return _string_list(item, "distractors")

func answer(item: Dictionary) -> String:
	if not str(item.get("target_word", "")).strip_edges().is_empty():
		return str(item.get("target_word", ""))
	if not str(item.get("correct_meaning", "")).strip_edges().is_empty():
		return str(item.get("correct_meaning", ""))
	return str(item.get("correct_answer", ""))

func check(item: Dictionary, submission: Variant) -> bool:
	return str(submission).to_lower().strip_edges() == answer(item).to_lower().strip_edges()

func hint(item: Dictionary) -> String:
	if item.has("sentence"):
		return "Look for the word inside the sentence."
	if item.has("word"):
		return "Say '%s' out loud, then read each meaning." % str(item.get("word", ""))
	return "Think back to the place in the village where you practised this."

func success_feedback(item: Dictionary) -> String:
	return "Correct! That is exactly right."

func retry_feedback(item: Dictionary) -> String:
	return "Not quite. Take another look and try again!"

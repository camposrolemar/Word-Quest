class_name MeaningMatchActivity
extends ActivityBase
## Day 4 Sari-Sari Store: match a word to its meaning.

func title() -> String:
	return "Meaning Match-Up"

func instruction() -> String:
	return "Pick the meaning that matches the word."

func prompt(item: Dictionary) -> String:
	return str(item.get("prompt", str(item.get("word", ""))))

func options(item: Dictionary) -> Array[String]:
	return _string_list(item, "distractors")

func answer(item: Dictionary) -> String:
	return str(item.get("correct_meaning", ""))

func check(item: Dictionary, submission: Variant) -> bool:
	return str(submission).to_lower().strip_edges() == answer(item).to_lower().strip_edges()

func hint(item: Dictionary) -> String:
	return "The word is %s. Say it out loud, then read each meaning." % str(item.get("word", ""))

func retry_feedback(item: Dictionary) -> String:
	return "Not that meaning. Think about when you would use this word at the store."
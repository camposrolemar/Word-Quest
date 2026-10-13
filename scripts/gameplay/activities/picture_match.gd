class_name PictureMatchActivity
extends ActivityBase
## Day 1 Home: match a described picture to its word.

func title() -> String:
	return "Picture and Word Matching"

func instruction() -> String:
	return "Read the picture clue, then pick the word that names it."

func prompt(item: Dictionary) -> String:
	return str(item.get("prompt", ""))

func success_feedback(item: Dictionary) -> String:
	return "Yes! You matched the picture to the right word."

func retry_feedback(item: Dictionary) -> String:
	return "Not that one. Try reading each word and thinking which one fits."

func hint(item: Dictionary) -> String:
	return "The picture shows: %s" % str(item.get("prompt", ""))

func check(item: Dictionary, submission: Variant) -> bool:
	return str(submission).to_lower().strip_edges() == answer(item).to_lower().strip_edges()
class_name OddOneOutActivity
extends ActivityBase
## Day 6 Gymnasium: find the word that does not belong.

func title() -> String:
	return "Odd One Out"

func instruction() -> String:
	return "Four of these words belong together. Pick the one that does not fit."

func prompt(item: Dictionary) -> String:
	var words: Array = item.get("words", []) as Array
	var shown: PackedStringArray = PackedStringArray()
	for word: Variant in words:
		shown.append(str(word))
	return "  ".join(shown)

func options(item: Dictionary) -> Array[String]:
	var words: Array = item.get("words", []) as Array
	var out: Array[String] = []
	var odd: String = str(item.get("odd_word", ""))
	for word: Variant in words:
		if str(word).to_lower() == odd.to_lower():
			continue
		out.append(str(word))
	return out

func answer(item: Dictionary) -> String:
	return str(item.get("odd_word", ""))

func check(item: Dictionary, submission: Variant) -> bool:
	return str(submission).to_lower().strip_edges() == answer(item).to_lower().strip_edges()

func hint(item: Dictionary) -> String:
	var note: String = str(item.get("rationale", ""))
	if note.is_empty():
		note = "Say each word out loud and listen to the sounds."
	return note

func retry_feedback(item: Dictionary) -> String:
	return "Almost! Listen to how each word starts. Three of them sound alike."
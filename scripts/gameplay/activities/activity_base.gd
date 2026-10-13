class_name ActivityBase
extends RefCounted
## Contract every WORD QUEST activity mechanic implements.
##
## Gameplay layer, no scene or presentation knowledge: an activity describes how to
## prompt, present, check and hint one item, and the session screen turns that into
## controls. Keeping the logic here is what lets a mechanic be unit-tested and stops
## every location collapsing into one generic question template.

## Player-facing name of the mechanic.
func title() -> String:
	return "Activity"


## Short child-friendly instruction shown above the item.
func instruction() -> String:
	return ""


## True when the learner picks from fixed choices; false when the learner builds or
## orders something. The session screen renders a different control set either way.
func is_choice_based() -> bool:
	return true


## The prompt text for one item.
func prompt(item: Dictionary) -> String:
	return str(item.get("prompt", ""))


## Choice labels for a choice-based item.
func options(item: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for value: Variant in item.get("distractors", []) as Array:
		out.append(str(value))
	return out


## Word tiles for an ordering or building item.
func tokens(item: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for value: Variant in item.get("tokens", []) as Array:
		out.append(str(value))
	return out


## The answer the learner must produce. Never shown directly in the UI.
func answer(item: Dictionary) -> String:
	return str(item.get("correct_answer", ""))


## Validates a submission. `submission` is a String for choice-based mechanics and a
## PackedStringArray (or Array) of chosen tokens for ordering and sorting ones.
func check(item: Dictionary, submission: Variant) -> bool:
	return false


## Optional gentle nudge, shown at most once per item.
func hint(item: Dictionary) -> String:
	return ""


## Praise or encouragement after a correct answer. Never shames a wrong answer.
func success_feedback(item: Dictionary) -> String:
	return "That's right! Well done."


## Gentle, understandable response to a wrong answer. Deliberately never punitive or
## frightening: no points loss, no failure state, no loud alarm.
func retry_feedback(item: Dictionary) -> String:
	return "Not quite. Take another look and try again!"

## Whether this mechanic reveals a fixed number of tiles for the learner to arrange.
func uses_token_tray() -> bool:
	return not is_choice_based()


## Tokens already placed by default (empty for a fresh ordering item).
func initial_selection(item: Dictionary) -> PackedStringArray:
	return PackedStringArray()


## Whether every token must be used, i.e. the answer is a full permutation.
func requires_all_tokens(item: Dictionary) -> bool:
	return false


# --- shared helpers used by the concrete mechanics ----------------------------
#
# These live on the base so ordering, building and sorting mechanics all read a token
# list and compare a submission the same way, instead of each re-implementing it.

func _tokens_from(item: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for value: Variant in item.get("tokens", []) as Array:
		out.append(str(value))
	return out


func _string_list(item: Dictionary, key: String) -> Array[String]:
	var out: Array[String] = []
	for value: Variant in item.get(key, []) as Array:
		out.append(str(value))
	return out


## True when the submitted tiles are exactly the approved order, same length and
## case-insensitively identical. A partial submission is never accepted as correct.
func _matches(item: Dictionary, submission: Variant) -> bool:
	var chosen: PackedStringArray = PackedStringArray()
	if typeof(submission) == TYPE_PACKED_STRING_ARRAY:
		chosen = submission
	elif typeof(submission) == TYPE_ARRAY:
		for value: Variant in submission as Array:
			chosen.append(str(value))
	else:
		return false

	var expected: PackedStringArray = PackedStringArray()
	for value: Variant in item.get("correct_order", []) as Array:
		expected.append(str(value))

	if chosen.size() != expected.size() or expected.is_empty():
		return false
	for index: int in expected.size():
		if chosen[index].to_lower().strip_edges() != expected[index].to_lower().strip_edges():
			return false
	return true


func _last_token(item: Dictionary) -> String:
	var order: Array = item.get("correct_order", []) as Array
	if order.is_empty():
		return ""
	return str(order[order.size() - 1])

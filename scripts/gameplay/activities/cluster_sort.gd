class_name ClusterSortActivity
extends ActivityBase
## Day 6 Gymnasium: sort CCVC words into their consonant-cluster baskets.

func title() -> String:
	return "Sort the Word Families"

func instruction() -> String:
	return "Send each word to the basket it belongs in."

func is_choice_based() -> bool:
	return false

func uses_token_tray() -> bool:
	return true

func requires_all_tokens(item: Dictionary) -> bool:
	return true

func prompt(item: Dictionary) -> String:
	return "Sort these words."

func tokens(item: Dictionary) -> PackedStringArray:
	return _tokens_from(item)

## The buckets a learner sorts into, derived from the approved cluster assignments.
func buckets(item: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var clusters: Dictionary = item.get("clusters", {}) as Dictionary
	for word: Variant in clusters:
		var cluster: String = str(clusters[word])
		if not out.has(cluster):
			out.append(cluster)
	return out

## Correct bucket for one word.
func bucket_for(item: Dictionary, word: String) -> String:
	var clusters: Dictionary = item.get("clusters", {}) as Dictionary
	for key: Variant in clusters:
		if str(key).to_lower() == word.to_lower():
			return str(clusters[key])
	return ""

func answer(item: Dictionary) -> String:
	return " | ".join(buckets(item))

## Submission is an Array of Dictionaries: { "word": String, "bucket": String }.
func check(item: Dictionary, submission: Variant) -> bool:
	if typeof(submission) != TYPE_ARRAY:
		return false
	var clusters: Dictionary = item.get("clusters", {}) as Dictionary
	var seen: Dictionary = {}
	for entry: Variant in submission as Array:
		if typeof(entry) != TYPE_DICTIONARY:
			return false
		var pair: Dictionary = entry
		var word: String = str(pair.get("word", "")).to_lower().strip_edges()
		var bucket: String = str(pair.get("bucket", "")).to_lower().strip_edges()
		if word.is_empty() or seen.has(word):
			return false
		seen[word] = true
		var expected: String = ""
		for key: Variant in clusters:
			if str(key).to_lower() == word:
				expected = str(clusters[key]).to_lower().strip_edges()
				break
		if expected != bucket:
			return false
	return seen.size() == clusters.size()

func hint(item: Dictionary) -> String:
	return "Listen to the first two sounds: each word starts with a different letter pair."

func retry_feedback(item: Dictionary) -> String:
	return "A few are in the wrong basket. Say each word out loud and listen to its first sounds."
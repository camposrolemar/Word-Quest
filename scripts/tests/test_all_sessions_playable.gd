extends SceneTree
## All eight sessions must exist, validate, and be individually playable.
##
## Also enforces the two content rules that matter most: every session uses a mechanic
## distinct from the other seven, and no session ships sight-word content, because the
## supplied pre-proposal never enumerated a Grade 3 sight-word list.
##
## Run: Godot --headless --script res://scripts/tests/test_all_sessions_playable.gd

const Progression := preload("res://scripts/gameplay/progression_service.gd")
const SessionDir: String = "res://data/challenges/"

## One registry mirroring the activity engine, so the test checks real mechanics.
const ACTIVITIES: Dictionary = {
	"picture_match": preload("res://scripts/gameplay/activities/picture_match.gd"),
	"sequence": preload("res://scripts/gameplay/activities/sequence.gd"),
	"sentence_challenge": preload("res://scripts/gameplay/activities/sentence_challenge.gd"),
	"meaning_match": preload("res://scripts/gameplay/activities/meaning_match.gd"),
	"word_hunt": preload("res://scripts/gameplay/activities/word_hunt.gd"),
	"odd_one_out": preload("res://scripts/gameplay/activities/odd_one_out.gd"),
	"cluster_sort": preload("res://scripts/gameplay/activities/cluster_sort.gd"),
	"sentence_build": preload("res://scripts/gameplay/activities/sentence_build.gd"),
	"mixed_review": preload("res://scripts/gameplay/activities/mixed_review.gd"),
}

## The thirteen validated ids that must survive untouched in the Church session.
const CHURCH_IDS: Array[String] = [
	"g3_d1_fill_01", "g3_d1_fill_02", "g3_d1_fill_03", "g3_d1_fill_04", "g3_d1_fill_05",
	"g3_d4_choose_01", "g3_d4_choose_02", "g3_d4_choose_03",
	"g3_d5_context_01", "g3_d5_context_02", "g3_d5_context_03", "g3_d5_context_04", "g3_d5_context_05",
]

var _failures: int = 0


func _initialize() -> void:
	var service: ProgressionService = Progression.new()
	if not service.is_ready():
		_failures += 1
		print("   FAIL location bank did not load")
		_finish()
		return

	var mechanics_used: Dictionary = {}
	var total_items: int = 0
	var total_placeholders: int = 0

	print("== Every session loads and answers correctly ==")
	for entry: Location in service.ordered_locations():
		var path: String = SessionDir + "session_%d_%s.json" % [entry.day_index, entry.id]
		var session: ChallengeSession = ChallengeSession.load_session(path)
		if not session.is_valid():
			_failures += 1
			print("   FAIL session %d (%s) did not validate" % [entry.day_index, entry.id])
			for message: String in session.errors:
				print("        %s" % message)
			continue

		_check(session.location_id == entry.id, "session %d targets location '%s'" % [entry.day_index, entry.id])
		_check(session.item_count() > 0, "session %d (%s) has items" % [entry.day_index, entry.display_name])
		total_items += session.item_count()
		total_placeholders += session.placeholder_count()

		# Walk every item through its real mechanic and confirm the correct answer passes
		# while a wrong one fails. This is what proves the session is actually playable
		# rather than merely well-formed.
		var solvable: bool = true
		var discriminating: bool = true
		for item: Dictionary in session.items:
			var kind: String = str(item.get("kind", ""))
			var script: Script = ACTIVITIES.get(kind, null)
			if script == null:
				solvable = false
				_failures += 1
				print("   FAIL session %d item '%s' has unknown kind '%s'" % [entry.day_index, str(item.get("id", "")), kind])
				continue
			mechanics_used[entry.id] = str(script.get_global_name())

			var activity: ActivityBase = script.new() as ActivityBase
			var right: Variant = _correct_submission(activity, item)
			if not activity.check(item, right):
				solvable = false
				_failures += 1
				print("   FAIL session %d item '%s' rejects its own correct answer" % [entry.day_index, str(item.get("id", ""))])
			if activity.check(item, _wrong_submission(activity, item)):
				discriminating = false
				_failures += 1
				print("   FAIL session %d item '%s' accepts a wrong answer" % [entry.day_index, str(item.get("id", ""))])

		_check(solvable, "session %d (%s) is solvable item by item" % [entry.day_index, entry.display_name])
		_check(discriminating, "session %d (%s) rejects wrong answers" % [entry.day_index, entry.display_name])

	print("")
	print("== Mechanics are distinct across sessions ==")
	var distinct: Dictionary = {}
	for location_id: String in mechanics_used:
		var mechanic: String = str(mechanics_used[location_id])
		if distinct.has(mechanic):
			_failures += 1
			print("   FAIL '%s' and '%s' share mechanic %s" % [distinct[mechanic], location_id, mechanic])
		else:
			distinct[mechanic] = location_id
	_check(distinct.size() == 8, "all eight sessions use a different mechanic (got %d distinct)" % distinct.size())

	print("")
	print("== Validated Church ids are intact ==")
	var church: ChallengeSession = ChallengeSession.load_session(SessionDir + "session_3_church.json")
	var church_ids: PackedStringArray = PackedStringArray()
	for item: Dictionary in church.items:
		church_ids.append(str(item.get("id", "")))
	_check(church_ids.size() == 13, "Church session carries 13 items (got %d)" % church_ids.size())
	var missing: int = 0
	for id: String in CHURCH_IDS:
		if not church_ids.has(id):
			missing += 1
			_failures += 1
			print("   FAIL missing validated challenge id %s" % id)
	_check(missing == 0, "all thirteen validated challenge ids are preserved")

	print("")
	print("== No sight-word content anywhere ==")
	var sight_total: int = 0
	for entry: Location in service.ordered_locations():
		var session: ChallengeSession = ChallengeSession.load_session(SessionDir + "session_%d_%s.json" % [entry.day_index, entry.id])
		if session.contains_sight_words():
			sight_total += 1
			_failures += 1
			print("   FAIL session %d contains sight-word content" % entry.day_index)
	_check(sight_total == 0, "no session ships sight-word content (the source never listed any)")

	print("")
	print("== Totals ==")
	_check(total_items >= 40, "the journey ships at least 40 playable items (got %d)" % total_items)
	print("   info %d items total, %d marked needs_teacher_review" % [total_items, total_placeholders])

	_finish()


## Builds the submission a learner would make by answering correctly.
func _correct_submission(activity: ActivityBase, item: Dictionary) -> Variant:
	if activity is ClusterSortActivity:
		var sorter := activity as ClusterSortActivity
		var pairs: Array[Dictionary] = []
		var clusters: Dictionary = item.get("clusters", {}) as Dictionary
		for word: Variant in clusters:
			pairs.append({"word": str(word), "bucket": sorter.bucket_for(item, str(word))})
		return pairs
	if activity.is_choice_based():
		return activity.answer(item)
	var order: PackedStringArray = PackedStringArray()
	for value: Variant in item.get("correct_order", []) as Array:
		order.append(str(value))
	return order


## A submission that must never be accepted.
func _wrong_submission(activity: ActivityBase, item: Dictionary) -> Variant:
	if activity is ClusterSortActivity:
		var sorter := activity as ClusterSortActivity
		var clusters: Dictionary = item.get("clusters", {}) as Dictionary
		var pairs: Array[Dictionary] = []
		var buckets: PackedStringArray = sorter.buckets(item)
		for word: Variant in clusters:
			# Deliberately the wrong basket.
			pairs.append({"word": str(word), "bucket": "__wrong_basket__" if buckets.size() < 2 else buckets[1]})
		return pairs
	if activity.is_choice_based():
		var options: Array[String] = activity.options(item)
		for option: String in options:
			if option.to_lower() != activity.answer(item).to_lower():
				return option
		return "__definitely_wrong__"
	# Reversed order.
	var order: PackedStringArray = PackedStringArray()
	for value: Variant in item.get("correct_order", []) as Array:
		order.append(str(value))
	order.reverse()
	return order


func _check(condition: bool, label: String) -> void:
	if condition:
		print("   ok   %s" % label)
		return
	_failures += 1
	print("   FAIL %s" % label)


func _finish() -> void:
	print("")
	if _failures == 0:
		print("RESULT: PASS - 0 error(s).")
		quit(0)
		return
	print("RESULT: FAIL - %d error(s)." % _failures)
	quit(1)

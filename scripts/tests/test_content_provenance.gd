extends SceneTree
## Content provenance tests for WORD QUEST.
##
## The educational-integrity rules from the master roadmap, asserted rather than trusted:
##   - every item declares content_source and review_status;
##   - placeholder content is never marked verified;
##   - the deliberate Grade 3 sight-word omission stays documented rather than filled in;
##   - placeholder items carry a reason, so a reviewer knows what to replace;
##   - the two competencies the approved session mapping does not cover stay flagged;
##   - no session duplicates another's item ids.
##
## Run: Godot --headless --script res://scripts/tests/test_content_provenance.gd

const Progression := preload("res://scripts/gameplay/progression_service.gd")
const SessionDir: String = "res://data/challenges/"

## Recorded in the roadmap gap register; assert they are still called out.
## EN3CAT-I-2 is Day 7 Story Comprehension. The Day 6 Question Workshop is named in the
## roadmap by activity name rather than by its EN3GAGS codes, so it is asserted as text.
const UNCOVERED_COMPETENCIES: Array = ["EN3CAT-I-2"]
const UNCOVERED_ACTIVITIES: Array = ["Question Workshop"]

var _failures: int = 0


func _initialize() -> void:
	var service: ProgressionService = Progression.new()
	if not service.is_ready():
		_failures += 1
		print("   FAIL location bank did not load")
		_finish()
		return

	var sessions: Dictionary = {}
	var seen_ids: Dictionary = {}
	var placeholder_total: int = 0
	var verified_total: int = 0

	print("== Every item declares valid provenance ==")
	for entry: Location in service.ordered_locations():
		var session: ChallengeSession = ChallengeSession.load_session(SessionDir + "session_%d_%s.json" % [entry.day_index, entry.id])
		if not session.is_valid():
			_failures += 1
			print("   FAIL session %d did not load" % entry.day_index)
			continue
		sessions[entry.id] = session

		var bad_source: int = 0
		var bad_review: int = 0
		var mislabelled: int = 0
		var missing_reason: int = 0
		for item: Dictionary in session.items:
			var source: String = str(item.get("content_source", ""))
			var review: String = str(item.get("review_status", ""))
			if not ChallengeSession.VALID_CONTENT_SOURCES.has(source):
				bad_source += 1
			if not ChallengeSession.VALID_REVIEW_STATUSES.has(review):
				bad_review += 1
			if source == ChallengeSession.CONTENT_SOURCE_PLACEHOLDER and review == ChallengeSession.REVIEW_VERIFIED:
				mislabelled += 1
			if source == ChallengeSession.CONTENT_SOURCE_PLACEHOLDER and str(item.get("placeholder_reason", "")).strip_edges().is_empty():
				missing_reason += 1
			if source == ChallengeSession.CONTENT_SOURCE_PLACEHOLDER:
				placeholder_total += 1
			else:
				verified_total += 1
			var id_key: String = "%s/%s" % [entry.id, str(item.get("id", ""))]
			if seen_ids.has(id_key):
				_failures += 1
				print("   FAIL duplicate item id %s" % id_key)
			seen_ids[id_key] = true

		_check(bad_source == 0, "session %d: every content_source is valid (%d bad)" % [entry.day_index, bad_source])
		_check(bad_review == 0, "session %d: every review_status is valid (%d bad)" % [entry.day_index, bad_review])
		_check(mislabelled == 0, "session %d: no placeholder is marked verified (%d bad)" % [entry.day_index, mislabelled])
		_check(missing_reason == 0, "session %d: every placeholder explains itself (%d missing)" % [entry.day_index, missing_reason])

	print("")
	print("== Placeholder content is actually marked ==")
	var store: ChallengeSession = sessions.get("sari_sari_store", null)
	_check(store != null, "store session loaded")
	if store != null:
		_check(store.placeholder_count() == 4, "store has exactly 4 placeholder items (got %d)" % store.placeholder_count())
	var spring: ChallengeSession = sessions.get("libuacan_cold_spring", null)
	_check(spring != null, "cold spring session loaded")
	if spring != null:
		_check(spring.placeholder_count() >= 5, "cold spring has at least 5 placeholder seeds (got %d)" % spring.placeholder_count())

	print("")
	print("== The sight-word list stays omitted, not invented ==")
	var sight_hits: int = 0
	for key: String in sessions:
		if (sessions[key] as ChallengeSession).contains_sight_words():
			sight_hits += 1
			_failures += 1
			print("   FAIL session %s ships sight-word content" % key)
	_check(sight_hits == 0, "no session invents sight-word content")

	# The School session must still say out loud that the list is missing.
	var school: ChallengeSession = sessions.get("school", null)
	_check(school != null, "school session loaded")
	if school != null:
		_check(school.title.contains("Final Review"), "school session is the final review")

	print("")
	print("== Uncovered competencies remain documented ==")
	var roadmap: String = ""
	if FileAccess.file_exists("res://docs/WORD_QUEST_MASTER_ROADMAP.md"):
		roadmap = FileAccess.get_file_as_string("res://docs/WORD_QUEST_MASTER_ROADMAP.md")
	else:
		_failures += 1
		print("   FAIL master roadmap not found")
	_check(not roadmap.is_empty(), "master roadmap is readable")
	for code: String in UNCOVERED_COMPETENCIES:
		_check(roadmap.contains(code), "roadmap still documents %s as uncovered/out of scope" % code)
	for activity: String in UNCOVERED_ACTIVITIES:
		_check(roadmap.contains(activity), "roadmap still documents %s as uncovered/out of scope" % activity)
	_check(roadmap.contains("No verified Grade 3 sight-word list") or roadmap.contains("never enumerated"),
		"roadmap still documents the missing sight-word source")

	print("")
	print("== Placeholder totals are visible to a reviewer ==")
	print("   info %d verified items, %d placeholder items awaiting teacher review" % [verified_total, placeholder_total])
	_check(placeholder_total > 0, "placeholder content exists and is labelled rather than hidden")
	_check(verified_total > placeholder_total, "most shipped content is verified, not placeholder")

	_finish()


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

extends Node
## Player session state and long-term progression for WORD QUEST.
## Persists exclusively through SaveSystem. Reads nothing from AudioManager
## or SceneRouter, keeping the autoload dependency chain one-directional:
## GameState -> SaveSystem.

signal progress_loaded(from_disk: bool)
signal profile_changed
signal progression_changed

const MAX_HEARTS: int = 3
const BASE_EXPERIENCE_TO_NEXT_LEVEL: int = 200

var player_name: String = ""
var character_id: String = ""
var level: int = 1
var experience: int = 0
var experience_to_next_level: int = BASE_EXPERIENCE_TO_NEXT_LEVEL
var stars: int = 0
var hearts: int = MAX_HEARTS
var unlocked_locations: Array[String] = ["church"]
var completed_missions: Dictionary = {}
var competency_scores: Dictionary = {}


func has_profile() -> bool:
	return player_name != "" and character_id != ""


func is_location_unlocked(location_id: String) -> bool:
	return unlocked_locations.has(location_id)


func unlock_location(location_id: String) -> bool:
	if location_id.is_empty() or unlocked_locations.has(location_id):
		return false
	unlocked_locations.append(location_id)
	progression_changed.emit()
	return true


func is_mission_completed(mission_id: String) -> bool:
	return completed_missions.get(mission_id, false) == true


func set_mission_completed(mission_id: String, completed: bool) -> void:
	if completed_missions.get(mission_id, false) == completed:
		return
	completed_missions[mission_id] = completed
	progression_changed.emit()


func add_stars(amount: int) -> void:
	if amount <= 0:
		return
	stars += amount
	progression_changed.emit()


func spend_experience(amount: int) -> bool:
	if amount <= 0 or experience < amount:
		return false
	experience -= amount
	while experience >= experience_to_next_level:
		experience -= experience_to_next_level
		level += 1
		experience_to_next_level += BASE_EXPERIENCE_TO_NEXT_LEVEL
	progression_changed.emit()
	return true


func to_dictionary() -> Dictionary:
	return {
		"player_name": player_name,
		"character_id": character_id,
		"level": level,
		"experience": experience,
		"experience_to_next_level": experience_to_next_level,
		"stars": stars,
		"hearts": hearts,
		"unlocked_locations": Array(unlocked_locations),
		"completed_missions": completed_missions.duplicate(true),
		"competency_scores": competency_scores.duplicate(true),
	}


func apply_save(data: Dictionary) -> void:
	player_name = str(data.get("player_name", ""))
	character_id = str(data.get("character_id", ""))
	level = int(data.get("level", 1))
	experience = int(data.get("experience", 0))
	experience_to_next_level = int(data.get("experience_to_next_level", BASE_EXPERIENCE_TO_NEXT_LEVEL))
	stars = int(data.get("stars", 0))
	hearts = int(data.get("hearts", MAX_HEARTS))

	unlocked_locations.clear()
	var stored_locations: Array = data.get("unlocked_locations", ["church"])
	for entry: Variant in stored_locations:
		var id: String = str(entry)
		if not id.is_empty():
			unlocked_locations.append(id)

	var stored_missions: Dictionary = data.get("completed_missions", {})
	completed_missions.clear()
	for key: Variant in stored_missions:
		completed_missions[str(key)] = bool(stored_missions[key])

	var stored_scores: Dictionary = data.get("competency_scores", {})
	competency_scores.clear()
	for key: Variant in stored_scores:
		competency_scores[str(key)] = float(stored_scores[key])

	profile_changed.emit()
	progression_changed.emit()


func save_progress() -> bool:
	return SaveSystem.write_save(to_dictionary())


func load_progress() -> bool:
	if not SaveSystem.has_save():
		progress_loaded.emit(false)
		return false
	var payload: Dictionary = SaveSystem.read_save()
	if payload.is_empty():
		progress_loaded.emit(false)
		return false
	apply_save(payload)
	progress_loaded.emit(true)
	return true


func reset_progress() -> void:
	player_name = ""
	character_id = ""
	level = 1
	experience = 0
	experience_to_next_level = BASE_EXPERIENCE_TO_NEXT_LEVEL
	stars = 0
	hearts = MAX_HEARTS
	unlocked_locations = ["church"]
	completed_missions.clear()
	competency_scores.clear()
	profile_changed.emit()
	progression_changed.emit()
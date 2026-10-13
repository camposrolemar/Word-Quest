extends Control
## Mission overview shown before a location's activity starts.
##
## Presentation layer. It reports what the learner is about to play and their existing
## best result, then hands off to the activity engine. The lock decision is delegated to
## ProgressionService, so arriving here with a forged session id cannot start a locked
## location.

const MAP_SCENE: String = "res://scenes/ui/VillageMap.tscn"
const ACTIVITY_SCENE: String = "res://scenes/gameplay/ActivitySession.tscn"

const ACTIVITY_LABELS: Dictionary = {
	"picture_match": "Picture and Word Matching",
	"sequence": "Sentence Sequencing",
	"sentence_challenge": "Sentence Challenge",
	"meaning_match": "Meaning Match-Up",
	"word_hunt": "Word Hunt",
	"odd_one_out": "Sorting and Odd One Out",
	"sentence_build": "Sentence Construction",
	"mixed_review": "Final Review",
}


var _progression: ProgressionService = null
var _entry: Location = null
var _unlocked: bool = true


func _ready() -> void:
	_progression = GameState.progression()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(UIKit.rect(Color(0.24, 0.42, 0.30)))
	add_child(UIKit.rect(Color(0.16, 0.24, 0.34, 0.35)))

	var margin: MarginContainer = MarginContainer.new()
	UIKit.full_rect(margin)
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_bottom", 32)
	add_child(margin)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	margin.add_child(column)

	var requested: String = GameState.active_session_id
	_entry = _progression.find(requested) if requested != "" else null
	if _entry == null:
		_build_locked(column, "unknown")
		return

	# Authoritative gate, repeated here because a session can be launched directly.
	_unlocked = _progression.can_start_session(_entry.id, GameState.unlocked_locations)

	column.add_child(UIKit.title_label(_entry.display_name.to_upper(), 56))
	column.add_child(UIKit.star_row(GameState.best_stars(_entry.id), 3, 40))
	column.add_child(UIKit.hsep())

	var card: PanelContainer = UIKit.panel(true)
	column.add_child(card)
	var body: VBoxContainer = VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	card.add_child(body)

	body.add_child(UIKit.body_label("Day %d mission" % _entry.day_index, 24, true))
	body.add_child(UIKit.body_label(ACTIVITY_LABELS.get(_entry.activity_type, _entry.activity_type), 34, true))
	body.add_child(UIKit.body_label(_entry.instruction, 24, true))
	body.add_child(UIKit.hsep())

	var best_correct: int = GameState.best_correct(_entry.id)
	var best_total: int = GameState.best_total(_entry.id)
	if GameState.is_mission_completed(_entry.id):
		var summary: String = "Played %d time(s). Best: %s" % [
			GameState.attempts_for(_entry.id),
			("%d of %d correct (%d%%)" % [best_correct, best_total, GameState.best_percent(_entry.id)]) if best_total > 0 else "score not recorded in an older save",
		]
		body.add_child(UIKit.body_label(summary, 22, true))
	else:
		body.add_child(UIKit.body_label("Not played yet.", 22, true))

	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 24)
	column.add_child(buttons)

	var back: Button = UIKit.button("BACK TO MAP", false, Vector2(260, 88))
	back.pressed.connect(func() -> void: SceneRouter.goto_scene(MAP_SCENE))
	buttons.add_child(back)

	if _unlocked:
		var play: Button = UIKit.button("PLAY MISSION", true, Vector2(300, 88))
		play.pressed.connect(_on_play)
		buttons.add_child(play)
	else:
		var locked: Button = UIKit.button("LOCKED", false, Vector2(300, 88))
		locked.disabled = true
		buttons.add_child(locked)

	column.add_child(UIKit.body_label("LOCKED: %s" % _progression.access_message(_entry.id, GameState.unlocked_locations), 22) if not _unlocked else UIKit.body_label(" "))


func _build_locked(column: VBoxContainer, _reason: String) -> void:
	column.add_child(UIKit.title_label("NO MISSION SELECTED", 52))
	column.add_child(UIKit.body_label("Head back to the village map and walk to a place.", 26))
	var back: Button = UIKit.button("BACK TO MAP", true, Vector2(300, 88))
	back.pressed.connect(func() -> void: SceneRouter.goto_scene(MAP_SCENE))
	column.add_child(back)


func _on_play() -> void:
	if _entry == null or not _unlocked:
		return
	SceneRouter.goto_scene(ACTIVITY_SCENE)

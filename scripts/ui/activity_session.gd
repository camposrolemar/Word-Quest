extends Control
## The activity engine: runs one session's items through their own mechanic.
##
## Presentation layer only. It renders whatever control set the mechanic declares and
## reports the outcome; progression, scoring and saving are GameState's job. Arriving
## here with a locked or unknown session is rejected before any item is shown.

const MAP_SCENE: String = "res://scenes/ui/VillageMap.tscn"
const COMPLETE_SCENE: String = "res://scenes/ui/LevelComplete.tscn"
const LEVEL_COMPLETE_SCRIPT := preload("res://scripts/ui/level_complete.gd")
const SESSION_DIR: String = "res://data/challenges/"

## One registry for all eight mechanics, so a new session is data, not new code.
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

var _session: ChallengeSession = null
var _activity: ActivityBase = null
var _entry: Location = null
var _index: int = 0
var _correct: int = 0
var _hint_used: Dictionary = {}

var _answered_current: bool = false
var _chosen: PackedStringArray = PackedStringArray()
var _tray: PackedStringArray = PackedStringArray()
var _assignments: Array[Dictionary] = []

var _prompt_label: Label = null
var _instruction_label: Label = null
var _stage: VBoxContainer = null
var _progress_label: Label = null
var _feedback: Label = null
var _submit_button: Button = null
var _hint_button: Button = null
var _next_button: Button = null


func _ready() -> void:
	var progression: ProgressionService = GameState.progression()
	_entry = progression.find(GameState.active_session_id)

	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(UIKit.rect(Color(0.26, 0.44, 0.32)))
	add_child(UIKit.rect(Color(0.16, 0.24, 0.34, 0.30)))
	_build_chrome()

	# Authoritative gate: a direct scene launch cannot start a locked session.
	if _entry == null:
		_fail_out("That place is not part of the village journey.")
		return
	if not progression.can_start_session(_entry.id, GameState.unlocked_locations):
		_fail_out("LOCKED: %s" % progression.access_message(_entry.id, GameState.unlocked_locations))
		return

	_session = ChallengeSession.load_session(SESSION_DIR + "session_%d_%s.json" % [_entry.day_index, _entry.id])
	if not _session.is_valid():
		for message: String in _session.errors:
			push_error("[ActivitySession] %s" % message)
		_fail_out("This mission's content could not be loaded.")
		return

	_instruction_label.text = _session.instructions
	_render_item()


func _build_chrome() -> void:
	var margin: MarginContainer = MarginContainer.new()
	UIKit.full_rect(margin)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)

	var header: HBoxContainer = HBoxContainer.new()
	column.add_child(header)
	var title: Label = UIKit.title_label("MISSION", 38)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	header.add_child(title)
	_progress_label = UIKit.body_label("", 24)
	header.add_child(_progress_label)
	var quit: Button = UIKit.button("QUIT", false, Vector2(150, 88))
	quit.pressed.connect(_on_quit)
	header.add_child(quit)

	_instruction_label = UIKit.body_label("", 21)
	_instruction_label.custom_minimum_size = Vector2(0, 60)
	column.add_child(_instruction_label)

	var card: PanelContainer = UIKit.panel(true)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(card)

	var stack: VBoxContainer = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	card.add_child(stack)

	_prompt_label = UIKit.title_label("", 30)
	stack.add_child(_prompt_label)

	_stage = VBoxContainer.new()
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.alignment = BoxContainer.ALIGNMENT_CENTER
	_stage.add_theme_constant_override("separation", 10)
	stack.add_child(_stage)

	var feedback_row: HBoxContainer = HBoxContainer.new()
	feedback_row.add_theme_constant_override("separation", 16)
	stack.add_child(feedback_row)
	_feedback = UIKit.body_label("", 22, true)
	_feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feedback_row.add_child(_feedback)
	_hint_button = UIKit.button("HINT", false, Vector2(160, 88))
	_hint_button.pressed.connect(_on_hint)
	feedback_row.add_child(_hint_button)
	_submit_button = UIKit.button("CHECK", true, Vector2(200, 88))
	_submit_button.pressed.connect(_on_submit)
	feedback_row.add_child(_submit_button)


func _fail_out(message: String) -> void:
	_instruction_label.text = ""
	_progress_label.text = ""
	_prompt_label.text = message
	_hint_button.visible = false
	_submit_button.visible = false
	var back: Button = UIKit.button("BACK TO MAP", true, Vector2(260, 88))
	back.pressed.connect(_on_quit)
	_stage.add_child(back)


func _current_item() -> Dictionary:
	return _session.items[_index]


func _render_item() -> void:
	_answered_current = false
	_chosen = PackedStringArray()
	_assignments.clear()
	_clear_stage()

	var kind: String = str(_current_item().get("kind", ""))
	var script: Script = ACTIVITIES.get(kind, ACTIVITIES["mixed_review"])
	_activity = script.new() as ActivityBase

	_progress_label.text = "Question %d of %d" % [_index + 1, _session.item_count()]
	_prompt_label.text = _activity.prompt(_current_item())
	_instruction_label.text = "%s - %s" % [_activity.title(), _session.instructions]
	_feedback.text = ""
	_submit_button.text = "CHECK"
	_submit_button.visible = true
	_hint_button.visible = not bool(_hint_used.get(str(_current_item().get("id", "")), false))

	if _activity is ClusterSortActivity:
		_render_cluster_sort()
	elif _activity.is_choice_based():
		_render_choices()
	else:
		_render_ordering()


func _clear_stage() -> void:
	for child: Node in _stage.get_children():
		_stage.remove_child(child)
		child.queue_free()


func _render_choices() -> void:
	# Shuffled per attempt so the correct answer never sits in a predictable slot.
	var options: Array[String] = _activity.options(_current_item())
	options.shuffle()
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	_stage.add_child(row)
	for option: String in options:
		var button: Button = UIKit.button(option, false, Vector2(300, 88))
		button.pressed.connect(_on_choice.bind(option))
		row.add_child(button)


## Word-tile ordering / building. Every drag-style action also has a tap equivalent:
## tap a tray tile to place it, tap a placed tile to remove it.
func _render_ordering() -> void:
	_tray = _activity.tokens(_current_item())

	var answer_row: HBoxContainer = HBoxContainer.new()
	answer_row.alignment = BoxContainer.ALIGNMENT_CENTER
	answer_row.add_theme_constant_override("separation", 8)
	_stage.add_child(answer_row)
	_refresh_answer_row(answer_row)

	var tray_row: HBoxContainer = HBoxContainer.new()
	tray_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tray_row.add_theme_constant_override("separation", 8)
	_stage.add_child(tray_row)
	_refresh_tray(tray_row)

	var controls: HBoxContainer = HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 12)
	_stage.add_child(controls)
	var clear: Button = UIKit.button("CLEAR", false, Vector2(160, 88))
	clear.pressed.connect(_on_clear_tokens)
	controls.add_child(clear)


func _refresh_answer_row(row: HBoxContainer) -> void:
	for child: Node in row.get_children():
		row.remove_child(child)
		child.queue_free()
	if _chosen.is_empty():
		row.add_child(UIKit.body_label("Tap the word cards below to build your answer", 21, true))
		return
	for position: int in _chosen.size():
		var tile: Button = UIKit.button(_chosen[position], true, Vector2(150, 88))
		tile.pressed.connect(_on_remove_token.bind(position))
		row.add_child(tile)


func _refresh_tray(row: HBoxContainer) -> void:
	for child: Node in row.get_children():
		row.remove_child(child)
		child.queue_free()
	var available: PackedStringArray = PackedStringArray()
	for token: String in _tray:
		if not _chosen.has(token):
			available.append(token)
	for token: String in available:
		var tile: Button = UIKit.button(token, false, Vector2(150, 88))
		tile.pressed.connect(_on_add_token.bind(token))
		row.add_child(tile)


func _on_add_token(token: String) -> void:
	if _answered_current:
		return
	_chosen.append(token)
	var rows: Array = _stage.get_children()
	var answer_row: HBoxContainer = rows[0] as HBoxContainer
	var tray_row: HBoxContainer = rows[1] as HBoxContainer
	_refresh_answer_row(answer_row)
	_refresh_tray(tray_row)


func _on_remove_token(position: int) -> void:
	if _answered_current:
		return
	if position < 0 or position >= _chosen.size():
		return
	_chosen.remove_at(position)
	var rows: Array = _stage.get_children()
	var answer_row: HBoxContainer = rows[0] as HBoxContainer
	var tray_row: HBoxContainer = rows[1] as HBoxContainer
	_refresh_answer_row(answer_row)
	_refresh_tray(tray_row)


func _on_clear_tokens() -> void:
	if _answered_current:
		return
	_chosen = PackedStringArray()
	_render_ordering()


# --- cluster sort rendering ---------------------------------------------------

func _render_cluster_sort() -> void:
	var sorter := _activity as ClusterSortActivity
	var buckets: PackedStringArray = sorter.buckets(_current_item())
	_tray = sorter.tokens(_current_item())

	var rows: VBoxContainer = VBoxContainer.new()
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.add_theme_constant_override("separation", 10)
	_stage.add_child(rows)

	for bucket: String in buckets:
		var row: HBoxContainer = HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 8)
		rows.add_child(row)
		var tag: Label = UIKit.body_label(bucket, 26, true)
		tag.custom_minimum_size = Vector2(80, 0)
		row.add_child(tag)
		for word: String in _tray:
			var tile: Button = UIKit.button(word, false, Vector2(130, 80))
			tile.pressed.connect(_on_assign.bind(word, bucket))
			row.add_child(tile)

	var controls: HBoxContainer = HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 12)
	_stage.add_child(controls)
	var reset: Button = UIKit.button("RESET", false, Vector2(160, 88))
	reset.pressed.connect(_on_render_cluster_sort)
	controls.add_child(reset)


func _on_render_cluster_sort() -> void:
	_assignments.clear()
	_render_cluster_sort()


func _on_assign(word: String, bucket: String) -> void:
	if _answered_current:
		return
	for entry: Dictionary in _assignments:
		if str(entry.get("word", "")) == word:
			_assignments.erase(entry)
			break
	_assignments.append({"word": word, "bucket": bucket})
	_render_cluster_sort()


func _assigned_bucket(word: String) -> String:
	for entry: Dictionary in _assignments:
		if str(entry.get("word", "")) == word:
			return str(entry.get("bucket", ""))
	return ""


# --- answering ----------------------------------------------------------------

func _on_choice(option: String) -> void:
	_submit(option)


func _on_submit() -> void:
	if _answered_current:
		return
	var submission: Variant = _assignments if _activity is ClusterSortActivity else _chosen
	if typeof(submission) == TYPE_PACKED_STRING_ARRAY and (submission as PackedStringArray).is_empty():
		_feedback.text = "Tap the word cards first, then press CHECK."
		return
	if typeof(submission) == TYPE_ARRAY and (submission as Array).is_empty():
		_feedback.text = "Put each word into a basket first."
		return
	_submit(submission)


func _submit(submission: Variant) -> void:
	if _answered_current:
		return
	var item: Dictionary = _current_item()
	var correct: bool = _activity.check(item, submission)
	if correct:
		_answered_current = true
		_correct += 1
		_feedback.text = _activity.success_feedback(item)
		_lock_stage(true)
		_next_button = UIKit.button("NEXT", true, Vector2(200, 88))
		_next_button.pressed.connect(_advance)
		_submit_button.get_parent().add_child(_next_button)
		_submit_button.visible = false
		_hint_button.visible = false
	else:
		# Gentle retry: nothing is deducted and nothing is lost, so a wrong tap is never
		# a punishment.
		_feedback.text = _activity.retry_feedback(item)


func _lock_stage(locked: bool) -> void:
	for child: Node in _stage.get_children():
		_lock_buttons(child, locked)


func _lock_buttons(node: Node, locked: bool) -> void:
	if node is Button:
		(node as Button).disabled = locked
	for child: Node in node.get_children():
		_lock_buttons(child, locked)


func _on_hint() -> void:
	if _answered_current:
		return
	_hint_used[str(_current_item().get("id", ""))] = true
	_hint_button.visible = false
	_feedback.text = _activity.hint(_current_item())


func _advance() -> void:
	if _next_button != null:
		_next_button.queue_free()
		_next_button = null
	if _index + 1 < _session.item_count():
		_index += 1
		_render_item()
		return
	_finish()


func _finish() -> void:
	var total: int = _session.item_count()
	var merged: Dictionary = GameState.record_attempt(_entry.id, _correct, total)
	var placeholders: int = _session.placeholder_count()
	var notice: String = ""
	if placeholders > 0:
		notice = "Teacher note: %d item(s) here are placeholder content awaiting review." % placeholders

	LEVEL_COMPLETE_SCRIPT.last_result = {
		"location_id": _entry.id,
		"correct": _correct,
		"total": total,
		"stars": int(merged.get("best_stars", 0)),
		"journey_complete": GameState.is_journey_complete(),
		"placeholder_notice": notice,
	}
	SceneRouter.goto_scene(COMPLETE_SCENE)


func _on_quit() -> void:
	# Quitting mid-mission records nothing, so a half-played session can never unlock a
	# location or inflate a best score.
	GameState.active_session_id = ""
	SceneRouter.goto_scene(MAP_SCENE)

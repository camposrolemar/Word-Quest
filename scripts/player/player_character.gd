class_name PlayerCharacter
extends CharacterBody2D
## The learner avatar that walks around the village map.
##
## Presentation layer. Movement reads two independent input sources — keyboard for
## desktop demonstrations and a virtual joystick for Android — and combines them, so
## both schemes work at once without any project-setting changes. Collision uses
## move_and_slide() so buildings, fences and map edges genuinely block movement
## instead of being decorative.

const SPEED: float = 260.0
const ACCELERATION: float = 2600.0
const FRICTION: float = 2400.0
const BODY_RADIUS: float = 18.0

## Injected by the map so the joystick and the keyboard never fight each other.
var joystick_vector: Vector2 = Vector2.ZERO
var facing: Vector2 = Vector2.DOWN
var character_id: String = "ana"
var is_frozen: bool = false

var _bob: float = 0.0
var _palette: Dictionary = {}


func _ready() -> void:
	palette_for(character_id)
	var shape: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape == null:
		shape = CollisionShape2D.new()
		shape.name = "CollisionShape2D"
		add_child(shape)
	var circle: CircleShape2D = shape.shape as CircleShape2D
	if circle == null:
		circle = CircleShape2D.new()
		shape.shape = circle
	circle.radius = BODY_RADIUS
	z_index = 5


func palette_for(character: String) -> void:
	character_id = character
	_palette = CharacterAvatar.palette_for(character)
	queue_redraw()


func _physics_process(delta: float) -> void:
	var direction: Vector2 = _read_direction()
	if is_frozen:
		direction = Vector2.ZERO

	if direction.length_squared() > 1.0:
		direction = direction.normalized()

	if direction == Vector2.ZERO:
		velocity = velocity.move_toward(Vector2.ZERO, FRICTION * delta)
	else:
		velocity = velocity.move_toward(direction * SPEED, ACCELERATION * delta)
		facing = direction.normalized()
		_bob += delta * 9.0

	move_and_slide()


## Keyboard first so the WASD / arrow scheme always works, then the joystick.
func _read_direction() -> Vector2:
	var direction: Vector2 = Vector2.ZERO
	direction.x = Input.get_axis("ui_left", "ui_right") + Input.get_axis("move_left", "move_right")
	direction.y = Input.get_axis("ui_up", "ui_down") + Input.get_axis("move_up", "move_down")
	if direction == Vector2.ZERO and joystick_vector.length_squared() > 0.01:
		direction = joystick_vector
	return direction


func is_walking() -> bool:
	return velocity.length() > 12.0


func _draw() -> void:
	var skin: Color = _palette.get("skin", Color(0.88, 0.70, 0.55))
	var hair: Color = _palette.get("hair", Color(0.28, 0.17, 0.11))
	var shirt: Color = _palette.get("shirt", Color(0.86, 0.36, 0.42))
	var step: float = 0.0
	if is_walking():
		step = sin(_bob) * 4.0

	draw_circle(Vector2(0, 20), 16.0, Color(0, 0, 0, 0.18))
	# legs
	draw_line(Vector2(-6, 8), Vector2(-7, 20 + step), Color(0.25, 0.25, 0.35), 6.0)
	draw_line(Vector2(6, 8), Vector2(7, 20 - step), Color(0.25, 0.25, 0.35), 6.0)
	# body
	draw_circle(Vector2.ZERO, 14.0, shirt)
	draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 24, UITheme.COLOR_WOOD_DARK, 2.5)
	# head
	var head: Vector2 = Vector2(0, -16)
	draw_circle(head, 13.0, skin)
	draw_arc(head, 13.0, 0.0, TAU, 24, UITheme.COLOR_WOOD_DARK, 2.5)
	# face direction hint
	var look: Vector2 = Vector2(facing.x * 4.0, facing.y * 2.0)
	draw_circle(head + look + Vector2(-4, -2), 2.0, Color(0.12, 0.09, 0.07))
	draw_circle(head + look + Vector2(4, -2), 2.0, Color(0.12, 0.09, 0.07))
	# hair cap
	draw_arc(head, 13.0, PI, TAU, 20, hair, 8.0)

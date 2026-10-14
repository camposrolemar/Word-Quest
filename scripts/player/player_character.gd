class_name PlayerCharacter
extends CharacterBody2D
## The learner avatar that walks around the village map.
##
## Presentation layer. Movement reads two independent input sources — keyboard for
## desktop demonstrations and a virtual joystick for Android — and combines them, so
## both schemes work at once without any project-setting changes. Collision uses
## move_and_slide() so buildings, fences and map edges genuinely block movement
## instead of being decorative.
##
## The figure is drawn in code because the repository ships no character sprites. It is
## a deliberate storybook stand-in: readable silhouette, walk cycle, and a clear facing
## direction so the learner can tell where they are facing.

const SPEED: float = 265.0
const ACCELERATION: float = 2800.0
const FRICTION: float = 2600.0
const BODY_RADIUS: float = 18.0

## Set by the map every frame; combined with the keyboard inside _read_direction().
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
	var direction: Vector2 = Vector2.ZERO if is_frozen else _read_direction()
	if direction.length_squared() > 1.0:
		direction = direction.normalized()

	if direction == Vector2.ZERO:
		velocity = velocity.move_toward(Vector2.ZERO, FRICTION * delta)
	else:
		velocity = velocity.move_toward(direction * SPEED, ACCELERATION * delta)
		facing = direction.normalized()
		_bob += delta * 10.0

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
	var trousers: Color = Color(0.26, 0.30, 0.44)
	var outline: Color = UITheme.COLOR_WOOD_DARKEST
	var step: float = sin(_bob) * 4.5 if is_walking() else 0.0
	var lean: Vector2 = facing * 2.0

	# contact shadow
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_circle(Vector2(0, 24), 15.0, Color(0, 0, 0, 0.20))

	# legs, swinging while walking
	draw_line(Vector2(-5, 10), Vector2(-6 - step, 22), outline, 6.5)
	draw_line(Vector2(5, 10), Vector2(6 + step, 22), outline, 6.5)

	# torso
	var body_centre: Vector2 = lean * 0.5
	draw_circle(body_centre, 13.0, shirt)
	draw_arc(body_centre, 13.0, 0.0, TAU, 26, outline, 2.6)

	# arms
	var swing: float = step * 0.8
	draw_line(body_centre + Vector2(-11, 1), body_centre + Vector2(-15, 11) + Vector2(-swing, 0), outline, 5.5)
	draw_line(body_centre + Vector2(11, 1), body_centre + Vector2(15, 11) + Vector2(swing, 0), outline, 5.5)

	# head
	var head: Vector2 = body_centre + Vector2(lean.x, -18 + lean.y)
	draw_circle(head, 12.5, skin)
	draw_arc(head, 12.5, 0.0, TAU, 26, outline, 2.6)

	# hair cap
	draw_arc(head, 12.5, PI, TAU, 22, hair, 8.0)

	# eyes track the facing direction so the pose is unambiguous
	var look: Vector2 = Vector2(facing.x * 3.2, facing.y * 1.6)
	if facing.y < -0.4:
		look = Vector2(facing.x * 2.6, -1.0)
	draw_circle(head + look + Vector2(-4.0, -1.5), 2.1, outline)
	draw_circle(head + look + Vector2(4.0, -1.5), 2.1, outline)

	# small selection ring so the player never loses themselves in the scenery
	draw_arc(Vector2(0, 24), 19.0, 0.0, TAU, 24, Color(1, 1, 1, 0.35), 2.0)

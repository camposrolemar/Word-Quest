class_name SchoolStoryVignette
extends SubViewportContainer
## One persistent 3D story vignette for Session 8 PLAY (Stage 4 story picture
## and Stage 5 answer cards), following the StudentVignette pattern: a small
## own-world SubViewport at 320x240 (UPDATE_ALWAYS, the house pattern proven
## by School EXPLORE's three live vignettes; hidden rigs are paused inside
## the scene) showing a SchoolStoryScene miniature. The host builds a small
## pool once, re-parents instances into freshly built cards/panels, and calls
## apply_picture(kind) per use — rigs, meshes and viewports are never rebuilt.
##
## Picture kinds are the flat LibuacanAnswerPicture names already carried in
## the PLAY data; they map onto mini-scene actions (never onto answer slots),
## so the same picture always shows the same action wherever it appears.

const RT_SIZE: Vector2i = Vector2i(320, 240)

var _viewport: SubViewport = null
var _camera: Camera3D = null
var _scene: SchoolStoryScene = null
var _slot: int = 0
var _picture: String = ""
var _built: bool = false
## Change-guarded viewport-update state. Default true preserves the at-load UPDATE_ALWAYS;
## parked (hidden) vignettes switch to UPDATE_DISABLED so they stop costing a render per
## frame while invisible. See _set_viewport_active.
var _viewport_active: bool = true


## Builds the world + SchoolStoryScene once. Call after the host has added
## this node to the tree (rigs configure before their own tree entry).
func build(slot: int) -> void:
	_slot = clampi(slot, 0, 2)
	var letter: String = ["A", "B", "C"][_slot]
	name = "SchoolStoryVignette_%s" % letter
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch = true

	_viewport = SubViewport.new()
	_viewport.name = "SchoolStoryVignetteViewport_%s" % letter
	_viewport.own_world_3d = true
	_viewport.transparent_bg = false
	_viewport.handle_input_locally = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	_viewport.size = RT_SIZE
	# Keep the render target matched to the placed size (cards are taller
	# than the story frame), so the fixed-height camera framing never
	# stretches or crops the miniature.
	resized.connect(_sync_viewport_size)
	_sync_viewport_size()

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.85, 0.98)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.92, 0.98)
	env.ambient_light_energy = 0.85
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.name = "StoryVignetteEnvironment_%s" % letter
	world_env.environment = env
	_viewport.add_child(world_env)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "StoryVignetteSun_%s" % letter
	sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	sun.light_energy = 0.85
	sun.shadow_enabled = false
	_viewport.add_child(sun)

	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.name = "StoryVignetteFill_%s" % letter
	fill.rotation_degrees = Vector3(-18.0, 140.0, 0.0)
	fill.light_energy = 0.32
	fill.light_color = Color(0.88, 0.95, 1.0)
	fill.shadow_enabled = false
	_viewport.add_child(fill)

	var face_light: OmniLight3D = OmniLight3D.new()
	face_light.name = "StoryVignetteFaceLight_%s" % letter
	face_light.position = Vector3(0.0, 2.0, 1.8)
	face_light.light_color = Color(1.0, 0.90, 0.72)
	face_light.light_energy = 0.5
	face_light.omni_range = 6.0
	face_light.shadow_enabled = false
	_viewport.add_child(face_light)

	_scene = SchoolStoryScene.new()
	_scene.name = "SchoolStoryScene_%s" % letter
	_viewport.add_child(_scene)
	_scene.build()

	_camera = Camera3D.new()
	_camera.name = "StoryVignetteCamera_%s" % letter
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_camera.near = 0.2
	_camera.far = 30.0
	_camera.current = true
	_viewport.add_child(_camera)

	_built = true
	if not visibility_changed.is_connected(_on_visibility_changed):
		visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()
	apply_picture("sharing_story")


## Change-guarded SubViewport update lifecycle. The host parks unused pool vignettes
## hidden; while hidden the viewport must not render (UPDATE_DISABLED -- the render
## target keeps its last frame; a size sync while parked may realloc it, so correctness
## is by the second frame after show, not the first), and on show it resumes at
## UPDATE_ALWAYS directly (never UPDATE_ONCE: the scene animates, and node processing
## continues while disabled). Guarded so reparent/hide/show churn assigns the mode at
## most once per state change.
func _set_viewport_active(active: bool) -> void:
	if _viewport == null or _viewport_active == active:
		return
	_viewport_active = active
	var target: int = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if _viewport.render_target_update_mode != target:
		_viewport.render_target_update_mode = target


func _on_visibility_changed() -> void:
	if is_inside_tree():
		_set_viewport_active(is_visible_in_tree())


func _enter_tree() -> void:
	_on_visibility_changed()


func _exit_tree() -> void:
	_set_viewport_active(false)


## Switches the miniature to the action named by a PLAY picture kind.
## Unknown kinds fall back to the story scene so a card never goes blank.
func apply_picture(kind: String) -> void:
	if not _built:
		return
	_picture = kind
	_scene.apply(_scene_kind_for_picture(kind))
	var setup: Dictionary = _scene.camera_setup()
	_camera.fov = float(setup.get("fov", 38.0))
	var cam_pos: Vector3 = setup.get("position", Vector3(0.05, 1.18, 3.20)) as Vector3
	# Solo-figure scenes get a gentle dolly-in so the character fills the
	# card (the shared scene framings are tuned for the wider Simulate stills).
	if _scene.current_scene == SchoolStoryScene.SCENE_LOLA \
			or _scene.current_scene == SchoolStoryScene.SCENE_SHOP:
		cam_pos.z *= 0.78
	_camera.look_at_from_position(
		cam_pos,
		setup.get("look", Vector3(0.0, 0.88, 0.0)) as Vector3,
		Vector3.UP)


func _sync_viewport_size() -> void:
	if _viewport == null or size.x < 16.0 or size.y < 16.0:
		return
	_viewport.size = Vector2i(
		clampi(int(round(size.x)), 160, 640),
		clampi(int(round(size.y)), 120, 480))


func current_picture() -> String:
	return _picture


func scene_kind() -> String:
	return _scene.current_scene if _scene != null else ""


static func _scene_kind_for_picture(kind: String) -> String:
	match kind.strip_edges().to_lower():
		"keeping":
			return SchoolStoryScene.SCENE_KEEP
		"returning":
			return SchoolStoryScene.SCENE_RETURN
		"throwing":
			return SchoolStoryScene.SCENE_THROW
		"lola":
			return SchoolStoryScene.SCENE_LOLA
		"shopkeeper":
			return SchoolStoryScene.SCENE_SHOP
		"ball":
			return SchoolStoryScene.SCENE_BALL
		"girl":
			return SchoolStoryScene.SCENE_SPEAK
		"book":
			return SchoolStoryScene.SCENE_THROWBOOK
		"purse":
			return SchoolStoryScene.SCENE_STORY
	return SchoolStoryScene.SCENE_STORY

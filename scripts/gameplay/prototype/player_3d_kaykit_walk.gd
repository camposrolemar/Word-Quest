extends Player3D
## Boy-only prototype player that uses the retargeted KayKit `Walking_A` clip instead of the
## procedural IK walk. Everything else (Idle, Run, Wade, Swim, movement, input) is inherited
## unchanged from `Player3D`.

const WALK_KAYKIT_PATH: String = "res://resources/animation/WalkKayKit.tres"

func _ready() -> void:
	Player3D._animation_library_cache.clear()
	super._ready()

func _synthesize_walk(library: AnimationLibrary) -> void:
	# Do not synthesize. Load the retargeted KayKit walk and register it under the name the
	# rest of Player3D expects ("Walk"), so all locomotion logic is unchanged.
	if library == null:
		return
	if library.has_animation("Walk"):
		library.remove_animation("Walk")
	var baked: Animation = load(WALK_KAYKIT_PATH) as Animation
	if baked == null:
		push_warning("Player3DPrototypeKayKit: could not load %s; falling back to procedural walk." % WALK_KAYKIT_PATH)
		super._synthesize_walk(library)
		return
	# In place: no root motion, linear loop.
	baked.loop_mode = Animation.LOOP_LINEAR
	library.add_animation("Walk", baked)
	print("Player3DPrototypeKayKit: using retargeted KayKit Walk (%.3fs)" % baked.length)
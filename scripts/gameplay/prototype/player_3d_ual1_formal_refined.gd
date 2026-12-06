extends Player3D
## Boy-only prototype using refined UAL1 Walk_Formal with foot-height correction.

const CLIP_PATH: String = "res://resources/animation/WalkUAL1FormalRefined.tres"

func _ready() -> void:
	Player3D._animation_library_cache.clear()
	super._ready()

func _synthesize_walk(library: AnimationLibrary) -> void:
	if library == null:
		return
	if library.has_animation("Walk"):
		library.remove_animation("Walk")
	var baked: Animation = load(CLIP_PATH) as Animation
	if baked == null:
		push_warning("Prototype: could not load %s" % CLIP_PATH)
		super._synthesize_walk(library)
		return
	baked.loop_mode = Animation.LOOP_LINEAR
	library.add_animation("Walk", baked)
	print("Prototype: using UAL1 Walk_Formal Refined (%.3fs)" % baked.length)
extends Player3D
## Girl-only prototype: Phase 10 refined walk + UAL1 Sprint run candidate.

const WALK_CLIP_PATH: String = "res://resources/animation/WalkUAL1GirlRefined.tres"
const RUN_CLIP_PATH: String = "res://resources/animation/RunUAL1Sprint.tres"

func _ready() -> void:
	Player3D._animation_library_cache.clear()
	super._ready()
	_inject_run()

func _synthesize_walk(library: AnimationLibrary) -> void:
	if library == null:
		return
	if library.has_animation("Walk"):
		library.remove_animation("Walk")
	var baked: Animation = load(WALK_CLIP_PATH) as Animation
	if baked != null:
		baked.loop_mode = Animation.LOOP_LINEAR
		library.add_animation("Walk", baked)
		print("Prototype: using refined Girl walk (%.3fs)" % baked.length)
	else:
		super._synthesize_walk(library)

func _inject_run() -> void:
	var ap: AnimationPlayer = get("_animation_player") as AnimationPlayer
	if ap == null:
		return
	var lib: AnimationLibrary = ap.get_animation_library("")
	if lib == null:
		return
	if lib.has_animation("Root|Run"):
		lib.remove_animation("Root|Run")
	var baked: Animation = load(RUN_CLIP_PATH) as Animation
	if baked == null:
		push_warning("Prototype: could not load %s" % RUN_CLIP_PATH)
		return
	baked.loop_mode = Animation.LOOP_LINEAR
	lib.add_animation("Run", baked)
	print("Prototype: using UAL1 Sprint run (%.3fs)" % baked.length)

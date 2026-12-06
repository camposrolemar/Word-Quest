extends Player3D
## Isolated PoC: procedural IK legs+hips + Quaternius UAL1 upper body.
## Not for production. Loads hybrid_walk.tres and hybrid_walk_stroll.tres.

const HYBRID_WALK := "res://resources/animation/hybrid_walk.tres"
const HYBRID_STROLL := "res://resources/animation/hybrid_walk_stroll.tres"

func _ready() -> void:
	Player3D._animation_library_cache.clear()
	super._ready()

func _synthesize_walk(library: AnimationLibrary) -> void:
	if library == null:
		return
	_install_hybrid(library, "Walk", HYBRID_WALK)
	_install_hybrid(library, "WalkStroll", HYBRID_STROLL)

func _install_hybrid(library: AnimationLibrary, clip_name: String, path: String) -> void:
	if library.has_animation(clip_name):
		library.remove_animation(clip_name)
	var anim: Animation = load(path) as Animation
	if anim == null:
		push_warning("HybridWalk PoC: missing %s" % path)
		return
	anim.loop_mode = Animation.LOOP_LINEAR
	library.add_animation(clip_name, anim)
	print("HybridWalk PoC: installed %s (%.3fs, %d tracks)" % [clip_name, anim.length, anim.get_track_count()])
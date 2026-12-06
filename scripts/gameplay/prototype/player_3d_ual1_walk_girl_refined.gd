extends Player3D
## Girl-only prototype using the refined UAL1 Walk (Phase 10).
##
## Separate from `player_3d_ual1_walk.gd`, which the Boy prototype keeps using
## unchanged: this script only ever loads the Girl-specific baked resource, so no
## Boy or production Girl avatar can pick it up.

const CLIP_PATH: String = "res://resources/animation/WalkUAL1GirlRefined.tres"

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
	print("Prototype: using UAL1 Walk Girl Refined (%.3fs)" % baked.length)

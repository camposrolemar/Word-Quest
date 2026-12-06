extends SceneTree
## Capture roof QA shots for the School campus (after gable roof fix).
## Run WINDOWED (not headless) so the viewport renders:
##   "C:\dev\godot\Godot.exe" --path "C:\Maglambing-Word-Quest" --script res://scripts/tools/capture_school_roof_qa.gd

const WORLD_SCENE := "res://scenes/gameplay/VillageWorld.tscn"
const OUT_DIR := "C:/Maglambing-Word-Quest-review/world_screens/school_roof_qa_after"
const SETTLE_FRAMES := 12
const WARMUP_FRAMES := 90

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var packed: PackedScene = load(WORLD_SCENE) as PackedScene
	if packed == null:
		push_error("Cannot load VillageWorld")
		quit(1)
		return
	var world: Node3D = packed.instantiate() as Node3D
	root.add_child(world)
	for _i in WARMUP_FRAMES:
		await process_frame
	await RenderingServer.frame_post_draw
	var campus: Node3D = world.get_node_or_null("SchoolCampus") as Node3D
	if campus == null:
		push_error("No SchoolCampus")
		quit(1)
		return
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	camera.fov = 55.0
	camera.near = 0.05
	camera.far = 600.0

	# Building data: [name, center, yaw_deg, total_w, floors]
	# A: (38,0,-143) yaw -90, 3*7=21, 2F
	# B: (38.5,0,-175) yaw 90, 4*7=28, 1F
	# C: (12.5,0,-175) yaw 90, 4*7=28, 1F
	# D: (12.5,0,-141) yaw 90, 5*5.5=27.5, 1F
	# All buildings: local X = length/gable axis, local Z = depth/front direction.
	# yaw 90: local X -> world -Z, local Z -> world +X
	# yaw -90: local X -> world +Z, local Z -> world -X
	var shots: Array[Dictionary] = []

	# Front elevations (looking at corridor/front face)
	shots.append(_shot("A_front_elevation", Vector3(24, 9, -143), Vector3(38, 5, -143)))
	shots.append(_shot("B_front_elevation", Vector3(26, 7, -175), Vector3(38.5, 3.5, -175)))
	shots.append(_shot("C_front_elevation", Vector3(24, 7, -175), Vector3(12.5, 3.5, -175)))
	shots.append(_shot("D_front_elevation", Vector3(24, 7, -141), Vector3(12.5, 3.5, -141)))

	# Side elevations (long eave side - showing roof slope profile)
	# For yaw 90 buildings, long eave sides face world +X and -X; front is +X. Rear is -X.
	# For yaw -90, front is -X, rear is +X.
	shots.append(_shot("A_side_elevation_rear", Vector3(50, 9, -143), Vector3(38, 5, -143)))
	shots.append(_shot("B_side_elevation_rear", Vector3(50, 7, -175), Vector3(38.5, 3.5, -175)))
	shots.append(_shot("C_side_elevation_rear", Vector3(2, 7, -175), Vector3(12.5, 3.5, -175)))
	shots.append(_shot("D_side_elevation_rear", Vector3(2, 7, -141), Vector3(12.5, 3.5, -141)))

	# Gable end close-ups - both ends for each building
	# Gable ends are at local ±X extremes. For yaw 90, local +X = world -Z, so ends at center.z - roof_hw and center.z + roof_hw
	# A: yaw -90, local +X = world +Z. roof_hw = 11.05. ends at z = -143+11.05=-131.95, -143-11.05=-154.05
	shots.append(_shot("A_gable_south_closeup", Vector3(38, 8.5, -125), Vector3(38, 6.5, -133)))
	shots.append(_shot("A_gable_north_closeup", Vector3(38, 8.5, -161), Vector3(38, 6.5, -153)))
	# B: yaw 90, roof_hw=14.55. ends at z = -175-14.55=-189.55, -175+14.55=-160.45
	shots.append(_shot("B_gable_north_closeup", Vector3(38.5, 6.5, -197), Vector3(38.5, 4.5, -189)))
	shots.append(_shot("B_gable_south_closeup", Vector3(38.5, 5.5, -154), Vector3(38.5, 5.0, -161)))
	# C: yaw 90, roof_hw=14.55. ends at z = -189.55, -160.45
	shots.append(_shot("C_gable_north_closeup", Vector3(12.5, 6.5, -197), Vector3(12.5, 4.5, -189)))
	shots.append(_shot("C_gable_south_closeup", Vector3(12.5, 6.5, -153), Vector3(12.5, 4.5, -161)))
	# D: yaw 90, roof_hw=14.3. ends at z = -141-14.3=-155.3, -141+14.3=-126.7
	shots.append(_shot("D_gable_north_closeup", Vector3(12.5, 6.5, -162), Vector3(12.5, 4.5, -155)))
	shots.append(_shot("D_gable_south_closeup", Vector3(12.5, 6.5, -120), Vector3(12.5, 4.5, -127)))

	# Elevated views showing ridge and both roof slopes
	shots.append(_shot("A_elevated_ridge_slopes", Vector3(50, 18, -130), Vector3(38, 4, -143)))
	shots.append(_shot("B_elevated_ridge_slopes", Vector3(50, 14, -162), Vector3(38.5, 2, -175)))
	shots.append(_shot("C_elevated_ridge_slopes", Vector3(2, 14, -162), Vector3(12.5, 2, -175)))
	shots.append(_shot("D_elevated_ridge_slopes", Vector3(2, 12, -128), Vector3(12.5, 2, -141)))

	# Full campus overview
	shots.append(_shot("campus_overview", Vector3(25, 42, -108), Vector3(25, 0, -155)))
	shots.append(_shot("campus_elevated_south", Vector3(25, 30, -118), Vector3(25, 0, -158)))

	for shot in shots:
		camera.global_position = shot["eye"] as Vector3
		camera.look_at(shot["look"] as Vector3, Vector3.UP)
		for _j in SETTLE_FRAMES:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		if img == null:
			push_error("No image for " + str(shot["name"]))
			continue
		var path := "%s/%s.png" % [OUT_DIR, shot["name"]]
		var err := img.save_png(path)
		if err != OK:
			push_error("Failed to save " + path)
		else:
			print("SAVED: ", path)
	print("DONE roof QA captures -> ", OUT_DIR)
	quit(0)

func _shot(name: String, eye: Vector3, look: Vector3) -> Dictionary:
	return {"name": name, "eye": eye, "look": look}

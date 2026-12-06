extends Node
## Launcher kept deliberately tiny: the driver is added to the root so it survives the
## real SceneRouter transitions the production game performs.

func _ready() -> void:
	var driver: Node = (load("res://scripts/tools/production_flow_learn.gd") as Script).new()
	driver.name = "ProductionFlowLearnDriver"
	# The root is still setting up its own children during this _ready(); adding the
	# persistent driver has to wait for a safe boundary or Godot refuses it.
	get_tree().root.add_child.call_deferred(driver)
	driver.call_deferred("begin")

extends Node
## Adds the persistent driver to /root before changing away from this launcher scene.

func _ready() -> void:
	var driver: Node = (load("res://scripts/tools/production_flow_explore.gd") as Script).new()
	driver.name = "ProductionFlowExploreDriver"
	get_tree().root.add_child.call_deferred(driver)
	driver.call_deferred("begin")

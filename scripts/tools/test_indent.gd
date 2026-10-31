extends Control
func _gui_input(event: InputEvent) -> void:
	var x: int = 1
	if x == 1:
		print("a")
	_handle_input(event)

func _handle_input(event: InputEvent) -> void:
	pass

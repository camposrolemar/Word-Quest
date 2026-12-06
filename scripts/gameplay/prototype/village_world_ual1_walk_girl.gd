extends VillageWorld
## Girl-only prototype scene root: forces the Girl avatar so UAL1 Walk can be
## evaluated with the existing Girl model, skeleton, hair and skirt. Production
## Girl animation selection is unchanged (this is a separate prototype scene).

func _configure_player() -> void:
	var avatar: Player3D = get_node_or_null("Player") as Player3D
	if avatar == null:
		return
	configure_avatar(avatar, "girl")

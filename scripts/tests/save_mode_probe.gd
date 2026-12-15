extends SceneTree
## Fresh-process probe for test_save_write_protection.gd.
##
## Started by that test as a separate Godot process in four launch shapes
## (headless smoke, isolated, worker-recheck, read-only via the scene probe).
## Prints the resolved SaveSystem mode and, per mode argument, attempts exactly
## one guarded operation. It never writes the production save: `write` goes
## through the public async API (refused unless isolated) and `worker` targets
## the isolated path only.
##
## Modes (user arguments after `--`): write | worker | flags

var _save_system: Node = null


func _initialize() -> void:
	_save_system = root.get_node_or_null("SaveSystem")
	if _save_system == null:
		print("MODE unavailable: SaveSystem autoload missing")
		quit(2)
		return
	var mode: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg in ["write", "worker", "flags"]:
			mode = arg
	print("MODE test_mode=%s writes_locked=%s prod_ro=%s path=%s" % [
		str(_save_system.call("is_test_mode")),
		str(_save_system.get("writes_locked")),
		str(_save_system.get("production_read_only")),
		str(_save_system.get("save_path")),
	])
	match mode:
		"write":
			if not bool(_save_system.get("writes_locked")) \
					and not bool(_save_system.call("is_test_mode")):
				print("WRITE_SKIPPED_NORMAL_MODE")
				quit(0)
				return
			var accepted: bool = bool(_save_system.call(
				"write_save_async", {"__probe__": true}))
			var flushed: bool = bool(_save_system.call("flush_pending_writes"))
			print("WRITE accepted=%s flushed=%s err=%s" % [
				accepted, flushed, str(_save_system.call("last_write_error"))])
		"worker":
			_save_system.call("lock_writes", "probe worker recheck")
			var target: String = str(_save_system.get("save_path"))
			_save_system.call("_write_worker",
				"{\"version\":2,\"payload\":{\"__probe__\":true}}", target, 999999)
			print("WORKER err=%s file_exists=%s" % [
				str(_save_system.call("last_write_error")),
				FileAccess.file_exists(target)])
		_:
			pass
	quit(0)

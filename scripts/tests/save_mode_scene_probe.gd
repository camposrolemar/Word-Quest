extends Node
## Scene-launched half of the save write-protection proof.
##
## Unlike the `--script` probe, a scene launch carries no automation signature
## by itself, so this file can be started in a genuinely normal (windowed,
## flag-free) process to prove interactive launches still resolve production
## with writes unlocked -- without ever writing: it only prints the resolved
## mode, optionally attempts one guarded async write when `--probe-write` is
## passed (headless-smoke and isolated children), then quits.

func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var ss: Node = get_tree().root.get_node_or_null("SaveSystem")
	if ss == null:
		print("MODE unavailable: SaveSystem autoload missing")
		get_tree().quit(2)
		return
	print("ARGS ", OS.get_cmdline_args())
	print("MODE test_mode=%s writes_locked=%s prod_ro=%s path=%s" % [
		str(ss.call("is_test_mode")),
		str(ss.get("writes_locked")),
		str(ss.get("production_read_only")),
		str(ss.get("save_path")),
	])
	print("EFFECTIVE_SAVE_PATH=%s" % str(ss.get("save_path")))
	print("ISOLATION test_dir=%s test_isolated=%s env=%s" % [
		str(ss.get("test_dir")), str(ss.call("test_isolated")),
		OS.get_environment("WQ_TEST_SAVE_DIR")])
	if not bool(ss.call("is_test_mode")) and not bool(ss.get("writes_locked")):
		# Never let this probe run as an unlocked normal launch: that shape could
		# autosave the production profile on exit.
		print("ISOLATION RESULT: FAIL - unlocked normal mode")
		get_tree().quit(3)
		return
	print("ISOLATION RESULT: PASS")
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--probe-write":
			# Safety interlock: never attempt a write from an unlocked normal-mode
			# process. If automated detection ever regresses, this probe must fail
			# the parent test by its MODE line WITHOUT touching production.
			if not bool(ss.get("writes_locked")) and not bool(ss.call("is_test_mode")):
				print("WRITE_SKIPPED_NORMAL_MODE")
				continue
			var accepted: bool = bool(ss.call("write_save_async", {"__probe__": true}))
			var flushed: bool = bool(ss.call("flush_pending_writes"))
			print("WRITE accepted=%s flushed=%s err=%s" % [
				accepted, flushed, str(ss.call("last_write_error"))])
	get_tree().quit(0)

extends SceneTree
## TEST-ONLY child process for test_child_timeout.gd.
##
## User args (after `--`):
##   --exit-code=<n>  exit with that code (default 0)
##   --hang           never exit, so the runner's timeout has to kill it
##
## It is a real Godot process so the timeout path is exercised against the
## same executable the suite spawns, not a synthetic stand-in.

func _initialize() -> void:
	var code: int = 0
	var hang: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--exit-code="):
			code = int(arg.trim_prefix("--exit-code="))
		elif arg == "--hang":
			hang = true
	if hang:
		while true:
			OS.delay_msec(50)
	quit(code)

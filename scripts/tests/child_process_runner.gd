class_name ChildProcessRunner
extends RefCounted
## Runs one child test process with a wall-clock timeout, so a hung scene test
## can never stall the whole suite forever.
##
## `run()` spawns with OS.execute_with_pipe(..., false): the pipes are
## non-blocking, the child's output is drained on every poll (a full pipe would
## block the child otherwise), and on timeout ONLY that pid is killed with
## OS.kill(). Unrelated processes are never touched. The exit code is read
## afterwards with OS.get_process_exit_code() (Godot 4.3+; this project is
## 4.7.2).
##
## `scene_result()` maps one child's outcome to the suite verdict, keeping the
## pre-timeout reason strings byte-identical ("clean", "exit code N",
## "N engine error(s) during the run").

const POLL_MSEC: int = 100
## How long a killed child may take to actually disappear before we report it.
const KILL_GRACE_MSEC: int = 5000


static func run(exe: String, args: PackedStringArray, timeout_msec: int) -> Dictionary:
	var started: int = Time.get_ticks_msec()
	var proc: Dictionary = OS.execute_with_pipe(exe, args, false)
	if proc.is_empty() or not proc.has("pid"):
		return {"code": -1, "timed_out": false, "elapsed_msec": 0,
			"timeout_msec": timeout_msec, "pid": -1, "killed": false, "output": ""}
	var pid: int = int(proc["pid"])
	var stdout_pipe: FileAccess = proc.get("stdio") as FileAccess
	var stderr_pipe: FileAccess = proc.get("stderr") as FileAccess
	var bytes: PackedByteArray = PackedByteArray()
	var timed_out: bool = false
	while OS.is_process_running(pid):
		_drain(stdout_pipe, bytes)
		_drain(stderr_pipe, bytes)
		if timeout_msec > 0 and Time.get_ticks_msec() - started >= timeout_msec:
			timed_out = true
			OS.kill(pid)
			var deadline: int = Time.get_ticks_msec() + KILL_GRACE_MSEC
			while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
				OS.delay_msec(POLL_MSEC)
			break
		OS.delay_msec(POLL_MSEC)
	var killed: bool = timed_out and not OS.is_process_running(pid)
	_drain(stdout_pipe, bytes)  # final drain after exit
	_drain(stderr_pipe, bytes)
	var code: int = -1
	if not OS.is_process_running(pid):
		code = OS.get_process_exit_code(pid)
	return {
		"code": code,
		"timed_out": timed_out,
		"elapsed_msec": Time.get_ticks_msec() - started,
		"timeout_msec": timeout_msec,
		"pid": pid,
		"killed": killed,
		"output": bytes.get_string_from_utf8(),
	}


## Suite verdict for one child. Timeout wins over every other signal.
static func scene_result(code: int, timed_out: bool, script_errors: int,
		elapsed_msec: int = 0, timeout_msec: int = 0, pid: int = -1) -> Dictionary:
	if timed_out:
		return {"ok": false, "reason": "TIMEOUT after %.1f s (limit %.1f s); child pid %d terminated"
			% [elapsed_msec / 1000.0, timeout_msec / 1000.0, pid]}
	if code != 0:
		return {"ok": false, "reason": "exit code %d" % code}
	if script_errors > 0:
		return {"ok": false, "reason": "%d engine error(s) during the run" % script_errors}
	return {"ok": true, "reason": "clean"}


static func _drain(pipe: FileAccess, into: PackedByteArray) -> void:
	if pipe == null:
		return
	while true:
		var chunk: PackedByteArray = pipe.get_buffer(4096)
		if chunk.is_empty():
			return
		into.append_array(chunk)

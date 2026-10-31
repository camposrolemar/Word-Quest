extends Node
## DIAGNOSTIC TOOL - proves Session 1 audio really reaches the output device.
##
## Not part of the game. A headless run proves nothing about sound: Godot falls back to the
## Dummy audio driver there, where every buffer is discarded. This probe runs the REAL
## window (so the platform's own driver, WASAPI on Windows, is in use), plays each of the
## fifteen Session 1 assets through the same AudioManager path the screens use, and samples
## `AudioServer.get_bus_peak_volume_*_db()` while it plays. A file that is silent, badly
## encoded or wired to a muted bus shows up as a peak at -80 dB or a `playing` flag that
## never rises.
##
##   Godot.exe --path C:\Maglambing-Word-Quest --resolution 1280x720 \
##       scenes/tools/probe_session1_audio.tscn
##
## Prints one line per asset and ends with PROBE RESULT: PASS/FAIL.

const SAMPLE_MS: int = 700
const SILENCE_FLOOR_DB: float = -55.0

const WORDS: Array = ["the", "a", "to", "is", "it"]
const SENTENCES: Array = [
	"It is a bag.",
	"The bag is here.",
	"I go to the room.",
	"It is a toy.",
	"It is a book.",
]

var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("probe_session1_audio")
	await get_tree().process_frame
	print("WORD QUEST - Session 1 audio playback probe")
	print("Audio driver: %s" % (AudioServer.get_driver_name() if AudioServer.has_method("get_driver_name") else "(n/a)"))
	print("Output device: %s" % AudioServer.get_output_device())
	print("")

	for word: String in WORDS:
		await _probe_voice("word_%s" % word, Session1Audio.word_stream(word))
	for sentence: String in SENTENCES:
		await _probe_voice("sentence %s" % sentence, Session1Audio.sentence_stream(sentence))
	for key: String in Session1Audio.SFX_KEYS:
		await _probe_sfx(key, Session1Audio.sfx_stream(key))

	# The two things a screen cannot prove for itself: that a mute really silences the bus,
	# and that turning it back on really restores it.
	AudioManager.set_voice_enabled(false)
	Session1Audio.play_word("the")
	await get_tree().process_frame
	_check(not AudioManager.is_voice_playing(), "voice muted off refuses to start")
	AudioManager.set_voice_enabled(true)
	AudioManager.set_sfx_enabled(false)
	_check(not Session1Audio.play_sfx(Session1Audio.KEY_CORRECT), "sfx muted off refuses to start")
	AudioManager.set_sfx_enabled(true)

	print("")
	if _failures == 0:
		print("PROBE RESULT: PASS - every Session 1 asset produced measurable output.")
	else:
		print("PROBE RESULT: FAIL - %d asset(s) produced no usable output." % _failures)
	if not _save.finish():
		get_tree().quit(1)
		return
	get_tree().quit(0 if _failures == 0 else 1)


## Polls the bus for the whole life of the clip and keeps the loudest sample.
## A single snapshot at a fixed delay lied about the short assets: a 60ms click or the
## word "it" is already finished by then, and reported -200 dB / not playing.
func _sample_buses(bus_indices: Array[int], seconds: float) -> float:
	var peak: float = -200.0
	var elapsed: float = 0.0
	var step: float = 0.03
	while elapsed < seconds:
		await get_tree().create_timer(step).timeout
		elapsed += step
		for bus: int in bus_indices:
			if bus < 0:
				continue
			peak = maxf(peak, AudioServer.get_bus_peak_volume_left_db(bus, 0))
			peak = maxf(peak, AudioServer.get_bus_peak_volume_right_db(bus, 0))
	return peak


func _probe_voice(label: String, stream: AudioStream) -> void:
	if stream == null:
		_check(false, "%s: no stream to play" % label)
		return
	AudioManager.stop_voice()
	await get_tree().process_frame
	var started: bool = AudioManager.play_voice(stream)
	var voice_bus: int = AudioServer.get_bus_index("Voice")
	var peak: float = await _sample_buses([0, voice_bus], SAMPLE_MS / 1000.0)
	AudioManager.stop_voice()
	_check(started and peak > SILENCE_FLOOR_DB,
		"%s: started=%s peak=%.1f dB" % [label, str(started), peak])


func _probe_sfx(key: String, stream: AudioStream) -> void:
	if stream == null:
		_check(false, "%s: no stream to play" % key)
		return
	AudioManager.stop_all_sfx()
	await get_tree().process_frame
	var started: bool = AudioManager.play_sfx(stream)
	var sfx_bus: int = AudioServer.get_bus_index("SFX")
	var peak: float = await _sample_buses([0, sfx_bus], SAMPLE_MS / 1000.0)
	AudioManager.stop_all_sfx()
	_check(started and peak > SILENCE_FLOOR_DB, "%s: started=%s peak=%.1f dB" % [key, str(started), peak])


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
		return
	_failures += 1
	print("   FAIL %s" % message)

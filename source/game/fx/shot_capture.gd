class_name ShotCapture
extends Node
## Opt-in visual QA capture (debug builds): user args `--shot=<png path> [--shot-delay=seconds] [--shot-count=N]
## [--shot-interval=seconds]` save viewport screenshots after the delay and quit. Used for look comparisons
## (before/after lighting changes) without a human at the screen. Combine with `--endless`/`--arena`.

var path := ""
var delay := 4.0
var count := 1
var interval := 0.5
var _t := 0.0
var _taken := 0
var _frames := 0

static func wanted() -> bool:
	if not OS.is_debug_build():
		return false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			return true
	return false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--shot="):
			path = v
		elif a.begins_with("--shot-delay="):
			delay = float(v)
		elif a.begins_with("--shot-count="):
			count = maxi(1, int(v))
		elif a.begins_with("--shot-interval="):
			interval = float(v)

func _process(dt: float) -> void:
	_t += dt
	_frames += 1
	if _frames % 30 == 0:
		print("ShotCapture: frame ", _frames, " t ", snappedf(_t, 0.1))
	if _t < delay + interval * _taken:
		return
	var img := get_viewport().get_texture().get_image()
	var p := path if count == 1 else path.get_basename() + "_%d.png" % _taken
	if not p.is_absolute_path() and not p.begins_with("user://"):
		p = ProjectSettings.globalize_path("res://") + p
	img.save_png(p)
	print("ShotCapture: saved ", p)
	_taken += 1
	if _taken >= count:
		set_process(false)
		get_node("/root/AudioDirector").quit_game()

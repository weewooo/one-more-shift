class_name PerfLog
extends Node
## Opt-in frame-time logger for debug builds. Pass `--perf-log` after `--`. Writes user://perf/perf_<stamp>.csv
## (frame, ms) and perf_<stamp>_summary.txt (avg fps, 1% low, p99, max, memory) on exit. First WARMUP frames are excluded.
## Optional `--perf-log-seconds=N` quits the game after N seconds (unattended exe runs).

const WARMUP := 120
var _ms := PackedFloat32Array()
var _stamp := ""
var _t0 := 0
var _limit := 0.0
var _written := false

static func wanted() -> bool:
	return OS.is_debug_build() and OS.get_cmdline_user_args().has("--perf-log")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000
	_stamp = Time.get_datetime_string_from_system().replace(":", "-")
	_t0 = Time.get_ticks_msec()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--perf-log-seconds="):
			_limit = float(a.get_slice("=", 1))

func _process(dt: float) -> void:
	_ms.append(dt * 1000.0)
	if _limit > 0.0 and (Time.get_ticks_msec() - _t0) / 1000.0 >= _limit:
		set_process(false)
		get_node("/root/AudioDirector").quit_game()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		write()

func _exit_tree() -> void:
	write()

func summary() -> Dictionary:
	var v := _ms.slice(mini(WARMUP, _ms.size()))
	if v.is_empty():
		return {}
	var s := Array(v)
	s.sort()
	var sum := 0.0
	for x in s:
		sum += x
	var avg: float = sum / s.size()
	var tail := s.slice(int(s.size() * 0.99))
	var tsum := 0.0
	for x in tail:
		tsum += x
	return {"frames": s.size(), "avg_fps": 1000.0 / avg, "avg_ms": avg, "p99_ms": s[mini(int(s.size() * 0.99), s.size() - 1)],
		"low1_fps": 1000.0 / (tsum / maxf(tail.size(), 1)), "max_ms": s.back(),
		"mem_static_mb": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		"video_mb": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0,
		"res": str(get_viewport().get_visible_rect().size), "preset": FxQuality.preset_key()}

func write() -> void:
	if _written or _ms.size() < 2:
		return
	_written = true
	DirAccess.make_dir_recursive_absolute("user://perf")
	var f := FileAccess.open("user://perf/perf_%s.csv" % _stamp, FileAccess.WRITE)
	if f:
		f.store_line("frame,ms")
		for i in _ms.size():
			f.store_line("%d,%.3f" % [i, _ms[i]])
	var sm := summary()
	var line := "PERF avg_fps=%.0f avg_ms=%.3f p99_ms=%.3f low1_fps=%.0f max_ms=%.2f frames=%d mem_static_mb=%.0f video_mb=%.0f res=%s preset=%s" % [
		sm.get("avg_fps", 0), sm.get("avg_ms", 0), sm.get("p99_ms", 0), sm.get("low1_fps", 0), sm.get("max_ms", 0), sm.get("frames", 0),
		sm.get("mem_static_mb", 0), sm.get("video_mb", 0), sm.get("res", ""), sm.get("preset", "")]
	var g := FileAccess.open("user://perf/perf_%s_summary.txt" % _stamp, FileAccess.WRITE)
	if g:
		g.store_line(line)
	print(line)

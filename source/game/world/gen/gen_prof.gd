class_name GenProf
extends RefCounted
## Opt-in timing marks for the world code: run with user arg `--gen-prof`; prints "GENPROF <label> <ms> f<frame>" for marks >= 1 ms.
## With `--gen-prof` it also writes a per-frame trace user://perf/genprof_<stamp>.csv (PERF-H): frame ms, render CPU ms, GPU ms,
## new pipeline compilations (Godot 4 pipeline/ubershader specializations), nodes added/removed per category, world notes + marks.

static var on := OS.is_debug_build() and OS.get_cmdline_user_args().has("--gen-prof")

static func t() -> int:
	return Time.get_ticks_usec() if on else 0

static func mark(label: String, t0: int, min_ms := 1.0) -> void:
	if not on:
		return
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	if ms >= min_ms:
		print("GENPROF %s %.2f ms f%d" % [label, ms, Engine.get_process_frames()])
		_frame_marks.append("%s=%.1f" % [label, ms])

static var notes: Array = []           ## [frame, label] ring of recent world events (only filled with --gen-prof)
static var _frame_notes: PackedStringArray = []
static var _frame_marks: PackedStringArray = []

static func note(label: String) -> void:
	if not on:
		return
	notes.append([Engine.get_process_frames(), label])
	_frame_notes.append(label)
	if notes.size() > 40:
		notes.pop_front()

# ---- per-frame trace ----
const CATS := ["light", "shadowlight", "char", "rigid", "bone", "area", "static", "mesh", "particles", "decal", "audio", "other"]
static var _f: FileAccess
static var _added := {}
static var _removed := 0
static var _pipe_prev := PackedInt64Array([0, 0, 0, 0, 0])
static var _vp_rid := RID()
static var _rows := 0

static func _cat(n: Node) -> String:
	if n is Light3D:
		return "shadowlight" if (n as Light3D).shadow_enabled else "light"
	if n is CharacterBody3D:
		return "char"
	if n is PhysicalBone3D:
		return "bone"
	if n is RigidBody3D:
		return "rigid"
	if n is Area3D:
		return "area"
	if n is StaticBody3D:
		return "static"
	if n is GPUParticles3D or n is CPUParticles3D:
		return "particles"
	if n is Decal:
		return "decal"
	if n is MeshInstance3D or n is MultiMeshInstance3D:
		return "mesh"
	if n is AudioStreamPlayer3D or n is AudioStreamPlayer:
		return "audio"
	return "other"

static func _on_added(n: Node) -> void:
	var c := _cat(n)
	_added[c] = int(_added.get(c, 0)) + 1

static func _on_removed(_n: Node) -> void:
	_removed += 1

static func _pipes() -> PackedInt64Array:
	return PackedInt64Array([
		int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS)),
		int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH)),
		int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE)),
		int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)),
		int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION))])

static func _trace_open() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	DirAccess.make_dir_recursive_absolute("user://perf")
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	_f = FileAccess.open("user://perf/genprof_%s.csv" % stamp, FileAccess.WRITE)
	if _f == null:
		push_warning("GENPROF cannot write trace: %s" % error_string(FileAccess.get_open_error()))
		return
	tree.node_added.connect(_on_added)
	tree.node_removed.connect(_on_removed)
	_vp_rid = tree.root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_vp_rid, true)
	print("GENPROF trace ", ProjectSettings.globalize_path("user://perf/genprof_%s.csv" % stamp))
	var head := "frame,usec,ms,render_cpu_ms,gpu_ms,pipe_canvas,pipe_mesh,pipe_surface,pipe_draw,pipe_spec,removed,nodes,objects,draw_calls,vmem_mb"
	for c in CATS:
		head += ",add_" + c
	head += ",notes,marks"
	_f.store_line(head)
	_pipe_prev = _pipes()

static func _trace_row(dt_ms: float) -> void:
	if _f == null:
		return
	var p := _pipes()
	var line := "%d,%d,%.3f,%.3f,%.3f" % [Engine.get_process_frames(), Time.get_ticks_usec(), dt_ms,
		RenderingServer.viewport_get_measured_render_time_cpu(_vp_rid) + RenderingServer.get_frame_setup_time_cpu(),
		RenderingServer.viewport_get_measured_render_time_gpu(_vp_rid)]
	for i in 5:
		line += ",%d" % (p[i] - _pipe_prev[i])
	_pipe_prev = p
	line += ",%d,%d,%d,%d,%.0f" % [_removed, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0]
	for c in CATS:
		line += ",%d" % int(_added.get(c, 0))
	line += "," + "|".join(_frame_notes).replace(",", ";") + "," + "|".join(_frame_marks).replace(",", ";")
	_f.store_line(line)
	_added.clear()
	_removed = 0
	_frame_notes.clear()
	_frame_marks.clear()
	_rows += 1
	if _rows % 120 == 0:
		_f.flush()

## Called once per frame by the streamer: writes the trace row; prints the recent notes when a frame took longer than `limit_ms`.
static func frame_check(dt_ms: float, limit_ms := 16.7) -> void:
	if not on:
		return
	if _f == null and _rows == 0:
		_rows = 1
		_trace_open()
	_trace_row(dt_ms)
	if dt_ms < limit_ms:
		return
	var f := Engine.get_process_frames()
	var recent := notes.filter(func(n: Array) -> bool: return f - int(n[0]) <= 2).map(func(n: Array) -> String: return "%d:%s" % [f - int(n[0]), n[1]])
	print("GENHITCH %.1f ms f%d notes %s" % [dt_ms, f, ", ".join(recent)])

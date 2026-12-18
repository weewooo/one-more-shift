extends Node
## GP-WLD streaming hitch profiler (headless, no Player needed): a stand-in player walks the spine of a seed at 10 m/s through N
## chunks while the real ChunkStreamer loads / pools / unloads around it. Reports per-frame time (max, p99), which frames
## coincide with chunk attach / dynamic build, and the streamer's own max attach ms. Pass `--gen-prof` for per-step marks.
## godot --headless --path . res://tests/smoke_gp_wld_stream.tscn -- [--seed=4242] [--chunks=14] [--limit-ms=40]

class FakePlayer extends Node3D:
	var velocity := Vector3(0, -0.1, 0)
	func is_on_floor() -> bool:
		return true

var st: ChunkStreamer
var pl: FakePlayer
var frames: Array = []        ## [ms, label]
var route: Array = []
var seg := 0
var seg_t := 0.0
var _last := 0
var _loaded_at := {}
var limit_ms := 40.0
var seed_v := 4242
var n_chunks := 14
var started := false

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			seed_v = int(a.get_slice("=", 1))
		elif a.begins_with("--chunks="):
			n_chunks = int(a.get_slice("=", 1))
		elif a.begins_with("--limit-ms="):
			limit_ms = float(a.get_slice("=", 1))
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	add_child(env)
	pl = FakePlayer.new()
	add_child(pl)
	st = ChunkStreamer.new()
	st.player = pl
	add_child(st)
	await get_tree().process_frame
	var t0 := Time.get_ticks_usec()
	var ms := st.regenerate(seed_v)
	print("regenerate %.1f ms, live %d" % [ms, st.live.size()])
	st.gen.ensure_depth(n_chunks + 4)
	var idx := 0
	var spine: Array = [0]
	while spine.size() < n_chunks:
		var nxt := -1
		for e in st.gen.edges:
			if e["a"] == idx:
				nxt = e["b"]
				break
		if nxt < 0:
			break
		spine.append(nxt)
		idx = nxt
	for ix in spine:
		var p := st.gen.placed[ix] as ChunkGenerator.Placed
		var e: Dictionary = p.exit_world(0)
		if ix != 0:
			route.append(p.entry_world(0)["pos"] + Vector3(0, 0.15, 0) - st.offset)
		route.append(e["pos"] + Vector3(0, 0.15, 0) - st.offset - e["facing"] * 0.5)
	pl.global_position = route[0]
	st.chunk_loaded.connect(func(i: int) -> void:
		var frame := Engine.get_process_frames()
		assert(not _loaded_at.has(frame), "multiple streamed chunks attached in a render frame")
		_loaded_at[frame] = "attach:" + String((st.gen.placed[i] as ChunkGenerator.Placed).def.id))
	_last = Time.get_ticks_usec()
	started = true

func _process(_dt: float) -> void:
	if not started:
		return
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	_last = now
	var f := Engine.get_process_frames()
	var tag := ""
	for k in [f, f - 1]:
		if _loaded_at.has(k):
			tag = _loaded_at[k]
	frames.append([ms, tag + " proc=%.1f phys=%.1f nav=%.1f" % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS) * 1000.0], f])
	# move the stand-in player along the route (10 m/s)
	if seg < route.size() - 1:
		var a: Vector3 = route[seg]
		var b: Vector3 = route[seg + 1]
		seg_t += 10.0 * _dt
		var l := a.distance_to(b)
		if seg_t >= l:
			seg_t -= l
			seg += 1
		pl.global_position = a.lerp(b, minf(seg_t / maxf(l, 0.01), 1.0)) if seg < route.size() - 1 else b
	else:
		_finish()

func _finish() -> void:
	started = false
	var times: Array = frames.map(func(r): return r[0])
	times.sort()
	var worst: Array = frames.duplicate()
	worst.sort_custom(func(x, y): return x[0] > y[0])
	var skip := 10   # ignore the first frames after regenerate
	var real := frames.slice(skip)
	var mx := 0.0
	var mx_f := 0
	var over := 0
	var sum := 0.0
	for r in real:
		sum += r[0]
		if r[0] > mx:
			mx = r[0]
			mx_f = r[2]
		if r[0] > limit_ms:
			over += 1
	print("STREAM frames %d avg %.2f ms p99 %.2f ms max %.2f ms (frame %d) over %.0f ms: %d | streamer step max %.2f ms, attach max %.2f ms, built %d pooled %d unloaded %d kills %d" % [real.size(), sum / maxf(real.size(), 1), times[int(times.size() * 0.99)], mx, mx_f, limit_ms, over, st.max_step_ms, st.max_finalize_ms, st.stats["built"], st.stats["pooled"], st.stats["unloaded"], st.stats["kills"]])
	var shown := 0
	for r in worst:
		if shown >= 8:
			break
		print("  worst %.2f ms f%d %s" % [r[0], r[2], r[1]])
		shown += 1
	# tools/test.ps1 needs a PASSED marker from every smoke
	if mx > limit_ms * 3.0:
		print("SMOKE GP-WLD STREAM FAIL max frame %.2f ms > %.0f ms" % [mx, limit_ms * 3.0])
	else:
		print("SMOKE GP-WLD STREAM PASSED (max frame %.2f ms)" % mx)
	get_node("/root/AudioDirector").quit_game(1 if mx > limit_ms * 3.0 else 0)

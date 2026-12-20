extends RefCounted

func run() -> Array:
	var failures := []
	var raw := PackedFloat32Array([999.0, 40.0, 20.0, 10.0, 30.0])
	var sm := PerfLog.frame_summary(raw, 1)
	if sm.frames != 4 or sm.median_ms != 25.0 or sm.avg_fps != 40.0 or sm.spikes_over_33ms != 1:
		failures.append("Warmup, even median, mean FPS or 33ms spike count")
	if sm.max_ms != 40.0 or sm.low01_fps != 25.0 or raw[1] != 40.0:
		failures.append("Small sample low or destructive sorting")
	if not PerfLog.frame_summary(raw, 5).is_empty() or not PerfLog.frame_summary(PackedFloat32Array([0.0]), 0).is_empty():
		failures.append("Empty or invalid samples must not become performance claims")
	var sequence := PackedFloat32Array()
	for i in range(1001, 0, -1):
		sequence.append(float(i))
	sm = PerfLog.frame_summary(sequence, 0)
	if sm.median_ms != 501.0 or sm.p95_ms != 951.0 or sm.p99_ms != 991.0:
		failures.append("Upper-index percentile contract")
	if not is_equal_approx(sm.low1_fps, 1000.0 / 996.0) or not is_equal_approx(sm.low01_fps, 1000.0 / 1000.5):
		failures.append("Lows must use mean frame time of ceiling-sized tails")
	var samples: Array[Dictionary] = [
		{"frame": 120, "mem_static_mb": 80.0, "physics_ms": 3.0},
		{"frame": 140, "mem_static_mb": 92.0, "physics_ms": 1.0, "render_gpu_ms": 2.0},
		{"frame": 160, "mem_static_mb": 86.0, "physics_ms": 2.0}]
	var counters := PerfLog.counter_summary(samples)
	if counters.mem_static_mb.change != 6.0 or counters.mem_static_mb.max != 92.0 or counters.physics_ms.mean != 2.0:
		failures.append("Sampled memory growth, high water mark or mean physics time")
	if counters.has("frame") or counters.render_gpu_ms.count != 1 or counters.render_gpu_ms.mean != 2.0:
		failures.append("Missing timings must not be averaged as zero")
	return failures

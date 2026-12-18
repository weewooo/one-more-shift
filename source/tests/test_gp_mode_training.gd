extends RefCounted
## Training aim-trainer: pure motion, plan mix, scoring (headless).

func run() -> Array:
	var f: Array = []
	var p := TrainingRange.plan(8, 0.6)
	var statics := p.count(DummyMover.Pattern.STATIC)
	if p.size() != 8 or statics < 1 or statics > 4:
		f.append("plan must mix static and moving: %s" % [p])
	for k in [DummyMover.Pattern.STRAFE, DummyMover.Pattern.ADAD, DummyMover.Pattern.VERTICAL, DummyMover.Pattern.DISTANCE]:
		if not p.has(k):
			f.append("plan missing pattern %d" % k)
	# motion bounds + movement
	for pat in [DummyMover.Pattern.STRAFE, DummyMover.Pattern.DISTANCE]:
		var lo := 0.0
		var hi := 0.0
		for i in 200:
			var o := DummyMover.offset_at(pat, i * 0.05, Vector3.RIGHT, 4.0, 3.0)
			lo = minf(lo, o.x)
			hi = maxf(hi, o.x)
		if lo > -3.5 or hi < 3.5 or lo < -4.01 or hi > 4.01:
			f.append("pattern %d range wrong %f..%f" % [pat, lo, hi])
	var up := 0.0
	for i in 100:
		up = maxf(up, DummyMover.offset_at(DummyMover.Pattern.VERTICAL, i * 0.02, Vector3.RIGHT, 1.0, 1.0).y)
	if up < 1.0 or up > 1.35:
		f.append("vertical hop height %f" % up)
	if DummyMover.offset_at(DummyMover.Pattern.STATIC, 3.0, Vector3.RIGHT, 4.0, 3.0) != Vector3.ZERO:
		f.append("static must not move")
	# ADAD stays in range and flips
	var m := DummyMover.new()
	m.pattern = DummyMover.Pattern.ADAD
	m.amplitude = 3.0
	m.speed = 4.0
	var flips := 0
	var last := 1.0
	for i in 600:
		m._tick(1.0 / 60.0)
		var pos := m._current_offset().x
		if absf(pos) > 3.001:
			f.append("ADAD out of range %f" % pos)
			break
		var d := signf(m._adad_dir)
		if d != last:
			flips += 1
			last = d
	if flips < 4:
		f.append("ADAD should flip direction often, got %d" % flips)
	m.free()
	# scoring
	if TrainingRange.kill_points(true, 0.0) != 150 or TrainingRange.kill_points(false, 0.0) != 100:
		f.append("static kill points")
	if TrainingRange.kill_points(false, 3.0) <= TrainingRange.kill_points(false, 0.0):
		f.append("moving targets must pay more")
	if TrainingRange.accuracy_of(3, 4) != 0.75 or TrainingRange.accuracy_of(5, 0) != 0.0 or TrainingRange.accuracy_of(9, 3) != 1.0:
		f.append("accuracy math")
	return f

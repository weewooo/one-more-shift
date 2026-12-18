extends RefCounted
## Headless checks for the lash presentation math: finite, settles, tapered, budgets scale, no growth, frees itself.

func run() -> Array:
	var f := []
	var pts := PackedVector3Array()
	for i in 17:
		pts.append(Vector3(0, 0, -float(i)))
	var out := PackedVector3Array()
	for since in [0.0, 0.05, 0.2, 0.6, 2.0]:
		var amp := LashMotion.wave_amp(since, 12.0)
		LashMotion.apply_wave(pts, out, since, amp)
		for i in out.size():
			if not out[i].is_finite():
				f.append("non-finite wave point at since=%f" % since)
		if out[0].distance_to(pts[0]) > 0.0001 or out[16].distance_to(pts[16]) > 0.0001:
			f.append("wave must keep both ends pinned")
	if LashMotion.wave_amp(2.0, 12.0) > 0.001:
		f.append("wave must settle")
	if LashMotion.wave_amp(0.0, 12.0) <= LashMotion.wave_amp(0.3, 12.0):
		f.append("wave must peak at the crack")
	if LashMotion.wave_amp(-0.1, 12.0) != 0.0:
		f.append("no wave before arrival")
	if LashMotion.wave_amp(0.0, 1000.0) > 0.35:
		f.append("wave amplitude must be capped")
	if LashMotion.taper(0.0) <= LashMotion.taper(1.0):
		f.append("strand must taper toward the hook")
	if LashMotion.cast_progress(0.0) != 0.0 or LashMotion.cast_progress(0.02) >= 0.0:
		f.append("wind-up must pull back slightly")
	if absf(LashMotion.cast_progress(1.0) - 1.0) > 0.0001:
		f.append("cast must end at the target")
	if LashMotion.puff_amount(14, 0.0) != 0 or LashMotion.puff_amount(14, 0.35) >= LashMotion.puff_amount(14, 1.0):
		f.append("puff budget must scale with fx preset")
	# degenerate geometry stays finite
	var flat := PackedVector3Array()
	flat.resize(17)
	LashMotion.apply_wave(flat, out, 0.01, 0.2)
	for p in out:
		if not p.is_finite():
			f.append("zero-length rope produced non-finite wave")
	# no allocation growth: output array size and buffer stay fixed
	var before := out.size()
	for i in 500:
		LashMotion.apply_wave(pts, out, 0.01 * i, 0.1)
	if out.size() != before:
		f.append("wave buffer changed size")
	# puff frees itself / respects zero budget
	var holder := Node.new()
	if LashImpactPuff.spawn(holder, Vector3.ZERO, Vector3.UP, 0.0) != null or holder.get_child_count() != 0:
		f.append("zero fx scale must spawn nothing")
	var puff := LashImpactPuff.spawn(holder, Vector3.ZERO, Vector3.UP, 0.35)
	if puff == null or not puff.one_shot or puff.amount < 3:
		f.append("low preset keeps a small one-shot puff")
	holder.free()
	return f

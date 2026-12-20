class_name InterpBuffer
extends RefCounted
## Time-ordered samples of a remote entity, sampled a fixed delay behind the newest data. Between two samples it
## interpolates; past the newest it extrapolates with the velocity for at most `extrapolate_max`, then freezes.

const CAP := 48

var extrapolate_max := 0.15
var _t: Array[float] = []
var _s: Array[Dictionary] = []   ## {pos, vel, yaw, pitch, flags, anchor}

func size() -> int:
	return _t.size()

func newest_time() -> float:
	return _t[_t.size() - 1] if not _t.is_empty() else -1.0

func push(t: float, s: Dictionary) -> void:
	if not _t.is_empty() and t <= _t[_t.size() - 1]:
		# out of order or duplicate: insert in place unless identical time
		var i := _t.size() - 1
		while i >= 0 and _t[i] > t:
			i -= 1
		if i >= 0 and is_equal_approx(_t[i], t):
			return
		_t.insert(i + 1, t)
		_s.insert(i + 1, s)
	else:
		_t.append(t)
		_s.append(s)
	while _t.size() > CAP:
		_t.pop_front()
		_s.pop_front()

func clear() -> void:
	_t.clear()
	_s.clear()

## State at time `t`. {} when empty. Adds `extrapolated` (seconds past the newest sample, 0 inside the buffer).
func sample(t: float) -> Dictionary:
	if _t.is_empty():
		return {}
	var last := _t.size() - 1
	if t >= _t[last]:
		var s: Dictionary = (_s[last] as Dictionary).duplicate()
		var dt := minf(t - _t[last], extrapolate_max)
		s["pos"] = (s["pos"] as Vector3) + (s["vel"] as Vector3) * dt
		s["extrapolated"] = t - _t[last]
		return s
	if t <= _t[0]:
		var s0: Dictionary = (_s[0] as Dictionary).duplicate()
		s0["extrapolated"] = 0.0
		return s0
	var i := 0
	while i < last - 1 and _t[i + 1] < t:
		i += 1
	var a: Dictionary = _s[i]
	var b: Dictionary = _s[i + 1]
	var k := (t - _t[i]) / maxf(_t[i + 1] - _t[i], 0.000001)
	var out: Dictionary = (a if k < 0.5 else b).duplicate()
	out["pos"] = (a["pos"] as Vector3).lerp(b["pos"], k)
	out["vel"] = (a["vel"] as Vector3).lerp(b["vel"], k)
	out["yaw"] = lerp_angle(float(a["yaw"]), float(b["yaw"]), k)
	out["pitch"] = lerpf(float(a["pitch"]), float(b["pitch"]), k)
	out["extrapolated"] = 0.0
	return out

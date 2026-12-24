class_name InterpBuffer
extends RefCounted
## Time-ordered samples of something remote, read a little behind the newest data. Between two samples it interpolates; past
## the newest it goes on with the velocity for at most NetRules.EXTRAPOLATE, then it stands still.
## A sample is a dictionary with `pos` and `vel`, optional `yaw`, `pitch`, `quat`; everything else is taken from the nearer one.

const CAP := 32

var _t: Array[float] = []
var _s: Array[Dictionary] = []

func size() -> int:
	return _t.size()

func newest_time() -> float:
	return _t[-1] if not _t.is_empty() else -1.0

func newest() -> Dictionary:
	return _s[-1] if not _s.is_empty() else {}

func push(t: float, s: Dictionary) -> void:
	var i := _t.size()
	while i > 0 and _t[i - 1] >= t:
		i -= 1
	if i < _t.size() and is_equal_approx(_t[i], t):
		return
	_t.insert(i, t)
	_s.insert(i, s)
	if _t.size() > CAP:
		_t.pop_front()
		_s.pop_front()

func clear() -> void:
	_t.clear()
	_s.clear()

func sample(t: float) -> Dictionary:
	if _t.is_empty():
		return {}
	var last := _t.size() - 1
	if t >= _t[last] or last == 0:
		var s := _s[last].duplicate()
		s["pos"] = (s["pos"] as Vector3) + (s["vel"] as Vector3) * clampf(t - _t[last], 0.0, NetRules.EXTRAPOLATE)
		return s
	if t <= _t[0]:
		return _s[0]
	var i := last - 1
	while i > 0 and _t[i] > t:
		i -= 1
	var a := _s[i]
	var b := _s[i + 1]
	var k := clampf((t - _t[i]) / maxf(_t[i + 1] - _t[i], 0.000001), 0.0, 1.0)
	var out := (a if k < 0.5 else b).duplicate()
	if b.has("jump"):
		return out                    # a teleport is never drawn as a flight
	out["pos"] = (a["pos"] as Vector3).lerp(b["pos"], k)
	out["vel"] = (a["vel"] as Vector3).lerp(b["vel"], k)
	if a.has("yaw"):
		out["yaw"] = lerp_angle(a["yaw"], b["yaw"], k)
	if a.has("pitch"):
		out["pitch"] = lerpf(a["pitch"], b["pitch"], k)
	if a.has("quat"):
		out["quat"] = (a["quat"] as Quaternion).slerp(b["quat"], k)
	return out

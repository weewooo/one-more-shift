class_name BreakAnim
extends ViewAnim
## Guns that tip open at a hinge (Splitter 12, Kettle 40). Reload: the barrels drop, the empty cases jump out, one fresh case
## per insert slides into its chamber, the barrels snap shut at the close slot.

const OPEN := deg_to_rad(38.0)
const EJECT := Vector3(0.0, 0.05, 0.14)   ## how far an empty case jumps before it is gone (m, model space)

var barrels: Node3D
var trigger: Node3D
var shells: Array[Node3D] = []
var _homes: Array[Vector3] = []
var _trigger_z := 0.0
var _trig := 0.0
var _plan: Array[float] = []
var _loaded := 0              ## cases still good when the reload began
var _count := 0
var _swing := 0.0

func _init(r: Node3D, interval: float) -> void:
	root = r
	fire_interval = interval
	barrels = part("Barrels")
	trigger = part("Trigger")
	_trigger_z = trigger.position.z
	for i in 2:
		var shell := part("Shell%d" % i)
		if shell != null:
			shells.append(shell)
			_homes.append(shell.position)

func on_fire() -> void:
	_trig = 1.0

func begin_reload(n: int, mag_before: int, _total: float, times: Array[float]) -> void:
	_plan = times.duplicate()
	_loaded = mag_before
	_count = n

## 0..1 how far the barrels hang open (the view tilts the gun with it).
func open_amount() -> float:
	return _swing

func update(dt: float, _cock: float, reloading: bool, elapsed: float) -> void:
	_trig = maxf(0.0, _trig - dt * 9.0)
	trigger.position.z = _trigger_z + 0.004 * _trig
	var want := 0.0
	if reloading and _plan.size() >= 2:
		var close: float = _plan[-1]
		want = smooth(_plan[0], _plan[0] + 0.16, elapsed) * (1.0 - smooth(close - 0.11, close, elapsed))
		_swing = want
	else:
		_swing = maxf(0.0, _swing - dt * 7.0)   # a cancelled reload shuts the gun instead of jumping
	barrels.rotation.x = -OPEN * _swing
	for i in shells.size():
		var shell := shells[i]
		shell.visible = true
		shell.position = _homes[i]
		if not reloading or i < _loaded or _plan.size() < 2:
			continue
		var slot := i - _loaded + 1
		if slot > _count or slot >= _plan.size() - 1:
			shell.visible = false
			continue
		var t_in: float = _plan[slot]
		var out := smooth(_plan[0] + 0.13, _plan[0] + 0.30, elapsed)
		if elapsed < _plan[0] + 0.30:
			shell.position = _homes[i] + EJECT * out
		else:
			var mine := elapsed > _plan[slot - 1] and moves != null and moves.mag_shown(elapsed) and hand_free
			shell.visible = elapsed >= t_in or mine
			if elapsed < t_in and moves != null:
				shell.position = _homes[i] + moves.mag_at(elapsed).origin / unit

class_name RevolverAnim
extends ViewAnim
## Magnum parts: hammer cock/fall, trigger pull, cylinder +60 deg per shot, reload = latch, swing the cylinder out to the left,
## eject (spent rounds drop, live ones stay), insert one round per sound-plan slot, swing closed.

const HAMMER_COCKED := 38.0   ## degrees about X (rear spur tips toward the shooter)
const TRIGGER_PULL := -16.0
const SWING_X := -0.052       ## cylinder offset when swung out (m, model space)
const SWING_Y := -0.014
const SWING_YAW := 14.0

var cylinder: Node3D
var yoke := Node3D.new()      ## swings like the cylinder but does not spin with it: the hand holds on to this
var hammer: Node3D
var trigger: Node3D
var latch: Node3D
var ejector: Node3D
var rounds: Array[Node3D] = []
var _cyl_home := Vector3.ZERO
var _latch_home := Vector3.ZERO
var _ej_home := Vector3.ZERO
var _round_home: Array[Vector3] = []
var _idx := 0.0               ## cylinder index (chambers advanced), eased to _idx_target
var _idx_target := 0
var _cycle_t := 99.0
var _catch := 0.0
var _trig := 0.0              ## 0..1 trigger pull amount
var _plan: Array[float] = []
var _mag_before := 0
var _n := 0
var _swing := 0.0
var _dropped := 0.0           ## 0..1 progress of the spent-round drop
var _visible_rounds := 6
var _was_reloading := false

func _init(r: Node3D, interval: float) -> void:
	root = r
	fire_interval = interval
	cylinder = part("Cylinder")
	hammer = part("Hammer")
	trigger = part("Trigger")
	latch = part("Latch")
	ejector = part("Ejector")
	for i in 6:
		var rd := part("Round_%d" % i)
		rounds.append(rd)
		_round_home.append(rd.position if rd != null else Vector3.ZERO)
	_cyl_home = cylinder.position
	yoke.name = "Yoke"
	yoke.position = _cyl_home
	root.add_child(yoke)
	_latch_home = latch.position
	_ej_home = ejector.position

func on_fire() -> void:
	_idx_target += 1
	_cycle_t = 0.0
	_trig = 1.0
	if hammer != null:
		hammer.rotation_degrees.x = 0.0   # falls instantly; update() re-cocks it as the cooldown runs out

func begin_reload(n: int, mag_before: int, total: float, times: Array[float]) -> void:
	_n = n
	_mag_before = mag_before
	_plan = times
	_dropped = 0.0
	_swing = 0.0

func update(dt: float, cock: float, reloading: bool, elapsed: float) -> void:
	var last_phase := _cycle_t / fire_interval
	_cycle_t += dt * action_rate
	var phase := _cycle_t / fire_interval
	if not reloading and last_phase < 0.39 and phase >= 0.39 and phase < 0.8:
		Sfx.play(&"revolver_cock", 0.025, -5.0)
	_trig = 1.0 - smooth(0.055, 0.22, phase)
	trigger.rotation_degrees.x = TRIGGER_PULL * _trig
	if reloading:
		_reload_pose(elapsed)
	else:
		if _was_reloading:
			_swing = 0.0
			_set_swing(0.0)
			_visible_rounds = 6
		_dropped = 0.0
		for i in 6:
			rounds[i].visible = true
			rounds[i].position = _round_home[i]
		# The cylinder advances with the hammer, then seats before the hammer catches.
		var lift := smooth(0.12, 0.64, minf(cock, phase))
		hammer.rotation_degrees.x = HAMMER_COCKED * lift
	_was_reloading = reloading
	_catch = 0.0 if reloading else smooth(0.54, 0.64, phase) * (1.0 - smooth(0.64, 0.75, phase))
	_idx = float(_idx_target) - 1.0 + smooth(0.11, 0.45, phase)
	if not reloading:
		cylinder.rotation.z = _idx * TAU / 6.0

func catch_amount() -> float:
	return _catch

## Reload timeline: open at plan[0], inserts at plan[1..n], close at plan[n+1].
func _reload_pose(t: float) -> void:
	var t_open: float = _plan[0] if _plan.size() > 0 else 0.0
	var t_close: float = _plan[_plan.size() - 1] if _plan.size() > 1 else 1.8
	var first_in: float = _plan[1] if _plan.size() > 2 else t_close
	var swing_out := smooth(t_open + 0.05, t_open + 0.20, t)
	var swing_in := smooth(t_close - 0.12, t_close + 0.12, t)
	_swing = swing_out * (1.0 - swing_in)
	_set_swing(_swing)
	hammer.rotation_degrees.x = HAMMER_COCKED
	# eject: ejector plate pushes rearward, spent rounds fall away before the first insert
	var eject := smooth(t_open + 0.18, minf(t_open + 0.36, first_in - 0.06), t)
	ejector.position = _ej_home + Vector3(0, 0, 0.018 * sin(eject * PI))
	for i in 6:
		var rd := rounds[i]
		var spent := i >= _mag_before
		if spent:
			rd.visible = eject < 1.0 and t < first_in
			rd.position = _round_home[i] + Vector3(0, -0.07 * eject, 0.03 * eject)
		else:
			rd.visible = true
	# the thumb turns the next empty chamber to the top, where the round goes in
	var chamber := float(_mag_before)
	for k in range(1, _n):
		if k + 1 < _plan.size() - 1:
			chamber += smooth(_plan[k] + 0.02, _plan[k + 1] - 0.05, t)
	cylinder.rotation.z = chamber * TAU / 6.0
	# inserts: each plan slot shows the next empty chamber, sliding in from behind
	for k in _n:
		var idx := _mag_before + k
		if idx >= 6 or 1 + k >= _plan.size() - 1:
			break
		var tk: float = _plan[1 + k]
		var rd := rounds[idx]
		if t < tk and (t < _plan[k] or moves == null or not moves.mag_shown(t)):
			rd.visible = rd.visible and t < first_in - 0.1
			continue
		rd.visible = hand_free or t >= tk
		# It sits in the finger tips until it is home.
		rd.position = _round_home[idx] + (Basis(Vector3.BACK, -cylinder.rotation.z) * moves.mag_at(t).origin / unit if t < tk and moves != null else Vector3.ZERO)

func _set_swing(s: float) -> void:
	cylinder.position = _cyl_home + Vector3(SWING_X * s, SWING_Y * s, 0.0)
	cylinder.rotation.y = deg_to_rad(SWING_YAW) * s
	yoke.position = cylinder.position
	yoke.rotation.y = cylinder.rotation.y
	latch.position = _latch_home + Vector3(0, 0, 0.008 * (1.0 if s > 0.05 and s < 0.95 else 0.0))

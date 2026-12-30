class_name SniperAnim
extends ViewAnim
## Bolt-action rifle: after every shot the Bolt part rotates up, slides back, slides forward and rotates down, timed inside
## fire_interval (open sound at the top of the lift, close sound as it locks). Reload: bolt opens at the first plan slot,
## stays open while rounds go in, closes at the last slot. Pure presentation: the holder decides when the next shot is allowed.

const TRAVEL := 0.075         ## model-space metres the bolt slides rearward
const LIFT_DEG := 62.0        ## handle roll about the bore axis (handle sits on +X, +roll lifts it)
const SHOT_BACK := 0.003

var bolt: Node3D
var trigger: Node3D
var _bolt_home := Vector3.ZERO
var _trigger_home := Vector3.ZERO
var _since_shot := 99.0
var _plan: Array[float] = []
var _open_snd := false
var _close_snd := false
var _start_hand := 0.0
var _start_open := 0.0
var _amount := 0.0            ## 0..1 bolt worked (view rocks the rifle with it)
var _trig := 0.0
var _lift := 0.0
var _back := 0.0
var _hand := 0.0

func _init(r: Node3D, interval: float) -> void:
	root = r
	fire_interval = interval
	bolt = part("Bolt")
	trigger = part("Trigger")
	_bolt_home = bolt.position
	_trigger_home = trigger.position

func on_fire() -> void:
	_since_shot = 0.0
	_trig = 1.0
	_open_snd = false
	_close_snd = false

func begin_reload(_n: int, _mag_before: int, _total: float, times: Array[float]) -> void:
	_plan = times.duplicate()
	_start_hand = _hand
	_start_open = _amount
	_since_shot = fire_interval  # The reload takes over the previous bolt cycle.

## Lift before the rear stroke, pause at the back, feed forward and rotate closed.
static func cycle(t: float, i: float) -> float:
	return smooth(0.18 * i, 0.425 * i, t) * (1.0 - smooth(0.545 * i, 0.80 * i, t))

## Bolt pose from open amount s: the handle lifts in the first half, then the bolt slides back (reversed on the way closed).
static func lift_of(s: float) -> float:
	return smooth(0.0, 0.5, s)

static func back_of(s: float) -> float:
	return smooth(0.45, 1.0, s)

## Model-space hand anchor follows both the lift arc and the rear stroke.
func handle_position(rest: Vector3) -> Vector3:
	return bolt.transform * (rest - _bolt_home)

func bolt_amount() -> float:
	return _amount

## 0..1 how far the firing hand has left the grip for the bolt handle (Arms), and how far back the bolt is.
func hand_amount() -> float:
	return _hand

func back_amount() -> float:
	return _back

func update(dt: float, _cock: float, reloading: bool, elapsed: float) -> void:
	_since_shot += dt * action_rate
	_trig = maxf(0.0, _trig - dt * 8.0)
	trigger.position = _trigger_home
	trigger.rotation_degrees.x = -12.0 * _trig
	var s := 0.0
	if reloading and _plan.size() >= 2:
		var t_open: float = _plan[0]
		var t_close: float = _plan[_plan.size() - 1]
		# Reach the handle before lifting. Seat the bolt at the close cue and release it afterwards.
		var opening := smooth(t_open + 0.07, minf(t_open + 0.22, _plan[1] - 0.04), elapsed)
		var closing := smooth(t_close - 0.32, t_close, elapsed)
		s = lerpf(_start_open, 1.0, opening) * (1.0 - closing)
		_hand = lerpf(_start_hand, 1.0, smooth(t_open, t_open + 0.1, elapsed)) * (1.0 - smooth(t_close, t_close + 0.22, elapsed))
	else:
		# Ease out of an interrupted insert without replaying the previous shot.
		s = maxf(cycle(_since_shot, fire_interval), _amount - dt * action_rate / 0.12)
		var phase := _since_shot / fire_interval
		var grip := smooth(0.08, 0.18, phase) * (1.0 - smooth(0.80, 0.92, phase))
		_hand = maxf(grip, _hand - dt * action_rate / 0.16)
		if _since_shot > 0.22 * fire_interval and not _open_snd and _since_shot < 0.6 * fire_interval:
			_open_snd = true
			Sfx.play_or(&"sniper_bolt_open", &"pump_rack", 0.03)
		if _since_shot > 0.6 * fire_interval and not _close_snd and _since_shot < fire_interval:
			_close_snd = true
			Sfx.play_or(&"sniper_bolt_close", &"revolver_cock", 0.03)
	_amount = s
	_lift = lift_of(s)
	_back = back_of(s)
	bolt.rotation_degrees.z = LIFT_DEG * _lift
	bolt.position = _bolt_home + Vector3(0.0, 0.0, TRAVEL * _back)

class_name LeverAnim
extends ViewAnim
## Lever rifle: after every shot the loop swings down and back up with the firing hand, the bolt runs back and cocks the hammer.
## Rounds go in one by one at the side gate, the reload of an empty gun ends with one more stroke.

const SWING := deg_to_rad(52.0)
const BOLT_BACK := 0.062
const HAMMER_BACK := deg_to_rad(40.0)
const START := 0.16           ## share of the fire interval before the hand starts to move
const FULL := 0.42
const SHUT := 0.80

var lever: Node3D
var bolt: Node3D
var hammer: Node3D
var trigger: Node3D
var _bolt_home := Vector3.ZERO
var _trigger_z := 0.0
var _since := 99.0
var _stroke_t := 99.0         ## s since the closing stroke of a reload
var _stroked := true
var _amount := 0.0
var _trig := 0.0
var _plan: Array[float] = []
var _open_snd := true

func _init(r: Node3D, interval: float) -> void:
	root = r
	fire_interval = interval
	lever = part("Lever")
	bolt = part("Bolt")
	hammer = part("Hammer")
	trigger = part("Trigger")
	_bolt_home = bolt.position
	_trigger_z = trigger.position.z

func on_fire() -> void:
	_since = 0.0
	_trig = 1.0
	_open_snd = false

func begin_reload(_n: int, mag_before: int, _total: float, times: Array[float]) -> void:
	_plan = times.duplicate()
	_stroked = mag_before > 0      # a round is still in the chamber
	_since = fire_interval

static func stroke(phase: float) -> float:
	return smooth(START, FULL, phase) * (1.0 - smooth(FULL + 0.05, SHUT, phase))

## 0..1 how far the loop is down. Arms carry the firing hand with it, the view rocks the rifle.
func lever_amount() -> float:
	return _amount

func update(dt: float, _cock: float, reloading: bool, elapsed: float) -> void:
	_since += dt * action_rate
	_stroke_t += dt
	_trig = maxf(0.0, _trig - dt * 9.0)
	trigger.position.z = _trigger_z + 0.004 * _trig
	var phase := _since / fire_interval
	if not _open_snd and phase > START:
		_open_snd = true
		Sfx.play_or(&"ridgeback_lever", &"pump_rack", 0.03)
	if reloading and not _stroked and _plan.size() >= 2 and elapsed >= _plan[-1]:
		_stroked = true
		_stroke_t = 0.0
	_amount = maxf(stroke(phase), stroke(_stroke_t / 0.5))
	lever.rotation.x = SWING * _amount
	bolt.position = _bolt_home + Vector3.BACK * (BOLT_BACK * smooth(0.25, 1.0, _amount))
	# Falls with the shot, the returning bolt leaves it cocked.
	hammer.rotation.x = HAMMER_BACK * maxf(smooth(0.3, 0.9, _amount), smooth(FULL, FULL + 0.01, phase))

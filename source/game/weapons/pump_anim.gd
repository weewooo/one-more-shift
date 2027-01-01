class_name PumpAnim
extends ViewAnim
## Pump shotgun parts: the forend slides back and forward after every shot (racks the next shell); trigger twitches.
## The reload of an empty gun ends with one extra rack at the close slot.

const TRAVEL := 0.13          ## model-space metres the forend slides rearward
const BACK_START := 0.185      ## seconds after the shot
const BACK_END := 0.37
const FWD_END := 0.605

var pump: Node3D
var trigger: Node3D
var _pump_home := Vector3.ZERO
var _trigger_home_z := 0.0
var _since_shot := 99.0
var _trig := 0.0
var _plan: Array[float] = []
var _rack_done := true
var _rack_t := 99.0
var _racked_sound := false

func _init(r: Node3D, interval: float) -> void:
	root = r
	fire_interval = interval
	pump = part("Pump")
	trigger = part("Trigger")
	_pump_home = pump.position
	_trigger_home_z = trigger.position.z

func on_fire() -> void:
	_since_shot = 0.0
	_trig = 1.0
	_racked_sound = false

## Only an empty gun has to be racked, otherwise a shell is still in the chamber.
func begin_reload(_n: int, mag_before: int, _total: float, times: Array[float]) -> void:
	_plan = times
	_rack_done = mag_before > 0

## 0..1..0 slide profile over a rack of `BACK_START .. FWD_END`.
static func slide(t: float) -> float:
	return smooth(BACK_START, BACK_END, t) * (1.0 - smooth(BACK_END + 0.04, FWD_END, t))

func update(dt: float, _cock: float, reloading: bool, elapsed: float) -> void:
	_since_shot += dt * action_rate
	_trig = maxf(0.0, _trig - dt * 8.0)
	trigger.rotation_degrees.x = -12.0 * _trig
	trigger.position.z = _trigger_home_z + 0.003 * _trig
	var s := slide(_since_shot)
	if _since_shot > BACK_START and not _racked_sound and _since_shot < FWD_END:
		_racked_sound = true
		Sfx.play_or(&"pump_rack", &"revolver_cock", 0.04)
	if reloading and not _plan.is_empty():
		var t_close: float = _plan[_plan.size() - 1]
		if not _rack_done and elapsed >= t_close:
			_rack_done = true
			_rack_t = BACK_START      # with the sound of the close slot, the hand is on the forend already
	_rack_t += dt
	s = maxf(s, slide(_rack_t))
	pump.position = _pump_home + Vector3(0, 0, TRAVEL * s)

## 0..1..0 while the forend is being worked (after a shot or at the end of a reload): the gun body reacts to it.
func rack_amount() -> float:
	return maxf(slide(_since_shot), slide(_rack_t))

## The forend was last worked to end a reload.
func after_reload() -> bool:
	return _rack_t < _since_shot

## Brief forward stop, after the hand has finished pulling the forend.
func lock_amount() -> float:
	var t := minf(_since_shot, _rack_t)
	return smooth(FWD_END - 0.05, FWD_END, t) * (1.0 - smooth(FWD_END, FWD_END + 0.075, t))

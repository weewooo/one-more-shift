class_name DummyMover
extends Node
## Moves a TargetDummy while it stands (aim-trainer targets). Reads the dummy's own LocalTime scale, so slow-mo slows the
## target too. Ragdolled / recovering dummies are not moved; when standing again the pattern resumes from where it is.
## Pure motion lives in `offset_at()` (static, testable): pattern + phase -> local offset from the origin.

enum Pattern { STATIC, STRAFE, ADAD, VERTICAL, DISTANCE }

var dummy: TargetDummy
var pattern: Pattern = Pattern.STATIC
var origin := Vector3.ZERO     ## world position the motion is centred on
var axis := Vector3.RIGHT      ## horizontal motion axis (unit)
var amplitude := 3.0           ## half range, m
var speed := 3.0               ## m/s along the path
var seed_ := 1
var t := 0.0                   ## path phase (scaled seconds)
var _adad_dir := 1.0
var _adad_pos := 0.0
var _adad_left := 0.5
var _rng := RandomNumberGenerator.new()
var _was_standing := true

## Offset from `origin` for the deterministic patterns (ADAD is stateful, handled in _tick).
static func offset_at(p: int, time: float, ax: Vector3, amp: float, spd: float) -> Vector3:
	match p:
		Pattern.STRAFE, Pattern.DISTANCE:
			var period := maxf(0.1, 4.0 * amp / maxf(spd, 0.1))
			var u := fposmod(time / period, 1.0)
			var tri := (absf(u * 4.0 - 2.0) - 1.0)   # triangle -1..1
			return ax * (tri * amp)
		Pattern.VERTICAL:
			var hop := 1.3
			var u2 := fposmod(time / 1.3, 1.0)
			return Vector3(0, 4.0 * u2 * (1.0 - u2) * hop, 0)
	return Vector3.ZERO

func configure(d: TargetDummy, pat: int, org: Vector3, ax: Vector3, amp: float, spd: float, sd: int) -> void:
	dummy = d
	pattern = pat as Pattern
	origin = org
	axis = ax.normalized()
	amplitude = amp
	speed = spd
	seed_ = sd
	_rng.seed = sd
	t = _rng.randf() * 4.0
	_adad_pos = 0.0
	_adad_dir = 1.0 if _rng.randf() < 0.5 else -1.0

func is_moving_pattern() -> bool:
	return pattern != Pattern.STATIC

func _physics_process(dt: float) -> void:
	if dummy == null or not is_instance_valid(dummy) or pattern == Pattern.STATIC:
		return
	var standing := dummy.mode == TargetDummy.Mode.STAND and dummy.damageable.alive
	if not standing:
		_was_standing = false
		return
	if not _was_standing:   # back on its feet: continue from here, not from the old centre
		_was_standing = true
		origin = dummy.global_position - _current_offset()
	var s := dummy.local_time.scale if dummy.local_time != null else 1.0
	_tick(dt * s)
	dummy.global_position = origin + _current_offset()

func _tick(dt: float) -> void:
	t += dt
	if pattern == Pattern.ADAD:
		_adad_left -= dt
		_adad_pos += _adad_dir * speed * dt
		if _adad_left <= 0.0 or absf(_adad_pos) >= amplitude:
			if absf(_adad_pos) >= amplitude:
				_adad_pos = clampf(_adad_pos, -amplitude, amplitude)
				_adad_dir = -signf(_adad_pos)
			else:
				_adad_dir = -_adad_dir
			_adad_left = _rng.randf_range(0.25, 0.85)

func _current_offset() -> Vector3:
	if pattern == Pattern.ADAD:
		return axis * _adad_pos
	return offset_at(pattern, t, axis, amplitude, speed)

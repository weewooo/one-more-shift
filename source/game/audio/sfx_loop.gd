class_name SfxLoop
extends AudioStreamPlayer
## Looping SFX on the "SFX" bus (slide scrape, wall scrape, rope reel). Does nothing when the file is absent.
## Fade by amplitude so quiet starts respond promptly and speed changes glide.

var _base_db := 0.0
var _on := false
var _enabled := false
var _target := 0.0
var _pitch := 1.0

func setup(base: StringName) -> void:
	bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	var s := Sfx.load_stream(base)
	if s == null:
		return
	s = s.duplicate()
	if "loop" in s:
		s.set("loop", true)
	stream = s
	_base_db = float(Sfx.BASE_DB.get(base, 0.0))
	volume_db = -60.0
	_enabled = true

func set_state(on: bool, pitch := 1.0, db_offset := 0.0) -> void:
	if not _enabled:
		return
	_on = on
	_target = db_to_linear(_base_db + db_offset) if on else 0.0
	_pitch = clampf(pitch, 0.5, 2.0)
	if on and not playing:
		pitch_scale = _pitch
		play()

func _process(dt: float) -> void:
	if not playing:
		return
	var fade := 0.05 if _on else 0.10
	var gain := move_toward(db_to_linear(volume_db), _target, db_to_linear(_base_db) * dt / fade)
	volume_db = linear_to_db(maxf(gain, 0.001))
	pitch_scale = lerpf(pitch_scale, _pitch, 1.0 - exp(-24.0 * dt))
	if not _on and gain <= 0.001:
		stop()

class_name AudioMix
extends Node
## Runtime mix state: explosion ducking, low-HP / suppression muffling, and per-room reverb. Owns no sounds, only bus
## effects created by AudioBuses. Everything is driven by calls (duck, set_health, suppress, set_reverb) so it is testable.

var tuning: FxTuning
var _duck_state := 0.0              ## current duck depth 0..1
var _duck_target := 0.0
var _duck_hold := 0.0
var _hp_fraction := 1.0
var _suppress := 0.0                ## seconds of suppression muffle left
var _cutoff := 20500.0
var reverb_name := &"hall"
var _reverb_target := {}
var ducks := 0                      ## tests
var _gap := 0.0                     ## 0..1 weapons give way for an own hit
var _gap_hold := 0.0
var _gap_depth := 1.0
var suppressions := 0
var _own := 0.0                     ## s in which the own shot opens the muffled mix

const REVERBS := {
	&"hall": {"room_size": 0.72, "damping": 0.45, "wet": 0.14, "pre_delay_ms": 28.0, "spread": 0.9},
	&"small": {"room_size": 0.3, "damping": 0.6, "wet": 0.08, "pre_delay_ms": 10.0, "spread": 0.7},
	&"tunnel": {"room_size": 0.55, "damping": 0.25, "wet": 0.2, "pre_delay_ms": 18.0, "spread": 0.5},
	# Open air: nearly dry and without repeats. More of it sounds like a courtyard (heard next to three others, GUN-1).
	&"outdoor": {"room_size": 0.55, "damping": 0.9, "wet": 0.03, "pre_delay_ms": 40.0, "spread": 1.0, "repeats": 0.0},
}

func setup(t: FxTuning) -> void:
	tuning = t
	AudioBuses.ensure()
	set_reverb(reverb_name, true)
	set_process(true)

func set_reverb(name: StringName, instant := false) -> void:
	if not REVERBS.has(name):
		return
	reverb_name = name
	_reverb_target = REVERBS[name]
	if instant:
		_apply_reverb(1.0)

func _apply_reverb(k: float) -> void:
	var rv := AudioBuses.effect(&"SFX", "AudioEffectReverb") as AudioEffectReverb
	if rv == null or _reverb_target.is_empty():
		return
	rv.room_size = lerpf(rv.room_size, _reverb_target["room_size"], k)
	rv.damping = lerpf(rv.damping, _reverb_target["damping"], k)
	rv.wet = lerpf(rv.wet, _reverb_target["wet"], k)
	rv.predelay_msec = lerpf(rv.predelay_msec, _reverb_target["pre_delay_ms"], k)
	rv.spread = lerpf(rv.spread, _reverb_target["spread"], k)
	rv.predelay_feedback = lerpf(rv.predelay_feedback, _reverb_target.get("repeats", 0.4), k)

## Avoid ducking Enemies twice through its SFX parent. Leave threat cues clear
## while reducing room tone and the sustained weapon/explosion layer.
func duck(power := 1.0) -> void:
	ducks += 1
	_duck_target = maxf(_duck_target, clampf(power, 0.0, 1.0))
	_duck_hold = tuning.duck_hold

## The own gun gives way for a moment, so that the own hit is heard through it.
func make_room(share := 1.0) -> void:
	_gap_depth = share if _gap_hold <= 0.0 else maxf(_gap_depth, share)
	_gap_hold = tuning.hit_gap_hold * share

func set_health(current: float, maximum: float) -> void:
	_hp_fraction = clampf(current / maxf(maximum, 1.0), 0.0, 1.0)

func suppress(seconds := -1.0) -> void:
	suppressions += 1
	_suppress = maxf(_suppress, tuning.suppress_hold if seconds < 0.0 else seconds)

## The own gun stands in front of everything that muffles the world: near misses do not touch it, near death only half.
func own_shot() -> void:
	_own = tuning.own_shot_open
	_cutoff = maxf(_cutoff, target_cutoff())

func target_cutoff() -> float:
	var open := tuning.lowpass_open_hz
	var hp := 1.0 - clampf(_hp_fraction / tuning.lowpass_hp, 0.0, 1.0)
	var c := lerpf(log(open), log(tuning.lowpass_closed_hz), hp * hp)
	if _own > 0.0:
		return exp(lerpf(log(open), c, 0.5))
	if _suppress > 0.0:
		c = minf(c, log(tuning.suppress_cutoff_hz))
	return exp(c)

func duck_depth() -> float:
	return _duck_state

var _level := Vector2.INF             ## what the buses were last set to: ducking, gap
func _process(dt: float) -> void:
	if tuning == null:
		return
	if _duck_hold > 0.0:
		_duck_hold -= dt
		_duck_state = move_toward(_duck_state, _duck_target, dt / maxf(tuning.duck_attack, 0.001))
	else:
		_duck_target = 0.0
		_duck_state = move_toward(_duck_state, 0.0, dt / maxf(tuning.duck_release, 0.01))
	# In within a frame or two.
	_gap = move_toward(_gap, 1.0 if _gap_hold > 0.0 else 0.0, dt / (0.008 if _gap_hold > 0.0 else 0.03))
	_gap_hold = maxf(_gap_hold - dt, 0.0)
	var level := Vector2(_duck_state, _gap * _gap_depth)
	for b in (AudioBuses.DUCKED if level != _level else []):
		var amp := AudioBuses.effect(b, "AudioEffectAmplify") as AudioEffectAmplify
		if amp:
			var amount := 1.5 if b == &"Music" else (0.45 if b == &"Weapons" else 1.0)
			amp.volume_db = tuning.duck_db * _duck_state * amount + (tuning.hit_gap_db * _gap * _gap_depth if b == &"Weapons" else 0.0)
	_level = level
	_suppress = maxf(_suppress - dt, 0.0)
	_own = maxf(_own - dt, 0.0)
	var goal := target_cutoff()
	_cutoff = exp(lerpf(log(_cutoff), log(goal), minf(dt * 8.0, 1.0)))
	var mi := AudioBuses.effect_index(&"Master", "AudioEffectLowPassFilter")
	if mi >= 0:
		var bi := AudioServer.get_bus_index(&"Master")
		var open := _cutoff > tuning.lowpass_open_hz * 0.95
		AudioServer.set_bus_effect_enabled(bi, mi, not open)
		if not open:
			(AudioServer.get_bus_effect(bi, mi) as AudioEffectLowPassFilter).cutoff_hz = _cutoff
	_apply_reverb(1.0 - exp(-3.0 * dt))

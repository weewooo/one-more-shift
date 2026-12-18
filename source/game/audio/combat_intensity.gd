class_name CombatIntensity
extends RefCounted
## Pure combat-intensity model for adaptive music (testable, no nodes). Fed by AudioDirector:
##   observe(aware, engaged, hp_fraction)  every scan (enemy brain states)
##   add_heat(amount)                      on shots, hits, kills, damage taken
##   step(dt)                              every frame
## level(): 0 explore, 1 alert (enemies searching/alerted), 2 combat, 3 peak (heavy fight, many engaged, low HP).
## Rises at once, falls one level at a time after `fall_hold` seconds below it (no flapping between loops).

const EXPLORE := 0
const ALERT := 1
const COMBAT := 2
const PEAK := 3

var heat := 0.0              ## decaying activity score
var heat_decay := 0.55       ## per second
var heat_max := 12.0
var fall_hold := 6.0         ## seconds a lower target must hold before the level drops
var peak_heat := 6.5
var combat_heat := 1.6
var aware := 0
var engaged := 0
var hp := 1.0
var _level := EXPLORE
var _below_t := 0.0
var peak_reached := false    ## since the last return to explore (for the clear stinger)
var kills_in_fight := 0

func observe(aware_count: int, engaged_count: int, hp_fraction := 1.0) -> void:
	aware = aware_count
	engaged = engaged_count
	hp = clampf(hp_fraction, 0.0, 1.0)

func add_heat(amount: float) -> void:
	heat = minf(heat + amount, heat_max)

func on_kill() -> void:
	add_heat(1.2)
	kills_in_fight += 1

func target() -> int:
	if engaged >= 3 or heat >= peak_heat or (engaged >= 1 and hp < 0.35):
		return PEAK
	if engaged >= 1 or heat >= combat_heat:
		return COMBAT
	if aware >= 1 or heat >= 0.4:
		return ALERT
	return EXPLORE

func step(dt: float) -> int:
	heat = maxf(heat - heat_decay * dt, 0.0)
	var t := target()
	if t > _level:
		_level = t
		_below_t = 0.0
	elif t < _level:
		_below_t += dt
		if _below_t >= fall_hold:
			_level -= 1
			_below_t = 0.0
	else:
		_below_t = 0.0
	if _level >= PEAK:
		peak_reached = true
	if _level == EXPLORE:
		peak_reached = false
		kills_in_fight = 0
	return _level

func level() -> int:
	return _level

func reset() -> void:
	heat = 0.0
	aware = 0
	engaged = 0
	_level = EXPLORE
	_below_t = 0.0
	peak_reached = false
	kills_in_fight = 0

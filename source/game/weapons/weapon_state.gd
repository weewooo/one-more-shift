class_name WeaponState
extends RefCounted
## Pure ammo/cooldown/reload bookkeeping for one weapon slot. No nodes, fully testable.

var def: WeaponDef
var mag: int
var reserve: int
var endless := false     ## the fixed sidearm of the scarce ammo rules: a reload never uses up the reserve
var cooldown := 0.0
var burst_left := 0
var reloading := false
var reload_left := 0.0
var reload_rounds := 0   ## Snapshot the insert plan so pickups only affect the next reload.
var reload_total := 0.0   ## full duration of the current reload (reload_time + empty-mag extra)

## Arena run modifiers (set by the holder each physics frame; neutral = 1.0)
var fire_rate_mult := 1.0
var mag_size_mult := 1.0
var reload_speed_mult := 1.0

func mag_cap() -> int:
	return maxi(1, ceili(float(def.mag_size) * mag_size_mult - 0.0001))

func set_mods(m: RefCounted) -> void:
	fire_rate_mult = maxf(0.1, float(m.get("fire_rate_mult")))
	mag_size_mult = maxf(0.1, float(m.get("mag_size_mult")))
	reload_speed_mult = maxf(0.1, float(m.get("reload_speed_mult")))

func _init(d: WeaponDef, start_reserve: int = -1) -> void:
	def = d
	mag = d.mag_size
	reserve = d.reserve_max if start_reserve < 0 else mini(start_reserve, d.reserve_max)

func can_fire() -> bool:
	return not reloading and cooldown <= 0.0 and mag > 0

func try_fire() -> bool:
	if not can_fire():
		return false
	mag -= 1
	cooldown = def.fire_interval / fire_rate_mult
	if def.burst_size > 1:
		burst_left = mini(def.burst_size - 1, mag) if burst_left == 0 else burst_left - 1
		if burst_left == 0:
			cooldown = maxf(def.burst_recovery, def.fire_interval) / fire_rate_mult
	return true

func interrupt_burst() -> void:
	if burst_left > 0:
		burst_left = 0
		cooldown = maxf(cooldown, def.burst_recovery / fire_rate_mult)

func can_reload() -> bool:
	return not reloading and mag < mag_cap() and reserve > 0

func start_reload() -> bool:
	if not can_reload():
		return false
	interrupt_burst()
	reload_rounds = mini(mag_cap() - mag, reserve)
	reloading = true
	reload_total = def.reload_time + (def.reload_empty_extra if mag == 0 else 0.0)
	if def.reload_kind == &"rounds":
		# Keep the opening and closing phase fixed, budget only the available inserts.
		# Enlarged tubes still need enough time for every scheduled insert.
		var insert_time := maxf(0.12, (def.reload_time - 1.1) / float(mag_cap()))
		reload_total = 1.1 + insert_time * reload_rounds
	reload_left = reload_total
	return true

## Rounds a cancel right now would keep: per-round weapons keep every round already inserted; magazine weapons
## keep nothing before the mag-in point and the full refill after it.
func cancel_gain() -> int:
	if not reloading:
		return 0
	var elapsed := reload_total - reload_left
	var room := reload_rounds
	if def.reload_kind == &"mag":
		return room if elapsed >= MAG_IN_FRAC * def.reload_time else 0
	var plan := reload_plan(reload_total, room)
	var done := 0
	for k in range(1, plan.size() - 1):   # slot 0 = open, last = close
		if plan[k] <= elapsed:
			done += 1
	return mini(done, room)

const MAG_IN_FRAC := 0.6   ## fraction of reload_time at which the new magazine is in (matches the holder sound plan)

## Aborts the reload and keeps what cancel_gain() says. Returns the rounds moved from reserve into the mag.
func cancel_reload() -> int:
	var moved := cancel_gain()
	mag += moved
	_spend(moved)
	reloading = false
	reload_left = 0.0
	return moved

func _spend(rounds: int) -> void:
	if not endless:
		reserve -= rounds

## An in-progress reload describes planned inserts. Neither counter has moved
## until cancellation or completion, so settling directly transfers each round once.
func roll_reload() -> int:
	interrupt_burst()
	var moved := mini(maxi(0, mag_cap() - mag), reserve)
	mag += moved
	_spend(moved)
	reloading = false
	reload_left = 0.0
	reload_rounds = 0
	reload_total = 0.0
	return moved

## Advances timers. Returns true on the tick a reload finishes.
func tick(dt: float) -> bool:
	cooldown = maxf(0.0, cooldown - dt)
	if not reloading:
		return false
	reload_left -= dt * reload_speed_mult
	if reload_left > 0.0:
		return false
	mag += reload_rounds
	_spend(reload_rounds)
	reloading = false
	reload_left = 0.0
	return true

func add_reserve(n: int) -> void:
	reserve = clampi(reserve + n, 0, def.reserve_max)

func reload_progress() -> float:
	return 0.0 if not reloading else 1.0 - reload_left / maxf(reload_total, 0.001)

## Sound base for a reload event (empty = silent).
static func reload_sound(sound: StringName, ev: StringName) -> StringName:
	match ev:
		&"open", &"insert", &"close":
			match sound:
				&"pump":
					return &"pump_shell_insert" if ev == &"insert" else (&"pump_rack" if ev == &"close" else &"")
				_:
					return StringName("%s_reload_%s" % [sound, ev])
		&"bolt_open", &"bolt_close":
			return StringName("%s_%s" % [sound, ev])
		&"insert_round":
			return StringName("%s_round_insert" % sound)
		_:
			return StringName("%s_%s" % [sound, ev])


## Sound/animation times (s into the reload): open, one insert per round, close.
static func reload_plan(reload_time: float, n: int) -> Array[float]:
	var out: Array[float] = [0.0]
	var step := maxf(0.12, (reload_time - 1.1) / maxf(float(n), 1.0))
	for k in n:
		out.append(0.45 + k * step)
	out.append(maxf(reload_time - 0.35, 0.5))
	return out

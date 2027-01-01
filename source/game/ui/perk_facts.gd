class_name PerkFacts
extends RefCounted
## What one perk of the arena offer says on the screen. Every number is read from the running game: the modifiers of the run,
## the same modifiers after UpgradePool.apply on a copy, and the gun, kick, lash and health of the player. Nothing is spent.

const TUNE := preload("res://game/data/arena_rewards.tres")
const NO_LIMIT := 99               ## a perk with this many ranks has none for the player

## {id, name, level, top (0 = no ranks), gain, lines, vital, gun, stat, before, after, limit, cost, note, note_vital, short}.
## A comparison is there when `after` is not empty. `short` are the two lines of the receipt when there is none.
static func of(id: StringName, mods: RunModifiers, player: Node, base_motion: MovementTuning = null) -> Dictionary:
	var option := UpgradePool.get_option(id)
	var next := copy(mods)
	var fx := UpgradePool.apply(id, next)
	var plain := RunModifiers.new()
	var f := {"id": id, "name": str(option.get("name", id)).to_upper(), "level": mods.count(id) + 1, "top": int(option.get("max", 1)),
		"gain": "", "lines": [], "vital": false, "gun": "", "stat": "", "before": "", "after": "", "limit": "", "cost": "", "note": "",
		"note_vital": false, "short": []}
	if f.top >= NO_LIMIT:
		f.top = 0
	var limit := "FIRST %d PER WAVE" % TUNE.build_triggers
	match id:
		&"dmg", &"glass_cannon":
			f.gain = percent(next.damage_mult - mods.damage_mult)
			f.lines = ["WEAPON DAMAGE"]
			_gun(f, "BODY", mods, next, player, _body)
			if id == &"glass_cannon":
				f.cost = percent(next.damage_taken_mult - mods.damage_taken_mult) + " DAMAGE TAKEN"
				if f.level > 1:
					f.cost += "  ·  %s TOTAL" % percent(next.damage_taken_mult - 1.0)
		&"headshot":
			f.gain = percent(next.headshot_mult - mods.headshot_mult)
			f.lines = ["HEADSHOT DAMAGE"]
			_gun(f, "HEADSHOT", mods, next, player, _head)
		&"fire_rate":
			f.gain = percent(next.fire_rate_mult - mods.fire_rate_mult)
			f.lines = ["FIRE RATE"]
			_gun(f, "RPM", mods, next, player, _rate)
		&"mag":
			f.gain = percent(next.mag_size_mult - mods.mag_size_mult)
			f.lines = ["MAGAZINE SIZE"]
			_gun(f, "MAG", mods, next, player, _mag)
		&"reload":
			f.gain = percent(next.base_reload_speed - mods.base_reload_speed)
			f.lines = ["RELOAD SPEED"]
			_gun(f, "RELOAD", mods, next, player, _reload, " S")
		&"slide_reload":
			f.gain = "%s×" % number(TUNE.slide_reload_mult)
			f.lines = ["RELOAD SPEED", "WHILE SLIDING"]
			_gun(f, "RELOAD", mods, next, player, _slide_reload, " S")
		&"ammo_refill":
			f.gain = "+" + number(fx.get("ammo_mags", 0.0))
			f.lines = ["MAGS NOW", "FOR EVERY GUN"]
			f.short = [f.gain + " MAGS NOW", "FOR EVERY GUN"]
		&"ammo_drops":
			f.gain = percent((next.ammo_drop_mult - mods.ammo_drop_mult) / plain.ammo_drop_mult)
			f.lines = ["AMMO FROM KILLS"]
			_pair(f, "KILL AMMO", share(mods.ammo_drop_mult / plain.ammo_drop_mult), share(next.ammo_drop_mult / plain.ammo_drop_mult))
		&"heal_now":
			f.gain = "+%s HP" % whole(fx.get("heal", 0.0))
			f.lines = ["RIGHT NOW"]
			f.vital = true
			f.short = [f.gain, "RIGHT NOW"]
		&"max_hp":
			f.gain = "+" + whole(next.max_health_bonus - mods.max_health_bonus)
			f.lines = ["MAX HP", "AND +%s HP NOW" % whole(fx.get("heal", 0.0))]
			f.vital = true
			var most: float = player.health.tuning.max_health
			_pair(f, "MAX HP", whole(most + mods.max_health_bonus), whole(most + next.max_health_bonus))
		&"health_drops":
			f.gain = percent((next.health_drop_mult - mods.health_drop_mult) / plain.health_drop_mult)
			f.lines = ["MEDKIT CHANCE", "AND HEALING"]
			f.vital = true
			_pair(f, "CHANCE & SIZE", share(mods.health_drop_mult / plain.health_drop_mult), share(next.health_drop_mult / plain.health_drop_mult))
		&"regen_on":
			f.gain = "HP REGEN"
			f.lines = ["AUTOMATIC"]
			f.vital = true
			f.cost = percent(next.damage_taken_mult - mods.damage_taken_mult) + " DAMAGE TAKEN"
			f.short = [f.gain, f.cost]
		&"kick_dist":
			f.gain = percent(next.kick_distance_mult - mods.kick_distance_mult)
			f.lines = ["KICK REACH", "AND THROW SPEED"]
			var reach: float = player.kick._t().kick_range
			_pair(f, "REACH", tenth(reach * mods.kick_distance_mult), tenth(reach * next.kick_distance_mult) + " M")
		&"kick_force":
			f.gain = percent(next.kick_force_mult - mods.kick_force_mult)
			f.lines = ["KICK DAMAGE", "AND THROW FORCE"]
			var hit: float = player.kick._t().kick_damage
			_pair(f, "KICK", whole(hit * mods.kick_force_mult), whole(hit * next.kick_force_mult))
		&"super_kick":
			f.gain = "+%d" % (next.super_kick_charges - mods.super_kick_charges)
			f.lines = ["SUPER KICKS", "AT %s× FORCE" % number(next.super_kick_mult)]
			_pair(f, "SUPER KICKS", str(mods.super_kick_charges), str(next.super_kick_charges))
		&"lash_range":
			f.gain = percent(next.lash_range_mult - mods.lash_range_mult)
			f.lines = ["LASH RANGE"]
			var far: float = player.lash._t().lash_range
			_pair(f, "RANGE", whole(far * mods.lash_range_mult), whole(far * next.lash_range_mult) + " M")
		&"lash_cd":
			f.gain = percent(next.lash_cooldown_mult / mods.lash_cooldown_mult - 1.0)
			f.lines = ["LASH COOLDOWN"]
			var wait: float = player.lash._t().lash_cooldown
			_pair(f, "COOLDOWN", fine(wait * mods.lash_cooldown_mult, wait * next.lash_cooldown_mult),
				fine(wait * next.lash_cooldown_mult, wait * mods.lash_cooldown_mult) + " S")
		&"slowmo":
			f.gain = percent(next.slowmo_window_mult - mods.slowmo_window_mult)
			f.lines = ["SLOW-MO TIME", "ON LASHED ENEMIES"]
			var hold: float = player.lash._t().lash_hold_time
			_pair(f, "SLOW-MO", tenth(hold * mods.slowmo_window_mult), tenth(hold * next.slowmo_window_mult) + " S")
		&"drift":
			f.gain = percent(TUNE.steer_bonus)
			f.lines = ["SLIDE STEERING"]
			f.short = [f.gain, "SLIDE STEERING"]
		&"sling":
			f.gain = "+%s S" % number(TUNE.release_bonus)
			f.lines = ["AT TOP SPEED", "AFTER A SWING"]
			var base := base_motion if base_motion != null else player.locomotion.tuning as MovementTuning
			_pair(f, "TOP SPEED", tenth(mods.movement(base).grapple_cap_grace), tenth(next.movement(base).grapple_cap_grace) + " S")
			if f.level > 1:
				f.note = "WITH " + str(UpgradePool.get_option(option.rank_requires).name).to_upper()
		&"salvage":
			f.gain = "+1"
			f.lines = ["SUPER KICK PER", "TRAP KILL"]
			f.limit = "STORES %d" % TUNE.trap_charge_limit
			f.short = ["+1 SUPER KICK PER TRAP KILL", f.limit]
		&"wall_relay":
			var both := mods.count(&"sling") > 0
			var part := fraction(TUNE.wall_ammo * (2.0 if both else 1.0))
			f.gain = "+%s S" % number(TUNE.wall_seconds)
			f.lines = ["WALLRUN TIME"]
			f.limit = "%s MAG PER WALLRUN KILL  ·  %s" % [part, limit]
			f.note = "WITH SLINGSHOT" if both else ""
			f.short = [f.gain + " WALLRUN", "%s MAG  ·  FIRST %d KILLS" % [part, TUNE.build_triggers]]
		&"deadeye":
			f.gain = percent(TUNE.precision_ammo)
			f.lines = ["OF A MAG PER", "HEADSHOT KILL"]
			f.limit = limit
			if mods.count(&"headshot") > 0:
				f.note = "+%s HP WITH MARKSMAN" % whole(TUNE.melee_health)
				f.note_vital = true
			f.short = [f.gain + " MAG PER HEADSHOT KILL", limit]
		&"heel_hook":
			f.gain = "+%s HP" % whole(TUNE.melee_health)
			f.lines = ["PER KICK KILL"]
			f.vital = true
			f.limit = limit
			if mods.count(&"kick_force") > 0:
				f.note = "+1 SUPER KICK WITH STEEL TOE  ·  STORES %d" % TUNE.trap_charge_limit
			f.short = [f.gain + " PER KICK KILL", limit]
	return f

static func copy(m: RunModifiers) -> RunModifiers:
	var c := RunModifiers.new()
	var values := m.to_dict()
	for key: String in values:
		c.set(key, values[key].duplicate() if values[key] is Array else values[key])
	return c

# --- the gun in the hand ------------------------------------------------------------------------------------------------

static func _gun(f: Dictionary, stat: String, now: RunModifiers, next: RunModifiers, player: Node, read: Callable, unit := "") -> void:
	var def: WeaponDef = player.weapon_holder.state().def
	f.gun = def.display_name.to_upper()
	_pair(f, stat, read.call(def, now), read.call(def, next) + unit)

static func _pair(f: Dictionary, stat: String, before: String, after: String) -> void:
	f.stat = stat
	f.before = before
	f.after = after

static func _hit(def: WeaponDef, zone: int, factor: float) -> String:
	var one := whole(def.damage_at(zone, 0.0) * factor)
	return one if def.pellets <= 1 else "%s×%d" % [one, def.pellets]

static func _body(def: WeaponDef, m: RunModifiers) -> String:
	return _hit(def, WeaponDef.Zone.BODY, m.damage_mult)

static func _head(def: WeaponDef, m: RunModifiers) -> String:
	return _hit(def, WeaponDef.Zone.HEAD, m.damage_mult * m.headshot_mult)

## Rounds a minute over whole bursts, as the loadout page counts them.
static func _rate(def: WeaponDef, m: RunModifiers) -> String:
	var n := maxi(1, def.burst_size)
	var last := maxf(def.burst_recovery, def.fire_interval) if n > 1 else def.fire_interval
	return whole(60.0 * n / (def.fire_interval * (n - 1) + last) * m.fire_rate_mult)

static func _state(def: WeaponDef, m: RunModifiers) -> WeaponState:
	var s := WeaponState.new(def)
	s.set_mods(m)
	return s

static func _mag(def: WeaponDef, m: RunModifiers) -> String:
	return str(_state(def, m).mag_cap())

## A full reload: a new magazine with a round still in the gun, or every single round.
static func _seconds(def: WeaponDef, m: RunModifiers, speed: float) -> String:
	var s := _state(def, m)
	s.mag = 1 if def.reload_kind == &"mag" else 0
	s.reserve = s.mag_cap()
	s.start_reload()
	return tenth(s.reload_total / speed)

static func _reload(def: WeaponDef, m: RunModifiers) -> String:
	return _seconds(def, m, m.base_reload_speed)

static func _slide_reload(def: WeaponDef, m: RunModifiers) -> String:
	return _seconds(def, m, m.base_reload_speed * (TUNE.slide_reload_mult if m.count(&"slide_reload") > 0 else 1.0))

# --- how numbers are written --------------------------------------------------------------------------------------------

## Halves go up, and 137.4999 from a multiplication is a half.
static func whole(v: float) -> String:
	return str(floori(v + 0.5 + 0.00001))

static func tenth(v: float) -> String:
	return "%.1f" % (floorf(v * 10.0 + 0.5 + 0.0001) * 0.1)

## Tenths when both sides are whole tenths, else hundredths for both.
static func fine(v: float, other: float) -> String:
	for n: float in [v, other]:
		if absf(n * 10.0 - roundf(n * 10.0)) > 0.01:
			return "%.2f" % v
	return tenth(v)

static func number(v: float) -> String:
	return String.num(v, 2).trim_suffix(".0")

static func percent(v: float) -> String:
	return "%s%d%%" % ["+" if v >= 0.0 else "−", absi(roundi(v * 100.0))]

static func share(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)

static func fraction(v: float) -> String:
	for d in range(2, 9):
		if absf(v * d - roundf(v * d)) < 0.001:
			return "%d/%d" % [roundi(v * d), d]
	return number(v)

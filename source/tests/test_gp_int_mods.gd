extends RefCounted
## GP-INT: run modifiers are read by gameplay (weapon state, health) and neutral outside the arena; title lock; health drop chance.

const RM := preload("res://game/modes/run_modifiers.gd")
const HD := preload("res://game/combat/health_drop.gd")
const HEALTH := preload("res://game/player/default_health.tres")

func run() -> Array:
	var f: Array = []
	# neutral outside the arena
	var n = RM.of(null)
	if not n.regen_enabled or n.damage_mult != 1.0 or n.ammo_drop_mult != 1.0:
		f.append("neutral modifiers expected outside arena")
	# weapon state reads fire rate / mag size / reload speed
	var d: WeaponDef = load("res://game/data/weapons/revolver.tres")
	var s := WeaponState.new(d)
	var m = RM.new()
	m.fire_rate_mult = 2.0
	m.mag_size_mult = 1.5
	m.reload_speed_mult = 2.0
	s.set_mods(m)
	if s.mag_cap() != ceili(d.mag_size * 1.5):
		f.append("mag_cap %d" % s.mag_cap())
	s.try_fire()
	if absf(s.cooldown - d.fire_interval * 0.5) > 0.001:
		f.append("fire rate mult not applied: %f" % s.cooldown)
	s.mag = 0
	s.start_reload()
	var left := s.reload_left
	s.tick(0.1)
	if absf((left - s.reload_left) - 0.2) > 0.001:
		f.append("reload speed mult not applied")
	# player health: regen off by default in the arena, damage_taken_mult applied, rate mult scales regen
	var ph := PlayerHealth.new()
	var dm := Damageable.new()
	ph.damageable = dm
	ph.tuning = HEALTH
	var arena = RM.new()
	arena.damage_taken_mult = 2.0
	dm.health = 50.0
	ph.since_damage = 999.0
	ph.tick_with(arena, 1.0)
	if dm.health != 50.0:
		f.append("regen must be disabled in arena (health %f)" % dm.health)
	dm.take_damage(10.0)
	if absf(dm.health - 30.0) > 0.001:
		f.append("damage_taken_mult not applied: %f" % dm.health)
	arena.regen_enabled = true
	arena.regen_rate_mult = 2.0
	dm.health = 10.0
	ph.since_damage = 999.0
	ph.tick_with(arena, 1.0)
	if absf(dm.health - (10.0 + HEALTH.regen_rate * 2.0)) > 0.01:
		f.append("regen_rate_mult not applied: %f" % dm.health)
	ph.free()
	dm.free()
	# title lock
	var b := Button.new()
	ArenaUnlock.apply_lock(b, false, "need 5")
	if not b.disabled or b.tooltip_text != "need 5" or not b.text.contains("LOCKED"):
		f.append("locked arena button state")
	ArenaUnlock.apply_lock(b, true, "need 5")
	if b.disabled or b.tooltip_text != "":
		f.append("unlocked arena button state")
	b.free()
	# health drop scarcity
	if not (HD.chance(0.4) < HD.chance(1.0)) or HD.should_drop(0.99, 0.4) or not HD.should_drop(0.0, 0.4):
		f.append("health drop chance logic")
	return f

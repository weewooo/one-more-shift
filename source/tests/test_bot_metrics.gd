extends RefCounted

const Metrics := preload("res://game/qa/bot/balance_metrics.gd")
const Bus := preload("res://game/core/events.gd")
const Pump := preload("res://game/data/weapons/pump.tres")
const Rifle := preload("res://game/data/weapons/ar.tres")

class Target extends Node:
	var config := EnemyConfig.new()
	var damageable := Damageable.new()

	func _init() -> void:
		add_to_group(&"enemy")
		add_child(damageable)

func run() -> Array:
	var failures := []
	var stats := Metrics.new()
	var bus := Bus.new()
	stats.listen(bus)
	var a := Target.new()
	var b := Target.new()
	b.config.role = &"heavy"
	b.config.display_name = "never_export_this"
	var pellet := {"player_shot": true, "weapon": Pump, "pellet_hits": 4, "health_before": 50.0}
	var bullet := {"player_shot": true, "weapon": Rifle, "health_before": 22.0}
	stats.advance(0.5, Pump)
	bus.shot_fired.emit(Pump)
	bus.shot_fired.emit(Pump)
	a.damageable.health = 0.0
	b.damageable.health = 22.0
	bus.hit.emit(a, pellet)
	bus.hit.emit(b, pellet)
	bus.killed.emit(a, pellet)
	stats.advance(0.35, Rifle)
	bus.shot_fired.emit(Rifle)
	b.damageable.health = 0.0
	bus.hit.emit(b, bullet)
	bus.killed.emit(b, bullet)
	bus.mode_upgrade_offer.emit([{"id": &"deadeye"}, {"id": &"dmg"}, {"id": &"dmg"}])
	bus.mode_upgrade_picked.emit(&"deadeye")
	bus.mode_upgrade_picked.emit(&"deadeye")
	var mods := RunModifiers.new()
	mods.taken = [&"dmg"]
	stats.survival_perks(mods)
	stats.survival_perks(mods)
	bus.player_damaged.emit(50.0, {"health_before": 18.0, "source": "enemy", "shooter": b, "lethal": true})
	bus.player_died.emit()
	var r := stats.report()
	var pump: Dictionary = r.weapons.pump
	if pump.shots != 2 or pump.shot_accuracy != 0.5 or pump.projectiles != 20 or pump.projectile_accuracy != 0.4:
		failures.append("Two-target pellet hits must count once per successful shot")
	if pump.hp_removed != 78.0 or pump.hp_per_equipped_s != 156.0 or r.weapons.ar.hp_removed != 22.0:
		failures.append("Use effective HP removed and actual time equipped")
	var ttk: Dictionary = r.first_gun_hit_to_direct_kill_s
	if ttk.all.count != 2 or ttk.weapon.pump.mean != 0.0 or not is_equal_approx(ttk.weapon.mixed.mean, 0.35):
		failures.append("Separate mixed kills and keep single-hit zero durations")
	if r.enemy_roles.heavy.direct_kills != 1 or r.deaths_by_cause.get("enemy/heavy") != 1 or r.damage_taken != 18.0:
		failures.append("Attribute death by role and clamp the killing blow")
	if r.perks.offered.dmg != 1 or r.perks.picked.deadeye != 1 or r.perks.survival_applied.dmg != 1:
		failures.append("Count distinct offers, valid picks and automatic grants separately")
	bus.player_damaged.emit(1.0, {"source": "never_export_this", "lethal": true})
	bus.player_died.emit()
	bus.mode_upgrade_offer.emit([{"id": "never_export_this"}])
	bus.killed.emit(a, {"source": "hazard"})
	var after := stats.report()
	if after.first_gun_hit_to_direct_kill_s.all.count != 2 or after.deaths_by_cause.unknown != 1:
		failures.append("Do not time hazard kills or infer a stale cause after restart")
	if JSON.stringify(after).contains("never_export_this") or r.deaths_by_cause.has("unknown"):
		failures.append("Reports must be independent snapshots containing known game IDs only")
	a.free()
	b.free()
	bus.free()
	return failures

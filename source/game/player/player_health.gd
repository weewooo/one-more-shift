class_name PlayerHealth
extends Node
## Player health: Damageable + regen after a damage-free delay + death -> quick scene restart.
## Publishes Events.health_changed. All numbers come from HealthTuning.

@export var tuning: HealthTuning
@export var damageable: Damageable
var since_damage := 999.0
var _restarting := false
const DIFFICULTY := preload("res://game/settings/difficulty.gd")
const RUN_MODS := preload("res://game/modes/run_modifiers.gd")
## false: death does not reload the scene (UI shows its own summary and restarts itself).
var auto_restart := true

## Pure: health after `dt` of regen (0 until `since` reaches the delay).
static func regen_step(health: float, max_health: float, since: float, t: HealthTuning, dt: float) -> float:
	if health <= 0.0 or health >= max_health or since < t.regen_delay:
		return health
	return minf(max_health, health + t.regen_rate * dt)

func _ready() -> void:
	if tuning == null:
		tuning = load("res://game/player/default_health.tres")
	damageable.max_health = tuning.max_health + RUN_MODS.of(get_tree()).max_health_bonus
	damageable.reset()
	tick_with(RUN_MODS.of(get_tree()), 0.0)
	damageable.damaged.connect(_on_damaged)
	damageable.died.connect(_on_died)
	_publish()

## Heal (ability / pickups): adds `amount`, publishes the new value.
func restore(amount: float) -> void:
	if amount <= 0.0 or not damageable.alive:
		return
	damageable.heal(amount)
	if NetShare.guest():           # the host keeps the health of both
		NetShare.hub.net.crew.tell_heal(amount)
	_publish()

func _on_damaged(amount: float, info: Dictionary) -> void:
	since_damage = 0.0
	_events().player_damaged.emit(amount, info)
	_publish()

func _on_died(_info: Dictionary) -> void:
	_events().player_died.emit()
	_publish()
	if auto_restart and not _restarting and is_inside_tree():
		_restarting = true
		get_tree().create_timer(tuning.death_restart_delay, true).timeout.connect(_restart)

func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _physics_process(dt: float) -> void:
	since_damage += dt
	tick_with(RUN_MODS.of(get_tree()), dt)

## Applies the run modifiers (damage taken, regen on/off, regen rate) for one tick; split out so tests need no tree.
func tick_with(mods: RefCounted, dt: float) -> void:
	var tree := get_tree() if is_inside_tree() else null
	damageable.damage_mult = mods.damage_taken_mult * DIFFICULTY.scale(tree, &"damage")
	if not mods.regen_enabled:
		return
	var h := regen_step(damageable.health, damageable.max_health, since_damage, tuning, dt * mods.regen_rate_mult * DIFFICULTY.scale(tree, &"regen"))
	if h != damageable.health:
		damageable.health = h
		_publish()

func _publish() -> void:
	if not is_inside_tree():
		return
	_events().health_changed.emit(damageable.health, damageable.max_health)

## Events autoload looked up by path: autoload identifiers do not exist in `-s` test runs.
func _events() -> Node:
	var p := get_parent()
	if p != null and p.get("events") != null:
		return p.events   # a net-simulated remote player publishes on its own bus, never on the local HUD's
	return get_node("/root/Events")

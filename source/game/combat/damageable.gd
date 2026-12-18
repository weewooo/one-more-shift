class_name Damageable
extends Node
## Health component. take_damage(amount, info) returns true if this hit killed.
## info gets "lethal" = true before signals fire when this hit kills (feedback can pick the kill cue directly).

signal damaged(amount: float, info: Dictionary)
signal died(info: Dictionary)

@export var max_health := 100.0
var health := 100.0
var alive := true
var damage_mult := 1.0   ## incoming damage scale (player: arena run modifier damage_taken_mult)

func _ready() -> void:
	health = max_health

func take_damage(amount: float, info: Dictionary = {}) -> bool:
	if not alive or amount <= 0.0:
		return false
	amount *= damage_mult
	info["health_before"] = health
	health = maxf(0.0, health - amount)
	info["lethal"] = health <= 0.0
	damaged.emit(amount, info)
	var events := get_node_or_null("/root/Events") if is_inside_tree() else null
	if events:
		events.hit.emit(get_parent(), info)
	if health <= 0.0:
		alive = false
		died.emit(info)
		if events:
			events.killed.emit(get_parent(), info)
		return true
	return false

func heal(amount: float) -> void:
	if alive:
		health = minf(max_health, health + amount)

func reset() -> void:
	health = max_health
	alive = true

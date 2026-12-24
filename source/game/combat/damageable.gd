class_name Damageable
extends Node
## Health component. take_damage(amount, info) returns true if this hit killed.
## info gets "lethal" = true before signals fire when this hit kills (feedback can pick the kill cue directly).

signal damaged(amount: float, info: Dictionary)
signal died(info: Dictionary)

@export var max_health := 100.0
var health := 100.0
var alive := true
var _hazard_ready := 0   ## physics frame from which a hazard can hurt a strong enemy again (CombatRules)
var damage_mult := 1.0   ## incoming damage scale (player: arena run modifier damage_taken_mult)
var remote := Callable()  ## guest in a network session: the host owns this health, func(amount, info) -> bool answers instead

func _ready() -> void:
	health = max_health

func take_damage(amount: float, info: Dictionary = {}) -> bool:
	if remote.is_valid():
		return remote.call(amount, info)
	if not alive or amount <= 0.0:
		return false
	if not info.has("attacker") and get_parent() != null and get_parent().has_meta(&"net_by"):
		info["attacker"] = get_parent().get_meta(&"net_by")     # thrown by the partner of a network session
	amount *= damage_mult
	if str(info.get("source", "")) == "hazard":
		var rules := CombatRules.current()
		if rules.strong_hazard_damage < 1.0 and rules.is_strong(get_parent()):
			var now := Engine.get_physics_frames()
			if now < _hazard_ready:
				return false
			_hazard_ready = now + int(rules.strong_hazard_gap * Engine.physics_ticks_per_second)
			amount = max_health * rules.strong_hazard_damage
			if amount <= 0.0:
				return false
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

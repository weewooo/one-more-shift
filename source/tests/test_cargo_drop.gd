extends RefCounted

const Drop := preload("res://game/world/hazards/cargo_drop.gd")

class Victim extends Node3D:
	var damageable := Damageable.new()
	var launch_tags: Array = []
	var death := {}

	func _init() -> void:
		add_child(damageable)
		damageable.died.connect(_on_death)

	func _on_death(info: Dictionary) -> void:
		death = info

	func is_launched() -> bool:
		return not launch_tags.is_empty()

func run() -> Array:
	var errors := []
	var drop := Drop.new()
	var victim := Victim.new()
	var player := Victim.new()
	player.add_to_group(&"player")
	var shot := {"player_shot": true}
	if drop.apply_hit(0.0, shot) or drop.apply_hit(20.0, {"source": "enemy"}):
		errors.append("latch must require a damaging player shot")
	if not drop.apply_hit(20.0, shot) or drop.apply_hit(20.0, shot):
		errors.append("the suspended load must release exactly once")
	drop.age = Drop.WARN
	if drop.crush(victim, Vector3.UP, 0.0) or not is_equal_approx(Drop.bottom(drop.age), Drop.HEIGHT):
		errors.append("the warning interval must be safe")
	drop.age = Drop.END
	if drop.crush(player, Vector3.UP, Drop.WARN) or not player.damageable.alive:
		errors.append("the player cannot be crushed")
	if drop.crush(victim, Vector3(Drop.RADIUS + 0.1, 1, 0), Drop.WARN) or drop.crush(victim, Vector3.UP * 6, Drop.WARN):
		errors.append("outside or above the load must be safe")
	victim.launch_tags = ["kick"]
	if not drop.crush(victim, Vector3.UP, Drop.WARN) or drop.crush(victim, Vector3.UP, Drop.WARN):
		errors.append("a single long tick must sweep through a victim exactly once")
	var info := victim.death
	if info.get("source") != "hazard" or info.get("environment") != "press" or info.get("hazard_id") != drop.get_instance_id():
		errors.append("missing press death attribution")
	for tag in ["kick", "environment:press", "cargo_drop", "plate_shot", "plate_first"]:
		if not tag in info.get("tags", []):
			errors.append("missing launch or trigger tag " + tag)
	drop.spent = true
	victim.damageable.reset()
	if drop.crush(victim, Vector3.UP, Drop.WARN):
		errors.append("spent load left a damaging zone")
	drop.free()
	victim.free()
	player.free()
	return errors

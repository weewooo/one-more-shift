extends Node3D
## Headless input integration. The room, machine, character and impact tags all come from gameplay.
const U := preload("res://tests/combat_util.gd")

var victim: Rifleman
var kill: Dictionary = {}
var failures: Array[String] = []

func _ready() -> void:
	seed(281203)
	ChunkMats.warm()
	var room := (load(ChunkLibrary.scene_path("start_room")) as PackedScene).instantiate() as ChunkBase
	room.build_static()
	add_child(room)
	room.build_dynamic()
	var mill: EnvHazard
	for item in room._dyn.get_children():
		if item is EnvHazard and item.scene_file_path.ends_with("/scrap_roller.tscn"):
			mill = item
			break
	if not mill:
		failures.append("Missing roller under the east gallery")
	else:
		await _play(mill)
	for message in failures:
		printerr("FOUNDRY COMBO FAIL ", message)
	print("FOUNDRY COMBO ", "PASSED" if failures.is_empty() else "FAILED")
	AudioDirector.quit_game(0 if failures.is_empty() else 1)

func _play(mill: EnvHazard) -> void:
	var player := preload("res://game/player/player.tscn").instantiate() as Player
	player.position = mill.to_global(Vector3(0, 0.06, 7.6))
	add_child(player)
	victim = preload("res://game/enemies/rifleman.tscn").instantiate() as Rifleman
	victim.ai_enabled = false
	victim.position = mill.to_global(Vector3(2.1, 0.02, 1.6))
	add_child(victim)
	Events.killed.connect(_on_killed)
	await U.wait(self, 42)
	U.aim(player, Launch.point_of(victim))
	Input.action_press(&"grapple")
	await U.wait(self, 2)
	Input.action_release(&"grapple")
	if not player.lash.is_pulling(victim) or player.grapple.is_active():
		failures.append("Q failed to select the real enemy next to the roller")
		return
	for tick in 78:
		await U.wait(self, 1)
		if victim.is_suspended():
			break
	if not victim.is_suspended() or not victim.damageable.alive:
		failures.append("Q did not deliver the enemy alive into the kick window")
		return
	var before := Launch.point_of(victim)
	U.aim(player, mill.to_global(Vector3(0, 1.37, 0.67)))
	Input.action_press(&"kick")
	await U.wait(self, 2)
	Input.action_release(&"kick")
	if not victim.launch_tags.has("pull_kick"):
		failures.append("F missed the suspended enemy at %s" % before)
		return
	for tick in 252:
		await U.wait(self, 1)
		if not kill.is_empty():
			break
		if tick % 12 == 0:
			print("QF tick=", tick, " local=", mill.to_local(Launch.point_of(victim)),
					" local velocity=", mill.global_basis.inverse() * Launch.lash_velocity(victim),
					" phase=", mill.get("phase"), " overlaps=", mill.zone_targets().size(),
					" launched=", victim.is_launched(), " health=", victim.damageable.health)
	print("FOUNDRY QF player=", player.global_position, " held=", before,
			" roller=", mill.global_position, " contacts=", mill.kills, " tags=", kill.get("tags", []))
	if kill.get("hazard_id", 0) != mill.get_instance_id() or mill.kills != 1:
		failures.append("The installed shear must receive exactly one kill")
	for tag in ["lash", "kick", "pull_kick", "environment:press", "roller"]:
		if not kill.get("tags", []).has(tag):
			failures.append("Missing " + tag)
	if not player.health.damageable.alive or not is_equal_approx(Engine.time_scale, 1.0):
		failures.append("The trap must preserve the player and the world clock")

func _on_killed(target: Node, info: Dictionary) -> void:
	if target == victim:
		kill = info.duplicate(true)

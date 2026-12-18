extends Node
## Silent GUI-only capture via tools/bg.ps1 --resolution 2560x1440 --max-fps 30 res://tests/sw_playview.tscn
## SW_PLAYVIEW_OPENING requests a short transfer preview. SW_PLAYVIEW_SEED can also pin the seed.
## The observer never moves the player, changes difficulty or takes control of the camera.

const OUTPUT := "res://docs/reports/SWARM/playview"
var player: Player
var stream: ChunkStreamer
var hud: Hud
var bot: TestBot
var directory: String
var shots := {}
var opening := OS.get_environment("SW_PLAYVIEW_OPENING")
var weapon_pass := OS.get_environment("SW_PLAYVIEW_WEAPONS") == "1"
var weapon_start_ms := 0
var hud_pass := OS.get_environment("SW_PLAYVIEW_HUD")
var frame_size := Vector2i(2560, 1440)

# Find a normal route with the outdoor loading yard early enough for a single uninterrupted life.
func _seed() -> int:
	var requested := OS.get_environment("SW_PLAYVIEW_SEED")
	if requested.is_valid_int():
		return int(requested)
	var best_seed := 28 if opening.is_empty() else -1
	var best_depth := 10
	for n in range(1, 97):
		var g := ChunkGenerator.new(n)
		if not opening.is_empty():
			if n != 28 and g.ensure_depth(2) and (g.placed[1] as ChunkGenerator.Placed).def.id == StringName(opening):
				return n
			continue
		if not g.ensure_depth(12):
			continue
		for room: ChunkGenerator.Placed in g.placed:
			if room.def.id == &"loading_dock" and room.depth < best_depth:
				best_seed = n
				best_depth = room.depth
				# A required opening hall and fork can put the first dock beyond the merge.
				if best_depth <= 6:
					return best_seed
	return best_seed

func _ready() -> void:
	if DisplayServer.get_name() == "headless" or OS.get_environment("FPS_NO_MOUSE_LOCK") != "1":
		printerr("PLAYVIEW requires the silent background desktop")
		get_tree().quit(1)
		return
	GameSettings.set_value(&"fps_cap", 30, false)
	if Engine.max_fps != 30:
		printerr("PLAYVIEW 30 FPS cap not applied")
		get_node("/root/AudioDirector").quit_game(1)
		return
	var selected := _seed()
	if selected == -1:
		printerr("PLAYVIEW could not find a generated route for ", opening)
		get_node("/root/AudioDirector").quit_game(1)
		return
	var world := preload("res://game/world/gen/endless.tscn").instantiate()
	world.set("seed_override", selected)
	add_child(world)
	player = world.get("player") as Player
	stream = world.get("streamer") as ChunkStreamer
	hud = (world.get_node("UI") as UiRoot).hud
	directory = OUTPUT.path_join("%s_seed_%d" % [Time.get_datetime_string_from_system(true).replace(":", "-"), stream.gen.seed_])
	if weapon_pass:
		directory += "_weapons"
	if hud_pass in ["before", "after"]:
		directory += "_hud_" + hud_pass
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory)) != OK:
		get_node("/root/AudioDirector").quit_game(1)
		return
	bot = TestBot.new()
	bot.duration = 75.0
	bot.out_path = "user://bot/playview.json"
	bot.autoquit = false
	await get_tree().create_timer(0.9).timeout
	weapon_start_ms = Time.get_ticks_msec()
	if hud_pass in ["before", "after"]:
		var hud_ok := await _hud_pairs()
		bot.free()
		print("PLAYVIEW HUD ", "PASSED" if hud_ok else "INCOMPLETE", " ", directory, " ", shots.size())
		get_node("/root/AudioDirector").quit_game(0 if hud_ok else 1)
		return
	var started := await _capture("spawn")
	if not started:
		bot.free()
		get_node("/root/AudioDirector").quit_game(1)
		return
	if weapon_pass:
		var passed := await _weapon_pairs()
		Input.action_release(&"ads")
		bot.free()
		print("PLAYVIEW WEAPONS ", "PASSED" if passed else "INCOMPLETE", " ", directory, " ", shots.size())
		get_node("/root/AudioDirector").quit_game(0 if passed else 1)
		return
	add_child(bot)
	var limit := 70.0 if opening.is_empty() else 18.0
	while bot.t < limit and not _complete() and player.health.damageable.alive:
		await get_tree().physics_frame
		if bot.player == null or not player.health.damageable.alive:
			continue
		var room := stream.gen.placed[stream.cur] as ChunkGenerator.Placed
		var local := (stream.live[stream.cur] as Node3D).to_local(player.global_position)
		var stage := ""
		var seen := _contact() if opening.is_empty() and not shots.has("contact") else null
		if seen != null:
			stage = "contact"
		elif not shots.has("hall") and room.depth == 0 and local.z < -15.0 and player.velocity.length() > 5.0:
			stage = "hall"
		elif not opening.is_empty() and room.depth == 1 and local.z < -7.5:
			if room.def.id != StringName(opening):
				printerr("PLAYVIEW unexpected opening ", room.def.id, " instead of ", opening)
				break
			stage = "approach"
		elif not shots.has("fork") and room.def.is_fork() and local.z < -4.5:
			stage = "fork"
		elif not shots.has("outside") and _outside(room.def, local):
			stage = "outside"
		if stage != "":
			var captured := await _capture(stage, seen)
			if not captured:
				break
	bot._release_all()
	bot._done = true
	var ok := _complete()
	var label := "PLAYVIEW " if opening.is_empty() else "PLAYVIEW OPENING "
	print(label, "PASSED" if ok else "INCOMPLETE", " ", directory, " ", shots.keys())
	get_node("/root/AudioDirector").quit_game(0 if ok else 1)

# Stationary optics comparison. Keep the original revolver loadout and pose for the first frame.
func _hud_pairs() -> bool:
	var holder := player.weapon_holder
	for height: int in [1440, 720]:
		if height == 720:
			frame_size = Vector2i(1280, 720)
			get_window().mode = Window.MODE_WINDOWED
			get_window().size = frame_size
			for i in 8:
				await get_tree().process_frame
		for low: bool in [false, true]:
			player.health.damageable.health = 22.0 if low else 100.0
			player.health.since_damage = 0.0
			player.health._publish()
			holder.state().mag = 1 if low else 6
			holder.state().reserve = 8 if low else 36
			holder._publish_ammo()
			player.locomotion.roll_cooldown = 4.2 if low else 0.0
			await get_tree().create_timer(0.6).timeout
			player.locomotion.roll_cooldown = 3.6 if low else 0.0
			Events.grenade_cooldown.emit(6.7 if low else 0.0, 12.0)
			await get_tree().process_frame
			var label := "critical" if low else "normal"
			var captured := await _capture("%s_%d" % [label, height])
			if not captured:
				return false
	return shots.size() == 4

func _weapon_pairs() -> bool:
	var holder := player.weapon_holder
	if holder.current_def().id != &"revolver" or not is_equal_approx(holder.rig.camera.fov, 90.0):
		printerr("PLAYVIEW initial weapon or FOV changed")
		return false
	var ok := true
	for id: StringName in [&"revolver", &"pump", &"smg", &"ar", &"sniper"]:
		if id != &"revolver":
			if id == &"pump":
				holder._swap(1)
			else:
				# Use the same slot replacement as weapon pickup, with a fresh default loadout.
				var d := Loadout.def_for(id)
				holder.view.queue_free()
				holder.defs[1] = d
				holder.states[1] = WeaponState.new(d)
				holder.views[1] = holder._make_view(d, false)
				holder._select(1)
			await get_tree().create_timer(0.9).timeout
			if holder.current_def().id != id or holder.rig.ads:
				printerr("PLAYVIEW invalid hip state ", id)
				ok = false
			var hip := await _capture(String(id) + "_hip")
			if not hip:
				return false
		Input.action_press(&"ads")
		await get_tree().create_timer(0.6).timeout
		if not holder.rig.ads:
			printerr("PLAYVIEW invalid ADS state ", id)
			ok = false
		var captured := await _capture(String(id) + "_ads")
		Input.action_release(&"ads")
		if not captured:
			return false
		await get_tree().physics_frame
	return ok and shots.size() == 10

func _complete() -> bool:
	if not opening.is_empty():
		return shots.has("approach")
	return shots.has_all(["spawn", "hall", "contact", "fork", "outside"])

func _outside(def: ChunkDef, local: Vector3) -> bool:
	if def.id == &"loading_dock":
		return local.z < -15.0  # The canopy ends at -12.5 m.
	return local.z < -4.0 and (def.biome == &"street" or String(def.id).begins_with("rooftop_run"))

func _framed(enemy: Node3D) -> bool:
	if not is_instance_valid(enemy) or not enemy.is_visible_in_tree():
		return false
	var camera := player.camera_rig.camera
	var point: Vector3 = enemy.call("aim_point")
	var delta := point - camera.global_position
	return delta.length() < 28.0 and delta.normalized().dot(-camera.global_basis.z) > 0.985

func _contact() -> Node3D:
	var eye := player.camera_rig.camera.global_position
	for enemy in bot._enemies():
		if _framed(enemy) and bot._ray(eye, enemy.aim_point()).is_empty():
			return enemy
	return null

# Log near-field gear at the rendered frame so distance culling and missing meshes can be distinguished.
func _nearby_gear() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var camera := player.camera_rig.camera
	for actor in bot._enemies():
		var unit := actor as Rifleman
		if unit == null or camera.global_position.distance_to(unit.global_position) > 28.0:
			continue
		var gear := unit._gear
		var info := {"variant": String(unit.variant), "mode": Rifleman.Mode.keys()[unit.mode],
				"distance_m": snappedf(camera.global_position.distance_to(unit.global_position), 0.01),
				"unit_position": str(unit.global_position), "in_frame": camera.is_position_in_frustum(unit.aim_point())}
		if is_instance_valid(gear) and gear.is_inside_tree():
			var body := gear.find_child("Body", true, false) as Node3D
			info["gear_visible"] = gear.visible
			info["gear_position"] = str(gear.global_position)
			info["body_visible_in_tree"] = body.is_visible_in_tree() if body != null else null
		result.append(info)
	return result

func _capture(stage: String, enemy: Node3D = null) -> bool:
	await RenderingServer.frame_post_draw
	# Physics and rendering can observe different look directions during a fast turn.
	if stage == "contact" and not _framed(enemy):
		return true
	var holder := player.weapon_holder
	if not hud.visible or (not holder.view.is_visible_in_tree() and not holder.scoped()) or not player.camera_rig.camera.current:
		printerr("PLAYVIEW missing HUD, weapon or player camera at ", stage)
		return false
	var image := get_viewport().get_texture().get_image()
	if image.get_size() != frame_size or image.save_jpg(directory.path_join(stage + ".jpg"), 0.97) != OK:
		printerr("PLAYVIEW invalid frame ", image.get_size(), " ", stage)
		return false
	var room := stream.gen.placed[stream.cur] as ChunkGenerator.Placed
	shots[stage] = {"time": snappedf(bot.t, 0.01), "room": String(room.def.id), "depth": room.depth,
			"weapon": holder.current_def().display_name, "player": str(player.global_position),
			"fov": player.camera_rig.camera.fov, "camera": str(player.camera_rig.camera.global_position)}
	if not hud_pass.is_empty():
		shots[stage]["grenade_cooldown"] = 6.7 if stage.begins_with("critical") else 0.0
		shots[stage]["hp"] = hud.hp
		shots[stage]["mag"] = hud.mag
		shots[stage]["reserve"] = hud.reserve
		shots[stage]["roll_cooldown"] = player.locomotion.roll_cooldown
	if weapon_pass:
		shots[stage]["time"] = (Time.get_ticks_msec() - weapon_start_ms) / 1000.0
		shots[stage]["weapon_id"] = String(holder.current_def().id)
		shots[stage]["ads"] = holder.rig.ads
		shots[stage]["optic"] = String(holder.current_def().optic)
	if stage == "spawn" or stage == "hall" or stage == "approach":
		var machines: Array[String] = []
		for child in stream.live[stream.cur].get_children():
			if child.has_meta(&"machine"):
				machines.append(String(child.get_meta(&"machine")))
		shots[stage]["mounted_glb_machines"] = machines
	if stage == "fork" or stage == "contact":
		shots[stage]["nearby_gear"] = _nearby_gear()
	var manifest := FileAccess.open(directory.path_join("run.json"), FileAccess.WRITE)
	if manifest == null:
		return false
	manifest.store_string(JSON.stringify({"seed": stream.gen.seed_, "shots": shots}, "  "))
	print("PLAYVIEW ", stage, " ", shots[stage])
	return true

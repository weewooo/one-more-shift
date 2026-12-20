extends Node
## Real Survival from wave one. Only the player's InputSource is replaced.
## --fixed-fps 120 res://tests/qa_survival_play.tscn -- --seconds=90 --seed=42
## --no-shop keeps the starter weapon. --shots=res://captures/... saves rendered frames.
## --cache-case selects a real world seed whose third kill rolls a gold drop.
## The run must still earn the drop, reach it and refill both weapons in play.
const Wave := preload("res://game/modes/survival_wave.gd")
class Driver extends InputSource:
	var think: Callable
	var last := 0
	func sample(tick: int) -> InputCmd:
		var cmd: InputCmd = think.call()
		if cmd.held(InputCmd.B.PICKUP):
			if not Input.is_action_pressed(&"weapon_pickup"):
				Input.action_press(&"weapon_pickup")
		elif Input.is_action_pressed(&"weapon_pickup"):
			Input.action_release(&"weapon_pickup")
		cmd.set_held(InputCmd.B.PICKUP, Input.is_action_pressed(&"weapon_pickup"))
		cmd.seq = tick
		cmd.edges = cmd.buttons & ~last
		last = cmd.buttons
		return cmd

var player: Player
var run: ArenaRun
var elapsed := 0.0
var duration := 90.0
var run_seed := 42
var out := ""
var next_frame := 2.0
var next_report := 0.0
var shots := 0
var kills := 0
var hits := 0
var walk := 0.0
var previous: Vector3
var dry := 0.0
var unseen := 0.0
var closest := INF
var peak := 0
var first_seen := -1.0
var last_wave := 0
var finished := false
var target: Rifleman
var pickup: Node3D
var scan := 0.0
var started := false
var shop_enabled := true
var purchases := 0
var interacting := ""
var held_time := 0.0
var repaired := false
var board: Node3D
var board_before := -1
var pictures := {}
var ammo_before := {}
var original_binding := ""
var expected_binding := ""
var empty_longest := 0.0
var empty_now := 0.0
var enemy_contact := -1.0
var first_empty := -1.0
var max_caches_seen := {}
var startup := 0.0
var shop: Node
var pistol_start := false
var pistol_shots := 0
var bought_smg := false
var smg_shots := 0
var gate_bought := false
var gate_crossed := false
var gate_at := Vector3.ZERO
var gate_normal := Vector3.ZERO
var station := {}
var warning_windows := {}
var vaulting := {}
var landed := {}
var cache_case := false
var cache_candidate := 0
var cache_verified := false
var known_cache: Node3D
var errors: Array[String] = []
var path := PackedVector3Array()
var next_path := 0.0
var destination := Vector3.INF

func _ready() -> void:
	if AudioServer.get_driver_name() != "Dummy":
		get_tree().quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="): run_seed = int(a.get_slice("=", 1))
		if a.begins_with("--seconds="): duration = float(a.get_slice("=", 1))
		if a.begins_with("--shots="): out = a.get_slice("=", 1)
		if a == "--no-shop": shop_enabled = false
		if a == "--cache-case": cache_case = true
	if OS.get_cmdline_user_args().has("--qa-annex-captures"):
		if out.is_empty() or DisplayServer.get_name() == "headless":
			get_tree().quit(2)
			return
		await get_tree().process_frame
		var annex = load("res://tests/test_kiln_annex.gd").new()
		var issues: Array = await annex.play(get_tree(), _annex_frame)
		if pictures.size() != 16 or pictures.values().has(false):
			issues.append("Incomplete annex captures %s" % pictures)
		issues.append_array(errors)
		print("ANNEX PLAY ", "PASS" if issues.is_empty() else "FAIL", " ", issues)
		AudioDirector.quit_game(0 if issues.is_empty() else 1)
		return
	if cache_case:
		# Exercise the real key label in this process only. Never save a profile.
		var keys := Keybinds.get_bindings(&"weapon_pickup")
		if not keys.is_empty():
			for key in [KEY_J, KEY_U, KEY_K, KEY_L]:
				var code := "key:%d" % key
				if not keys.has(code) and Keybinds.bind(&"weapon_pickup", 0, code).ok:
					original_binding = keys[0]
					expected_binding = Keybinds.label(code)
					break
		if expected_binding.is_empty():
			errors.append("unable to remap weapon_pickup")
		# Search ordinary run seeds, never touch the live drop generator or tuning.
		var selector := RandomNumberGenerator.new()
		var found := false
		for candidate in range(run_seed, run_seed + 2048):
			selector.seed = hash([candidate, "supply"])
			if selector.randf() >= Wave.TUNE.max_ammo_chance and selector.randf() >= Wave.TUNE.max_ammo_chance and selector.randf() < Wave.TUNE.max_ammo_chance:
				run_seed = candidate
				found = true
				break
		if not found or not shop_enabled:
			push_error("Cache scenario requires a qualifying seed and shop access")
			get_tree().quit(2)
			return
		print("SURVIVAL selected natural cache seed=", run_seed)
	seed(run_seed)
	get_tree().set_meta(&"oms_survival", true)
	ArenaRun.begin(get_tree(), run_seed)
	var arena := preload("res://game/world/enemy_arena.tscn").instantiate() as EnemyArena
	add_child(arena)
	run = arena.rogue
	player = arena.get_node("Player")
	previous = player.global_position
	var source := Driver.new()
	source.drives_look = true
	source.think = _command
	player.input = source
	Events.shot_fired.connect(func(w):
		shots += 1
		if w.id == &"pistol": pistol_shots += 1
		if w.id == &"smg": smg_shots += 1)
	Events.ammo_changed.connect(_watch_refill)
	Events.killed.connect(func(who, _info):
		if who is Rifleman: kills += 1)
	Events.player_damaged.connect(func(_amount, _info): hits += 1)
	Events.player_died.connect(func(): _finish.call_deferred("death"))

func _watch_refill(_mag: int, _reserve: int) -> void:
	# Real pickup publishes ammo before retiring the nearby gold token.
	if not started or not is_instance_valid(run._max_ammo) or cache_verified: return
	if player.global_position.distance_to(run._max_ammo.global_position) > Wave.TUNE.perk_radius: return
	var states := player.weapon_holder.states
	if states.size() != 2: return
	var changed := false
	var partial := false
	var after := {}
	for s in states:
		if not ammo_before.has(s.def.id) or s.reserve != s.def.reserve_max: return
		var before: Vector2i = ammo_before[s.def.id]
		if before.x != s.mag: return
		partial = partial or s.mag < s.mag_cap()
		changed = changed or s.reserve > before.y
		after[s.def.id] = Vector2i(s.mag, s.reserve)
	if not partial or not changed: return
	cache_candidate = run._max_ammo.get_instance_id()
	print("SURVIVAL refill token=", cache_candidate, " before=", ammo_before, " after=", after)

func _observe_entries() -> void:
	if run._breach == null: return
	for w: Dictionary in run._breach.pending:
		if w.has("gate") and w.gate.warning: warning_windows[w.inside] = true
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e is Rifleman or e.is_dead(): continue
		var id := e.get_instance_id()
		if e.is_entering_window():
			if not vaulting.has(id) and warning_windows.has(e.home):
				vaulting[id] = e.global_position
		elif vaulting.has(id) and not landed.has(id):
			var start: Vector3 = vaulting[id]
			if start.distance_to(e.global_position) > 1.0 and e.global_position.distance_to(e.home) < 0.6:
				landed[id] = true

func _look() -> void:
	var eye := player.global_position + Vector3.UP * player.locomotion.eye_height
	var view := player.camera_rig.camera
	var space := player.get_world_3d().direct_space_state
	var best := INF
	var count := 0
	closest = INF
	target = null
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e is Rifleman or e.is_dead(): continue
		count += 1
		var chest: Vector3 = e.global_position + Vector3.UP * 1.18
		var d := eye.distance_to(chest)
		closest = minf(closest, d)
		if d >= best or not view.is_position_in_frustum(chest): continue
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, chest, 1)).is_empty(): continue
		best = d
		target = e
	peak = maxi(peak, count)
	if target != null and first_seen < 0: first_seen = elapsed
	pickup = null
	best = 14.0
	var supplies := get_tree().get_nodes_in_group(&"ammo_drop")
	if is_instance_valid(run._max_ammo):
		var cache := run._max_ammo
		var sight := cache.global_position + Vector3.UP * 0.55
		if view.is_position_in_frustum(sight) and space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, sight, 1)).is_empty():
			max_caches_seen[cache.get_instance_id()] = true
			known_cache = cache
			_picture("gold")
	for item in supplies:
		if not view.is_position_in_frustum(item.global_position): continue
		var d := eye.distance_to(item.global_position)
		if d < best and space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, item.global_position, 1)).is_empty():
			best = d
			pickup = item
	_choose_station()

func _choose_station() -> void:
	station = {}
	if not shop_enabled or not is_instance_valid(shop) or not shop.has_method("stations"): return
	for item: Dictionary in shop.stations():
		if not bought_smg:
			if item.get("id") != &"smg": continue
		elif not gate_bought:
			if not item.door or item.side != -1 or item.normal.z > -0.5: continue
		else:
			if not gate_crossed or player.weapon_holder.total_ammo() >= 30 or item.get("id") != &"smg": continue
		var offer: Dictionary = shop.quote(item.side, item.door)
		if not offer.is_empty() and offer.cost > 0 and offer.cost <= run.points:
			station = item
			return

func _command() -> InputCmd:
	var c := InputCmd.new()
	if not started: return c
	var dt := get_physics_process_delta_time()
	var rig := player.camera_rig
	var holder := player.weapon_holder
	var s := holder.state()
	if elapsed >= scan:
		scan = elapsed + 0.085
		_look()
	c.yaw = rig.yaw
	c.pitch = rig.pitch
	var forward := 0.28
	var side := 0.65 * sin(elapsed * 1.4)
	if is_instance_valid(target) and not target.is_dead():
		var aim := target.global_position - player.global_position + Vector3.UP * (1.22 - player.locomotion.eye_height)
		var yaw := atan2(-aim.x, -aim.z)
		var pitch := asin(aim.normalized().y)
		c.yaw = rotate_toward(c.yaw, yaw, dt * 4.0)
		c.pitch = move_toward(c.pitch, pitch, dt * 3.0)
		var range_m := aim.length()
		forward = clampf((range_m - 7.0) * 0.26, -0.85, 0.7)
		var lined := absf(angle_difference(c.yaw, yaw)) < 0.045 and absf(c.pitch - pitch) < 0.05
		c.set_held(InputCmd.B.ADS, range_m > 7.0)
		c.set_held(InputCmd.B.FIRE, lined and s.mag > 0 and not s.reloading and (s.def.auto or s.cooldown <= 0.0))
		c.set_held(InputCmd.B.KICK, range_m < 2.0)
	else:
		if run._alive > 0: unseen += dt
		c.pitch = move_toward(c.pitch, 0.0, dt * 2.0)
		if elapsed > 3.0: c.yaw += dt * 1.45
	if is_instance_valid(pickup) and closest > 3.0:
		var local := Basis(Vector3.UP, -c.yaw) * (pickup.global_position - player.global_position)
		c.move = Vector2(local.x, local.z).normalized()
	else:
		c.move = Vector2(side, -forward).limit_length()
	if s.mag == 0 and s.reserve == 0 and holder.total_ammo() > 0:
		c.set_held(InputCmd.B.SWAP_NEXT, true)
	elif not s.reloading and s.reserve > 0 and (s.mag == 0 or (run._alive == 0 and s.mag < s.mag_cap() and (not cache_case or cache_verified))):
		c.set_held(InputCmd.B.RELOAD, true)
	# Empty some reserve through an ordinary pistol reload before buying the SMG.
	if cache_case and not bought_smg and kills > 0 and s.reserve == s.def.reserve_max and s.mag < s.mag_cap():
		c.set_held(InputCmd.B.FIRE, false)
		c.set_held(InputCmd.B.RELOAD, not s.reloading)
	elif is_instance_valid(known_cache):
		_walk(c, known_cache.global_position)
		if known_cache.global_position.distance_to(player.global_position) < 3.0:
			c.set_held(InputCmd.B.FIRE, false)
			c.set_held(InputCmd.B.RELOAD, false)
	elif gate_bought and not gate_crossed:
		var goal := gate_at - gate_normal * 2.0
		var offset := player.global_position - gate_at
		if offset.dot(gate_normal) > 0.5 and absf(offset.x) > 0.65:
			goal = gate_at + gate_normal * 1.5
		_walk(c, goal, false)
	elif not station.is_empty() and (closest > 3.0 or holder.total_ammo() == 0):
		_visit_armory(c, dt)
	elif gate_crossed and not repaired and closest > 4.0:
		_repair(c, dt)
	if not c.held(InputCmd.B.PICKUP):
		interacting = ""
		held_time = 0.0
	return c

func _walk(c: InputCmd, goal: Vector3, use_nav := true) -> void:
	var pos := player.global_position
	var next := goal
	if use_nav and goal.distance_to(pos) > 3.0:
		var map := player.get_world_3d().navigation_map
		if (elapsed >= next_path or destination != goal) and NavigationServer3D.map_get_iteration_id(map) > 0:
			path = NavigationServer3D.map_get_path(map, pos, goal, true)
			destination = goal
			next_path = elapsed + 0.25
		for point in path:
			if point.distance_to(pos) > 0.8:
				next = point
				break
	var toward := Basis(Vector3.UP, -c.yaw) * (next - pos)
	c.move = Vector2(toward.x, toward.z).limit_length()

func _visit_armory(c: InputCmd, dt: float) -> void:
	var point: Vector3 = station.at
	var goal: Vector3 = point + station.normal * 1.6
	goal.y = 0.0
	var offer: Dictionary = shop.prompt()
	if offer.is_empty() or offer.name != shop.quote(station.side, station.door).get("name"):
		offer = {}
	_approach(c, dt, point, goal, offer, "gate" if station.door else "chalk")

func _repair(c: InputCmd, dt: float) -> void:
	var best := INF
	for window: Dictionary in run._breach.windows:
		var gate: Node3D = window.gate
		if gate.warning or gate.locked > 0 or gate.boards != 0: continue
		var distance := player.global_position.distance_to(gate.global_position)
		if distance < best:
			best = distance
			board = gate
	if best == INF: return
	var point := board.global_position + Vector3.UP * 0.84
	var goal := point + board.global_basis.z * 1.65
	goal.y = 0.0
	board_before = board.boards
	var offer: Dictionary = run._breach.prompt() if run._breach._active == board else {}
	_approach(c, dt, point, goal, offer, "repair")

func _approach(c: InputCmd, dt: float, point: Vector3, goal: Vector3, offer: Dictionary, label: String) -> void:
	var pos := player.global_position
	if pos.distance_to(goal) > 3.2 and is_instance_valid(target):
		_walk(c, goal)
		return
	var aim := point - pos - Vector3.UP * player.locomotion.eye_height
	var yaw := atan2(-aim.x, -aim.z)
	c.yaw = rotate_toward(player.camera_rig.yaw, yaw, dt * 5.0)
	c.pitch = move_toward(player.camera_rig.pitch, asin(aim.normalized().y), dt * 3.0)
	_walk(c, goal)
	c.buttons = 0
	c.set_held(InputCmd.B.SPRINT, aim.length() > 4.0)
	if offer.is_empty() or aim.length() >= 2.65 or absf(angle_difference(c.yaw, yaw)) >= 0.15: return
	if offer.binding != Keybinds.prompt(&"weapon_pickup") or (not expected_binding.is_empty() and offer.binding != expected_binding):
		if not errors.has("interaction binding mismatch"): errors.append("interaction binding mismatch")
		return
	if interacting != "" and (interacting != label or (offer.hold == 0.0 and held_time > dt * 3)): return
	if interacting == "":
		print("SURVIVAL hold=", label, " binding=", offer.binding, " t=", elapsed)
	interacting = label
	held_time += dt
	c.set_held(InputCmd.B.PICKUP, true)
	if offer.hold >= 0.35: _picture(label)

func _purchased(item: String, cost: int, ok: bool, door: bool) -> void:
	if ok:
		if held_time + 0.0001 < shop.HOLD_TIME: errors.append("purchase before hold completed")
		purchases += 1
		if door:
			if gate_bought or station.is_empty() or not station.door:
				errors.append("wrong or duplicate door purchase")
			else:
				gate_at = station.at
				gate_normal = station.normal
				gate_bought = true
		elif not bought_smg:
			for s in player.weapon_holder.states:
				if s.def.id == &"smg":
					bought_smg = s.mag == s.mag_cap() and s.reserve == s.def.reserve_max
			if not bought_smg: errors.append("SMG purchase missing full magazine and reserve")
		station = {}
	print("PURCHASE t=%.1f item=%s cost=%d success=%s door=%s" % [elapsed, item.replace("\n"," "), cost, ok, door])

func _physics_process(dt: float) -> void:
	if finished or not is_instance_valid(player): return
	if not started:
		if run.room_id == &"":
			startup += dt
			if startup > 5.0:
				_finish("startup_failed")
			return
		previous = player.global_position
		var holder := player.weapon_holder
		var initial := holder.state()
		pistol_start = holder.states.size() == 1 and initial.def.id == &"pistol" and initial.mag == 12 and initial.reserve == 36
		shop = get_tree().get_first_node_in_group(&"survival_shop")
		if shop != null and shop.has_signal(&"purchase"):
			shop.connect(&"purchase", _purchased)
		started = true
	elapsed += dt
	ammo_before.clear()
	for s in player.weapon_holder.states:
		ammo_before[s.def.id] = Vector2i(s.mag, s.reserve)
	if not repaired and board_before >= 0 and is_instance_valid(board) and board.boards > board_before:
		repaired = true
		print("SURVIVAL repaired boards=", board.boards, " held=", held_time, " t=", elapsed)
		if held_time + 0.0001 < Wave.TUNE.repair_seconds: errors.append("repair before hold completed")
		_picture("board")
	_observe_entries()
	if gate_bought and not gate_crossed:
		var offset := player.global_position - gate_at
		if offset.dot(gate_normal) < -0.8 and absf(offset.x) < 1.5:
			gate_crossed = true
			print("SURVIVAL crossed paid gate t=", elapsed)
	if cache_candidate != 0 and not is_instance_valid(run._max_ammo) and run._notice.begins_with("MAX AMMO") and run._notice.contains("RESERVES"):
		cache_verified = true
		print("SURVIVAL MAX AMMO both reserves full, magazines unchanged t=", elapsed)
		_picture("max_ammo")
	cache_candidate = 0
	walk += previous.distance_to(player.global_position)
	previous = player.global_position
	if player.weapon_holder.total_ammo() == 0:
		if first_empty < 0: first_empty = elapsed
		dry += dt
		empty_now += dt
		empty_longest = maxf(empty_longest, empty_now)
	else:
		empty_now = 0.0
	if hits > 0 and enemy_contact < 0: enemy_contact = elapsed
	if elapsed >= next_report or last_wave != run.wave:
		_report("tick")
		last_wave = run.wave
		next_report = elapsed + 5.0
	if elapsed >= next_frame and out != "" and DisplayServer.get_name() != "headless":
		next_frame += 6.0
		_capture("%03d" % int(elapsed))
	if elapsed >= duration: _finish("timeout")

func _annex_frame(label: String) -> void:
	pictures[label] = false
	await _capture(label)

func _picture(label: String) -> void:
	if out.is_empty() or DisplayServer.get_name() == "headless" or pictures.has(label): return
	pictures[label] = false
	_capture(label)

func _capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	var directory := ProjectSettings.globalize_path(out)
	DirAccess.make_dir_recursive_absolute(directory)
	var image := get_viewport().get_texture().get_image()
	if image.save_jpg(directory.path_join("survival_%s.jpg" % label), 0.9) != OK:
		errors.append("frame capture failed")
		push_error("Survival screenshot failed")
	elif pictures.has(label):
		pictures[label] = true
		print("SURVIVAL frame=", label, " t=", elapsed)

func _report(reason: String) -> void:
	print("SURVIVAL ", reason, " t=%.1f seed=%d room=%s wave=%d alive=%d peak=%d kills=%d points=%d hp=%.0f hits=%d shots=%d ammo=%d dry=%.1f first=%.1f unseen=%.1f walk=%.1f near=%.1f pos=%s" % [
		elapsed, run_seed, run.room_id, run.wave, run._alive, peak, kills, run.points,
		player.health.damageable.health, hits, shots, player.weapon_holder.total_ammo(), dry,
		first_seen, unseen, walk, closest, player.global_position.snapped(Vector3.ONE * 0.1)])

func _finish(reason: String) -> void:
	if finished: return
	finished = true
	Input.action_release(&"weapon_pickup")
	if not original_binding.is_empty():
		Keybinds.bind(&"weapon_pickup", 0, original_binding)
	_report(reason)
	print("SURVIVAL detail purchases=%d longest_empty=%.2f first_damage=%.2f first_empty=%.2f caches_seen=%d" % [purchases, empty_longest, enemy_contact, first_empty, max_caches_seen.size()])
	print("SURVIVAL checks pistol=", pistol_start, " pistol_shots=", pistol_shots, " windows=", warning_windows.size(), " landed=", landed.size(), " smg_full=", bought_smg, " smg_shots=", smg_shots, " door=", gate_crossed, " cache=", cache_verified, " errors=", errors)
	var passed := run.survival and pistol_start and pistol_shots > 0 and kills > 0 and walk > 2.0 and errors.is_empty()
	if duration >= 60.0:
		passed = passed and run.wave >= 2 and warning_windows.size() >= 2 and not landed.is_empty()
		if shop_enabled:
			passed = passed and bought_smg and smg_shots > 0 and gate_crossed and repaired
			if not out.is_empty():
				for label in ["chalk", "gate", "repair", "board"]:
					if not pictures.get(label, false): passed = false
	if cache_case: passed = passed and cache_verified
	if cache_case and not out.is_empty(): passed = passed and pictures.get("max_ammo", false)
	print("SURVIVAL repair=", repaired, " frames=", pictures)
	print("SURVIVAL PLAY ", "PASS" if passed else "FAIL")
	AudioDirector.quit_game(0 if passed else 1)

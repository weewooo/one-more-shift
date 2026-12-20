extends Node
## Real loopback signaling and WebRTC. The host positions actors for the
## fixtures. Commands, target hits, rewards and state changes use game code.
const Shared := preload("res://game/net/shared_mode.gd")
const Route := preload("res://game/world/coop_route.gd")
const Editor := preload("res://game/ui/route_editor.gd")
const Course := preload("res://game/world/editor/course_data.gd")
const CUSTOM := {"rooms": ["switchyard", "garage_deck", "pumphouse"], "seed": 42}
var mode := ""
var role := ""
var key_path := ""
var host := false
var game: Node
var finished := false
var started := false
var event_seen := false
var complete := false
var selected := -1
var parked := false
var board_hash := ""
var original_room := ""
var draft_seen := false
var expected_ranks := [0, 0]

class Driver extends InputSource:
	var fire := false
	var aim := Vector3.ZERO
	var actor: Player
	var slot := 0

	func sample(tick: int) -> InputCmd:
		var c := InputCmd.new()
		c.seq = tick
		c.slot = slot
		slot = 0
		if fire:
			var eye := actor.global_position + Vector3.UP * actor.locomotion.eye_height
			var dir := (aim - eye).normalized()
			c.yaw = atan2(-dir.x, -dir.z)
			c.pitch = asin(clampf(dir.y, -1.0, 1.0))
			c.buttons = InputCmd.B.FIRE
			c.edges = c.buttons
			fire = false
		return c

var driver := Driver.new()

func _ready() -> void:
	await get_tree().process_frame
	get_tree().current_scene = null
	var args := OS.get_cmdline_user_args()
	if not OS.has_feature("editor") or DisplayServer.get_name() != "headless" or AudioServer.get_driver_name() != "Dummy" or not args.has("--oms-local-lobby") or args.size() < 4:
		_finish(false, "requires local integrated runner")
		return
	role = args[0]
	mode = args[1]
	key_path = args[2]
	host = role == "host"
	var profile := OS.get_environment("APPDATA").replace("\\", "/")
	if role not in ["host", "client"] or mode not in Net.SHARED or key_path.replace("\\","/") != profile.get_base_dir().path_join("key") or profile.get_file() != role:
		_finish(false, "invalid fixture arguments")
		return
	if FileAccess.file_exists(Editor.PATH) or FileAccess.file_exists(Course.PATH) or FileAccess.file_exists(RunRecords.PATH):
		_finish(false, "require an empty test profile")
		return
	if mode == "arena":
		var rec := RunRecords.new_records()
		rec.arena_room = ArenaUnlock.ROOMS_NEEDED
		if RunRecords.save_records(rec) != OK or not ArenaUnlock.is_arena_unlocked():
			_finish(false, "arena profile")
			return
	board_hash = _board()
	Net.ended.connect(func(_reason: String): _finish(host and complete, "disconnect"))
	Net.set_display_name("QA " + role)
	if host:
		if not _validate_editor():
			_finish(false, "editor refusal or canonicalization")
			return
		Net.lobby_ready.connect(_invite)
		Net.peer_left.connect(func(_id: int, _reason: String): _finish.call_deferred(complete, "guest departure"))
		if Net.host_mode(mode, Shared.host_data(mode)) != OK:
			_finish(false, "host")
			return
	elif Net.join_online(FileAccess.get_file_as_string(key_path)) != OK:
		_finish(false, "join")
		return
	await get_tree().create_timer(45).timeout
	_finish(false, "checkpoint timeout")

func _board() -> String:
	return FileAccess.get_sha256(RunRecords.PATH) if FileAccess.file_exists(RunRecords.PATH) else "absent"

func _invite(code: String) -> void:
	var file := FileAccess.open(key_path + ".part", FileAccess.WRITE)
	if not file or code.length() != 6:
		_finish(false, "invitation unavailable")
		return
	file.store_string(code)
	file.close()
	if DirAccess.rename_absolute(key_path + ".part", key_path) != OK:
		_finish(false, "invitation handoff")

func _course_data() -> Dictionary:
	var cells := Course.example()
	# An extra target distinguishes the host's map from the editor default.
	cells[5 * Course.WIDTH + 6] = Course.Tile.TARGET
	return {"schema": 1, "cells": cells}

func _validate_editor() -> bool:
	if mode not in ["custom", "course"]: return true
	var good := _course_data() if mode == "course" else CUSTOM.duplicate(true)
	var extra := good.duplicate(true)
	extra.path = "unused"
	var invalid := good.duplicate(true)
	if mode == "course":
		invalid.cells[invalid.cells.find(Course.Tile.FINISH)] = Course.Tile.VOID
	else:
		invalid.rooms[1] = "not_a_room"
	for bad: Dictionary in [invalid, extra]:
		if not Shared.sanitize(mode, bad).is_empty() or Net.host_mode(mode, bad) != ERR_INVALID_DATA or Net.active:
			return false
	print("SHARED refusal ", mode)
	if mode == "course":
		if Course.save_map(good) != OK: return false
	else:
		var saved := good.duplicate(true)
		saved.schema = 1
		if Editor._save(saved) != OK: return false
	return Shared.host_data(mode) == good

func _check_payload() -> bool:
	if Net.session.world_key != mode or not Net.in_session() or not Net.endless_coop or Net.slots.size() != 2:
		return false
	if not host and (FileAccess.file_exists(Course.PATH) or FileAccess.file_exists(Editor.PATH)):
		return false
	match mode:
		"course": return Net.mode_data == _course_data()
		"custom": return Net.mode_data == CUSTOM and Net.session.seed == CUSTOM.seed
		"daily":
			return Net.mode_data.has("key") and Net.mode_data == Shared.sanitize(mode, Net.mode_data) and Net.session.seed == DailySeed.seed_for(Net.mode_data.key)
	return Net.mode_data.is_empty()

func _floor() -> String:
	var floor_node: Node = game._room.get_node_or_null("CoopRoom")
	if not floor_node: return ""
	if mode == "course":
		return "course" if floor_node.cells == _course_data().cells and game.route.targets.size() == 2 else ""
	var id := str(game.route.id)
	if id != str(floor_node.chunk_id): return ""
	if mode in ["push","daily","custom"]:
		if id != String(Route.room_id(Net.session.seed, game.wave, game.branch, mode, Net.mode_data)): return ""
		if mode == "custom" and id != CUSTOM.rooms[game.wave-1]: return ""
	return id

func _place(actor: Node3D, at: Vector3) -> void:
	actor.reset_traversal()
	actor.velocity = Vector3.ZERO
	actor.global_position = at + Vector3.UP * 0.1
	actor.reset_physics_interpolation()

func _approach(post: Vector3) -> bool:
	var space := driver.actor.get_world_3d().direct_space_state
	for i in 12:
		var p := post + Vector3.BACK.rotated(Vector3.UP, PI * i / 6.0) * 1.8
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP, p + Vector3.DOWN, 1))
		if hit.is_empty() or hit.normal.y < 0.8: continue
		var ray := PhysicsRayQueryParameters3D.create(hit.position + Vector3.UP * 1.6, post + Vector3.UP * 1.25, 1)
		ray.hit_from_inside = true
		if space.intersect_ray(ray).is_empty():
			_place(driver.actor, hit.position)
			return true
	return false

func _course_step() -> void:
	if game.winner == 0:
		_checkpoint(game.target_mask == 3, "targets=%d finish=joint" % game.target_mask)
		return
	if not host: return
	for j in game.route.targets.size():
		if game.target_mask & (1 << j): continue
		var target: Vector3 = game.route.targets[j]
		if j != selected:
			_place(driver.actor, target + Vector3(-3.2, -1.45, 3.2))
			selected = j
			return
		driver.aim = target
		driver.fire = Net.tick % 12 == 0
		return
	_park(game.route.exit)

func _park(point: Vector3) -> void:
	if parked: return
	parked = true
	for i in 2:
		_place(game.players[i], point + Vector3.RIGHT * (i - 0.5))

func _draft() -> void:
	# Pick different card slots. The guest waits until the host's decision
	# arrives. A timeout defaulting both peers to card one cannot pass.
	var first: int = game.cards(Net.session.seed, 1, 0, 0)[1]
	var second: int = game.cards(Net.session.seed, 1, 1, 0)[0]
	if Net.tick >= game.deadline - Wire.TICK_RATE:
		_finish(false, "arena choice timeout")
		return
	if game.choices[0] == 0:
		if host and Net.tick % 8 == 0: driver.slot = 2
		return
	if game.choices[0] != first + 1:
		_finish(false, "host reward diverged")
		return
	if not draft_seen:
		draft_seen = true
		expected_ranks[0] = (1 << (first * 2)) if first < 4 else 0
		expected_ranks[1] = (1 << (second * 2)) if second < 4 else 0
		print("SHARED draft arena host=", first, " guest=", second)
	if not host and driver.actor.tick % 8 == 0: driver.slot = 1

func _combat_step() -> void:
	if game.wave == 2:
		var room := _floor()
		var ok: bool = room != "" and game.score[0] + game.score[1] == 2
		if mode == "arena":
			ok = ok and draft_seen and game.deadline == 0 and game.choices == [0, 0] and game.ranks == expected_ranks and game.team_points == 450
		else:
			ok = ok and room != original_room and game.branch == 0 and game.team_points >= 200 and game.push.scorer.halls == 2
		_checkpoint(ok, "room=%s wave=2 score=%s team=%d" % [room, game.score, game.team_points])
		return
	if mode == "arena" and game.deadline > 0:
		_draft()
		return
	if not host: return
	for j in game.enemies.size():
		if game.enemies[j] <= 0: continue
		var post: Vector3 = game.posts[j]
		if selected != j or Net.tick % 90 == 0:
			if _approach(post): selected = j
			return
		driver.aim = post + Vector3.UP * 1.25
		driver.fire = Net.tick % 12 == 0
		return
	if mode != "arena": _park(game.route.exit)

func _physics_process(_dt: float) -> void:
	if finished or complete or not Net.in_session() or not is_instance_valid(Net.match_game): return
	game = Net.match_game
	if game.wave == 0 or game.route.is_empty(): return
	if not started:
		original_room = _floor()
		if original_room.is_empty() or not _check_payload() or game.wave != 1 or game.winner >= 0 or game.ready_at <= 0:
			_finish(false, "initial state")
			return
		started = true
		driver.actor = Net.local
		driver.drives_look = true
		if host: Net.local.input = driver
		else: Net.player_net.source.set_inner(driver)
		print("SHARED init ", mode, " room=", original_room, " seed=", Net.session.seed,
				" payload=", JSON.stringify(Net.mode_data).sha256_text(), " ready=", game.ready_at)
	if not event_seen:
		if game.ammo[1] == game.GUN.mag_size - 1:
			event_seen = true
			print("SHARED event ", mode, " guest_ammo=", game.ammo[1])
		elif not host and Net.tick >= game.ready_at + 36 and driver.actor.tick % 24 == 0:
			driver.aim = driver.actor.global_position + Vector3(0, 10, -1)
			driver.fire = true
		return
	if mode == "course": _course_step()
	else: _combat_step()

func _checkpoint(ok: bool, detail: String) -> void:
	if not ok or not _check_payload() or not DailySeed.active(get_tree()).is_empty() or _board() != board_hash:
		_finish(false, "checkpoint or solo profile")
		return
	complete = true
	print("SHARED checkpoint ", mode, " ", detail)
	if not host:
		await get_tree().create_timer(0.5).timeout
		_finish(true, "checkpoint")

func _finish(ok: bool, reason: String) -> void:
	if finished: return
	finished = true
	if Net.active: Net.shutdown()
	if ok and not Net.active and _board() == board_hash:
		print("SHARED OK ", mode, " ", role)
	else:
		ok = false
		print("SHARED FAIL ", mode, " ", role, " ", reason)
	AudioDirector.quit_game(int(not ok))

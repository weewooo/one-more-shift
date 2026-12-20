extends "res://game/net/duel.gd"
## Two-player defense drill. Only the host chooses targets, fires and awards kills.
## Fixed firing positions let both peers render the same cover without position traffic.
const POSTS := [Vector3(-4, 0, 3), Vector3(5, 0, -5), Vector3(0, 0, -7), Vector3(7, 0, 1)]
const WAVES := 3
const KILLS := 9
const GUARD_HP := 100
const REVIVE := 6 * Wire.TICK_RATE
const AIM := 80
const STATE_BYTES := 68
var posts: Array = POSTS.duplicate()
var route := {}
var _exit_marker: Label3D
enum Action { TRACK = 6, DAMAGE, REVIVE_PLAYER }
var wave := 0
var enemies := [0, 0, 0, 0]
var _marked := [2, 2, 2, 2] # 2 means no target
var _shoot_at := [0, 0, 0, 0]
var _revive_at := [0, 0]
var _guards: Array[Node3D] = []
var _markers: Array[Label3D] = []
var _sequence := 0
var _source := 0

func start(network: Node) -> void:
	super.start(network)
	for pos: Vector3 in POSTS:
		var guard := RemotePlayer.make_body(Color("f34130"))
		guard.visible = false
		add_child(guard)
		guard.global_position = pos
		_guards.append(guard)
		var marker := Label3D.new()
		marker.position.y = 2.2
		marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		marker.modulate = Color("ff7968")
		marker.font_size = 48
		marker.outline_size = 12
		guard.add_child(marker)
		_markers.append(marker)

func _stage() -> void:
	var builder := load("res://game/world/coop_route.gd") as GDScript
	route = builder.build(_room, net.session.seed, wave)
	if route.is_empty():
		net.call_deferred("_end", "Could not load the next co-op room.")
		return
	posts = route.posts
	for j in posts.size():
		_guards[j].global_position = posts[j]
		_guards[j].reset_physics_interpolation()
	if not is_instance_valid(_exit_marker):
		_exit_marker = Label3D.new()
		_exit_marker.text = "REGROUP  /  NEXT HALL"
		_exit_marker.modulate = Color("8affe4")
		_exit_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_exit_marker.pixel_size = 0.012
		add_child(_exit_marker)
	_exit_marker.global_position = route.exit + Vector3.UP * 1.8
	_exit_marker.visible = false

func _at_exit() -> bool:
	for p in players:
		if not is_instance_valid(p) or p.global_position.distance_to(route.exit) > 3.75:
			return false
	return true

func _begin_wave(now: int) -> void:
	wave += 1
	_round(now)
	_revive_at.fill(0)
	for j in posts.size():
		enemies[j] = GUARD_HP if j <= wave else 0
		_marked[j] = 2
		_shoot_at[j] = ready_at + 20 + j * 36
	_send(Event.START, 0)

func _respawn(i: int) -> void:
	var p := players[i]
	if not is_instance_valid(p):
		return
	p.reset_traversal()
	p.velocity = Vector3.ZERO
	p.global_position = Vector3(-1.5 if i == 0 else 1.5, 0.1, 15)
	if not route.is_empty():
		p.global_position = route.spawn + Vector3.RIGHT * (-0.7 if i == 0 else 0.7)
	p.camera_rig.net_offset = Vector3.ZERO
	p.camera_rig.sync_aim(p.global_position + Vector3.UP * p.locomotion.eye_height, 0.0, 0.0)
	p.reset_physics_interpolation()
	if mine == 1 and net.player_net != null:
		net.player_net.hist.clear()
		net.player_net.latest = null

func _spawn() -> void:
	for i in 2:
		_respawn(i)

func command(player: Node, cmd: InputCmd) -> void:
	if mine != 0 or winner >= 0 or not net.is_host():
		return
	var i := players.find(player)
	if i < 0 or not is_instance_valid(players[1-i]):
		return
	var now: int = net.tick
	if wave == 0:
		if i == 1:
			_begin_wave(now)
		return
	if i == 0 and now >= ready_at:
		_update_guards(now)
	if hp[i] <= 0 or winner >= 0:
		return
	if reload_at[i] > 0 and now >= reload_at[i]:
		ammo[i] = GUN.mag_size
		reload_at[i] = 0
		_send(Event.LOADED, i)
	var event := _trigger(i, cmd, now)
	if event == Event.FIRE:
		var j := _trace(player, cmd)
		if j >= 0:
			_source = j
			enemies[j] = maxi(0, enemies[j] - int(GUN.damage))
			event = Event.HIT
			if enemies[j] == 0:
				score[i] += 1
				event = Event.POINT
				if enemies.max() == 0 and wave == WAVES and not net.endless_coop:
					winner = 0
	if event >= 0:
		_send(event, i)
	if enemies.max() == 0 and winner < 0 and (not net.endless_coop or (hp.min() > 0 and _at_exit())):
		_begin_wave(now)

func _clear(origin: Vector3, end: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(origin, end, 1)
	ray.hit_from_inside = true
	return players[0].get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _trace(player: Node, cmd: InputCmd) -> int:
	var origin: Vector3 = player.global_position + Vector3.UP * player.locomotion.eye_height
	var dir := -Basis.from_euler(Vector3(cmd.pitch, cmd.yaw, 0.0)).z
	var distance := 80.0
	var nearest := -1
	for j in posts.size():
		if enemies[j] <= 0:
			continue
		var box := AABB(posts[j] - Vector3(0.35, 0, 0.35), Vector3(0.7, 1.88, 0.7))
		var hit: Variant = box.intersects_segment(origin, origin + dir * distance)
		if hit != null and _clear(origin, hit):
			distance = origin.distance_to(hit)
			nearest = j
	return nearest

func _update_guards(now: int) -> void:
	for i in 2:
		if hp[i] == 0 and now >= _revive_at[i]:
			hp[i] = HP
			ammo[i] = GUN.mag_size
			reload_at[i] = 0
			_revive_at[i] = 0
			_send(Action.REVIVE_PLAYER, i)
	for j in posts.size():
		if enemies[j] == 0 or now < _shoot_at[j]:
			continue
		var muzzle: Vector3 = posts[j] + Vector3.UP * 1.45
		var target: int = _marked[j]
		_source = j
		if target == 2:
			# Announce aim before shooting. Breaking line of sight cancels the shot.
			var best := INF
			for i in 2:
				var pos := _bounds(players[i]).get_center()
				var d := muzzle.distance_squared_to(pos)
				if hp[i] > 0 and d < best and _clear(muzzle, pos):
					target = i
					best = d
			if target == 2:
				_shoot_at[j] = now + 24
				continue
			_marked[j] = target
			_shoot_at[j] = now + AIM
			_send(Action.TRACK, target)
		else:
			_marked[j] = 2
			_shoot_at[j] = now + maxi(65, 155 - wave * 15)
			if hp[target] > 0 and _clear(muzzle, _bounds(players[target]).get_center()):
				hp[target] = maxi(0, hp[target] - 15)
				if hp[target] == 0:
					_revive_at[target] = now + REVIVE
					if hp[1-target] == 0:
						winner = 1
				_send(Action.DAMAGE, target)
				if winner >= 0:
					return
			else:
				_send(Action.TRACK, target)

func _send(event: int, actor: int) -> void:
	_sequence += 1
	var w := Wire.Writer.new().u32(_sequence).u8(event).u8(actor).u32(wave).u8(winner + 1).u32(ready_at).u8(_source)
	for i in 2:
		w.u32(score[i]).u8(hp[i]).u8(ammo[i]).u32(reload_at[i]).u32(_revive_at[i])
	for j in posts.size():
		w.u8(enemies[j]).u8(_marked[j]).u32(_shoot_at[j])
	assert(w.size() == STATE_BYTES)
	state_ready.emit(w.data())
	_present(event, actor)

func receive(data: PackedByteArray) -> void:
	if mine != 1 or data.size() != STATE_BYTES or winner >= 0:
		return
	var r := Wire.Reader.new(data)
	var seq := r.u32()
	var event := r.u8()
	var actor := r.u8()
	var current := r.u32()
	var outcome := r.u8() - 1
	var ready_tick := r.u32()
	var source := r.u8()
	if seq <= _sequence or event > Action.REVIVE_PLAYER or actor > 1 or current < 1 or (not net.endless_coop and current > WAVES) or current < wave or current > wave + 1 or (current != wave and event != Event.START) or outcome > 1 or source >= posts.size():
		return
	for k in [16, 30]:
		if data.decode_u32(k) > (current * 4 if net.endless_coop else KILLS) or data[k+4] > HP or data[k+5] > GUN.mag_size:
			return
	for k in range(44, STATE_BYTES, 6):
		if data[k] > GUARD_HP or data[k+1] > 2:
			return
	_sequence = seq
	wave = current
	winner = outcome
	ready_at = ready_tick
	_source = source
	for i in 2:
		score[i] = r.u32()
		hp[i] = r.u8()
		ammo[i] = r.u8()
		reload_at[i] = r.u32()
		_revive_at[i] = r.u32()
	for j in posts.size():
		enemies[j] = r.u8()
		_marked[j] = r.u8()
		_shoot_at[j] = r.u32()
	_present(event, actor)

func _present(event: int, actor: int) -> void:
	if event == Event.START and net.endless_coop:
		_stage()
		if route.is_empty():
			return
	if is_instance_valid(_exit_marker):
		_exit_marker.visible = enemies.max() == 0
	# A kill in co-op does not reset both players like a duel point.
	super._present(Event.HIT if event == Event.POINT else event, actor)
	for j in posts.size():
		_guards[j].visible = enemies[j] > 0
	for slot: NetSlot in net.slots.values():
		if slot.is_local:
			continue
		var body: Node3D = slot.sim.body if mine == 0 else slot.remote.body
		if is_instance_valid(body):
			var tag := body.get_node_or_null("NameTag") as Label3D
			if tag != null:
				tag.text = slot.name + ("  ·  DOWN" if hp[1-mine] == 0 else "")
				tag.modulate = Color("ff9966") if hp[1-mine] == 0 else Color("85e4e6")
	if event == Action.REVIVE_PLAYER:
		_respawn(actor)
	if event == Action.DAMAGE:
		Sfx.play_at(_guards[_source], _guards[_source].global_position + Vector3.UP * 1.45, &"enemy_shot", &"", 0.04, -7.0)
	if event in [Event.HIT, Event.POINT, Action.DAMAGE]:
		_hit_until = Time.get_ticks_msec() + 550
		if event == Action.DAMAGE:
			_feedback = "HIT TAKEN" if actor == mine else "PARTNER HIT"
		else:
			_feedback = "ELIMINATED" if event == Event.POINT else "HIT"
			if actor != mine:
				_feedback = "PARTNER  " + _feedback

func _process(dt: float) -> void:
	if not is_instance_valid(players[mine]) or not is_instance_valid(_view):
		return
	super._process(dt)
	var remote: Node3D = players[1-mine]
	if mine == 1:
		for slot: NetSlot in net.slots.values():
			if not slot.is_local:
				remote = slot.remote
	var remaining := 0
	for j in _guards.size():
		if enemies[j] <= 0:
			continue
		remaining += 1
		var aiming: bool = _marked[j] < 2
		var target: Node3D = players[mine] if _marked[j] == mine else remote
		if is_instance_valid(target):
			var dir := target.global_position - _guards[j].global_position
			_guards[j].rotation.y = atan2(-dir.x, -dir.z)
		_markers[j].text = ("!  " if aiming else "") + str(enemies[j])
	var note := "PARTNER  %d HP" % hp[1-mine]
	if reload_at[mine] > net.tick:
		note = "RELOADING"
	if Time.get_ticks_msec() < _hit_until:
		note = _feedback
	if ready_at == 0:
		note = "WAITING FOR PARTNER"
	elif net.tick < ready_at:
		note = "READY  %d" % ceili((ready_at - net.tick) / float(Wire.TICK_RATE))
	elif hp[mine] == 0:
		note = "RESPAWN  %d" % maxi(0, ceili((_revive_at[mine] - net.tick) / float(Wire.TICK_RATE)))
	if winner >= 0:
		note = ("VICTORY" if winner == 0 else "DEFEAT") + "   ·   ESC TO LEAVE"
	_view.visible = hp[mine] > 0
	_label.text = "WAVE  %d / %d    ·    %d LEFT    ·    %d KILLS\n%s" % [wave, WAVES, remaining, score[0]+score[1], note]

	if net.endless_coop and not route.is_empty():
		if remaining == 0:
			note = "REGROUP AT EXIT   ·   %d m" % roundi(players[mine].global_position.distance_to(route.exit))
		_label.text = "HALL %d   /   %s    ·    %d LEFT    ·    %d KILLS\n%s" % [wave, String(route.id).replace("_", " ").to_upper(), remaining, score[0]+score[1], note]

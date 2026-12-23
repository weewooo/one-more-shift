extends Node
## First to five. Only the host consumes fire commands and computes damage.
## Indices are stable across peers: zero is the host, one is the challenger.
signal state_ready(data: PackedByteArray)

const GUN := preload("res://game/data/weapons/revolver.tres")
const TARGET := 5
const READY := 2 * Wire.TICK_RATE
const HP := 100
const MAX_REWIND := 24  # 200 ms at 120 Hz
var _poses: Array[AABB] = []
var _pose_ticks := PackedInt64Array()
enum Event { START, FIRE, HIT, POINT, RELOAD, LOADED, OUTSIDE, RETURNED, FORFEIT }
const Boundary := preload("res://game/data/duel_tuning.gd")
var boundary_at := [0, 0]

var net: Node
var mine := 0
var players: Array[Node] = [null, null]
var score := [0, 0]
var hp := [HP, HP]
var ammo := [GUN.mag_size, GUN.mag_size]
var reload_at := [0, 0]
var next_fire := [0, 0]
var ready_at := 0
var winner := -1
var rematch_ready := false
var rival_ready := false
var _label: Label
var _view: Node
var _disabled := {}
var _parked := {}
var _room: Node
var _pull: Callable
var _events: Node
var _hit_until := 0
var _feedback := ""
var _hit_fx := preload("res://game/net/net_hit_fx.gd").new()

func start(network: Node) -> void:
	net = network
	mine = 0 if net.is_host() else 1
	players[mine] = net.local
	if mine == 0:
		for slot in net.slots.values():
			if not slot.is_local:
				players[1] = slot.player
	if mine == 0 and is_instance_valid(players[1]):
		players[1].grapple.pull_target = Callable()   # same rule on both sides: the rope takes walls, never bodies
	_events = get_node("/root/Events")
	var local := players[mine]
	for node in [local.weapon_holder, local.grenade, local.kick, local.lash, local.health]:
		_disabled[node] = node.process_mode
		node.process_mode = Node.PROCESS_MODE_DISABLED
	_pull = local.grapple.pull_target
	local.grapple.pull_target = Callable()
	# Stock shots and weapon swaps stay disabled. Render only the fixed duel revolver.
	local.weapon_holder.view.visible = false
	_view = local.weapon_holder._make_view(GUN, true)
	_view.process_mode = Node.PROCESS_MODE_PAUSABLE
	_events.weapon_changed.emit(GUN)
	_events.loadout_changed.emit(GUN, null)
	var room := net.world.get_node_or_null("TestRoom") as Node
	if room != null:
		_room = room
		room.set_physics_process(false)
		for child in room.get_children():
			if net.cooperative and child.name == &"SpikeWall":
				continue             # stateless, both sides can keep it
			if child.name.begins_with("Dummy") or child.name.begins_with("Barrel") or child.name.begins_with("Crate") or child.name in [&"SpikeWall", &"TrainingRange"]:
				_park(child)
	for group in [&"ammo_drop", &"health_drop", &"weapon_drop"]:
		for item in get_tree().get_nodes_in_group(group):
			_park(item)
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	_label = UiStyle.label("", false, 24)
	layer.add_child(_label)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_label.offset_top = 18
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_constant_override("outline_size", 6)
	_label.add_theme_color_override("font_outline_color", UiStyle.INK)
	if net.deathmatch:
		_draw_boundary()
	if mine == 0:
		_poses.resize(MAX_REWIND + 1)
		_pose_ticks.resize(_poses.size())

func _draw_boundary() -> void:
	# Match the regulation volume on every duel layout. No gameplay collision.
	var strip := BoxMesh.new()
	strip.size = Vector3(Boundary.HALF_WIDTH * 2.0 - Boundary.STRIPE, 0.012, Boundary.STRIPE)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("ffc44d")
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	strip.material = paint
	for i in 4:
		var line := MeshInstance3D.new()
		line.mesh = strip
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		line.rotation.y = PI * i / 2.0
		line.position = line.basis.z * Boundary.HALF_WIDTH + Vector3.UP * 0.028
		add_child(line)

func _park(item: Node) -> void:
	_parked[item] = item.get_parent()
	item.get_parent().remove_child(item)

func _exit_tree() -> void:
	if is_instance_valid(_room):
		_room.set_physics_process(true)
	for item in _parked:
		if is_instance_valid(_parked[item]) and _parked[item].is_inside_tree():
			_parked[item].add_child(item)
		else:
			item.free()
	for node in _disabled:
		if is_instance_valid(node):
			node.process_mode = _disabled[node]
	if is_instance_valid(_view):
		_view.queue_free()
	var p := players[mine]
	if is_instance_valid(p) and p.is_inside_tree() and is_instance_valid(p.weapon_holder):
		p.grapple.pull_target = _pull
		p.weapon_holder.view.visible = true
		p.weapon_holder._announce()
		p.weapon_holder._publish_ammo()
		p.health._publish()

func _round(now: int) -> void:
	_pose_ticks.fill(-1)
	ready_at = now + READY
	hp.fill(HP)
	ammo.fill(GUN.mag_size)
	reload_at.fill(0)
	boundary_at.fill(0)
	next_fire.fill(ready_at)

func _spawn() -> void:
	for i in 2:
		var p := players[i]
		if not is_instance_valid(p):
			continue
		p.reset_traversal()
		p.velocity = Vector3.ZERO
		p.global_position = Vector3(0, 0.1, 15 if i == 0 else -15)
		p.camera_rig.net_offset = Vector3.ZERO
		p.camera_rig.sync_aim(p.global_position + Vector3.UP * p.locomotion.eye_height, 0.0 if i == 0 else PI, 0.0)
		p.reset_physics_interpolation()
	if mine == 1 and net.player_net != null:
		net.player_net.hist.clear()
		net.player_net.latest = null

func command(player: Node, cmd: InputCmd) -> void:
	if mine != 0 or winner >= 0 or not net.is_host():
		return
	var i := players.find(player)
	if i < 0 or not is_instance_valid(players[1-i]):
		return
	var now: int = net.tick
	if ready_at == 0:
		# WELCOME may precede the client's scene load by several seconds.
		if i == 1:
			_round(now)
			_send(Event.START, 0)
		return
	var edge := boundary_event(i, player.global_position, now)
	if edge >= 0:
		_send(edge, i)
		if edge == Event.FORFEIT:
			return
	if i == 0:
		var index := now % _poses.size()
		_poses[index] = _bounds(players[0])
		_pose_ticks[index] = now
	if reload_at[i] > 0 and now >= reload_at[i]:
		ammo[i] = GUN.mag_size
		reload_at[i] = 0
		_send(Event.LOADED, i)
	var event := _trigger(i, cmd, now)
	if event == Event.FIRE:
		var target := _bounds(players[1-i])
		if i == 1:
			# The remote view trails the host by snapshot transit plus interpolation.
			# The fire command then travels back and crosses the input jitter buffer.
			var rewind := _rewind_ticks(net.INTERP_DELAY, net.clock.rtt)
			var sample := now - rewind
			var index := sample % _poses.size()
			if sample >= 0 and _pose_ticks[index] == sample:
				target = _poses[index]
		if _intersects(player, players[1-i], cmd, target):
			event = _hit(i, now)
	if event >= 0:
		_send(event, i)

## Run on the host's simulated feet, never a client-supplied position.
## OUTSIDE transmits an absolute deadline in place of the unchanged ready tick.
func boundary_event(i: int, feet: Vector3, now: int) -> int:
	if winner >= 0 or ready_at == 0 or now < ready_at:
		return -1
	var outside := maxf(absf(feet.x), absf(feet.z)) > Boundary.HALF_WIDTH or feet.y < Boundary.MIN_Y or feet.y > Boundary.MAX_Y
	if not outside:
		if boundary_at[i] == 0:
			return -1
		boundary_at[i] = 0
		return Event.RETURNED
	if boundary_at[i] == 0:
		boundary_at[i] = now + Boundary.LIMIT_SECONDS * Wire.TICK_RATE
		return Event.OUTSIDE
	if now < boundary_at[i]:
		return -1
	boundary_at.fill(0)
	hp[i] = 0
	_point(1 - i, now)
	return Event.FORFEIT

func _trigger(i: int, cmd: InputCmd, now: int) -> int:
	if ready_at == 0 or not cmd.live or winner >= 0 or now < ready_at or reload_at[i] != 0:
		return -1
	if ammo[i] < GUN.mag_size and (cmd.pressed(InputCmd.B.RELOAD) or ammo[i] == 0):
		reload_at[i] = now + roundi(GUN.reload_time * Wire.TICK_RATE)
		return Event.RELOAD
	if now < next_fire[i] or not cmd.pressed(InputCmd.B.FIRE):
		return -1
	ammo[i] -= 1
	next_fire[i] = now + roundi(GUN.fire_interval * Wire.TICK_RATE)
	return Event.FIRE

func _hit(i: int, now: int) -> int:
	hp[1-i] = maxi(0, hp[1-i] - int(GUN.damage))
	if hp[1-i] > 0:
		return Event.HIT
	_point(i, now)
	return Event.POINT

func _point(i: int, now: int) -> void:
	score[i] += 1
	if score[i] == TARGET:
		winner = i
	else:
		_round(now)

static func _rewind_ticks(delay: float, rtt: float) -> int:
	return clampi(roundi((delay + rtt) * Wire.TICK_RATE) + NetInputSource.TARGET_DEPTH, 0, MAX_REWIND)

static func _bounds(enemy: CharacterBody3D) -> AABB:
	var shape := enemy.get_node("CollisionShape3D") as CollisionShape3D
	var capsule := shape.shape as CapsuleShape3D
	var extent := Vector3(capsule.radius, capsule.height * 0.5, capsule.radius)
	return AABB(shape.global_position - extent, extent * 2.0)

static func _intersects(p: CharacterBody3D, enemy: CharacterBody3D, cmd: InputCmd, target: AABB) -> bool:
	var origin: Vector3 = p.global_position + Vector3.UP * p.locomotion.eye_height
	var dir := -Basis.from_euler(Vector3(cmd.pitch, cmd.yaw, 0.0)).z
	var point: Variant = target.intersects_segment(origin, origin + dir * 80.0)
	if point == null:
		return false
	var ray := PhysicsRayQueryParameters3D.create(origin, point, 1, [p.get_rid(), enemy.get_rid()])
	ray.hit_from_inside = true
	return p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _send(event: int, actor: int) -> void:
	var w := Wire.Writer.new().u8(event).u8(actor).u32(boundary_at[actor] if event == Event.OUTSIDE else ready_at)
	for i in 2:
		w.u8(score[i]).u8(hp[i]).u8(ammo[i]).u32(reload_at[i])
	state_ready.emit(w.data())
	_present(event, actor)

func receive(data: PackedByteArray) -> void:
	if mine != 1 or data.size() != 20 or data[0] > Event.FORFEIT or data[1] > 1:
		return
	if winner >= 0 and (data[0] != Event.START or not rematch_ready or not rival_ready):
		return
	if data[0] == Event.START and (data[6] != 0 or data[13] != 0 or data.decode_u32(2) <= ready_at):
		return
	for offset in [6, 13]:
		if data[offset] > TARGET or data[offset+1] > HP or data[offset+2] > GUN.mag_size:
			return
	var r := Wire.Reader.new(data)
	var event := r.u8()
	var actor := r.u8()
	var stamp := r.u32()
	if event == Event.OUTSIDE:
		if stamp <= ready_at:
			return
		boundary_at[actor] = stamp
	else:
		ready_at = stamp
		if event == Event.RETURNED:
			boundary_at[actor] = 0
		elif event in [Event.POINT, Event.FORFEIT, Event.START]:
			boundary_at.fill(0)
	for i in 2:
		score[i] = r.u8()
		hp[i] = r.u8()
		ammo[i] = r.u8()
		reload_at[i] = r.u32()
	winner = score.find(TARGET)
	_present(event, actor)

func _present(event: int, actor: int) -> void:
	# Before the point resets both poses. Classic co-op calls this same
	# presenter for sound and HUD but owns its confirmed guard hits below.
	if event in [Event.HIT, Event.POINT] and net.deathmatch:
		_hit_fx.confirmed(self, actor, Vector3i(ready_at, score[actor], hp[1-actor]), event == Event.POINT)
	if event == Event.START:
		rematch_ready = false
		rival_ready = false
		_hit_until = 0
	if event == Event.FORFEIT and net.deathmatch:
		_hit_until = Time.get_ticks_msec() + 1800
		_feedback = "OUT OF BOUNDS  /  POINT LOST" if actor == mine else "RIVAL OUT OF BOUNDS  /  POINT"
	if event == Event.START or ((event == Event.POINT or (event == Event.FORFEIT and net.deathmatch)) and winner < 0):
		_spawn()
	_events.health_changed.emit(float(hp[mine]), float(HP))
	_events.ammo_changed.emit(ammo[mine], -1)
	if event in [Event.FIRE, Event.HIT, Event.POINT]:
		if actor == mine:
			Sfx.play(&"revolver_shot", 0.04)
		else:
			for slot in net.slots.values():
				if slot.is_local:
					continue
				var shooter: Node3D = slot.player if net.is_host() else slot.remote
				if is_instance_valid(shooter):
					Sfx.play_at(shooter, shooter.global_position + Vector3.UP * 1.45, &"revolver_shot", &"", 0.04, -5.0)
		if actor == mine:
			_view.on_fire()
		if event != Event.FIRE:
			_hit_until = Time.get_ticks_msec() + (1300 if event == Event.POINT else 450)
			_feedback = "POINT" if event == Event.POINT else "HIT"
			if actor != mine:
				_feedback = "DOWN" if event == Event.POINT else "HIT TAKEN"

func _unhandled_input(event: InputEvent) -> void:
	if winner < 0 or not net.deathmatch or not event.is_pressed() or event.is_echo():
		return
	if (event is InputEventKey and event.keycode in [KEY_ENTER, KEY_KP_ENTER]) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A):
		get_viewport().set_input_as_handled()
		request_rematch()

func request_rematch() -> void:
	if winner < 0 or rematch_ready or not net.deathmatch or not net.in_session():
		return
	rematch_ready = true
	# Both directions use the completed round's start tick to reject stale votes.
	var vote := Wire.Writer.new().u8(Wire.Msg.REMATCH).u32(ready_at).data()
	if net.is_host():
		net.session.broadcast_reliable(vote)
	else:
		net.session.send_reliable(1, vote)
	_try_restart()

func receive_rematch(round_tick: int) -> void:
	if winner < 0 or not net.deathmatch or rival_ready or round_tick != ready_at:
		return
	rival_ready = true
	_try_restart()

func _try_restart() -> void:
	if mine != 0 or not rematch_ready or not rival_ready:
		return
	score.fill(0)
	winner = -1
	_round(net.tick)
	_send(Event.START, 0)

func _process(dt: float) -> void:
	if not is_instance_valid(players[mine]) or not is_instance_valid(_view):
		return
	var local := players[mine]
	var ads: bool = local.cmd.held(InputCmd.B.ADS)
	local.camera_rig.set_ads(ads, GUN.ads_fov() if ads else 1.0)
	var remaining := maxi(0, reload_at[mine] - net.tick)
	var progress := 1.0 - remaining / (GUN.reload_time * Wire.TICK_RATE) if remaining > 0 else 0.0
	_view.update_view(dt, Vector2(local.velocity.x, local.velocity.z).length(), local.is_on_floor(), ads, progress, remaining > 0)
	var note := "FIRST TO 5"
	if remaining > 0:
		note = "RELOADING"
	if ready_at == 0:
		note = "WAITING FOR RIVAL"
	elif net.tick < ready_at:
		note = "READY  %d" % ceili((ready_at - net.tick) / float(Wire.TICK_RATE))
	if Time.get_ticks_msec() < _hit_until:
		note = _feedback
	if net.deathmatch and boundary_at[mine] > 0:
		var seconds := maxi(0, ceili((boundary_at[mine] - net.tick) / float(Wire.TICK_RATE)))
		note = "RETURN TO THE MAP OR DIE IN %d s" % seconds
	if winner >= 0:
		note = "VICTORY" if winner == mine else "DEFEAT"
		if rematch_ready:
			note += "   ·   WAITING FOR RIVAL"
		else:
			note += "   ·   RIVAL READY" if rival_ready else ""
			note += "\nENTER / A   REMATCH"
		note += "   ·   ESC TO LEAVE"
	_label.text = "YOU   %d    /    %d   RIVAL\n%s" % [score[mine], score[1-mine], note]

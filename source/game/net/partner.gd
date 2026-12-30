extends RefCounted
## The figure of the player at the other PC, the same on host and guest: a real Player node that enemies, drops and
## stations can use, without input, weapons, sound and view of its own. Its place comes from POSE packets.

const Figure := preload("res://game/net/remote_body.gd")
const PartnerTag := preload("res://game/ui/partner_tag.gd")
const RemoteHolder := preload("res://game/net/remote_holder.gd")
const COLORS: Array[Color] = [Color("4291c2"), Color("d47c30")]

var net: Node
var seat := 0
var player: Player
var figure: Figure
var stream := InterpBuffer.new()
var uses := -1                  ## counters of the last pose: presses of use, shots, kicks
var shots := -1
var kicks := -1
var _loading := -1.0            ## 0..1 of his reload, < 0 = none
var pressed_use := false        ## one physics tick long
var last := {}
var frozen := false             ## connection lost: stands still, protected
var _view := Node3D.new()

static func make(net_: Node, seat_: int, card: Dictionary) -> RefCounted:
	var out: RefCounted = new()
	out._build(net_, seat_, card)
	return out

func _build(net_: Node, seat_: int, card: Dictionary) -> void:
	net = net_
	seat = seat_
	player = (load("res://game/player/player.tscn") as PackedScene).instantiate() as Player
	player.name = "Partner"
	player.input = PoseSource.new()
	player.events = (load("res://game/core/events.gd") as GDScript).new() as Node     # a private bus nobody listens to
	player.add_child(player.events)
	player.peer_id = seat + 1
	player.net_role = 2
	var holder := player.get_node(^"CameraRig/Camera3D/WeaponHolder")
	var rig: Variant = holder.get("rig")
	holder.set_script(RemoteHolder)
	holder.player = player
	holder.rig = rig if rig != null else player.get_node(^"CameraRig")
	(player.get_node(^"PlayerHealth") as PlayerHealth).auto_restart = false
	var here := net.get_viewport().get_camera_3d() as Camera3D
	net.world.add_child(player)
	if here != null:
		here.make_current()
	player.remove_from_group(&"player")
	player.add_to_group(&"net_player")
	player.set_physics_process(false)
	player.set_process(false)
	player.camera_rig.visible = false
	player.camera_rig.set_process(false)
	player.camera_rig.set_process_unhandled_input(false)
	player.camera_rig.camera.current = false
	player.health.set_physics_process(false)           # NetCrew heals him with his own numbers
	for n: Node in [player.lash, player.kick, player.grenade, player.magnet, player.skillshots, player.get_node_or_null(^"PlayerAudio"),
			player.get_node_or_null(^"GlassWatch"), player.locomotion]:
		if n != null:
			n.process_mode = Node.PROCESS_MODE_DISABLED
	if Events.killed.is_connected(player.skillshots._on_killed):
		Events.killed.disconnect(player.skillshots._on_killed)
	figure = Figure.new()
	figure.name = "Operator"
	figure.accent = COLORS[seat]
	figure.number = seat + 1
	figure.top_level = true
	player.add_child(figure)
	if net.mode != &"duel":
		var tag := PartnerTag.new()
		tag.name = "NameTag"
		tag.setup(card.get("name", "Player"), COLORS[seat], card.get("badge", ""))
		figure.add_child(tag)
	figure.apply_card(card)

func free_all() -> void:
	if is_instance_valid(player):
		player.queue_free()
	player = null
	figure = null

func holder() -> WeaponHolder:
	return player.weapon_holder

func push(time: float, pose: Dictionary) -> void:
	if not stream.newest().is_empty() and time <= stream.newest_time():
		return
	last = pose
	stream.push(time, pose)

## Once per physics tick, before the game runs. The body that others see and shoot at stands at the shown place.
func step(time: float) -> void:
	pressed_use = false
	if not is_instance_valid(player) or last.is_empty():
		return
	var s := stream.sample(time)
	var at: Vector3 = (s["pos"] as Vector3) - net.world_offset()
	var flags: int = s["flags"]
	var state := flags & NetPose.STATE
	player.global_position = at
	player.velocity = Vector3.ZERO if frozen else s["vel"]
	var loco := player.locomotion
	loco.state = state as Locomotion.State
	loco.crouching = flags & NetPose.CROUCH != 0
	loco.eye_height = 1.05 if loco.crouching else 1.65
	player.camera_rig.sync_aim(at + Vector3.UP * loco.eye_height, s["yaw"], s["pitch"])
	player.camera_rig.camera.global_transform = Transform3D(Basis.from_euler(Vector3(s["pitch"], s["yaw"], 0.0)), at + Vector3.UP * loco.eye_height)
	var c := player.cmd
	c.yaw = s["yaw"]
	c.pitch = s["pitch"]
	c.live = flags & NetPose.LIVE != 0 and not frozen
	c.buttons = int(last["buttons"]) if not frozen else 0
	c.edges = 0
	if uses != int(last["uses"]):
		pressed_use = uses >= 0
		uses = last["uses"]
	if pressed_use:
		c.edges |= InputCmd.B.PICKUP
	player.weapon_holder.current = clampi(int(last["slot"]), 0, maxi(0, player.weapon_holder.states.size() - 1))
	_rope(flags & NetPose.ROPE != 0, s.get("anchor", Vector3.ZERO) - net.world_offset())
	_show(at, s, flags)

func _rope(on: bool, anchor: Vector3) -> void:
	var g := player.grapple
	if on:
		g.anchor = anchor
		g.phase = Grapple.Phase.ATTACHED
		g.taut = true
	elif g.phase == Grapple.Phase.ATTACHED:
		g.phase = Grapple.Phase.IDLE

func _show(at: Vector3, s: Dictionary, flags: int) -> void:
	figure.global_position = at
	figure.rotation.y = s["yaw"]
	figure.pitch = s["pitch"]
	figure.velocity = player.velocity
	figure.crouched = player.locomotion.crouching
	figure.stepping = flags & NetPose.STATE in [Locomotion.State.GROUND, Locomotion.State.SPRINT, Locomotion.State.CROUCH, Locomotion.State.WALLRUN]
	figure.fallen = NetShare.down(player) or player.dead or net.crew.dead[seat]      # `dead` tells the guest that the host lies
	var holder_ := player.weapon_holder
	if not holder_.states.is_empty():
		figure.equip_coop(holder_.state().def.id)
		_reload(holder_.state())
	if shots != int(last["shots"]):
		var fresh := (int(last["shots"]) - shots) & 0xFF
		if shots >= 0 and fresh < 40 and not holder_.states.is_empty():
			_fired(holder_.state().def)
		shots = last["shots"]
	if kicks != int(last["kicks"]):
		if kicks >= 0:
			Sfx.play_at(figure, at + Vector3.UP, &"kick_whoosh", &"jump", 0.1, -4.0)
		kicks = last["kicks"]

## His figure goes through the reload. Between two packets it runs on by itself.
func _reload(gun: WeaponState) -> void:
	var told := (int(last.get("reload", 0)) - 1) / 254.0
	var span := gun.def.reload_time + (gun.def.reload_empty_extra if gun.mag == 0 else 0.0)
	if told < 0.0:
		_loading = -1.0
	elif _loading < 0.0 or absf(told - _loading) > 0.12:
		_loading = told
	else:
		_loading = minf(1.0, _loading + 1.0 / Wire.TICK_RATE / maxf(span, 0.1))
	figure.show_reload(maxf(0.02, (1.0 - _loading) * span) if _loading >= 0.0 else 0.0, span, gun.def.reload_kind == &"mag")

## Sound, flash and tracer of his shot. What it hit is told by the host.
func _fired(def: WeaponDef) -> void:
	var from: Vector3 = figure.muzzle_point()
	var dir := -Basis.from_euler(Vector3(player.cmd.pitch, player.cmd.yaw, 0.0)).z
	var eye := player.global_position + Vector3.UP * player.locomotion.eye_height
	var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + dir * 80.0, 1))
	var to: Vector3 = hit.get("position", eye + dir * 80.0)
	EnemyFx.muzzle_flash(net.world, from)
	EnemyFx.tracer(net.world, from, to)
	if not hit.is_empty():
		EnemyFx.surface(net.world, hit["collider"], to, hit["normal"])
	Sfx.play_at(figure, from, StringName(def.sound + "_shot"), &"revolver_shot", 0.04, -5.0)

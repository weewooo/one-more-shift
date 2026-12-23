class_name HostPlayer
extends RefCounted
## Host side of a remote peer: a full Player body simulated from the peer's commands (NetInputSource). It is not in the
## `player` group (HUD, enemies and audio keep seeing the host's own player until MP-4 teaches them targets), runs no
## weapon, camera or audio of its own, and shows the same operator as the clients.

var player: Player
var src: NetInputSource
var hook := Callable()          ## (player, seq) called just before a command runs (test teleports)
var body: RemotePlayer.Body
var steps_run := 0

static func spawn(world: Node, net_id: int, peer: int, xf: Transform3D, local: Player) -> HostPlayer:
	var h := HostPlayer.new()
	h.src = NetInputSource.new()
	var pl := (load("res://game/player/player.tscn") as PackedScene).instantiate() as Player
	pl.input = h.src
	pl.events = (load("res://game/core/events.gd") as GDScript).new() as Node   # a private bus nobody listens to
	pl.peer_id = peer
	pl.net_role = 2
	pl.name = "NetPlayer%d" % net_id
	pl.add_child(pl.events)
	world.add_child(pl)
	pl.set_physics_process(false)   # HostPlayer.step runs it, one command at a time
	pl.set_process(false)
	pl.global_transform = xf
	pl.remove_from_group(&"player")
	pl.add_to_group(&"net_player")
	if local != null:
		local.camera_rig.camera.make_current()   # the new player's camera must not take over the view
	pl.camera_rig.visible = false
	pl.collision_layer = 0
	for n: Node in [pl.weapon_holder, pl.lash, pl.kick, pl.grenade, pl.get_node_or_null("PlayerAudio"), pl.get_node_or_null("GlassWatch"), pl.get_node_or_null("DebugOverlay")]:
		if n != null:
			n.process_mode = Node.PROCESS_MODE_DISABLED
	h.body = RemotePlayer.make_body(RemotePlayer.color_for(net_id), net_id)
	pl.add_child(h.body)
	h.player = pl
	return h

## Runs the commands that are ready this tick (normally one; two while catching up a deep buffer).
func step(dt: float) -> void:
	var n := 2 if src.depth() > NetInputSource.HI_DEPTH else 1
	for _i in n:
		var c := src.pop()
		if c == null:
			break
		if hook.is_valid():
			hook.call(player, c.seq)
		player.run_cmd(c, dt)
		steps_run += 1
		body.rotation.y = c.yaw
		body.pitch = c.pitch
		body.velocity = player.velocity
		body.crouched = player.locomotion.crouching
		body.stepping = player.locomotion.state in [Locomotion.State.GROUND, Locomotion.State.SPRINT, Locomotion.State.CROUCH, Locomotion.State.WALLRUN]
		body.visible = not player.dead

func free_player() -> void:
	if is_instance_valid(player):
		player.queue_free()

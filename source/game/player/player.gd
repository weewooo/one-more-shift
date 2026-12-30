class_name Player
extends CharacterBody3D
## Thin wiring: locomotion, camera rig, weapon holder and health are separate state owners.

## Only bodies on this layer (besides their own) carry him along, like the ram of the press. Godot takes everything under his feet for a
## lift: a limb, crate or enemy flying off at 40 m/s threw him just as far. A new lift or train needs this layer too.
const PLATFORM_LAYER := 1 << 7

@onready var locomotion: Locomotion = $Locomotion
@onready var camera_rig: CameraRig = $CameraRig
@onready var health: PlayerHealth = $PlayerHealth
@onready var grapple: Grapple = $Grapple
@onready var weapon_holder: WeaponHolder = $CameraRig/Camera3D/WeaponHolder
var lash: Lash
var kick: Kick
var magnet: HazardMagnet
var punch: CombatPunch
var skillshots: SkillshotEvaluator
const GrenadeAbilityScript := preload("res://game/player/grenade_ability.gd")
var grenade: GrenadeAbilityScript
var dead := false   ## set on death: input off, camera plays the death fall (CameraRig.start_death)
var input: InputSource      ## where this player's commands come from (local controls by default)
var cmd := InputCmd.new()   ## the command of the current physics tick; every gameplay input read goes through it
var tick := 0               ## physics ticks sampled so far (the command sequence number)
var peer_id := 0            ## 0 offline; the owning peer in multiplayer
var events: Node = null     ## per-player event bus (null = the global Events autoload), set by the net layer
var net_role := 0           ## 0 offline, 1 predicted local player, 2 host-side simulated remote player (Net sets it)

func _ready() -> void:
	add_to_group(&"player")
	platform_floor_layers = PLATFORM_LAYER
	if input == null:
		input = LocalInputSource.new(camera_rig)
	locomotion.grapple = grapple
	grapple.player = self
	grapple.camera = camera_rig.camera
	grapple.tuning = locomotion.tuning
	grapple.attached.connect(locomotion._on_grapple_attached)
	magnet = HazardMagnet.new()
	magnet.name = "HazardMagnet"
	magnet.player = self
	add_child(magnet)
	if net_role != 2:
		punch = CombatPunch.new()
		punch.name = "CombatPunch"
		punch.player = self
		punch.rig = camera_rig
		add_child(punch)
	lash = Lash.new()
	lash.name = "Lash"
	lash.player = self
	lash.camera = camera_rig.camera
	add_child(lash)
	grapple.pull_target = lash.try_pull
	kick = Kick.new()
	kick.name = "Kick"
	kick.player = self
	kick.camera = camera_rig.camera
	kick.locomotion = locomotion
	kick.lash = lash
	kick.magnet = magnet
	kick.punch = punch
	lash.magnet = magnet
	lash.punch = punch
	if net_role != 2:
		var weight := LashFeel.new()
		weight.lash = lash
		weight.player = self
		weight.rig = camera_rig
		add_child(weight)
	add_child(kick)
	locomotion.landed.connect(kick.leg.land)
	locomotion.landed.connect(_on_landed)
	var gw := GlassWatch.new()
	gw.name = "GlassWatch"
	gw.player = self
	gw.camera = camera_rig.camera
	add_child(gw)
	skillshots = SkillshotEvaluator.new()
	skillshots.name = "Skillshots"
	skillshots.holder = weapon_holder
	add_child(skillshots)
	grenade = GrenadeAbilityScript.new()
	grenade.name = "Grenade"
	grenade.player = self
	grenade.camera = camera_rig.camera
	grenade.damageable = health.damageable
	add_child(grenade)
	health.damageable.damaged.connect(_on_damaged)
	health.damageable.died.connect(_on_died)

func _on_landed(speed: float) -> void:
	var surface := &"concrete"
	var c := get_last_slide_collision()
	if c != null and c.get_collider() is Node:
		surface = StringName((c.get_collider() as Node).get_meta(&"surface", &"concrete"))
	var bus: Node = events if events != null else get_node_or_null("/root/Events")
	if bus != null:
		bus.player_landed.emit(speed, surface)

signal command_simulated(player: Node, command: InputCmd)

func _physics_process(delta: float) -> void:
	cmd = input.sample(tick)
	tick += 1
	sim_step(delta)
	if command_simulated.has_connections():
		command_simulated.emit(self, cmd)

## One simulation step with the current `cmd`. The net layer calls it directly to run a remote player's commands on the
## host and to resimulate commands after a reconcile.
func sim_step(delta: float) -> void:
	if input.drives_look:
		camera_rig.sync_aim(global_position + Vector3(0.0, locomotion.eye_height, 0.0), cmd.yaw, cmd.pitch)
	if dead and health.damageable.alive:
		_revive()   # a mode reset the health in place
	if dead:
		_dead_tick(delta)
		return
	locomotion.physics_tick(self, cmd.yaw if (input.drives_look or input.sim_yaw_from_cmd) else camera_rig.yaw, delta)

## Run command `c` as this player's next tick (host side remote players, replay).
func run_cmd(c: InputCmd, delta: float) -> void:
	cmd = c
	tick = c.seq + 1
	sim_step(delta)
	if command_simulated.has_connections():
		command_simulated.emit(self, c)

func _on_damaged(amount: float, info: Dictionary) -> void:
	if not dead:
		camera_rig.hit_flinch(amount, info, health.tuning)

## The streamer already moved the body. Shift only the cached world points.
## The boot and weapon are camera children, so they follow the top-level rig.
func rebase_traversal(shift: Vector3) -> void:
	if not is_node_ready():
		return
	camera_rig.global_position -= shift
	locomotion.rebase(shift)
	grapple.rebase(shift)
	lash.rebase(shift)
	grenade.rebase(shift)

## A room change reuses the same player. Keep cooldowns, but never finish a
## traversal from the previous room at the new spawn point.
func reset_traversal() -> void:
	if not is_node_ready():
		return
	grenade.interrupt()
	lash.interrupt()
	grapple.interrupt()
	locomotion.reset_traversal()
	camera_rig.reset_traversal()
	kick.interrupt()
	magnet.interrupt()

## Death: every input owner stops (no look, move, fire, lash, kick, grapple, grenade); the body keeps its momentum and falls
## while the camera drops to the floor. The UI summary / auto restart run afterwards as before.
func _on_died(_info: Dictionary) -> void:
	if dead:
		return
	dead = true
	grenade.interrupt()
	lash.interrupt()
	grapple.interrupt(&"death")
	kick.interrupt()
	magnet.interrupt()
	for n: Node in [weapon_holder, lash, kick, grenade, grapple]:
		if n != null:
			n.process_mode = Node.PROCESS_MODE_DISABLED
	camera_rig.start_death(health.tuning)
	locomotion.reset_traversal()

func _dead_tick(delta: float) -> void:
	var t := locomotion.tuning
	velocity.y = maxf(velocity.y - t.gravity * delta, -t.max_fall_speed)
	var h := Vector2(velocity.x, velocity.z).move_toward(Vector2.ZERO, health.tuning.death_slide_decel * delta)
	velocity.x = h.x
	velocity.z = h.y
	move_and_slide()

func _revive() -> void:
	dead = false
	for n: Node in [weapon_holder, lash, kick, grenade, grapple]:
		if n != null and not n.has_meta(&"mode_off"):
			n.process_mode = Node.PROCESS_MODE_INHERIT
	camera_rig.end_death()

## Everything needed to resimulate this body from a tick: body, locomotion and grapple state.
func export_sim_state() -> Dictionary:
	return {
		"pos": global_position, "vel": velocity, "tick": tick,
		"loco": locomotion.export_state(), "grapple": grapple.export_state(),
	}

func import_sim_state(s: Dictionary) -> void:
	global_position = s["pos"]
	velocity = s["vel"]
	tick = int(s["tick"])
	locomotion.import_state(s["loco"])
	locomotion.apply_shape(self)
	apply_floor_snap()   # refresh is_on_floor() for the imported position
	grapple.import_state(s["grapple"], self)

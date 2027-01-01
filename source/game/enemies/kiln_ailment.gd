extends Node3D
## Current and fire on one living body (kiln_hits.gd). Child of the Rifleman, so it runs after his own tick and bends the pose he has
## just written; nothing in his files knows about it but one line in _on_damaged. Dies with him or when both are over.
##
## Current: he locks up and twitches, feet and trigger stand still. Fire: a soldier drops everything, runs about and beats at the
## flames, the infected do not care and carry it into the others. On a guest only looks: his body follows the host anyway.
const Hits := preload("res://game/combat/kiln_hits.gd")
const Bolt := preload("res://game/fx/spark_bolt.gd")
const Flames := preload("res://game/fx/body_flames.gd")
const Burn := preload("res://game/world/hazards/burn_response.gd")
const FIRES := &"kiln_fires"
const BURNT := &"kiln_burnt"
const ROARS := 3                     ## burning bodies that are heard at once, the flames of a whole crowd would be one hiss
const TWITCH := 0.055                ## s one twitch is held

var actor: Rifleman
var gun: WeaponDef
var tier := 0
var by: Variant
var step := 0                        ## how many bodies the fire has gone through
var ticks := 0                       ## damage that is still to come (host)
var shock_left := 0.0
var fire_left := 0.0                 ## s the flames are still drawn
var _rest := 0.0
var _next := 0.0
var _way := 0.0
var _jerk := 0.0
var _shake: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _age := 0.0
var _dead := false
var _flames: Flames
var _roar: AudioStreamPlayer3D
var _cling: Bolt
var _sooted: Array[MeshInstance3D] = []

func _enter_tree() -> void:
	actor = get_parent() as Rifleman

func _exit_tree() -> void:
	for mi in _sooted:                 # the body is used again (EnemyKit)
		if is_instance_valid(mi) and mi.material_overlay == Burn.soot():
			mi.material_overlay = null

func burning() -> bool:
	return ticks > 0 or (_dead and fire_left > 0.0)

# --- current ---------------------------------------------------------------------------------------------------------
func shock() -> void:
	if _cling == null:
		_cling = Bolt.cling(self, 0.55 if _dead or actor.damageable.health <= 0.0 else 0.75)
	if _rest > 0.0 or shock_left > 0.0:
		return
	shock_left = Hits.tune.stun if actor.hunt == null else Hits.tune.stun_horde
	if CombatRules.current().is_strong(actor):
		shock_left *= Hits.tune.stun_strong
	_rest = shock_left + Hits.tune.stun_rest
	Sfx.play_at(actor, actor.aim_point(), &"kiln_arc_twitch", &"", 0.08)
	set_physics_process(true)
	if actor.puppet == null and actor.mode == Rifleman.Mode.ALIVE and not actor.is_dead():
		_let_go()

## Whatever he was about to do is off.
func _let_go() -> void:
	actor._stop_burst()
	actor._cancel_knife()
	actor._melee_t = 0.0
	actor._throw_t = 0.0
	actor._dodge_t = 0.0

# --- fire ------------------------------------------------------------------------------------------------------------
func ignite(weapon: WeaponDef, tier_: int, who: Variant, step_: int) -> void:
	if ticks <= 0:
		_next = Hits.tune.burn_interval
		step = step_
	gun = weapon
	tier = maxi(tier, tier_)
	by = who
	step = mini(step, step_)
	ticks = maxi(ticks, Hits.tune.burn_ticks if step_ == 0 else ceili(Hits.tune.burn_ticks * Hits.tune.spread_share))
	add_to_group(FIRES)
	blaze(ticks * Hits.tune.burn_interval)
	if actor.puppet == null and not actor.is_dead() and actor.hunt == null and actor.mode == Rifleman.Mode.ALIVE:
		_let_go()

## The flames themselves, on both PCs.
func blaze(seconds: float) -> void:
	fire_left = maxf(fire_left, seconds)
	set_physics_process(true)
	if _flames == null and not _dead:
		_flames = Flames.new()
		_flames.actor = actor
		add_child(_flames)
		Sfx.play_at(actor, actor.aim_point(), &"kiln_fire_catch", &"hazards/hazard_press_hiss", 0.1)
		if get_tree().get_node_count_in_group(&"kiln_roar") < ROARS:
			_roar = Sfx.loop_at(self, &"kiln_burn_loop", Sfx.zombie_pitch(actor))
			if _roar != null:
				_roar.add_to_group(&"kiln_roar")

func _physics_process(dt: float) -> void:
	if actor == null or actor.is_queued_for_deletion():
		return
	var s := dt * actor.local_time.scale
	_age += s
	_rest = maxf(0.0, _rest - s)
	fire_left = maxf(0.0, fire_left - s)
	if actor.is_dead() and not _dead:
		_die()
	if ticks > 0 or (_dead and fire_left > 0.0):
		_next -= s
		if _next <= 0.0:
			_next += Hits.tune.burn_interval
			_burn_on()
	if _flames != null:
		_flames.strength = clampf(fire_left / 0.5, 0.0, 1.0)
		if _roar != null:
			_roar.global_position = actor.physical.hips_pos() if actor.physical.simulating or _dead else actor.global_position + Vector3.UP
			_roar.volume_db = Sfx._gain(&"kiln_burn_loop") + linear_to_db(maxf(_flames.strength, 0.001))
		if fire_left <= 0.0:
			_flames.queue_free()
			_flames = null
			if _roar != null:
				_roar.queue_free()
				_roar = null
			remove_from_group(FIRES)
	if not _dead and actor.mode == Rifleman.Mode.ALIVE:
		_live(s)
	shock_left = maxf(0.0, shock_left - s)
	if shock_left <= 0.0 and _rest <= 0.0 and fire_left <= 0.0 and ticks <= 0:
		if _sooted.is_empty():
			queue_free()
		else:
			set_physics_process(false)

func _live(s: float) -> void:
	var own := actor.puppet == null
	if shock_left > 0.0:
		if own:
			actor._flinch_t = maxf(actor._flinch_t, 0.08)
			actor._stun = maxf(actor._stun, 0.12)
			actor._dodge_t = 0.0
			actor._melee_t = 0.0
			actor._melee_cd = maxf(actor._melee_cd, 0.35)
	elif fire_left > 0.0 and actor.hunt == null and own and ticks > 0:
		_panic(s)
	if actor._pose_step > 0.0 and actor.anim_lod() < 2 and (shock_left > 0.0 or fire_left > 0.0):
		if shock_left > 0.0:
			_twitch(s)
		else:
			_beat()
		if not actor._dropped and actor._gear.visible:
			actor._update_gear()

## Away from the shooter more often than not, never over an edge and never into a wall.
func _panic(s: float) -> void:
	actor._stun = maxf(actor._stun, 0.15)
	_way -= s
	if _way <= 0.0:
		_way = randf_range(0.35, 0.75)
		var from := (actor.global_position - actor._player.global_position).slide(Vector3.UP) if actor._player_ok() else -actor.global_basis.z
		actor._dodge_dir = Vector3.ZERO
		for i in 6:
			var way := from.normalized().rotated(Vector3.UP, randf_range(-1.0, 1.0) * (1.1 + 0.4 * i))
			if actor._safe_stride(way):
				actor._dodge_dir = way
				break
	elif not actor._dodge_dir.is_zero_approx() and Engine.get_physics_frames() % 8 == 0 and not actor._safe_stride(actor._dodge_dir):
		_way = 0.0
	actor._dodge_t = 0.1 if not actor._dodge_dir.is_zero_approx() else 0.0

func _burn_on() -> void:
	var own := actor.puppet == null
	var at := actor.physical.hips_pos() if actor.physical.simulating or _dead else actor.global_position + Vector3.UP * 0.9
	if own and gun != null:
		_pass_on(at)
	if _dead or ticks <= 0:
		return
	ticks -= 1
	if own:
		actor.set_meta(BURNT, Engine.get_physics_frames())
		var info := Hits.secondary(gun, Hits.FIRE, tier, actor.aim_point(), Vector3.UP, by)
		Hits.kindle(at, get_tree(), info)
		if is_instance_valid(actor) and actor.damageable.alive:
			actor.damageable.take_damage(Hits.tune.burn_damage[tier], info)

## One other body per tick. Whoever has just burned is not lit again, so a crowd burns through and not for ever.
func _pass_on(at: Vector3) -> void:
	if step >= Hits.tune.spread_steps or get_tree().get_node_count_in_group(FIRES) >= Hits.tune.burn_slots:
		return
	var now := Engine.get_physics_frames()
	var rest := int(Hits.tune.burn_rest * Engine.physics_ticks_per_second)
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var other := node as Rifleman
		if other == null or other == actor or other.is_dead() or other.is_rising() or now - int(other.get_meta(BURNT, -100000)) < rest:
			continue
		var gap := other.global_position + Vector3.UP * 0.9 - at
		if absf(gap.y) > 1.3 or gap.slide(Vector3.UP).length() > Hits.tune.touch:
			continue
		var it: Node3D = Hits.of(other)
		if it.burning():
			continue
		it.ignite(gun, tier, by, step + 1)
		return

## He falls with the fire on him and still lights whoever comes too close.
func _die() -> void:
	_dead = true
	shock_left = 0.0
	if _cling != null and is_instance_valid(_cling) and not bool(FxQuality.read_setting(&"flash_reduction")):
		HazardKit.twitch(actor, 0.55, 1.1, null, Vector3.ZERO, actor.aim_point())
	if fire_left <= 0.0:
		return
	ticks = 0
	fire_left = Hits.tune.corpse_time
	for mi: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
		if mi.material_overlay == null and not is_ancestor_of(mi):
			mi.material_overlay = Burn.soot()
			_sooted.append(mi)

# --- pose ------------------------------------------------------------------------------------------------------------
## Radians in the frame of the body: x = up tips backwards / arm goes forwards, z of the right arm = outwards. Left arm mirrored.
func _bend(bone: String, turn: Vector3) -> void:
	var sk := actor.skeleton
	var i := sk.find_bone(EnemyRig.P + bone)
	var size := turn.length()
	if i < 0 or size < 0.004:
		return
	var frame := sk.global_basis.orthonormalized().inverse() * actor.global_basis.orthonormalized()
	var q := Quaternion((frame * turn / size).normalized(), size)
	var p := sk.get_bone_parent(i)
	if p >= 0:
		var base := sk.get_bone_global_pose(p).basis.get_rotation_quaternion()
		q = base.inverse() * q * base
	sk.set_bone_pose_rotation(i, q * sk.get_bone_pose_rotation(i))

## Every muscle at once: back hollow, elbows in, fists up, and all of it jerks.
func _twitch(s: float) -> void:
	_jerk -= s
	if _jerk <= 0.0:
		_jerk = TWITCH
		for i in _shake.size():
			_shake[i] = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
	var k := smoothstep(0.0, 0.2, shock_left)
	_bend("Spine", Vector3(0.16, 0, 0) * k + _shake[0] * 0.05 * k)
	_bend("Spine2", Vector3(0.22, 0, 0) * k + _shake[1] * 0.12 * k)
	_bend("Head", Vector3(0.38, 0, 0) * k + _shake[2] * 0.22 * k)
	for side in 2:
		var o := 1.0 if side == 1 else -1.0
		var name_ := "Right" if side == 1 else "Left"
		var jerk: Vector3 = _shake[side + 2] * k
		_bend(name_ + "Arm", Vector3(0.10, 0.0, o * 0.42) * k + jerk * 0.20)
		_bend(name_ + "ForeArm", Vector3(0.75, 0.0, -o * 0.25) * k + jerk * 0.28)
		_bend(name_ + "UpLeg", Vector3(0.10, 0, o * 0.10) * k + jerk * 0.07)

## Arms beat at the flames in turn. The infected only swing a little more than they walk.
func _beat() -> void:
	var k := clampf(fire_left / 0.4, 0.0, 1.0) * smoothstep(0.0, 0.25, _age) * (1.0 if actor.hunt == null else 0.35)
	var t := _age * 11.0
	_bend("Spine2", Vector3(-0.16 + 0.10 * sin(t * 0.5), 0.34 * sin(t * 0.5), 0.10 * sin(t * 0.37)) * k)
	_bend("Head", Vector3(0.20 * sin(t * 0.43), 0.42 * sin(t * 0.61), 0.0) * k)
	for side in 2:
		var o := 1.0 if side == 1 else -1.0
		var beat := sin(t + PI * side)
		var name_ := "Right" if side == 1 else "Left"
		_bend(name_ + "Arm", Vector3(0.95 + 0.55 * beat, 0.0, o * (0.75 - 0.35 * beat)) * k)
		_bend(name_ + "ForeArm", Vector3(0.55 - 0.65 * beat, 0.0, -o * 0.35) * k)

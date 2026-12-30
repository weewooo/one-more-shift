class_name TargetDummy
extends Node3D
## Humanoid target (implements the Launchable contract). Standing: capsule body + head sphere with stagger springs.
## Launched (lash / kick / slide kick / explosion): becomes an 11-piece jointed ragdoll driven by its own LocalTime
## (slow motion is per entity, never Engine.time_scale). Alive dummies recover (blend back to standing) after ~1 s at rest;
## dead ones stay a full ragdoll, fade after `dead_fade_after` s (budget: at most `max_dead_ragdolls`) and respawn at home.

signal respawned

enum Mode { STAND, RAGDOLL, RECOVER, GONE }

const RESPAWN_TIME := 3.0
const K := 140.0
const C := 9.0
const IMPACT_GAP_TICKS := 12
static var _dead_ragdolls: Array = []   ## budget list, oldest first

var damageable: Damageable
var local_time: LocalTime
var tuning: CombatTuning
var mode := Mode.STAND
var launch_tags: Array = []             ## tags of what put it in the air (lash, kick, ...), added to every hit while launched
var target_radius := 0.5
var _mats: Array[StandardMaterial3D] = []
var _bodies: Array[Hitbox] = []
var _flash := 0.0
var _hit_zone := WeaponDef.Zone.BODY
var _lift: MeshInstance3D
var _floor_y := 0.0
static var _stand_mesh: Mesh
var _home: Transform3D
var _pivot: Node3D
var _sb: StaticBody3D
var _dir_local := Vector3(0, 0, -1)
var _tilt := 0.0
var _tilt_v := 0.0
var _shove := 0.0
var _shove_v := 0.0
var _fall := 0.0
var _tween: Tween
# ragdoll
var _rig_root: Node3D
var _parts: Array[RagPart] = []
var _pending: Array = []                ## contacts queued from the physics callback, handled next tick
var _floor_touch := false
var _grounded := 0.0
var _age := 0.0
var _flail_t := 0.0
var _last_impact_tick := -100
var _dead_t := 0.0
var _dead_ragdoll := false
var _fade_t := -1.0
var _rec_t := 0.0
var _rec_from: Array[Transform3D] = []
var _rec_to: Array[Transform3D] = []

func _ready() -> void:
	_home = transform
	tuning = load("res://game/data/default_combat.tres")
	add_to_group(&"launchable")
	local_time = LocalTime.new()
	local_time.name = "LocalTime"
	add_child(local_time)
	damageable = Damageable.new()
	damageable.name = "Damageable"
	damageable.max_health = 100.0
	add_child(damageable)
	damageable.damaged.connect(_on_damaged)
	damageable.died.connect(_on_died)
	_pivot = Node3D.new()
	_pivot.name = "Pivot"
	add_child(_pivot)
	ChunkMats.warm()
	if _stand_mesh == null:
		_stand_mesh = _make_stand()
	_part(_stand_mesh, Vector3(0, 0.9, 0), &"paint_red", WeaponDef.Zone.BODY, 0.32, 1.45)
	_part(SphereMesh.new(), Vector3(0, 1.72, 0), &"paint_white", WeaponDef.Zone.HEAD, 0.17, 0.34)
	# solid body for the player to bump into (layer 8, not in weapon ray mask)
	_sb = StaticBody3D.new()
	_sb.collision_layer = 8
	_sb.collision_mask = 0
	_sb.set_meta(&"dummy_owner", self)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.5
	cs.shape = cap
	cs.position.y = 0.85
	_sb.add_child(cs)
	_pivot.add_child(_sb)

# A single shared mesh keeps all eight moving targets inexpensive. The two faces
# carry the same concentric scoring plate so the target reads from either side.
static func _make_stand() -> Mesh:
	var c := ChunkBase.new()
	c.vcyl(Vector3.ZERO, 0.32, 0.09, &"rubber", 20, Basis.IDENTITY, 0.29)
	c.vcyl(Vector3(0, 0.09, 0), 0.25, 0.1, &"steel", 16)
	c.vcyl(Vector3(0, 0.19, 0), 0.17, 0.14, &"trim", 16, Basis.IDENTITY, 0.24)
	c.vcyl(Vector3(0, 0.33, 0), 0.246, 0.58, &"paint_blue", 16, Basis.IDENTITY, 0.285)
	c.vcyl(Vector3(0, 0.91, 0), 0.3, 0.51, &"paint_red", 16)
	c.vcyl(Vector3(0, 1.42, 0), 0.3, 0.13, &"paint_blue", 16, Basis.IDENTITY, 0.156)
	c.vcyl(Vector3(0, 1.55, 0), 0.12, 0.12, &"trim", 12)
	for y in [0.39, 0.82, 1.39]:
		c.vcyl(Vector3(0, y, 0), 0.258 if y < 0.5 else 0.304, 0.045, &"paint_white", 16)
	for side in [-1, 1]:
		var face := Basis(Vector3.RIGHT, side * PI * 0.5)
		c.vcyl(Vector3(0, 1.15, side * 0.183), 0.222, 0.12, &"trim", 24, face)
		for i in 3:
			c.vcyl(Vector3(0, 1.15, side * (0.303 + 0.005 * i)), 0.199 - 0.064 * i, 0.005, &"paint_red" if i == 1 else &"paint_white", 24, face)
	c._flush_mesh()
	var mesh := (c.get_node("Mesh") as MeshInstance3D).mesh
	c.free()
	return mesh

func add_lift(floor_y: float) -> void:
	_floor_y = floor_y
	if _lift != null:
		return
	_lift = MeshInstance3D.new()
	var piston := CylinderMesh.new()
	piston.height = 1.0
	piston.top_radius = 0.08
	piston.bottom_radius = 0.08
	piston.material = ChunkMats.get_mat(&"steel")
	_lift.mesh = piston
	add_child(_lift)

func _part(mesh: Mesh, pos: Vector3, key: StringName, zone: int, radius: float, height: float) -> void:
	var mat := _material(key)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if mesh is SphereMesh:
		mesh.radius = radius
		mesh.height = radius * 2.0
		mi.material_override = mat
		mi.position = pos
	else:
		for i in mesh.get_surface_count():
			if mesh.surface_get_material(i) == ChunkMats.get_mat(key):
				mi.set_surface_override_material(i, mat)
	_pivot.add_child(mi)
	var hb := Hitbox.new()
	hb.zone = zone
	hb.damageable = damageable
	var cs := CollisionShape3D.new()
	if zone == WeaponDef.Zone.BODY:
		var c := CapsuleShape3D.new()
		c.radius = radius
		c.height = height
		cs.shape = c
	else:
		var s := SphereShape3D.new()
		s.radius = radius
		cs.shape = s
	hb.add_child(cs)
	hb.position = pos
	_pivot.add_child(hb)
	_bodies.append(hb)
	hb.add_to_group(AimAssist.GROUP)

func _material(key: StringName) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()   # own flat paint: every dummy flashes on its own
	mat.albedo_color = ChunkMats.tint_of(key)
	mat.roughness = 0.72
	mat.emission = Color("ffc169") if key == &"paint_white" else Color("f49e78")
	mat.emission_energy_multiplier = 0.0
	_mats.append(mat)
	return mat

# ---------------------------------------------------------------- Launchable contract

func is_launched() -> bool:
	return mode == Mode.RAGDOLL or mode == Mode.RECOVER

func is_suspended() -> bool:
	return mode == Mode.RAGDOLL and local_time.has_effect(&"suspend")

func can_be_targeted() -> bool:
	return mode != Mode.GONE

func aim_point() -> Vector3:
	if is_launched() and not _parts.is_empty():
		return _parts[1].global_position
	return global_position + Vector3(0, 1.0, 0)

## Enter the physical state with `vel` (true m/s). info.tags are remembered until the dummy stands up again.
func launch(vel: Vector3, info: Dictionary = {}) -> void:
	if mode == Mode.GONE:
		return
	launch_tags = Launch.merge_tags(launch_tags, info.get("tags", []))
	_enter_ragdoll()
	var s := local_time.scale
	for p in _parts:
		p.linear_velocity = vel * s
		p.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 5.0 * s
	local_time.clear(&"suspend")
	_age = 0.0
	_grounded = 0.0

## Lash hold: float in the air at the lash time scale for `duration` real seconds.
func suspend(duration: float) -> void:
	if mode != Mode.RAGDOLL:
		return
	local_time.push(&"suspend", tuning.lash_hold_scale, duration)
	var impulse := Launch.hold_impulse(_parts[1].linear_velocity, local_time.scale)
	for p in _parts:
		p.linear_velocity += impulse
	_grounded = 0.0

# ---------------------------------------------------------------- ragdoll

func _build_rig() -> void:
	_rig_root = Node3D.new()
	_rig_root.name = "Rig"
	_rig_root.top_level = true
	add_child(_rig_root)
	var mats := {"body": _material(&"paint_red"), "head": _material(&"paint_white"), "limb": _material(&"paint_blue")}
	_parts = DummyRig.build(_rig_root, global_transform, self, local_time, mats, damageable)
	for p in _parts:
		p.touched.connect(_on_touched)

func _set_standing(on: bool) -> void:
	_pivot.visible = on
	_sb.collision_layer = 8 if on else 0
	for hb in _bodies:
		hb.collision_layer = 2 if (on and damageable.alive) else 0

func _enter_ragdoll() -> void:
	if _parts.is_empty():
		_build_rig()
	if _tween != null:
		_tween.kill()
		_tween = null
	var was := mode
	mode = Mode.RAGDOLL
	_set_standing(false)
	_rig_root.visible = true
	_fade_t = -1.0
	for i in _parts.size():
		var p := _parts[i]
		if was == Mode.STAND:
			p.global_transform = global_transform * Transform3D(Basis.IDENTITY, DummyRig.stand_pose(i))
		for mi in p.meshes:
			mi.scale = Vector3.ONE
		p.visible = true
		p.freeze = false
		# The parked limbs lie where he fell last. A new place reaches the physics only with the next tick, the layer at once: for one
		# tick a limb lay at the player's feet with the full speed of the hook. So the place goes through first.
		p.force_update_transform()
		p.collision_layer = DummyRig.LAYER_RAG
		p.collision_mask = DummyRig.MASK_RAG
		p.hitbox.collision_layer = 2 if damageable.alive else 0
		p.set_meta(&"lt_prev", local_time.scale)
	if not damageable.alive:
		_register_dead()

func _deactivate_rig() -> void:
	for p in _parts:
		p.freeze = true
		p.linear_velocity = Vector3.ZERO
		p.angular_velocity = Vector3.ZERO
		p.collision_layer = 0
		p.collision_mask = 0
		p.hitbox.collision_layer = 0
	if _rig_root != null:
		_rig_root.visible = false

func _register_dead() -> void:
	if _dead_ragdoll:
		return
	_dead_ragdoll = true
	_dead_t = 0.0
	for p in _parts:
		p.hitbox.collision_layer = 0
	_dead_ragdolls.append(self)
	_dead_ragdolls = _dead_ragdolls.filter(func(d): return is_instance_valid(d) and d._dead_ragdoll)
	while _dead_ragdolls.size() > tuning.max_dead_ragdolls:
		var old = _dead_ragdolls.pop_front()
		old._dead_t = old.tuning.dead_fade_after   # over budget: oldest starts fading now

func _physics_process(dt: float) -> void:
	match mode:
		Mode.RAGDOLL:
			_tick_ragdoll(dt)
		Mode.RECOVER:
			_tick_recover(dt)

func _tick_ragdoll(dt: float) -> void:
	var s := local_time.scale
	var alive := damageable.alive
	var susp := alive and local_time.has_effect(&"suspend")
	var g := tuning.ragdoll_gravity * (0.12 if susp else 1.0)
	for p in _parts:
		local_time.sync_body(p, g, 0.0 if susp else 0.05, 1.0 if susp else 0.3)   # no braking while held: the carry momentum is kept
	_age += dt * s
	for c in _pending:
		_handle_contact(c)
	_pending.clear()
	if alive:
		_flail_t -= dt * s
		if _flail_t <= 0.0:
			_flail_t = 0.1
			for i in range(3, _parts.size()):
				var a := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
				_parts[i].apply_torque_impulse(a * tuning.flail_torque * _parts[i].mass * 0.05 * s)
		if _floor_touch and _parts[1].linear_velocity.length() < 3.0 * maxf(s, 0.2):
			_grounded += dt * maxf(s, 0.2)
		elif not _floor_touch:
			_grounded = maxf(0.0, _grounded - dt)
		if not susp and (_grounded >= tuning.recover_delay or _age >= tuning.launch_timeout):
			_start_recover()
	else:
		_dead_t += dt
		if _fade_t < 0.0 and _dead_t >= tuning.dead_fade_after:
			_fade_t = 0.0
		if _fade_t >= 0.0:
			_fade_t += dt
			var k := clampf(1.0 - _fade_t / tuning.dead_fade_time, 0.0, 1.0)
			for p in _parts:
				for mi in p.meshes:
					mi.scale = Vector3.ONE * k
			if k <= 0.0:
				_vanish()
	_floor_touch = false

func _start_recover() -> void:
	mode = Mode.RECOVER
	_rec_t = 0.0
	var pel := _parts[0].global_position
	var q := PhysicsRayQueryParameters3D.create(pel + Vector3(0, 0.5, 0), pel + Vector3(0, -4.0, 0), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var gy: float = hit["position"].y if not hit.is_empty() else pel.y - 0.9
	global_position = Vector3(pel.x, gy, pel.z)
	_rec_from.clear()
	_rec_to.clear()
	for i in _parts.size():
		var p := _parts[i]
		_rec_from.append(p.global_transform)
		_rec_to.append(global_transform * Transform3D(Basis.IDENTITY, DummyRig.stand_pose(i)))
		p.freeze = true
		p.linear_velocity = Vector3.ZERO
		p.angular_velocity = Vector3.ZERO
	local_time.clear(&"suspend")

func _tick_recover(dt: float) -> void:
	_rec_t += dt * maxf(local_time.scale, 0.3) / tuning.recover_blend
	var k := smoothstep(0.0, 1.0, minf(_rec_t, 1.0))
	for i in _parts.size():
		_parts[i].global_transform = _rec_from[i].interpolate_with(_rec_to[i], k)
	if _rec_t >= 1.0:
		_finish_recover()

func _finish_recover() -> void:
	mode = Mode.STAND
	_deactivate_rig()
	_reset_springs()
	_set_standing(true)
	launch_tags = []

func _vanish() -> void:
	mode = Mode.GONE
	_deactivate_rig()
	_dead_ragdolls.erase(self)
	_dead_ragdoll = false
	_pivot.visible = false
	_set_standing(false)
	_pivot.visible = false
	get_tree().create_timer(0.3).timeout.connect(_respawn)

func _reset_springs() -> void:
	_fall = 0.0
	_tilt = 0.0
	_tilt_v = 0.0
	_shove = 0.0
	_shove_v = 0.0
	_pivot.basis = Basis.IDENTITY
	_pivot.position = Vector3.ZERO

# ---------------------------------------------------------------- impacts

func _on_touched(part: RagPart, col: Object, n: Vector3, speed: float) -> void:
	_pending.append([part, col, n, speed])   # no physics changes inside the physics callback

func _handle_contact(c: Array) -> void:
	var part: RagPart = c[0]
	var col: Object = c[1]
	var n: Vector3 = c[2]
	var speed: float = c[3]
	if col == null or not is_instance_valid(col):
		return
	if col is Node and (col as Node).is_in_group(&"hazard") and damageable.alive:
		var hz := str((col as Node).get("hazard_type")) if (col as Node).get("hazard_type") != null else "hazard"
		damageable.take_damage(damageable.max_health * 10.0, {"source": "hazard", "environment": hz, "point": part.global_position,
				"dir": part._prev_vel.normalized(), "impulse": 0.0, "tags": Launch.merge_tags(launch_tags, ["environment:" + hz])})
		return
	if absf(n.y) > 0.65:
		_floor_touch = true
		return
	if speed < tuning.impact_min_speed or not damageable.alive:
		return
	var tick := Engine.get_physics_frames()
	if tick - _last_impact_tick < IMPACT_GAP_TICKS:
		return
	_last_impact_tick = tick
	var dir := part._prev_vel.normalized()
	var amount := (speed - tuning.impact_min_speed) * tuning.impact_damage_per_mps + 1.0
	var tags := launch_tags
	var other := _dummy_of(col)
	if other != null and other != self:
		tags = Launch.merge_tags(tags, ["dummy_collision"])
		if other.mode == Mode.STAND:
			other.launch(dir * speed * tuning.chain_launch_factor + Vector3(0, 3.0, 0), {"tags": Launch.merge_tags(launch_tags, ["dummy_collision"])})
			other.damageable.take_damage(amount * 0.5, {"source": "impact", "dir": dir, "point": part.global_position, "impulse": 0.0, "tags": Launch.merge_tags(launch_tags, ["dummy_collision"])})
	elif col is Node and (col as Node).has_method("on_impact"):
		(col as Node).call("on_impact", speed, {"tags": launch_tags, "dir": dir, "point": part.global_position})
		tags = Launch.merge_tags(tags, ["environment:prop"])
	else:
		tags = Launch.merge_tags(tags, ["environment:wall"])
	damageable.take_damage(amount, {"source": "impact", "environment": "wall", "dir": dir, "point": part.global_position, "impulse": 0.0, "tags": tags})
	Sfx.play(&"hit_body", 0.1, clampf((speed - 7.0) * 0.3, 0.0, 6.0))

static func _dummy_of(col: Object) -> TargetDummy:
	if col is RagPart:
		return (col as RagPart).owner_dummy as TargetDummy
	if col is Node and (col as Node).has_meta(&"dummy_owner"):
		return (col as Node).get_meta(&"dummy_owner") as TargetDummy
	return null

# ---------------------------------------------------------------- damage reactions

func _on_damaged(_a: float, info: Dictionary) -> void:
	_hit_zone = info.get("zone", WeaponDef.Zone.BODY)
	_flash = 0.16
	info["tags"] = Launch.merge_tags(info.get("tags", []), launch_tags)   # carried tags reach Events.hit / killed (same dict)
	if is_launched():
		_nudge_from_hit(info)
		return
	var d: Vector3 = info.get("dir", Vector3.ZERO)
	d.y = 0.0
	if d.length() < 0.01:
		return
	_dir_local = (global_basis.inverse() * d.normalized())
	_dir_local.y = 0.0
	_dir_local = _dir_local.normalized()
	var head: bool = info.get("zone", WeaponDef.Zone.BODY) == WeaponDef.Zone.HEAD
	var imp: float = float(info.get("impulse", 1.0)) * (1.8 if info.get("lethal", false) else 1.0)
	_tilt_v += (7.5 if head else 5.5) * imp
	_shove_v += (1.7 if head else 1.2) * imp

func _nudge_from_hit(info: Dictionary) -> void:
	var imp: float = float(info.get("impulse", 0.0))
	if imp <= 0.0 or mode != Mode.RAGDOLL or _parts.is_empty():
		return
	var pt: Vector3 = info.get("point", _parts[1].global_position)
	var best: RagPart = _parts[1]
	for p in _parts:
		if p.global_position.distance_to(pt) < best.global_position.distance_to(pt):
			best = p
	best.apply_impulse((info.get("dir", Vector3.ZERO) as Vector3) * imp * 4.0 * local_time.scale, pt - best.global_position)

func _process(delta: float) -> void:
	var d := delta * local_time.scale
	if mode == Mode.STAND:
		var steps := maxi(1, ceili(d / 0.008))
		var h := d / steps
		for i in steps:
			_tilt_v += (-K * _tilt - C * _tilt_v) * h
			_tilt += _tilt_v * h
			_shove_v += (-K * _shove - C * _shove_v) * h
			_shove += _shove_v * h
		var axis := Vector3.UP.cross(_dir_local)
		if axis.length() > 0.001:
			_pivot.basis = Basis(axis.normalized(), _tilt + _fall)
		_pivot.position = _dir_local * (_shove + _fall * 0.2)
	if _lift != null:
		var extension := maxf(0.001, global_position.y - _floor_y)
		_lift.visible = mode == Mode.STAND and extension > 0.01 and damageable.alive
		_lift.position.y = -extension * 0.5
		_lift.scale.y = extension
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - d)
		for i in _mats.size():
			var lit := (i == _hit_zone or (i >= 2 and is_launched())) and _flash > 0.0
			_mats[i].emission_enabled = lit
			_mats[i].emission_energy_multiplier = 1.6 * _flash / 0.16 if lit else 0.0

func _on_died(_info: Dictionary) -> void:
	drop_ammo()
	for hb in _bodies:
		hb.set_deferred("monitorable", false)
		hb.collision_layer = 0
	if mode == Mode.STAND:
		_tween = create_tween()
		_tween.tween_property(self, "_fall", PI * 0.5, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_tween.tween_interval(RESPAWN_TIME - 0.35)
		_tween.tween_callback(_respawn)
	else:
		if mode == Mode.RECOVER:
			_enter_ragdoll()   # unfreeze the blend, corpse goes limp
		local_time.clear(&"suspend")
		_register_dead()

## One-time ammo drop where the dummy stood (despawns on its own; collected by walking over it).
func drop_ammo() -> void:
	var drop := AmmoDrop.new()
	drop.name = "AmmoDrop"
	get_parent().add_child(drop)
	drop.global_position = global_position + Vector3(0.0, 0.05, 0.0)
	if is_launched() and not _parts.is_empty():
		drop.global_position = _parts[0].global_position

func _respawn() -> void:
	if mode == Mode.GONE:
		transform = _home
	mode = Mode.STAND
	_dead_ragdoll = false
	_fade_t = -1.0
	_dead_ragdolls.erase(self)
	if not _parts.is_empty():
		_deactivate_rig()
	local_time.clear_all()
	local_time.scale = 1.0
	launch_tags = []
	_reset_springs()
	damageable.reset()
	_pivot.visible = true
	_sb.collision_layer = 8
	for hb in _bodies:
		hb.collision_layer = 2
		hb.monitorable = true
	respawned.emit()

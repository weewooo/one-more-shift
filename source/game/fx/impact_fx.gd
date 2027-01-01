class_name ImpactFx
extends RefCounted
## Surface and character feedback share fixed particle and decal budgets.

const POWER := {&"pump": 1.0, &"sniper": 0.9, &"revolver": 0.75, &"ar": 0.55, &"smg": 0.32,
	&"dmr": 0.82, &"lmg": 0.66, &"carbine": 0.49, &"pistol": 0.4,
	&"midge": 0.3, &"splitter": 1.0, &"ridgeback": 0.8, &"tacker": 0.38}
const Trails := preload("res://game/fx/blood_trails.gd")
const Profile := preload("res://game/fx/gore_profile.gd")
const Forms := preload("res://game/fx/blood_fx.gd")
var _detail_budget := Profile.new()
var _remote_budget := Profile.new()
var _trails: Trails
const ZONE_WEIGHT := {&"head": 1.33, &"belly": 1.12, &"torso": 1.0, &"arm_l": 0.79, &"arm_r": 0.79, &"leg_l": 0.9, &"leg_r": 0.9}
var _pellet_frame := -1
var _pellet_targets := {}
var _flow := preload("res://game/fx/blood_flow.gd").new()
var _shards := {}

var pools: FxPools
var decals: DecalPool
var tuning: FxTuning
var counts := {"metal": 0, "concrete": 0, "wood": 0, "glass": 0, "blood": 0, "landing": 0}

## Hole and dust are drawn large enough to be seen across a hall. Right in front of the eyes the same size fills the
## picture, so both shrink with the way to the camera: [metres, share], straight lines between.
const CLOSE: Array[Vector2] = [Vector2(0.7, 0.24), Vector2(1.5, 0.36), Vector2(3.0, 0.58), Vector2(8.0, 1.0)]

static func close_share(metres: float) -> float:
	var last := CLOSE[0]
	for step in CLOSE:
		if metres <= step.x:
			return step.y if step.x <= last.x else remap(metres, last.x, step.x, last.y, step.y)
		last = step
	return last.y

func _near(pos: Vector3) -> float:
	var cam := pools.get_viewport().get_camera_3d() if pools.is_inside_tree() else null
	return close_share(cam.global_position.distance_to(pos)) if cam != null else 1.0

func bullet(collider: Object, pos: Vector3, normal: Vector3, with_decal := true, gun: WeaponDef = null) -> StringName:
	var kind := FxSurface.of(collider)
	counts[kind] += 1
	var n := normal.normalized() if not normal.is_zero_approx() else Vector3.UP
	var size := (0.5 + float(POWER.get(gun.id, 0.5)) if gun else 1.0) * _near(pos)
	match kind:
		&"metal":
			_sparks(pos, n, size)
			if with_decal:
				decals.add("hole", pos + n * 0.01, n, tuning.decal_size * size * 0.7)
		&"wood":
			_chips(kind, pos, n, size)
			_dust(pos, n, size, true)
			if with_decal:
				decals.add("hole", pos + n * 0.01, n, tuning.decal_size * size)
		&"glass":
			_chips(kind, pos, n, size)
		_:
			_chips(kind, pos, n, size)
			_dust(pos, n, size, false)
			_sparks(pos, n, size * 0.55)
			if with_decal:
				decals.add("hole", pos + n * 0.01, n, tuning.decal_size * size)
	return kind

func _sparks(pos: Vector3, n: Vector3, size: float) -> void:
	var p := pools.emit("spark", pos + n * 0.02, n)
	if p:
		var reduced := bool(FxQuality.read_setting(&"flash_reduction"))
		p.amount_ratio = 0.3 if reduced else minf(size, 1.0)
		var m := p.process_material as ParticleProcessMaterial
		m.initial_velocity_max = tuning.spark_speed * clampf(size, 0.55, 1.35)
		m.scale_min = 0.2
		m.scale_max = 0.45 if reduced else 0.85 * size

func _dust(pos: Vector3, n: Vector3, size: float, wood: bool) -> void:
	var p := pools.emit("dust", pos + n * 0.03, n)
	if p:
		var m := p.process_material as ParticleProcessMaterial
		var near := 1.0 - _near(pos)
		m.color = Color(0.86, 0.66, 0.46) if wood else Color(0.96, 0.98, 1.0).lerp(Color("b8b4a9"), near)
		p.amount_ratio = 1.0 - 0.5 * near       # up close fewer flakes, gone sooner
		p.speed_scale = 1.0 + near
		m.scale_min = tuning.dust_size * size * 0.18
		m.scale_max = tuning.dust_size * size * (0.4 if wood else 0.5)
		m.initial_velocity_max = (1.3 if wood else 2.0) * size

func _chips(kind: StringName, pos: Vector3, n: Vector3, size: float) -> void:
	# Stone and wood share the existing splinter ring. Each surface keeps one reusable mesh.
	var glass := kind == &"glass"
	var wood := kind == &"wood"
	var p := pools.emit("glass" if glass else "splinter", pos + n * 0.03, n)
	if not p:
		return
	if not _shards.has(kind):
		var chip := PrismMesh.new()
		chip.left_to_right = 0.18
		chip.size = Vector3(0.055, 0.095, 0.009) if glass else Vector3(0.022, 0.14, 0.013) if wood else Vector3(0.06, 0.04, 0.043)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.58, 0.74, 0.8, 0.68) if glass else Color(0.52, 0.32, 0.16) if wood else Color(0.52, 0.5, 0.46)
		mat.roughness = 0.14 if glass else 0.82
		if glass:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.emission_enabled = true
			mat.emission = Color(0.42, 0.55, 0.6)
			mat.emission_energy_multiplier = 0.35
		chip.material = mat
		_shards[kind] = chip
	p.draw_pass_1 = _shards[kind]
	var m := p.process_material as ParticleProcessMaterial
	m.initial_velocity_max = (5.0 if glass or wood else 3.3) * size
	m.particle_flag_align_y = wood
	m.spread = 65.0 if glass else 46.0
	m.scale_max = minf(1.35, size)
	m.angular_velocity_min = -420.0
	m.angular_velocity_max = 420.0

## Select one actual ray for both the entry and the exit. Never combine a head
## normal with the point of a separate arm or abdominal cluster.
static func hit_site(info: Dictionary) -> Dictionary:
	var zones: Dictionary = info.get("pellet_zones", {})
	var contacts: Dictionary = info.get("pellet_contacts", {})
	var points: Dictionary = info.get("pellet_points", {})
	var best := &""
	var peak := 0.0
	for key in zones:
		var score := float(zones[key]) * float(ZONE_WEIGHT.get(key, 1.0))
		if score > peak and (contacts.has(key) or points.has(key)):
			peak = score
			best = key
	if contacts.has(best):
		return contacts[best]
	if points.has(best):
		return {"point": points[best]}
	return info

## Visual strength only. The weapon has already applied damage and range falloff.
static func pellet_power(info: Dictionary, pellets: int) -> float:
	var zones: Dictionary = info.get("pellet_zones", {})
	if zones.is_empty():
		return 1.0
	var peak := 0.0
	for key in zones:
		peak = maxf(peak, float(zones[key]) * float(ZONE_WEIGHT.get(key, 1.0)))
	return clampf(0.08 + (0.32 * float(info.get("pellet_hits", 1)) + 0.65 * peak) / maxi(1, pellets), 0.08, 1.2)

func track_bleed(source: Node3D, velocity: Vector3, amount: float, mode_id: StringName = Profile.OFF) -> void:
	if pools.quality.blood_slots <= 4 or decals.max_count < 8 or "decals" in FxPools.skip or FxQuality.gore() < 0.75:
		return
	if not is_instance_valid(_trails):
		_trails = Trails.new()
		pools.add_child(_trails)
		_trails.setup(decals)
	_trails.track(source, velocity, amount, mode_id)

func character_hit(target: Node, info: Dictionary, gore: float) -> void:
	if target is TargetDummy:
		# Training props have no flesh or anatomical reactions.
		bullet(target, info.point, info.get("normal", Vector3.UP), false, info.get("weapon"))
		return
	# The helmet break already produces a flash and sparks at the actual helmet.
	if info.get("kiln_secondary", false) or info.get("helmet", false) or (gore <= 0.01 and not info.get("armor", false)):
		return
	var gun := info.get("weapon") as WeaponDef
	if gun and gun.pellets > 1 and target:
		# A pump shot sends all pellets in one tick. Keep one surface query per victim.
		var frame := Engine.get_physics_frames()
		if frame != _pellet_frame:
			_pellet_targets.clear()
			_pellet_frame = frame
		var id := target.get_instance_id()
		if _pellet_targets.has(id):
			return
		_pellet_targets[id] = true
	var site := hit_site(info) if gore >= 0.75 else info
	var pt: Vector3 = site["point"]
	var n: Vector3 = site.get("normal", info.get("normal", Vector3.UP))
	if info.get("armor", false):
		_sparks(pt, n, 0.55)
		return
	var power := float(info.get("blast_falloff", 0.7))
	if gun:
		power = POWER.get(gun.id, 0.5) * gun.falloff_mult(info.get("distance", 0.0))
		if gore >= 0.75 and gun.id == &"pump" and info.has("pellet_zones"):
			power *= pellet_power(info, gun.pellets) * 1.28
		elif info.get("zone") == WeaponDef.Zone.HEAD:
			power *= 1.25
	var dir: Vector3 = site.get("dir", info.get("dir", Vector3.ZERO))
	var hazard: String = info.get("environment", "") if info.get("source") == "hazard" else ""
	if gore >= 0.75 and hazard in ["electric", "live_wire"]:
		_sparks(pt, n, 0.7)
		return
	if gore >= 0.75 and (gun or hazard in ["spikes", "press", "fan"]):
		var forward := dir.normalized() if not dir.is_zero_approx() else -n.normalized()
		var strength := gore * (1.22 if hazard == "spikes" else 0.16 + 0.84 * power)
		var corpse: bool = target is Rifleman and target.is_dead() and (info.get("corpse", false) or not info.has("lethal"))
		var stage := clampi(int(info.get("impact_stage", 1)), 1, 3)
		var region := StringName(info.get("impact_region", &"torso"))
		# EnemyTrauma calculates the far intersection of this same pellet cluster.
		var exit_point: Vector3 = info.get("exit_point", pt)
		if not exit_point.is_finite() or exit_point.distance_squared_to(pt) > 0.64:
			exit_point = pt
		var detached := false
		if corpse and gun:
			detached = preload("res://game/fx/gore_parts.gd").on_corpse_hit(target, info, forward, strength)
		if power >= 0.75:
			strength *= 1.25 if corpse else 1.15
		strength *= 1.0 + 0.19 * (stage - 1)
		if detached:
			strength = maxf(strength, 1.25)
		elif info.get("graze", false):
			strength *= float(EnemyTrauma.TUNE.get(&"graze_blood"))      # both come with wt/gore2, without it nobody sets graze
		var mode_id := Profile.OFF
		var priority := false
		if target is Rifleman:
			mode_id = Profile.mode(target, target.config.weapon == &"claws")
			priority = Profile.finisher(info, gun)
		var full := mode_id != Profile.OFF and not Profile.reduced(pools.quality.blood_slots)
		if full:
			strength = minf(1.95, strength * Profile.strength(mode_id, priority))
		burst(exit_point, forward, gun.id if gun else StringName(hazard), strength, {}, hit_key(target, info))
		if full and gun and not corpse:
			# A second fast stream continues the actual exit ray. Do not query
			# the surface twice or attach a mark to another overlapping bone.
			var axis := forward.cross(Vector3.UP).normalized()
			if axis.is_zero_approx():
				axis = Vector3.RIGHT
			var sign_x := -1.0 if counts.blood % 2 == 0 else 1.0
			var angle := 0.35 if mode_id == Profile.ARENA and priority else 0.11
			var plume := (forward + axis * sign_x * angle + Vector3.UP * 0.14).normalized()
			_extra_stream(exit_point, plume, strength, mode_id, priority)
		if target is Rifleman and gun and pools.quality.blood_slots > 4 and not info.get("lethal", false):
			# A short spurt back out of the entry with every hit. The exit spray owns the surface rays and stains.
			if decals.max_count > 0 and not "decals" in FxPools.skip:
				decals.liquid.burst(pt, (n - forward + Vector3.UP * 0.2).normalized(), Forms.FORMS.entry, 0.75 + 0.35 * strength, {}, hit_key(target, info) + 1, socket_of(target, site))
			else:
				blood(pt, (n - forward + Vector3.UP * 0.28).normalized(), strength * 0.5, Vector3.INF, Vector3.UP, true)
		# Bodies that can be cut show the hole and the soaked cloth in their own skin. A stamp on top would only hide it.
		if target is Rifleman and target.trauma.view == null and not detached and (not info.get("lethal", false) or hazard == "spikes"):
			_wound(target, site, pt, n if gun else -forward, strength, stage)
	else:
		spray(pt, n + Vector3.UP * 0.28, gore * power, pt)

## One admission pool for local and replicated supplemental jets. A dense
## crowd never resizes the particle ring or produces a ray for this detail.
func _extra_stream(pos: Vector3, direction: Vector3, strength: float, mode_id: StringName, priority: bool) -> void:
	var slots := pools.quality.blood_slots
	if Profile.reduced(slots) or (mode_id == Profile.ZOMBIE and not priority):
		return
	if _detail_budget.admit(mode_id, priority, slots, Engine.get_physics_frames(), Engine.physics_ticks_per_second):
		blood(pos, direction, minf(strength, 1.6), Vector3.INF, Vector3.UP, true, &"concrete", mode_id)

func confirmed_hit(pos: Vector3, normal: Vector3, amount: float, lethal: bool, head: bool, mode_id: StringName, weapon := &"bullet") -> void:
	if amount <= 0.01 or pools == null or pools.quality == null:
		return
	var slots := pools.quality.blood_slots
	if not _remote_budget.admit(Profile.ONLINE, lethal, slots, Engine.get_physics_frames(), Engine.physics_ticks_per_second):
		return
	var full := mode_id != Profile.OFF and not Profile.reduced(slots)
	var strength := amount * (1.22 if lethal else 1.0)
	if full:
		# The body lies between the shooter and the stain, as on the side that fired.
		burst(pos - normal * 0.12, -normal, weapon, strength)
	else:
		blood(pos, normal, strength)
	if full and (lethal or head):
		_extra_stream(pos, -normal, strength, mode_id, lethal)

## Use an existing animated hitbox. The decal itself stays in the global FIFO.
func _wound(enemy: Rifleman, site: Dictionary, point: Vector3, normal: Vector3, strength: float, stage := 1) -> void:
	if decals.max_count <= 0 or "decals" in FxPools.skip:
		return
	var bone := String(site.get("impact_bone", site.get("hit_bone", ""))).trim_prefix(EnemyRig.P)
	var anchor: BoneAttachment3D
	var closest := INF
	for hb in enemy.hitboxes:
		var socket := hb.get_parent() as BoneAttachment3D
		if not bone.is_empty() and socket.bone_name != EnemyRig.P + bone:
			continue
		var centre := (hb.get_child(0) as CollisionShape3D).global_position
		var distance := point.distance_squared_to(centre)
		if distance < closest:
			closest = distance
			anchor = socket
	if anchor == null:
		return
	var size := clampf(0.055 + strength * 0.16 + 0.028 * (stage - 1), 0.07, 0.33)
	if bone.contains("Arm") or bone.contains("Leg"):
		size *= 0.76
	var mark := decals.add("blood", point, normal, size)
	if mark:
		if stage > 1:
			mark.modulate = Color(mark.modulate * 0.9, 1.0)
		_flow.follow(mark, anchor, size)

## The same number on both PCs of an online match: who was hit, with what, along which line. All three travel with the hit.
static func hit_key(target: Node, info: Dictionary) -> int:
	var gun := info.get("weapon") as WeaponDef
	var line: Vector3 = info.get("dir", Vector3.ZERO)
	return hash([target.equipment_seed if target is Rifleman else 0, String(gun.id) if gun else "", Vector3i((line * 256.0).round())])

## The bone that was hit, for what has to stay with the wound. Null when the body has none.
static func socket_of(target: Node, site: Dictionary) -> Node3D:
	if not target is Rifleman or target.skeleton == null:
		return null
	return target.skeleton.get_node_or_null("Hit" + String(site.get("impact_bone", site.get("hit_bone", ""))).trim_prefix(EnemyRig.P)) as Node3D

## Fine spray plus the liquid itself. `weapon` picks the amount and pattern (BloodFx.FORMS).
func burst(pos: Vector3, direction: Vector3, weapon: StringName, strength: float, known := {}, key := 0, anchor: Node3D = null) -> Dictionary:
	if strength <= 0.01:
		return {}
	blood(pos, direction, strength, Vector3.INF, Vector3.UP, true)
	if decals.max_count > 0 and not "decals" in FxPools.skip:
		return decals.liquid.burst(pos, direction, Forms.form_of(weapon), strength, known, key, anchor)
	return {}

## Older entry for machines and blasts. The liquid finds its own landing place, so `_end` is no longer needed.
func spray(pos: Vector3, normal: Vector3, strength: float, _end: Vector3, wet := false, weapon := &"bullet") -> void:
	if wet:
		burst(pos, normal, weapon, strength)
		return
	blood(pos, normal, strength)
	if strength > 0.01 and decals.max_count > 0 and not "decals" in FxPools.skip:
		decals.liquid.burst(pos, normal, Forms.FORMS.pistol, strength * 0.6)

## The fine spray around a hit. With `floor_hit` it also leaves a stain there.
func blood(pos: Vector3, normal: Vector3, gore: float, floor_hit := Vector3.INF, floor_normal := Vector3.UP, wet := false, surface := &"concrete", detail: StringName = Profile.OFF) -> bool:
	if gore <= 0.01:
		return false
	counts["blood"] += 1
	var strength := minf(gore, 1.0)
	var puff := pools.emit("blood", pos, normal)
	if puff:
		var mat := puff.process_material as ParticleProcessMaterial
		# Reset every per-hit override when the ring cycles back to a lower setting.
		puff.explosiveness = 0.94 if wet else 0.84
		mat.spread = 50.0 - strength * 27.0 if wet else 42.0
		mat.scale_min = 0.012
		mat.initial_velocity_min = 1.8 if wet else 1.0
		var density := sqrt(strength)
		puff.amount_ratio = 0.5 + density * 0.5
		mat.scale_max = 0.020 + 0.022 * density
		mat.initial_velocity_max = 2.4 + 2.2 * strength
		if wet:
			puff.amount_ratio = 0.42 + 0.58 * strength
			var force := clampf(gore, 0.0, 1.45)
			mat.scale_max = 0.022 + 0.026 * sqrt(force)
			mat.initial_velocity_max = 4.0 + 4.8 * force
		if detail != Profile.OFF:
			# Narrow ballistic signature, wider fan for executions, heavier
			# falling drops for infected. Overrides above reset on every reuse.
			puff.amount_ratio = clampf(0.35 + strength * 0.37, 0.3, 0.72)
			mat.scale_min = 0.014
			mat.scale_max = 0.026 + strength * 0.034
			mat.initial_velocity_min = 5.2
			match detail:
				Profile.ZOMBIE:
					mat.spread = 46.0
					mat.initial_velocity_max = 7.0
					mat.scale_max *= 1.32
				Profile.ARENA:
					mat.spread = 28.0
					mat.initial_velocity_max = 10.0 + strength * 4.0
				Profile.ONLINE:
					mat.spread = 16.0
					mat.initial_velocity_max = 8.5
					puff.amount_ratio *= 0.7
				_:
					mat.spread = 7.0 if detail == Profile.DAILY else 12.0
					mat.initial_velocity_max = 8.0 + strength * Profile.reach(detail) * 5.0
		if pools.quality.blood_slots <= 4:
			puff.amount_ratio *= 0.65
	if floor_hit != Vector3.INF and surface != &"glass" and decals.max_count > 0 and not "decals" in FxPools.skip:
		var size := tuning.blood_decal_size * (0.35 + 0.85 * strength) * (0.78 if wet and surface == &"wood" else 1.0)
		decals.liquid.splash(floor_hit, floor_normal, size, floor_hit - pos)
	return true

func landing(pos: Vector3, impact_speed: float) -> bool:
	if impact_speed < tuning.landing_min_speed:
		return false
	counts["landing"] += 1
	pools.emit("landing", pos + Vector3.UP * 0.04, Vector3.UP, clampf(impact_speed / 14.0, 0.6, 1.6))
	return true

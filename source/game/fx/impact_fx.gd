class_name ImpactFx
extends RefCounted
## Surface and character feedback share fixed particle and decal budgets.

const POWER := {&"pump": 1.0, &"sniper": 0.9, &"revolver": 0.75, &"ar": 0.55, &"smg": 0.32,
	&"dmr": 0.82, &"lmg": 0.66, &"carbine": 0.49, &"pistol": 0.4,
	&"midge": 0.3, &"splitter": 1.0, &"ridgeback": 0.8, &"tacker": 0.38}
const Trails := preload("res://game/fx/blood_trails.gd")
const Profile := preload("res://game/fx/gore_profile.gd")
const Palette := preload("res://game/fx/gore/blood_palette.gd")
var _detail_budget := Profile.new()
var _remote_budget := Profile.new()
var _trails: Trails
const ZONE_WEIGHT := {&"head": 1.33, &"belly": 1.12, &"torso": 1.0, &"arm_l": 0.79, &"arm_r": 0.79, &"leg_l": 0.9, &"leg_r": 0.9}
var _pellet_frame := -1
var _pellet_targets := {}
var _drop_mesh: SphereMesh
var _flow := preload("res://game/fx/blood_flow.gd").new()
var _shards := {}

var pools: FxPools
var decals: DecalPool
var tuning: FxTuning
var counts := {"metal": 0, "concrete": 0, "wood": 0, "glass": 0, "blood": 0, "landing": 0}

func bullet(collider: Object, pos: Vector3, normal: Vector3, with_decal := true, gun: WeaponDef = null) -> StringName:
	var kind := FxSurface.of(collider)
	counts[kind] += 1
	var n := normal.normalized() if not normal.is_zero_approx() else Vector3.UP
	var size := 0.5 + float(POWER.get(gun.id, 0.5)) if gun else 1.0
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
		m.color = Color(0.86, 0.66, 0.46) if wood else Color(0.96, 0.98, 1.0)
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
	if info.get("helmet", false) or (gore <= 0.01 and not info.get("armor", false)):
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
	var end := pt + dir * (0.25 + power * 1.6) + Vector3.DOWN * 2.5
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
		var mode_id := Profile.OFF
		var priority := false
		if target is Rifleman:
			mode_id = Profile.mode(target, target.config.weapon == &"claws")
			priority = Profile.finisher(info, gun)
		var full := mode_id != Profile.OFF and not Profile.reduced(pools.quality.blood_slots)
		if full:
			strength = minf(1.95, strength * Profile.strength(mode_id, priority))
		var reach := 1.45 + power * 2.85
		if region == &"head":
			reach *= 1.22
		elif region in [&"legs", &"hips"]:
			reach *= 0.74
		if full and mode_id != Profile.DAILY:
			reach *= Profile.reach(mode_id)
		end = exit_point + forward * reach + Vector3.DOWN * 2.55
		spray(exit_point, forward, strength, end, true)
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
		if target is Rifleman and gun and (power >= 0.75 or stage >= 2) and pools.quality.blood_slots > 4 and not info.get("lethal", false) and mode_id != Profile.ZOMBIE:
			# Short entry fan. The exit spray owns the only surface ray and stain.
			blood(pt, (n - forward + Vector3.UP * 0.28).normalized(), strength * 0.72, Vector3.INF, Vector3.UP, true)
		if target is Rifleman and not detached and (not info.get("lethal", false) or hazard == "spikes"):
			_wound(target, site, pt, n if gun else -forward, strength, stage)
	else:
		spray(pt, n + Vector3.UP * 0.28, gore * power, end)

## One admission pool for local and replicated supplemental jets. A dense
## crowd never resizes the particle ring or produces a ray for this detail.
func _extra_stream(pos: Vector3, direction: Vector3, strength: float, mode_id: StringName, priority: bool) -> void:
	var slots := pools.quality.blood_slots
	if Profile.reduced(slots) or (mode_id == Profile.ZOMBIE and not priority):
		return
	if _detail_budget.admit(mode_id, priority, slots, Engine.get_physics_frames(), Engine.physics_ticks_per_second):
		blood(pos, direction, minf(strength, 1.6), Vector3.INF, Vector3.UP, true, &"concrete", mode_id)

func confirmed_hit(pos: Vector3, normal: Vector3, amount: float, lethal: bool, head: bool, mode_id: StringName) -> void:
	if amount <= 0.01 or pools == null or pools.quality == null:
		return
	var slots := pools.quality.blood_slots
	if not _remote_budget.admit(Profile.ONLINE, lethal, slots, Engine.get_physics_frames(), Engine.physics_ticks_per_second):
		return
	var full := mode_id != Profile.OFF and not Profile.reduced(slots)
	var strength := amount * (1.22 if lethal else 1.0)
	blood(pos, normal, strength, Vector3.INF, Vector3.UP, full)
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

func spray(pos: Vector3, normal: Vector3, strength: float, end: Vector3, wet := false) -> void:
	if decals.max_count <= 0 or "decals" in FxPools.skip:
		blood(pos, normal, strength, Vector3.INF, Vector3.UP, wet)
		return
	var hit := pools.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(pos, end, 1))
	var surface := FxSurface.of(hit.collider) if wet and not hit.is_empty() else &"concrete"
	# Breakable panes must not leave a floating stamp when shattered.
	var stain: Vector3 = Vector3.INF if surface == &"glass" else hit.get("position", Vector3.INF)
	blood(pos, normal, strength, stain, hit.get("normal", Vector3.UP), wet, surface)

func blood(pos: Vector3, normal: Vector3, gore: float, floor_hit := Vector3.INF, floor_normal := Vector3.UP, wet := false, surface := &"concrete", detail: StringName = Profile.OFF) -> bool:
	if gore <= 0.01:
		return false
	counts["blood"] += 1
	var strength := minf(gore, 1.0)
	var puff := pools.emit("blood", pos, normal)
	if puff:
		# A fast leading drop precedes the short fan. Align each tapered shape to its velocity.
		if not _drop_mesh:
			_drop_mesh = SphereMesh.new()
			_drop_mesh.radius = 0.12
			_drop_mesh.height = 0.7
			_drop_mesh.radial_segments = 6
			_drop_mesh.rings = 3
			# Lit like the stains on the floor. Unshaded drops glowed poster red as soon as the exposure opened up in a dark hall.
			var dye := StandardMaterial3D.new()
			dye.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			dye.roughness = 0.6
			dye.metallic_specular = 0.12   # hardly any blue sky on the red
			dye.vertex_color_use_as_albedo = true
			_drop_mesh.material = dye
		var mat := puff.process_material as ParticleProcessMaterial
		if puff.draw_pass_1 != _drop_mesh:
			puff.draw_pass_1 = _drop_mesh
			mat.particle_flag_align_y = true
		# Reset every per-hit override when the ring cycles back to a lower setting.
		puff.explosiveness = 0.94 if wet else 0.84
		mat.spread = 50.0 - strength * 27.0 if wet else 42.0
		mat.scale_min = 0.018
		mat.initial_velocity_min = 1.8 if wet else 1.0
		var density := sqrt(strength)
		puff.amount_ratio = 0.5 + density * 0.5
		var lit := Palette.shade(pools, pos, Vector3.UP)
		mat.color = Color(lit, lit, lit)
		mat.scale_max = 0.045 + 0.065 * density
		mat.initial_velocity_max = 2.4 + 2.2 * strength
		if wet:
			puff.amount_ratio = 0.42 + 0.58 * strength
			var force := clampf(gore, 0.0, 1.45)
			mat.scale_max = 0.07 + 0.11 * sqrt(force)
			mat.initial_velocity_max = 4.0 + 4.8 * force
		if detail != Profile.OFF:
			# Narrow ballistic signature, wider fan for executions, heavier
			# falling drops for infected. Overrides above reset on every reuse.
			puff.amount_ratio = clampf(0.35 + strength * 0.37, 0.3, 0.72)
			mat.scale_min = 0.026
			mat.scale_max = 0.055 + strength * 0.09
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
			# Limit transparent overdraw without resizing live GPU buffers.
			puff.amount_ratio *= 0.65
	if floor_hit != Vector3.INF:
		var size := tuning.blood_decal_size * (0.55 + 1.65 * strength)
		if wet:
			size *= 1.22 + 0.55 * clampf(gore - 0.70, 0.0, 0.75)
			if surface == &"metal":
				size *= 1.16
			elif surface == &"wood":
				size *= 0.78
		var d := decals.add("blood", floor_hit + floor_normal * 0.01, floor_normal, size, Color(1, 1, 1, strength))
		if d:
			_flow.cancel(d)
			var trail := (floor_hit - pos).slide(floor_normal)
			d.size = Vector3(size * 0.68, 0.08, size)
			if trail.length_squared() > 0.01:
				d.basis = Basis.looking_at(trail, floor_normal)
			if wet:
				if trail.length_squared() > 0.20 and floor_normal.y > 0.86 and pools.quality.blood_slots > 4:
					d.texture_albedo = FxTextures.blood("cast", counts.blood)
				_flow.settle(d, size, floor_normal, counts.blood)
	return true

## One flat surface stain, for sprays and spurts of other systems. `amount` is the gore intensity (0 = nothing), `size` in
## metres. With a `direction` the tongues point along it, without one the splat is round.
func splat(pos: Vector3, normal: Vector3, size: float, amount: float, direction := Vector3.ZERO) -> Decal:
	if amount <= 0.01 or size <= 0.0:
		return null
	var n := normal.normalized() if not normal.is_zero_approx() else Vector3.UP
	var mark := decals.add("blood", pos + n * 0.01, n, size * lerpf(0.55, 1.0, clampf(amount, 0.0, 1.0)))
	if mark == null:
		return null
	_flow.cancel(mark)
	var along := direction.slide(n)
	if along.length_squared() > 0.0001:
		mark.basis = Basis.looking_at(along, n)
		mark.texture_albedo = FxTextures.blood("cast", counts.blood)
		mark.size = Vector3(mark.size.x * 0.8, mark.size.y, mark.size.z * 1.2)
	return mark

func landing(pos: Vector3, impact_speed: float) -> bool:
	if impact_speed < tuning.landing_min_speed:
		return false
	counts["landing"] += 1
	pools.emit("landing", pos + Vector3.UP * 0.04, Vector3.UP, clampf(impact_speed / 14.0, 0.6, 1.6))
	return true

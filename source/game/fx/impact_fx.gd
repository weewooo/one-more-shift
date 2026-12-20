class_name ImpactFx
extends RefCounted
## Surface and character feedback share fixed particle and decal budgets.

const POWER := {&"pump": 1.0, &"sniper": 0.9, &"revolver": 0.75, &"ar": 0.55, &"smg": 0.32}
const ZONE_WEIGHT := {&"head": 1.33, &"belly": 1.12, &"torso": 1.0, &"arm_l": 0.79, &"arm_r": 0.79, &"leg_l": 0.9, &"leg_r": 0.9}
var _pellet_frame := -1
var _pellet_targets := {}
var _drop_mesh: PrismMesh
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

## Let the hard fragments lead the slower plume. Each pooled material has its own two-stop fade.
static func soften_onset(mat: ParticleProcessMaterial, phase: float) -> void:
	var ramp := (mat.color_ramp as GradientTexture1D).gradient
	if ramp.get_point_count() == 2:
		var peak := ramp.get_color(0)
		ramp.add_point(phase, peak)
		ramp.set_color(0, Color(peak, 0.0))

func _dust(pos: Vector3, n: Vector3, size: float, wood: bool) -> void:
	var p := pools.emit("dust", pos + n * 0.03, n)
	if p:
		var m := p.process_material as ParticleProcessMaterial
		soften_onset(m, 0.14)
		m.color = Color(0.82, 0.55, 0.32, 0.54) if wood else Color(0.9, 0.92, 0.96, 0.82)
		m.scale_min = 0.08
		m.scale_max = tuning.dust_size * size * (0.62 if wood else 1.0)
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

func character_hit(target: Node, info: Dictionary, gore: float) -> void:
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
		var corpse: bool = target is Rifleman and target.is_dead() and not info.has("lethal")
		var detached := false
		if corpse and gun:
			detached = preload("res://game/fx/gore_parts.gd").on_corpse_hit(target, info, forward, strength)
		if power >= 0.75:
			strength *= 1.25 if corpse else 1.15
		end = pt + forward * (1.45 + power * 2.85) + Vector3.DOWN * 2.55
		spray(pt, forward, strength, end, true)
		if target is Rifleman and gun and power >= 0.75 and pools.quality.blood_slots > 4 and not info.get("lethal", false):
			# Short entry fan. The exit spray owns the only surface ray and stain.
			blood(pt, (n - forward + Vector3.UP * 0.28).normalized(), strength * 0.72, Vector3.INF, Vector3.UP, true)
		if target is Rifleman and not detached and (not info.get("lethal", false) or hazard == "spikes"):
			_wound(target, site, pt, n if gun else -forward, strength)
	else:
		spray(pt, n + Vector3.UP * 0.28, gore * power, end)

## Use an existing animated hitbox. The decal itself stays in the global FIFO.
func _wound(enemy: Rifleman, site: Dictionary, point: Vector3, normal: Vector3, strength: float) -> void:
	if decals.max_count <= 0 or "decals" in FxPools.skip:
		return
	var bone := String(site.get("hit_bone", "")).trim_prefix(EnemyRig.P)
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
	var size := clampf(0.055 + strength * 0.16, 0.07, 0.26)
	var mark := decals.add("blood", point, normal, size)
	if mark:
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

func blood(pos: Vector3, normal: Vector3, gore: float, floor_hit := Vector3.INF, floor_normal := Vector3.UP, wet := false, surface := &"concrete") -> bool:
	if gore <= 0.01:
		return false
	counts["blood"] += 1
	var strength := minf(gore, 1.0)
	var puff := pools.emit("blood", pos, normal)
	if puff:
		# A fast leading drop precedes the short fan. Align each tapered shape to its velocity.
		if not _drop_mesh:
			_drop_mesh = PrismMesh.new()
			_drop_mesh.size = Vector3(0.52, 1.45, 0.34)
			_drop_mesh.left_to_right = 0.32
			var dye := StandardMaterial3D.new()
			dye.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			dye.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			dye.vertex_color_use_as_albedo = true
			_drop_mesh.material = dye
		var mat := puff.process_material as ParticleProcessMaterial
		if puff.draw_pass_1 != _drop_mesh:
			puff.draw_pass_1 = _drop_mesh
			mat.particle_flag_align_y = true
		# Reset every per-hit override when the ring cycles back to a lower setting.
		puff.explosiveness = 0.94 if wet else 0.84
		mat.spread = 50.0 - strength * 27.0 if wet else 42.0
		mat.scale_min = 0.043 if wet else 0.03
		mat.initial_velocity_min = 1.8 if wet else 1.0
		var density := sqrt(strength)
		puff.amount_ratio = 0.5 + density * 0.5
		mat.color = Color(0.63, 0.34, 0.3, density)
		mat.scale_max = 0.045 + 0.065 * density
		mat.initial_velocity_max = 2.4 + 2.2 * strength
		if wet:
			puff.amount_ratio = 0.42 + 0.58 * strength
			mat.color = Color(1.48, 0.8, 0.71, 1.0)
			var force := clampf(gore, 0.0, 1.45)
			mat.scale_max = 0.092 + 0.135 * sqrt(force)
			mat.initial_velocity_max = 4.0 + 4.8 * force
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
				_flow.settle(d, size, floor_normal, counts.blood)
	return true

func landing(pos: Vector3, impact_speed: float) -> bool:
	if impact_speed < tuning.landing_min_speed:
		return false
	counts["landing"] += 1
	pools.emit("landing", pos + Vector3.UP * 0.04, Vector3.UP, clampf(impact_speed / 14.0, 0.6, 1.6))
	return true

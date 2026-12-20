extends RefCounted
## Owned by one actor, bounded by the rig's anatomical regions. This never changes
## health, score, ammo, damage flags, or the number of hits in a trigger pull.
var loads := {}

static func key_for(bone: String) -> StringName:
	var region := EnemyLook.region_of(bone)
	if region == &"legs":
		return &"leg_l" if bone.begins_with("Left") else &"leg_r"
	return region

func advance(bone: String, load_value: float, limit: float) -> int:
	if bone.is_empty() or load_value <= 0.0 or limit <= 0.0:
		return 0
	var key := key_for(bone)
	var before := float(loads.get(key, 0.0))
	var total := minf(limit, before + minf(load_value, limit * 0.5))
	loads[key] = total
	return 3 if total >= limit else (2 if before > 0 else 1)

## The entry point is supplied by the weapon ray. Intersect the actual animated
## sphere or Y-capsule in its own frame, including both hemispherical ends.
## Using the far root avoids a second physics query and hitting the next actor.
static func exit_distance(p: Vector3, d: Vector3, radius: float, half_axis: float) -> float:
	var far := 0.0
	var radial := Vector2(p.x, p.z)
	var along := Vector2(d.x, d.z)
	var a := along.length_squared()
	if half_axis > 0.0 and a > 0.000001:
		var b := radial.dot(along)
		var det := b * b - a * (radial.length_squared() - radius * radius)
		if det >= 0.0:
			var side := (sqrt(det) - b) / a
			if absf(p.y + d.y * side) <= half_axis:
				far = maxf(far, side)
	for sign_y: float in [-1.0, 1.0]:
		var cap := p - Vector3.UP * sign_y * half_axis
		var b := cap.dot(d)
		var det := b * b - cap.length_squared() + radius * radius
		if det >= 0.0:
			var end := sqrt(det) - b
			if (cap.y + d.y * end) * sign_y >= 0.0:
				far = maxf(far, end)
	return far

static func mark_exit(info: Dictionary, shape: CollisionShape3D, site: Dictionary) -> void:
	if shape == null or not site.has("point") or not site.has("dir"):
		return
	var radius := 0.0
	var half_axis := 0.0
	if shape.shape is CapsuleShape3D:
		var capsule := shape.shape as CapsuleShape3D
		radius = capsule.radius
		half_axis = maxf(0.0, capsule.height * 0.5 - radius)
	elif shape.shape is SphereShape3D:
		radius = (shape.shape as SphereShape3D).radius
	else:
		return
	var point := shape.to_local(site.point)
	var direction: Vector3 = site.dir
	if direction.is_zero_approx() or not direction.is_finite() or not point.is_finite():
		return
	var axis := (shape.global_basis.inverse() * direction).normalized()
	var depth := exit_distance(point, axis, radius, half_axis)
	if depth > 0.002 and depth <= 2.0 * (radius + half_axis) + 0.01:
		info["exit_point"] = shape.to_global(point + axis * depth)

func record(info: Dictionary, actor: Rifleman, physical_bone: PhysicalBone3D = null) -> void:
	var gun := info.get("weapon") as WeaponDef
	if gun == null or info.get("armor", false) or info.get("helmet", false):
		return
	var site := ImpactFx.hit_site(info)
	var bone := String(site.get("hit_bone", info.get("hit_bone", ""))).trim_prefix(EnemyRig.P)
	if bone.is_empty() or not actor.physical.by_name.has(bone):
		return
	info["impact_bone"] = bone
	info["impact_region"] = EnemyLook.region_of(bone)
	var strength := gun.damage * gun.falloff_mult(float(info.get("distance", 0.0)))
	var limit := actor.config.trauma_threshold
	var hits: Dictionary = info.get("pellet_zones", {})
	var contacts: Dictionary = info.get("pellet_contacts", {})
	if contacts.is_empty():
		info["impact_stage"] = advance(bone, strength, limit)
	else:
		# Each zone is sampled once, irrespective of how many pellets touched it.
		for zone in contacts:
			var part := String(contacts[zone].get("hit_bone", "")).trim_prefix(EnemyRig.P)
			if not actor.physical.by_name.has(part):
				continue
			var stage := advance(part, strength * int(hits.get(zone, 1)), limit)
			if part == bone:
				info["impact_stage"] = stage
	var collider: Node = physical_bone
	if collider == null:
		collider = actor.skeleton.get_node_or_null("Hit" + bone + "/Hitbox")
	if collider != null and collider.get_child_count() > 0:
		mark_exit(info, collider.get_child(0) as CollisionShape3D, site)

extends RefCounted
## Split only after death. The original skeleton continues to drive the remaining clothing.
const PARTS := ["Core", "LeftArm", "RightArm", "LeftUpLeg", "RightUpLeg", "Head"]
const KITS := [
	[
		preload("res://game/enemies/gore/operator_Core.res"),
		preload("res://game/enemies/gore/operator_LeftArm.res"),
		preload("res://game/enemies/gore/operator_RightArm.res"),
		preload("res://game/enemies/gore/operator_LeftUpLeg.res"),
		preload("res://game/enemies/gore/operator_RightUpLeg.res"),
		preload("res://game/enemies/gore/operator_Head.res"),
	],
	[
		preload("res://game/enemies/gore/masked_Core.res"),
		preload("res://game/enemies/gore/masked_LeftArm.res"),
		preload("res://game/enemies/gore/masked_RightArm.res"),
		preload("res://game/enemies/gore/masked_LeftUpLeg.res"),
		preload("res://game/enemies/gore/masked_RightUpLeg.res"),
		preload("res://game/enemies/gore/masked_Head.res"),
	]
]
const LIMIT := 14
const PELLET_PARTS := {&"head": 5, &"arm_l": 1, &"arm_r": 2, &"leg_l": 3, &"leg_r": 4}

static func cuts(info: Dictionary, strength: float, sk: Skeleton3D) -> Array:
	if strength < 0.5:
		return []
	var machine: bool = info.get("source") == "hazard" and info.get("environment") in ["press", "fan"]
	if machine and FxQuality.gore() < 0.75:
		return []
	if info.get("source") == "explosion" or machine:
		# Only a directly exposed grenade victim receives this flag. A chain
		# explosion inherits the score tags but does not inherit the flag.
		var direct := bool(info.get("player_grenade", false))
		if direct and FxQuality.gore() >= 0.75 and float(info.get("blast_distance", INF)) <= 1.8:
			return [1, 2, 3, 4, 5]
		var origin: Vector3 = info.get("blast_origin", info.get("point", sk.global_position))
		var distances := {}
		for i in range(1, PARTS.size()):
			var idx := sk.find_bone(EnemyRig.P + PARTS[i])
			var joint := sk.to_global(sk.get_bone_global_pose(idx).origin)
			distances[i] = origin.distance_squared_to(joint)
		var order := distances.keys()
		order.sort_custom(func(a, b): return distances[a] < distances[b])
		if machine:
			return order.slice(0, 4 if "roller" in info.get("tags", []) else 2)
		return order.slice(0, clampi(1 + floori((strength - 0.5) * 10.0), 1, 3 if direct else 5))
	var gun := info.get("weapon") as WeaponDef
	if gun == null:
		return []
	if gun.id == &"pump" and info.has("pellet_zones") and FxQuality.gore() >= 0.75:
		var groups: Dictionary = info["pellet_zones"]
		var hit_parts := []
		for key in PELLET_PARTS:
			var threshold := 1.8 if key == &"head" else 2.4
			if float(groups.get(key, 0)) * strength >= threshold:
				hit_parts.append(PELLET_PARTS[key])
		return hit_parts
	if info.get("zone") == WeaponDef.Zone.HEAD:
		return [5] if strength * ImpactFx.POWER.get(gun.id, 0.0) >= 0.5 else []
	if gun.id in [&"pump", &"sniper"]:
		# Use the actual ray collider. Overlapping forearms are often closer to a chest hit than the spine.
		var part := String(info.get("hit_bone", "")).trim_prefix(EnemyRig.P)
		if part.ends_with("Arm") or part.ends_with("Leg"):
			return [(1 if part.ends_with("Arm") else 3) + int(part.contains("Right"))]
	return []

## Character impacts already emit the primary burst. Reserve the rest of a
## small ring for other victims instead of replacing it all on a single kill.
static func extra_jets(blast: bool, intensity: float, slots: int) -> int:
	var cap := 1 if slots <= 4 else 4
	return clampi(roundi((3.0 if blast else 2.0) * intensity), 0, cap)

static func on_death(e: Rifleman, info: Dictionary) -> void:
	var strength := FxQuality.gore() * clampf(info.get("blast_falloff", 1.0), 0.0, 1.0)
	var gun := info.get("weapon") as WeaponDef
	if gun:
		strength *= gun.falloff_mult(info.get("distance", 0.0))
	if strength <= 0.01:
		return
	var blast: bool = info.get("source") == "explosion"
	var machine: bool = info.get("source") == "hazard" and info.get("environment") in ["press", "fan"] and FxQuality.gore() >= 0.75
	if not blast and not machine and gun == null:
		return
	var intensity: float = strength * (1.45 if blast or machine else ImpactFx.POWER.get(gun.id, 0.5))
	var wet: bool = FxQuality.gore() >= 0.75 and (gun != null or machine or info.get("player_grenade", false))
	if wet and gun and gun.id == &"pump" and info.has("pellet_zones"):
		intensity *= ImpactFx.pellet_power(info, gun.pellets) * 1.28
		_abdomen(e, info, strength)
	var site := ImpactFx.hit_site(info) if wet else info
	var pt: Vector3 = site.get("point", e.aim_point())
	var dir: Vector3 = site.get("dir", info.get("dir", Vector3.UP))
	dir = dir.normalized() if not dir.is_zero_approx() else Vector3.UP
	var sever := cuts(info, strength, e.skeleton)
	var fx := e.get_node_or_null("/root/FxDirector")
	if fx != null and fx.impacts != null:
		# Preserve the entry puff. A tight exit fan follows shots, a radial fan follows a blast.
		var jets := extra_jets(blast, intensity, fx.quality.blood_slots)
		var across := dir.cross(Vector3.UP).normalized()
		for i in jets:
			var angle := TAU * i / jets
			var spray := (dir + across * (i - (jets - 1) * 0.5)).normalized()
			var start := pt + spray * 0.12
			if machine:
				var lateral: Vector3 = Vector3.RIGHT if across.is_zero_approx() else across
				var side: float = float(i) - (jets - 1) * 0.5
				if "roller" in info.get("tags", []):
					spray = (dir + lateral * side * 0.34 + Vector3.UP * 0.65).normalized()
				elif info.get("environment") == "fan":
					spray = (dir * 0.65 + lateral * cos(angle) + Vector3.UP * sin(angle)).normalized()
				else:
					spray = Vector3(cos(angle), 0.07, sin(angle)).normalized()
				start = pt
			elif blast:
				spray = (dir * 0.4 + Vector3(cos(angle), 0.25, sin(angle))).normalized()
				start = pt
			elif wet:
				# A short backspray at entry and a narrow fan along the exit trajectory.
				var back := i == 1 and jets > 1
				spray = -dir if back else (dir + across * i * 0.09).normalized()
				start = pt if back else pt + dir * 0.12
			var end := start + spray * (1.0 + intensity * 1.5) + Vector3.DOWN * 3.0
			fx.impacts.spray(start, spray, intensity, end, wet)
	_split(e, sever, dir, intensity, info)

## Physical bone shots come through ImpactFx without a second death event.
static func corpse_part(bone: String, gun: WeaponDef, gore: float) -> int:
	if gore < 0.75 or gun == null or gun.id not in [&"pump", &"sniper"]:
		return 0
	match bone.trim_prefix(EnemyRig.P):
		"LeftArm", "LeftForeArm": return 1
		"RightArm", "RightForeArm": return 2
		"LeftUpLeg", "LeftLeg", "LeftFoot": return 3
		"RightUpLeg", "RightLeg", "RightFoot": return 4
		"Head": return 5
	return 0

static func on_corpse_hit(e: Rifleman, info: Dictionary, dir: Vector3, strength: float) -> bool:
	var index := corpse_part(info.get("hit_bone", ""), info.get("weapon"), strength)
	if index == 0 or not e.is_dead() or e._mesh == null or e.get_tree().get_node_count_in_group(&"gore_parts") >= LIMIT:
		return false
	var kit: Array = KITS[int(e.config.model_path.get_file() == "mercenary_b.glb")]
	if e._mesh.mesh != kit[0]:
		_split(e, [index], dir, strength, info)
		return true
	if index == 5 and e.helmet_on:
		e._knock_helmet(info)
	# Never rebuild the core or regrow an already detached piece.
	for piece in e._gear_meshes:
		if piece.mesh == kit[index]:
			e._gear_meshes.erase(piece)
			piece.get_parent().remove_child(piece)
			piece.skin = null
			_detach(e, piece, index, dir, strength)
			return true
	return false

static func _split(e: Rifleman, sever: Array, dir: Vector3, intensity: float, info: Dictionary) -> void:
	if sever.is_empty() or e._mesh == null:
		return
	var kit: Array = KITS[int(e.config.model_path.get_file() == "mercenary_b.glb")]
	e._mesh.mesh = kit[0]
	if 5 in sever and e.helmet_on:
		e._knock_helmet(info)
	for i in range(1, PARTS.size()):
		var piece := MeshInstance3D.new()
		piece.mesh = kit[i]
		piece.material_override = e._mesh.material_override
		if i not in sever:
			piece.skin = e._mesh.skin
			piece.skeleton = e._mesh.skeleton
			piece.transform = e._mesh.transform
			e._mesh.get_parent().add_child(piece)
			e._gear_meshes.append(piece)
		else:
			_detach(e, piece, i, dir, intensity)

## The rig has a single core. Keep the pelvis and spine intact and bind the exposed
## patch to the moving abdomen at the actual pellet contact, only on lethal hits.
static func _abdomen(e: Rifleman, info: Dictionary, strength: float) -> void:
	var zones: Dictionary = info["pellet_zones"]
	var points: Dictionary = info.get("pellet_points", {})
	var hits := int(zones.get(&"belly", 0))
	if hits * strength < 2.4 or not points.has(&"belly") or e.skeleton == null:
		return
	var sk := e.skeleton
	var site: Dictionary = info.get("pellet_contacts", {}).get(&"belly", {})
	var idx := sk.find_bone(String(site.get("hit_bone", EnemyRig.P + "Spine")))
	if idx < 0:
		return
	var pos := sk.get_bone_global_pose(idx).affine_inverse() * sk.to_local(points[&"belly"])
	var attachment := BoneAttachment3D.new()
	attachment.bone_idx = idx
	sk.add_child(attachment)
	e._gear_meshes.append(_cap(attachment, clampf(0.044 + 0.013 * hits * strength, 0.06, 0.145), pos))

static func _cap(parent: Node3D, radius: float, offset: Vector3) -> MeshInstance3D:
	var cut := MeshInstance3D.new()
	var cap := SphereMesh.new()
	cap.radius = radius
	cap.height = radius * 1.12
	cap.radial_segments = 12
	cap.rings = 5
	cap.material = preload("res://game/fx/gore_cut.tres")
	cut.mesh = cap
	cut.position = offset
	cut.add_to_group(&"gore_wounds")
	parent.add_child(cut)
	return cut

static func _detach(e: Rifleman, piece: MeshInstance3D, i: int, dir: Vector3, intensity: float) -> void:
	# The simulator starts after the death callback. Invisible bones must not prop the torso up.
	var side := "Left" if i % 2 else "Right"
	var segments := ["Head"] if i == 5 else [side + "Arm", side + "ForeArm"] if i < 3 else [side + "UpLeg", side + "Leg", side + "Foot"]
	for key in segments:
		var pb := e.physical.by_name[key] as PhysicalBone3D
		pb.set_deferred("collision_mask", 0)
		pb.set_deferred("collision_layer", 0)
	var sk := e.skeleton
	var bone := sk.find_bone(EnemyRig.P + PARTS[i])
	var socket := BoneAttachment3D.new()
	socket.bone_idx = bone
	sk.add_child(socket)
	var radius := 0.075 if i < 3 or i == 5 else 0.105
	var offset := Vector3.UP * (0.04 if i < 3 else 0.125 if i < 5 else 0.0)
	e._gear_meshes.append(_cap(socket, radius, offset))
	if e.get_tree().get_node_count_in_group(&"gore_parts") >= LIMIT:
		piece.free()
		return
	var rb := RigidBody3D.new()
	rb.collision_layer = 0
	rb.collision_mask = 1
	rb.mass = 2.0 if i < 3 else 4.0
	rb.add_to_group(&"gore_parts")
	var rest := sk.get_bone_global_rest(bone)
	var center := rest.affine_inverse() * piece.mesh.get_aabb().get_center()
	var cs := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = maxf(2.0 * radius, center.y * 1.8)
	cs.shape = shape
	rb.add_child(cs)
	piece.skeleton = NodePath()
	piece.transform = Transform3D(Basis.IDENTITY, -center) * rest.affine_inverse()
	rb.add_child(piece)
	_cap(rb, radius, offset - center)
	e.get_parent().add_child(rb)
	rb.global_transform = sk.global_transform * sk.get_bone_global_pose(bone) * Transform3D(Basis.IDENTITY, center)
	var out := (rb.global_position - e.aim_point()).normalized()
	rb.linear_velocity = (dir * 2.0 + out * 3.5 + Vector3.UP * 3.8) * intensity
	rb.angular_velocity = Vector3(randf_range(-8,8), randf_range(-8,8), randf_range(-8,8))
	e.get_tree().create_timer(5.5).timeout.connect(rb.queue_free)

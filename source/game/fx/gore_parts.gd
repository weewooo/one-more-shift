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
const Profile := preload("res://game/fx/gore_profile.gd")
const PELLET_PARTS := {&"head": 5, &"arm_l": 1, &"arm_r": 2, &"leg_l": 3, &"leg_r": 4}

## Infected have a separate, vertex-painted skin. Never substitute human meshes
## if a streamed or custom actor has no compatible set of cut surfaces.
static func _kit(e: Rifleman) -> Array:
	if e.config.weapon == &"claws":
		var pieces: Array = e._mesh.get_meta(&"infected_parts", [])
		return pieces if pieces.size() == PARTS.size() else []
	return KITS[int(e.config.model_path.get_file() == "mercenary_b.glb")]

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
	if int(info.get("impact_stage", 0)) >= 3 and FxQuality.gore() >= 0.75:
		var damaged := _bone_part(info.get("impact_bone", info.get("hit_bone", "")))
		if damaged > 0:
			return [damaged]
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

## Face is the machinery's local +Z, independent of which side of the room it
## was mounted on. Presses vent through the two open ends of the bed.
static func machine_jet(kind: String, face: Vector3, index: int, count: int) -> Vector3:
	var normal := face.slide(Vector3.UP).normalized()
	if normal.is_zero_approx():
		normal = Vector3.BACK
	var across := Vector3.UP.cross(normal)
	var side := 1.0 if index % 2 == 0 else -1.0
	var spread := index - (count - 1) * 0.5
	match kind:
		"roller":
			return (normal + across * spread * 0.42 + Vector3.UP * 0.53).normalized()
		"fan":
			var angle := TAU * index / maxi(count, 1)
			return (normal * 0.74 + across * cos(angle) + Vector3.UP * sin(angle)).normalized()
		"spikes":
			return (normal * 0.42 + Vector3.DOWN * 0.85 + across * 0.18 * side).normalized()
		_:
			return (across * side + normal * spread * 0.24 + Vector3.UP * 0.07).normalized()

static func _moving_contact(impacts: ImpactFx, hazard: Node3D, kind: String, point: Vector3) -> void:
	var decals := impacts.decals
	if decals == null or decals.max_count < 8 or "decals" in FxPools.skip:
		return
	if kind == "spikes":
		var carrier := hazard.get_node_or_null("Spikes") as MultiMeshInstance3D
		if not carrier or carrier.multimesh == null or carrier.multimesh.instance_count == 0:
			return
		# The tip is ahead of the actual plate. Project along its axis to the
		# tile's mounting plane and follow the carrier through compression.
		var local := carrier.to_local(point)
		local.z = carrier.multimesh.get_instance_transform(0).origin.z
		impacts._flow.moving_stain(decals, carrier, local, Vector3.BACK, 0.84)
	elif kind == "press":
		var ram := hazard.get_node_or_null("Ram") as AnimatableBody3D
		if not ram or ram.get_child_count() == 0:
			return
		var shape := ram.get_child(0) as CollisionShape3D
		if not shape or not shape.shape is BoxShape3D:
			return
		var half := (shape.shape as BoxShape3D).size * 0.5
		var local := shape.to_local(point).clamp(-half, half)
		var side := 1.0 if local.z >= 0.0 else -1.0
		local.z = side * half.z
		local.y = half.y * 0.28
		impacts._flow.moving_stain(decals, shape, local, Vector3.BACK * side, half.y * 0.98)

## Keep the whole ragdoll on screen while the rollers catch the torso.
## This advances on the victim's clock, including any earlier hook or kick.
## The rig stays collidable with scenery. It folds against the teeth and
## drops when the motor stalls, even with blood switched off.
class Intake extends Node:
	signal bite
	var victim: Rifleman
	var mill: Node3D
	var nip: Vector3
	var face: Vector3
	var age := 0.0
	var crushed := false

	func _physics_process(dt: float) -> void:
		if not is_instance_valid(mill) or not mill.is_inside_tree() or not victim.physical.simulating:
			queue_free()
			return
		var cfg := Launch.response
		var speed := victim.local_time.scale
		age += dt * speed
		var t := minf(1.0, age / cfg.intake_seconds)
		var jaw := mill.to_global(nip)
		var anchor := jaw + Vector3.UP * sin(t * PI) * cfg.contact_margin
		var down := smoothstep(cfg.intake_bite, 1.0, t)
		var velocity := ((anchor - victim.physical.aim_point()) * cfg.turn_rate).limit_length(cfg.intake_speed)
		velocity -= face * cfg.secondary_lift
		velocity = velocity.lerp(Vector3.DOWN * cfg.intake_speed, down)
		for bone in victim.physical.bones:
			var pull := clampf(dt * cfg.turn_rate * speed, 0.0, 1.0)
			bone.linear_velocity = bone.linear_velocity.lerp(velocity * speed, pull)
		if not crushed and t >= cfg.intake_bite:
			crushed = true
			bite.emit()
			HazardKit.sfx(mill, jaw, "hazard_press_slam", -5.0)
			if not bool(FxQuality.read_setting(&"flash_reduction")):
				HazardKit.fx(get_tree(), "spark", jaw, face, 0.8)
		if t >= 1.0:
			queue_free()

static func _capture(e: Rifleman, info: Dictionary) -> Intake:
	if info.get("source") != "hazard":
		return null
	var tags: Array = info.get("tags", [])
	var roller := "roller" in tags
	var cfg := Launch.response
	if roller or "lash" in tags or "kick" in tags or "slide_kick" in tags:
		Launch.slowmo(e, &"hazard", cfg.intake_clamp, cfg.recoil_time)
	var id := int(info.get("hazard_id", 0))
	if not roller or not is_instance_id_valid(id):
		return null
	var mill := instance_from_id(id) as Node3D
	if mill == null or not mill.is_inside_tree():
		return null
	var draw := Intake.new()
	draw.name = "RollerIntake"
	draw.victim = e
	draw.mill = mill
	draw.nip = mill.to_local(info.get("point", e.aim_point()))
	draw.face = mill.global_basis.z * (-1.0 if draw.nip.z < 0.0 else 1.0)
	e.add_child(draw)
	return draw

static func _crush(e: Rifleman, sever: Array, face: Vector3, intensity: float, info: Dictionary) -> void:
	if FxQuality.gore() < 0.75 or not e.is_dead() or not e._mesh:
		return
	var kit := _kit(e)
	if kit.is_empty() or e._mesh.mesh == kit[0]:
		return # A later corpse shot got there first.
	_split(e, sever, face, intensity, info)
	var fx := e.get_node_or_null("/root/FxDirector")
	if fx and fx.impacts != null:
		var point: Vector3 = info.get("point", e.aim_point())
		var spray := machine_jet("roller", face, 0, 1)
		fx.impacts.spray(point, spray, intensity, point + spray * 2.0 + Vector3.DOWN * 3.0, true)

static func on_death(e: Rifleman, info: Dictionary) -> void:
	var intake := _capture(e, info)
	var strength := FxQuality.gore() * clampf(info.get("blast_falloff", 1.0), 0.0, 1.0)
	var gun := info.get("weapon") as WeaponDef
	if gun:
		strength *= gun.falloff_mult(info.get("distance", 0.0))
	if strength <= 0.01:
		return
	var blast: bool = info.get("source") == "explosion"
	var kind := String(info.get("environment", "")) if info.get("source") == "hazard" else ""
	if kind == "press" and "roller" in info.get("tags", []):
		kind = "roller"
	# Electrical arcs and scorch already belong to the electrical execution.
	var machine := kind in ["press", "roller", "fan", "spikes"] and FxQuality.gore() >= 0.75
	if not blast and not machine and gun == null:
		return
	var intensity: float = strength * (1.45 if blast or machine else ImpactFx.POWER.get(gun.id, 0.5))
	if kind == "spikes":
		intensity = 0.86 * strength
	var wet: bool = FxQuality.gore() >= 0.75 and (gun != null or machine or info.get("player_grenade", false))
	if wet and gun and gun.id == &"pump" and info.has("pellet_zones"):
		intensity *= ImpactFx.pellet_power(info, gun.pellets) * 1.28
		_abdomen(e, info, strength)
	var site := ImpactFx.hit_site(info) if wet else info
	var pt: Vector3 = site.get("point", e.aim_point())
	var dir: Vector3 = site.get("dir", info.get("dir", Vector3.UP))
	dir = dir.normalized() if not dir.is_zero_approx() else Vector3.UP
	var sever := cuts(info, strength, e.skeleton) if FxQuality.gore() >= 0.75 else []
	if wet and gun and gun.id != &"pump":
		_core_wound(e, info)
	var fx := e.get_node_or_null("/root/FxDirector")
	if fx != null and fx.impacts != null:
		var mode_id := Profile.mode(e, e.config.weapon == &"claws")
		var priority := Profile.finisher(info, gun)
		var full: bool = mode_id != Profile.OFF and not Profile.reduced(fx.quality.blood_slots)
		# Arena finishers emphasize the struck part without changing rig damage,
		# hit attribution or the response impulse of the actual character.
		if full and priority and mode_id == Profile.ARENA and gun and sever.is_empty() and gun.id in [&"pump", &"sniper", &"dmr", &"revolver"] and strength >= 0.8:
			var struck := _bone_part(String(info.get("impact_bone", info.get("hit_bone", ""))))
			if struck > 0 and not info.get("helmet", false) and not info.get("armor", false):
				sever.append(struck)
		if wet and (intensity >= 0.65 or int(info.get("impact_stage", 0)) >= 2):
			var body := e.skeleton.get_node_or_null("HitSpine") as Node3D
			if body == null:
				body = e.skeleton.get_node_or_null("HitSpine2") as Node3D
			if body != null:
				fx.impacts.track_bleed(body, dir, intensity, mode_id if full else Profile.OFF)
		# Preserve the entry puff. A tight exit fan follows shots, a radial fan follows a blast.
		var jets := extra_jets(blast, intensity, fx.quality.blood_slots)
		if mode_id == Profile.ZOMBIE:
			# Keep room in the shared ring for the next infected in a pack.
			jets = mini(jets, 2 if full and priority else 1)
		elif full and mode_id == Profile.ARENA and priority:
			jets = mini(4, jets + 1)
		var face := dir
		if machine:
			var owner_id := int(info.get("hazard_id", 0))
			var hazard: Node3D = instance_from_id(owner_id) as Node3D if is_instance_id_valid(owner_id) else null
			if hazard != null and hazard.is_inside_tree():
				face = hazard.global_basis.z
				if kind == "roller" and hazard.to_local(pt).z < 0:
					face = -face
				if fx.quality.blood_slots > 4:
					_moving_contact(fx.impacts, hazard, kind, pt)
			if kind == "spikes":
				jets = 1 if fx.quality.blood_slots > 4 else 0
		var across := dir.cross(Vector3.UP).normalized()
		for i in jets:
			var angle := TAU * i / jets
			var spray := (dir + across * (i - (jets - 1) * 0.5)).normalized()
			var start := pt + spray * 0.12
			if machine:
				spray = machine_jet(kind, face, i, jets)
				start = pt + spray * 0.025
			elif blast:
				spray = (dir * 0.4 + Vector3(cos(angle), 0.25, sin(angle))).normalized()
				start = pt
			elif wet:
				# A short backspray at entry and a narrow fan along the exit trajectory.
				var back := i == 1 and jets > 1
				spray = -dir if back else (dir + across * i * 0.09).normalized()
				start = pt if back else pt + dir * 0.12
			var end := start + spray * (1.0 + intensity * 1.5) + Vector3.DOWN * 3.0
			var force := intensity
			if full and mode_id == Profile.ARENA and priority:
				force = minf(1.95, intensity * 1.24)
			fx.impacts.spray(start, spray, force, end, wet)
		if full and (blast or machine):
			var accent := machine_jet(kind, face, 0, 1) if machine else dir
			fx.impacts._extra_stream(pt, accent, intensity, mode_id, true)
	if intake:
		intake.bite.connect(_crush.bind(e, sever, intake.face, intensity, info), CONNECT_ONE_SHOT)
	else:
		_split(e, sever, dir, intensity, info)

## Physical bone shots come through ImpactFx without a second death event.
static func corpse_part(bone: String, gun: WeaponDef, gore: float) -> int:
	if gore < 0.75 or gun == null or gun.id not in [&"pump", &"sniper"]:
		return 0
	return _bone_part(bone)

static func _bone_part(bone: String) -> int:
	match bone.trim_prefix(EnemyRig.P):
		"LeftArm", "LeftForeArm": return 1
		"RightArm", "RightForeArm": return 2
		"LeftUpLeg", "LeftLeg", "LeftFoot": return 3
		"RightUpLeg", "RightLeg", "RightFoot": return 4
		"Head", "Neck": return 5
	return 0

static func _part_budget(e: Rifleman) -> int:
	var mode_id := Profile.mode(e, e.config.weapon == &"claws")
	var fx := e.get_node_or_null("/root/FxDirector")
	var low: bool = fx != null and fx.quality != null and Profile.reduced(fx.quality.blood_slots)
	return mini(LIMIT, Profile.part_cap(mode_id, low))

static func on_corpse_hit(e: Rifleman, info: Dictionary, dir: Vector3, strength: float) -> bool:
	if FxQuality.gore() < 0.75 or strength < 0.30:
		return false
	var bone := String(info.get("impact_bone", info.get("hit_bone", "")))
	if e.is_dead():
		_core_wound(e, info)
	var index := corpse_part(bone, info.get("weapon"), strength)
	if index == 0 and int(info.get("impact_stage", 0)) >= 3:
		index = _bone_part(bone)
		strength = maxf(0.82, strength)
	if index == 0 and e.is_dead() and int(info.get("impact_stage", 0)) >= 2:
		# Follow the real struck body, without another kill, new particle system
		# or unbounded stack of overlapping trails at one wound.
		var socket := e.physical.by_name.get(bone.trim_prefix(EnemyRig.P)) as PhysicalBone3D
		var fx := e.get_node_or_null("/root/FxDirector")
		if socket and fx and fx.impacts != null:
			fx.impacts.track_bleed(socket, dir, minf(strength, 0.92))
	if index == 0 or not e.is_dead() or e._mesh == null or e.get_tree().get_node_count_in_group(&"gore_parts") >= _part_budget(e):
		return false
	var kit := _kit(e)
	if kit.is_empty():
		return false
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
	var available := _part_budget(e) - e.get_tree().get_node_count_in_group(&"gore_parts")
	if available <= 0:
		return
	# Keep overflow pieces skinned on the original ragdoll. Never drop a
	# visible body segment merely because the detached-part pool is full.
	sever = sever.slice(0, available)
	var kit := _kit(e)
	if kit.is_empty():
		return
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

## A concentrated hit opens one persistent injury per core, including follow-up
## shots on a moving ragdoll. The rig stays intact for subsequent hit queries.
static func _core_wound(e: Rifleman, info: Dictionary) -> void:
	var weapon := info.get("weapon") as WeaponDef
	var heavy := weapon != null and weapon.id in [&"sniper", &"kiln_scatter"]
	if e.skeleton == null or e.skeleton.has_node("CoreWound"):
		return
	if not heavy and int(info.get("impact_stage", 0)) < 2:
		return
	var bone := String(info.get("impact_bone", info.get("hit_bone", ""))).trim_prefix(EnemyRig.P)
	if bone not in ["Hips", "Spine", "Spine2"]:
		return
	var idx := e.skeleton.find_bone(EnemyRig.P + bone)
	var contact := ImpactFx.hit_site(info)
	if idx < 0 or not contact.has("point"):
		return
	var frame := e.skeleton.global_transform * e.skeleton.get_bone_global_pose(idx)
	var point: Vector3 = contact.point
	var inward: Vector3 = contact.get("dir", info.get("dir", Vector3.ZERO))
	var socket := BoneAttachment3D.new()
	socket.name = "CoreWound"
	socket.bone_idx = idx
	e.skeleton.add_child(socket)
	var offset := frame.affine_inverse() * (point + inward.normalized() * 0.025)
	var cut := _cap(socket, 0.106, offset)
	_expose(cut, frame.basis.inverse() * inward, bone != "Hips")
	e._gear_meshes.append(cut)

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
	attachment.name = "CoreWound"
	attachment.bone_idx = idx
	sk.add_child(attachment)
	var cut := _cap(attachment, clampf(0.044 + 0.013 * hits * strength, 0.06, 0.145), pos)
	var inward: Vector3 = site.get("dir", info.get("dir", Vector3.ZERO))
	var frame := sk.global_transform * sk.get_bone_global_pose(idx)
	_expose(cut, frame.basis.inverse() * inward, true)
	e._gear_meshes.append(cut)

## One cached, faceted set of three broken rib pairs. Local +Z points
## out of the wound. The cut is attached to the struck bone and shares
## visibility and cleanup with its detail, including changing gore settings.
static var _ribs: ArrayMesh

static func exposed_ribs() -> ArrayMesh:
	if _ribs:
		return _ribs
	var model := preload("res://game/world/hazards/trap_profiles.gd").new()
	for side in [-1.0, 1.0]:
		for row in 3:
			var h := (1 - row) * 0.026
			var outside := Vector3(0.092 * side, h - 0.02, 0.022)
			var bend := Vector3(0.055 * side, h - 0.005, 0.071)
			var tip := Vector3(side * (0.014 if row != 1 else 0.034), h, 0.089)
			model.shaft(outside, bend, 0.009, &"ceramic", 6)
			model.shaft(bend, tip, 0.0075, &"ceramic", 6)
			model.shaft(tip, tip + Vector3(-0.008 * side, 0.002, 0.005), 0.004, &"ceramic", 5)
	_ribs = model.mesh()
	return _ribs

static func _expose(cut: MeshInstance3D, inward: Vector3, chest: bool) -> void:
	if not inward.is_zero_approx():
		var dir := inward.normalized()
		cut.basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.96 else Vector3.RIGHT)
	if chest:
		var ribs := MeshInstance3D.new()
		ribs.name = "ExposedRibs"
		ribs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ribs.mesh = exposed_ribs()
		ribs.scale = Vector3.ONE * (cut.mesh as SphereMesh).radius / 0.106
		cut.add_child(ribs)
	cut.scale = Vector3(1.0, 1.36, 0.78)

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
	if i == 5:
		var mask := e.skeleton.get_node_or_null("Carapace") as Node3D
		if mask:
			mask.hide()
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
	var stump := _cap(socket, radius, offset)
	e._gear_meshes.append(stump)
	if i != 5:
		var shard := MeshInstance3D.new()
		var bone_end := CylinderMesh.new()
		bone_end.radial_segments = 7
		bone_end.rings = 1
		bone_end.top_radius = radius * 0.16
		bone_end.bottom_radius = radius * 0.23
		bone_end.height = radius * 1.05
		bone_end.material = HazardMats.get_mat(&"ceramic")
		shard.mesh = bone_end
		shard.position.y = radius * 0.54
		shard.rotation.z = 0.17 if i % 2 else -0.17
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stump.add_child(shard)
	if e.get_tree().get_node_count_in_group(&"gore_parts") >= _part_budget(e):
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
	var kick := clampf(intensity, 0.5, 1.65) * (0.76 if i in [3, 4] else 1.0)
	rb.linear_velocity = (dir * 4.25 + out * 2.65 + Vector3.UP * 3.25) * kick
	rb.angular_velocity = (out.cross(dir) * 9.0 + Vector3(3.0, -4.0, 2.0)) * kick
	var fx := e.get_node_or_null("/root/FxDirector")
	var mode_id := Profile.mode(e, e.config.weapon == &"claws")
	var low: bool = fx != null and fx.quality != null and Profile.reduced(fx.quality.blood_slots)
	if not low and mode_id not in [Profile.OFF, Profile.DAILY]:
		# Detached pieces collide with scenery only. Preserve the authoritative
		# ragdoll velocity and keep the visual impulse bounded even on blasts.
		var factor := 1.24 if mode_id == Profile.ARENA else 0.78 if mode_id == Profile.ZOMBIE else 1.08
		rb.linear_velocity = (rb.linear_velocity * factor).limit_length(13.5)
		rb.angular_velocity = (rb.angular_velocity * factor).limit_length(21.0)
	if fx and fx.impacts != null:
		fx.impacts.track_bleed(rb, rb.linear_velocity, kick, Profile.OFF if low else mode_id)
	e.get_tree().create_timer(Profile.part_lifetime(mode_id, low)).timeout.connect(rb.queue_free)

extends RefCounted
## Death effects and which limbs a blast, a machine or a volley takes. The wounds themselves: EnemyTrauma and WoundView.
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

## Separate limb meshes of a mercenary, for pieces that come off.
static func human_parts(actor: Node) -> Array:
	var cfg := actor.get("config") as EnemyConfig
	return KITS[int(cfg != null and cfg.model_path.get_file() == "mercenary_b.glb")]

const ZONE_OF_PART := {1: &"arm_l", 2: &"arm_r", 3: &"leg_l", 4: &"leg_r", 5: &"head"}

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
	_split(e, sever, face, intensity, info)
	var fx := e.get_node_or_null("/root/FxDirector")
	if fx and fx.impacts != null:
		var point: Vector3 = info.get("point", e.aim_point())
		var spray := machine_jet("roller", face, 0, 1)
		fx.impacts.spray(point, spray, intensity, point, true, &"slice")

static func on_death(e: Rifleman, info: Dictionary) -> void:
	var intake := _capture(e, info)
	e.trauma.record(info, e)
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
	var site := ImpactFx.hit_site(info) if wet else info
	var pt: Vector3 = site.get("point", e.aim_point())
	var dir: Vector3 = site.get("dir", info.get("dir", Vector3.UP))
	dir = dir.normalized() if not dir.is_zero_approx() else Vector3.UP
	var sever := cuts(info, strength, e.skeleton) if FxQuality.gore() >= 0.75 else []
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
		if wet:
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
			var force := intensity
			if full and mode_id == Profile.ARENA and priority:
				force = minf(1.95, intensity * 1.24)
			if blast or machine:
				fx.impacts.spray(start, spray, force, start, wet, &"blast" if blast else StringName(kind))
			elif not wet:
				fx.impacts.spray(start, spray, force, start)
			elif i == 1:
				# The hit itself already threw the exit spray with its stains. A kill adds a little back towards the shooter.
				fx.impacts.burst(start, spray, &"entry", force, {}, 0, ImpactFx.socket_of(e, info))
			else:
				fx.impacts.blood(start, spray, force, Vector3.INF, Vector3.UP, true)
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

## The wound of this shot was recorded before (EnemyPhysical.hit_corpse). True when it tore something off.
static func on_corpse_hit(e: Rifleman, info: Dictionary, dir: Vector3, strength: float) -> bool:
	if FxQuality.gore() < 0.75 or strength < 0.30 or not e.is_dead():
		return false
	if info.has("severed_zone"):
		return true
	var bone := String(info.get("impact_bone", info.get("hit_bone", "")))
	var index := corpse_part(bone, info.get("weapon"), strength)
	if index > 0:
		var name := bone.trim_prefix(EnemyRig.P)
		return e.trauma.sever(e, ZONE_OF_PART[index], WoundModel.kind_of(info), dir, strength, WoundModel.is_low(name))
	if int(info.get("impact_stage", 0)) >= 2:
		# Follow the real struck body, without another kill, new particle system
		# or unbounded stack of overlapping trails at one wound.
		var socket := e.physical.by_name.get(bone.trim_prefix(EnemyRig.P)) as PhysicalBone3D
		var fx := e.get_node_or_null("/root/FxDirector")
		if socket and fx and fx.impacts != null:
			fx.impacts.track_bleed(socket, dir, minf(strength, 0.92))
	return false

static func _split(e: Rifleman, sever: Array, dir: Vector3, intensity: float, info: Dictionary) -> void:
	if e._mesh == null:
		return
	if (5 in sever or e.trauma.is_severed(&"head")) and e.helmet_on:
		e._knock_helmet(info)
	var kind := WoundModel.kind_of(info)
	var hit := String(info.get("impact_bone", info.get("hit_bone", ""))).trim_prefix(EnemyRig.P)
	for i: int in sever:
		var zone: StringName = ZONE_OF_PART[i]
		e.trauma.sever(e, zone, kind, dir, intensity, WoundModel.zone_of(hit) == zone and WoundModel.is_low(hit))
	if e.trauma.view != null:
		# The simulator starts after the death callback and would switch the limb collisions back on.
		e.trauma.view.retire_all.call_deferred()

extends RefCounted
## Turns a killing hit into motion: the row of death_table.gd goes into the ragdoll at the struck bone, a keyed move (InfectedAnim) is the pose
## the dying muscles still aim at. Everything here runs once per death.
const Table := preload("res://game/data/enemies/death_table.gd")

## Plays the death of a zombie that is on its feet or crawling. `carried` = its own speed in m/s. `muscles` = the body may use a muscle place.
## Returns the seconds after which the ragdoll must own the body when it has no muscles (0 = at once).
static func strike(e: Rifleman, info: Dictionary, carried: Vector3, muscles: bool) -> float:
	var body := e.physical
	var dir: Vector3 = info.get("dir", -e.global_basis.z)
	dir = dir.normalized() if not dir.is_zero_approx() else -e.global_basis.z
	var point: Vector3 = info.get("point", body.aim_point())
	var bone := String(info.get("hit_bone", "")).trim_prefix(EnemyRig.P)
	if not body.by_name.has(bone):
		bone = "Head" if int(info.get("zone", 0)) == WeaponDef.Zone.HEAD else "Spine2"
	var region := &"hips" if bone == "Spine" else EnemyLook.region_of(bone)      # the lower spine is the belly
	var kind := Table.class_of(info)
	var distance := 0.0
	var from: Variant = info.get("blast_origin")
	if from is Vector3:
		distance = (from as Vector3).distance_to(point)
	elif e._player_ok():
		distance = e._player.global_position.distance_to(point)
	var row := Table.answer(kind, region, distance)
	var local := e.global_basis.inverse() * dir
	var anim := e.anim as InfectedAnim
	var move := InfectedAnim.death_name(local, region, clampf(row.push / 4.0 + 0.15, 0.0, 1.0), kind in [&"shotgun", &"blast"] and row.reach > 0.5,
			carried.length(), anim.hits_taken() >= 5)
	if region == &"torso" and move in [&"death_gut", &"death_crumple", &"death_many"]:
		move = row.front[randi() % row.front.size()]
	var left := (e.global_basis.inverse() * (point - e.global_position)).x < 0.0
	_push(e, row, dir, bone, region, carried)
	if e.injury.crawling():
		return 0.0
	if muscles:
		e.anim.tree.active = true
		anim.play_death(move, left)
		body.crumple(row.hold)
		var limp := bone if region != &"torso" else ""
		if limp != "":
			body._weak = {limp: 0.02}
			if region == &"legs":      # the struck leg no longer carries anything
				var side := "Left" if bone.begins_with("Left") else "Right"
				body._weak = {side + "UpLeg": 0.05, side + "Leg": 0.0, side + "Foot": 0.0}
		return 0.0
	if carried.length() > 1.0:
		return 0.0
	e.anim.tree.active = true
	anim.play_death(move, left)
	return maxf(0.12, anim.hand_over(move))

static func _push(e: Rifleman, row: Dictionary, dir: Vector3, bone: String, region: StringName, carried: Vector3) -> void:
	var body := e.physical
	var s := e.local_time.scale
	var flat := dir.slide(Vector3.UP).normalized()
	var along: Vector3 = flat * float(row.push) + Vector3.UP * float(row.lift)
	var axis := Vector3.UP.cross(flat)            # tips the body over in the direction of the shot
	var running := carried.length() > Table.RUNS_FROM
	for pb in body.bones:
		var nm := String(pb.bone_name).trim_prefix(EnemyRig.P)
		var leg := nm.ends_with("Leg") or nm.ends_with("Foot")
		# Feet still stand on the floor: they follow later, so that the body goes over instead of sliding off like a statue.
		pb.linear_velocity += along * (0.55 if leg and row.lift < 1.0 else 1.0) * s
		if row.twitch > 0.0 and (nm.ends_with("Arm") or nm in ["Head", "Spine2"]):
			pb.angular_velocity += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * row.twitch * s
	var struck := body.by_name[bone] as PhysicalBone3D
	struck.linear_velocity += dir * row.hit * s
	var chest := body.by_name["Spine2"] as PhysicalBone3D
	var hips := body.by_name["Hips"] as PhysicalBone3D
	match Table.part_of(region):
		&"head":
			struck.angular_velocity += axis * row.whip * 1.6 * s
			chest.angular_velocity += axis * row.whip * 0.35 * s
		&"torso":
			chest.angular_velocity += axis * row.whip * s
		&"hips":
			chest.angular_velocity -= axis * row.whip * s        # belly back, chest over it
			hips.linear_velocity += flat * row.push * 0.5 * s
		&"arm":
			var out := (struck.global_position - hips.global_position).slide(Vector3.UP)
			chest.angular_velocity += Vector3.UP * signf(out.cross(flat).y) * row.whip * 1.4 * s
		&"legs":
			hips.linear_velocity += Vector3.DOWN * 1.1 * s
			chest.angular_velocity -= axis * row.whip * 0.6 * s
	if running:
		# Feet stop, everything above them does not: goes down over its own speed.
		var trip := Vector3.UP.cross(carried.normalized()) * minf(carried.length() * Table.TRIP, 7.0) * s
		chest.angular_velocity += trip
		hips.angular_velocity += trip * 0.7
		for foot in ["LeftFoot", "RightFoot"]:
			if body.by_name.has(foot):
				(body.by_name[foot] as PhysicalBone3D).linear_velocity -= carried * 0.6 * s

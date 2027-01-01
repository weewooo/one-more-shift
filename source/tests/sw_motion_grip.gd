extends Node
## Measure the gun in hand space on the exact physics frame that the pose changes.

func _ready() -> void:
	seed(72)
	var arena := preload("res://game/world/enemy_arena.tscn").instantiate() as EnemyArena
	arena.spawn_on_start = false
	arena.build_hazards = false
	add_child(arena)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 34.0
	cam.global_position = Vector3(-19.5, 1.55, 15)
	cam.look_at(Vector3(-15, 1, 15))
	cam.current = true
	var targets: Array[Rifleman] = []
	for i in 3:
		var e := preload("res://game/enemies/rifleman.tscn").instantiate() as Rifleman
		e.ai_enabled = false
		e.skin_b = i == 1
		arena.add_child(e)
		e.global_position = Vector3(-15, 0.1, 13.45 + 1.55 * i)
		e.rotation.y = PI * 0.5
		targets.append(e)
	for tick in 65:
		await get_tree().physics_frame
	var holder := (arena.get_node("Player") as Player).weapon_holder
	seed(7)
	for i in targets.size():
		var e := targets[i]
		e.damageable.health = 1000.0
		var gun := load("res://game/data/weapons/%s.tres" % ["smg", "revolver", "sniper"][i]) as WeaponDef
		var point := e.skeleton.get_node("HitSpine2/Hitbox").get_child(0).global_position as Vector3
		holder._cast(point - Vector3.RIGHT * 0.8, Vector3.RIGHT, gun)
	var peak := 0.0
	var guarding: Array[Rifleman] = []
	var ok := true
	for tick in 64:
		await get_tree().physics_frame
		for e in targets:
			var r := _point(e, "RightHandMiddle1")
			var l := _point(e, "LeftHandMiddle1")
			peak = maxf(peak, r.distance_to(Vector3(0, 0.04, 0)))
			if tick == 13:
				if e.damageable.health >= 1000.0:
					printerr("Shot missed target ", e.get_index(), " at tick ", tick)
					ok = false
				if e.look.holding:
					guarding.append(e)
				elif absf(l.y - 0.07) >= 0.005:
					printerr("Support hand off grip ", e.get_index(), " local=", l)
					ok = false
			# Allow the reach to finish, then check the palm against the actual wound.
			if tick == 36 and e in guarding:
				var wound := e.look._wound_xy
				var palm := e.skeleton.get_bone_global_pose(e.skeleton.find_bone("mixamorig_LeftHand"))
				var world := e.skeleton.to_global(palm * Vector3(0, 0.078, 0))
				var target := e.trunk_frame() * Vector3(wound.x, wound.y, -0.175)
				var error := world.distance_to(target)
				print("Wound palm error (m): ", error)
				if not e.look.holding or error > 0.05:
					printerr("Support hand missed wound ", e.get_index())
					ok = false
		if tick == 13 and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var tag := OS.get_cmdline_user_args()[0]
			assert(tag in ["before", "after"])
			var path := "res://docs/reports/SWARM/motion/" + tag + "_hit.jpg"
			ok = img.get_size() == Vector2i(2560, 1440) and img.save_jpg(path, 0.94) == OK and ok
			print(path, " ", img.get_size())
	print("Peak grip lag (m): ", peak)
	if guarding.is_empty() or guarding.size() == targets.size():
		printerr("Expected both guarded and two-handed poses")
		ok = false
	# Exercise the non-lethal knockdown from the close-range bot encounter after
	# saving the original hit frame. The shooter must keep the gun until death.
	var actor := targets[0]
	var body := actor._gear.find_child("Body", true, false) as MeshInstance3D
	var far := actor._gear.find_child("DistantWeapon", true, false) as MeshInstance3D
	ok = ok and body != null and far != null and far.visibility_range_begin > 0.0 \
		and body.visibility_range_end == far.visibility_range_begin and body.custom_aabb == far.custom_aabb
	var arm := actor.physical.by_name["RightForeArm"] as PhysicalBone3D
	actor.launch(Vector3(7, 4, 0), {"tags": ["kick"]})
	var reach := 0.0
	for tick in 16:
		await get_tree().physics_frame
		ok = ok and actor.mode == Rifleman.Mode.RAGDOLL and actor.damageable.alive and actor._gear.is_visible_in_tree()
		reach = maxf(reach, arm.global_position.distance_to(actor._gear.global_position))
	print("Airborne forearm-to-grip distance (m): ", reach)
	for e in targets:
		e.queue_free()
	await get_tree().physics_frame
	var poses_ok := await _weapon_poses(arena, cam)
	poses_ok = _check_attachments() and poses_ok
	AudioDirector.quit_game(int(not ok or not poses_ok or peak > 0.001 or reach > 0.55))

## Capture actual gameplay rigs under the same light and camera in each pose.
## Separate the controlled model comparison from the live impacts above.
func _weapon_poses(arena: EnemyArena, cam: Camera3D) -> bool:
	var row: Array[Rifleman] = []
	var ok := true
	for role in [&"rifleman", &"grenadier", &"marksman", &"flanker", &"shotgunner", &"sentinel", &"heavy", &"marksman_dmr"]:
		var e := preload("res://game/enemies/rifleman.tscn").instantiate() as Rifleman
		e.ai_enabled = false
		e.skin_b = role == &"grenadier"
		e.variant = &"marksman" if role == &"marksman_dmr" else role
		if role == &"marksman_dmr":
			e.equipment_seed = 1
		arena.add_child(e)
		e.set_physics_process(false)
		row.append(e)
		var id := e.config.weapon
		if role == &"marksman_dmr":
			ok = ok and id == &"dmr"
		var far := e._gear.find_child("DistantWeapon", true, false) as MeshInstance3D
		if role == &"marksman":
			var scope := e._gear.find_child("Scope", true, false) as MeshInstance3D
			ok = ok and id == &"sniper" and e._gear.scene_file_path.ends_with("/sniper.glb")
			ok = ok and scope != null and scope.visible and scope.mesh.get_surface_count() == 2
			for hidden in ["RedDot", "IronFront", "IronRear"]:
				var piece := e._gear.find_child(hidden, true, false) as Node3D
				ok = ok and (piece == null or not piece.visible)
		else:
			ok = ok and e._gear.scene_file_path == RevolverView.MODELS[id].path
		for p in e._gear.find_children("*", "MeshInstance3D", true, false):
			var part := p as MeshInstance3D
			if part.get_parent() == far.get_parent() and part != far:
				ok = ok and part.visibility_range_end == far.visibility_range_begin and part.custom_aabb == far.custom_aabb
	for label in ["front", "profile", "run", "impact", "range24", "range32"]:
		var dist := 24.0 if label == "range24" else (32.0 if label == "range32" else 4.5)
		cam.fov = 11.0 if dist > 10.0 else 53.0
		cam.global_position = Vector3(-19.5, 1.4, 16.45)
		cam.look_at(Vector3(-19.5 + dist, 1.0, 16.45))
		cam.reset_physics_interpolation()
		for i in row.size():
			var e := row[i]
			e.global_position = Vector3(-19.5 + dist, 0, 13.75 + 1.35 * i)
			e.rotation.y = PI / 2.0 if label == "front" else (0.0 if label == "profile" else 0.7)
			var running: bool = label == "run"
			var hit: bool = label == "impact"
			if label == "range24":
				e.anim.end_hit()
			if hit:
				e.anim.play_hit(&"hit_front", 0.7)
				e.look.react(&"torso", Vector3.BACK, 1.0)
			for tick in (14 if hit else 68):
				var dt := 1.0 / 120.0
				e._aim_w = e.anim.set_locomotion(Vector3.FORWARD * 4.6 if running else Vector3.ZERO, not running and not hit, dt)
				e.anim.advance(dt)
				e.look.step(dt)
			e.look.apply()
			if e._aim_w > 0.95:
				e.look.aim_correct(e._right_hand, e._left_hand, e.global_position + Vector3.UP * 1.4 - e.global_basis.z * 16.0, e._aim_w)
			var axis := e.skeleton.global_basis * (e.skeleton.get_bone_global_pose(e._left_hand).origin - e.skeleton.get_bone_global_pose(e._right_hand).origin)
			axis = e.look.clear_vest(axis.normalized(), e._aim_w)
			var initial := Basis.looking_at(axis, Vector3.RIGHT if absf(axis.normalized().y) > 0.98 else Vector3.UP)
			e._fit_grip(0 if dist < 25.0 else 1)
			e.look.level_head(e.config.head_max_lean_deg)
			e._update_gear()
			e.reset_physics_interpolation()
			var grip := _point(e, "RightHandMiddle1").distance_to(Vector3(0, 0.04, 0))
			var support := _point(e, "LeftHandMiddle1").distance_to(Vector3(0, 0.07, -e._support_reach))
			# Reconstruct the shoulder anchor before vest clearance. Measure the actual
			# fitted grip against that target, including the permitted turn at rest.
			var trunk := e.trunk_frame()
			var frame := e._gear.global_basis.orthonormalized()
			var hand := e._gear.to_global(Vector3(0, 0.04, 0))
			var shoulder := e._gear.to_global(_point(e, "RightArm"))
			var height := lerpf(-0.115, -0.021, e._aim_w) - (0.023 if e._masked_rig else 0.0)
			var ideal := shoulder + initial * Vector3(0.008, height, -e._stock_reach)
			var clear: Vector3 = EnemyLook.clear_trunk(initial, ideal, trunk.origin, trunk.basis, e._gun_hull, 0.5 * (1.0 - e._aim_w))[1]
			var stock := absf((clear - hand).dot(frame.z))
			print(label, " ", e.config.role, " grip / support / shoulder errors (m): ", Vector3(grip, support, stock))
			ok = ok and grip < 0.001 and support < 0.025 and stock < 0.01
		if DisplayServer.get_name() != "headless":
			await get_tree().physics_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var tag := OS.get_cmdline_user_args()[0]
			var path := "res://docs/reports/SWARM/motion/%s_%s.jpg" % [tag, label]
			ok = img.get_size() == Vector2i(2560, 1440) and img.save_jpg(path, 0.94) == OK and ok
			print(path, " ", img.get_size())
	return ok

## Exercise all six shared attachment IDs on each firearm without relying on
## the seeded loadout. Measure the muzzle after the model's grip offset.
func _check_attachments() -> bool:
	var ok := true
	for id: StringName in EnemySkin.GUNS:
		var bare := EnemySkin.gun(id)
		var base := (bare.find_child("Muzzle", true, false) as Node3D).position
		bare.free()
		for selection in [["brake", "brace"], ["extension", "wrap"], ["rail", "quickgrip"]]:
			var fitted := EnemySkin.gun(id, selection)
			var tip := (fitted.find_child("Muzzle", true, false) as Node3D).position
			var parts := fitted.get_node_or_null(^"Attachments")
			var far := fitted.find_child("DistantWeapon", true, false) as MeshInstance3D
			if id not in preload("res://game/weapons/attachment_catalog.gd").WEAPONS:
				var rejected: bool = parts == null and fitted.get_meta(&"attachment_ids") == [] and tip.is_equal_approx(base)
				if not rejected:
					printerr("Unsupported attachment accepted ", id, " ", selection)
				ok = ok and rejected
				fitted.free()
				continue
			var valid: bool = parts != null and fitted.get_meta(&"attachment_ids") == selection
			if parts != null:
				var meshes := parts.find_children("*", "MeshInstance3D", true, false)
				valid = valid and not meshes.is_empty()
				for piece in meshes:
					valid = valid and piece.visibility_range_end == far.visibility_range_begin
			if selection.has("brake") or selection.has("extension"):
				valid = valid and tip.z < base.z and absf(far.mesh.get_aabb().position.z + far.position.z - tip.z) < 0.001
			else:
				valid = valid and tip.is_equal_approx(base)
			if not valid:
				printerr("Attachment mismatch ", id, " ", selection, " at ", tip)
			ok = ok and valid
			fitted.free()
	return ok

func _point(e: Rifleman, bone: String) -> Vector3:
	var t := e.skeleton.get_bone_global_pose(e.skeleton.find_bone("mixamorig_" + bone))
	return e._gear.to_local(e.skeleton.to_global(t.origin))

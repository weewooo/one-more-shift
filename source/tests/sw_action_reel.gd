extends Node
## Silent in-engine demonstrations at a fixed 30 fps. Actors are placed between takes only.
## Inputs, hitscans, recoil, wound IK, kick trajectory and contact detonation use live gameplay.
const U := preload("res://tests/combat_util.gd")
const OUT := "user://sw_action/posters/"
const TEMP := "user://sw_action/"
var pl: Player
var holder: WeaponHolder
var data := {}
var valid := true
var tick := 0
var poster := {}

func _ready() -> void:
	if DisplayServer.get_name() == "headless" or OS.get_environment("FPS_NO_MOUSE_LOCK") != "1":
		get_tree().quit(2)
		return
	_run.call_deferred()

func _run() -> void:
	seed(1988)
	GameSettings.set_value(&"fps_cap", 30, false)
	GameSettings.set_value(&"fov", 74.0, false)
	Loadout.reset(false)
	Loadout.set_slots(&"ar", &"pump")
	var world := preload("res://game/world/gen/endless_rooms.tscn").instantiate()
	world.set("seed_override", 28)
	world.set("enemies", false)
	add_child(world)
	pl = world.get("player") as Player
	holder = pl.weapon_holder
	for dir: String in [OUT, TEMP]:
		if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir)) != OK:
			AudioDirector.quit_game(2)
			return
	data = {"fps": 30, "base_fov": 74, "weapon": holder.state().def.id, "seed": 28, "gore": FxQuality.gore()}
	await _settle(32)
	await _roll()
	await _wounds()
	if OS.get_environment("ACTION_BARREL") == "1":
		await _barrel()
	data["poster_frames"] = poster
	data["recorded_frames"] = tick
	data["valid"] = valid
	var f := FileAccess.open(OUT + "capture.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "  ") + "\n")
	f.close()
	print("ACTION_DIR ", ProjectSettings.globalize_path(TEMP))
	print("ACTION_RESULT ", JSON.stringify(data))
	AudioDirector.quit_game(0 if valid else 1)

func _settle(frames: int) -> void:
	for i in frames:
		OS.delay_msec(15)
		await RenderingServer.frame_post_draw

func _record(label: String, frame: int, cover := false) -> void:
	OS.delay_msec(14)
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null or image.get_size() != Vector2i(2560, 1440):
		valid = false
		return
	if cover and not poster.has(label):
		poster[label] = frame
		if image.save_jpg(OUT + label + ".jpg", 0.965) != OK:
			valid = false
	image.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
	if image.save_jpg(TEMP + "%s_%04d.jpg" % [label, frame], 0.96) != OK:
		valid = false
	tick += 1

func _roll() -> void:
	var state := holder.state()
	var start := pl.global_position
	var mag := state.mag
	var reserve := state.reserve
	var first := -1
	var max_dip := 0.0
	for i in 84:
		await get_tree().physics_frame
		match i:
			7: Input.action_press("fire")
			24: Input.action_release("fire")
			34:
				mag = state.mag
				reserve = state.reserve
				Input.action_press("move_forward")
				Input.action_press("move_left")
				Input.action_press("combat_roll")
			36:
				Input.action_release("combat_roll")
				Input.action_release("move_left")
				Input.action_release("move_forward")
		await _record("roll", i, i == 40)
		max_dip = maxf(max_dip, pl.camera_rig._roll_dip)
		if pl.locomotion.is_rolling() and first < 0:
			first = i
			data["roll_first_mag"] = state.mag
			data["roll_first_reserve"] = state.reserve
	var distance := start.distance_to(pl.global_position)
	var good: bool = first >= 0 and state.mag == state.mag_cap() and state.mag > mag and state.mag + state.reserve == mag + reserve and distance > 3.8
	data["roll"] = {"frames": 84, "first_frame": first, "before_mag": mag, "before_reserve": reserve, "mag": state.mag, "reserve": state.reserve, "distance_m": distance, "dip_m": max_dip, "ok": good}
	print("ACTION_ROLL ", data["roll"])
	valid = valid and good

func _look_at(point: Vector3, weight: float) -> void:
	var rig := pl.camera_rig
	var d := (point - rig.camera.global_position).normalized()
	rig.yaw = lerp_angle(rig.yaw, atan2(-d.x, -d.z), weight)
	rig.pitch = lerpf(rig.pitch, asin(d.y), weight)

func _aim_point(enemy: Rifleman, bone: String) -> Vector3:
	var h := enemy.skeleton.get_node("Hit" + bone + "/Hitbox") as Hitbox
	return (h.get_child(0) as CollisionShape3D).global_position

func _visible_target(e: Rifleman, names: Array) -> Vector3:
	var eye := pl.camera_rig.camera.global_position
	for bone: String in names:
		var p := _aim_point(e, bone)
		for dy: float in [0.0, -0.083, 0.061]:
			var aim := p + Vector3.UP * dy
			var q := PhysicsRayQueryParameters3D.create(eye, aim, 3)
			q.collide_with_areas = true
			var hb := e.get_world_3d().direct_space_state.intersect_ray(q).get("collider") as Hitbox
			if hb and hb.damageable == e.damageable and String(hb.get_parent().name) == "Hit" + bone:
				return aim
	return _aim_point(e, names[0])

func _wounds() -> void:
	U.place(pl, Vector3(1.13, 0.04, -3.13))
	var e := preload("res://game/enemies/rifleman.tscn").instantiate() as Rifleman
	e.position = Vector3(0, 0.03, -1.24)
	e.ai_enabled = false
	add_child(e)
	U.aim(pl, Vector3(0, 1.16, -1.24))
	await _settle(20)
	var initial := e.damageable.health
	var guard := false
	var limp := 0.0
	var max_stride := 0.0
	var contact := Vector3.ZERO
	var marks := 0
	var min_mark := INF
	var max_mark := 0.0
	var hits: Array = []
	e.damageable.damaged.connect(func(amount: float, info: Dictionary) -> void:
		hits.append({"frame": tick - 84, "amount": amount, "bone": str(info.get("hit_bone", ""))}))
	var director := get_node("/root/FxDirector")
	var pool := director.get("decals") as DecalPool
	for i in 125:
		await get_tree().physics_frame
		if i < 15:
			_look_at(_visible_target(e, ["Spine", "Spine2"]), 0.44)
		elif i >= 35 and i <= 50:
			_look_at(_visible_target(e, ["LeftUpLeg", "RightUpLeg", "LeftLeg"]), 0.33)
		elif i >= 52:
			_look_at(e.global_position + Vector3.UP * 1.0, 0.11)
		if i == 14 or i == 50:
			Input.action_press("fire")
		if i == 15 or i == 51:
			Input.action_release("fire")
		if i == 56:
			contact = e.global_position
			e.ai_enabled = true
		await _record("wound", i, i == 23)
		guard = guard or (e.look._guard_age > 0.24 and e.look._guard_age < 0.36 and e._aim_w < 0.55)
		limp = maxf(limp, absf(e.look.limp()))
		if i > 56 and absf(e.look.limp()) > 0.2:
			max_stride = maxf(max_stride, e.global_position.distance_to(contact))
		if pool:
			for mark in pool._decals:
				if mark.has_meta(&"blood_flow"):
					marks += 1
					if absf(mark.basis.y.y) < 0.5:
						min_mark = minf(min_mark, mark.size.z)
						max_mark = maxf(max_mark, mark.size.z)
	var good: bool = e.damageable.alive and initial > e.damageable.health and limp > 0.5 and guard
	data["wound"] = {"frames": 125, "hits": hits, "guard_window": guard, "limp_weight": limp, "limp_displacement_m": max_stride, "flow_seen": marks > 0, "wall_mark_span_m": [min_mark if is_finite(min_mark) else 0.0, max_mark], "ok": good}
	print("ACTION_WOUND ", data["wound"])
	valid = valid and good
	e.queue_free()
	await _settle(4)

func _barrel() -> void:
	U.place(pl, Vector3(-2, 0.04, -7.25))
	var drum := ExplosiveBarrel.new()
	drum.position = Vector3(-2, 0.48, -5.58)
	add_child(drum)
	# The top-level camera follows the player's new pose on the first rendered frame.
	await _settle(11)
	U.aim(pl, drum.global_position)
	await _settle(9)
	var kicked := -1
	var hit := -1
	var distance := 0.0
	var origin := drum.global_position
	var cause := {}
	drum.damageable.died.connect(func(info: Dictionary) -> void: cause["source"] = str(info.get("source", "")))
	for i in 95:
		await get_tree().physics_frame
		if i == 16:
			Input.action_press("kick")
		if i == 18:
			Input.action_release("kick")
		if i >= 18 and i < 49:
			_look_at(Vector3(-2, 1.5, -0.5), 0.16)
		await _record("barrel", i, (hit >= 0 and i == hit + 3) or i == 76)
		if drum._kicked and kicked < 0:
			kicked = i
		if drum._exploded and hit < 0:
			hit = i
		if hit < 0:
			distance = maxf(distance, drum.global_position.distance_to(origin))
	var good: bool = kicked >= 0 and hit > kicked and cause.get("source") == "impact" and distance > 1.0
	data["barrel"] = {"frames": 95, "kick_frame": kicked, "impact_frame": hit, "cause": cause, "travel_m": distance, "ok": good}
	print("ACTION_BARREL ", data["barrel"])
	valid = valid and good

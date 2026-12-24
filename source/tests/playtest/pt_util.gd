extends RefCounted
## Shared helpers for the playtest probes (tests/playtest/pt_*.tscn). Not auto-run by tests/run_tests.gd.
## Probes drive the real player through input events (same path as a human), read world state for measurement only,
## and write JSON + Markdown to docs/reports/playtest/. Screenshots only when a renderer exists (not --headless).

const P := "mixamorig_"

static func arg(key: String, def := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a == key:
			return "1"
		if a.begins_with(key + "="):
			return a.substr(key.length() + 1)
	return def

static func out_dir() -> String:
	var d := arg("--out", "")
	if d == "":
		d = ProjectSettings.globalize_path("res://docs/reports/playtest")
	DirAccess.make_dir_recursive_absolute(d)
	return d

static func write_json(name: String, data: Variant) -> String:
	var path := out_dir().path_join(name + ".json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "  "))
		f.close()
	return path

static func write_text(name: String, text: String) -> String:
	var path := out_dir().path_join(name)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(text)
		f.close()
	return path

static func can_shoot() -> bool:
	return DisplayServer.get_name() != "headless" and arg("--no-shots", "") == ""

## Saves the current frame of `vp` as JPG (1280 wide) when a renderer exists. Returns the path or "".
static func shot(node: Node, name: String) -> String:
	if not can_shoot():
		return ""
	await RenderingServer.frame_post_draw
	var img := node.get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return ""
	if img.get_width() > 1280:
		img.resize(1280, int(1280.0 * img.get_height() / img.get_width()), Image.INTERPOLATE_BILINEAR)
	var dir := out_dir().path_join("shots")
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join(name + ".jpg")
	img.save_jpg(path, 0.85)
	return path

# ---------------------------------------------------------------- input (identical to what a keyboard/mouse produces)

static func act(action: StringName, pressed: bool, strength := 1.0) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = pressed
	e.strength = strength if pressed else 0.0
	Input.parse_input_event(e)

static func tap(action: StringName) -> void:
	act(action, true)
	act(action, false)

static func release_all() -> void:
	for a in [&"move_forward", &"move_back", &"move_left", &"move_right", &"jump", &"sprint", &"crouch", &"fire", &"ads"]:
		act(a, false)

static func yaw_of(d: Vector3) -> float:
	return atan2(-d.x, -d.z)

static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

static func flat_angle_deg(a: Vector3, b: Vector3) -> float:
	var fa := flat(a)
	var fb := flat(b)
	if fa.length() < 0.001 or fb.length() < 0.001:
		return 0.0
	return rad_to_deg(fa.angle_to(fb))

# ---------------------------------------------------------------- player helpers

static func place(player: Player, pos: Vector3, yaw := 0.0) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.camera_rig.yaw = yaw
	player.camera_rig.pitch = 0.0
	player.reset_physics_interpolation()

## Exact aim at `target` with recoil/punch cleared (measurement aim, not human aim).
static func aim(player: Player, target: Vector3) -> void:
	var rig := player.camera_rig
	for k in ["_kick_pitch", "_kick_yaw", "_recoil_pitch", "_recoil_yaw", "_trauma"]:
		if k in rig:
			rig.set(k, 0.0)
	rig._process(1.0 / 60.0)
	var d := (target - rig.camera.global_position).normalized()
	rig.yaw = atan2(-d.x, -d.z)
	rig.pitch = asin(clampf(d.y, -1.0, 1.0))
	rig._process(1.0 / 60.0)
	rig._process(1.0 / 60.0)

## Keeps the player alive (probes measure the enemy, not the player's survival).
static func godmode(player: Player) -> void:
	for n in [player.get_node_or_null("Damageable"), player.get_node_or_null("PlayerHealth")]:
		if n == null:
			continue
		if "auto_restart" in n:
			n.set("auto_restart", false)
		if "max_health" in n and "health" in n:
			n.set("health", n.get("max_health"))
		if "alive" in n:
			n.set("alive", true)

static func frames(node: Node, n: int) -> void:
	for i in n:
		await node.get_tree().physics_frame

# ---------------------------------------------------------------- stats

static func stats(values: Array) -> Dictionary:
	if values.is_empty():
		return {"n": 0}
	var s := values.duplicate()
	s.sort()
	var sum := 0.0
	for v in s:
		sum += float(v)
	return {"n": s.size(), "mean": snappedf(sum / s.size(), 0.001), "median": snappedf(float(s[s.size() / 2]), 0.001),
			"p90": snappedf(float(s[mini(s.size() - 1, int(s.size() * 0.9))]), 0.001), "max": snappedf(float(s[-1]), 0.001),
			"min": snappedf(float(s[0]), 0.001)}

static func v3(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]

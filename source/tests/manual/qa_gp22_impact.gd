extends Node
## GP-2.2 real impact test (running GUI, run through tools/bg.ps1). Fires real shots through the normal input -> WeaponHolder path
## at a visible grid board (10 m / 25 m), projects the REAL hit point and the visible sight element to the screen and records the error.
## Usage: res://tests/manual/qa_gp22_impact.tscn -- <mode> [out_dir]    modes: main | fov | wide | burst
## Sight element: iron = front post tip (SightPoint_Iron), red_dot = measured reticle pixels (fallback SightPoint_RedDot), scope = overlay reticle (viewport centre).
## The viewmodel shader rescales x/y from the camera FOV to viewmodel_fov (k below); the "rendered" sight position applies that.

const COMBOS := [
	[&"revolver", &"iron", &"pump"], [&"revolver", &"red_dot", &"pump"],
	[&"pump", &"iron", &"revolver"],
	[&"smg", &"iron", &"ar"], [&"smg", &"red_dot", &"ar"],
	[&"ar", &"iron", &"smg"], [&"ar", &"red_dot", &"smg"],
	[&"sniper", &"iron", &"revolver"], [&"sniper", &"red_dot", &"revolver"], [&"sniper", &"scope", &"revolver"],
]
const STATES := ["standing", "walking", "strafing", "jumping", "sliding", "wall_left", "wall_right"]
const START := Vector3(2, 0.1, 19)   ## clear lane x=2 (no cover for 38 m, wall at z=-20)
const TOL_DEG := 0.1

var mode := "main"
var out_dir := ""
var rows: Array = []
var bursts: Array = []
var failures := 0
var board: StaticBody3D
var board_mesh: MeshInstance3D
var _grid_tex: ImageTexture
var main_node: Node
var shot_log: Array = []
var _hooked := false
var _cur_holder: WeaponHolder
var _tag := ""

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		mode = a[0]
	out_dir = ProjectSettings.globalize_path("res://docs/reports/GP-2.2/")
	if a.size() > 1:
		out_dir = a[1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	await get_tree().create_timer(0.5).timeout
	get_window().mode = Window.MODE_WINDOWED
	get_window().size = Vector2i(2560, 1080) if mode == "wide" else Vector2i(1280, 720)
	await get_tree().create_timer(0.3).timeout
	match mode:
		"main":
			await _matrix(STATES, [10.0, 25.0], "", false)
		"rep":
			await _matrix(["walking", "walking", "walking", "walking", "walking", "walking", "walking", "walking"], [25.0], "rep_", false, [COMBOS[8]])
		"smgdot":
			await _matrix(STATES, [10.0, 25.0], "smgdot_", false, [COMBOS[4], COMBOS[8]])
		"smoke":
			await _matrix(["standing", "walking", "jumping", "sliding", "wall_left"], [10.0], "smoke_", false, [COMBOS[1], COMBOS[4], COMBOS[2]])
		"burst":
			await _matrix(["standing", "walking"], [10.0], "", true)
		"fov":
			for v in [["fov70", 70.0, 70.0], ["fov100", 100.0, 70.0], ["vm60", 90.0, 60.0], ["vm80", 90.0, 80.0]]:
				GameSettings.set_value(&"fov", v[1], false)
				GameSettings.set_value(&"viewmodel_fov", v[2], false)
				await _matrix(["standing"], [10.0, 25.0], v[0] + "_", false)
			GameSettings.set_value(&"fov", 90.0, false)
			GameSettings.set_value(&"viewmodel_fov", 70.0, false)
		"wide":
			await _matrix(["standing"], [10.0, 25.0], "wide_", false, [[&"ar", &"iron", &"smg"], [&"smg", &"red_dot", &"ar"], [&"sniper", &"scope", &"revolver"]])
	var f := FileAccess.open(out_dir.path_join("raw_%s.json" % mode), FileAccess.WRITE)
	f.store_string(JSON.stringify({"mode": mode, "rows": rows, "bursts": bursts}, "\t"))
	f.close()
	print("IMPACT ", mode.to_upper(), " DONE rows=", rows.size(), " bursts=", bursts.size(), " hard_failures=", failures)
	get_node("/root/AudioDirector").quit_game(0)

# ------------------------------------------------------------------ projection helpers (own pinhole model, KEEP_WIDTH like CameraRig)

func _proj(p: Vector3, xf: Transform3D, fov: float, size: Vector2) -> Vector2:
	var v := xf.affine_inverse() * p
	var t := tan(deg_to_rad(fov) * 0.5)
	return Vector2(size.x * 0.5 * (1.0 + (v.x / -v.z) / t), size.y * 0.5 * (1.0 - (v.y / -v.z) / (t * size.y / size.x)))

func _unproj(px: Vector2, xf: Transform3D, fov: float, size: Vector2) -> Vector3:
	var t := tan(deg_to_rad(fov) * 0.5)
	return (xf.basis * Vector3((px.x / size.x * 2.0 - 1.0) * t, -(px.y / size.y * 2.0 - 1.0) * t * size.y / size.x, -1.0)).normalized()

## Position the viewmodel shader really draws a world point at (x/y offsets from the centre are scaled by tan(cam/2)/tan(vm/2)).
func _rendered(p: Vector3, xf: Transform3D, fov: float, size: Vector2) -> Vector2:
	var c := size * 0.5
	var k := tan(deg_to_rad(fov) * 0.5) / tan(deg_to_rad(float(GameSettings.get_value(&"viewmodel_fov"))) * 0.5)
	return c + (_proj(p, xf, fov, size) - c) * k

# ------------------------------------------------------------------ board

func _make_board(parent: Node) -> void:
	board = StaticBody3D.new()
	board.collision_layer = 1
	board.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(14.0, 9.0, 0.1)
	shape.shape = box
	board.add_child(shape)
	board_mesh = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(14.0, 9.0)
	board_mesh.mesh = q
	board_mesh.position = Vector3(0, 0, 0.06)
	if _grid_tex == null:
		var img := Image.create(1400, 900, false, Image.FORMAT_RGB8)
		img.fill(Color(0.92, 0.92, 0.88))
		for i in 1400:
			for j in 900:
				if i % 100 == 0 or j % 100 == 0:
					img.set_pixel(i, j, Color(0.1, 0.12, 0.2))
				elif i % 10 == 0 or j % 10 == 0:
					img.set_pixel(i, j, Color(0.6, 0.66, 0.74))
		_grid_tex = ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _grid_tex
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	board_mesh.material_override = mat
	board.add_child(board_mesh)
	parent.add_child(board)
	board.global_position = Vector3(0, -50, 0)

func _place_board(cam: Camera3D, dist: float) -> void:
	var fwd := -cam.global_basis.z
	var pos := cam.global_position + fwd * dist
	board.global_transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), pos)
	# looking_at points -Z along fwd; the quad faces +Z, so rotate by PI to face the player (collision box is symmetric)

# ------------------------------------------------------------------ matrix

func _matrix(states: Array, dists: Array, prefix: String, burst_mode: bool, combos: Array = COMBOS) -> void:
	for combo in combos:
		if burst_mode and not combo[0] in [&"smg", &"ar"]:
			continue
		Loadout.set_slots(combo[0], combo[2])
		Loadout.set_optic(combo[0], combo[1])
		main_node = (load("res://game/main.tscn") as PackedScene).instantiate()
		add_child(main_node)
		await get_tree().create_timer(0.5).timeout
		await get_tree().process_frame
		var player := main_node.get_node("Player") as Player
		_make_board(main_node)
		player.camera_rig.yaw = 0.0
		Input.action_press("ads")
		await get_tree().create_timer(0.8).timeout
		_cur_holder = player.weapon_holder
		if not _hooked:
			_hooked = true
			Events.shot_fired.connect(_on_shot)
		for state in states:
			for d in dists:
				_tag = "%s%s_%s_%s" % [prefix, combo[0], combo[1], state]
				if burst_mode:
					await _burst(player, String(state), d)
				else:
					await _run(player, String(state), d, prefix)
				await _reset(player)
		Input.action_release("ads")
		main_node.queue_free()
		main_node = null
		await get_tree().process_frame
		await get_tree().process_frame

func _release_all() -> void:
	for a in ["move_forward", "move_left", "move_right", "move_back", "sprint", "crouch", "jump", "fire"]:
		Input.action_release(a)

func _reset(player: Player) -> void:
	_release_all()
	var h := player.weapon_holder
	h.state().cancel_reload()
	h.state().mag = h.state().mag_cap()
	for m in h._impacts:
		if is_instance_valid(m):
			m.queue_free()
	h._impacts.clear()
	h._fire_buffer = 0.0
	h.state().cooldown = 0.0
	player.global_position = START
	player.velocity = Vector3.ZERO
	player.camera_rig.yaw = 0.0
	player.camera_rig.pitch = 0.0
	player.locomotion._wall_lock_id = 0
	player.reset_physics_interpolation()
	for i in 40:
		await get_tree().physics_frame
	board.global_position = Vector3(0, -50, 0)

func _setup_state(player: Player, state: String) -> void:
	var rig := player.camera_rig
	rig.pitch = 0.0
	match state:
		"standing":
			for i in 20:
				await get_tree().physics_frame
		"walking":
			Input.action_press("move_forward")
			for i in 70:
				await get_tree().physics_frame
		"strafing":
			player.global_position = Vector3(-2, 0.1, 19)
			Input.action_press("move_right")
			for i in 70:
				await get_tree().physics_frame
		"jumping":
			Input.action_press("move_forward")
			for i in 20:
				await get_tree().physics_frame
			Input.action_press("jump")
			for i in 3:
				await get_tree().physics_frame
			Input.action_release("jump")
			for i in 8:
				await get_tree().physics_frame
		"sliding":
			player.velocity = Vector3(0, 0, -12.0)
			Input.action_press("move_forward")
			Input.action_press("sprint")
			for i in 12:
				await get_tree().physics_frame
			Input.action_press("crouch")
			for i in 8:
				await get_tree().physics_frame
		"wall_left", "wall_right":
			## left: RunWall (x=-6) on the left of a -z run; right: RunWallE2 (x=17) on the right of a -z run; both lanes are clear for 25 m
			player.global_position = Vector3(-5.2, 3.2, 10.8) if state == "wall_left" else Vector3(16.2, 3.2, 16.5)
			player.velocity = Vector3(0, 0, -6.5)
			rig.yaw = 0.0
			player.locomotion._wall_lock_id = 0
			player.reset_physics_interpolation()
			Input.action_press("move_forward")
			for i in 45:
				await get_tree().physics_frame

func _settle(player: Player) -> void:
	var h := player.weapon_holder
	var v := h.view
	var want := (float(GameSettings.get_value(&"fov"))) * h.state().def.ads_fov()
	for i in 240:
		if v._ads_t >= 0.999 and absf(player.camera_rig.camera.fov - want) < 0.6 and player.camera_rig.recoil_residual_deg() < 0.005:
			return
		await get_tree().physics_frame

# ------------------------------------------------------------------ shot capture

var _pending: Dictionary = {}

func _on_shot(_def: WeaponDef) -> void:
	var h := _cur_holder
	var cam := h.rig.camera
	var v := h.view
	var rec := {"xf": cam.global_transform, "fov": cam.fov, "ls": h.last_shot, "def": h.state().def, "burst_index": h.burst,
			"bloom": h.bloom, "snap": h._impacts.duplicate(), "sight": Vector3.ZERO, "rear": Vector3.ZERO, "bead": Vector3.ZERO, "has_bead": false,
			"reticle": Vector3.ZERO, "has_reticle": false, "t": Time.get_ticks_msec(), "speed": Vector2(h.player.velocity.x, h.player.velocity.z).length(),
			"loco_state": int((h.player as Player).locomotion.state), "wall": (h.player as Player).locomotion.wall_side(), "scoped": h.scoped(), "ads": h.rig.ads}
	if v._sight_node != null:
		rec["sight"] = v._sight_node.global_position
	var rear := v._inst.find_child("IronRear", true, false) as Node3D if v._inst != null else null
	if rear != null and rear.visible:
		rec["rear"] = _top_center(rear)
	var bead := v._inst.find_child("FrontInsert", true, false) as Node3D if v._inst != null else null
	if bead != null and bead.visible:
		rec["bead"] = bead.global_position
		rec["has_bead"] = true
	var ret := v._inst.find_child("RedDotReticle", true, false) as Node3D if v._inst != null else null
	if ret != null and ret.visible:
		rec["reticle"] = _aabb_center(ret)
		rec["has_reticle"] = true
	shot_log.append(rec)
	_finish_record.call_deferred(rec)

func _finish_record(rec: Dictionary) -> void:
	var h := _cur_holder
	var snap: Array = rec["snap"]
	var pellets: Array = []
	for m in h._impacts:
		if not m in snap and is_instance_valid(m):
			pellets.append((m as Node3D).global_position)
	rec["pellets"] = pellets
	rec["hit"] = (rec["ls"] as Dictionary).get("hit", {})
	rec["done"] = true

func _top_center(n: Node3D) -> Vector3:
	var mi := n as MeshInstance3D
	if mi == null:
		mi = _first_mesh(n)
	if mi == null:
		return n.global_position
	var bb := mi.get_aabb()
	return mi.global_transform * (bb.position + Vector3(bb.size.x * 0.5, bb.size.y, bb.size.z * 0.5))

func _aabb_center(n: Node3D) -> Vector3:
	var mi := n as MeshInstance3D
	if mi == null:
		mi = _first_mesh(n)
	if mi == null:
		return n.global_position
	return mi.global_transform * mi.get_aabb().get_center()

func _first_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var r := _first_mesh(c)
		if r != null:
			return r
	return null

# ------------------------------------------------------------------ screenshot + pixel measurement

func _grab() -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()

## Centroid of the reddest pixels (red-dot reticle / orange bead) near the predicted position: redness = r - (g+b)/2, pixels >= 40 % of the peak,
## weighted by redness. The scene behind (grid board) is neutral, so the only red source in the window is the sight element. Returns {n, peak, px}.
func _find_red(img: Image, near: Vector2, r := 40) -> Dictionary:
	var x0 := maxi(0, int(near.x) - r)
	var y0 := maxi(0, int(near.y) - r)
	var x1 := mini(img.get_width() - 1, int(near.x) + r)
	var y1 := mini(img.get_height() - 1, int(near.y) + r)
	var peak := 0.0
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var c := img.get_pixel(x, y)
			peak = maxf(peak, c.r - (c.g + c.b) * 0.5)
	if peak < 0.12:
		return {"n": 0, "peak": peak}
	var sum := Vector2.ZERO
	var wsum := 0.0
	var n := 0
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var c := img.get_pixel(x, y)
			var w := c.r - (c.g + c.b) * 0.5
			if w >= peak * 0.4:
				sum += Vector2(x + 0.5, y + 0.5) * w
				wsum += w
				n += 1
	# unweighted bounding-box centre of every pixel >= 20 % of the peak: immune to the red-top / pale-bottom gradient of the rendered dot
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var c2 := img.get_pixel(x, y)
			if c2.r - (c2.g + c2.b) * 0.5 >= peak * 0.2:
				lo = Vector2(minf(lo.x, x), minf(lo.y, y))
				hi = Vector2(maxf(hi.x, x + 1.0), maxf(hi.y, y + 1.0))
	return {"n": n, "peak": peak, "px": sum / wsum, "bbox": (lo + hi) * 0.5, "bbox_size": hi - lo}

func _find_orange(img: Image, near: Vector2) -> Dictionary:
	return _find_red(img, near, 30)

## Zoom crop around the screen centre (nearest upscale) with tick marks showing the exact centre pixel.
func _save_zoom(img: Image, name: String) -> void:
	var s := img.get_size()
	var zw := 96
	var zh := 54
	var cx := int(s.x * 0.5)
	var cy := int(s.y * 0.5)
	var z := img.get_region(Rect2i(cx - zw / 2, cy - zh / 2, zw, zh))
	z.resize(zw * 6, zh * 6, Image.INTERPOLATE_NEAREST)
	for t in 14:
		for off in [0, 1]:
			z.set_pixel(zw * 3 + off, t, Color(0, 0.9, 1))
			z.set_pixel(zw * 3 + off, zh * 6 - 1 - t, Color(0, 0.9, 1))
			z.set_pixel(t, zh * 3 + off, Color(0, 0.9, 1))
			z.set_pixel(zw * 6 - 1 - t, zh * 3 + off, Color(0, 0.9, 1))
	z.save_jpg(out_dir.path_join(name + ".jpg"), 0.85)

func _save_crop(img: Image, name: String) -> void:
	var s := img.get_size()
	var cw := 480
	var ch := 270
	var r := Rect2i(int(s.x * 0.5) - cw / 2, int(s.y * 0.5) - ch / 2, cw, ch)
	var c := img.get_region(r)
	c.save_jpg(out_dir.path_join(name + ".jpg"), 0.8)

# ------------------------------------------------------------------ one single-shot run

func _run(player: Player, state: String, dist: float, prefix: String) -> void:
	var h := player.weapon_holder
	var cam := player.camera_rig.camera
	var size := get_viewport().get_visible_rect().size
	_cur_holder = h
	await _setup_state(player, state)
	await _settle(player)
	_place_board(cam, dist)
	await get_tree().physics_frame
	await get_tree().physics_frame
	# pre-shot image: settled sight picture, used to measure the real drawn reticle
	var pre := await _grab()
	var pre_resid := player.camera_rig.recoil_residual_deg()
	shot_log.clear()
	var shots_before := h.shots_fired
	var ev := InputEventAction.new()
	ev.action = &"fire"
	ev.pressed = true
	Input.parse_input_event(ev)
	var path := "input event -> _unhandled_input -> _try_fire"
	for i in 4:
		if h.shots_fired > shots_before:
			break
		await get_tree().process_frame
	if h.shots_fired == shots_before:
		path = "direct _try_fire (input event did not shoot)"
		h._fire_buffer = 0.3
		h._try_fire()
	var ev2 := InputEventAction.new()
	ev2.action = &"fire"
	ev2.pressed = false
	Input.parse_input_event(ev2)
	Input.action_release("fire")
	h._fire_buffer = 0.0
	await get_tree().process_frame
	await get_tree().process_frame
	if shot_log.is_empty() or not shot_log[0].has("done"):
		rows.append({"combo": _tag, "dist": dist, "state": state, "error": "no shot recorded", "dbg": {"shots": h.shots_fired - shots_before, "mag": h.state().mag, "cd": h.state().cooldown, "reloading": h.state().reloading, "buf": h._fire_buffer, "dry": h.dry_fires, "log": shot_log.size(), "loco": _state_name(int(player.locomotion.state)), "path": path, "ads": player.camera_rig.ads, "live": ToggleState.input_live()}})
		print("IMPACT NOSHOT ", _tag, " ", rows[-1])
		failures += 1
		return
	var rec: Dictionary = shot_log[0]
	var post := await _grab()
	var row := _measure(rec, size, pre, h)
	row["combo"] = _tag
	row["weapon"] = String(h.state().def.id)
	row["optic"] = String(h.view.optic)
	row["state"] = state
	row["dist"] = dist
	row["fire_path"] = path
	row["pre_shot_recoil_residual_deg"] = pre_resid
	row["fov"] = snappedf(rec["fov"], 0.01)
	row["viewmodel_fov"] = float(GameSettings.get_value(&"viewmodel_fov"))
	row["resolution"] = "%dx%d" % [int(size.x), int(size.y)]
	row["wall_side"] = rec["wall"]
	row["loco_state"] = _state_name(rec["loco_state"])
	row["state_ok"] = _state_ok(state, rec)
	row["speed"] = snappedf(rec["speed"], 0.01)
	row["board_hit"] = not (rec["hit"] as Dictionary).is_empty() and (rec["hit"] as Dictionary).get("collider") == board
	if not (rec["hit"] as Dictionary).is_empty():
		var hc: Object = (rec["hit"] as Dictionary).get("collider")
		row["hit_collider"] = str(hc.name) if hc is Node else str(hc)
		row["hit_dist"] = snappedf(((rec["hit"] as Dictionary)["position"] as Vector3).distance_to((rec["ls"] as Dictionary)["origin"]), 0.01)
	var shot_name := "%s_%dm" % [_tag, int(dist)]
	if mode == "rep":
		shot_name += "_%d" % rows.size()
	if dist == 10.0 or mode == "rep":
		_save_crop(pre, shot_name + "_pre")
		_save_crop(post, shot_name + "_post")
		_save_zoom(pre, shot_name + "_zoom")
	rows.append(row)
	print("IMPACT ", shot_name, " c=", snappedf(row["err_center_deg"], 0.0001), " sight=", snappedf(row["sight_vs_impact_deg"], 0.0001), " px=", snappedf(row["sight_vs_impact_px"], 0.01), " ok=", row["state_ok"], " hit=", row["board_hit"], " src=", row["sight_src"])

func _state_name(s: int) -> String:
	return ["GROUND", "AIR", "CROUCH", "SPRINT", "SLIDE", "WALLRUN", "MANTLE"][s]

func _state_ok(state: String, rec: Dictionary) -> bool:
	var s: int = rec["loco_state"]
	match state:
		"standing":
			return s == 0
		"walking", "strafing":
			return s == 0 and rec["speed"] > 1.0
		"jumping":
			return s == 1
		"sliding":
			return s == 4
		"wall_left":
			return s == 5 and rec["wall"] < 0
		"wall_right":
			return s == 5 and rec["wall"] > 0
	return false

func _measure(rec: Dictionary, size: Vector2, pre: Image, h: WeaponHolder) -> Dictionary:
	var xf: Transform3D = rec["xf"]
	var fov: float = rec["fov"]
	var c := size * 0.5
	var origin: Vector3 = (rec["ls"] as Dictionary)["origin"]
	var fwd := -xf.basis.z
	var hit: Dictionary = rec["hit"]
	var row := {}
	row["pellets_n"] = (rec["def"] as WeaponDef).pellets
	row["spread_deg"] = h.last_spread
	var def: WeaponDef = rec["def"]
	var hit_pts: Array = []
	if def.pellets == 1:
		if not hit.is_empty():
			hit_pts.append(hit["position"])
	else:
		hit_pts = rec["pellets"]
	row["hits"] = hit_pts.size()
	row["optic_scoped"] = rec["scoped"]
	# impact(s)
	var dirs: Array = []
	var pxs: Array = []
	for p in hit_pts:
		dirs.append(((p as Vector3) - origin).normalized())
		pxs.append(_proj(p, xf, fov, size))
	var cen := Vector3.ZERO
	var cenpx := Vector2.ZERO
	for i in dirs.size():
		cen += dirs[i]
		cenpx += pxs[i]
	if dirs.size() > 0:
		cen = cen.normalized()
		cenpx /= dirs.size()
	row["err_center_deg"] = rad_to_deg(fwd.angle_to(cen)) if dirs.size() > 0 else -1.0
	row["impact_px"] = [snappedf(cenpx.x, 0.01), snappedf(cenpx.y, 0.01)]
	row["impact_vs_center_px"] = cenpx.distance_to(c) if dirs.size() > 0 else -1.0
	if def.pellets > 1 and dirs.size() > 0:
		var maxr := 0.0
		var minr := 999.0
		for d in dirs:
			var r := rad_to_deg(fwd.angle_to(d))
			maxr = maxf(maxr, r)
			minr = minf(minr, r)
		row["pellet_radius_max_deg"] = maxr
		row["pellet_radius_min_deg"] = minr
		row["pellet_centroid_err_deg"] = rad_to_deg(fwd.angle_to(cen))
		var nominal_in := def.spread_for(true, 0.0, 0.0, 0) * def.core_radius
		row["pattern_ok"] = dirs.size() == def.pellets and maxr <= h.last_spread * 1.02 + 0.01
		row["nominal_cone_deg"] = h.last_spread
	# sight
	var sight_px := c
	var src := "none"
	var optic := String(h.view.optic)
	var model_px := c
	if optic == "scope":
		src = "scope overlay reticle (viewport centre)"
		sight_px = c
		if rec["sight"] != Vector3.ZERO:
			model_px = _rendered(rec["sight"], xf, fov, size)
	else:
		model_px = _rendered(rec["sight"], xf, fov, size)
		sight_px = model_px
		src = "model SightPoint (viewmodel-fov projected)"
		if optic == "red_dot" and rec["has_reticle"]:
			var pred := _rendered(rec["reticle"], xf, fov, size)
			var m := _find_red(pre, pred, 16)
			row["reticle_pred_px"] = [snappedf(pred.x, 0.01), snappedf(pred.y, 0.01)]
			row["reticle_pixels"] = m["n"]
			row["reticle_peak"] = m["peak"]
			if m.has("px"):
				sight_px = m["px"]
				src = "measured red reticle pixels"
				row["reticle_model_vs_pixels_px"] = (m["px"] as Vector2).distance_to(pred)
				row["reticle_bbox_px"] = [snappedf(m["bbox"].x, 0.01), snappedf(m["bbox"].y, 0.01)]
				row["reticle_bbox_size"] = [m["bbox_size"].x, m["bbox_size"].y]
				row["reticle_bbox_vs_center_px"] = (m["bbox"] as Vector2).distance_to(c)
		if optic == "iron" and rec["has_bead"]:
			var predb := _rendered(rec["bead"], xf, fov, size)
			var mb := _find_orange(pre, predb)
			row["bead_pred_px"] = [snappedf(predb.x, 0.01), snappedf(predb.y, 0.01)]
			row["bead_pixels"] = mb["n"]
			if mb.has("px"):
				row["bead_model_vs_pixels_px"] = (mb["px"] as Vector2).distance_to(predb)
				row["bead_pixel_px"] = [snappedf(mb["px"].x, 0.01), snappedf(mb["px"].y, 0.01)]
		if rec["rear"] != Vector3.ZERO:
			var rp := _rendered(rec["rear"], xf, fov, size)
			row["rear_px"] = [snappedf(rp.x, 0.01), snappedf(rp.y, 0.01)]
			row["rear_vs_center_px"] = rp.distance_to(c)
	row["sight_src"] = src
	row["sight_px"] = [snappedf(sight_px.x, 0.01), snappedf(sight_px.y, 0.01)]
	row["model_sight_px"] = [snappedf(model_px.x, 0.01), snappedf(model_px.y, 0.01)]
	row["sight_vs_center_px"] = sight_px.distance_to(c)
	row["model_sight_vs_center_px"] = model_px.distance_to(c)
	row["sight_vs_impact_px"] = sight_px.distance_to(cenpx) if dirs.size() > 0 else -1.0
	var sdir := _unproj(sight_px, xf, fov, size)
	row["sight_vs_impact_deg"] = rad_to_deg(sdir.angle_to(cen)) if dirs.size() > 0 else -1.0
	row["sight_vs_center_deg"] = rad_to_deg(sdir.angle_to(fwd))
	return row

# ------------------------------------------------------------------ 10-shot burst

func _burst(player: Player, state: String, dist: float) -> void:
	var h := player.weapon_holder
	var cam := player.camera_rig.camera
	var size := get_viewport().get_visible_rect().size
	_cur_holder = h
	await _setup_state(player, state)
	await _settle(player)
	_place_board(cam, dist)
	await get_tree().physics_frame
	await get_tree().physics_frame
	shot_log.clear()
	var ev := InputEventAction.new()
	ev.action = &"fire"
	ev.pressed = true
	Input.parse_input_event(ev)
	Input.action_press("fire")
	var t0 := Time.get_ticks_msec()
	while shot_log.size() < 10 and Time.get_ticks_msec() - t0 < 4000:
		await get_tree().process_frame
	Input.action_release("fire")
	var ev2 := InputEventAction.new()
	ev2.action = &"fire"
	ev2.pressed = false
	Input.parse_input_event(ev2)
	await get_tree().process_frame
	await get_tree().process_frame
	var shots: Array = []
	var axis0: Vector3 = -(shot_log[0]["xf"] as Transform3D).basis.z if shot_log.size() > 0 else Vector3.FORWARD
	var inside_all := true
	var sx := 0.0
	var sy := 0.0
	var n := 0
	for i in shot_log.size():
		var rec: Dictionary = shot_log[i]
		var xf: Transform3D = rec["xf"]
		var origin: Vector3 = (rec["ls"] as Dictionary)["origin"]
		var hit: Dictionary = rec["hit"] if rec.has("hit") else {}
		var s := {"i": i + 1}
		var spread: float = (rec["ls"] as Dictionary).get("spread_logged", -1.0)
		s["burst_index"] = rec["burst_index"]
		s["bloom_before"] = rec["bloom"]
		if hit.is_empty():
			s["error"] = "no hit"
			shots.append(s)
			continue
		var d: Vector3 = ((hit["position"] as Vector3) - origin).normalized()
		var fwd := -xf.basis.z
		var err := rad_to_deg(fwd.angle_to(d))
		var kick := rad_to_deg(axis0.angle_to(fwd))
		var total := rad_to_deg(axis0.angle_to(d))
		var sp := _proj(rec["sight"], xf, rec["fov"], size) if rec["sight"] != Vector3.ZERO else size * 0.5
		var srend := _rendered(rec["sight"], xf, rec["fov"], size) if rec["sight"] != Vector3.ZERO else size * 0.5
		s["err_vs_shot_aim_deg"] = err
		s["camera_recoil_from_first_deg"] = kick
		s["impact_from_first_aim_deg"] = total
		s["sight_vs_center_px"] = srend.distance_to(size * 0.5)
		var local := xf.basis.inverse() * d
		s["dx_deg"] = rad_to_deg(atan2(local.x, -local.z))
		s["dy_deg"] = rad_to_deg(atan2(local.y, -local.z))
		sx += s["dx_deg"]
		sy += s["dy_deg"]
		n += 1
		shots.append(s)
	# spread expectation per shot index: def.spread_for(true, speed, bloom_before, burst_index)
	var def: WeaponDef = h.state().def
	var worst_over := 0.0
	for i in shots.size():
		if shots[i].has("error"):
			continue
		var rec2: Dictionary = shot_log[i]
		var allowed := def.spread_for(true, rec2["speed"], rec2["bloom"], rec2["burst_index"])
		shots[i]["allowed_cone_deg"] = allowed
		var over: float = shots[i]["err_vs_shot_aim_deg"] - allowed
		shots[i]["over_cone_deg"] = over
		worst_over = maxf(worst_over, over)
	bursts.append({"combo": _tag, "state": state, "dist": dist, "weapon": String(def.id), "optic": String(h.view.optic), "shots": shots, "n": n,
			"centroid_dx_deg": sx / maxf(n, 1.0), "centroid_dy_deg": sy / maxf(n, 1.0), "worst_over_cone_deg": worst_over,
			"max_sight_vs_center_px": shots.reduce(func(a, s): return maxf(a, float(s.get("sight_vs_center_px", 0.0))), 0.0)})
	print("IMPACT burst ", _tag, " ", state, " n=", n, " centroid=(", snappedf(sx / maxf(n, 1.0), 0.001), ",", snappedf(sy / maxf(n, 1.0), 0.001), ") worst_over_cone=", snappedf(worst_over, 0.001))

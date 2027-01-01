extends Node
## WFEEL weapon-feel capture (GUI, silent, background; PowerShell drops "--", so pass the args via env WFEEL_TAG="<tag> [weapon ...]"):
##   .\tools\bg.ps1 res://tests/manual/qa_wfeel_capture.tscn --audio-driver Dummy --fixed-fps 60 --resolution 1280x720 -- <tag> [weapon ...]
## Per weapon and mode (hip, ads): 1 s of fire through the real input path at a fixed 60 fps, then 0.4 s of recovery.
## Writes docs/reports/WFEEL/<tag>_<weapon>_<mode>.jpg (60 frames, 6 columns), <tag>_<weapon>.csv (per-frame curves) and,
## when a "before" csv exists, <weapon>_curve.png: camera aim offset (pitch/yaw), camera roll, FOV pop, viewmodel kick,
## before (thin) vs this run (thick). The loadout file is restored at the end.

const WEAPONS: Array[StringName] = [&"revolver", &"pump", &"ar", &"smg", &"sniper"]
const FIRE_S := 1.0
const TAIL_S := 0.4
const TILE := Vector2i(400, 225)
const COLS := 6
const OUT := "res://docs/reports/WFEEL"

var tag := "cap"
var _frames: Array[Image] = []

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() and OS.get_environment("WFEEL_TAG") != "":   # PowerShell drops "--" when calling bg.ps1
		args = OS.get_environment("WFEEL_TAG").split(" ")
	if args.size() > 0:
		tag = args[0]
	var only: Array[StringName] = []
	for i in range(1, args.size()):
		only.append(StringName(args[i]))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var keep_slots := Loadout.slots()
	var keep_optics := {}
	for id in WEAPONS:
		keep_optics[id] = Loadout.optic_of(id)
	for id in WEAPONS:
		if only.is_empty() or id in only:
			await _weapon(id)
	Loadout.set_slots(keep_slots[0], keep_slots[1])
	for id in WEAPONS:
		Loadout.set_optic(id, keep_optics[id])
	print("WFEEL CAPTURE DONE")
	get_tree().quit(0)

func _weapon(id: StringName) -> void:
	var other: StringName = &"pump" if id == &"revolver" else &"revolver"
	Loadout.set_slots(id, other)
	Loadout.set_optic(id, Loadout.optics_for(id)[0])
	var main: Node = (load("res://game/main.tscn") as PackedScene).instantiate()
	add_child(main)
	for i in 60:
		await get_tree().process_frame
	var player := main.get_node("Player") as Player
	var rows: Array = []
	for mode in ["hip", "ads"]:
		rows.append_array(await _run(player, id, mode))
	_write_csv(id, rows)
	if tag != "before":
		await _plot(id, rows)
	main.queue_free()
	for i in 4:
		await get_tree().process_frame

func _run(player: Player, id: StringName, mode: String) -> Array:
	var rig := player.camera_rig
	var h := player.weapon_holder
	Input.action_release("fire")
	Input.action_release("ads")
	player.global_position = Vector3(2, 0.1, 9)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	rig.yaw = 0.0
	rig.pitch = deg_to_rad(-2.0)
	if mode == "ads":
		Input.action_press("ads")
	for i in 70:
		await get_tree().process_frame
	h.state().cancel_reload()
	h.state().mag = h.state().mag_cap()
	h.state().cooldown = 0.0
	h.burst = 0
	h.bloom = 0.0
	await get_tree().process_frame
	var v := h.view
	var base_pos := v.position
	var base_rot := v.rotation_degrees
	var base_fov := rig.camera.fov
	var rows: Array = []
	var shots0 := h.shots_fired
	var f := 0
	var n := int(round((FIRE_S + TAIL_S) * 60.0))
	while f < n:
		var firing := f < int(FIRE_S * 60.0)
		if firing:
			if h.state().def.auto:
				Input.action_press("fire")
			elif f % 2 == 0:
				_click(true)
			else:
				_click(false)
		else:
			Input.action_release("fire")
		var before := h.shots_fired
		await RenderingServer.frame_post_draw
		if firing:
			_grab()
		rows.append(_sample(mode, f, player, base_pos, base_rot, base_fov, h.shots_fired != before))
		f += 1
	Input.action_release("fire")
	Input.action_release("ads")
	_sheet("%s_%s_%s" % [tag, id, mode])
	print("WFEEL %s %s %s shots=%d" % [tag, id, mode, h.shots_fired - shots0])
	return rows

func _click(down: bool) -> void:
	var e := InputEventAction.new()
	e.action = &"fire"
	e.pressed = down
	Input.parse_input_event(e)

## Camera aim offset against the look direction (deg), camera roll, FOV, viewmodel offset from its pre-fire pose.
func _sample(mode: String, f: int, player: Player, base_pos: Vector3, base_rot: Vector3, base_fov: float, shot: bool) -> Dictionary:
	var rig := player.camera_rig
	var cam := rig.camera
	var look := Basis.from_euler(Vector3(rig.pitch, rig.yaw, 0.0))
	var fwd := look.inverse() * (-cam.global_basis.z)
	var up := look.inverse() * cam.global_basis.y
	var v := player.weapon_holder.view
	return {"mode": mode, "t": f / 60.0, "shot": 1 if shot else 0,
		"pitch": rad_to_deg(atan2(fwd.y, -fwd.z)), "yaw": rad_to_deg(atan2(-fwd.x, -fwd.z)),
		"roll": rad_to_deg(atan2(-up.x, up.y)), "fov": cam.fov - base_fov,
		"vm_z": (v.position.z - base_pos.z) * 100.0, "vm_y": (v.position.y - base_pos.y) * 100.0,
		"vm_pitch": v.rotation_degrees.x - base_rot.x, "vm_roll": v.rotation_degrees.z - base_rot.z}

const KEYS := ["mode", "t", "shot", "pitch", "yaw", "roll", "fov", "vm_z", "vm_y", "vm_pitch", "vm_roll"]

func _write_csv(id: StringName, rows: Array) -> void:
	var fa := FileAccess.open(ProjectSettings.globalize_path("%s/%s_%s.csv" % [OUT, tag, id]), FileAccess.WRITE)
	fa.store_line(",".join(KEYS))
	for r in rows:
		var cells: PackedStringArray = []
		for k in KEYS:
			cells.append(str(r[k]) if k == "mode" else "%.4f" % float(r[k]))
		fa.store_line(",".join(cells))
	fa.close()

static func read_csv(path: String) -> Array:
	var out: Array = []
	if not FileAccess.file_exists(path):
		return out
	var fa := FileAccess.open(path, FileAccess.READ)
	var head := fa.get_csv_line()
	while not fa.eof_reached():
		var line := fa.get_csv_line()
		if line.size() != head.size():
			continue
		var r := {}
		for i in head.size():
			r[head[i]] = line[i] if head[i] == "mode" else float(line[i])
		out.append(r)
	return out

func _grab() -> void:
	var img := get_viewport().get_texture().get_image()
	img.resize(TILE.x, TILE.y, Image.INTERPOLATE_BILINEAR)
	_frames.append(img)

func _sheet(nm: String) -> void:
	var rows := ceili(float(_frames.size()) / COLS)
	var out := Image.create_empty(TILE.x * COLS, TILE.y * rows, false, Image.FORMAT_RGB8)
	for i in _frames.size():
		var fr := _frames[i]
		fr.convert(Image.FORMAT_RGB8)
		out.blit_rect(fr, Rect2i(Vector2i.ZERO, TILE), Vector2i(i % COLS * TILE.x, i / COLS * TILE.y))
		# frame number as binary blocks (top-left), white = 1
		for b in 6:
			var on := (i >> (5 - b)) & 1 == 1
			out.fill_rect(Rect2i(i % COLS * TILE.x + 4 + b * 7, i / COLS * TILE.y + 4, 5, 5), Color.WHITE if on else Color(0.2, 0.2, 0.2))
	out.save_jpg(ProjectSettings.globalize_path("%s/%s.jpg" % [OUT, nm]), 0.85)
	_frames.clear()

# ------------------------------------------------------------------ plot

class Plot extends Control:
	var title := ""
	var series: Array = []   ## [label, color, width, points (Vector2 t, value), panel]
	var shots: Array = []    ## [mode, t]
	const PANELS := [["camera aim pitch / yaw / roll (deg), FOV pop (deg)", -1.5, 4.5], ["viewmodel kick z (cm), pitch (deg / 10)", -1.0, 5.0]]
	func _draw() -> void:
		var font := ThemeDB.fallback_font
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.09, 0.1))
		draw_string(font, Vector2(16, 26), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
		var cols := 2
		var pw := (size.x - 60.0) / cols
		var ph := (size.y - 90.0) / 2.0
		for mi in cols:
			var mode := "hip" if mi == 0 else "ads"
			for pi in 2:
				var o := Vector2(40.0 + mi * pw, 50.0 + pi * (ph + 20.0))
				var r := Rect2(o, Vector2(pw - 20.0, ph))
				var lo: float = PANELS[pi][1]
				var hi: float = PANELS[pi][2]
				draw_rect(r, Color(0.13, 0.14, 0.16))
				for tt in 15:
					var x := r.position.x + r.size.x * tt / 14.0
					draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(1, 1, 1, 0.07 if tt % 5 else 0.18))
				for g in range(int(ceil(lo)), int(floor(hi)) + 1):
					var y := r.end.y - r.size.y * (g - lo) / (hi - lo)
					draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(1, 1, 1, 0.3 if g == 0 else 0.09))
					draw_string(font, Vector2(r.position.x - 26, y + 4), str(g), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.6))
				draw_string(font, Vector2(r.position.x + 4, r.position.y + 14), "%s  %s" % [mode.to_upper(), PANELS[pi][0]], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.75))
				if pi == 1:
					for tt in [0.0, 0.5, 1.0, 1.4]:
						draw_string(font, Vector2(r.position.x + r.size.x * tt / 1.4 - 8, r.end.y + 14), "%.1fs" % tt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.6))
				for s in shots:
					if s[0] == mode:
						var x: float = r.position.x + r.size.x * float(s[1]) / 1.4
						draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(1, 0.8, 0.3, 0.25))
				for se in series:
					if se[4] != pi or se[5] != mode:
						continue
					var pts := PackedVector2Array()
					for p: Vector2 in se[3]:
						pts.append(Vector2(r.position.x + r.size.x * p.x / 1.4, r.end.y - r.size.y * (clampf(p.y, lo, hi) - lo) / (hi - lo)))
					if pts.size() > 1:
						draw_polyline(pts, se[1], se[2], true)
		var lx := 16.0
		var seen := {}
		for se in series:
			if seen.has(se[0]):
				continue
			seen[se[0]] = true
			draw_line(Vector2(lx, size.y - 14), Vector2(lx + 22, size.y - 14), se[1], se[2])
			draw_string(font, Vector2(lx + 26, size.y - 10), se[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
			lx += 34.0 + font.get_string_size(se[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x

func _plot(id: StringName, rows: Array) -> void:
	var before := read_csv(ProjectSettings.globalize_path("%s/before_%s.csv" % [OUT, id]))
	var vp := SubViewport.new()
	vp.size = Vector2i(1800, 900)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = false
	var p := Plot.new()
	p.size = Vector2(vp.size)
	p.title = "WFEEL %s: before (thin) vs %s (thick); orange lines = shots (%s)" % [id, tag, tag]
	var defs := [["pitch", Color(1.0, 0.35, 0.3), 0], ["yaw", Color(0.35, 0.65, 1.0), 0], ["roll", Color(0.75, 0.5, 1.0), 0],
		["fov", Color(0.4, 0.9, 0.5), 0], ["vm_z", Color(1.0, 0.8, 0.3), 1], ["vm_pitch", Color(0.9, 0.45, 0.8), 1]]
	for src in [[before, 1.2, 0.45, "before "], [rows, 2.6, 1.0, ""]]:
		var data: Array = src[0]
		if data.is_empty():
			continue
		for mode in ["hip", "ads"]:
			for d in defs:
				var pts: Array = []
				for r in data:
					if r["mode"] == mode:
						var val := float(r[d[0]]) * (0.1 if d[0] == "vm_pitch" else 1.0)
						pts.append(Vector2(float(r["t"]), val))
				var c: Color = d[1]
				c.a = src[2]
				p.series.append([String(src[3]) + d[0], c, src[1], pts, d[2], mode])
	for r in rows:
		if int(r["shot"]) == 1:
			p.shots.append([r["mode"], r["t"]])
	vp.add_child(p)
	add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s/%s_curve.png" % [OUT, id]))
	vp.queue_free()

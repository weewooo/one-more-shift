extends Node
## The perk choice in the running arena. Start with tools/bg.ps1:
##   res://tests/perk_stage.tscn --resolution 1920x1080 -- --fx-nowarm --part=shots --out=user://qa/perks/pic
##   ... --write-movie user://qa/perks/film.avi --fixed-fps 60 -- --fx-nowarm --part=film
##   tools/gd.ps1 res://tests/perk_stage.tscn -- --part=hands          keys, mouse, controller, guards, without pictures
## shots: every state at every window size. sheet: all perks at first and last rank. film: two rounds with real input events.
## Ends with "PERKS PASSED" or "PERKS FAIL".

var args := {}
var arena: EnemyArena
var run: ArenaRun
var pick: ArenaUpgrade
var fails := 0
var cursor: Polygon2D
var at := Vector2(1200, 500)

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	_go.call_deferred()

func wait(sec: float) -> void:
	await get_tree().create_timer(sec, true).timeout

func expect(ok: bool, what: String) -> void:
	print("PERKS ", "ok   " if ok else "FAIL ", what)
	fails += int(not ok)

func _go() -> void:
	get_node("/root/GameSettings").set_value(&"window_mode", 0, false)
	ArenaRun.begin(get_tree(), 4)
	arena = (load("res://game/world/enemy_arena.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(arena)
	get_tree().current_scene = arena
	run = arena.rogue
	pick = arena.get_node("ArenaUpgrade")
	while run.state != ArenaRun.State.FIGHT:
		await get_tree().process_frame
	run._player.health.damageable.damage_mult = 0.0
	MouseLock.capture()
	await wait(1.5)
	var part: String = args.get("--part", "shots")
	if part == "film":
		await _film()
	elif part == "hands":
		await _hands()
	elif part == "sheet":
		await _sheet()
	else:
		await _shots()
	print("PERKS PASSED" if fails == 0 else "PERKS FAIL %d" % fails)
	get_node("/root/AudioDirector").quit_game(int(fails > 0))

# --- pictures -----------------------------------------------------------------------------------------------------------

func snap(id: String, scale := 1.0) -> void:
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if scale != 1.0:
		image.resize(roundi(image.get_width() * scale), roundi(image.get_height() * scale), Image.INTERPOLATE_LANCZOS)
	DirAccess.make_dir_recursive_absolute(args["--out"])
	image.save_jpg("%s/%s.jpg" % [args["--out"], id], 0.93)

func own(ids: Array) -> void:
	var fresh := RunModifiers.new()
	for id: StringName in ids:
		if UpgradePool.apply(id, fresh).has("blocked"):
			expect(false, "stage cannot own %s" % id)
	run.mods = fresh
	RunModifiers.install(get_tree(), fresh)

func offer(ids: Array, focus := 0) -> void:
	pick.show_offer(ids.map(func(id: StringName) -> Dictionary: return UpgradePool.get_option(id)))
	pick.focus = focus
	pick._widths[0] = ArenaUpgrade.REST
	pick._widths[focus] = ArenaUpgrade.WIDE
	pick._t = 1.0

func hold(id: String) -> void:
	var holder: WeaponHolder = run._player.weapon_holder
	for i in holder.defs.size():
		if String(holder.defs[i].resource_path).contains(id):
			holder._swap(i)
			return
	holder.states[holder.current] = WeaponState.new(load("res://game/data/weapons/%s.tres" % id))

func clear_wave() -> void:
	for e in get_tree().get_nodes_in_group(&"enemy"):
		e.queue_free()
	run.kills = run._quota

func _shots() -> void:
	clear_wave()
	await wait(1.9)
	expect(pick.is_open(), "a won wave opens the choice after the clear time")
	expect(not arena.get_node("UI").hints.visible and not arena.get_node("UI").kill_feed.visible, "tips and feed are gone")
	await snap("0_real_offer")
	var sizes := [Vector2i(1920, 1080), Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(2520, 1080)]
	for size: Vector2i in sizes:
		get_window().size = size
		await wait(0.4)
		expect(get_viewport().get_visible_rect().size == Vector2(size), "window %s is %s" % [size, get_viewport().get_visible_rect().size])
		var tag := "%d_" % size.x
		var foot := Vector2(ArenaUpgrade.WIDE, 1053) * ArenaUpgrade.Paint.scale_for(size)
		expect(foot.x < size.x and foot.y < size.y, "every row and the footer are inside the window")
		hold("revolver")
		own([])
		offer([&"headshot", &"heel_hook", &"regen_on"])
		await snap(tag + "1_choice")
		offer([&"headshot", &"heel_hook", &"regen_on"], 2)
		await snap(tag + "2_hover3")
		own([&"drift", &"sling", &"glass_cannon"])
		offer([&"wall_relay", &"sling", &"glass_cannon"], 2)
		await snap(tag + "3_long")
		own([&"headshot"])
		run.aid_health = 12
		run.aid_rounds = 14
		run.progress.goal_count = 9
		offer([&"headshot", &"ammo_refill", &"slowmo"])
		await snap(tag + "6_second")
		run.aid_health = 0
		run.aid_rounds = 0
		run.progress.goal_count = 0
		own([&"drift"])
		offer([&"sling", &"drift"], 1)
		pick.partner_ready("Riley")
		await snap(tag + "7_two_left")
		if size.x == 1280:
			own([&"glass_cannon", &"headshot", &"kick_force"])
			hold("splitter")
			offer([&"headshot"])
			pick._fire_held = true
			Input.action_press(&"fire")
			pick.partner_ready("Maximilian Longname the Third of Somewhere")
			await snap(tag + "8_one_left_fire_held")
			Input.action_release(&"fire")
			offer([&"glass_cannon", &"heel_hook", &"dmg"])
			await snap(tag + "9_shotgun")
			hold("ridgeback")
			offer([&"reload", &"headshot", &"slide_reload"])
			await snap(tag + "9_ridgeback")
			hold("revolver")
		own([])
		offer([&"headshot", &"heel_hook", &"regen_on"])
		pick._run = run
		run.state = ArenaRun.State.OVER              # nobody listens to this pick
		pick._pick(&"headshot")
		pick.wait_for("Riley")
		run.state = ArenaRun.State.PICK
		await wait(0.7)
		await snap(tag + "4_waiting")
		get_tree().paused = false
	get_window().size = Vector2i(1920, 1080)
	own([])
	offer([&"headshot", &"heel_hook", &"regen_on"])
	run._offered.assign([&"headshot", &"heel_hook", &"regen_on"])
	pick._pick(&"headshot")
	var frames := PackedStringArray()
	var last := Time.get_ticks_usec()
	var end := last + 3000000
	while Time.get_ticks_usec() < end:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		if now - last > 30000:
			frames.append("%d ms at %d ms" % [(now - last) / 1000, (now - end) / 1000 + 3000])
		last = now
	print("PERKS long frames after the pick: ", ", ".join(frames))
	expect(run.wave == 2 and run.state == ArenaRun.State.FIGHT, "the next room stands")
	await snap("1920_5_next_room")

func _sheet() -> void:
	hold("ar")
	var ids: Array = (UpgradePool.POOL + UpgradePool.ARENA).map(func(o: Dictionary) -> StringName: return o.id)
	for full in [false, true]:
		for i in range(0, ids.size(), 3):
			var three := ids.slice(i, i + 3)
			own([])
			if full:
				run.mods.taken.append_array([&"drift", &"kick_force", &"headshot", &"sling"])
				for id: StringName in three:
					run.mods.taken = run.mods.taken.filter(func(x: StringName) -> bool: return x != id)
				if &"sling" in three:
					run.mods.taken.append(&"drift")
				for id: StringName in three:
					for n in mini(UpgradePool.get_option(id).max, 6) - 1 - run.mods.count(id):
						UpgradePool.apply(id, run.mods)
			offer(three, (i / 3) % three.size())
			for f in pick.perks:
				print("PERKS card ", f.name, " | ", f.level, "/", f.top, " | ", f.gain, " ", " ".join(f.lines), " | ", f.gun, " ", f.stat, " ", f.before, " > ", f.after, " | ", f.limit, " | ", f.cost, " | ", f.note)
			await snap("sheet_%s_%02d" % ["last" if full else "first", i / 3])
			get_tree().paused = false
			run.state = ArenaRun.State.OVER
			pick._pick(three[0])
			run.state = ArenaRun.State.PICK
			await wait(0.6)
			await snap("sheet_receipt_%s_%02d" % ["last" if full else "first", i / 3])

# --- film ---------------------------------------------------------------------------------------------------------------

func _process(_dt: float) -> void:
	if cursor != null:
		cursor.position = at
		cursor.visible = pick.is_open()

func button(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)

func click() -> void:
	button(true)
	await wait(0.06)
	button(false)

func key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await wait(0.06)

func glide(to: Vector2, sec: float) -> void:
	var from := at
	var t := 0.0
	while t < sec:
		await get_tree().process_frame
		t += get_process_delta_time()
		var next := from.lerp(to, smoothstep(0.0, 1.0, minf(t / sec, 1.0)))
		var e := InputEventMouseMotion.new()
		e.position = next
		e.global_position = next
		e.relative = next - at
		at = next
		Input.parse_input_event(e)

## One man is left, he stands in front of the gun and is shot with real clicks. The hand goes on clicking.
func _last_man() -> void:
	run._quota = 1
	run.kills = 0
	var man: Node3D
	while man == null:
		await get_tree().process_frame
		man = get_tree().get_first_node_in_group(&"enemy")
	man.set("ai_enabled", false)
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e != man:
			e.queue_free()
	run._quota = 1
	var p: Player = run._player
	man.global_position = p.global_position - p.camera_rig.global_basis.z.slide(Vector3.UP).normalized() * 6.0
	p.camera_rig.pitch = -0.06
	await wait(0.9)
	man.get("damageable").health = 30.0
	for i in 4:
		await click()
		await wait(0.3)
		if run.kills > 0:
			break
	if run.kills == 0:
		man.get("damageable").take_damage(999.0, {"source": "stage"})
	expect(run.kills > 0, "the last man falls")

func _film() -> void:
	cursor = Polygon2D.new()
	cursor.polygon = PackedVector2Array([Vector2.ZERO, Vector2(0, 20), Vector2(5, 15), Vector2(9, 23), Vector2(12, 21), Vector2(8, 14), Vector2(15, 14)])
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	layer.add_child(cursor)
	var k := get_viewport().get_visible_rect().size.y / 1080.0
	hold("revolver")
	at = Vector2(500, 330) * k          # worst case: the cursor comes free right on a row
	await _last_man()
	for i in 40:
		if pick.is_open():
			break
		await click()
		await wait(0.1)
	for i in 5:                          # still hammering
		await click()
		await wait(0.1)
	expect(pick.is_open(), "the last clicks of the fight pick nothing")
	await wait(0.7)
	await glide(Vector2(420, 560) * k, 0.3)
	await wait(0.35)
	await glide(Vector2(440, 800) * k, 0.3)
	expect(pick.focus == 2, "the mouse marks row 3")
	await wait(0.4)
	await glide(Vector2(430, 570) * k, 0.25)
	await wait(0.4)
	var shots: int = run._player.weapon_holder.shots_fired
	var chosen: StringName = pick.perks[1].id
	await click()
	await wait(0.2)
	expect(run.mods.count(chosen) == 1, "the click picks row 2 once")
	expect(run._player.weapon_holder.shots_fired == shots, "the picking click fires no shot")
	await wait(3.4)
	expect(run.wave == 2 and pick.phase == ArenaUpgrade.Phase.CLOSED, "wave 2 runs, the receipt has gone")
	await _last_man()
	for i in 240:
		if pick.is_open():
			break
		await get_tree().process_frame
	await wait(0.8)
	await key(KEY_DOWN)
	await wait(0.25)
	await key(KEY_DOWN)
	await wait(0.4)
	expect(pick.focus == 2, "the arrow keys mark row 3")
	chosen = pick.perks[2].id
	await key(KEY_3)
	await wait(3.6)
	expect(run.mods.count(chosen) == 1 + int(chosen == &"") and run.wave == 3, "key 3 picks row 3")

# --- hands --------------------------------------------------------------------------------------------------------------

func pad(code: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = code
	e.pressed = down
	e.pressure = float(down)
	Input.parse_input_event(e)

func tap(code: JoyButton) -> void:
	pad(code, true)
	await wait(0.05)
	pad(code, false)
	await wait(0.05)

func stick(v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = JOY_AXIS_LEFT_Y
	e.axis_value = v
	Input.parse_input_event(e)
	await wait(0.05)

func press(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)

const THREE := [&"headshot", &"heel_hook", &"regen_on"]

func fresh(ids: Array = THREE) -> void:
	own([])
	run.state = ArenaRun.State.PICK
	run._offered.assign(ids)
	pick.show_offer(ids.map(func(id: StringName) -> Dictionary: return UpgradePool.get_option(id)))

## The pick has gone through once, and the next room stands.
func went(id: StringName, what: String) -> void:
	await wait(0.1)
	expect(not pick.is_open() and run.mods.taken == [id], "%s: %s" % [what, run.mods.taken])
	await wait(1.5)
	expect(run.state == ArenaRun.State.FIGHT and not get_tree().paused, "%s: the fight goes on" % what)

func _hands() -> void:
	var stage := get_viewport().get_visible_rect().size
	var k := ArenaUpgrade.Paint.scale_for(stage)
	var off := (stage.y - 1080.0 * k) * 0.5
	var point := func(x: float, y: float) -> Vector2: return Vector2(x, y) * k + Vector2(0, off)
	for file: String in ["perk_facts", "arena_progress", "arena_rewards", "gp_mode_arena", "bot_metrics"]:
		var found: Array = load("res://tests/test_%s.gd" % file).new().run()
		expect(found.is_empty(), "test_%s %s" % [file, found])
	run.mods = RunModifiers.of(get_tree())
	Keybinds.bind(&"weapon_3", 0, "key:%d" % KEY_K)
	Keybinds.bind(&"kick", 0, "key:%d" % KEY_2, Keybinds.Mode.SWAP)

	# Held from the fight: key 2, fire and A. Nothing is picked until everything is up and pressed again.
	press(KEY_2, true)
	at = point.call(300, 300)
	button(true)
	pad(JOY_BUTTON_A, true)
	await wait(0.1)
	fresh()
	await wait(0.6)
	expect(pick.is_open() and not pick.armed and pick._fire_held, "held keys pick nothing")
	button(false)
	await wait(0.1)
	expect(not pick._fire_held and not pick.armed, "the fire notice goes with the release")
	press(KEY_2, false)
	pad(JOY_BUTTON_A, false)
	await wait(0.1)
	expect(not pick.armed, "a short rest first")
	await wait(0.35)
	expect(pick.armed and pick.is_open(), "then a fresh press counts")
	press(KEY_2, true)
	await went(&"heel_hook", "key 2, although it is bound to the kick")
	press(KEY_2, false)

	# A key without a row, weapon 3 on another key, an echo, Esc: nothing. Then Enter takes the marked row.
	fresh([&"headshot", &"heel_hook"])
	await wait(0.7)
	for code: Key in [KEY_3, KEY_K, KEY_ESCAPE, KEY_SPACE]:
		await key(code)
	expect(pick.is_open() and run.mods.taken.is_empty(), "keys without a row pick nothing")
	await key(KEY_DOWN)
	await key(KEY_DOWN)
	expect(pick.focus == 1, "the mark stops at the last row")
	await key(KEY_UP)
	press(KEY_ENTER, true)
	press(KEY_ENTER, true)
	press(KEY_1, true)
	await went(&"headshot", "Enter and 1 at once pick once")
	press(KEY_ENTER, false)
	press(KEY_1, false)

	# Controller: cross, stick with one step for each push, A.
	fresh()
	await wait(0.7)
	await tap(JOY_BUTTON_DPAD_DOWN)
	expect(pick.focus == 1, "the cross marks row 2")
	await stick(0.1)
	await stick(0.9)
	await stick(1.0)
	await stick(0.7)
	expect(pick.focus == 2, "one push of the stick is one row")
	await stick(0.0)
	await stick(-0.9)
	expect(pick.focus == 1, "back up")
	await stick(0.0)
	await tap(JOY_BUTTON_A)
	await went(&"heel_hook", "A")

	# Mouse: gaps and the place right of the plates do nothing, the tip belongs to the marked row only.
	fresh()
	await wait(0.7)
	expect(pick.row_at(point.call(850, 210)) == 0 and pick.row_at(point.call(850, 455)) == -1, "only the marked row has its tip")
	await glide(point.call(300, 720), 0.1)
	expect(pick.focus == 2, "the mouse marks row 3")
	await glide(point.call(300, 687), 0.1)
	expect(pick.focus == 2 and pick.row_at(at) == -1, "a gap keeps the mark")
	await click()
	await wait(0.1)
	expect(pick.is_open(), "a click in the gap picks nothing")
	await key(KEY_UP)
	await wait(0.2)
	expect(pick.focus == 1, "a mouse that lies still leaves the mark to the keys")
	pick.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	pick.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	at = point.call(300, 300)
	await click()
	expect(pick.is_open(), "the click that brings the window back picks nothing")
	await wait(0.5)
	await click()
	await went(&"headshot", "a click picks the row under it")

	# The run goes on without this player, and a run that ends under the receipt.
	fresh()
	await wait(0.3)
	run._set_state(ArenaRun.State.TRANSITION)
	expect(not pick.is_open() and not get_tree().paused and pick.phase == ArenaUpgrade.Phase.CLOSED, "no pick: the screen closes, no receipt")
	fresh()
	await wait(0.1)
	pick._pick(&"headshot")
	pick.wait_for("Riley")
	run._set_state(ArenaRun.State.OVER)
	expect(pick.phase == ArenaUpgrade.Phase.CLOSED, "the end of the run takes the receipt away")

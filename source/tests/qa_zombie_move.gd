extends Node
## Zombies as the player sees them, one after the other in the real match map: real gun, real kill effect, thinking zombie. Left the player's
## view, right a camera beside him, 60 pictures a second. Every film also writes its numbers, one line per picture (motion.csv).
## .\tools\bg.ps1 res://tests/qa_zombie_move.tscn --resolution 1280x720 --fixed-fps 60 -- --fx-nowarm --set=hits --out=./zombie2/x
## Headless the same numbers without pictures. --off=stop,stand,sway switches one suspect off.
const Rules := preload("res://game/modes/survival_rules.gd")
const Meter := preload("res://tests/pose_meter.gd")
const Hand := preload("res://tests/qa_hits_game.gd").Hand
## name, class of speed, metres ahead, plan [[s after he walks, part, deadly], ...], seconds filmed, extra
const SETS := {
	"hits": [
		["kopf", 0, 7.0, [[0.0, "Head", false]], 3.0, ""],
		["brust", 0, 7.0, [[0.0, "Spine2", false]], 3.0, ""],
		["bein", 1, 7.5, [[0.0, "LeftUpLeg", false]], 3.0, ""],
		["kopf_brust", 1, 8.0, [[0.0, "Head", false], [0.45, "Spine2", false]], 3.0, ""],
		["laeufer_brust", 3, 11.0, [[0.0, "Spine2", false]], 1.8, ""],
	],
	"kills": [
		["tot_brust", 0, 6.0, [[0.0, "Spine2", true]], 2.6, ""],
		["tot_kopf", 0, 6.0, [[0.0, "Head", true]], 2.6, ""],
		["tot_serie", 1, 7.0, [[0.0, "Spine2", true]], 2.6, "streak"],
		["tot_letzter", 1, 7.0, [[0.0, "Spine2", true]], 2.6, "last"],
		["tot_laeufer", 3, 11.0, [[0.0, "Spine2", true]], 2.2, ""],
		["erst_dann_tot", 1, 8.0, [[0.0, "Spine", false], [0.5, "Spine2", true]], 2.6, ""],
	],
	"walk": [
		["schleicht", 0, 7.0, [], 4.0, "walk"],
		["geht", 1, 9.0, [], 3.2, "walk"],
		["trabt", 2, 12.0, [], 2.6, "walk"],
		["rennt", 3, 14.0, [], 2.4, "walk"],
	],
}
var out := "user://qa/zombie2/run"
var headless := DisplayServer.get_name() == "headless"
var player: Player
var run: ArenaRun
var hand := Hand.new()
var off: PackedStringArray
var side_view: SubViewport
var side := Camera3D.new()
var lane := Vector3.FORWARD
var spot := Vector3.ZERO
var csv: FileAccess
var bad := 0
var _n := 0

func _arg(key: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.get_slice("=", 1)
	return fallback

func _ready() -> void:
	OS.add_logger(preload("res://tests/log_guard.gd").new())
	out = _arg("out", out)
	off = _arg("off", "").split(",", false)
	DirAccess.make_dir_recursive_absolute(out)
	if "--gaits" in OS.get_cmdline_user_args():
		_gaits()
		get_node("/root/AudioDirector").quit_game(0)
		return
	seed(4)
	hand.drives_look = true
	if "stop" in off:
		GameSettings.set_value(&"kill_freeze", false, false)
	Loadout.set_slots(StringName(_arg("gun", "pistol")), &"smg")
	get_tree().set_meta(&"oms_survival", true)
	ArenaRun.begin(get_tree(), 4)
	var arena := preload("res://game/world/enemy_arena.tscn").instantiate() as EnemyArena
	add_child(arena)
	run = arena.rogue
	player = arena.get_node("Player")
	while run.solo == null or run.solo.game == null:
		await get_tree().physics_frame
	run.solo.game.rest_left = 9999.0
	await get_tree().create_timer(1.0).timeout
	player.input = hand
	await _no_double_jump()
	_find_lane()
	if not headless:
		side_view = SubViewport.new()
		side_view.size = Vector2i(640, 720)
		side_view.msaa_3d = Viewport.MSAA_4X
		side_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(side_view)
		side_view.add_child(side)
		side.current = true
	csv = FileAccess.open(out.path_join("motion.csv"), FileAccess.WRITE)
	csv.store_line("film,t,mode,pace,turn,move,tilt,hips,own_speed,foot_l,foot_r")
	if "--cost" in OS.get_cmdline_user_args():
		await _cost()
		get_node("/root/AudioDirector").quit_game(0)
		return
	for set_ in _arg("set", "hits").split(","):
		if not SETS.has(set_):
			printerr("unknown set ", set_)
			bad += 1
			continue
		for job: Array in SETS[set_]:
			if _arg("only", job[0]) != job[0]:
				continue
			for luck in _arg("seed", "1").split(","):
				await _film(job, int(luck))
	csv.close()
	print("ZOMBIE MOVE ", "DONE" if bad == 0 else "FAILED")
	get_node("/root/AudioDirector").quit_game(int(bad > 0))

## The longest free floor from the place where the match begins, the player at one end of it.
func _find_lane() -> void:
	var space := player.get_world_3d().direct_space_state
	var map := player.get_world_3d().navigation_map
	var most := 0.0
	for ring in 9:
		var from := player.global_position + (Vector3.ZERO if ring == 0 else Vector3.FORWARD.rotated(Vector3.UP, TAU * ring / 8.0) * 3.0)
		from = NavigationServer3D.map_get_closest_point(map, from)
		for i in 48:
			var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 48.0)
			var free := 17.0
			for aside: float in [-0.9, 0.0, 0.9]:
				var a := from + Vector3.UP * 0.6 + dir.cross(Vector3.UP) * aside
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + dir * 17.0, 1))
				if not hit.is_empty():
					free = minf(free, a.distance_to(hit.position))
			if free > most:
				most = free
				lane = dir
				spot = from
	print("lane %.1f m from %s to %s" % [most, spot.snappedf(0.1), lane.snappedf(0.01)])

func _spawn(pace: int, away: float, luck: int) -> Rifleman:
	_n += 1
	var kind: int = Rules.Kind.RUNNER if pace == Rules.Pace.SPRINT else Rules.Kind.WALKER
	var e := EnemyArena.RIFLEMAN.instantiate() as Rifleman
	e.equipment_seed = hash([luck, _n])
	e.config = Rules.config(int(_arg("wave", "4")), kind, pace, Rules.own_tempo(e.equipment_seed))
	e.variant = e.config.role
	e.set_meta(&"zombie_kind", kind)
	e.position = run.arena.to_local(NavigationServer3D.map_get_closest_point(player.get_world_3d().navigation_map, spot + lane * away) + Vector3.UP * 0.03)
	run.arena.add_child(e)
	e.rotation.y = atan2(lane.x, lane.z)
	e.home = e.global_position
	e.brain.notify_hurt(player.global_position, 1.0)
	return e

func _film(job: Array, luck: int) -> void:
	var name_: String = "%s_%d" % [job[0], luck]
	player.global_position = spot + Vector3.UP * 0.05
	player.velocity = Vector3.ZERO
	hand.fire = false
	seed(luck * 31)
	var e := _spawn(job[1], job[2], luck)
	var plan: Array = job[3]
	if "sway" in off:
		e.footing.weight = 0.0
	var punch := player.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n.get_script() != null and n.get_script().resource_path.ends_with("combat_punch.gd"))
	var meter := Meter.new()
	var t := -0.7
	var shot := 0
	var hit_at := INF
	var died := INF
	var down := INF
	var own := 0.0
	var back := 0.0            ## s after the hit until he goes at his own pace again
	var lost := 0.0            ## s of his way the hit cost him
	var upright := 0.0         ## s he stands after his death
	var frame := 0
	var feet := {}
	var got := {}
	e.damageable.damaged.connect(func(_a: float, info: Dictionary) -> void: got["info"] = info)
	while t < float(job[4]):
		var want: Array = plan[shot] if shot < plan.size() else []
		for k in 2:
			await get_tree().physics_frame
			hand.fire = false
			player.health.damageable.health = player.health.damageable.max_health
			for s in player.weapon_holder.states:
				s.mag = maxi(s.mag, 5)
			var part: String = want[1] if not want.is_empty() else "Spine2"
			if e.is_dead() or hit_at < INF and want.is_empty():
				part = ""
			if part != "":
				var to := Meter.bone_of(e, part).origin + (Vector3.UP * 0.07 if part == "Head" else Vector3.ZERO) - player.camera_rig.global_position
				hand.yaw = atan2(-to.x, -to.z)
				hand.pitch = atan2(to.y, Vector2(to.x, to.z).length())
			if not want.is_empty() and k == 1 and t >= float(want[0]) + (0.0 if hit_at == INF else maxf(0.0, hit_at - float(plan[0][0]))) and not got.has("info"):
				if want[2]:
					e.damageable.health = 1.0
				else:
					e.damageable.max_health = 900.0
					e.damageable.health = 900.0
				if job[5] == "streak" and not punch.is_empty():
					punch[0].set("_kills", [punch[0].get("_clock"), punch[0].get("_clock")] as Array[float])
				hand.fire = true
		if got.has("info"):
			hit_at = minf(hit_at, t)
			print("  %s: %.2f s %s zone %s, health %.0f, %s" % [name_, t, want[1], got.info.get("zone"), e.damageable.health, "dead" if e.is_dead() else Rifleman.Mode.keys()[e.mode]])
			got.clear()
			shot += 1
			if e.is_dead():
				died = t
				if job[5] == "last":
					run.solo.linger(e)
					run.solo.game.set("rest_left", 9999.0)
					var stop: Node = punch[0].get("_body").stop if not punch.is_empty() else null
					if stop != null:
						stop.kill(e, &"last")
		elif shot < plan.size() and t > float(plan[shot][0]) + 1.5 and hit_at == INF:
			printerr("FAIL %s: never hit" % name_)
			bad += 1
			break
		if not is_instance_valid(e) or e.mode == Rifleman.Mode.GONE:
			break
		meter.look(e, 1.0 / 60.0)
		if t < 0.0 or hit_at == INF and not plan.is_empty():
			meter.longest = 0.0
			own = lerpf(own, e._hv.length(), 0.2)
		elif down < INF:
			meter.forget()      # lying still is what the dead do
		if hit_at < INF and not e.is_dead():
			var pace_now := e._hv.length() if e.mode == Rifleman.Mode.ALIVE else 0.0
			lost += maxf(0.0, 1.0 - pace_now / maxf(own, 0.1)) / 60.0
			if pace_now < own * 0.8:
				back = t - hit_at
		if died < INF and meter.tilt < 0.7 and meter.hips.y > e.global_position.y + 0.55:
			upright = t - died
		if died < INF and down == INF and meter.hips.y < e.global_position.y + 0.45:
			down = t
		var slide := []
		for i in 2:
			var foot := Meter.bone_of(e, ["LeftFoot", "RightFoot"][i]).origin
			var was: Vector3 = feet.get(i, foot)
			slide.append((foot - was).slide(Vector3.UP).length() * 60.0 if foot.y - e.global_position.y < 0.13 and absf(foot.y - was.y) < 0.004 else -1.0)
			feet[i] = foot
		csv.store_line("%s,%.3f,%s,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f" % [name_, t - (hit_at if hit_at < INF else 0.0), Rifleman.Mode.keys()[e.mode], e.local_time.scale, meter.turn, meter.move, meter.tilt, meter.hips.y - e.global_position.y, e._hv.length(), slide[0], slide[1]])
		if not headless:
			var mid := Vector3(meter.hips.x, e.global_position.y, meter.hips.z)
			var across := lane.cross(Vector3.UP)
			side.global_position = mid + across * 2.9 - lane * (0.9 if job[5] != "walk" else 0.0) + Vector3.UP * 1.15
			side.look_at(mid + Vector3.UP * 0.85)
			side.fov = 46
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img = img.get_region(Rect2i(240, 0, 800, 720))
			var by := side_view.get_texture().get_image()
			by.convert(Image.FORMAT_RGB8)
			var both := Image.create(1440, 720, false, Image.FORMAT_RGB8)
			both.blit_rect(img, Rect2i(0, 0, 800, 720), Vector2i.ZERO)
			both.blit_rect(by, Rect2i(0, 0, 640, 720), Vector2i(800, 0))
			both.save_jpg(out.path_join("%s_%04d.jpg" % [name_, frame]), 0.9)
		frame += 1
		t += 1.0 / 60.0
	if died < INF:
		print("FILM %-17s dead: upright for %.2f s, on the floor after %.2f s, longest still %.0f ms" % [name_, upright, down - died, meter.longest * 1000.0])
	elif hit_at < INF:
		print("FILM %-17s hit: own pace again after %.2f s, cost %.2f s of way, longest still %.0f ms, stumbles %d falls %d" % [name_, back, lost, meter.longest * 1000.0, e.stumbles, e.falls])
	else:
		print("FILM %-17s walked, longest still %.0f ms" % [name_, meter.longest * 1000.0])
	e.queue_free()
	await get_tree().create_timer(0.7).timeout

## --gaits: how much of the body takes part in a gait, the range of every part over one cycle in degrees or cm, and the slide of a standing foot.
func _gaits() -> void:
	var e := EnemyArena.RIFLEMAN.instantiate() as Rifleman
	e.variant = &"infected"
	e.ai_enabled = false
	add_child(e)
	var sk: Skeleton3D = e.skeleton
	var moves := InfectedMoves.shared()
	var rig := InfectedMoves.rig_of(sk)
	print("move                speed  len  cad | hipbob hipyaw hiproll | chestyaw chestroll chestpitch | headyaw headpitch | Larm Lelbow Rarm Relbow | knee(min,max) | stance slide/m | air")
	for list: Array in InfectedAnim.CLASSES:
		var seen := {}
		for nm: StringName in list:
			if seen.has(nm):
				continue
			seen[nm] = true
			var c := moves.clip(rig, nm)
			var v := {}
			var toes := [[], []]
			for f in c.frames:
				for b in InfectedMoves.COUNT:
					sk.set_bone_pose_rotation(rig.bone[b], c.rot[f * InfectedMoves.COUNT + b])
				sk.set_bone_pose_position(rig.bone[0], c.hip[f])
				var g := func(b: String) -> Transform3D: return sk.get_bone_global_pose(sk.find_bone(EnemyRig.P + b))
				var up: Vector3 = (g.call("Neck").origin - g.call("Hips").origin).normalized()
				var across: Vector3 = (g.call("RightArm").origin - g.call("LeftArm").origin).normalized()
				var pel: Vector3 = (g.call("RightUpLeg").origin - g.call("LeftUpLeg").origin).normalized()
				_put(v, "bob", g.call("Hips").origin.y * 100)
				_put(v, "hy", rad_to_deg(atan2(pel.z, absf(pel.x))))
				_put(v, "hr", rad_to_deg(asin(pel.y)))
				_put(v, "cy", rad_to_deg(atan2(across.z, absf(across.x))))
				_put(v, "cr", rad_to_deg(asin(across.y)))
				_put(v, "cp", rad_to_deg(atan2(up.z, up.y)))
				var h: Basis = g.call("Head").basis.orthonormalized()
				_put(v, "h1", rad_to_deg(h.get_euler().y))
				_put(v, "h2", rad_to_deg(h.get_euler().x))
				for s in ["Left", "Right"]:
					var arm: Vector3 = (g.call(s + "ForeArm").origin - g.call(s + "Arm").origin).normalized()
					var fore: Vector3 = (g.call(s + "Hand").origin - g.call(s + "ForeArm").origin).normalized()
					_put(v, s + "a", rad_to_deg(atan2(arm.z, -arm.y)))
					_put(v, s + "e", rad_to_deg(arm.angle_to(fore)))
					var th: Vector3 = (g.call(s + "Leg").origin - g.call(s + "UpLeg").origin).normalized()
					var sh: Vector3 = (g.call(s + "Foot").origin - g.call(s + "Leg").origin).normalized()
					_put(v, "k", rad_to_deg(th.angle_to(sh)))
					toes[0 if s == "Left" else 1].append(g.call(s + "ToeBase").origin)
			var step := c.speed * c.length / c.frames
			var slide := 0.0
			var air := 0
			for i in 2:
				for f in c.frames:
					var n := (f + 1) % c.frames
					if c.feet[f] & (1 << i) and c.feet[n] & (1 << i):
						var d: Vector3 = toes[i][n] - toes[i][f]
						slide += absf(d.z * sk.global_basis.z.z - step) if d.z * sk.global_basis.z.z > 0 else absf(absf(d.z) - step)
			for f in c.frames:
				air += int(c.feet[f] == 0)
			var r := func(k: String) -> String: return "%4.0f" % (v[k][1] - v[k][0])
			print("%-18s %5.2f %5.2f %4.0f | %s %s %s | %s %s %s | %s %s | %s %s %s %s | %3.0f %3.0f | %.2f | %2.0f%%" % [nm, c.speed, c.length, 120.0 / c.length, r.call("bob"), r.call("hy"), r.call("hr"), r.call("cy"), r.call("cr"), r.call("cp"), r.call("h1"), r.call("h2"),
				r.call("Lefta"), r.call("Lefte"), r.call("Righta"), r.call("Righte"), v.k[0], v.k[1], slide / maxf(c.speed * c.length, 0.01), 100.0 * air / c.frames])
	e.queue_free()

func _put(v: Dictionary, k: String, x: float) -> void:
	if not v.has(k):
		v[k] = [x, x]
	v[k][0] = minf(v[k][0], x)
	v[k][1] = maxf(v[k][1], x)

## --cost: ms per tick for a full wave of 14 around the player, walking, then with a bullet into one of them ten times a second.
func _cost() -> void:
	player.global_position = spot + Vector3.UP * 0.05
	var pack: Array[Rifleman] = []
	for i in 14:
		pack.append(_spawn(i % 4, 5.0 + i * 0.8, i))
	for what: String in ["walking", "under fire"]:
		await get_tree().create_timer(0.8).timeout
		var all: Array[float] = []
		for i in 360:
			await get_tree().physics_frame
			player.health.damageable.health = player.health.damageable.max_health
			for e in pack:
				if e.global_position.distance_to(spot) < 3.0:      # back to the start, so that all of them go on walking
					e.global_position = NavigationServer3D.map_get_closest_point(player.get_world_3d().navigation_map, spot + lane * (9.0 + e.get_index() % 7))
			if what == "under fire" and i % 12 == 0:
				var e: Rifleman = pack[i / 12 % 14]
				e.damageable.max_health = 9000.0
				e.damageable.health = 9000.0
				e.damageable.take_damage(26.0, {"source": "player", "player_shot": true, "weapon": load("res://game/data/weapons/pistol.tres"), "hit_bone": EnemyRig.P + "Spine2",
						"zone": WeaponDef.Zone.BODY, "point": Meter.bone_of(e, "Spine2").origin, "dir": -lane, "distance": 6.0})
			all.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		all.sort()
		print("COST 14 %s: median %.2f ms, 90 %% %.2f ms" % [what, all[180], all[324]])

## One jump only in this mode, two everywhere else, and nothing to use hangs or stands where only a second jump would reach: every station has
## walkable floor beside it that the zombies' own way net connects with the start.
func _no_double_jump() -> void:
	var other := load("res://game/data/default_movement.tres") as MovementTuning
	if player.locomotion.tuning.air_jumps != 0 or player.locomotion.air_jumps_left != 0 or other.air_jumps != 1:
		printerr("FAIL double jump: Zombie %d, other modes %d" % [player.locomotion.tuning.air_jumps, other.air_jumps])
		bad += 1
	var game: Node = run.solo.game
	for i in game.doors.size():
		game.open_door(i)
	await get_tree().create_timer(1.0).timeout      # the way net takes the opened doors in over a few frames
	var map := player.get_world_3d().navigation_map
	var far := 0
	for s: Dictionary in game.stations:
		var at: Vector3 = s.at
		var floor_ := NavigationServer3D.map_get_closest_point(map, at)
		var way := NavigationServer3D.map_get_path(map, player.global_position, floor_, true)
		if (at - floor_).slide(Vector3.UP).length() > 2.0 or absf(at.y - floor_.y) > 2.2 or way.is_empty() or way[-1].distance_to(floor_) > 0.6:
			printerr("FAIL %s at %s: floor %s, the way there ends at %s" % [s.kind, at.snappedf(0.1), floor_.snappedf(0.1), way[-1].snappedf(0.1) if not way.is_empty() else "nowhere"])
			far += 1
	bad += far
	print("NO DOUBLE JUMP: %d stations, %d out of reach" % [game.stations.size(), far])

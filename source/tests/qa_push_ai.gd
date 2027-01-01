extends Node
## How hard a Push hall presses and how sensibly its enemies act. Fixed seeds, no pictures, about a minute per run.
##   --style=sprint   runs for the exit all the time and shoots at what stands ahead of it
##   --style=blind    runs and never shoots
##   --style=clear    stays in a hall until nobody who has seen it is left (at most 40 s)
##   --style=watch    stands 7 m inside every hall for 16 s and does nothing: the enemies alone
##   --seed=11  --from=1  --halls=5
## A death is counted and he goes on with full health, so one run gives the pressure of every hall and the halls per life.
## .\tools\gd.ps1 -TimeoutSec 280 res://tests/qa_push_ai.tscn --fixed-fps 60 '--' --style=sprint --seed=11 --from=1 --halls=5

## The first script error ends the run at once: a broken probe must not hold a lane until its time limit.
class FirstError extends Logger:
	func _log_error(_function: String, file: String, line: int, code: String, why: String, _notify: bool, type: int, _trace: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_SCRIPT:
			print("PAI STOPPED script error %s:%d %s %s" % [file, line, code, why])
			OS.kill(OS.get_process_id())

class Runner extends TestBot:
	var style := "sprint"
	var hold := false            ## clear: stay here
	var strafe := 0.0

	func _enemies() -> Array:
		var all := super._enemies()
		if style != "sprint" and style != "clear":
			return []
		if style == "clear" or player == null:
			return all
		# Shoots on the way: only at what is less than 60 degrees off his path. He never turns round for anybody.
		var way := (_target - player.global_position).slide(Vector3.UP)
		if _path.size() > 1:
			way = (_next_point() - player.global_position).slide(Vector3.UP)
		return all.filter(func(e: Node3D) -> bool:
			var to := (e.global_position - player.global_position).slide(Vector3.UP)
			return to.length() < 3.0 or way.length() < 0.5 or way.angle_to(to) < deg_to_rad(60.0))

	func _move_world(dir: Vector3, strength := 1.0) -> void:
		if style == "watch":
			dir = Vector3.ZERO
		elif hold:
			strafe += get_physics_process_delta_time()
			dir = Vector3(cos(rig.yaw), 0, -sin(rig.yaw)) * (1.0 if fmod(strafe, 2.4) < 1.2 else -1.0)
		super._move_world(dir, strength)

const STEP := 6                  ## ticks between two samples
const NONE := -1
const PushRoute := preload("res://game/world/gen/push_route.gd")

var args := {}
var world: Node3D
var player: Player
var st: ChunkStreamer
var enc: PushEncounters
var bot: Runner
var halls := {}                  ## hall -> {t, n, alive, awake, near, fire, behind, most_*, dmg, room}
var men := {}                    ## instance id -> what one enemy did
var deaths: Array = []

func _ready() -> void:
	OS.add_logger(FirstError.new())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			args[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	if args.has("break"):               # shows that the guard works
		get_tree().set("no_such", 1)
		(get_tree() as Variant).no_such = 1
	seed(int(args.get("seed", "11")))
	world = (load("res://game/world/gen/push.tscn") as PackedScene).instantiate() as Node3D
	world.set("seed_override", int(args.get("seed", "11")))
	add_child(world)
	player = world.get("player") as Player
	st = world.get("streamer") as ChunkStreamer
	enc = world.get("encounters") as PushEncounters
	player.health.auto_restart = false
	for i in 20:
		await get_tree().physics_frame
	var first := int(args.get("from", "1"))
	if first > 1:
		await _skip_to(first)
	bot = Runner.new()
	bot.style = args.get("style", "sprint")
	bot.style = "blind" if bot.style == "watch" else bot.style
	bot.duration = 100000.0
	bot.autoquit = false
	bot.set("seeks", false)      # 0.4.2 has no such switch
	bot.out_path = "user://bot/qa_push_ai.json"
	bot.name = "TestBot"
	get_tree().root.add_child(bot)
	await _play(first, int(args.get("halls", "5")))
	_report()
	bot.free()
	world.free()
	get_node("/root/AudioDirector").quit_game(0)

func _route() -> PushRoute:
	return st.gen as PushRoute

## Puts him at the door of the piece before hall `hall`, nobody spawns on the way.
func _skip_to(hall: int) -> void:
	enc.enabled = false
	var goal := 0
	while _route().hall_of(goal) < hall:
		goal += 1
		_route().ensure_depth(goal + 4)
	goal -= 1
	for step in range(st.cur + 1, goal + 1):
		st.gen.ensure_depth(step + 4)
		for wait in 600:
			if st.live.has(step):
				break
			await get_tree().physics_frame
		var at := (st.gen.placed[step] as ChunkGenerator.Placed).entry_world(0)
		player.velocity = Vector3.ZERO
		player.global_position = (at.pos as Vector3) - st.offset + Vector3(0, 0.15, 0)
		player.reset_physics_interpolation()
		for i in 12:
			await get_tree().physics_frame
	enc.enabled = true
	for i in 60 * 5:                # the next hall gets its people, as it would while he comes nearer
		await get_tree().physics_frame

func _play(first: int, count: int) -> void:
	var tick := 0
	var stay := 0.0
	var total := 0.0
	var idx := -1
	var here := 0
	var since := 0.0
	var body := player.health.damageable
	body.damaged.connect(func(amount: float, info: Dictionary) -> void:
		var h := _hall(enc.hall_index())
		h.dmg += amount
		if info.get("source", "") != "enemy":
			h.other += amount
		if body.health <= 0.0:            # he would be dead: counted, and on with full health
			deaths.append(enc.hall_index())
			body.health = body.max_health)
	var began := Time.get_ticks_msec()
	while total < 75.0 * count and Time.get_ticks_msec() - began < 200000:
		await get_tree().physics_frame
		tick += 1
		var dt := get_physics_process_delta_time()
		total += dt
		var hall := enc.hall_index()
		if hall >= first + count:
			break
		if hall != here:
			here = hall
			since = 0.0
		since += dt
		if since > 90.0:               # the bot hangs, that is not the subject here
			print("PAI STUCK hall %d %s at %s" % [hall, (_route().placed[st.cur] as ChunkGenerator.Placed).def.id, (st.live[st.cur] as Node3D).to_local(player.global_position)])
			break
		if st.cur != idx:
			idx = st.cur
			stay = 0.0
		stay += dt
		_guide(stay)
		if tick % STEP == 0:
			_sample(hall, dt * STEP)

## clear and watch decide here where he stays.
func _guide(stay: float) -> void:
	var link: bool = _route().info[st.cur].link and not (args.has("bridge") and enc.armed.has(st.cur) and int(enc.armed[st.cur].want) > 0) or st.cur == 0
	if args.get("style", "") == "clear":
		var foes := 0
		for e in get_tree().get_nodes_in_group(&"enemy"):
			if e is Rifleman and not e.is_dead() and e.brain.aware and e.global_position.distance_to(player.global_position) < 45.0:
				foes += 1
		bot.hold = foes > 0 and stay < 40.0 and stay > 0.7
	elif args.get("style", "") == "watch":
		var door: Vector3 = (st.gen.placed[st.cur] as ChunkGenerator.Placed).entry_world(0).pos - st.offset if st.cur > 0 else Vector3.ZERO
		var inside := player.global_position.distance_to(door)
		bot.style = "watch" if not link and stay < 20.0 and inside > 7.0 else "blind"

func _hall(h: int) -> Dictionary:
	if not halls.has(h):
		halls[h] = {"t": 0.0, "n": 0, "alive": 0, "awake": 0, "sees": 0, "fire": 0, "behind": 0, "m_alive": 0, "m_awake": 0, "m_sees": 0, "m_fire": 0, "m_behind": 0, "dmg": 0.0, "other": 0.0, "room": String((_route().placed[st.cur] as ChunkGenerator.Placed).def.id)}
	return halls[h]

func _piece_of(e: Node) -> int:
	for i: int in st.live:
		if (st.live[i] as Node).is_ancestor_of(e):
			return i
	return NONE

func _man(e: Rifleman) -> Dictionary:
	var id := e.get_instance_id()
	if not men.has(id):
		var at := _piece_of(e)
		men[id] = {"kind": String(e.variant), "hall": _route().hall_of(at) if at >= 0 else 0, "room": String((_route().placed[at] as ChunkGenerator.Placed).def.id) if at >= 0 else "?",
			"hunter": e.has_meta(&"hunter"), "life": 0.0, "awake": 0.0, "host": 0.0, "sees": 0.0, "cover": 0.0, "hide": 0.0, "stun": 0.0, "down": 0.0, "stuck": 0.0, "away": 0.0, "idle": 0.0, "fire": 0.0,
			"seen": -1.0, "shot": -1.0, "still": 0.0, "pos": e.global_position, "shots": 0}
	return men[id]

func _sample(hall: int, dt: float) -> void:
	var h := _hall(hall)
	var now := {"alive": 0, "awake": 0, "sees": 0, "fire": 0, "behind": 0}
	var chest := player.global_position + Vector3.UP
	for n in get_tree().get_nodes_in_group(&"enemy"):
		var e := n as Rifleman
		if e == null or e.is_dead():
			continue
		var m := _man(e)
		now.alive += 1
		m.life += dt
		var moved: float = e.global_position.distance_to(m.pos)
		m.pos = e.global_position
		var at := _piece_of(e)
		var state: int = e.brain.state
		if state == EnemyBrain.State.IDLE and e.mode == Rifleman.Mode.ALIVE:
			continue
		now.awake += 1
		m.awake += dt
		if at >= 0 and at < st.cur and _route().hall_of(at) < hall:
			now.behind += 1
		var firing: bool = e._burst_left > 0 or e._tele_t > 0.0 or e._melee_t > 0.0
		now.fire += int(firing)
		m.fire += dt if firing else 0.0
		if e.mode != Rifleman.Mode.ALIVE:
			m.down += dt
			m.still = 0.0
			continue
		if not e.brain.is_hostile():
			continue
		m.host += dt
		var clear := e.los(e.eye(), chest)
		now.sees += int(e.sees_player)
		m.sees += dt if e.sees_player else 0.0
		if clear and m.seen < 0.0 and e.global_position.distance_to(player.global_position) < e.config.sight_range:
			m.seen = m.life
		if e._shot_t < 0.2 and m.shot < 0.0 and m.seen >= 0.0:
			m.shot = m.life - m.seen
		m.cover += dt if state == EnemyBrain.State.COVER else 0.0
		m.hide += dt if e.in_cover() else 0.0
		m.stun += dt if e._stun > 0.0 else 0.0
		m.stuck += dt if e._hv.length() > 0.8 and moved < e._hv.length() * dt * 0.25 else 0.0
		var to := (player.global_position - e.global_position).slide(Vector3.UP)
		m.away += dt if clear and to.length() > 1.0 and rad_to_deg((-e.global_basis.z).slide(Vector3.UP).angle_to(to)) > 75.0 else 0.0
		# Has him in view for more than a second and a half, neither walks, shoots nor hides.
		m.still = m.still + dt if clear and moved < 0.03 and not firing and not e.in_cover() else 0.0
		m.idle += dt if m.still > 1.5 else 0.0
	h.t += dt
	h.n += 1
	for k: String in now:
		h[k] += now[k]
		h["m_" + k] = maxi(h["m_" + k], now[k])

func _report() -> void:
	var tag := "%s seed %s" % [args.get("style", "sprint"), args.get("seed", "11")]
	var keys := halls.keys()
	keys.sort()
	for k: int in keys:
		var h: Dictionary = halls[k]
		var n := maxf(h.n, 1.0)
		print("PAI HALL %s hall %d %s t %.1f | mean alive %.1f awake %.1f sees %.1f fire %.2f behind %.1f | most %d %d %d %d %d | dmg %.0f (other %.0f) deaths %d" % [tag, k, h.room, h.t, h.alive / n, h.awake / n, h.sees / n, h.fire / n,
			h.behind / n, h.m_alive, h.m_awake, h.m_sees, h.m_fire, h.m_behind, h.dmg, h.other, deaths.count(k)])
	var rows := men.values().filter(func(m: Dictionary) -> bool: return not m.hunter)
	print("PAI MEN ", tag, " ", JSON.stringify(rows))
	var r := bot.report()
	print("PAI RUN %s halls %d deaths %s kills %d shots %d stuck %.2f hunters %s" % [tag, keys.size(), deaths, r.kills, r.shots, r.stuck_fraction, enc.hunter_log.size()])

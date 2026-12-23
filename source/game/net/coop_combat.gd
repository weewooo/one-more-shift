extends Node
## Kick, hook, magnet and hazards in the two-player modes. One node per match, child of the mode.
## Host: runs the solo Kick and Lash of both players against its bodies (GuardTarget), decides launches, slow motion and
## hazard kills, and tells the guest. Guest: runs the same Kick and Lash of its own player against puppets, so its rope and
## boot answer at once, then shows what the host decided.
##   Msg.COMBAT (reliable): SETUP rules and hazards of the room, TRAP hazard state, HURT hit or kill, ACT who did what,
##                          ROPE hook line of a player on or off, RIP part torn off
##   Msg.BODIES (unreliable, 60 Hz while something flies): position, turn, own clock and mode of each moving body
## A mode offers: net, mine, players, hp, enemies, posts, _guards, combat_live(), combat_hurt(), combat_player_hurt().

const Target := preload("res://game/net/guard_target.gd")
const Traps := preload("res://game/net/coop_traps.gd")
const CFG := preload("res://game/data/net/coop_combat.tres")
const RULES := {"arena": preload("res://game/data/net/rules_arena.tres")}
const DEFAULT_RULES := preload("res://game/data/net/rules_coop.tres")
enum Sub { SETUP = 1, TRAP, HURT, ACT, ROPE, RIP }
enum Act { KICK_SWING, KICK, SLIDE_KICK, PULL, SLING, OTHER }
const NOBODY := 255
const IRON := 1000000.0           ## health of the hidden solo Damageable of a player: hits are read, never lethal
const SETTLE := 4                 ## host ticks until the new room answers physics queries

var game: Node
var net: Node
var mine := 0
var targets: Array[Target] = []
var traps: Array[TrapHazard] = []
var parts := {}                   ## id -> RipPart (register_part)
var rules: CombatRules
var acting := 0                   ## player slot whose command is simulated right now
var stats := {"hurt": [], "acts": [], "ropes": 0, "traps": 0, "bodies": 0, "min_clock": [1.0, 1.0, 1.0, 1.0], "far": [0.0, 0.0, 0.0, 0.0],
	"guess": 0, "rips": 0, "hazard_kills": 0, "player_hurt": 0}
var _wired := {}                  ## player -> true
var _pulls := {}                  ## guest: tick -> did the hook take a body (replays repeat the answer)
var _ropes := [[], []]            ## last known target ids per player
var _beams := {}                  ## guest: "actor/id" -> LashBeam of the partner
var _eye: Camera3D
var _trap_actor := {}
var _place_at := -1
var _route := {}
var _room: Node3D
var _stage := 0
var _stream: Array[InterpBuffer] = []
var _turns := {}
var _sent_moving := {}
var _confirmed := {}
var _iron_was := {}

# --- set up ---------------------------------------------------------------------------------------

func setup(owner_game: Node) -> void:
	game = owner_game
	net = game.net
	mine = game.mine
	name = "CoopCombat"
	acting = mine
	for j in game.posts.size():
		var t := Target.new()
		t.index = j
		t.puppet = mine != 0
		t.cfg = CFG
		t.fights = _live
		t.acting = func() -> int: return acting
		t.name = "GuardTarget%d" % j
		add_child(t)
		targets.append(t)
		_stream.append(InterpBuffer.new())
		if mine == 0:
			t.launched.connect(_on_launched.bind(j))
			t.hurt.connect(_on_hurt.bind(j))
			t.stood_up.connect(func() -> void: game.combat_recovered(j, t._feet))
	for t in targets:
		t.others = targets
	use_rules(rules_for(String(net.session.world_key)))
	for i in 2:
		_wire(i)

static func rules_for(mode: String) -> CombatRules:
	return RULES.get(mode, DEFAULT_RULES)

func use_rules(value: CombatRules) -> void:
	rules = value
	CombatRules.use(self, rules)

## Every exported number of a rule set. The host sends its own copy, so both sides fight with the same limits even if a
## mode changes them at run time.
static func pack_rules(value: CombatRules) -> PackedByteArray:
	var d := {}
	for p in value.get_property_list():
		if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and p["usage"] & PROPERTY_USAGE_STORAGE:
			d[p["name"]] = value.get(p["name"])
	return JSON.stringify(d).to_utf8_buffer()

static func unpack_rules(data: PackedByteArray) -> CombatRules:
	var parsed: Variant = JSON.parse_string(data.get_string_from_utf8())
	if not parsed is Dictionary:
		return null
	var out := CombatRules.new()
	for key: Variant in parsed:
		var now: Variant = out.get(str(key))
		var v: Variant = parsed[key]
		if now is bool and v is bool:
			out.set(str(key), v)
		elif (now is float or now is int) and (v is float or v is int) and is_finite(float(v)):
			out.set(str(key), int(v) if now is int else float(v))
	return out

func _wire(i: int) -> void:
	var p: Node = game.players[i]
	if not is_instance_valid(p) or _wired.has(p):
		return
	_wired[p] = true
	p.grapple.pull_target = _pull.bind(i)
	if mine == 0 and i == 1:
		p.kick.past_view = _look_back
		p.lash.past_view = _look_back
		p.command_simulated.connect(_step_partner)
		p.lash.process_mode = Node.PROCESS_MODE_INHERIT   # its rope has to be drawn here, the steps come from the commands
		p.lash.set_physics_process(false)
	if mine == 0:
		p.kick.kicked.connect(func(_hit: Array) -> void: _act(Act.KICK_SWING, NOBODY, i))
	var body: Damageable = p.health.damageable
	_iron_was[body] = [body.max_health, body.health]
	body.max_health = IRON
	body.health = IRON
	body.damaged.connect(_on_player_damaged.bind(i, body))

func _exit_tree() -> void:
	for body: Variant in _iron_was:
		if is_instance_valid(body):
			body.max_health = _iron_was[body][0]
			body.health = _iron_was[body][1]
	for p: Variant in _wired:
		if is_instance_valid(p) and p.is_inside_tree():
			p.lash.interrupt()
			p.kick.interrupt()

func _live() -> bool:
	return game.combat_live()

func can_act(i: int) -> bool:
	return game.combat_live() and game.hp[i] > 0

## New room or new wave. `route` as built by CoopRoute, {} for the practice hall.
func stage(room: Node3D, route: Dictionary, number: int) -> void:
	_room = room
	_route = route
	_stage = number
	for t in targets:
		var j := t.index
		t.reset(game.posts[j], game.enemies[j], maxi(1, game.enemies[j]))
		_stream[j].clear()
	_turns.clear()
	_confirmed.clear()
	_trap_actor.clear()
	_pulls.clear()
	for key: String in _beams:
		if is_instance_valid(_beams[key]):
			_beams[key].queue_free()
	_beams.clear()
	_ropes = [[], []]
	traps.clear()             # they lived in the old room
	if mine == 0:
		_place_at = net.tick + SETTLE

func _physics_process(_dt: float) -> void:
	if game == null or not is_instance_valid(game.players[mine]):
		return
	var local: Node = game.players[mine]
	for n: Node in [local.kick, local.lash]:
		var want := Node.PROCESS_MODE_INHERIT if can_act(mine) else Node.PROCESS_MODE_DISABLED
		if n.process_mode != want:
			n.process_mode = want
			if want == Node.PROCESS_MODE_DISABLED:
				n.interrupt()
	if mine == 0:
		_host_tick()
	else:
		_guest_tick()

# --- players --------------------------------------------------------------------------------------

## Grapple asks first whether the hook takes a body. A replayed command must get the answer of its first run.
func _pull(i: int) -> bool:
	var p: Node = game.players[i]
	if mine == 1:
		if p.locomotion.muted:
			return _pulls.get(p.tick, false)
		var took: bool = can_act(1) and p.lash.try_pull()
		_pulls[p.tick] = took
		if took:
			stats["guess"] += 1
		for old: int in _pulls.keys():
			if old < p.tick - 400:
				_pulls.erase(old)
		return took
	if not can_act(i):
		return false
	acting = i
	var done: bool = p.lash.try_pull()
	acting = 0
	return done

## The partner's boot and hook run once per command, never on the host's own clock.
func _step_partner(_p: Node, _cmd: InputCmd) -> void:
	var p: Node = game.players[1]
	if not can_act(1):
		if p.kick.has_meta(&"net_ran"):
			p.kick.interrupt()
			p.lash.interrupt()
			p.kick.remove_meta(&"net_ran")
		return
	p.kick.set_meta(&"net_ran", true)
	acting = 1
	p.kick._physics_process(1.0 / Wire.TICK_RATE)
	p.lash._physics_process(1.0 / Wire.TICK_RATE)
	acting = 0

## The guest aimed at where it saw the bodies, a moment ago.
func _look_back(on: bool) -> void:
	Target.rewind = game._rewind_ticks(net.INTERP_DELAY, net.clock.rtt) if on else 0

func _on_player_damaged(amount: float, info: Dictionary, i: int, body: Damageable) -> void:
	body.health = IRON
	body.alive = true
	if mine != 0 or not can_act(i) or amount <= 0.0:
		return
	stats["player_hurt"] += 1
	_send_hurt(NOBODY, i, info, false)
	game.combat_player_hurt(i, roundi(amount))

# --- host -----------------------------------------------------------------------------------------

func _host_tick() -> void:
	if _place_at >= 0 and net.tick >= _place_at:
		_place_at = -1
		if is_instance_valid(_room):
			place_traps(Traps.layout(_room, _route, game.posts, hash([net.session.seed, _stage]), CFG))
	for j in targets.size():
		var t := targets[j]
		if t.damageable.alive and int(ceilf(t.damageable.health)) != game.enemies[j]:
			t.set_health(game.enemies[j])
		if t.is_moving():
			if t.damageable.alive:
				game.posts[j] = t.feet()
			stats["min_clock"][j] = minf(stats["min_clock"][j], t.local_time.scale)
			stats["far"][j] = maxf(stats["far"][j], t.feet().distance_to(t.global_position))
		elif t.mode == Target.Mode.STAND:
			t.velocity = (game.posts[j] - t.global_position) * Wire.TICK_RATE
			t.place(game.posts[j])
	for i in 2:
		_watch_rope(i)
	if net.tick % CFG.stream_every == 0:
		_send_bodies()

## Replaces the hazards of the running room on both sides. Also the way for a mode to bring its own.
func place_traps(list: Array) -> void:
	_build(list)
	_send_setup()

func _build(list: Array) -> void:
	for trap: Variant in traps:
		if is_instance_valid(trap):
			trap.queue_free()
	traps.clear()
	for item: Dictionary in list:
		var trap := Traps.create(_room, item)
		if trap == null:
			continue
		var index := traps.size()
		traps.append(trap)
		if mine == 0:
			trap.phase_changed.connect(_on_trap_phase.bind(index))
			trap.hazard_kill.connect(func(target: Node, _info: Dictionary) -> void:
				if target is Target:
					_trap_actor[index] = target.actor)
	stats["traps"] = traps.size()

func _send_setup() -> void:
	var w := Wire.Writer.new().u8(Sub.SETUP).u32(_stage).blob(pack_rules(rules)).u8(traps.size())
	for trap in traps:
		w.u8(TrapHazard.KINDS.find(StringName(trap.get_meta(&"net_kind")))).vec3(trap.position).f32(trap.rotation.y)
	_send(w)

func _on_trap_phase(_phase: int, index: int) -> void:
	if _phase != TrapHazard.Phase.COOLDOWN and _phase != TrapHazard.Phase.READY and not _trap_actor.has(index):
		_trap_actor[index] = acting
	elif _phase == TrapHazard.Phase.READY:
		_trap_actor.erase(index)
	_send_trap.call_deferred(index)   # after the subclass has set its own values

func _send_trap(index: int) -> void:
	if index >= traps.size() or not is_instance_valid(traps[index]):
		return
	var state := traps[index].sync_state()
	var w := Wire.Writer.new().u8(Sub.TRAP).u8(index).u8(state.size())
	for v in state:
		w.f32(v)
	_send(w)

func _on_launched(source: String, j: int) -> void:
	var what: int = {"kick": Act.KICK, "slide_kick": Act.SLIDE_KICK, "lash": Act.PULL, "sling": Act.SLING}.get(source, Act.OTHER)
	if what == Act.OTHER:
		return
	var t := targets[j]
	if what in [Act.KICK, Act.SLIDE_KICK] and t.actor == 1:
		# The boot of the partner has no CombatPunch on this machine.
		var c := t.tuning
		Launch.hit_stop(t, c.kick_hit_stop, c.hit_stop_scale)
	_act(what, j, t.actor)

func _act(what: int, j: int, i: int) -> void:
	_send(Wire.Writer.new().u8(Sub.ACT).u8(what).u8(i).u8(j))
	_show_act(what, i, j)

## A guard lost health to a boot, a wall, a hazard or a blast. Weapons go through the mode itself.
func _on_hurt(info: Dictionary, lethal: bool, j: int) -> void:
	var t := targets[j]
	var i := int(info.get("net_actor", 0))
	var trap := _trap_of(info)
	if trap >= 0 and Engine.get_physics_frames() - t._touched_at > CFG.credit_time * Engine.physics_ticks_per_second:
		i = _trap_actor.get(trap, i)   # caught by a hazard somebody set off
	if lethal and str(info.get("source", "")) == "hazard":
		stats["hazard_kills"] += 1
		if i != 0:
			Launch.hit_stop.call_deferred(t, t.tuning.hazard_hit_stop, t.tuning.hit_stop_scale)
	if lethal:
		t.mode = Target.Mode.DEAD
		t.age = 0.0
		_fall_over.call_deferred(t, (info.get("dir", Vector3.ZERO) as Vector3) * CFG.gun_shove)
	_send_hurt(j, i, info, lethal)
	_confirmed[j] = true
	game.combat_hurt(j, i, maxi(0, ceili(t.damageable.health)))

## Killed on his feet. A boot or a blast may have launched him in the same tick, then nothing is left to do.
func _fall_over(t: Target, vel: Vector3) -> void:
	if is_instance_valid(t) and t.mode == Target.Mode.DEAD and not t.is_launched():
		t.drop(vel)

func _trap_of(info: Dictionary) -> int:
	var id := int(info.get("hazard_id", 0))
	for k in traps.size():
		if is_instance_valid(traps[k]) and traps[k].get_instance_id() == id:
			return k
	return -1

func _send_hurt(j: int, i: int, info: Dictionary, lethal: bool) -> void:
	var trap := _trap_of(info)
	var tags := PackedStringArray()
	for tag in info.get("tags", []):
		tags.append(str(tag))
	var point: Vector3 = info.get("point", Vector3.ZERO)
	var w := Wire.Writer.new().u8(Sub.HURT).u8(j).u8(i).u8(int(lethal)).u8(trap + 1)
	w.text(str(info.get("source", "")), 24).text(str(info.get("environment", "")), 24).vec3(point).vec3(info.get("dir", Vector3.ZERO))
	_send(w.text(",".join(tags), 250))
	_note(j, i, str(info.get("source", "")), str(info.get("environment", "")), lethal)

func _note(j: int, i: int, source: String, environment: String, lethal: bool) -> void:
	if stats["hurt"].size() < 200:
		stats["hurt"].append("%d/%d/%s/%s/%d" % [j, i, source, environment, int(lethal)])

## A round of the weapon stopped at the world: hazards can be set off by it.
func shot(i: int, wall: Dictionary, dir: Vector3, damage: float) -> void:
	var n := wall.get("collider") as Node
	for step in 2:
		if n == null or n.has_method("apply_hit"):
			break
		n = n.get_parent()
	if n == null or not n.has_method("apply_hit") or n is Target:
		return
	acting = i
	n.call("apply_hit", damage, {"source": "shot", "player_shot": true, "point": wall["position"], "normal": wall["normal"], "dir": dir, "tags": [], "net_actor": i})
	acting = 0

## Killed by a weapon: he falls over in the direction of the shot, or keeps flying.
func shot_down(j: int, i: int, dir: Vector3) -> void:
	var t := targets[j]
	t.set_health(0)
	t.actor = i
	acting = i
	if not t.is_launched():
		t.drop(dir * CFG.gun_shove + Vector3.UP * 0.6)
	acting = 0

func _watch_rope(i: int) -> void:
	var p: Node = game.players[i]
	if not is_instance_valid(p):
		return
	var now: Array = []
	for e: Dictionary in p.lash.active:
		var t := e["target"] as Target
		if t != null and is_instance_valid(e["beam"]):
			now.append(t.index)
	for j: int in now:
		if j not in _ropes[i]:
			_send(Wire.Writer.new().u8(Sub.ROPE).u8(i).u8(j).u8(1))
			stats["ropes"] += 1
	for j: int in _ropes[i]:
		if j not in now:
			_send(Wire.Writer.new().u8(Sub.ROPE).u8(i).u8(j).u8(0))
	_ropes[i] = now

func _send_bodies() -> void:
	var list: Array[Target] = []
	for t in targets:
		# One more packet after the end, so the guest hears about it at once.
		if t.is_moving() or _sent_moving.get(t.index, false):
			list.append(t)
	if list.is_empty():
		return
	var w := Wire.Writer.new().u8(Wire.Msg.BODIES).u32(net.tick).u8(list.size())
	for t in list:
		var at := t.flight.global_position
		var q := t.flight.global_basis.get_rotation_quaternion()
		w.u8(t.index).u8(t.mode).u8(roundi(clampf(t.local_time.scale, 0.0, 1.0) * 255.0))
		w.i16(roundi(at.x * 100.0)).i16(roundi(at.y * 100.0)).i16(roundi(at.z * 100.0))
		w.i16(roundi(q.x * 32767.0)).i16(roundi(q.y * 32767.0)).i16(roundi(q.z * 32767.0)).i16(roundi(q.w * 32767.0))
		_sent_moving[t.index] = t.is_moving()
	net.send_combat(w.data(), false)
	stats["bodies"] += 1

func _send(w: Wire.Writer) -> void:
	if mine == 0:
		net.send_combat(Wire.Writer.new().u8(Wire.Msg.COMBAT).bytes(w.data()).data(), true)

## A part that the hook can tear off (shield). Both sides register it under the same id.
func register_part(id: int, part: RipPart) -> void:
	parts[id] = part
	if mine == 0:
		part.ripped.connect(func(_part: RipPart, info: Dictionary) -> void:
			stats["rips"] += 1
			_send(Wire.Writer.new().u8(Sub.RIP).u8(id).f32(info.get("time", 0.0)).vec3(info.get("velocity", Vector3.ZERO)) \
				.vec3(info.get("point", Vector3.ZERO)).vec3(info.get("dir", Vector3.ZERO))))
	else:
		part.locked = true        # only the host tears it off

# --- guest ----------------------------------------------------------------------------------------

func receive(type: int, data: PackedByteArray) -> void:
	if mine != 1:
		return
	var r := Wire.Reader.new(data)
	r.u8()
	if type == Wire.Msg.BODIES:
		_read_bodies(r)
		return
	match r.u8():
		Sub.SETUP: _read_setup(r)
		Sub.TRAP:
			var index := r.u8()
			var state := PackedFloat32Array()
			for _i in r.u8():
				state.append(r.f32())
			if not r.bad and index < traps.size() and is_instance_valid(traps[index]):
				traps[index].apply_sync(state)
		Sub.HURT: _read_hurt(r)
		Sub.ACT:
			var what := r.u8()
			var i := r.u8()
			var j := r.u8()
			if not r.bad and i < 2 and (j < targets.size() or j == NOBODY):
				_show_act(what, i, j)
		Sub.ROPE:
			var i := r.u8()
			var j := r.u8()
			var on := r.u8() == 1
			if not r.bad and i < 2 and j < targets.size():
				if on:
					stats["ropes"] += 1
				if i != mine:
					_partner_rope(i, j, on)
		Sub.RIP:
			var part: Variant = parts.get(r.u8())
			var info := {"source": "lash", "time": r.f32(), "velocity": r.vec3(), "point": r.vec3(), "dir": r.vec3(), "tags": ["lash"]}
			if not r.bad and is_instance_valid(part) and not part.gone:
				part.rip(info)
				stats["rips"] += 1

func _read_setup(r: Wire.Reader) -> void:
	var number := r.u32()
	var limits := unpack_rules(r.blob())
	var list: Array = []
	for _i in r.u8():
		list.append({"kind": r.u8(), "pos": r.vec3(), "yaw": r.f32()})
	if r.bad or number != _stage or limits == null or list.size() > 16:
		return
	use_rules(limits)
	_build(list.map(func(d: Dictionary) -> Dictionary:
		d["kind"] = TrapHazard.KINDS[mini(d["kind"], TrapHazard.KINDS.size() - 1)]
		return d))

func _read_bodies(r: Wire.Reader) -> void:
	var stamp := r.u32() / float(Wire.TICK_RATE)
	for _i in r.u8():
		var j := r.u8()
		var mode := r.u8()
		var clock := r.u8() / 255.0
		var at := Vector3(r.i16(), r.i16(), r.i16()) / 100.0
		var q := Quaternion(r.i16(), r.i16(), r.i16(), r.i16())
		if r.bad or j >= targets.size() or q.length_squared() < 1.0:
			return
		q = q.normalized()
		stats["min_clock"][j] = minf(stats["min_clock"][j], clock)
		_stream[j].push(stamp, {"pos": at, "vel": Vector3.ZERO, "yaw": 0.0, "pitch": 0.0, "turn": q, "clock": clock, "mode": mode})
	stats["bodies"] += 1

func _guest_tick() -> void:
	var now: float = net.clock.render_time(Time.get_ticks_usec() / 1000000.0, net.INTERP_DELAY)
	for j in targets.size():
		var t := targets[j]
		var alive: bool = game.enemies[j] > 0
		if t.damageable.alive != alive or t.damageable.health != game.enemies[j]:
			t.set_health(game.enemies[j])
			if alive and t.mode == Target.Mode.DEAD:
				t.mode = Target.Mode.STAND
		var s := _stream[j].sample(now)
		var fresh := not s.is_empty() and float(s["extrapolated"]) < 0.25 and int(s["mode"]) != Target.Mode.STAND
		if fresh and int(s["mode"]) == Target.Mode.DEAD and alive:
			fresh = false        # a corpse of the last wave
		t.flight.linear_velocity = Vector3.ZERO   # predicted pulls must not push the puppet
		if fresh:
			# Position is blended by the buffer, the turn toward the newer sample is close enough at 60 Hz.
			t.flight.global_transform = Transform3D(Basis(s["turn"] as Quaternion), s["pos"])
			t.seen_clock = s["clock"]
			t.seen_launched = int(s["mode"]) != Target.Mode.RISE
			stats["far"][j] = maxf(stats["far"][j], t.feet().distance_to(t.global_position))
			_turns[j] = int(s["mode"])
		else:
			if _turns.has(j):
				_turns.erase(j)
				t.local_time.clear_all()
				t.local_time.scale = 1.0
			t.seen_launched = false
			t.seen_clock = 1.0
			var at: Vector3 = game._guards[j].global_position
			t.global_position = at
			t.flight.global_transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * Target.HALF)
			t.velocity = game._guards[j].velocity

func _read_hurt(r: Wire.Reader) -> void:
	var j := r.u8()
	var i := r.u8()
	var lethal := r.u8() == 1
	var trap := r.u8() - 1
	var source := r.text()
	var environment := r.text()
	var info := {"source": source, "point": r.vec3(), "dir": r.vec3()}
	info["tags"] = Array(r.text().split(",", false))
	if r.bad or i > 1 or (j != NOBODY and j >= targets.size()):
		return
	_note(j, i, source, environment, lethal)
	if j == NOBODY:
		stats["player_hurt"] += 1
		return
	if not environment.is_empty():
		info["environment"] = environment
	info["lethal"] = lethal
	info["net_actor"] = i
	if trap >= 0 and trap < traps.size() and is_instance_valid(traps[trap]):
		info["hazard_id"] = traps[trap].get_instance_id()
	_confirmed[j] = true
	var events := get_node_or_null("/root/Events")
	if events == null:
		return
	# Same events as on the host: blood, sparks, kill mark and the hazard's own reaction follow from them.
	events.hit.emit(targets[j], info)
	if lethal:
		if source == "hazard":
			stats["hazard_kills"] += 1
		targets[j].set_health(0)
		events.killed.emit(targets[j], info)

# --- both sides: what it looks like ---------------------------------------------------------------

## True once per combat hit: the mode then leaves blood to the event path above.
func take_confirmed(j: int) -> bool:
	return _confirmed.erase(j)

func flying(j: int) -> bool:
	if j < 0 or j >= targets.size():
		return false
	return targets[j].is_moving() if mine == 0 else _turns.has(j)

## Where the drawn body stands and how fast its clock runs. Called each frame by the mode.
func pose(j: int, body: Node3D) -> void:
	var t := targets[j]
	var at := t.flight.get_global_transform_interpolated() if mine == 0 else t.flight.global_transform
	body.global_transform = at.translated_local(Vector3.DOWN * Target.HALF)
	body.tumble = t.mode != Target.Mode.RISE if mine == 0 else int(_turns.get(j, 0)) != Target.Mode.RISE
	body.clock = t.local_time.scale if mine == 0 else t.seen_clock

func _show_act(what: int, i: int, j: int) -> void:
	if stats["acts"].size() < 200 and what != Act.KICK_SWING:
		stats["acts"].append("%d/%d/%d" % [what, i, j])
	if i == mine:
		return                    # shown by the player's own prediction
	var at: Node3D = targets[j] if j != NOBODY else _partner()
	if not is_instance_valid(at):
		return
	var p := targets[j].flight.global_position if j != NOBODY else at.global_position + Vector3.UP
	match what:
		Act.KICK_SWING: Sfx.play_at(at, p, &"kick_whoosh", &"jump", 0.1, -4.0)
		Act.KICK, Act.SLIDE_KICK:
			Sfx.play_at(at, p, &"kick_impact", &"hit_body", 0.06, 2.0)
			HazardKit.fx(get_tree(), "landing", p + Vector3.DOWN * Target.HALF, Vector3.UP, 1.1)
		Act.PULL: Sfx.play_at(at, p, &"lash_yank", &"grapple_fire", 0.05, -2.0)
		Act.SLING: Sfx.play_at(at, p, &"sling_whip", &"lash_yank", 0.05, 0.0)

func _partner() -> Node3D:
	for slot: NetSlot in net.slots.values():
		if not slot.is_local:
			return slot.player if mine == 0 else slot.remote
	return null

func _partner_rope(i: int, j: int, on: bool) -> void:
	var key := "%d/%d" % [i, j]
	var old: Variant = _beams.get(key)
	if is_instance_valid(old):
		old.finish()
	_beams.erase(key)
	var partner := _partner()
	if not on or not is_instance_valid(partner):
		return
	if not is_instance_valid(_eye):
		_eye = Camera3D.new()     # never current: the rope only needs a hand position
		_eye.position.y = 1.5
		partner.add_child(_eye)
	var beam := LashBeam.new()
	beam.camera = _eye
	beam.target = targets[j]
	add_child(beam)
	_beams[key] = beam

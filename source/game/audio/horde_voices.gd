class_name HordeVoices
extends Node
## What the dead say, and when. Runs on every PC for itself and only watches the zombies that stand here, so in co-op both players hear
## the same one: voice, pitch and the moments of the idle calls come from its seed and the shared clock, everything else from what it does.
## - wind-up: always, it is the warning. Everything else keeps quiet for a moment.
## - notice, death, bite, answer to a hit: at most `LIMIT` voices at once.
## - idle: a call every 5 to 9 s per zombie, of the whole crowd at most one every `IDLE_GAP` s.
## - whoever comes from behind or the side unheard growls once he is close.
## - a swipe that misses by a hand's breadth tears the air beside the player.
## - the far crowd: a loop whose level follows the round. It swells before a round and is cut off by the last kill.
## The files and levels are in sfx.gd, the signals of the round (stings) too.

const NEXT_GAP := 0.45              ## s: whoever draws back this soon after another one warns quieter, so that the first blow stays clear
const NEXT_DB := -11.0
const AFTER_SHOT := 0.1             ## s: the answer to a bullet comes behind its bang, which would swallow it
const LIMIT := 4                    ## voices at once, wind-ups not counted
const ROOM := 0.5                   ## how far a leading warning presses the own shots, room tone and music down (AudioMix.duck, 1 = explosion)
const IDLE_LIMIT := 2
const IDLE_GAP := 2.2
const IDLE_REACH := 32.0            ## m, beyond this the far crowd stands for them
const NOTICE_GAP := 0.9
const HIT_GAP := 0.5
const HIT_GAP_EACH := 0.9
const DEATH_GAP := 0.25
const BITE_GAP := 0.3               ## surrounded, eleven bites came in three seconds
const BEHIND := 10.0                ## m
const BEHIND_GAP := 2.4
const TURNS := 4                    ## ticks between two looks at the same zombie, only the claw is watched in every tick
const HUSH := 0.45                  ## s after a wind-up without new idle calls, barks and grunts ...
const HUSH_DB := -10.0              ## ... and with those that sound already pushed down
const MISS_ROOM := 0.6              ## m beyond the reach of the claw
const MISS_GAP := 4.0
const SWELL := 3.0                  ## s before the round
const FAR_ROUND := 0.4              ## dB more per round, up to round 10

## One zombie as this PC hears it.
class Dead extends RefCounted:
	var e: Rifleman
	var seed_ := 0
	var body := &"normal"
	var period := 7.0
	var slot := -1                  ## number of the last idle call
	var seen := false
	var windup := 0.0
	var spoke := -100.0
	var hit := -100.0

var most := 0                       ## most voices at once (tests)
var said := {}                      ## kind -> how often (tests)
var journal: Array = []             ## tests: [kind, zombie, shared time, number in the net, body, pitch], only with keep_journal
var keep_journal := false
var now := 0.0
var _dead := {}                     ## instance id -> Dead
var _voices: Array[AudioStreamPlayer3D] = []
var _of: Array = []                 ## the zombie of each voice or null
var _kinds: Array[StringName] = []
var _loud := PackedFloat32Array()   ## own level of each voice
var _last := {}                     ## kind -> time
var _strikes: Array[Dictionary] = []
var _later: Array[Dictionary] = []  ## answers that wait for the end of the bang
var _scan := 0.0
var _turn := 0
var _far: AudioStreamPlayer
var _far_gain := 0.0
var _game: Node
var _phase := -1
var _power := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS       # the end of a run is heard under the summary
	for i in LIMIT + 1:                           # one more for a bite
		var p := AudioStreamPlayer3D.new()
		p.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(p)
		_voices.append(p)
		_of.append(null)
		_kinds.append(&"")
		_loud.append(0.0)
	_far = AudioStreamPlayer.new()
	_far.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_far)
	var ev := get_node_or_null(^"/root/Events")
	if ev != null:
		ev.hit.connect(_on_hit)
		ev.killed.connect(_on_killed)

func active(kind := &"") -> int:
	var n := 0
	for i in _voices.size():
		n += int(_voices[i].playing and (kind == &"" or _kinds[i] == kind))
	return n

func _physics_process(dt: float) -> void:
	if Sfx.shutting_down:
		return
	_scan -= dt
	if _scan <= 0.0:
		_scan = 0.25
		_look_around()
	_follow_round(dt)
	if get_tree().paused:
		return
	now += dt
	if _dead.is_empty() and _strikes.is_empty() and _later.is_empty():
		return
	var ear := get_viewport().get_camera_3d()
	if ear == null:
		return
	_turn = (_turn + 1) % TURNS
	for i in _voices.size() if _turn % 2 == 0 else 0:              # a voice walks along with its owner, the mixer hears no more than this
		var p := _voices[i]
		if not p.playing:
			continue
		if _of[i] != null and is_instance_valid(_of[i]):
			p.global_position = (_of[i] as Rifleman).eye()
		var level := _loud[i] + (HUSH_DB if _since(&"windup") < HUSH else 0.0)
		p.volume_db = level
		p.max_db = minf(level, 0.0)      # close by the cap is what is heard
	var clock := _clock()
	for id: int in _dead:
		var d: Dead = _dead[id]
		if not is_instance_valid(d.e):
			continue
		var claw := d.windup > 0.0 or d.e._melee_t > 0.0
		var turn := posmod(d.seed_, TURNS) == _turn
		if (claw or turn) and d.e.is_inside_tree() and not d.e.is_dead():      # with a claw at rest there is nothing to time
			if claw:
				_watch_claw(d)
			if turn:
				_watch(d, ear, clock)
	_answer()
	_judge(dt)

func _clock() -> float:
	var net := get_node_or_null(^"/root/Net")
	if net == null or not net.active:
		return now
	return net.view_time() if NetShare.guest() else net.time()

func _look_around() -> void:
	for id: int in _dead.keys():
		if not is_instance_valid(_dead[id].e) or _dead[id].e.is_dead():
			_dead.erase(id)
	for n in get_tree().get_nodes_in_group(&"enemy"):
		var e := n as Rifleman
		if e == null or e.config == null or e.config.weapon != &"claws" or _dead.has(e.get_instance_id()) or e.is_dead():
			continue
		var d := Dead.new()
		d.e = e
		d.seed_ = e.equipment_seed if e.equipment_seed != -1 else e.get_instance_id()
		d.body = Sfx.zombie_body(e, e.config.role)
		d.period = 5.0 + 4.0 * _dice(d, 0)
		d.slot = _idle_slot(d, _clock())
		_dead[e.get_instance_id()] = d

## 0..1, the same on both PCs.
static func _dice(d: Dead, salt: int) -> float:
	return float(posmod(hash(d.seed_ * 31 + salt), 1009)) / 1009.0

static func _idle_slot(d: Dead, clock: float) -> int:
	var t := clock / d.period + _dice(d, 1)
	var k := floori(t)
	return k if t - k >= 0.4 * _dice(d, k + 2) else k - 1

# ---- one zombie -----------------------------------------------------------------------------------------------------

## The claw is timed to the tick.
func _watch_claw(d: Dead) -> void:
	var e := d.e
	var up := e.mode == Rifleman.Mode.ALIVE
	var was := d.windup
	d.windup = e._melee_t if up else 0.0
	if d.windup > 0.0 and (was <= 0.0 or d.windup > was + 0.25):
		var lead := _since(&"lead") >= NEXT_GAP
		if Sfx.creature_warning(e, e.eye(), e.config.role, true, null, 0.0 if lead else NEXT_DB):
			_count(&"windup", e)
			if lead:
				_last[&"lead"] = now
				var fx := get_node_or_null(^"/root/FxDirector")
				if fx != null and fx.get(&"mix") != null:
					fx.mix.duck(ROOM)
		_last[&"windup"] = now
		_mute(e)
	elif was > 0.0 and d.windup <= 0.0 and was < 0.12 and up and not e.react.staggered():
		_strike(e)

## Everything else he says. Nobody hears 30 ms, so each one has his turn in every fourth tick.
func _watch(d: Dead, ear: Camera3D, clock: float) -> void:
	var e := d.e
	var up := e.mode == Rifleman.Mode.ALIVE
	var slot := _idle_slot(d, clock)
	var call_due := slot != d.slot
	d.slot = slot
	if _since(&"windup") < HUSH or not up or e.is_entering_window():
		return
	var gap := e.global_position - ear.global_position
	var far := gap.length()
	if not d.seen:
		if e.sees_player and e.brain.is_hostile() and far < 30.0 and _since(&"notice") >= NOTICE_GAP:
			d.seen = _say(d, &"notice")
		if d.seen:
			return
	if far < BEHIND and now - d.spoke > 2.5 and _since(&"behind") >= BEHIND_GAP and -ear.global_basis.z.dot(gap / maxf(far, 0.01)) < 0.35:
		if _say(d, &"idle", 3.0):         # nobody stands behind the player without a sound
			_last[&"behind"] = now
		return
	if call_due and far < IDLE_REACH and _since(&"idle") >= IDLE_GAP and active(&"idle") < IDLE_LIMIT:
		_say(d, &"idle")

func _since(kind: StringName) -> float:
	return now - float(_last.get(kind, -100.0))

func _count(kind: StringName, e: Rifleman) -> void:
	said[kind] = int(said.get(kind, 0)) + 1
	if keep_journal:
		journal.append([kind, e, _clock(), int(e.get_meta(&"net_unit", 0)), Sfx.zombie_body(e, e.config.role), snappedf(Sfx.zombie_pitch(e), 0.01)])

## False when there are enough voices already or he cannot be heard.
func _say(d: Dead, kind: StringName, db := 0.0) -> bool:
	if kind == &"bite" and _since(&"bite") < BITE_GAP:
		return false
	var slot := _free_voice(d.e, kind == &"bite")
	if slot < 0:
		return false
	var e := d.e
	var p := _voices[slot]
	var ok := false
	if kind == &"notice":
		ok = Sfx.creature_warning(e, e.eye(), e.config.role, false, p)
	else:
		var tyrant := e.config.role == &"infected_elite"
		ok = Sfx.play_at(e, e.eye(), StringName("zombie_%s_%s" % [kind, d.body]), &"", 0.02, db + (4.0 if tyrant else 0.0), Sfx.zombie_pitch(e) * (0.8 if tyrant else 1.0), p)
	if ok:
		_of[slot] = e
		_kinds[slot] = kind
		_loud[slot] = p.volume_db
		d.spoke = now
		_last[kind] = now
		_count(kind, e)
		most = maxi(most, active())
	return ok

## His own voice first: nobody speaks twice at once.
func _free_voice(e: Rifleman, extra: bool) -> int:
	var free := -1
	for i in _voices.size():
		if not _voices[i].playing:
			free = i if free < 0 else free
		elif is_instance_valid(_of[i]) and _of[i] == e:
			return i
	return free if extra or active() < LIMIT else -1

## He stops talking: he strikes or is dead.
func _mute(e: Rifleman) -> void:
	for i in _voices.size():
		if _voices[i].playing and is_instance_valid(_of[i]) and _of[i] == e:
			_voices[i].stop()

func _on_hit(target: Node, info: Dictionary) -> void:
	if info.get("lethal", false) or not is_instance_valid(target) or not _dead.has(target.get_instance_id()):
		return
	var d: Dead = _dead[target.get_instance_id()]
	if now - d.hit < HIT_GAP_EACH or _since(&"hit") < HIT_GAP or _since(&"windup") < HUSH or d.e.is_dead() or active() >= LIMIT - 1:
		return
	d.hit = now
	_last[&"hit"] = now
	_later.append({"at": now + AFTER_SHOT, "d": d, "kind": &"hit"})

func _on_killed(target: Node, _info: Dictionary) -> void:
	if not is_instance_valid(target) or not _dead.has(target.get_instance_id()):
		return
	var d: Dead = _dead[target.get_instance_id()]
	_mute(d.e)
	if _since(&"death") >= DEATH_GAP:
		_last[&"death"] = now
		_later.append({"at": now + AFTER_SHOT, "d": d, "kind": &"death"})
	_dead.erase(target.get_instance_id())

func _answer() -> void:
	for j in range(_later.size() - 1, -1, -1):
		var what := _later[j]
		if what.at > now:
			continue
		_later.remove_at(j)
		var d: Dead = what.d
		if is_instance_valid(d.e) and d.e.is_inside_tree() and (what.kind == &"death" or not d.e.is_dead()):
			_say(d, what.kind)

# ---- the claw comes down --------------------------------------------------------------------------------------------

func _strike(e: Rifleman) -> void:
	var prey := e._player
	if not is_instance_valid(prey) or prey.get_node_or_null(^"Damageable") == null:
		return
	# On the host the wound comes within this tick. The guest sees the claw later than it is, so his wound may be there already.
	var id := prey.get_instance_id()
	if NetShare.guest() and now - float(_hurt.get(id, -100.0)) < 0.4 and _dead.has(e.get_instance_id()):
		_hurt.erase(id)
		_say(_dead[e.get_instance_id()], &"bite")
		return
	_strikes.append({"e": e, "prey": prey, "health": _health[id] if _health.has(id) else prey.get_node(^"Damageable").health,
		"left": 0.3 if NetShare.guest() else 0.03, "gap": e.global_position.distance_to(prey.global_position)})

var _health := {}                   ## player id -> health in the last tick
var _hurt := {}                     ## player id -> when it last fell

func _judge(dt: float) -> void:
	var told := {}                      # wounds that already have their bite
	for j in range(_strikes.size() - 1, -1, -1):
		var s := _strikes[j]
		s.left -= dt
		if not is_instance_valid(s.e) or not is_instance_valid(s.prey) or s.e.is_dead():
			_strikes.remove_at(j)
			continue
		if s.prey.get_node(^"Damageable").health < s.health - 0.5:
			_strikes.remove_at(j)
			told[s.prey.get_instance_id()] = true
			if _dead.has(s.e.get_instance_id()):
				_say(_dead[s.e.get_instance_id()], &"bite")
		elif s.left <= 0.0:
			_strikes.remove_at(j)
			_miss(s)
	for p in NetShare.players(get_tree()):
		var hp := p.get_node_or_null(^"Damageable")
		if hp != null:
			if hp.health < float(_health.get(p.get_instance_id(), hp.health)) - 0.5 and not told.has(p.get_instance_id()):
				_hurt[p.get_instance_id()] = now
			_health[p.get_instance_id()] = hp.health

func _miss(s: Dictionary) -> void:
	var e: Rifleman = s.e
	var reach := e.config.melee_range + minf(0.5, e.config.melee_range * 0.3)
	if s.prey != _me() or s.gap > reach + MISS_ROOM or _since(&"miss") < MISS_GAP:
		return
	var head: Vector3 = s.prey.global_position + Vector3.UP * 1.5
	var at := head + (e.eye() - head).normalized() * 0.8
	if Sfx.play_at(e, at, &"zombie_swipe_miss", &"", 0.05):
		_last[&"miss"] = now
		_count(&"miss", e)

func _me() -> Node:
	var net := get_node_or_null(^"/root/Net")
	return net.local_player() if net != null else get_tree().get_first_node_in_group(&"player")

# ---- the crowd and the round -------------------------------------------------------------------------------------------

func _find_game() -> Node:
	if is_instance_valid(_game) and _game.is_inside_tree():
		return _game
	_game = null
	if not get_tree().get_meta(&"oms_survival", false):
		return null
	var me := _me()                       # stands in the arena, alone and in co-op
	var run: Variant = me.get_parent().get("rogue") if me != null and me.get_parent() != null else null
	var solo: Variant = run.get("solo") if run is Node else null
	_game = solo.get("game") if solo is Node else null
	_phase = -1
	return _game

## Level of the far crowd, 0..1 in amplitude. Pure, so that it can be tested.
static func far_level(phase: int, rest_left: float, to_come: int, quota: int, wave: int) -> float:
	var round_db := FAR_ROUND * (clampi(wave, 1, 10) - 10)
	if phase == 0:
		return db_to_linear(round_db) * pow(clampf(1.0 - rest_left / SWELL, 0.0, 1.0), 2.0)
	if phase != 1 or quota <= 0:
		return 0.0
	return db_to_linear(round_db - 12.0 * (1.0 - clampf(float(to_come) / quota, 0.0, 1.0)))

func _follow_round(dt: float) -> void:
	var game := _find_game()
	var goal := 0.0
	if game != null:
		if game.phase != _phase:
			if game.phase == 2 and _phase >= 0:
				Sfx.sting(&"over")
			_phase = game.phase
		if game.power != _power:
			_power = game.power
			if _power:
				Sfx.sting(&"power")
		# Those who stand close speak for themselves.
		goal = far_level(game.phase, game.rest_left, maxi(0, game.quota - game.kills - _dead.size()), game.quota, game.wave) if game.quota > game.kills or game.phase == 0 else 0.0
	else:
		_power = false
	# Up within a second, away in 0.2 s: the last kill cuts it off.
	_far_gain = move_toward(_far_gain, goal, dt * (1.0 if goal > _far_gain else 5.0))
	if _far_gain <= 0.001:
		if _far.playing:
			_far.stop()
		return
	if not _far.playing and not get_tree().paused:
		if _far.stream == null:
			_far.stream = Sfx.load_stream(&"zombie_far_loop")
			if _far.stream == null:
				return
			_far.stream = _far.stream.duplicate()
			_far.stream.set(&"loop", true)
			_far.bus = Sfx._bus(&"zombie_far_loop")
		_far.play(randf() * _far.stream.get_length())
	_far.volume_db = Sfx.BASE_DB[&"zombie_far_loop"] + linear_to_db(_far_gain)

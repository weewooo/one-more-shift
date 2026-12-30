extends Node
## Duel: first to five, both with the same revolver and the normal weapon code. The host counts, sets the rounds and checks
## the guest's hits against where his own figure really was. Child of NetCrew while the match runs.

const GUN := preload("res://game/data/weapons/revolver.tres")
const Field := preload("res://game/data/duel_tuning.gd")
const GunRack := preload("res://game/net/gun_rack.gd")
const Board := preload("res://game/ui/duel_board.gd")
const Words := preload("res://game/ui/online_text.gd")
## Sounds of the duel, and what plays until the own file `<name>.ogg` exists.
const CUES := {&"duel_tick": &"sniper_dry", &"duel_start": &"forge_claim", &"duel_round_won": &"forge_ready",
	&"duel_round_lost": &"shop_denied", &"duel_match_won": &"max_ammo", &"duel_match_lost": &"enemy_wave"}
const NET_CALLS: Array[StringName] = [&"round_starts", &"claim"]
const GOAL := 5
const READY := 2.0
const PAUSE := 1.6

enum State { WAIT, READY, FIGHT, PAUSE, OVER }

var net: Node
var team: Node
var score := [0, 0]
var state := State.WAIT
var round_no := 0
var _begun := 0                  ## the round this PC has set up for its player
var outside := [0.0, 0.0]        ## s a player has been off the field
var clock := 0.0
var _trail: Array = []           ## host: [time, place] of his own figure
var _board: Board
var _shown := State.WAIT         ## state and score the screen has already told
var _told := [0, 0]
var _digit := 0
var winners := ""                ## seat of the winner of every round, in order, for the result
var played: Array[StringName] = []   ## every cue of this match (tests)
var _boxed := false
var _shots := [0, 0]
var _hits := [0, 0]

func _ready() -> void:
	team = net.crew
	process_mode = Node.PROCESS_MODE_PAUSABLE
	NetShare.sync(self, &"duel", [&"score", &"state", &"outside", &"round_no"], _arrived)
	net.body_changed.connect(_body_changed)
	net.started.connect(_go)
	net.finished.connect(func(_r: Dictionary) -> void: cue(&"duel_match_won" if score[net.seat] > score[1 - net.seat] else &"duel_match_lost"))
	var room: Node = net.world.get_node_or_null(^"TestRoom")
	if room != null:
		room.set_physics_process(false)
		for child in room.get_children():
			var n := String(child.name)
			if n.begins_with("Dummy") or n.begins_with("Barrel") or n.begins_with("Crate") or n in ["SpikeWall", "TrainingRange"]:
				child.queue_free()
	var me: Player = net.local
	GunRack.arm(me.weapon_holder, [GUN.duplicate()])
	for n: Node in [me.kick, me.lash, me.grenade]:
		n.set_meta(&"mode_off", true)              # stays off after a death too (Player._revive), the HUD hides it
		n.process_mode = Node.PROCESS_MODE_DISABLED
	me.grapple.pull_target = Callable()
	me.health.set_physics_process(false)          # nobody heals in a duel
	team.regenerate = false
	for screen: HudFeedback in net.world.find_children("*", "HudFeedback", true, false):
		screen.quiet = true                       # ROUND LOST says it, not YOU DIED
	_draw_field()
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	_board = Board.new()
	_board.goal = GOAL
	layer.add_child(_board)
	Events.shot_fired.connect(func(_w: Resource) -> void: _shots[net.seat] += 1)
	_place(net.seat)
	_lock()

func _go() -> void:
	if net.seat == 0 and net.body_of(1) != null and state == State.WAIT:
		_next_round()

func _body_changed(seat: int) -> void:
	var p := net.body_of(seat) as Player
	if p == null or seat == net.seat:
		if net.seat == 0 and state != State.OVER:
			state = State.WAIT
			_lock()
		return
	# The figure of the rival can be shot. On the guest's PC a hit becomes a question to the host.
	var figure: Node3D = team.partner().figure
	var d := p.health.damageable
	for hb in EnemyRig.build_hitboxes(figure._sk, d):
		hb.remove_from_group(&"aim_target")
	if net.seat != 0:
		d.remote = _shot_him
	else:
		d.died.connect(func(_i: Dictionary) -> void: _point(0))
		d.damaged.connect(func(_a: float, _i: Dictionary) -> void: _hits[0] += 1)
		var mine: Damageable = net.local.health.damageable
		if not mine.died.is_connected(_host_died):
			mine.died.connect(_host_died)
		_go.call_deferred()          # after the shared state has gone out

func _host_died(_info: Dictionary) -> void:
	_point(1)

# --- rounds, host ------------------------------------------------------------------------------------------------------

func _next_round() -> void:
	round_no += 1
	outside = [0.0, 0.0]
	for i in 2:
		var p := net.body_of(i) as Player
		if p != null:
			p.health.damageable.reset()
	state = State.READY
	clock = READY
	NetShare.emit(self, &"round_starts", [round_no])

## Guest: new shared values. If his line was broken when a round began, he never got the call for it.
func _arrived() -> void:
	if round_no != _begun and round_no > 0:
		var now := state
		if _begun == 0:                 # back after a closed connection: the points so far are no news
			_told = score.duplicate()
			_shown = state
		round_starts(round_no)
		state = now
	_lock()

## Both sides: back to the own end, full gun.
func round_starts(number: int) -> void:
	round_no = number
	_begun = number
	clock = READY
	state = State.READY
	_trail.clear()
	var me: Player = net.local
	team.fresh_life()
	GunRack.arm(me.weapon_holder, [GUN.duplicate()])
	_place(net.seat)
	_lock()

func _place(seat: int) -> void:
	var me: Player = net.local
	me.reset_traversal()
	me.velocity = Vector3.ZERO
	me.global_position = Vector3(0, 0.1, 15 if seat == 0 else -15)
	me.camera_rig.sync_aim(me.global_position + Vector3.UP * me.locomotion.eye_height, 0.0 if seat == 0 else PI, 0.0)
	me.reset_physics_interpolation()

func _point(seat: int) -> void:
	if net.seat != 0 or state != State.FIGHT:
		return
	score[seat] += 1
	winners += str(seat)
	clock = PAUSE
	state = State.OVER if score[seat] >= GOAL else State.PAUSE
	_lock()

func _lock() -> void:
	var me: Player = net.local
	if is_instance_valid(me) and not me.dead:
		me.weapon_holder.process_mode = Node.PROCESS_MODE_INHERIT if state == State.FIGHT else Node.PROCESS_MODE_DISABLED

func _physics_process(dt: float) -> void:
	clock = maxf(0.0, clock - dt)
	if net.seat != 0:
		return
	var now: float = net.time()
	_trail.append([now, net.local.global_position, net.local.locomotion.crouching])
	while now - float(_trail[0][0]) > 0.6:
		_trail.pop_front()
	match state:
		State.READY:
			if clock <= 0.0:
				state = State.FIGHT
				_lock()
		State.FIGHT:
			for i in 2:
				_check_field(i, dt)
		State.PAUSE:
			if clock <= 0.0 and net.body_of(1) != null:
				_next_round()
		State.OVER:
			if clock <= 0.0 and not _boxed:
				_boxed = true
				_result()

func _check_field(i: int, dt: float) -> void:
	var p := net.body_of(i) as Player
	if p == null or state != State.FIGHT:
		return
	var at := p.global_position
	if maxf(absf(at.x), absf(at.z)) <= Field.HALF_WIDTH and at.y >= Field.MIN_Y and at.y <= Field.MAX_Y:
		outside[i] = 0.0
		return
	outside[i] = snappedf(outside[i] + dt, 0.0001)
	if outside[i] >= Field.LIMIT_SECONDS:
		p.health.damageable.take_damage(9999.0, {"source": "field"})

func _result() -> void:
	var names: Array = [net._seats[0].card.name, net._seats[1].card.name if net._seats[1] != null else "Guest"]
	var best := 0 if score[0] > score[1] else 1
	net.finish({"title": "%s WINS   %d : %d" % [String(names[best]).to_upper(), score.max(), score.min()], "winner": best, "rounds": winners,
		"rows": [["Points", score[0], score[1]], ["Hits", _hits[0], _hits[1]]]})

# --- hits --------------------------------------------------------------------------------------------------------------

func _shot_him(amount: float, info: Dictionary) -> bool:
	if state != State.FIGHT or not info.get("player_shot", false):
		return false
	NetShare.ask(self, &"claim", [amount, NetInfo.pack(info, net), net.view_time()])
	info["lethal"] = false
	Events.hit.emit(net.body_of(0), info)
	return false

## `seen` is the moment on the host's clock that the guest had on his screen.
func claim(amount: float, packed: Dictionary, seen: float, who: Node) -> void:
	if state != State.FIGHT or who == null:
		net.refuse_note("round")
		return
	var now: float = net.time()
	if now - seen > NetRules.DUEL_MEMORY + 0.05 or seen > now + 0.05:
		net.refuse_note("old")
		return
	var info := NetInfo.unpack(packed, net)
	var point: Variant = info.get("point")
	if not point is Vector3 or not is_finite(amount) or amount <= 0.0:
		return
	var best := INF
	for t: Array in _trail:
		if absf(float(t[0]) - seen) < 0.06:
			best = minf(best, net.units._miss(t[1], point))
	if best > NetRules.DUEL_SLACK:
		net.refuse_note("place")
		return
	var from := (who as Player).global_position + Vector3.UP * (who as Player).locomotion.eye_height
	var ray := PhysicsRayQueryParameters3D.create(from, from.move_toward(point, maxf(0.0, from.distance_to(point) - 0.4)), 1)
	if not (who as Player).get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		net.refuse_note("wall")
		return
	info["attacker"] = who
	info.erase("lethal")
	_hits[1] += 1
	net.local.health.damageable.take_damage(minf(amount, GUN.damage * GUN.head_multiplier), info)

# --- picture -----------------------------------------------------------------------------------------------------------

func _draw_field() -> void:
	var strip := BoxMesh.new()
	strip.size = Vector3(Field.HALF_WIDTH * 2.0 - Field.STRIPE, 0.012, Field.STRIPE)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("ffc44d")
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	strip.material = paint
	for i in 4:
		var line := MeshInstance3D.new()
		line.mesh = strip
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		line.rotation.y = PI * i / 2.0
		line.position = line.basis.z * Field.HALF_WIDTH + Vector3.UP * 0.028
		add_child(line)

func _process(_dt: float) -> void:
	var me: int = net.seat
	if state != _shown or score != _told:
		_tell(me)
	_board.mine = score[me]
	_board.theirs = score[1 - me]
	_board.rival = Words.name_of(Words.friend(net), "RIVAL").to_upper()
	_board.waiting = state == State.WAIT
	_board.countdown = ceili(clock) if state == State.READY else 0
	if _board.countdown != _digit:
		_digit = _board.countdown
		if _digit > 0:
			cue(&"duel_tick")
	var out: float = Field.LIMIT_SECONDS - float(outside[me])
	_board.outside = out if state == State.FIGHT and outside[me] > 0.0 else -1.0
	_board.outside_share = out / Field.LIMIT_SECONDS

## What just happened, once and on both PCs. Score and state of the host arrive together.
func _tell(me: int) -> void:
	if score[0] + score[1] == _told[0] + _told[1] + 1:      # more at once: he came back into a running match
		var won: bool = score[me] > _told[me]
		_board.verdict(won, state == State.OVER)
		cue(&"duel_round_won" if won else &"duel_round_lost")
	elif state == State.FIGHT and _shown != State.FIGHT:
		_board.go()
		cue(&"duel_start")
	if state == State.READY:
		_board.clear_verdict()
	_told = score.duplicate()
	_shown = state

func cue(what: StringName) -> void:
	played.append(what)
	Sfx.play(what if Sfx.exists(what) else CUES[what], 0.0)

extends RefCounted
## One optional job per round. It stands on the board in the Gate Court and on the HUD and pays every player once it is done.
## Only jobs that change how he fights: heads, boots, bodies thrown into others, running, holding ground. No errands
## (decided 2026-12-29). It ends when it is done, with its own clock or with the round. The host counts, the guest mirrors
## the fields. Numbers: survival_tuning.gd.
const Rules := preload("res://game/modes/survival_rules.gd")
static var TUNE := Rules.TUNE

enum Kind { HEADS, KICKS, THROWS, HOLD, MARKS }
enum State { NONE, OPEN, DONE, MISSED }

var game: Node                       ## survival_match.gd
var state := State.NONE
var kind := Kind.HEADS
var done := 0.0
var need := 1
var pay := 0
var target := &""                    ## zone of HOLD
var spots: Array[int] = [0, 0, 0]    ## MARKS: windows whose inner side has to be reached
var reached := 0                     ## MARKS: one bit per spot
var left := 0.0                      ## s until an unfinished job is off

func _init(match_: Node) -> void:
	game = match_

func open() -> bool:
	return state == State.OPEN

func stop() -> void:
	state = State.NONE

func begin(wave: int) -> void:
	stop()
	if wave < TUNE.job_first:
		return
	var choice := _available()
	choice.erase(kind)               # never the same twice in a row
	start(choice[game.rng.randi_range(0, choice.size() - 1)], wave)

func start(what: int, wave: int) -> void:
	kind = what as Kind
	state = State.OPEN
	left = TUNE.job_seconds
	done = 0.0
	reached = 0
	target = &""
	pay = Rules.job_pay(maxi(wave, TUNE.job_first))
	match kind:
		Kind.HEADS: need = clampi(3 + wave / 2, 4, 14)
		Kind.KICKS: need = clampi(2 + wave / 4, 2, 6)
		Kind.THROWS: need = clampi(1 + wave / 5, 1, 4)
		Kind.HOLD:
			need = 30
			var free := _zones_elsewhere()
			target = free[game.rng.randi_range(0, free.size() - 1)]
		Kind.MARKS:
			need = spots.size()
			left = TUNE.job_run_seconds
			var free := _windows()
			for i in spots.size():
				spots[i] = free.pop_at(game.rng.randi_range(0, free.size() - 1))
	game.announce("NEW JOB   /   %s   +%d" % [title(), pay], &"info")
	_cue(&"job_new")

func _available() -> Array:
	var out: Array = [Kind.HEADS, Kind.KICKS, Kind.THROWS]
	if not _zones_elsewhere().is_empty():
		out.append(Kind.HOLD)
		if _windows().size() >= spots.size():
			out.append(Kind.MARKS)
	return out

## Open zones without a player.
func _zones_elsewhere() -> Array:
	var out: Array = game.zones.keys().filter(func(id: StringName) -> bool: return game.zone_open(id))
	for i in game.crew.seats():
		if game.crew.body(i) != null:
			out.erase(game.zone_at(game.crew.body(i).global_position))
	return out

func _windows() -> Array:
	return range(game.windows.size()).filter(func(i: int) -> bool: return game.zone_open(game.windows[i].zone))

func count(what: int, amount := 1.0) -> void:
	if state != State.OPEN or kind != what:
		return
	done = minf(need, done + amount)
	if done >= need:
		state = State.DONE
		for i in game.crew.seats():
			game.pay(i, pay)
		game.announce("JOB COMPLETE   /   +%d%s" % [pay, " EACH" if game.crew.seats() > 1 else ""], &"good")
		_cue(&"job_done")

func on_kill(how: StringName) -> void:
	match how:
		&"head": count(Kind.HEADS)
		&"melee": count(Kind.KICKS)
		&"env": count(Kind.THROWS)

func tick(dt: float) -> void:
	if state != State.OPEN:
		return
	left -= dt
	if left <= 0.0:
		end_round()
		return
	for i in game.crew.seats():
		if not game.crew.active(i):
			continue
		var at: Vector3 = game.crew.body(i).global_position
		if kind == Kind.HOLD and game.zone_at(at) == target:
			count(Kind.HOLD, dt)
			return                   # two players hold a place no faster than one
		if kind == Kind.MARKS:
			for j in spots.size():
				if reached & (1 << j) == 0 and at.distance_to(game.windows[spots[j]].inside) < TUNE.job_mark_reach:
					reached |= 1 << j
					_cue(&"job_step")
					count(Kind.MARKS)

func end_round() -> void:
	if state == State.OPEN:
		state = State.MISSED
		game.announce("JOB MISSED", &"info")
		_cue(&"job_missed")

func _cue(name_: StringName) -> void:
	if game.crew.body(0) != null:
		game.cue(name_, game.crew.body(0).global_position)

func title() -> String:
	match kind:
		Kind.HEADS: return "HEADSHOT KILLS"
		Kind.KICKS: return "KICK KILLS"
		Kind.THROWS: return "KICK ONE INTO ANOTHER"
		Kind.HOLD: return "HOLD %s" % str(game.zones[target].name).to_upper()
	return "RUN TO THE MARKS"

func progress() -> String:
	match state:
		State.DONE: return "DONE"
		State.MISSED: return "MISSED"
	return "%d / %d%s" % [floori(done), need, " S" if kind == Kind.HOLD else ""]

## Where something is to be done right now, for the minimap and the ticket in the world. Empty for kills anywhere.
func places() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if state == State.OPEN and kind == Kind.HOLD:
		out.append(_centre(target))
	elif state == State.OPEN and kind == Kind.MARKS:
		for i in spots.size():
			if reached & (1 << i) == 0:
				out.append(game.windows[spots[i]].inside)
	return out

var _spot := Vector3.INF
var _spot_of := &""
## A place to stand near the middle of a zone.
func _centre(id: StringName) -> Vector3:
	if _spot_of != id or not _spot.is_finite():
		var box: AABB = game.zones[id].boxes[0]
		var at: Vector3 = game.map.to_global(box.get_center() * Vector3(1, 0, 1) + Vector3.UP * maxf(0.0, box.position.y + 1.0))
		var nav: RID = game.get_world_3d().navigation_map
		_spot = NavigationServer3D.map_get_closest_point(nav, at) if NavigationServer3D.map_get_iteration_id(nav) > 0 else at
		_spot_of = id
	return _spot

extends Node
## The state of a zombie match for the guest. Every group below is one shared value: it is sent when something in it
## changed and completely after a rejoin. New per-player lists of survival_match.gd only need a name in PEOPLE.

const Match := preload("res://game/modes/survival_match.gd")
const Rules := preload("res://game/modes/survival_rules.gd")
const Shock := preload("res://game/modes/survival_shock.gd")
const NET_CALLS: Array[StringName] = [&"say", &"receipt", &"sound", &"hatch", &"spent", &"quake", &"calm", &"caught", &"show_special", &"last_one", &"tyrant", &"blasted"]
const PEOPLE: Array[StringName] = [&"eager", &"points", &"perks", &"down", &"gone", &"focus", &"grenades"]

var crew: Node
var game: Match
var _was_phase := -1
var _was_perks := []

func setup(crew_: Node, game_: Match) -> void:
	crew = crew_
	game = game_
	NetShare.sync(self, &"zombie", [&"rounds", &"rest", &"people", &"hands", &"places", &"box", &"effects", &"traps", &"drops", &"job", &"event", &"lines"], _arrived)
	if NetShare.guest():
		return
	game.announced.connect(func(text: String, tone: StringName) -> void: NetShare.tell(self, &"say", [text, tone]))
	game.sold.connect(func(seat: int, text: String, cost: int, ok: bool) -> void: NetShare.tell(self, &"receipt", [seat, text, cost, ok]))
	game.cued.connect(func(name_: StringName, at: Vector3) -> void: NetShare.tell(self, &"sound", [name_, at]))
	game.special.connect(func(what: StringName, unit: Node3D, at: Vector3) -> void:
		NetShare.tell(self, &"show_special", [what, int(unit.get_meta(&"net_unit", 0)) if is_instance_valid(unit) else 0, at + crew.net.world_offset()]))
	game.last_kill.connect(func(at: Vector3) -> void: NetShare.tell(self, &"last_one", [at + crew.net.world_offset()]))
	game.tyrant_came.connect(func(unit: Node3D) -> void: NetShare.tell(self, &"tyrant", [unit.global_position + crew.net.world_offset()]))
	game.rise_warned.connect(func(at: Vector3) -> void: NetShare.tell(self, &"hatch", [at]))

# --- values ------------------------------------------------------------------------------------------------------------

var rounds: Array:
	get: return [game.wave, game.phase, game.quota, game.kills, game.issued, game.bonus]
	set(v):
		game.wave = v[0]
		game.phase = v[1]
		game.quota = v[2]
		game.kills = v[3]
		game.issued = v[4]
		game.bonus = v[5]

var rest: float:
	get: return ceilf(maxf(0.0, game.rest_left))
	set(v):
		if absf(game.rest_left - v) > 1.0:
			game.rest_left = v

var people: Dictionary:
	get:
		var out := {}
		for key in PEOPLE:
			if key in game:
				out[key] = game.get(key)
		return out
	set(v):
		for key: Variant in v:
			var mine: Variant = game.get(key)
			if mine is Array and v[key] is Array and StringName(key) in PEOPLE:
				(mine as Array).assign(v[key])

var hands: Array:
	get:
		var q := func(x: float) -> float: return snappedf(x, 0.02)
		return [game.progress.map(q), game.revive.map(q), game.bleed.map(ceilf)]
	set(v):
		game.progress.assign(v[0])
		game.revive.assign(v[1])
		for i in game.bleed.size():
			if absf(game.bleed[i] - float(v[2][i])) > 1.0:
				game.bleed[i] = v[2][i]

var places: Array:
	get: return [game.power, game.doors.map(func(d: Dictionary) -> bool: return d.open), game.windows.map(func(w: Dictionary) -> int: return w.gate.boards),
			game.breakers.map(func(b: Dictionary) -> bool: return b.on)]
	set(v):
		for i in mini(game.breakers.size(), v[3].size()):
			game.breakers[i].on = v[3][i]
		var fresh: bool = game.power != v[0]
		game.power = v[0]
		for i in mini(game.doors.size(), v[1].size()):
			if v[1][i] and not game.doors[i].open:
				game.open_door(i)
		for i in mini(game.windows.size(), v[2].size()):
			var gate: Node3D = game.windows[i].gate
			for step in 8:
				if gate.boards > int(v[2][i]):
					gate.tear()
				elif gate.boards < int(v[2][i]):
					gate.mend()
		if fresh:
			game.site.refresh()
			if game.power:
				game.power_came.emit(game.power_at())

var box: Array:
	get: return [game.box.spot, game.box.state, game.box.gun, game.box.seat]
	set(v):
		var moved: bool = game.box.spot != v[0]
		if game.box.state != v[1]:
			game.box.t = 0.0
		game.box.spot = v[0]
		game.box.state = v[1]
		game.box.gun = v[2]
		game.box.seat = v[3]
		if moved:
			game.site.refresh()

var effects: Array:
	get: return [ceilf(game.one_hit_left), ceilf(game.double_left)]
	set(v):
		if absf(game.one_hit_left - v[0]) > 1.0 or v[0] <= 0.0:
			game.one_hit_left = v[0]
		if absf(game.double_left - v[1]) > 1.0 or v[1] <= 0.0:
			game.double_left = v[1]

var traps: Array:
	get: return game.traps.map(func(t: Dictionary) -> Array: return [ceilf(t.left), ceilf(t.cool)])
	set(v):
		for i in mini(v.size(), game.traps.size()):
			for k: int in 2:
				var key: String = ["left", "cool"][k]
				if absf(game.traps[i][key] - float(v[i][k])) > 1.0 or v[i][k] <= 0.0:
					game.traps[i][key] = v[i][k]

var drops: Array:
	get: return game.drops.map(func(d: Dictionary) -> Array: return [d.kind, d.node.global_position.snappedf(0.05) if is_instance_valid(d.node) else Vector3.ZERO])
	set(v):
		for j in range(game.drops.size() - 1, -1, -1):
			var at: Vector3 = game.drops[j].node.global_position
			if not v.any(func(d: Array) -> bool: return d[0] == game.drops[j].kind and at.distance_to(d[1]) < 0.2):
				game.remove_drop(j)
		for d: Array in v:
			if not game.drops.any(func(o: Dictionary) -> bool: return o.kind == d[0] and o.node.global_position.distance_to(d[1]) < 0.2):
				game.add_drop(d[0], d[1], 0.0)

var job: Array:
	get:
		var j: RefCounted = game.jobs
		return [j.state, j.kind, floori(j.done), j.need, j.pay, j.target, j.spots.duplicate(), j.reached, ceilf(j.left)]
	set(v):
		var j: RefCounted = game.jobs
		j.state = v[0]
		j.kind = v[1]
		j.done = v[2]
		j.need = v[3]
		j.pay = v[4]
		j.target = StringName(v[5])
		j.spots.assign(v[6])
		j.reached = v[7]
		j.left = v[8]

var event: Array:
	get: return [game.events.kind, game.events.zone, ceilf(game.events.warn), ceilf(game.events.left)]
	set(v):
		var e: RefCounted = game.events
		e.kind = v[0]
		e.zone = StringName(v[1])
		if absf(e.warn - v[2]) > 1.0 or v[2] <= 0.0:
			e.warn = v[2]
		if absf(e.left - v[3]) > 1.0:
			e.left = v[3]

## His grenade went off, on his PC. It may light the gas.
func blasted(at: Vector3, who: Node) -> void:
	if at.is_finite() and who is Player and not NetShare.down(who):
		game.events.ignite(NetShare.seat_of(who), at - crew.net.world_offset())

var lines: Array:
	get: return game.zips.map(func(z: Dictionary) -> Array: return [z.seat if z.left > 0.0 else -1, ceilf(z.cool)])
	set(v):
		for i in mini(v.size(), game.zips.size()):
			var z: Dictionary = game.zips[i]
			if v[i][0] >= 0 and z.left <= 0.0:
				z.seat = v[i][0]
				z.left = game.zip_time(z)
			elif v[i][0] < 0 and z.left > 0.5:      # cut short. Otherwise his own ride runs to its end, it began a little later
				z.left = 0.0
			if absf(z.cool - v[i][1]) > 1.0 or v[i][1] <= 0.0:
				z.cool = v[i][1]

## The guest threw a grenade.
func spent(who: Node) -> void:
	game.has_grenade(NetShare.seat_of(who), true)

func last_one(at: Vector3) -> void:
	game.last_kill.emit(at - crew.net.world_offset())

func tyrant(_at: Vector3) -> void:
	game.tyrant_came.emit(null)      # his copy may still be on the way

## Screams and bursts: the host counts, the guest shows the same on his copy.
func show_special(what: StringName, id: int, at: Vector3) -> void:
	var here: Vector3 = at - crew.net.world_offset()
	if what == &"scream":
		game.scream(here)
	game.special.emit(what, crew.net.units.unit(id), here)

# --- the Tyrant's wave ------------------------------------------------------------------------------------------------

## Host: the wave starts and stops on both PCs.
func watch(wave: Node) -> void:
	wave.name = "Shock"
	wave.began.connect(func(at: Vector3) -> void: NetShare.tell(self, &"quake", [_id_of(wave), at + crew.net.world_offset()]))
	wave.ended.connect(func() -> void: NetShare.tell(self, &"calm", [_id_of(wave)]))

func _id_of(wave: Node) -> int:
	return int(wave.boss.get_meta(&"net_unit", 0)) if is_instance_valid(wave.boss) else 0

func _wave_of(id: int) -> Node:
	var body: Node = crew.net.units.unit(id)
	return body.get_node_or_null(^"Shock") if body != null else null

func quake(id: int, at: Vector3) -> void:
	var body := crew.net.units.unit(id) as Rifleman
	if body == null or body.is_dead():
		return
	var wave := _wave_of(id)
	if wave == null:
		wave = Shock.new()
		wave.name = "Shock"
		wave.follows = true
		body.add_child(wave)
		wave.setup(body, crew.player)
		wave.caught.connect(func(dir: Vector3) -> void: NetShare.ask(self, &"caught", [id, dir]))
	wave.stop()
	wave.cast(at - crew.net.world_offset())

func calm(id: int) -> void:
	var wave := _wave_of(id)
	if wave != null:
		wave.stop()

var _caught_at := -1000

## The guest did not jump in time. He alone knows that, the wave runs a little later on his PC.
func caught(id: int, dir: Vector3, who: Node) -> void:
	var wave: Node = crew.shock if is_instance_valid(crew.shock) else null
	if wave == null or _id_of(wave) != id or not who is Player or NetShare.down(who) or not dir.is_finite() or crew.net.tick - _caught_at < 120:
		return
	_caught_at = crew.net.tick
	wave.hurt(who, dir.normalized())

# --- guest -------------------------------------------------------------------------------------------------------------

func _arrived() -> void:
	if _was_perks != game.perks:
		_was_perks = game.perks.duplicate(true)
		for i in 2:
			crew.perks_changed(i)
	if game.phase != _was_phase:
		if game.phase == Match.Phase.FIGHT and _was_phase == Match.Phase.REST:
			game.round_began.emit(game.wave)
		elif game.phase == Match.Phase.REST and _was_phase == Match.Phase.FIGHT:
			game.round_cleared.emit(game.wave - 1)
		elif game.phase == Match.Phase.OVER:
			game.ended.emit()
		_was_phase = game.phase

## Clocks run on between two messages.
func advance(dt: float) -> void:
	game.rest_left = maxf(0.0, game.rest_left - dt)
	game.one_hit_left = maxf(0.0, game.one_hit_left - dt)
	game.double_left = maxf(0.0, game.double_left - dt)
	for z: Dictionary in game.zips:
		z.left = maxf(0.0, z.left - dt)
		z.cool = maxf(0.0, z.cool - dt)
	if game.events.warn > 0.0:
		game.events.warn = maxf(0.01, game.events.warn - dt)      # that it has begun is the host's word
	else:
		game.events.left = maxf(0.0, game.events.left - dt)
	if game.box.state != Match.Box.IDLE:
		game.box.t += dt
	for t in game.traps:
		if t.left > 0.0:
			t.left = maxf(0.0, t.left - dt)
		else:
			t.cool = maxf(0.0, t.cool - dt)
	for i in game.bleed.size():
		if game.down[i] and not game.gone[i]:
			game.bleed[i] = maxf(0.0, game.bleed[i] - dt)

func say(text: String, tone: StringName) -> void:
	game.announced.emit(text, tone)

func receipt(seat: int, text: String, cost: int, ok: bool) -> void:
	game.sold.emit(seat, text, cost, ok)

func sound(name_: StringName, at: Vector3) -> void:
	game.play_cue(name_, at)

func hatch(at: Vector3) -> void:
	game.site.warn_riser(at)

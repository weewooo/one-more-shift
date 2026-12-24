extends Node
## The state of a zombie match for the guest. Every group below is one shared value: it is sent when something in it
## changed and completely after a rejoin. New per-player lists of survival_match.gd only need a name in PEOPLE.

const Match := preload("res://game/modes/survival_match.gd")
const Rules := preload("res://game/modes/survival_rules.gd")
const Shock := preload("res://game/modes/survival_shock.gd")
const NET_CALLS: Array[StringName] = [&"say", &"receipt", &"sound", &"hatch", &"spent", &"quake", &"calm", &"caught"]
const PEOPLE: Array[StringName] = [&"points", &"perks", &"down", &"gone", &"focus", &"grenades"]

var crew: Node
var game: Match
var _was_phase := -1
var _was_perks := []

func setup(crew_: Node, game_: Match) -> void:
	crew = crew_
	game = game_
	NetShare.sync(self, &"zombie", [&"rounds", &"rest", &"people", &"hands", &"places", &"box", &"effects", &"traps", &"drops"], _arrived)
	if NetShare.guest():
		return
	game.announced.connect(func(text: String, tone: StringName) -> void: NetShare.tell(self, &"say", [text, tone]))
	game.sold.connect(func(seat: int, text: String, cost: int, ok: bool) -> void: NetShare.tell(self, &"receipt", [seat, text, cost, ok]))
	game.cued.connect(func(name_: StringName, at: Vector3) -> void: NetShare.tell(self, &"sound", [name_, at]))
	game.rise_warned.connect(func(at: Vector3) -> void: NetShare.tell(self, &"hatch", [at]))

# --- values ------------------------------------------------------------------------------------------------------------

var rounds: Array:
	get: return [game.wave, game.phase, game.quota, game.kills, game.issued]
	set(v):
		game.wave = v[0]
		game.phase = v[1]
		game.quota = v[2]
		game.kills = v[3]
		game.issued = v[4]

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
	get: return [game.power, game.doors.map(func(d: Dictionary) -> bool: return d.open), game.windows.map(func(w: Dictionary) -> int: return w.gate.boards)]
	set(v):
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

## The guest threw a grenade.
func spent(who: Node) -> void:
	game.has_grenade(NetShare.seat_of(who), true)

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
		_was_phase = game.phase

## Clocks run on between two messages.
func advance(dt: float) -> void:
	game.rest_left = maxf(0.0, game.rest_left - dt)
	game.one_hit_left = maxf(0.0, game.one_hit_left - dt)
	game.double_left = maxf(0.0, game.double_left - dt)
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
	Sfx.survival_cue(game, at, name_)

func hatch(at: Vector3) -> void:
	game.site.warn_riser(at)

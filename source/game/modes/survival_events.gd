extends RefCounted
## Every fourth round one zone turns against the players for a while: gas hurts, but a grenade thrown into it burns everybody
## inside; a blackout shuts its stations and lets the dead in faster. Always with a warning and never without an open way out. It ends by its own clock or with the round,
## whatever comes first. The host decides, the guest mirrors the fields.
const Rules := preload("res://game/modes/survival_rules.gd")
static var TUNE := Rules.TUNE

enum Kind { NONE, GAS, BLACKOUT }

var game: Node                       ## survival_match.gd
var kind := Kind.NONE
var zone := &""
var warn := 0.0                      ## s until it starts
var left := 0.0                      ## s it still runs once it has started
var _bite := 0.0
var _beat := 0.0                     ## s until the next blast of the horn or breath of gas

func _init(match_: Node) -> void:
	game = match_

func begin(wave: int) -> void:
	stop()
	if wave % TUNE.event_every != 0:
		return
	var here := _crowded_zone()
	if here == &"" or game.zones[here].near.is_empty():
		return                       # nowhere to go yet
	# Under the open sky no lamp makes it dark, so a yard always gets the gas.
	start(Kind.GAS if (wave / TUNE.event_every) % 2 == 1 or not game.zones[here].roof else Kind.BLACKOUT, here)

func start(what: int, where: StringName) -> void:
	kind = what as Kind
	zone = where
	warn = TUNE.event_warning
	left = TUNE.event_seconds
	_bite = 0.0
	_beat = 0.0
	game.announce("%s IN %s   /   %s" % ["GAS" if kind == Kind.GAS else "BLACKOUT", str(game.zones[zone].name).to_upper(),
			"GET OUT, THEN LIGHT IT" if kind == Kind.GAS else "GET OUT OR WATCH FOR THEIR EYES"], &"warn")
	if kind == Kind.BLACKOUT:
		game.cue(&"dark_warn", centre())

## `told`: it ran its course and the players hear that it is over.
func stop(told := false) -> void:
	if told and kind != Kind.NONE:
		game.announce("GAS CLEARED" if kind == Kind.GAS else "POWER IS BACK", &"good")
		game.cue(&"gas_end" if kind == Kind.GAS else &"dark_end", centre())
	kind = Kind.NONE
	zone = &""
	warn = 0.0
	left = 0.0

func running() -> bool:
	return kind != Kind.NONE and warn <= 0.0

func dark(id: StringName) -> bool:
	return kind == Kind.BLACKOUT and running() and id == zone

func centre() -> Vector3:
	return game.map.to_global((game.zones[zone].boxes[0] as AABB).get_center())

## Seat i stands in it.
func inside(i: int) -> bool:
	return kind != Kind.NONE and game.crew.body(i) != null and game.zone_at(game.crew.body(i).global_position) == zone

## The zone with most players in it, the first seat decides a tie.
func _crowded_zone() -> StringName:
	var best := &""
	var most := 0
	var tally := {}
	for i in game.crew.seats():
		if not game.crew.active(i):
			continue
		var id: StringName = game.zone_at(game.crew.body(i).global_position)
		tally[id] = int(tally.get(id, 0)) + 1
		if id != &"" and tally[id] > most:
			most = tally[id]
			best = id
	return best

func tick(dt: float) -> void:
	if kind == Kind.NONE:
		return
	_beat -= dt
	if warn > 0.0:
		if kind == Kind.GAS and _beat <= 0.0:
			_beat = 2.2
			game.cue(&"gas_warn", centre())
		warn = maxf(0.0, warn - dt)
		if warn <= 0.0:
			_beat = 0.0
			if kind == Kind.BLACKOUT:
				game.cue(&"dark_start", centre())
		return
	left -= dt
	if left <= 0.0:
		stop(true)
		return
	if kind != Kind.GAS:
		return
	if _beat <= 0.0:
		_beat = 2.0
		game.cue(&"gas_hiss", centre())
	_bite -= dt
	if _bite > 0.0:
		return
	_bite = TUNE.gas_step
	for i in game.crew.seats():
		if game.crew.active(i) and inside(i):
			game.crew.hurt(i, TUNE.gas_damage, game.crew.body(i).global_position)

## A grenade went off in the gas: whoever is inside burns, the dead and the living, and the gas is gone.
func ignite(seat: int, at: Vector3) -> void:
	if kind != Kind.GAS or not running() or game.zone_at(at) != zone:
		return
	var here := zone
	var middle := centre()
	stop()
	var before: int = game.kills
	for unit: Node3D in game.crew.units().duplicate():
		if is_instance_valid(unit) and game.zone_at(unit.global_position) == here and not game.crew.probe(unit).entering:
			game.crew.harm(unit, seat, TUNE.gas_burn, at)
	for i in game.crew.seats():
		if game.crew.active(i) and game.zone_at(game.crew.body(i).global_position) == here:
			game.crew.hurt(i, TUNE.gas_burn_player, at)
	game.special.emit(&"ignite", null, middle)
	game.announce("GAS LIT   /   %d BURNED" % (game.kills - before), &"good")

## Factor on the pause between two arrivals: whoever stays in the dark gets more company.
func haste() -> float:
	if dark(zone):
		for i in game.crew.seats():
			if game.crew.active(i) and inside(i):
				return TUNE.blackout_gap
	return 1.0

func title() -> String:
	return "%s  %s" % ["GAS" if kind == Kind.GAS else "BLACKOUT", str(game.zones[zone].name).to_upper()]

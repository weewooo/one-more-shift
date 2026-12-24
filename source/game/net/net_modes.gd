class_name NetModes
extends RefCounted
## The modes two players can start together, and what the scene of each one needs before it is loaded. Same scenes as solo.

const PUSH := "res://game/world/gen/push.tscn"
const PUSH_OLD := "res://game/world/gen/endless_rooms.tscn"
const ROAM := "res://game/world/gen/endless.tscn"
const ARENA := "res://game/world/enemy_arena.tscn"
const HALL := "res://game/main.tscn"
const COURSE := "res://game/world/editor/course.tscn"
const LIST: Array[StringName] = [&"push", &"daily", &"zombie", &"duel", &"arena", &"custom", &"course"]
const Saved := preload("res://game/net/shared_mode.gd")
const MAPS := 5
const MAX_OPTIONS := 2000

static func list() -> Array[StringName]:
	return LIST.duplicate()

static func valid(mode: StringName, options: Dictionary) -> bool:
	if mode not in LIST or var_to_bytes(options).size() > MAX_OPTIONS:
		return false
	match mode:
		&"custom":
			return not Saved.route_of(options.get("route")).is_empty()
		&"course":
			return not Saved.map_of(options.get("map")).is_empty()
	var map: Variant = options.get("map", 0)
	return typeof(map) in [TYPE_INT, TYPE_FLOAT] and int(map) in range(MAPS)

static func seed_for(mode: StringName, options: Dictionary) -> int:
	if mode == &"daily":
		options["day"] = DailySeed.today_key()
		return DailySeed.seed_for(options["day"]) & 0x7FFFFFFF
	if mode == &"custom":
		return int(options["route"]["seed"])
	return randi() & 0x7FFFFFFF

static func clean(tree: SceneTree) -> void:
	DailySeed.clear(tree)
	ArenaRun.end(tree)
	for key: StringName in [&"training_mode", &"oms_survival", &"custom_route", &"course_data", &"next_arena"]:
		if tree.has_meta(key):
			tree.remove_meta(key)
	if tree.has_meta(RunStats.META):
		tree.remove_meta(RunStats.META)

static func prepare(tree: SceneTree, mode: StringName, options: Dictionary, seed_value: int) -> String:
	clean(tree)
	match mode:
		&"daily":
			tree.set_meta(DailySeed.META, {"key": str(options.get("day", "")), "seed": seed_value})
			return PUSH if ResourceLoader.exists(PUSH) else PUSH_OLD
		&"zombie":
			tree.set_meta(&"oms_survival", true)
			ArenaRun.begin(tree, seed_value)
			return ARENA
		&"arena":
			ArenaRun.begin(tree, seed_value)
			return ARENA
		&"duel":
			return HALL
		&"custom":
			tree.set_meta(&"custom_route", Saved.route_of(options["route"]))
			return ROAM
		&"course":
			tree.set_meta(&"course_data", Saved.map_of(options["map"]))
			return COURSE
	return PUSH if ResourceLoader.exists(PUSH) else PUSH_OLD

## Parts of a mode that exist only for two.
static func enter(net: Node, mode: StringName) -> void:
	if mode in [&"push", &"daily", &"custom"]:
		var link: Node = (load("res://game/net/modes/push_link.gd") as GDScript).new()
		link.name = "PushLink"
		link.net = net
		net.crew.add_child(link)
	if mode == &"arena":
		var waves: Node = (load("res://game/net/modes/arena_link.gd") as GDScript).new()
		waves.name = "ArenaLink"
		waves.net = net
		net.crew.add_child(waves)
	if mode == &"course":
		var goal: Node = (load("res://game/net/modes/course_link.gd") as GDScript).new()
		goal.name = "CourseLink"
		goal.net = net
		net.crew.add_child(goal)
	if mode == &"duel":
		var duel: Node = (load("res://game/net/duel.gd") as GDScript).new()
		duel.name = "Duel"
		duel.net = net
		net.crew.add_child(duel)

## Both down: everybody lies there and waits for the result. Only in modes without their own rule.
static func shares_rescue(mode: StringName) -> bool:
	return mode not in [&"duel", &"zombie"]

## The shared result of a run with two rows of numbers, host and guest.
static func result(net: Node) -> Dictionary:
	var title := "RUN OVER"
	var rows: Array = [["Kills", net.crew.kills[0], net.crew.kills[1]], ["Times down", net.crew.downs[0], net.crew.downs[1]]]
	var run: Variant = net.world.get("rogue")
	var push: Node = net.world.get_node_or_null(^"Push")
	if run is Node and run.get("solo") != null:
		title = "ROUND %d" % run.wave
		rows.insert(0, ["Points", run.solo.game.points[0], run.solo.game.points[1]])
	elif run is Node:
		title = "WAVE %d" % run.wave
	elif push != null:
		title = "HALL %d   /   %d POINTS" % [push.scorer.halls, push.scorer.score]
	return {"title": title, "rows": rows}

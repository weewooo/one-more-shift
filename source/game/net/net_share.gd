class_name NetShare
extends RefCounted
## The one way for a mode, station, boss or door to reach the other player. docs/multiplayer/ARCHITECTURE.md section 3.
## Safe offline and in `-s` tests: without a session every call acts as in solo. Seat 0 is the host, seat 1 the guest.
##
##   const NET_CALLS: Array[StringName] = [&"burst", &"use"]          # methods that emit() and ask() may run, in the script itself
##   NetShare.sync(self, &"gate_3", [&"open"], _on_open)              # host -> guest whenever a value changed, everything on rejoin
##   NetShare.emit(self, &"burst", [point])                           # host: runs burst(point) here and on the guest
##   NetShare.ask(self, &"use", [index])                              # anybody: runs use(index, player) on the host only
##   NetShare.maker(&"crate", _make_crate)                            # both sides: func(data: Dictionary) -> Node
##   var crate := NetShare.spawn(&"crate", {"at": p}, parent)         # host: made here and there, removed there when it leaves here
##   NetShare.track(crate)                                            # its place travels while it moves
##   if NetShare.guest(): return                                      # no AI, spawning, damage or dice on the guest

static var hub: Node = null          ## net_hub.gd of the running session, null offline
static var _makers := {}

static func online() -> bool:
	return hub != null

## True only on the PC of the guest. Solo and host decide, the guest shows.
static func guest() -> bool:
	return hub != null and hub.seat != 0

static func host() -> bool:
	return hub == null or hub.seat == 0

static func seat() -> int:
	return hub.seat if hub != null else 0

## Shares `props` of `node` under `key` (the same on both PCs). `on_change` runs on the guest after new values arrived.
## Also needed once before emit() or ask(), then with an empty list. A spawned node passes &"" and uses its own key.
static func sync(node: Node, key: StringName, props: Array = [], on_change := Callable()) -> void:
	if hub != null:
		hub.bind(node, key, props, on_change)

static func emit(node: Node, method: StringName, args: Array = []) -> void:
	if hub != null and hub.seat != 0:
		return
	node.callv(method, args)
	if hub != null:
		hub.send_call(node, method, args)

## Host only: runs on the guest and not here. A guest calling it does nothing.
static func tell(node: Node, method: StringName, args: Array = []) -> void:
	if hub != null and hub.seat == 0:
		hub.send_call(node, method, args)

static func ask(node: Node, method: StringName, args: Array = []) -> void:
	if hub != null and hub.seat != 0:
		hub.send_call(node, method, args)
	else:
		node.callv(method, args + [player(0)])

static func maker(kind: StringName, make: Callable) -> void:
	if hub != null:
		hub.add_maker(kind, make)
	else:
		_makers[kind] = make

static func spawn(kind: StringName, data: Dictionary, parent: Node) -> Node:
	if hub != null:
		return hub.spawn(kind, data, parent)
	var make: Callable = _makers.get(kind, Callable())
	if not make.is_valid():
		push_error("NetShare: no maker for %s" % kind)
		return null
	var node := make.call(data) as Node
	if node != null and parent != null:
		parent.add_child(node)
	return node

static func track(node: Node3D) -> void:
	if hub != null:
		hub.track(node)

## Everybody who plays here: solo one, in a session the host first. Bodies that do not exist yet are left out.
static func players(tree: SceneTree = null) -> Array[Node]:
	if hub != null:
		return hub.players()
	if tree == null:
		tree = Engine.get_main_loop() as SceneTree
	return tree.get_nodes_in_group(&"player")

static func seat_of(player_node: Node) -> int:
	return hub.seat_of(player_node) if hub != null else 0

static func player(at_seat: int) -> Node:
	if hub != null:
		return hub.player(at_seat)
	return (Engine.get_main_loop() as SceneTree).get_first_node_in_group(&"player")

## On the floor and waiting for help: cannot act, enemies leave him alone.
static func down(player_node: Node) -> bool:
	return is_instance_valid(player_node) and bool(player_node.get_meta(&"net_down", false))

## Nearest player on his feet, or null.
static func nearest(tree: SceneTree, point: Vector3) -> Node3D:
	var best := INF
	var out: Node3D = null
	for p in players(tree):
		var body := p as Node3D
		if body == null or down(body) or body.get("dead") == true:
			continue
		var d := body.global_position.distance_squared_to(point)
		if d < best:
			best = d
			out = body
	return out

## True when a hit or kill belongs to the player of this PC. For hit markers, kill feed, personal counters.
static func mine(info: Dictionary) -> bool:
	return hub == null or not info.has("attacker") or info["attacker"] == hub.player(hub.seat)

## Key for something fixed in a world that both PCs build from the same seed.
static func place_key(node: Node3D) -> StringName:
	var at: Vector3 = node.global_position + (hub.origin() as Vector3 if hub != null else Vector3.ZERO)
	var script := node.get_script() as Script
	var kind: String = script.resource_path.get_file() if script != null else node.get_class()
	return StringName("%s@%d,%d,%d" % [kind, floori(at.x * 4.0 + 0.37), floori(at.y * 4.0 + 0.37), floori(at.z * 4.0 + 0.37)])

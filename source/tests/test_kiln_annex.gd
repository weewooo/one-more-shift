extends RefCounted
## Input-driven intermission fixture. The wallet is funded once so route
## coverage does not depend on kill or perk rolls. Only the director is paused.
const Shop := preload("res://game/world/survival_shop.gd")
const Wave := preload("res://game/modes/survival_wave.gd")
const GATES := [[-2, -3, -4, -5], [10, 20, 21, 22]]
const PRICES := [[950, 1300, 1650, 2000], [1150, 1300, 1650, 2000]]
const LINKS := [11, 23, 24, 25]
const PORTALS := [6.8, 24.0, 41.0, 58.0]
const CROSS := [20.0, 38.0, 55.0, 72.0]
const FUND := 17850
var _driver
var _run: Node
var _shop: Node3D
var _tree: SceneTree
var _capture: Callable
var _errors := []
var _spent := 0

func run() -> Array:
	var failures := []
	for id in [12, 13]:
		var expected := &"sniper" if id == 12 else &"revolver"
		if not Shop.GUNS.has(id) or Shop.GUNS[id][0] != expected or Shop.GUNS[id][1] != (1500 if id == 12 else 550):
			failures.append("Incorrect annex wall weapon or price for %d" % id)
	var spawn_guns := 0
	for spec: Array in Shop.GUNS.values():
		if spec[0] in Shop.Salvage.SPECIAL:
			failures.append("Weapon box exclusive present on a wall")
		if spec[2].z < 0:
			spawn_guns += 1
	if spawn_guns > 2:
		failures.append("Too many wall weapons in the starting yard")
	return failures

func _barrier(a: Vector3, b: Vector3, closed: bool, label: String, mask := 1) -> void:
	var space := _shop.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(a, b, mask)
	ray.hit_from_inside = true
	if space.intersect_ray(ray).is_empty() == closed:
		_errors.append("%s expected %s at %s" % [label, "blocked" if closed else "open", a])

func _pair(side: int, depth: int, closed: bool) -> void:
	var z: float = PORTALS[depth - 1]
	var lanes := [5.0, 8.14] if depth == 1 else [4.0, 12.0]
	for x: float in lanes:
		for y: float in [0.45, 1.55, 2.45]:
			var p := Vector3(side * x, y, z)
			_barrier(p + Vector3.FORWARD * 0.6, p + Vector3.BACK * 0.6, closed, "paired portal")

func _cross(depth: int, closed: bool) -> void:
	var z: float = CROSS[depth - 1]
	for y: float in [0.45, 1.55, 2.45]:
		_barrier(Vector3(-2, y, z), Vector3(2, y, z), closed, "paid crossover")

func _nav(a: Vector3, b: Vector3, max_length := INF) -> void:
	var map := _shop.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, a, b, true)
	if path.is_empty() or path[0].distance_to(a) > 1.0 or path[-1].distance_to(b) > 1.0:
		_errors.append("No connected pursuer path from %s to %s" % [a, b])
		return
	var distance := 0.0
	for i in range(1, path.size()):
		distance += path[i - 1].distance_to(path[i])
	if distance > max_length:
		_errors.append("Paid shortcut still detours %.2f m at %s" % [distance, a])

func _windows() -> void:
	_run._breach.repair_tick(0.0, _run)
	var expected := 6
	var active := {}
	for window: Dictionary in _shop.annex_windows():
		if _shop.annex_open(window.annex):
			expected += 1
			active[_shop.to_global(window.inside)] = true
	for item: Dictionary in _run._breach.windows:
		if not item.has("annex"):
			continue
		if not active.erase(item.inside) or not _shop.annex_open(item.annex) or not is_instance_valid(item.gate):
			_errors.append("Locked, unguarded or duplicate entry at %s" % item.inside)
	if _run._breach.windows.size() != expected or not active.is_empty():
		_errors.append("Wrong number of active breach locations, expected %d" % expected)

func _locked() -> void:
	_windows()
	if _shop.annex_windows().size() != 14:
		_errors.append("Expected fourteen annex breach locations")
	for side: int in [-1, 1]:
		var lane := 0 if side < 0 else 1
		for i in 4:
			_pair(side, i + 1, true)
			if _shop.annex_open(side * (i + 1)) or not _shop.quote(GATES[lane][i], true).is_empty() or _shop.buy(GATES[lane][i], true):
				_errors.append("Bypassed prerequisite door %d" % GATES[lane][i])
		_barrier(Vector3(0, 1.65, 32.5), Vector3(side * 27, 1.65, 32.5), false, "interior clip", FallGuard.CLIP_LAYER)
		_barrier(Vector3(side * 27, 1.65, 32.5), Vector3(side * 30, 1.65, 32.5), true, "outer clip", FallGuard.CLIP_LAYER)
	for i in 4:
		_cross(i + 1, true)
		if _shop.buy(LINKS[i], true):
			_errors.append("Bypassed paid link %d" % LINKS[i])
	for id in [4, 5, 12, 13, 14, 15, 26, 27, 28, 29, 30, 31]:
		if not _shop.quote(id, false).is_empty() or _shop.buy(id, false):
			_errors.append("Locked station %d is accessible" % id)
	for window: Dictionary in _shop.annex_windows():
		var a := _shop.to_global(window.inside) + Vector3.UP * 1.6
		var b := _shop.to_global(window.outside) + Vector3.UP * 1.6
		_barrier(a, b, true, "window escape", FallGuard.CLIP_LAYER)
		_barrier(a, b, false, "window shot")
	_barrier(Vector3(4, 1.6, 8), Vector3(4, 1.6, 74), false, "legacy rear clip", FallGuard.CLIP_LAYER)
	_barrier(Vector3(4, 1.6, 74), Vector3(4, 1.6, 78), true, "rear clip", FallGuard.CLIP_LAYER)
	_barrier(Vector3(4, 2, 70), Vector3(4, 20, 70), true, "roof clip", FallGuard.CLIP_LAYER)
	if _run.points != FUND:
		_errors.append("A locked purchase changed the wallet")

func _photo(label: String, target: Vector3) -> void:
	if not _capture.is_valid() or not _driver.errors.is_empty():
		return
	_driver.aim = target
	await _driver._wait(0.22)
	await _capture.call("annex_" + label)

func _buy(id: int, cost: int, door := true) -> void:
	if not _driver.errors.is_empty():
		return
	var nearest := INF
	var station := {}
	for item: Dictionary in _shop.stations():
		if item.side != id or item.door != door:
			continue
		var dist: float = _driver.player.global_position.distance_to(item.at)
		if dist < nearest:
			station = item
			nearest = dist
	if station.is_empty():
		_driver.errors.append("Expected visible station %d" % id)
		return
	_driver.aim = station.at
	await _driver._wait(0.14)
	if _shop._focus.get("side") != id or _shop.prompt().get("cost") != cost:
		_driver.errors.append("Missing prompt %d, cost %d from %s toward %s" % [id, cost, _driver.player.global_position, station.at])
		return
	if id in [-2, 12, 11]:
		await _photo("offer_%d" % id, station.at)
	await _driver._hold(Shop.HOLD_TIME + 0.1, [[cost, true, door]])
	_spent += cost
	if _run.points != FUND - _spent or _run.score != 0:
		_errors.append("Incorrect debit or score at %d" % id)
	if door and _shop.buy(id, true):
		_errors.append("Repeated purchase accepted for %d" % id)
	_windows()

func _enter(side: int, depth: int) -> void:
	var lane := 0 if side < 0 else 1
	var index := depth - 1
	var x := 5.0 * side if depth == 1 else 4.0 * side
	var z: float = PORTALS[index]
	await _driver._walk(x, z - 1.85)
	_pair(side, depth, true)
	await _buy(GATES[lane][index], PRICES[lane][index])
	if not _driver.errors.is_empty():
		return
	_pair(side, depth, false)
	_nav(Vector3(x, 0, z - 2), Vector3(x, 0, z + 2), 8.0)
	if not _shop.annex_open(side * depth):
		_errors.append("Gate opened but room is still locked")
	var supply := 14 + int(side > 0) if depth == 1 else 26 + (depth - 2) * 2 + int(side > 0)
	var offer: Dictionary = _shop.quote(supply, false)
	if offer.get("cost") != 0 or offer.get("count") != 0:
		_errors.append("Full reserve must give a zero refill at %d" % supply)
	await _driver._walk(x, z + 2.3)
	await _photo(("west" if side < 0 else "east") + "_%d" % depth, Vector3(side * 9.5, 2.2, z + 13.0))

func _climb(x: float, start: float, end: float, deck: float, label: String) -> void:
	await _driver._walk(x, start)
	await _driver._walk(x, end)
	if absf(_driver.player.global_position.y - deck) > 0.35:
		_errors.append("Player did not reach %s deck at %.1f m" % [label, deck])
	await _photo(label, Vector3(x * 0.4, 1.6, start))
	await _driver._walk(x, start)
	if absf(_driver.player.global_position.y) > 0.35:
		_errors.append("Player did not descend %s" % label)

func _front(side: int) -> void:
	await _driver._walk(7 * side, -2.05)
	await _buy(side, 400 if side < 0 else 600)
	await _driver._walk(7 * side, 3.4)
	await _photo("foundry" if side < 0 else "security", Vector3(side * 9.5, 1.65, 3.5))
	await _driver._walk(side * 30.45, 3.4)
	var target_z := -6.1 if side < 0 else 4.38
	await _driver._walk(side * 30.45, target_z)
	_nav(Vector3(side * 7, 0, 3.4), Vector3(side * 30.45, 0, target_z))
	await _driver._face(Shop.FORGE if side < 0 else Shop.SALVAGE)
	await _driver._walk(side * 30.45, 3.4)
	await _driver._walk(side * 7, 3.4)
	await _driver._walk(5 * side, 3.4)
	await _enter(side, 1)
	if not _driver.errors.is_empty():
		return
	await _driver._walk(2.85 * side, 9.1)
	await _driver._walk(2.85 * side, 12.0)
	var gun := &"sniper" if side < 0 else &"revolver"
	await _buy(12 if side < 0 else 13, 1500 if side < 0 else 550, false)
	if _driver.errors.is_empty():
		_driver._check_gun(gun, 0)
		if _driver.holder.states[0].def.id != &"pistol":
			_errors.append("Starter slot changed on wall handover")
	if side < 0:
		if _shop.buy(11, true) or not _shop.quote(11, true).is_empty():
			_errors.append("Link bypassed locked Dispatch branch")
		await _driver._walk(-2.85, 9.6)
		await _driver._walk(-8.5, 9.6)
		await _driver._walk(-8.5, 7.9)
		_nav(Vector3(-8.5, 0, 9.6), Vector3(-11.6, 2, 16))
		await _climb(-11.6, 7.9, 16.0, 2.0, "casting_deck")
		await _driver._walk(-8.5, 7.9)
		await _driver._walk(-8.5, 9.1)
		await _driver._walk(-5.0, 9.1)
		await _driver._walk(-5.0, 3.4)
		await _driver._walk(-7.0, 3.4)
		await _driver._walk(-7.0, -2.05)
	else:
		await _driver._walk(2.85, 20.0)

func _branch(side: int) -> void:
	await _driver._walk(side * 2.85, 21.9)
	for depth in range(2, 5):
		if not _driver.errors.is_empty():
			return
		await _enter(side, depth)
		var z: float = PORTALS[depth - 1]
		_nav(Vector3(side * 4, 0, z + 2.3), Vector3(side * 26.4, 0, z + 8.5))
		if depth == 2:
			await _driver._walk(side * 26.15, z + 2.12)
			await _driver._walk(side * 26.15, z + 11.5)
			await _driver._face(4 if side < 0 else 5)
			await _driver._walk(side * 26.15, z + 2.12)
			await _driver._walk(side * 4, z + 2.12)
		await _driver._walk(side * 4, z + 6.0)
		if depth == 3 and side == -1:
			await _driver._walk(-4.0, 43.5)
			_nav(Vector3(-8, 0, 43.5), Vector3(-8, 3.5, 51))
			await _climb(-8.0, 43.5, 51.0, 3.5, "tool_loft")
			await _driver._walk(-4.0, 43.5)
		if depth == 4 and side == 1:
			await _driver._walk(4.0, 71.0)
			_nav(Vector3(8, 0, 71), Vector3(8, 3.5, 63.5))
			await _climb(8.0, 71.0, 63.5, 3.5, "kiln_crown")
			await _driver._walk(4.0, 71.0)
		if side > 0 and not _shop.quote(LINKS[depth - 1], true).is_empty():
			_errors.append("Link offered before the western gate at depth %d" % depth)
	await _driver._walk(side * 4, 72.0)
	_nav(Vector3(side * 4, 0, 26), Vector3(side * 4, 0, 72))

func _link(depth: int, from_side: int) -> void:
	var z: float = CROSS[depth - 1]
	await _driver._walk(2.85 * from_side, z)
	_cross(depth, true)
	await _buy(LINKS[depth - 1], 700)
	if not _driver.errors.is_empty():
		return
	_cross(depth, false)
	_nav(Vector3(-3.0, 0, z), Vector3(3.0, 0, z), 10.0)
	await _driver._walk(-2.85 * from_side, z)

func _route() -> void:
	_locked()
	await _front(-1)
	if not _driver.errors.is_empty(): return
	await _front(1)
	if not _driver.errors.is_empty(): return
	await _branch(1)
	if not _driver.errors.is_empty(): return
	await _driver._walk(4, 21.9)
	await _driver._walk(2.85, 21.9)
	await _link(1, 1)
	await _branch(-1)
	if not _driver.errors.is_empty(): return
	var side := -1
	for depth in [4, 3, 2]:
		await _driver._walk(4 * side, CROSS[depth - 1])
		await _link(depth, side)
		side = -side
		await _driver._walk(4 * side, CROSS[depth - 1])
	if _shop.gate_mask() != (1 << Shop.GATE_BITS.size()) - 1 or _run.points != 0:
		_errors.append("Expected all fourteen gates paid and exact wallet consumption")
	var mask: int = _shop.gate_mask()
	var nodes := _shop.get_child_count()
	_shop.apply_open(mask)
	if _shop.get_child_count() != nodes or _shop.gate_mask() != mask:
		_errors.append("Replaying open gates duplicated nav links or geometry")

func play(tree: SceneTree, capture := Callable()) -> Array:
	_tree = tree
	_capture = capture
	var previous := tree.current_scene
	tree.set_meta(Wave.META, true)
	ArenaRun.begin(tree, 42)
	var arena := (load("res://game/world/enemy_arena.tscn") as PackedScene).instantiate()
	tree.root.add_child(arena)
	tree.current_scene = arena
	_run = arena.rogue
	_run.set_physics_process(false)
	await tree.process_frame
	for i in 6:
		await tree.physics_frame
	_shop = _run._breach.shop
	_driver = load("res://tests/qa_forge_flow.gd").new()
	_driver.player = _run._player
	_driver.holder = _run._player.weapon_holder
	_driver.shop = _shop
	_driver.tree = tree
	_driver.drives_look = true
	var original: InputSource = _run._player.input
	_run._player.input = _driver
	_shop.connect(&"purchase", _driver._receipt)
	_run.points = FUND
	await _route()
	_errors.append_array(_driver.errors)
	print("ANNEX gates=", _shop.gate_mask(), " spent=", _spent, " balance=", _run.points,
			" windows=", _run._breach.windows.size(), " position=", _run._player.global_position, " failures=", _errors)
	_shop.disconnect(&"purchase", _driver._receipt)
	_run._player.input = original
	ArenaRun.end(tree)
	tree.current_scene = previous
	arena.queue_free()
	for i in 5:
		await tree.process_frame
	return _errors

extends RefCounted
## Reserve one opening and one active slot during the approach.
const Wave := preload("res://game/modes/survival_wave.gd")
const Barricade := preload("res://game/modes/survival_barricade.gd")
const Rise := preload("res://game/modes/survival_rise.gd")
const ANNEX_GATES := [-1, 1, -2, 2, -3, 3, -4, 4, -5, 5]
const BAY_LENGTH := 17.0
const ANNEX_START := 6.8
var _rise: Rise
var paid := 0
var _active: Barricade
var shop: Node
var _opened: Dictionary = {}
var windows: Array[Dictionary] = []
var pending: Array[Dictionary] = []
var elapsed := 0.0
var cursor := 0
var next := 0.0
var issued := 0

func setup(room: Node3D, seed_value: int) -> void:
	_rise = Rise.new()
	_rise.setup(room, seed_value)
	for entry: Dictionary in room.survival_windows():
		windows.append(_window(room, entry))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "survival_windows"])
	for i in range(windows.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Dictionary = windows[i]
		windows[i] = windows[j]
		windows[j] = tmp

func _window(room: Node3D, entry: Dictionary) -> Dictionary:
	var p := entry.duplicate()
	p.outside = room.to_global(entry.outside)
	p.inside = room.to_global(entry.inside)
	var gate := Barricade.new()
	gate.setup(room, p.outside, p.inside, float(p.get("sill", 0.9)))
	p.gate = gate
	p.ready = 0.0
	return p

## Doors stay unlocked across waves. Only attach the new barricades once
## the corresponding passage is usable, before reserving any new attackers.
func _sync_annexes() -> void:
	if _opened.size() == ANNEX_GATES.size() or not is_instance_valid(shop) or not shop.has_method(&"annex_open"):
		return
	for side: int in ANNEX_GATES:
		if _opened.has(side) or not shop.annex_open(side):
			continue
		_opened[side] = true
		for entry: Dictionary in shop.annex_windows():
			if int(entry.annex) == side:
				windows.append(_window(shop as Node3D, entry))

## Across the dividing wall an attacker must double back to the shop.
## Rotate through openings within one bay of the nearest safe entrance.
## Count cooling windows here, or a busy nearby bay sends waves to the
## opposite end of the map before its first pair of boards can reset.
func _route_length(local: Vector3, p: Dictionary) -> float:
	var room := shop as Node3D
	var point := room.to_local(p.inside)
	if local.z > ANNEX_START and local.x * int(p.get("annex", 0)) < 0:
		var crossing := Vector3(0, 0, ANNEX_START * 0.5)
		return local.distance_to(crossing) + point.distance_to(crossing)
	return local.distance_to(point)

func _route_limit(local: Vector3) -> float:
	var nearest := INF
	for p in windows:
		var length := _route_length(local, p)
		if length >= Wave.TUNE.minimum_distance:
			nearest = minf(nearest, length)
	return nearest + BAY_LENGTH

func begin() -> void:
	for item in pending:
		if item.has("gate"):
			item.gate.warn(false)
	pending.clear()
	if is_instance_valid(_rise):
		_rise.cancel()
	paid = 0
	issued = 0
	next = elapsed

func advance(dt: float, run: Node, alive: int) -> void:
	_sync_annexes()
	elapsed += dt
	var capacity := mini(Wave.limit(run.wave), run._quota - run.kills)
	for i in range(pending.size() - 1, -1, -1):
		var p := pending[i]
		var left: float = p.due - elapsed
		if left > 0.0:
			continue
		pending.remove_at(i)
		if p.get("kind") == &"rise":
			if alive >= capacity:
				_rise.cancel()
				continue
			if not _rise.release(run._player, elapsed):
				continue
		else:
			p.gate.warn(false)
			var distance: float = run._player.global_position.distance_to(p.inside)
			if alive >= capacity or distance < Wave.TUNE.minimum_distance:
				continue
			p.gate.break_open()
		run._spawn_infected(p)
		alive += 1
	if elapsed < next or alive + pending.size() >= capacity:
		return
	var local := Vector3.ZERO
	var limit := INF
	if not _opened.is_empty():
		local = (shop as Node3D).to_local(run._player.global_position)
		limit = _route_limit(local)
	if local.z <= ANNEX_START and is_instance_valid(_rise) and Rise.eligible(run.wave, issued):
		var hatch := _rise.reserve(run._player, elapsed)
		if not hatch.is_empty():
			_queue(hatch, run.wave)
			return
	# Start near a side entrance instead of making the player wait for
	# two walkers to cross the entire yard from the far wall.
	if run.wave == 1 and issued == 0:
		var nearest := INF
		for i in windows.size():
			var d: float = run._player.global_position.distance_to(windows[i].inside)
			if d >= Wave.TUNE.minimum_distance and d < nearest:
				nearest = d
				cursor = i
	for attempt in windows.size():
		var p: Dictionary = windows[cursor]
		cursor = (cursor + 1) % windows.size()
		if p.ready > elapsed or run._player.global_position.distance_to(p.inside) < Wave.TUNE.minimum_distance:
			continue
		if not _opened.is_empty() and _route_length(local, p) > limit:
			continue
		p.due = elapsed + Wave.TUNE.window_warning + p.gate.boards * Wave.TUNE.plank_delay
		p.ready = p.due + Wave.TUNE.window_reset
		p.gate.warn(true)
		_queue(p, run.wave)
		Sfx.survival_cue(run._player, p.inside, &"breach")
		return


func _queue(item: Dictionary, wave: int) -> void:
	item.encounter_index = issued
	pending.append(item)
	issued += 1
	next = elapsed + Wave.interval(wave)
	if issued % Wave.pack_size(wave) == 0:
		next += Wave.TUNE.pack_gap

func next_reward() -> int:
	return clampi(Wave.TUNE.repair_cap - paid, 0, Wave.TUNE.repair_points)

## Only the HUD renders interaction hints. Check live eligibility because
## an incoming wave may have reserved this gate later in the same tick.
func prompt() -> Dictionary:
	if not is_instance_valid(_active) or _active.warning or _active.locked > 0.0 or _active.boards >= Barricade.ANGLES.size():
		return {}
	return {
		"action": "REPAIR", "name": "WINDOW  %d/%d" % [_active.boards, Barricade.ANGLES.size()],
		"reward": next_reward(), "hold": clampf(_active.progress / Wave.TUNE.repair_seconds, 0.0, 1.0),
		"binding": Keybinds.prompt(&"weapon_pickup")
	}

## Repairs remain available between waves and yield to gun and shop interactions.
func repair_tick(dt: float, run: Node) -> void:
	_sync_annexes()
	if is_instance_valid(_rise):
		_rise.animate(dt)
	var player: Node3D = run._player
	var holder: Node = player.weapon_holder
	var cmd := InputSource.cmd_of(player)
	var camera := holder.rig.camera as Camera3D
	var ready: bool = cmd.live and camera != null and holder.pickup_candidate() == null
	if ready and is_instance_valid(shop) and not shop.prompt().is_empty():
		ready = false
	_active = null
	var best := -1.0
	for window in windows:
		var gate: Barricade = window.gate
		gate.animate(dt)
		if ready:
			var alignment := gate.aim(camera)
			if alignment > best:
				best = alignment
				_active = gate
	for window in windows:
		var gate: Barricade = window.gate
		var reward := next_reward()
		if gate.interact(gate == _active, cmd.held(InputCmd.B.PICKUP), dt):
			paid += reward
			run.points += reward
			run.score += reward

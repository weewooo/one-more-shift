extends InputSource
## Intermission steps in test_survival_waves. The director's clock is manual.
## Movement, line of sight, input edges, shop, machine and inventory tick live.
const Forge := preload("res://game/world/survival_forge.gd")
const Shop := preload("res://game/world/survival_shop.gd")
var player: Player
var shop: Node
var holder: WeaponHolder
var tree: SceneTree
var destination := Vector3.ZERO
var aim := Vector3.ZERO
var walking := false
var pressing := false
var previous := false
var slot := 0
var receipts: Array = []
var errors: Array = []

func sample(tick: int) -> InputCmd:
	var c := InputCmd.new()
	c.seq = tick
	var eye := player.global_position + Vector3.UP * player.locomotion.eye_height
	var dir := (aim - eye).normalized()
	c.yaw = atan2(-dir.x, -dir.z)
	c.pitch = asin(clampf(dir.y, -1.0, 1.0))
	if walking:
		var local := Basis(Vector3.UP, -c.yaw) * (destination - player.global_position)
		c.move = Vector2(local.x, local.z).limit_length()
	c.slot = slot
	slot = 0
	c.set_held(InputCmd.B.PICKUP, pressing)
	if pressing and not previous:
		c.edges = InputCmd.B.PICKUP
	previous = pressing
	return c

func _receipt(_name: String, cost: int, ok: bool, door: bool) -> void:
	receipts.append([cost, ok, door])

func _wait(seconds: float) -> void:
	for step in ceili(seconds * Engine.physics_ticks_per_second) + 1:
		await tree.physics_frame

func _walk(x: float, z: float) -> void:
	if not errors.is_empty(): return
	destination = Vector3(x, 0.0, z)
	aim = destination + Vector3.UP * player.locomotion.eye_height
	walking = true
	for tick in Engine.physics_ticks_per_second * 9:
		await tree.physics_frame
		var offset := destination - player.global_position
		offset.y = 0
		if offset.length() < 0.25:
			walking = false
			await _wait(0.13)
			return
	walking = false
	errors.append("Could not walk from %s to %s" % [player.global_position, destination])

func _face(side: int, door := false) -> void:
	if not errors.is_empty(): return
	for item: Dictionary in shop.stations():
		if item.side != side or item.door != door or (door and item.normal.z > -0.5):
			continue
		aim = item.at
		await _wait(0.12)
		var offer: Dictionary = shop.prompt()
		if offer.is_empty() or shop._focus.get("side") != side or offer.binding != Keybinds.prompt(&"weapon_pickup"):
			errors.append("Station %d not available under crosshair at %s" % [side, player.global_position])
		return
	errors.append("Station %d missing" % side)

func _hold(seconds: float, expected: Array) -> void:
	if not errors.is_empty(): return
	receipts.clear()
	pressing = true
	await _wait(seconds)
	pressing = false
	await _wait(0.05)
	if receipts != expected:
		errors.append("Station receipts %s instead of %s" % [receipts, expected])

func _swap(to: int) -> void:
	slot = to + 1
	await _wait(0.1)
	if holder.current != to:
		errors.append("Could not select weapon slot %d" % (to + 1))

func _check_gun(id: StringName, tier: int) -> void:
	var state := holder.state()
	if state.def.id != id or state != holder.states[1] or holder.survival_tier() != tier or holder.view.kiln_tier != tier:
		errors.append("Wrong equipped receiver or tier %s/%d" % [id, tier])
	if state.mag != state.mag_cap() or state.reserve != state.def.reserve_max:
		errors.append("Purchased receiver missing ammunition")

func _refit(level: int) -> void:
	await _face(Shop.FORGE)
	if not errors.is_empty(): return
	var cost := 2500 * level
	if shop.prompt().get("cooldown", 0.0) > 0.0:
		await _wait(Forge.COOLDOWN)
	if shop.prompt().get("cost") != cost:
		errors.append("Missing advertised tier %d cost" % level)
		return
	if level == 1:
		# Switching slots halfway through a paid action must cancel it.
		receipts.clear()
		pressing = true
		await _wait(Forge.HOLD_SECONDS * 0.5)
		if shop.prompt().get("hold", 0.0) <= 0.0:
			errors.append("Upgrade never entered the hold state")
		await _swap(0)
		await _wait(Forge.HOLD_SECONDS)
		pressing = false
		await _wait(0.05)
		if not receipts.is_empty() or holder.survival_tier(0) != 0 or holder.survival_tier(1) != 0:
			errors.append("Upgrade followed a weapon switch")
		await _swap(1)
	await _hold(Forge.HOLD_SECONDS + 0.12, [[cost, true, false]])
	if not errors.is_empty(): return
	_check_gun(&"pump", level)
	if shop.prompt().get("cooldown", 0.0) <= 0.0:
		errors.append("Missing machine cooldown")
	await _hold(0.2, [])
	if level == 2:
		await _wait(Forge.COOLDOWN)
		if not shop.prompt().get("maxed", false) or shop.prompt().get("cost") != 0:
			errors.append("Maximum tier still advertised a purchase")
		await _hold(Forge.HOLD_SECONDS + 0.1, [])
		await _swap(0)
		if holder.current_def().id != &"pistol" or holder.survival_tier() != 0:
			errors.append("Second slot upgrade changed starter")
		await _swap(1)
		_check_gun(&"pump", 2)

func visit(run: ArenaRun, cleared: int) -> Array:
	if run.is_physics_processing() or run.state != ArenaRun.State.TRANSITION:
		return ["Forge probe requires the manual wave clock during intermission"]
	player = run._player as Player
	holder = player.weapon_holder
	tree = run.get_tree()
	shop = run._breach.shop
	var original := player.input
	drives_look = true
	player.input = self
	shop.connect(&"purchase", _receipt)
	match cleared:
		1:
			if not shop.quote(Shop.FORGE, false).is_empty():
				errors.append("Forge accessible before unlocking Foundry")
			await _walk(-3.5, -2.15)
			await _face(0)
			await _hold(Shop.HOLD_TIME + 0.12, [[300, true, false]])
			if errors.is_empty(): _check_gun(&"smg", 0)
		2:
			await _walk(-7.0, -2.15)
			await _face(-1, true)
			await _hold(Shop.HOLD_TIME + 0.12, [[400, true, true]])
			await _walk(-6.5, 3.4)
			await _walk(-30.45, 3.4)
			await _walk(-30.45, -6.1)
			await _face(Shop.FORGE)
			await _hold(Forge.HOLD_SECONDS + 0.1, [[2500, false, false]])
			if holder.survival_tier() != 0: errors.append("Unaffordable upgrade succeeded")
		6:
			await _walk(-30.45, 3.4)
			await _walk(-6.57, 3.4)
			await _walk(-6.57, 4.55)
			await _face(-1)
			await _hold(Shop.HOLD_TIME + 0.12, [[450, true, false]])
			if errors.is_empty(): _check_gun(&"pump", 0)
		7:
			await _walk(-6.57, 3.4)
			await _walk(-30.45, 3.4)
			await _walk(-30.45, -6.1)
		8:
			await _refit(1)
		10:
			await _refit(2)
	shop.disconnect(&"purchase", _receipt)
	player.input = original
	print("FORGE after=", cleared, " held=", holder.current_def().id, " tier=", holder.survival_tier(),
			" wallet=", run.points, " score=", run.score, " errors=", errors)
	return errors

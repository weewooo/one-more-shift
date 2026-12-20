extends RefCounted

const Shop := preload("res://game/world/survival_shop.gd")

class Wallet extends Node:
	var points := 399
	func spend_points(cost: int) -> bool:
		if points < cost:
			return false
		points -= cost
		return true

class Holder extends Node:
	var current := 0
	var states := [WeaponState.new(Loadout.def_for(&"pump"), 0)]
	func _publish_ammo() -> void:
		pass
	func survival_buy(gun: WeaponDef) -> void:
		if states.size() == 1:
			states.append(WeaponState.new(gun))
			current = 1
		else:
			states[current] = WeaponState.new(gun)

func run() -> Array:
	var failures: Array = []
	ChunkMats.warm()
	var level := preload("res://game/world/survival_compound.gd").definition()
	failures.append_array(preload("res://tests/test_level_routes.gd").check_def(level))
	var scene := (load(level.scene_path) as PackedScene).instantiate() as ChunkLvl
	scene.build_static()
	if scene.stair_runs.size() != 4 or scene.survival_windows().size() != 6 or level.spawn_slots.size() < 18:
		failures.append("compound routes or horde entrances missing")
	if not scene.skipped_kits.is_empty():
		failures.append("compound dressing blocked %s" % scene.skipped_kits)
	scene.free()
	var shop := Shop.new()
	shop._paired = true
	shop._run = Wallet.new()
	shop._holder = Holder.new()
	shop.build_static()
	shop._shutter(-1)
	shop._shutter(1)
	shop._install_annex()
	shop._install_salvage()
	shop.apply_open(((1 << Shop.GATE_BITS.size()) - 1) & ~3)
	if shop.gate_mask() != 0:
		failures.append("Orphaned annex or link bits bypassed the two original shutters")
	var profiles := {}
	for side: int in Shop.GUNS:
		shop._mount(side)
		var id: StringName = Shop.GUNS[side][0]
		var mark := shop.get_node("Chalk_" + String(id)) as MeshInstance3D
		if mark == null or mark.mesh.get_surface_count() != 1 or mark.mesh.get_aabb().size.z > 0.001:
			failures.append("Missing flat chalk profile for %s" % id)
		if not Shop.PROFILES.has(id) or profiles.has(hash(Shop.PROFILES[id])):
			failures.append("Missing or repeated weapon contour for %s" % id)
		profiles[hash(Shop.PROFILES[id])] = true
	var available := {}
	for station in shop.stations():
		if station.door:
			continue
		available[station.id] = station.at
		if shop.quote(station.side, false).gun.id != station.id:
			failures.append("Station and quoted gun must agree")
		if Shop.aim_score(-station.normal * 2.0, -station.normal, station.normal) < 0:
			failures.append("Aiming from the front should select the drawing")
		if Shop.aim_score(station.normal, station.normal, station.normal) >= 0 \
				or Shop.aim_score(-station.normal, Vector3.UP, station.normal) >= 0 \
				or Shop.aim_score(-station.normal * 4.0, -station.normal, station.normal) >= 0:
			failures.append("Do not buy from behind, facing away, or out of reach")
	if not available.has_all([&"smg", &"carbine"]) or available.size() != 2:
		failures.append("Only two chalk weapons should be available before opening the wings")
	elif available.smg.z < -4 or available.carbine.z > -30:
		failures.append("Wall buys must span the entrance and far wall")
	for id in Shop.Salvage.SPECIAL:
		for side in Shop.GUNS:
			if id == Shop.GUNS[side][0]:
				failures.append("Special box equipment cannot also be a wall purchase")
	if shop._gates[-1].size() != 2 or shop._gates[1].size() != 2:
		failures.append("both sides of each bay must start closed")
	if shop.buy(-1, true) or shop._run.points != 399 or not shop.quote(-1, false).is_empty():
		failures.append("unaffordable or locked purchase")
	shop._run.points = 1000
	if not shop.buy(-1, true) or shop.buy(-1, true) or shop._run.points != 600:
		failures.append("room must charge exactly once")
	if not shop.quote(1, false).is_empty() or shop.quote(0, false).cost != 300:
		failures.append("independent room access")
	if shop.quote(Shop.CASTING, true).get("cost") != 950 or shop.buy(Shop.CASTING, true) or shop._run.points != 600:
		failures.append("Second western door must refuse a short wallet without charging")
	if not shop.quote(12, false).is_empty() or not shop.quote(Shop.LINK, true).is_empty():
		failures.append("Foundry alone does not grant Casting inventory or crossover")
	var foundry_available := false
	for station in shop.stations():
		if station.side == -1:
			if station.door:
				failures.append("Purchased entrances should no longer offer a door purchase")
			elif station.id == &"pump":
				foundry_available = true
	if not foundry_available:
		failures.append("Opening the foundry should expose its pump refill")
	var state: WeaponState = shop._holder.states[0]
	if not shop.buy(-1, false) or state.reserve != state.mag_cap() or shop._run.points != 450:
		failures.append("one magazine refill")
	state.reserve = state.def.reserve_max
	if shop.buy(-1, false) or shop._run.points != 450:
		failures.append("no charge at full reserve")
	state.reserve -= 1
	var quote := shop.quote(Shop.AMMO, false)
	if quote.count != 1 or quote.cost != 38 or not shop.buy(Shop.AMMO, false) or shop._run.points != 412:
		failures.append("one pump shell should cost 38")
	if shop.buy(Shop.AMMO, false) or state.reserve != state.def.reserve_max:
		failures.append("cannot double charge a full gun")
	if shop._gates.has(-1) or not shop._gates.has(1):
		failures.append("only the purchased room should unlock")
	_check_salvage(shop, failures)
	shop._holder.free()
	shop._run.free()
	shop.free()
	return failures

func _check_salvage(shop: Shop, failures: Array) -> void:
	const PRICE := Shop.Salvage.PRICE
	if shop.hold_step([1], true, true, 0.15) <= 0.0 or shop.hold_step([2], false, true, 0.3) != 0.0:
		failures.append("A hold cannot continue on another offer")
	if shop.hold_step([2], true, true, 0.33) != 1.0 or shop.hold_step([2], false, true, 0.4) != 0.0:
		failures.append("Each transaction needs a new press")
	shop._run.points = PRICE + 600
	if shop.buy(Shop.SALVAGE, false) or not shop.buy(1, true):
		failures.append("Salvage requires access to Security")
	var original: WeaponState = shop._holder.states[0]
	if not shop.buy(Shop.SALVAGE, false) or shop.buy(Shop.SALVAGE, false) or shop._run.points != PRICE:
		failures.append("A draw is unpaid and unavailable during delivery")
	shop._salvage.advance(1.4, shop._holder.states)
	var first := shop.quote(Shop.SALVAGE, false)
	if first.action != "CLAIM" or first.seconds != 10:
		failures.append("Expected a limited claim window")
	shop._salvage.advance(10.0, shop._holder.states)
	if shop.quote(Shop.SALVAGE, false).action != "DRAW" or shop._run.points != PRICE or shop._holder.states[0] != original:
		failures.append("Expired salvage must leave money and inventory untouched")
	shop.buy(Shop.SALVAGE, false)
	shop._salvage.advance(1.4, shop._holder.states)
	var second := shop.quote(Shop.SALVAGE, false)
	if second.gun.id == first.gun.id:
		failures.append("Avoid immediate repeats")
	shop._run.points -= 1
	if shop.buy(Shop.SALVAGE, false) or shop._holder.states.size() != 1:
		failures.append("Insufficient funds must not replace a weapon")
	shop._run.points += 1
	if not shop.buy(Shop.SALVAGE, false) or shop._run.points != 0 or shop._holder.states.size() != 2:
		failures.append("Claim should spend once and fill the second slot")
		return
	var given: WeaponState = shop._holder.states[1]
	if given.mag != given.mag_cap() or given.reserve != given.def.reserve_max or given.def.id != second.gun.id:
		failures.append("The delivered gun must match its preview and start full")
	shop._run.points = PRICE
	shop.buy(Shop.SALVAGE, false)
	shop._salvage.advance(1.4, shop._holder.states)
	var third := shop.quote(Shop.SALVAGE, false)
	if third.gun.id == given.def.id or not third.name.contains(given.def.display_name):
		failures.append("Prevent duplicates and disclose which held weapon would be replaced")
	shop._holder.states[0] = WeaponState.new(third.gun)
	if shop.buy(Shop.SALVAGE, false) or shop._run.points != PRICE:
		failures.append("An intervening wall purchase must prevent a duplicate charge")

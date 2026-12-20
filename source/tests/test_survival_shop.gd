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
	var states := [WeaponState.new(Loadout.def_for(&"pump"), 0)]
	func _publish_ammo() -> void:
		pass

func run() -> Array:
	var failures: Array = []
	ChunkMats.warm()
	var shop := Shop.new()
	shop._run = Wallet.new()
	shop._holder = Holder.new()
	shop.build_static()
	shop._shutter(-1)
	shop._shutter(1)
	if shop.buy(-1, true) or shop._run.points != 399 or not shop.quote(-1, false).is_empty():
		failures.append("unaffordable or locked purchase")
	shop._run.points = 1000
	if not shop.buy(-1, true) or shop.buy(-1, true) or shop._run.points != 600:
		failures.append("room must charge exactly once")
	if not shop.quote(1, false).is_empty() or shop.quote(0, false).cost != 300:
		failures.append("independent room access")
	var state: WeaponState = shop._holder.states[0]
	if not shop.buy(-1, false) or state.reserve != state.mag_cap() or shop._run.points != 450:
		failures.append("one magazine refill")
	state.reserve = state.def.reserve_max
	if shop.buy(-1, false) or shop._run.points != 450:
		failures.append("no charge at full reserve")
	shop._holder.free()
	shop._run.free()
	shop.free()
	return failures

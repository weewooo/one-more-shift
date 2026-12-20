extends RefCounted

const Shop := preload("res://game/world/survival_shop.gd")
const Forge := preload("res://game/world/survival_forge.gd")
const Kiln := preload("res://game/weapons/kiln_arsenal.gd")

class Wallet extends Node:
	var points := 7500
	var closed := false
	func spend_points(cost: int) -> bool:
		if closed or cost <= 0 or points < cost:
			return false
		points -= cost
		return true

class Holder extends Node:
	var current := 0
	var blocked := false
	var reject := false
	var states: Array[WeaponState] = [WeaponState.new(Kiln.stock(&"pistol")), WeaponState.new(Kiln.stock(&"smg"))]

	func survival_tier() -> int:
		return Kiln.tier(states[current].def)

	func survival_upgrade_quote() -> Dictionary:
		return {} if blocked else Kiln.quote(states[current].def, current)

	func survival_upgrade(expected: Dictionary) -> bool:
		return not reject and expected == survival_upgrade_quote() and Kiln.install(states[current], Kiln.upgrade(states[current].def))

func run() -> Array:
	var failures: Array = []
	var shop := Shop.new()
	var wallet := Wallet.new()
	var holder := Holder.new()
	shop._run = wallet
	shop._holder = holder
	shop._gates[-1] = []
	if not shop.quote(Shop.FORGE, false).is_empty() or shop.buy(Shop.FORGE, false):
		failures.append("Foundry upgrade accessible before the shutter opened")
	# Opening applies the persistent gate bit as well as removing the panels.
	# The wallet here is reserved for the two refits, not the room purchase.
	if not shop.open_gate(-1):
		failures.append("Foundry did not unlock for the forge fixture")
	var forge := shop._forge
	var first := shop.quote(Shop.FORGE, false)
	if first.is_empty():
		failures.append("Unlocked Foundry did not quote the starting pistol")
		holder.free()
		wallet.free()
		shop.free()
		return failures
	if first.cost != 2500 or first.tier != 1 or not first.name.contains("Gale P9") or shop.buy(Shop.FORGE, false):
		failures.append("Pistol upgrade must be clearly quoted and require a hold")
	var hold := Forge.HOLD_SECONDS
	var start := forge.interact(holder, wallet, first, true, true, hold * 0.6)
	forge.cancel() # line of sight or range lost
	forge.interact(holder, wallet, first, false, true, hold)
	if start != &"forge_start" or wallet.points != 7500 or holder.survival_tier() != 0:
		failures.append("Lost sight must cancel without consuming points")
	forge.interact(holder, wallet, first, true, true, hold * 0.8)
	holder.current = 1
	forge.interact(holder, wallet, forge.offer(holder), false, true, hold)
	holder.current = 0
	if wallet.points != 7500 or holder.survival_tier() != 0:
		failures.append("Switching weapons must invalidate the hold")
	holder.blocked = true
	if not forge.offer(holder).is_empty():
		failures.append("Throw interruption was shown as a completed tier")
	holder.blocked = false
	wallet.points = 2499
	if forge.interact(holder, wallet, first, true, true, hold) != &"forge_denied" or wallet.points != 2499:
		failures.append("Insufficient funds should leave the weapon untouched")
	wallet.points = 7500
	wallet.closed = true
	forge.interact(holder, wallet, first, true, true, hold)
	wallet.closed = false
	holder.reject = true
	forge.interact(holder, wallet, first, true, true, hold)
	holder.reject = false
	if wallet.points != 7500 or holder.survival_tier() != 0 or forge.cooldown > 0.0:
		failures.append("Rejected upgrade changed money, tier or cooldown")
	forge.interact(holder, wallet, first, true, true, hold * 0.5)
	if forge.interact(holder, wallet, first, false, true, hold * 0.5) != &"forge_claim":
		failures.append("Valid uninterrupted hold did not complete")
	var second := forge.offer(holder)
	if wallet.points != 5000 or second.cost != 5000 or second.tier != 2 or second.cooldown <= 0.0:
		failures.append("First tier did not refresh the quote and cooldown")
	forge.interact(holder, wallet, second, true, true, hold)
	if not forge.advance(Forge.COOLDOWN) or forge.advance(1.0):
		failures.append("Forge should rearm exactly once")
	forge.interact(holder, wallet, forge.offer(holder), false, true, hold)
	if wallet.points != 5000 or holder.survival_tier() != 1:
		failures.append("Held input or cooldown purchased tier two")
	forge.interact(holder, wallet, forge.offer(holder), true, true, hold)
	var capped := forge.offer(holder)
	if not capped.maxed or capped.cost != 0 or wallet.points != 0 or Kiln.tier(holder.states[1].def) != 0:
		failures.append("Cap, total spend or inactive weapon tier incorrect")
	_specials(shop, holder, failures)
	holder.free()
	wallet.free()
	shop.free()
	return failures

func _specials(shop: Shop, holder: Holder, failures: Array) -> void:
	var crate := Shop.Salvage.new()
	for side in [8, 9]:
		if Shop.GUNS.has(side) or not shop.quote(side, false).is_empty():
			failures.append("Retired special weapon wall stations must not sell items")
	for special: StringName in [&"kiln_arc", &"kiln_scatter"]:
		if special not in Shop.Salvage.SPECIAL or special not in Shop.Salvage.POOL:
			failures.append("Missing weapon box exclusive " + str(special))
			continue
		var occupied: Array = []
		for id: StringName in Shop.Salvage.POOL:
			if id != special:
				occupied.append(WeaponState.new(Kiln.stock(id)))
		if crate.draw(occupied, 1449) or not crate.draw(occupied, 1450):
			failures.append("Salvage must filter offers using funds and inventory")
			continue
		crate.advance(Shop.Salvage.DRAW_TIME, holder.states)
		var claim := crate.offer(holder)
		if claim.cost != 1450 or claim.gun.id != special or claim.action != "CLAIM":
			failures.append("Salvage must quote the selected special before payment")
		crate.clear_offer()
	crate.free()

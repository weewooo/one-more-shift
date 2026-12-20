extends RefCounted
## The shop owns proximity, sight and input. This station owns one reservation
## of the exact equipped weapon, with no inventory or points held in escrow.

const TARGET := Vector3(-32.25, 1.3, -6.1)
const Kiln := preload("res://game/weapons/kiln_arsenal.gd")
const HOLD_SECONDS := 1.15
const COOLDOWN := 3.0
var cooldown := 0.0
var elapsed := 0.0
var _key: Array = []
var machine: Node
var _displayed: WeaponDef

func offer(holder: Node) -> Dictionary:
	if holder.states.is_empty():
		return {}
	var state: WeaponState = holder.states[holder.current]
	var upgrade: Dictionary = holder.survival_upgrade_quote()
	var maxed: bool = holder.survival_tier() >= Kiln.COST.size() - 1
	if upgrade.is_empty() and not maxed:
		return {} # transient throw lock, no valid upgrade
	var tier := int(holder.survival_tier()) if maxed else int(upgrade.tier)
	return {"action": "OVERCLOCK", "name": "%s · TIER %d" % [state.def.display_name, tier],
		"tier": tier, "slot": holder.current, "gun": state.def, "cost": int(upgrade.get("cost", 0)),
		"maxed": maxed, "cooldown": cooldown}

func advance(dt: float) -> bool:
	var cooling := cooldown > 0.0
	cooldown = maxf(0.0, cooldown - dt)
	return cooling and cooldown == 0.0

func cancel() -> void:
	if not _key.is_empty() and is_instance_valid(machine):
		machine.cancel()
	_key.clear()
	elapsed = 0.0

## Return a single event per transition. The HUD reads progress from elapsed.
func interact(holder: Node, wallet: Node, quote: Dictionary, pressed: bool, held: bool, dt: float) -> StringName:
	if not quote.is_empty() and quote.gun != _displayed:
		cancel()
		_displayed = quote.gun
		if is_instance_valid(machine):
			machine.set_tier(holder.survival_tier())
	if not held or cooldown > 0.0 or quote.is_empty() or quote.maxed or quote.cost <= 0:
		cancel()
		return &""
	var key := [holder.current, holder.states[holder.current], quote.gun, quote.tier, quote.cost]
	if pressed:
		cancel()
		if wallet.points < quote.cost:
			return &"forge_denied"
		_key = key
		if is_instance_valid(machine):
			machine.activate(quote.gun, quote.tier, HOLD_SECONDS)
	if _key != key:
		cancel()
		return &""
	elapsed += dt
	if elapsed < HOLD_SECONDS:
		return &"forge_start" if pressed else &""
	# Revalidate immediately before payment. A replaced slot, changed tier or
	# closed run must never be able to consume the original confirmation.
	var current: Dictionary = holder.survival_upgrade_quote()
	if current.is_empty() or current.slot != quote.slot or current.gun != quote.gun \
			or current.tier != quote.tier or current.cost != quote.cost or not wallet.spend_points(quote.cost):
		cancel()
		return &"forge_denied"
	if not holder.survival_upgrade(current):
		# ArenaRun.spend_points only changes the wallet. Roll that change back
		# synchronously if the weapon owner rejects the operation.
		wallet.points += quote.cost
		cancel()
		return &"forge_denied"
	_key.clear()
	elapsed = 0.0
	cooldown = COOLDOWN
	_displayed = holder.states[holder.current].def
	if is_instance_valid(machine):
		machine.set_tier(quote.tier)
	return &"forge_claim"

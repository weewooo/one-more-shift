extends WeaponHolder
## Weapons of a player who sits at the other PC. That PC owns them: it shoots, reloads and counts. This copy only knows
## what he carries, so that shops, drops and rules can ask, and passes on what they give him.

var give := Callable()          ## func(method: StringName, args: Array)
var gear: Array = []            ## [[id, parts, tier, mag, reserve], ...] as his PC reported it

func _ready() -> void:
	super._ready()
	set_process(false)
	set_physics_process(false)
	set_process_unhandled_input(false)
	visible = false

func _announce() -> void:
	pass

func _publish_ammo() -> void:
	pass

func _hand_over(method: StringName, args: Array) -> void:
	if give.is_valid():
		give.call(method, args)

## True when he carries something else than before.
func take_report(list: Array, slot: int) -> bool:
	var changed := list.size() != gear.size()
	for i in list.size():
		if not list[i] is Array or list[i].size() < 5:
			return false
		changed = changed or list[i].slice(0, 3) != gear[i].slice(0, 3)
	gear = list
	if changed:
		defs.clear()
		states.clear()
		for row: Array in list:
			var d := NetInfo.def_of(StringName(row[0]), row[1], int(row[2]))
			if d == null:
				continue
			defs.append(d)
			states.append(WeaponState.new(d))
			_reward_carry.append(0.0)
	for i in mini(states.size(), list.size()):
		states[i].mag = int(list[i][3])
		states[i].reserve = int(list[i][4])
	current = clampi(slot, 0, maxi(0, states.size() - 1))
	return changed

static func report_of(holder: WeaponHolder) -> Array:
	var out: Array = []
	for i in holder.states.size():
		var s := holder.states[i]
		out.append([String(s.def.id), Array(Attachments.ids_of(s.def)), Kiln.tier(s.def), s.mag, s.reserve])
	return out

# --- gifts travel to his PC ---

func add_ammo(mags: float, scale_drop := true) -> bool:
	if AmmoDrop.give(states, mags):
		_hand_over(&"add_ammo", [mags, scale_drop])
		return true
	return false

func reward_points(_points: float) -> int:
	return 0                    # his own PC scores his skill shots

func grant_max_ammo() -> void:
	super.grant_max_ammo()
	_hand_over(&"grant_max_ammo", [])

func survival_buy(gun: WeaponDef) -> void:
	if gun == null:
		return
	var d := Kiln.stock(gun.id)
	if d == null or defs.any(func(o: WeaponDef) -> bool: return o.id == d.id):
		return
	var fresh := WeaponState.new(d)
	fresh.mag = fresh.mag_cap()
	if defs.size() < 2:
		defs.append(d)
		states.append(fresh)
		current = 1
	else:
		defs[current] = d
		states[current] = fresh
	gear = report_of(self)
	_hand_over(&"survival_buy", [gun.id])

func survival_upgrade_quote() -> Dictionary:
	return Kiln.quote(current_def(), current) if not states.is_empty() else {}

func survival_upgrade(_expected: Dictionary = {}) -> bool:
	var offer := survival_upgrade_quote()
	if offer.is_empty():
		return false
	defs[current] = Kiln.upgrade(current_def())
	states[current] = WeaponState.new(defs[current])
	gear = report_of(self)
	_hand_over(&"survival_upgrade", [])
	return true

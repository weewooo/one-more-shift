extends RefCounted
## Numbers of the Push mode (docs/MODES.md, Push). Pure functions of hall and seed, no nodes.

const PushRoute := preload("res://game/world/gen/push_route.gd")

# --- pressure -------------------------------------------------------------------------------------------------------
const HUNT_FIRST := 45.0      ## s in hall 1 until the first hunters
const HUNT_STEP := 1.5        ## s earlier per hall
const HUNT_MIN := 20.0
const HUNT_AGAIN := 15.0      ## s between the following groups in the same hall
const HUNT_GROUP := 3
const HUNT_ALIVE := 6         ## more would only queue up in the door
const HUNT_WARN := 8.0        ## s of countdown before the first group
const HUNTERS: Array[StringName] = [&"rusher", &"flanker", &"shotgunner"]

static func hunt_delay(hall: int) -> float:
	return maxf(HUNT_MIN, HUNT_FIRST - HUNT_STEP * (maxi(hall, 1) - 1))

# --- fights ---------------------------------------------------------------------------------------------------------
const MAX_WANT := 9
const BOUNTY := 400           ## elite target, times the sector (at most 5)

## Enemies in a hall: more with every sector and towards its end. `density` is the difficulty setting.
static func count(hall: int, density := 1.0) -> int:
	var sector := PushRoute.sector_of(hall)
	var step := (maxi(hall, 1) - 1) % PushRoute.PER_SECTOR
	var n := 3 + mini(sector, 4) + (step + 1) / 2
	if PushRoute.is_elite(hall):
		n += 1
	return clampi(roundi(mini(n, MAX_WANT) * density), 2, MAX_WANT)

## Same shape as EncounterPlan.plan(), so the encounter code can use either.
static func plan(seed_: int, hall: int, density := 1.0, recovery := false) -> Dictionary:
	var sector := PushRoute.sector_of(hall)
	var elite := PushRoute.is_elite(hall)
	var opens := (hall - 1) % PushRoute.PER_SECTOR == 0        # the first hall of a sector shows its new enemy
	var want := count(hall, density)
	if recovery and not elite and want > 4:
		want -= 1
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_, hall, 50923])
	var kinds: Array[StringName] = []
	if elite:
		kinds.append(&"brute")
	if sector >= 2:
		kinds.append(&"shield")
		if want >= 7 or (sector == 2 and opens):
			kinds.append(&"shield")
	if sector >= 3 and (elite or opens or r.randf() < 0.6):
		kinds.append(&"heavy")
	if sector >= 4 and (opens or elite or r.randf() < 0.7):
		kinds.append(&"marksman")
	while kinds.size() > want - 2:
		kinds.pop_back()
	var specials := kinds.size()
	while kinds.size() < want:
		kinds.append(_common(r, hall, sector))
	# Two guns of different calibres in every group: somebody always carries what the player needs next.
	var first := kinds[specials]
	if kinds.slice(specials).all(func(k: StringName) -> bool: return k == first):
		kinds[want - 1] = &"shotgunner" if first == &"rifleman" else &"rifleman"
	kinds.reverse()                                    # commons first, specials arrive last and stand deeper
	var compact := kinds.find(&"rifleman") if kinds.count(&"rifleman") > 1 or r.randf() < 0.4 else -1
	return {"hall": hall, "tier": mini(sector - 1, 2), "want": want, "kinds": kinds, "compact_slot": compact,
		"hot": elite, "bounty_slot": want - 1 if elite else -1, "bounty_points": BOUNTY * mini(sector, 5) if elite else 0}

static func _common(r: RandomNumberGenerator, hall: int, sector: int) -> StringName:
	var w: Array = [[&"rifleman", 46], [&"shotgunner", 26]]
	if hall >= 2:
		w.append([&"rusher", 18])
	if sector >= 2:
		w.append([&"flanker", 20])
		w.append([&"grenadier", 8])
	var total := 0
	for e: Array in w:
		total += int(e[1])
	var roll := r.randi() % total
	for e: Array in w:
		roll -= int(e[1])
		if roll < 0:
			return e[0]
	return &"rifleman"

# --- sectors --------------------------------------------------------------------------------------------------------
## What a sector adds, for the banner at its first door.
static func news(sector: int) -> String:
	match sector:
		1: return "Keep moving. Hunters follow if you wait."
		2: return "New: shield bearers. Kick them or rip the shield."
		3: return "New: heavies. The machines hurt you too."
		4: return "New: snipers, and one hall without light."
	return "More of everything."

const LIVE_MACHINES_FROM := 3
const MACHINE_DAMAGE := 14.0
const MACHINE_GAP := 0.7      ## s between two hits by the same kind of danger

# --- locker ---------------------------------------------------------------------------------------------------------
const OFFERS: Array[StringName] = [&"ar", &"smg", &"pump", &"carbine", &"dmr", &"lmg", &"sniper", &"revolver"]

## Two different guns the player does not carry. The seed decides, so a Daily offers the same to the same loadout.
static func offers(seed_: int, sector: int, carried: Array) -> Array[StringName]:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_, sector, 77003])
	var list: Array[StringName] = OFFERS.duplicate()
	for i in range(list.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var tmp := list[i]
		list[i] = list[j]
		list[j] = tmp
	var out: Array[StringName] = []
	for id in list:
		if not carried.has(id) and out.size() < 2:
			out.append(id)
	return out

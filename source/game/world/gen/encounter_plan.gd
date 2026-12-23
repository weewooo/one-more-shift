class_name EncounterPlan
extends RefCounted
## Endless escalation (GP-LOOP-C). Pure, static and deterministic: the same (seed, chunk index, depth) always yields the same
## chunk plan on every machine (DailySeed safe). No node access, no global randomness. Hall = depth_per_room consecutive chunks.
## Tiers: 0 easy (hall 1-3), 1 mixed (hall 4-8), 2 advanced (hall 9+, two heavies in the key room at standard density).

const TIER_MIXED_FROM := 4
const TIER_DENSE_FROM := 9
const MAX_WANT := 4              ## combined cap across a fork, including bounty rooms and custom density
const HOT_FIRST_HALL := 3        ## no hot hall before this
const HOT_CHANCE := 0.18         ## per hall after HOT_FIRST_HALL
const BOUNTY_BASE := 250         ## bounty bonus = BOUNTY_BASE * (tier + 1)

static func hall_for(depth: int, per_hall: int) -> int:
	return 1 + maxi(depth, 0) / maxi(per_hall, 1)

static func tier_for(hall: int) -> int:
	if hall >= TIER_DENSE_FROM:
		return 2
	if hall >= TIER_MIXED_FROM:
		return 1
	return 0

## Deterministic: is this hall a hot hall (one bounty target in its key chunk)?
static func is_hot(seed_: int, hall: int) -> bool:
	if hall < HOT_FIRST_HALL:
		return false
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_, hall, 7919])
	return r.randf() < HOT_CHANCE

## The gun behind a bonus shutter while guns are the ammunition.
static func cache_gun(seed_: int, idx: int) -> StringName:
	var guns: Array[StringName] = [&"ar", &"smg", &"pump", &"carbine", &"dmr", &"lmg", &"sniper"]
	return guns[posmod(hash([seed_, idx, 6121]), guns.size())]

## The chunk (depth offset inside the hall) that carries the hall's peak encounter / the bounty target.
static func is_key_chunk(depth: int, per_hall: int) -> bool:
	return depth % maxi(per_hall, 1) == maxi(per_hall, 1) / 2

## Only standard, offline Endless can ease a future group. Fixed rules and
## explicit difficulty presets/custom settings take precedence over pacing.
static func adaptive_allowed(daily: bool, training: bool, online: bool, preset: int) -> bool:
	return not daily and not training and not online and preset == 1

static func needs_recovery(hp_fraction: float, ammo_fraction: float, peak: bool) -> bool:
	if not (hp_fraction > 0.0 and hp_fraction <= 1.0 and ammo_fraction >= 0.0 and ammo_fraction <= 1.0):
		return false
	return hp_fraction <= 0.35 or ammo_fraction <= 0.15 or peak

## Returns {hall, tier, want, kinds: Array[StringName], compact_slot (-1 none), hot, bounty_slot (-1 none), bounty_points}.
static func plan(seed_: int, idx: int, depth: int, per_hall: int, lane := "", density := 1.0, recovery := false) -> Dictionary:
	var hall := hall_for(depth, per_hall)
	var tier := tier_for(hall)
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_, depth if lane != "" else idx, 104729])
	var key := is_key_chunk(depth, per_hall)
	var hot := key and is_hot(seed_, hall)
	# A rush through the first threshold should already meet a crossfire.
	# Scale the specialists and peaked encounters before the number of bodies.
	var want := 3
	match tier:
		0:
			if not key and depth > 2 and depth % 3 == 2:
				want = 2
		1:
			want += int(key)
		_:
			want = 4 if key or depth % 2 == 0 else 3
	want = clampi(roundi(want * density), 1, MAX_WANT)
	# At most one lighter encounter in two. Preserve the seeded peaks and
	# bounty targets. Apply once to the whole group before allocating lanes.
	if recovery and not key and depth % 2 == 0:
		want = maxi(1, want - 1)
	var heavies := 0
	if tier == 2:
		heavies = 2 if key else int(r.randf() < 0.3)
	elif tier == 1 and hall >= 7 and key:
		heavies = 1
	# Split the common quota after density scaling, so easy modes never produce an all-heavy team.
	heavies = mini(heavies, want / 2)
	var first := "A" if depth % 2 == 0 else "B"
	if lane != "":
		want = (want + int(lane == first)) / 2
		heavies = (heavies + int(lane == first)) / 2
		r.seed = hash([seed_, idx, lane])
	var kinds: Array[StringName] = []
	for i in want:
		kinds.append(_pick(r, hall, tier))
	# Guarantee the heavies (replace the tail so the opening contact stays light), at most `heavies` of them.
	var placed := 0
	for i in range(want - 1, -1, -1):
		if kinds[i] == &"heavy":
			if placed >= heavies:
				kinds[i] = &"rifleman"
			else:
				placed += 1
	var i2 := want - 1
	while placed < heavies and i2 >= 0:
		if kinds[i2] != &"heavy":
			kinds[i2] = &"heavy"
			placed += 1
		i2 -= 2
	var marks := 0
	for i3 in want:
		if kinds[i3] == &"marksman":
			marks += 1
			if marks > 1 or (lane != "" and lane != first) or posmod(seed_ + depth, 2) != 0:
				kinds[i3] = &"rifleman"      # never on both branches or consecutive depths
	var bounty_slot := -1
	var points := 0
	if hot and (lane == "" or lane == first):
		bounty_slot = want - 1
		if kinds[bounty_slot] == &"rifleman":
			kinds[bounty_slot] = &"shotgunner"
		points = BOUNTY_BASE * (tier + 1)
	var compact_slot := _mix_weapons(kinds, hall, seed_, depth, lane, first)
	# Substitute a rifleman on one branch only. Reserve the opening halls and sniper teams.
	if tier > 0 and (lane == "" or lane == first) and not kinds.has(&"marksman") and posmod(seed_ + depth, 3) == 1:
		var guard := kinds.rfind(&"rifleman")
		if guard >= 0:
			kinds[guard] = &"sentinel"
			if compact_slot == guard:
				compact_slot = -1
	_add_hook_targets(kinds, hall, tier, posmod(seed_ + depth, 4), key and not hot, lane == "" or lane == first)
	return {"hall": hall, "tier": tier, "want": want, "kinds": kinds, "compact_slot": compact_slot,
		"hot": hot, "bounty_slot": bounty_slot, "bounty_points": points}

## Enemies that ask for the hook (docs/ENEMY_HOOK_TARGETS.md): from the mixed tier on one shield bearer in every fourth
## group, a brute instead of a heavy in key rooms of the later halls. One of them per group, never with fewer than three.
static func _add_hook_targets(kinds: Array[StringName], hall: int, tier: int, turn: int, key: bool, main: bool) -> void:
	if tier < 1 or not main or kinds.size() < 3:
		return
	if key and hall >= 7 and turn % 2 == 0:
		var big := kinds.find(&"heavy")
		if big >= 0:
			kinds[big] = &"brute"
			return
	if turn == 2:
		for role: StringName in [&"rusher", &"flanker", &"rifleman"]:
			var slot := kinds.rfind(role)
			if slot > 0:
				kinds[slot] = &"shield"
				return

## Keep the opening pair varied across both forks and successive rooms. A short
## carbine is still a regular rifleman, without the flanker AI or a new spawn.
static func _mix_weapons(kinds: Array[StringName], hall: int, seed_: int, depth: int, lane: String, first: String) -> int:
	var phase := posmod(seed_ + depth, 3)
	if hall == 1:
		var compact := -1
		var second := int(lane != "" and lane != first)
		for slot in mini(kinds.size(), 2):
			var side := (slot + second) % 2
			kinds[slot] = &"shotgunner" if side == 1 and phase != 0 else &"rifleman"
			if (phase == 0 and side == 1) or (phase == 2 and side == 0):
				compact = slot
		return compact
	if kinds.size() >= 2 and kinds.count(kinds[0]) == kinds.size() and kinds[0] != &"heavy":
		kinds[0] = &"shotgunner" if kinds[0] == &"rifleman" else &"rifleman"
	var rifle := kinds.find(&"rifleman")
	if rifle < 0 or kinds.has(&"flanker"):
		return -1
	# Separate a regular rifleman from the support rifles in the same team.
	var rifles := kinds.count(&"rifleman") + kinds.count(&"grenadier") + kinds.count(&"heavy")
	return rifle if rifles > 1 or phase == 2 else -1

static func _pick(r: RandomNumberGenerator, hall: int, tier: int) -> StringName:
	var w: Array = []      # [kind, weight]
	match tier:
		0:
			w = [[&"rifleman", 70 if hall == 1 else 52], [&"shotgunner", 30 if hall == 1 else 28]]
			if hall >= 2:
				w.append([&"rusher", 20])
		1:
			w = [[&"rifleman", 28], [&"shotgunner", 20], [&"rusher", 16], [&"flanker", 20]]
			if hall >= 5:
				w.append([&"grenadier", 8])
			if hall >= 6:
				w.append([&"marksman", 12])
			if hall >= 7:
				w.append([&"heavy", 8])
		_:
			w = [[&"rifleman", 16], [&"shotgunner", 14], [&"rusher", 12], [&"flanker", 16], [&"grenadier", 8], [&"marksman", 12], [&"heavy", 10]]
	var total := 0
	for e in w:
		total += int(e[1])
	var roll := r.randi() % total
	for e in w:
		roll -= int(e[1])
		if roll < 0:
			return e[0]
	return &"rifleman"

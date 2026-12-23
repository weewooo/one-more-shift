extends RefCounted
## The one ammunition rule set of Push and Roaming (docs/MODES.md, Ammunition). Guns are the ammunition: no crates, no
## rounds for skillshots. A dropped gun holds 40 to 100 % of a magazine. Walking over a type you carry takes the rounds,
## holding the pickup key swaps. The standard pistol is a fixed third slot that never runs out.
## Endless.tscn switches the rules on for its own lifetime. Arena, Zombie, Training and the lone co-op halls never do.

const META := &"scarce_ammo"
const SIDEARM := &"pistol"
const START_MAGS := 2
const CAP_MAGS := 3
const HEAVY_CAP := {&"sniper": 2, &"lmg": 2, &"pump": 2}
const LOAD_MIN := 0.4
const LOAD_MAX := 1.0
const SWAP_HOLD := 0.25      ## s the pickup key is held for a swap
const TAKE_RADIUS := 1.6     ## m around the feet that collects rounds of a carried type
const DROP_SECONDS := 45.0   ## a gun outlives the body it came from

static func begin(tree: SceneTree) -> void:
	tree.set_meta(META, true)

static func end(tree: SceneTree) -> void:
	if tree.has_meta(META):
		tree.remove_meta(META)

static func active(tree: SceneTree) -> bool:
	return tree != null and tree.has_meta(META)

static func cap_mags(id: StringName) -> int:
	return HEAVY_CAP.get(id, CAP_MAGS)

static func cap(def: WeaponDef) -> int:
	return def.mag_size * cap_mags(def.id)

## Fits a holder's own copy of a gun to the shared cap.
static func limit(def: WeaponDef) -> WeaponDef:
	def.reserve_max = cap(def)
	return def

static func start_reserve(def: WeaponDef) -> int:
	return def.mag_size * mini(START_MAGS, cap_mags(def.id))

## Rounds left in an enemy's gun. `roll` is 0..1.
static func rounds_in(def: WeaponDef, roll: float) -> int:
	return clampi(roundi(def.mag_size * lerpf(LOAD_MIN, LOAD_MAX, clampf(roll, 0.0, 1.0))), 1, def.mag_size)

static func room_for(s: WeaponState) -> int:
	return 0 if s.endless else maxi(0, s.def.reserve_max - s.reserve)

## Moves up to `rounds` into the reserve of the carried gun of that type. Returns the rounds taken.
static func take(states: Array[WeaponState], id: StringName, rounds: int) -> int:
	for s in states:
		if s.def.id == id:
			var n := mini(rounds, room_for(s))
			s.reserve += n
			return n
	return 0

static func carries(states: Array[WeaponState], id: StringName) -> bool:
	return states.any(func(s: WeaponState) -> bool: return s.def.id == id)

## The slot a swap replaces: the gun in hand, or the emptier of the two when the pistol is out.
static func swap_slot(states: Array[WeaponState], current: int) -> int:
	if not states[current].endless:
		return current
	var best := -1
	var least := INF
	for i in states.size():
		if states[i].endless:
			continue
		var fill := float(states[i].mag + states[i].reserve) / states[i].mag_cap()
		if fill < least:
			least = fill
			best = i
	return best

static func dry(s: WeaponState) -> bool:
	return not s.endless and s.mag + s.reserve == 0

static func sidearm_slot(states: Array[WeaponState]) -> int:
	for i in states.size():
		if states[i].endless:
			return i
	return -1

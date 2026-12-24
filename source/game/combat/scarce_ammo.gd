extends RefCounted
## The one ammunition rule set of Push and Roaming (docs/MODES.md, Ammunition). Guns are the ammunition: no crates, no
## rounds for skillshots. A dropped gun holds 15 to 30 % of a full reserve. Walking over a type you carry takes the rounds,
## holding the pickup key swaps. The standard pistol is a fixed third slot that never runs out.
## Endless.tscn switches the rules on for its own lifetime. Arena, Zombie, Training and the lone co-op halls never do.

const META := &"scarce_ammo"
const SIDEARM := &"pistol"
## Most rounds in reserve. Counted in damage, not in magazines: that way a gun with two shells lasts about as long as one with
## thirty rounds (tests/sim_push_ammo.gd). Start and drops are shares of it.
const CAP := {&"ar": 270, &"smg": 310, &"midge": 600, &"carbine": 220, &"lmg": 310, &"dmr": 110, &"sniper": 60, &"revolver": 96, &"ridgeback": 84,
	&"pump": 52, &"splitter": 100}
const START_SHARE := 0.75
const LOAD_MIN := 0.15
const LOAD_MAX := 0.3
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

static func cap(def: WeaponDef) -> int:
	return CAP.get(def.id, def.reserve_max)

## Fits a holder's own copy of a gun to the shared cap.
static func limit(def: WeaponDef) -> WeaponDef:
	def.reserve_max = cap(def)
	return def

static func start_reserve(def: WeaponDef) -> int:
	return roundi(cap(def) * START_SHARE)

## Rounds an enemy leaves behind, in his gun and on him. `roll` is 0..1.
static func rounds_in(def: WeaponDef, roll: float) -> int:
	return maxi(1, roundi(cap(def) * lerpf(LOAD_MIN, LOAD_MAX, clampf(roll, 0.0, 1.0))))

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
		var fill := float(states[i].mag + states[i].reserve) / (states[i].def.mag_size + states[i].def.reserve_max)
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

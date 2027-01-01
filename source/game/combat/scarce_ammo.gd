extends RefCounted
## The one ammunition rule set of Push and Roaming (docs/MODES.md, Ammunition). Guns are the ammunition: no crates, no
## rounds for skillshots. A dropped gun holds 15 to 30 % of a full reserve. Walking over a type you carry takes the rounds,
## holding the pickup key swaps. In Push the player has his two guns and nothing else. Roaming and own routes still add the
## standard pistol as a third slot that never runs out.
## Endless.tscn switches the rules on for its own lifetime. Arena, Zombie, Training and the lone co-op halls never do.

const META := &"scarce_ammo"
const SIDEARM := &"pistol"
## Most rounds in reserve. Counted in damage, not in magazines: that way a gun with two shells lasts about as long as one with
## thirty rounds (tests/sim_push_ammo.gd). Start and drops are shares of it. The five automatics hold 7 % less since their body hits
## do 20 % more (WeaponDef.body_multiplier).
const CAP := {&"ar": 250, &"smg": 308, &"midge": 806, &"carbine": 219, &"lmg": 287, &"dmr": 110, &"sniper": 60, &"revolver": 118, &"ridgeback": 90,
	&"pump": 52, &"splitter": 135}
const START_SHARE := 0.75
const LOAD_MIN := 0.15
const LOAD_MAX := 0.3
const PAIR_SHARE := 0.52      ## Push for two: half the enemies each, so guns on the floor and at the start hold this much of it
const SWAP_HOLD := 0.25      ## s the pickup key is held for a swap
const TAKE_RADIUS := 1.6     ## m around the feet that collects rounds of a carried type
const DROP_SECONDS := 45.0   ## a gun outlives the body it came from
const GUNS := &"weapon_drop" ## group of the guns on the floor
const KEEP := 1.5            ## m another gun must be nearer before nearest_gun() changes its mind

static func begin(tree: SceneTree, sidearm: bool) -> void:
	tree.set_meta(META, sidearm)

static func end(tree: SceneTree) -> void:
	if tree.has_meta(META):
		tree.remove_meta(META)

static func active(tree: SceneTree) -> bool:
	return tree != null and tree.has_meta(META)

static func has_sidearm(tree: SceneTree) -> bool:
	return active(tree) and bool(tree.get_meta(META))

static func cap(def: WeaponDef) -> int:
	return CAP.get(def.id, def.reserve_max)

## Fits a holder's own copy of a gun to the shared cap.
static func limit(def: WeaponDef) -> WeaponDef:
	def.reserve_max = cap(def)
	return def

static func team(pair: bool) -> float:
	return PAIR_SHARE if pair else 1.0

## Two players in Push. Roaming keeps its numbers.
static func paired(tree: SceneTree) -> bool:
	return NetShare.online() and active(tree) and not has_sidearm(tree)

static func start_reserve(def: WeaponDef, pair := false) -> int:
	return roundi(cap(def) * START_SHARE * team(pair))

## Rounds an enemy leaves behind, in his gun and on him. `roll` is 0..1.
static func rounds_in(def: WeaponDef, roll: float, pair := false) -> int:
	return maxi(1, roundi(cap(def) * lerpf(LOAD_MIN, LOAD_MAX, clampf(roll, 0.0, 1.0)) * team(pair)))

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

## The slot a swap replaces: with two guns only an empty one goes first, else the gun in hand. While the pistol is out it is
## the emptier of the other two.
static func swap_slot(states: Array[WeaponState], current: int) -> int:
	if not states[current].endless:
		if sidearm_slot(states) < 0 and not dry(states[current]):
			for i in states.size():
				if dry(states[i]):
					return i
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

## The gun with rounds that is closest on foot, or null. `last` is the answer from before: it stays until another one is clearly nearer.
static func nearest_gun(who: Player, last: Node3D = null, far := 60.0) -> Node3D:
	var from := who.global_position
	var states: Array[WeaponState] = who.weapon_holder.states
	var list: Array = []
	for g in who.get_tree().get_nodes_in_group(GUNS):
		if g.get("weapon") != null and int(g.get("rounds")) > 0 and not g.is_queued_for_deletion() \
				and not (g.get("display") and carries(states, g.weapon.id)):      # a locker never hands out what he has
			list.append([from.distance_to(g.to_global(g.center)), g])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var map := who.get_world_3d().navigation_map
	var ready := NavigationServer3D.map_get_iteration_id(map) > 0
	var best: Node3D = null
	var least := far
	var asked := 0
	for row: Array in list:
		if row[0] - KEEP >= least or asked >= 6:
			break
		var way: float = row[0]
		if ready and way > TAKE_RADIUS:
			asked += 1
			var at: Vector3 = row[1].to_global(row[1].center)
			var path := NavigationServer3D.map_get_path(map, from, at, true)
			if path.size() < 2:
				continue
			var gap := at - path[-1]
			# Rounds of a carried type need the feet beside the gun, any other gun only the hand.
			if absf(gap.y) > 1.8 or Vector2(gap.x, gap.z).length() > (TAKE_RADIUS - 0.2 if carries(states, row[1].weapon.id) else 2.0):
				continue
			way = 0.0
			for i in range(1, path.size()):
				way += path[i - 1].distance_to(path[i])
		if row[1] == last:
			way -= KEEP
		if way < least:
			least = way
			best = row[1]
	return best

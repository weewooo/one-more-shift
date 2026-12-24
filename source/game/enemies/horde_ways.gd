class_name HordeWays
extends RefCounted
## How one zombie gets to its prey, so that a group does not walk in a queue (owner, 2026-12-23). In this order:
## - far away: the shortest path or, when mates already take that one, another door or alley that costs at most `detour`
##   times as much. The choice stays until it is behind him. The fast ones often head for where the prey will be.
## - on the path: an own lane beside it, as wide as the walls allow.
## - close by: an own free place around the prey. Whoever comes later goes around the outside to a free side.
## Only the host moves zombies, a guest sees the result. Path searches are the expensive part: a way around is fixed until its
## middle point is reached, so it needs none in between. QA: tests/qa_horde_ways.gd counts them and draws the ways.

const NEAR := 6.0                 ## m, from here on places around the prey count
const PLACES := 9                 ## around the prey in the first row, the second row stands in the gaps
const DETOUR := 1.4               ## longest other way as a multiple of the shortest one
const DETOUR_BEHIND := 1.8        ## the same for the way to the far side of the prey
const LANE := 1.9                 ## m to the side at most, for the slow ones
const WIDE := 4.2                 ## the same for everybody else: in the open they come as a broad front
const SIMPLE_SPEED := 2.1         ## a shambler of the first rounds just comes, broad but without tricks
const WARN := 10.0                ## m, who comes by another way growls from here on
const WALL := 1                   ## physics layer of the world

static var gates: Array[Vector3] = []     ## open doors of the map, set by the match
static var searches := 0                  ## since the start (QA)
static var off := false                   ## QA only: everybody takes the shortest path, as before

## What the zombies of one squad board that hunt the same player share.
class Pack extends RefCounted:
	var middles := {}             ## zombie id -> middle of the way it has chosen
	var places := {}              ## zombie id -> place around the prey
	var blocked := {}             ## place -> true, a wall is there
	var next_at := 0.0

	## Nearest first, everybody keeps his place unless another one is clearly better.
	func share_out(members: Array, who: Node3D, prey: Vector3, reach: float, now: float, free: Callable) -> void:
		if now < next_at:
			return
		next_at = now + 0.2
		var near: Array = []
		for m: Variant in members:
			if is_instance_valid(m) and not m.is_dead() and m.hunt != null and m._player == who:
				var gap: Vector3 = m.global_position - prey
				if absf(gap.y) < 1.6 and Vector2(gap.x, gap.z).length_squared() < NEAR * NEAR * 1.7:
					near.append([gap.x * gap.x + gap.z * gap.z, m])
		near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		blocked.clear()
		for k in PLACES:
			var spot := prey + place_dir(k) * reach
			if not free.call(prey + Vector3.UP * 0.5, spot + Vector3.UP * 0.5):
				blocked[k] = true
				blocked[k + PLACES] = true
		var old := places
		places = {}
		var taken := {}
		for entry: Array in near:
			var m: Object = entry[1]
			var id := m.get_instance_id()
			var gap: Vector3 = m.global_position - prey
			var bearing := atan2(gap.x, gap.z)
			var best := -1
			var least := INF
			for k in PLACES * 2:
				if taken.has(k) or blocked.has(k):
					continue
				var cost := absf(angle_difference(bearing, place_angle(k))) + (4.0 if k >= PLACES else 0.0) - (0.45 if old.get(id, -1) == k else 0.0)
				if cost < least:
					least = cost
					best = k
			if best >= 0:
				taken[best] = true
				places[id] = best

	static func place_angle(k: int) -> float:
		return TAU * (float(k % PLACES) + (0.5 if k >= PLACES else 0.0)) / PLACES

	static func place_dir(k: int) -> Vector3:
		return Vector3(sin(place_angle(k)), 0.0, cos(place_angle(k)))

	## Mates whose way runs through about the same spot.
	func crowd(at: Vector3, who: int) -> int:
		var n := 0
		for id: int in middles:
			if id != who and at.distance_squared_to(middles[id]) < 16.0:
				var mate := instance_from_id(id) as Rifleman
				n += int(mate != null and not mate.is_dead())
		return n

var path := PackedVector3Array()
var via := Vector3.INF            ## middle point of a way around, INF = none
var lane := 0.0                   ## -1..1, own side of the path
var width := LANE
var lead := 0.0                   ## s, how far ahead of a running prey this one aims, 0 = straight at it
var _i := 1                       ## next point of the path
var _via_i := 0
var _goal := Vector3.INF
var _frame := 0
var _wait := 0.0                  ## until the next search is allowed
var _choose := 0.0                ## until another way may be considered
var _plain := 0.0                 ## > 0: got stuck, for a while the plain path without a lane
var _trouble := 0.0               ## > 0: got stuck a moment ago already
var _near := false
var _unheard := false             ## comes by another way and has not made himself heard yet
var _look := 0.0
var _aim := Vector3.INF
var _open := false                ## the way to the own place is free
var _dice := RandomNumberGenerator.new()

func _init(id: int, speed: float) -> void:
	_dice.seed = hash(id)
	lane = _dice.randf_range(-1.0, 1.0)
	width = LANE if speed < SIMPLE_SPEED else WIDE
	if speed > SIMPLE_SPEED and _dice.randf() < (0.5 if speed > 3.5 else 0.2):
		lead = _dice.randf_range(1.0, 2.0)
	_wait = _dice.randf() * 0.1

## Way is blocked or he was thrown off it: search again at once and stay simple for a moment.
func restart() -> void:
	path.clear()
	via = Vector3.INF
	# In the crowd around the prey somebody is always in the way, the side step of the caller is enough there.
	if not _near or _trouble > 0.0:
		_plain = 2.0
	_trouble = 3.0
	_choose = maxf(_choose, 4.0)
	_aim = Vector3.INF

## Walking velocity towards `prey`, which moves with `flow`.
func velocity(e: Rifleman, prey: Vector3, flow: Vector3, speed: float) -> Vector3:
	var frame := Engine.get_physics_frames()
	var dt := clampf(float(frame - _frame) / Engine.physics_ticks_per_second, 0.0, 0.2)
	_frame = frame
	_wait -= dt
	_choose -= dt
	_plain -= dt
	_trouble -= dt
	_look -= dt
	var at := e.global_position
	var gap := (prey - at) * Vector3(1, 0, 1)
	var far := gap.length()
	var pack := _pack(e)
	_near = far < NEAR
	if _unheard and far < WARN:
		_unheard = false          # nobody stands behind the player without a sound
		Sfx.creature_warning(e, e.eye(), e.config.role, false)
	if far < NEAR and absf(prey.y - at.y) < 1.2 and _plain <= 0.0:
		var spot := _place(e, pack, at, prey, gap, far)
		if spot.is_finite():
			path.clear()
			via = Vector3.INF
			pack.middles.erase(e.get_instance_id())
			var go := (spot - at) * Vector3(1, 0, 1)
			# Arrive softly, so that nobody shoves from side to side on his place.
			return go.normalized() * minf(speed, go.length() * 5.0) if go.length() > 0.12 else Vector3.ZERO
	if _wait <= 0.0 and _stale(at, prey, far) and SquadBoard.navigation_slot(frame, false):      # a few searches per tick, no pile-ups
		_search(e, pack, at, prey, flow, far, speed)
	return _follow(e, at, speed)

static func _pack(e: Rifleman) -> Pack:
	if not e.board.has_meta(&"horde"):
		e.board.set_meta(&"horde", {})
	var packs: Dictionary = e.board.get_meta(&"horde")
	var who := e._player.get_instance_id()
	if not packs.has(who):
		packs[who] = Pack.new()
	return packs[who]

static func _free(e: Node3D, a: Vector3, b: Vector3) -> bool:
	return e.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, WALL)).is_empty()

## Room for the whole body on a straight walk, not only for a thin ray: otherwise the first one rubs along the door frame and
## everybody behind him waits.
static func _fits(e: Node3D, a: Vector3, b: Vector3) -> bool:
	var side := (b - a).slide(Vector3.UP).normalized().cross(Vector3.UP) * 0.3
	return _free(e, a + side, b + side) and _free(e, a - side, b - side)

static func length(p: PackedVector3Array) -> float:
	var sum := 0.0
	for k in range(1, p.size()):
		sum += p[k - 1].distance_to(p[k])
	return sum

static func _between(e: Node3D, a: Vector3, b: Vector3) -> PackedVector3Array:
	searches += 1
	return NavigationServer3D.map_get_path(e.get_world_3d().navigation_map, a, b, true)

# ---- close by -------------------------------------------------------------------------------------------------------

## Next step to the own place around the prey, INF when the floor or a wall does not allow a straight walk.
func _place(e: Rifleman, pack: Pack, at: Vector3, prey: Vector3, gap: Vector3, far: float) -> Vector3:
	var reach := e.config.melee_range * 0.6
	var now := Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)
	pack.share_out(e.board.members, e._player, prey, reach, now, func(a: Vector3, b: Vector3) -> bool: return _free(e, a, b))
	var k: int = pack.places.get(e.get_instance_id(), -1)
	if k < 0:
		return Vector3.INF
	var ring := reach if k < PLACES else reach + 0.6      # still within arm's length, over the shoulders of the first row
	var bearing := atan2(-gap.x, -gap.z)
	var turn := angle_difference(bearing, Pack.place_angle(k))
	var spot := prey + Pack.place_dir(k) * ring
	if absf(turn) > 0.8:
		# Not through the prey: around the outside, just out of reach.
		var out := maxf(e.config.melee_range + 0.5, minf(far, 3.4))
		spot = prey + Vector3(sin(bearing + signf(turn) * 0.7), 0.0, cos(bearing + signf(turn) * 0.7)) * out
	if _look <= 0.0:
		_look = 0.12
		var up := Vector3.UP * 0.45
		_open = _fits(e, at + up, spot + up) and _floor_under(e, at.lerp(spot, 0.6))
	return spot if _open else Vector3.INF

static func _floor_under(e: Node3D, p: Vector3) -> bool:
	return not _free(e, p + Vector3.UP * 0.5, p + Vector3.DOWN * 0.7)

# ---- far away -------------------------------------------------------------------------------------------------------

func _stale(at: Vector3, prey: Vector3, far: float) -> bool:
	if path.is_empty() or _i >= path.size():
		return true
	if via.is_finite():
		return _goal.distance_squared_to(prey) > 100.0      # fixed until the middle point is behind him, unless the prey is elsewhere now
	# From afar a step of the prey hardly bends the way, so the goal may lag by a twelfth of the distance.
	return _goal.distance_squared_to(prey) > maxf(0.36, far * far / 144.0) or (_choose <= 0.0 and far > 9.0)

func _search(e: Rifleman, pack: Pack, at: Vector3, prey: Vector3, flow: Vector3, far: float, speed: float) -> void:
	_wait = _dice.randf_range(0.2, 0.3)
	_goal = prey
	via = Vector3.INF
	var goal := prey
	if lead > 0.0 and far > 7.0 and _plain <= 0.0 and flow.length_squared() > 6.0:
		var ahead := prey + flow.slide(Vector3.UP) * minf(lead, far / maxf(speed, 1.0) * 0.6)
		var foot := NavigationServer3D.map_get_closest_point(e.get_world_3d().navigation_map, ahead)
		if foot.distance_to(ahead) < 1.5 and _free(e, prey + Vector3.UP, foot + Vector3.UP):
			goal = foot
	path = _between(e, at, goal)
	_i = 1
	var id := e.get_instance_id()
	var whole := length(path)
	var middle := _point_at(whole * 0.5)
	pack.middles[id] = middle
	var due := _choose <= 0.0
	if due:
		_choose = _dice.randf_range(3.0, 6.0)
	if not due or _plain > 0.0 or speed < SIMPLE_SPEED or whole < 9.0:
		return
	# Alone on the shortest way: take it. The more mates are on it, the more look for another one.
	var mates := pack.crowd(middle, id)
	if mates == 0 or _dice.randf() > 0.35 + 0.2 * mates:
		return
	var along := _point_at(whole * 0.5 + 1.0) - _point_at(whole * 0.5 - 1.0)
	var side := along.slide(Vector3.UP).normalized().cross(Vector3.UP)
	var spots: Array[Vector3] = []
	for gate in gates:
		spots.append(gate)
	for off: float in [6.0, -6.0, 11.0, -11.0]:
		spots.append(middle + side * off)
	# The far side of the prey: whoever finds a way there cuts him off.
	var into := (goal - _point_at(whole - 3.0)).slide(Vector3.UP).normalized()
	var behind := spots.size()
	spots.append(goal + into * 5.0)
	spots.append(goal + into * 8.0)
	var good: Array = []
	for n in spots.size():
		var spot := spots[n]
		var least := at.distance_to(spot) + spot.distance_to(goal)      # as the crow flies, sorts most of them out for free
		var most := whole * (DETOUR_BEHIND if n >= behind else DETOUR)
		if least < most and _off(path, spot) > 3.5:
			good.append([least + 6.0 * pack.crowd(spot, id) + _dice.randf() * 4.0 - (10.0 if n >= behind else 0.0), spot, most])
	good.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for k in mini(3, good.size()):
		var spot: Vector3 = good[k][1]
		var most: float = good[k][2]
		var foot := NavigationServer3D.map_get_closest_point(e.get_world_3d().navigation_map, spot)
		if absf(foot.y - spot.y) > 1.5 or foot.distance_to(spot) > 2.5 or _off(path, foot) < 3.0:
			continue
		var first := _between(e, at, foot)
		if first.is_empty() or first[-1].distance_to(foot) > 1.0 or length(first) > most - foot.distance_to(goal):
			continue
		if _off(first, goal) < 2.5:
			continue               # leads right through the prey
		var second := _between(e, foot, goal)
		if second.is_empty() or second[-1].distance_to(goal) > 1.5 or length(first) + length(second) > most:
			continue
		# Nobody turns on his heel in front of the player.
		var pace := e.velocity.slide(Vector3.UP)
		if first.size() > 1 and pace.length_squared() > 0.25 and pace.normalized().dot((first[1] - first[0]).slide(Vector3.UP).normalized()) < -0.2:
			continue
		# In and out by the same alley is no way, only a detour.
		if first.size() > 1 and second.size() > 1 and (first[-1] - first[-2]).normalized().dot((second[1] - second[0]).normalized()) < -0.5:
			continue
		via = foot
		_unheard = true
		_via_i = first.size() - 1
		path = first + second.slice(1)
		pack.middles[id] = foot
		return

func _point_at(way: float) -> Vector3:
	for k in range(1, path.size()):
		var part := path[k - 1].distance_to(path[k])
		if way <= part and part > 0.0:
			return path[k - 1].lerp(path[k], maxf(way, 0.0) / part)
		way -= part
	return path[-1] if not path.is_empty() else Vector3.INF

static func _off(way: PackedVector3Array, p: Vector3) -> float:
	var best := INF
	for k in range(1, way.size()):
		best = minf(best, Geometry3D.get_closest_point_to_segment(p, way[k - 1], way[k]).distance_to(p))
	return best

func _follow(e: Rifleman, at: Vector3, speed: float) -> Vector3:
	while _i < path.size():
		var to := path[_i] - at
		var flat := Vector2(to.x, to.z).length()
		var passed := false
		if _i > 0 and flat < 0.7 + absf(lane) * width:
			passed = (path[_i] - path[_i - 1]).slide(Vector3.UP).dot(to) < 0.0 \
					and (flat < 1.5 or _free(e, at + Vector3.UP * 0.45, path[_i] + Vector3.UP * 0.45)) # beside it on the own lane
		if absf(to.y) > 1.6 and flat > 0.2 or (flat > 0.55 and not passed):
			break
		_i += 1
		_aim = Vector3.INF
	if via.is_finite() and _i > _via_i:
		via = Vector3.INF
	if _i >= path.size():
		return Vector3.ZERO
	var next := path[_i]
	if _look <= 0.0 or not _aim.is_finite():
		_look = 0.15
		_aim = _on_lane(e, at, next)
	var go := (_aim - at) * Vector3(1, 0, 1)
	if go.length_squared() < 0.09:
		_aim = Vector3.INF
		go = (next - at) * Vector3(1, 0, 1)
	return go.normalized() * speed

## A point a few steps ahead, moved to the own side as far as walls and floor allow.
func _on_lane(e: Rifleman, at: Vector3, next: Vector3) -> Vector3:
	var to := next - at
	var run := Vector2(to.x, to.z).length()
	if _plain > 0.0 or run < 1.2 or absf(to.y) > 0.35:
		return next                # corners and stairs exactly
	var ahead := at + to * minf(1.0, (2.0 + absf(lane) * width * 0.7) / run)
	var line := (path[_i] - path[_i - 1]).slide(Vector3.UP).normalized()
	var base := Geometry3D.get_closest_point_to_segment(ahead, path[_i - 1], path[_i])
	var side := line.cross(Vector3.UP) * signf(lane)
	var want := minf(absf(lane) * width, (run - 1.0) * 0.9)      # back to the path before a corner
	var up := Vector3.UP * 0.45
	var hit := e.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(base + up, base + up + side * (want + 0.45), WALL))
	if not hit.is_empty():
		want = (hit.position as Vector3).distance_to(base + up) - 0.45
	if want < 0.2:
		return next
	for share: float in [1.0, 0.4]:
		var spot := base + side * want * share
		if _floor_under(e, spot) and _fits(e, at + up, spot + up):
			return spot
	return next

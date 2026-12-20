extends RefCounted
## Server-only short steps. A guard may flank and seek cover on its own platform,
## but never crosses an unsupported edge or walks through a wall to reach a target.
const SPEED := 1.65
const STEP := 0.9
const LEASH := 6.0
const SPACING := 0.95
enum Role { RIFLEMAN, RUSHER, MARKSMAN, SUPPORT }
const SKINS := [&"rifleman", &"rusher", &"marksman", &"heavy"]
const WEAPONS := [&"ar", &"smg", &"dmr", &"lmg"]
const LABEL := ["RIFLE", "RUSH", "SCOPE", "SUPPORT"]
const RUN := [SPEED, 2.85, 0.0, 1.05]
const AIM := [80, 60, 132, 98]
const RECOVERY := [0, -8, 48, 12]
const DAMAGE := [15, 11, 23, 14]
const PITCH := [1.0, 1.15, 0.86, 0.93]
const TEAMS := [[2, 1, 3, 0], [0, 1, 2, 3], [2, 0, 3, 1], [1, 2, 0, 3]]
var role: int

static func role_for(seed_value: int, wave: int, index: int) -> int:
	return TEAMS[posmod(seed_value + wave, TEAMS.size())][index]

var home: Vector3
var goal: Vector3
var rethink := 0
var _side := 1.0
var _body := PhysicsShapeQueryParameters3D.new()

func _init(origin: Vector3, index: int, duty: int = Role.RIFLEMAN) -> void:
	role = duty
	home = origin
	goal = home
	_side = 1.0 if index % 2 == 0 else -1.0
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.77
	_body.shape = capsule
	_body.collision_mask = 1

func _walkable(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	if home.distance_squared_to(to) > LEASH * LEASH:
		return false
	_body.transform = Transform3D(Basis.IDENTITY, from + Vector3.UP * 0.96)
	_body.motion = to - from
	if space.cast_motion(_body)[0] < 1.0:
		return false
	_body.transform.origin += _body.motion
	_body.motion = Vector3.ZERO
	if not space.intersect_shape(_body, 1).is_empty():
		return false
	for fraction in [0.33, 0.67, 1.0]:
		var p := from.lerp(to, fraction)
		var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.14, p - Vector3.UP * 0.14, 1))
		if floor_hit.is_empty() or floor_hit.normal.y < 0.98:
			return false
	return true

func advance(game: Node, j: int, now: int) -> Vector3:
	var pos: Vector3 = game.posts[j]
	if role == Role.MARKSMAN or game._marked[j] < 2:
		goal = pos
		return pos
	if now >= rethink:
		rethink = now + (43 if role == Role.RUSHER else 60) + j * 3
		goal = _choose(game, j, pos)
	var next := pos.move_toward(goal, RUN[role] / Wire.TICK_RATE)
	for k in game.posts.size():
		if k != j and game.enemies[k] > 0 and next.distance_squared_to(game.posts[k]) < SPACING * SPACING:
			return pos
	for player in game.players:
		if next.distance_squared_to(player.global_position) < 0.8 and next.distance_squared_to(player.global_position) < pos.distance_squared_to(player.global_position):
			return pos
	return next

func _choose(game: Node, j: int, pos: Vector3) -> Vector3:
	var closest := INF
	var target := pos
	for i in 2:
		if game.hp[i] <= 0:
			continue
		var point: Vector3 = game.players[i].global_position
		var distance := pos.distance_squared_to(point)
		if distance < closest:
			closest = distance
			target = point
	if closest == INF:
		return pos
	var space: PhysicsDirectSpaceState3D = game.players[0].get_world_3d().direct_space_state
	var eye := target + Vector3.UP * 1.3
	var approach := Vector3(target.x - pos.x, 0, target.z - pos.z).normalized()
	var retreat: bool = closest < 36.0 or game.enemies[j] < 50
	if role == Role.RUSHER:
		retreat = closest < 6.25
	elif role == Role.SUPPORT:
		retreat = closest < 100.0 or retreat
	var lateral := approach.rotated(Vector3.UP, PI * 0.5 * _side)
	var best := pos
	var best_value := -INF
	# Wounded guards prefer a break in sight, healthy guards seek a firing angle.
	for dir in [lateral, -lateral, approach, -approach]:
		var option: Vector3 = pos + dir * (1.1 if role == Role.RUSHER else STEP)
		if not _walkable(space, pos, option):
			continue
		var exposed: bool = game._clear(option + Vector3.UP * 1.45, eye)
		var push := 2.0 if role == Role.RUSHER else 0.7
		var value := lateral.dot(dir) + approach.dot(dir) * (-1.6 if retreat else push)
		if exposed == (game.enemies[j] >= 50):
			value += 3.0
		if value > best_value:
			best_value = value
			best = option
	if best == pos:
		_side *= -1.0
	return best

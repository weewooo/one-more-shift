extends RefCounted
## How somebody goes down who was shot dead in the head. He is out at once: nothing here holds him up or lets him fight, a fall is only the
## speed and the friction corpse_body.gd starts him with. Which ones are possible follows from what he was doing and where the shot came from,
## which one it is from his seed, so both players see the same. The last two falls of this world are never drawn again.

enum { STAND = 1, WALK = 2, RUN = 4, LOW = 8, WALL = 16 }      ## what he was doing. LOW = crouched, WALL = standing beside something
enum { FRONT = 1, SIDE = 2, BACK = 4 }                  ## where the shooter stands, seen from him
enum { LIGHT = 1, STRONG = 2 }                          ## STRONG: sniper, revolver, shotgun
const ANY := 7
const RUNS := 2.6               ## m/s
const WALKS := 0.7
const CROUCHED := 0.78          ## share of his standing hip height

## tip: which way he goes over, shares of [the way of the bullet, straight ahead, his side]. rate: rad/s. mast: 1 = the whole body over its feet,
## 0 = only the trunk over the hips. after: s until he goes over. yaw: rad/s about himself. legs: s until the first and the second knee give.
## spine: stiffness of the back, spine_for: s. sink, seat: m/s of the pelvis down, and out from under him. keep: share of his own speed the
## trunk keeps, the legs always keep theirs. arms: 1 = flies up, 0 = hangs, on his side and the other one.
const LIST := {
	&"sack": {"when": STAND | WALK | LOW | WALL, "from": ANY, "gun": LIGHT, "tip": Vector3(0.6, 0.1, 0.4), "rate": 0.5, "mast": 0.0, "yaw": 1.5,
		"legs": Vector2(0.0, 0.03), "spine": 0.35, "spine_for": 0.25, "sink": 1.6, "keep": 0.5, "arms": [0, 0]},
	&"mast": {"when": STAND | WALK, "from": ANY, "gun": LIGHT | STRONG, "tip": Vector3(1.0, 0.0, 0.15), "rate": 2.7, "mast": 1.0,
		"legs": Vector2(0.62, 0.70), "spine": 4.0, "spine_for": 0.9, "keep": 0.2, "arms": [0, 0]},
	&"knees": {"when": STAND | WALK | WALL, "from": ANY, "gun": LIGHT, "tip": Vector3(0.6, 0.5, 0.35), "rate": 2.6, "mast": 0.0, "after": 0.36,
		"legs": Vector2(0.0, 0.02), "spine": 3.0, "spine_for": 0.6, "sink": 1.4, "keep": 0.4, "arms": [0, 0]},
	&"spin": {"when": STAND | WALK | RUN, "from": ANY, "gun": LIGHT | STRONG, "tip": Vector3(0.7, 0.0, 0.5), "rate": 2.0, "mast": 0.3, "yaw": 9.0,
		"legs": Vector2(0.04, 0.32), "spine": 1.8, "spine_for": 0.5, "keep": 0.7, "arms": [1, 0]},
	&"side": {"when": STAND | WALK | RUN | LOW | WALL, "from": ANY, "gun": LIGHT | STRONG, "tip": Vector3(0.45, 0.0, 1.0), "rate": 2.8, "mast": 0.5,
		"legs": Vector2(0.0, 0.30), "spine": 1.8, "spine_for": 0.5, "keep": 0.8, "arms": [0, 1]},
	&"seat": {"when": STAND | WALK | WALL, "from": FRONT, "gun": LIGHT | STRONG, "tip": Vector3(1.0, 0.0, 0.1), "rate": 2.6, "mast": 0.0, "after": 0.2,
		"legs": Vector2(0.03, 0.07), "spine": 1.8, "spine_for": 0.35, "sink": 1.2, "seat": 2.0, "keep": 0.1, "arms": [1, 1]},
	&"bow": {"when": STAND | WALK | LOW | WALL, "from": SIDE | BACK, "gun": LIGHT | STRONG, "tip": Vector3(0.4, 1.0, 0.1), "rate": 2.8, "mast": 0.4,
		"legs": Vector2(0.10, 0.18), "spine": 0.7, "spine_for": 0.4, "keep": 1.0, "arms": [0, 0]},
	&"dive": {"when": RUN, "from": ANY, "gun": LIGHT | STRONG, "tip": Vector3(0.1, 1.0, 0.1), "rate": 2.4, "mast": 0.6,
		"legs": Vector2(0.05, 0.16), "spine": 1.6, "spine_for": 0.45, "keep": 1.0, "arms": [0, 0]},
	&"roll": {"when": RUN, "from": ANY, "gun": LIGHT | STRONG, "tip": Vector3(0.1, 0.8, 0.8), "rate": 3.0, "mast": 0.2, "yaw": 5.0,
		"legs": Vector2(0.0, 0.10), "spine": 0.8, "spine_for": 0.35, "sink": 0.5, "keep": 1.0, "arms": [1, 0]},
	&"skid": {"when": RUN, "from": FRONT | SIDE, "gun": LIGHT | STRONG, "tip": Vector3(1.0, -0.5, 0.2), "rate": 2.4, "mast": 0.0,
		"legs": Vector2(0.0, 0.03), "spine": 2.6, "spine_for": 0.55, "sink": 1.0, "keep": 0.45, "arms": [1, 1]},
	&"slump": {"when": LOW | WALL, "from": ANY, "gun": LIGHT | STRONG, "tip": Vector3(0.3, 0.1, 1.0), "rate": 2.0, "mast": 0.0,
		"legs": Vector2(0.0, 0.0), "spine": 0.6, "spine_for": 0.35, "keep": 0.5, "arms": [0, 0]},
	&"heels": {"when": LOW, "from": FRONT | SIDE, "gun": LIGHT | STRONG, "tip": Vector3(1.0, -0.6, 0.2), "rate": 2.8, "mast": 0.4,
		"legs": Vector2(0.08, 0.10), "spine": 1.4, "spine_for": 0.4, "keep": 0.5, "arms": [1, 0]},
}

static var _last: Array[StringName] = []
static var _world := 0

static func stance(speed: float, high: float, wall := false) -> int:
	return RUN if speed > RUNS else LOW if high < CROUCHED else WALL if wall else WALK if speed > WALKS else STAND

## `way` = flat way of the bullet, `ahead` = where he looks.
static func side_of(way: Vector3, ahead: Vector3) -> int:
	var along := way.dot(ahead)
	return FRONT if along < -0.6 else BACK if along > 0.6 else SIDE

static func fits(kind: StringName, when: int, from: int, gun: int) -> bool:
	var f: Dictionary = LIST[kind]
	return f["when"] & when != 0 and f["from"] & from != 0 and f["gun"] & gun != 0

## Every possible fall draws a number out of his seed, the highest one wins: one more or one less on the other PC rarely changes the winner.
static func pick(luck: int, when: int, from: int, gun: int, world := 0) -> StringName:
	if world != _world:
		_world = world
		_last.clear()
	var best := &"side"
	var most := -1
	for kind: StringName in LIST:
		var number := hash(Vector2i(luck, hash(kind)))
		if number > most and not _last.has(kind) and fits(kind, when, from, gun):
			most = number
			best = kind
	_last.append(best)
	if _last.size() > 2:
		_last.pop_front()
	return best

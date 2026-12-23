extends Node
## Blood that keeps coming: a heartbeat of spurts from fresh stumps and a smear behind a body that drags itself along.
## Uses the shared particle ring and decal pool through ImpactFx, so the number of effects never grows with the crowd.

const Profile := preload("res://game/fx/gore_profile.gd")
const TUNE: WoundTuning = preload("res://game/data/gore/wound_tuning.tres")
const Trails := preload("res://game/fx/blood_trails.gd")
const CRAWLERS := 8
var _spurts: Array[Dictionary] = []
var _crawlers: Array[Dictionary] = []

static func of(context: Node) -> Node:
	var parent := context.get_parent()
	if parent == null or not parent.is_inside_tree():
		return null
	var found := parent.get_node_or_null("GoreBleed")
	if found == null:
		found = new()
		found.name = "GoreBleed"
		parent.add_child(found)
	return found

## `stump`: +Y points out of the body.
static func spurt(context: Node, stump: Node3D) -> void:
	var pool := of(context)
	if pool == null or FxQuality.gore() < Profile.THRESHOLD:
		return
	while pool._spurts.size() >= TUNE.spurts:
		pool._spurts.pop_front()
	pool._spurts.append({"src": weakref(stump), "age": 0.0, "beat": 0.0, "count": 0})
	pool.set_physics_process(true)

static func drag(context: Node3D) -> void:
	var pool := of(context)
	if pool == null:
		return
	for c in pool._crawlers:
		if (c.src as WeakRef).get_ref() == context:
			return
	if pool._crawlers.size() >= CRAWLERS:
		pool._crawlers.pop_front()
	pool._crawlers.append({"src": weakref(context), "last": context.global_position})
	pool.set_physics_process(true)

func _physics_process(dt: float) -> void:
	var fx := get_node_or_null("/root/FxDirector")
	if fx == null or not fx.visuals or fx.impacts == null or FxQuality.gore() < Profile.THRESHOLD:
		_spurts.clear()
		_crawlers.clear()
		set_physics_process(false)
		return
	for i in range(_spurts.size() - 1, -1, -1):
		var s := _spurts[i]
		var src := (s.src as WeakRef).get_ref() as Node3D
		s.age += dt
		if src == null or not src.is_inside_tree() or s.age > TUNE.spurt_seconds:
			_spurts.remove_at(i)
			continue
		if s.age < s.beat:
			continue
		var left: float = 1.0 - s.age / TUNE.spurt_seconds
		s.beat = s.age + TUNE.spurt_beat * (1.0 + 0.9 * (1.0 - left))
		s.count += 1
		var dir := (src.global_basis.y.normalized() + Vector3.UP * 0.25).normalized()
		var from := src.global_position + dir * 0.05
		if s.count % 3 == 1:
			fx.impacts.spray(from, dir, 0.45 + 0.55 * left, from + dir * 1.1 + Vector3.DOWN * 2.2, true)
		else:
			fx.impacts.blood(from, dir, 0.35 + 0.5 * left, Vector3.INF, Vector3.UP, true)
	var rays := 2
	for i in range(_crawlers.size() - 1, -1, -1):
		var c := _crawlers[i]
		var src := (c.src as WeakRef).get_ref() as Node3D
		if src == null or not src.is_inside_tree():
			_crawlers.remove_at(i)
			continue
		var travel: Vector3 = src.global_position - c.last
		if travel.length() < TUNE.drag_step or rays <= 0:
			continue
		rays -= 1
		c.last = src.global_position
		if travel.length() < 2.0:
			Trails.smear(src, fx.decals, src.global_position + Vector3.UP * 0.2, travel)
	if _spurts.is_empty() and _crawlers.is_empty():
		set_physics_process(false)

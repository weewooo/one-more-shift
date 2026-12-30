extends Node
## Blood that keeps coming: a heartbeat of spurts from fresh stumps and hit arteries, and a smear behind a body that drags itself along.
## Uses the shared particle ring and decal pool through ImpactFx, so the number of effects never grows with the crowd.

const Profile := preload("res://game/fx/gore_profile.gd")
const TUNE: WoundTuning = preload("res://game/data/gore/wound_tuning.tres")
const Trails := preload("res://game/fx/blood_trails.gd")
const CRAWLERS := 8
var _spurts: Array[Dictionary] = []
var _crawlers: Array[Dictionary] = []
var _leaks: Array[Dictionary] = []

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
static func spurt(context: Node, stump: Node3D, force := 1.0) -> void:
	var pool := of(context)
	if pool == null or FxQuality.gore() < Profile.THRESHOLD:
		return
	for s in pool._spurts:
		if (s.src as WeakRef).get_ref() == stump:
			s.age = 0.0
			s.beat = 0.0
			s.force = maxf(s.force, force)
			return
	while pool._spurts.size() >= TUNE.spurts:
		pool._spurts.pop_front()
	pool._spurts.append({"src": weakref(stump), "age": 0.0, "beat": 0.0, "count": 0, "force": clampf(force, 0.4, 1.5), "land": {},
			"host": weakref(context), "dead": 0.0, "beats": 0})
	pool.set_physics_process(true)

## A hit artery: 3 to 5 thin streams, each weaker, then dripping, out of `mark` (+Y away from the body), which is freed afterwards. False when
## enough jets run already.
static func artery(context: Node, mark: Node3D, beats: int, force := 1.0) -> bool:
	var pool := of(context)
	if pool == null or FxQuality.gore() < Profile.THRESHOLD or pool._spurts.filter(func(s: Dictionary) -> bool: return s.beats > 0).size() >= TUNE.artery_jets:
		return false
	pool._spurts.append({"src": weakref(mark), "age": 0.0, "beat": 0.0, "count": 0, "force": clampf(force, 0.5, 1.2), "land": {},
			"host": weakref(context), "dead": 0.0, "beats": beats, "open": 0.0, "drip": 0.0, "traced": 0, "near": false, "flow": 0.0})
	pool.set_physics_process(true)
	return true

## A wounded body that goes on: a few drops fall out of the wound where it is at that moment, and spots mark his way. A new hit starts it again.
static func leak(context: Node3D, view: Node, zone: StringName) -> void:
	var pool := of(context)
	if pool == null or FxQuality.gore() < Profile.THRESHOLD:
		return
	for l in pool._leaks:
		if (l.view as WeakRef).get_ref() == view:
			l.zone = zone
			l.age = 0.0
			l.step = 0
			return
	while pool._leaks.size() >= TUNE.leaks:
		pool._leaks.pop_front()
	pool._leaks.append({"host": weakref(context), "view": weakref(view), "zone": zone, "age": 0.0, "step": 0, "last": Vector3.INF})
	pool.set_physics_process(true)

func _leak(liquid: DecalPool.Liquid, dt: float) -> void:
	for i in range(_leaks.size() - 1, -1, -1):
		var l := _leaks[i]
		var host := (l.host as WeakRef).get_ref() as Node3D
		var view := (l.view as WeakRef).get_ref() as Node
		if host == null or view == null or not host.is_inside_tree() or l.step >= TUNE.leak_times.size() or _dead(host):
			_leaks.remove_at(i)
			continue
		l.age += dt
		if l.age < TUNE.leak_times[l.step]:
			continue
		l.step += 1
		var from: Vector3 = view.hole_point(l.zone)
		if not from.is_finite():
			continue
		var land := liquid.trace(from, Vector3.DOWN * 0.1)
		if not land.solid:
			continue
		liquid.drip(from, land)
		liquid.drip(from + Vector3(0.02, 0.05, 0.01), land)
		var last: Vector3 = l.last
		if last.is_finite() and last.distance_to(land.at) < TUNE.leak_step:
			continue
		var way: Vector3 = land.at - last if last.is_finite() else Vector3.ZERO
		l.last = land.at
		liquid.splash(land.at, land.normal, randf_range(0.26, 0.40) * (1.0 - 0.07 * l.step), way.limit_length(1.0) * 0.8 + Vector3.DOWN, land.time)

static func _dead(host: Node) -> bool:
	return host.is_dead() if host.has_method(&"is_dead") else float(host.get("health") if host.get("health") != null else 1.0) <= 0.0

## A thin stream while the beat pushes, dripping in between. It leaves from where the wound is right now, so it moves along.
func _pulse_artery(s: Dictionary, src: Node3D, fx: Node) -> void:
	var liquid: DecalPool.Liquid = fx.impacts.decals.liquid
	var from := src.global_position + src.global_basis.y.normalized() * 0.015
	if s.age >= s.beat:
		s.count += 1
		s.open = s.age
		s.beat = s.age + TUNE.artery_beat * (1.0 + 0.12 * s.count)
	var part: float = (s.age - s.open) / TUNE.artery_open
	var last: bool = s.count >= s.beats
	if last or part > 1.0:
		if s.age > s.drip:
			s.drip = s.age + 0.13
			liquid.drip(from, liquid.trace(from, Vector3.DOWN * 0.1) if s.count % 2 == 0 or s.land.is_empty() else s.land)
		return
	var push: float = (1.0 - 0.65 * part) * (1.0 - 0.75 * float(s.count - 1) / s.beats)
	var dir := (src.global_basis.y.normalized() + Vector3.UP * 0.18).normalized()
	var speed: Vector3 = dir * TUNE.artery_speed * float(s.force) * push
	if s.traced != s.count or (part > 0.6 and not s.near):
		# Where it comes down at full pressure and again when it gets weak: the marks form a line towards the body.
		s.near = s.traced == s.count
		s.traced = s.count
		s.land = liquid.trace(from, speed)
		if s.land.solid:
			liquid.splash(s.land.at, s.land.normal, randf_range(0.20, 0.32), s.land.speed, s.land.time)
			if s.near and s.count == 2:
				liquid.pool(s.land.at, s.land.normal, 0.09, s.land.time)
	if s.age < s.flow:
		return
	const PIECE := 0.034
	var span := PIECE
	s.flow = maxf(s.age, float(s.flow) + PIECE) if s.age - float(s.flow) < 0.02 else s.age + PIECE
	liquid.stream(from, speed, s.land, lerpf(0.0105, 0.0060, part), span, 0.65 * span / TUNE.artery_open / (1.0 - 0.65 * part))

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
		_leaks.clear()
		set_physics_process(false)
		return
	for i in range(_spurts.size() - 1, -1, -1):
		var s := _spurts[i]
		var src := (s.src as WeakRef).get_ref() as Node3D
		s.age += dt
		var host := (s.host as WeakRef).get_ref() as Node
		if host != null and _dead(host):
			s.dead += dt
		var over: bool = s.count >= s.beats and s.age > s.open + 0.9 if s.beats > 0 else s.age > TUNE.spurt_seconds
		if src == null or not src.is_inside_tree() or host == null or over or s.dead > (TUNE.artery_dead if s.beats > 0 else TUNE.spurt_dead):
			if s.beats > 0 and src != null:
				src.queue_free()
			_spurts.remove_at(i)
			continue
		if s.beats > 0:
			_pulse_artery(s, src, fx)
			continue
		if s.age < s.beat:
			continue
		var left: float = 1.0 - s.age / TUNE.spurt_seconds
		s.beat = s.age + TUNE.spurt_beat * (1.0 + 0.9 * (1.0 - left))
		s.count += 1
		var dir := (src.global_basis.y.normalized() + Vector3.UP * 0.25).normalized()
		var from := src.global_position + dir * 0.05
		# Every third beat looks where the blood comes down and leaves a stain, the beats between fly to the same place.
		var strength: float = (0.40 + 0.60 * left) * s.force
		if s.count % 3 == 1 or not (s.land as Dictionary).get("solid", false):
			s.land = fx.impacts.burst(from, dir, &"limb", strength, {}, s.count)
		else:
			fx.impacts.burst(from, dir, &"limb", strength * 0.8, s.land, s.count)
	if not _leaks.is_empty():
		_leak(fx.impacts.decals.liquid, dt)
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
			Trails.drag(src, fx.decals, c, travel)
	if _spurts.is_empty() and _crawlers.is_empty() and _leaks.is_empty():
		set_physics_process(false)

class_name LooseProp
extends LashableProp
## Loose thing that lies around in a hall and invites a kick. Everything a LashableProp can (boot, hook, bullets, blasts, damage
## by weight), plus what makes the kind different. Numbers and models: PropCatalog.
##   wheels   rolls along its length, brakes sideways, stops being a cart when it lies on its side
##   castors  rolls and turns every way
##   rocket   a bullet or a hard knock breaks the valve: it hisses off, turns over and rams what it meets
##   paint    the first hard knock empties it: a splash on whatever is there
## Starts asleep. At most MOST bodies are in motion at a time, the calmest one of the rest is put to sleep.

const MOST := 14
const HISS := 1.6                          ## s
const THRUST := 40.0                       ## m/s2, he has to get off the floor too
const TOP := 26.0
const CEILING := 2.5                       ## m above its place the bottle climbs at most
const CRAWL := 0.22                        ## m/s
const SLOW := 0.6                          ## m/s, from here on it brakes hard until it lies

static var _moving: Array = []

var special: StringName = &""
var spent := false                         ## valve broken, bucket empty, case open
var _roll := 0.5                           ## 1/s, how fast it loses speed while it touches something
var _touches := false
var _lies := 0.0
var _creeps := 0.0
var _creep_y := 0.0
var _base := 0.0
var _hiss := 0.0
var _way := Vector3.FORWARD                ## where a standing bottle tips over to
var _puff := 0.0
var _nudged := -100

func _ready() -> void:
	super._ready()
	var def := PropCatalog.get_def(prop_kind)
	special = def.get("special", &"")
	var feel := PhysicsMaterial.new()
	feel.bounce = def.get("bounce", 0.1)
	feel.friction = def.get("friction", 0.7)
	physics_material_override = feel
	_roll = def.get("roll", 0.5)
	rest()

## Lies still until something touches it. Asleep it costs nothing.
func rest() -> void:
	_rested = true
	can_sleep = true
	sleeping = true
	set_physics_process(false)

func _wake() -> void:
	super._wake()
	_lies = 0.0
	_creeps = 0.0
	if not _moving.has(self):
		_moving = _moving.filter(func(p: Variant) -> bool: return is_instance_valid(p) and not p.sleeping)
		_moving.append(self)
		if _moving.size() > MOST:
			_calm_down()

static func _calm_down() -> void:
	var best: LooseProp = null
	for p: LooseProp in _moving.slice(0, -1):
		if not p._launched and p.get_contact_count() > 0 and (best == null or p.linear_velocity.length_squared() < best.linear_velocity.length_squared()):
			best = p
	if best != null and best.linear_velocity.length() < 2.0:
		best.linear_velocity = Vector3.ZERO
		best.angular_velocity = Vector3.ZERO
		_moving.erase(best)
		best.rest()

func _exit_tree() -> void:
	_moving.erase(self)

## Rolling resistance and wheels. A body whose speed is written every tick never falls asleep, so nothing is written once it crawls.
func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	super._integrate_forces(state)
	_touches = state.get_contact_count() > 0
	if not _touches or state.linear_velocity.length_squared() + state.angular_velocity.length_squared() * 0.02 < CRAWL * CRAWL:
		return
	var v := state.linear_velocity
	var line := _roll
	var turn := _roll
	if state.transform.basis.y.y > 0.8 and special == &"wheels":
		var side := state.transform.basis.x        # wheels only turn one way
		v -= side * v.dot(side) * (1.0 - exp(-9.0 * state.step))
		turn = 2.5
	elif special in [&"wheels", &"castors"] and state.transform.basis.y.y <= 0.8:
		line = 5.0                                 # on its side it scrapes
		turn = 4.0
	if v.length_squared() < SLOW * SLOW:           # the last bit of rolling: nobody looks at it any more, but every rolling thing costs time
		line = maxf(line, 3.0)
		turn = maxf(turn, 3.0)
	state.linear_velocity = v * exp(-line * state.step)
	state.angular_velocity *= exp(-turn * state.step)

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	if _hiss > 0.0:
		_fly_off(dt * local_time.scale)
	# Slower than a crawl on the ground for a moment: it lies.
	var slow := linear_velocity.length_squared() + angular_velocity.length_squared() * 0.02 < CRAWL * CRAWL
	_lies = _lies + dt if slow and _touches and not is_suspended() else 0.0
	# A drum on its side has edges: it tipped from one to the next for ever, 20 cm a second on a flat floor. Slow and always at the same height = it lies.
	var creeping := linear_velocity.length_squared() + angular_velocity.length_squared() * 0.02 < SLOW * SLOW and local_time.scale == 1.0
	if creeping and absf(global_position.y - _creep_y) < 0.02 and not is_suspended():
		_creeps += dt
	else:
		_creeps = 0.0
		_creep_y = global_position.y
	if (_lies > 0.35 or _creeps > 0.8) and not broken:
		_launched = false
		tags = []
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		rest()

# ---------------------------------------------------------------- what makes it special

func apply_hit(amount: float, info: Dictionary = {}) -> bool:
	if broken:
		return false
	var at: Vector3 = info.get("point", global_position)
	if special == &"rocket" and not spent:
		tags = Launch.merge_tags(tags, info.get("tags", []))
		if not (NetShare.guest() and has_meta(&"net_hash")):
			break_valve(at, info.get("dir", Vector3.ZERO))
	elif special == &"paint" and not spent:
		_splash(at, info.get("normal", Vector3.UP))
	return super.apply_hit(amount, info)

func hard_impact(speed: float) -> void:
	super.hard_impact(speed)
	if spent or broken:
		return
	if special == &"rocket" and speed >= BREAK_SPEED:
		break_valve(global_position, linear_velocity)

func _on_contact(col: Object, n: Vector3, speed: float, vel: Vector3) -> void:
	super._on_contact(col, n, speed, vel)
	if special == &"paint" and not spent and speed >= 5.0 and not broken:
		_splash(global_position - n * _half.y, n)

func break_valve(at: Vector3, from := Vector3.ZERO) -> void:
	if spent:
		return
	spent = true
	_hiss = HISS
	_base = global_position.y
	_launched = true
	_wake()
	_way = from.slide(Vector3.UP).normalized() if from.slide(Vector3.UP).length() > 0.1 else Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	if global_basis.y.y > 0.5:             # it stands: the jet knocks it over first, foot ahead
		linear_velocity += _way * 2.0 + Vector3.UP * 3.0
		angular_velocity += Vector3.UP.cross(-_way) * 9.0
	_play(&"prop_metal_hit", at, 4.0)
	_hiss_sound()
	if NetShare.online() and has_meta(&"net_hash"):
		NetShare.tell(self, &"net_blast", [])

## Guest: the valve broke at the host. The flight itself comes over the net.
func net_blast() -> void:
	spent = true
	_hiss_sound()

func _hiss_sound() -> void:
	if Sfx.exists(&"prop_bottle_hiss"):
		Sfx.play_at(self, global_position, &"prop_bottle_hiss", &"", 0.06, 3.0)
	else:
		HazardKit.sfx(self, global_position, "hazard_press_hiss", 4.0, 0.12)

## The gas leaves through the valve on top, the bottle goes the other way and slowly turns over.
func _fly_off(own: float) -> void:
	_hiss -= own
	_calm = 0.0
	var way := -global_basis.y
	if way.y < -0.6:                       # still upright: no pushing itself into the floor
		way = _way
	linear_velocity += (way * THRUST + Vector3.UP * effective_gravity() * 0.75) * own * local_time.scale
	if global_position.y > _base + CEILING:
		linear_velocity.y = minf(linear_velocity.y, 0.0)
	linear_velocity = linear_velocity.limit_length(TOP * local_time.scale)
	angular_velocity += Vector3(sin(_hiss * 23.0), sin(_hiss * 17.0 + 1.0), sin(_hiss * 29.0 + 2.0)) * 26.0 * own
	angular_velocity = angular_velocity.limit_length(7.0)
	_puff -= own
	if _puff <= 0.0:
		_puff = 0.05
		HazardKit.fx(get_tree(), "dust", global_position + global_basis.y * _half.y, global_basis.y, 0.5)

func _splash(at: Vector3, normal: Vector3) -> void:
	spent = true
	var fx := get_node_or_null(^"/root/FxDirector")
	var decals: Variant = fx.get("decals") if fx != null else null
	var hue: Color = PropCatalog.get_def(prop_kind).get("hue", Color("c59338"))
	if decals != null:
		decals.add("splash", at, normal, 1.7, hue)
		decals.add("splash", at + Vector3(randf_range(-0.7, 0.7), 0.0, randf_range(-0.7, 0.7)).slide(normal), normal, 0.7, hue)
	HazardKit.fx(get_tree(), "dust", at, normal, 0.8)
	Sfx.play_at(self, at, &"prop_paint_splash", &"hit_flesh", 0.08, 2.0)

func _restore() -> void:
	super._restore()
	spent = false
	_hiss = 0.0
	if is_inside_tree():
		rest()

# ---------------------------------------------------------------- walked into

## Bodies that walk into something loose push it aside instead of stopping at it. `pace` = where they wanted to go, m/s.
static func brush(who: CharacterBody3D, pace: Vector3) -> void:
	for i in who.get_slide_collision_count():
		var thing := who.get_slide_collision(i).get_collider() as LooseProp
		if thing == null or thing.freeze or thing.broken or thing._nudged == Engine.get_physics_frames() or (NetShare.guest() and thing.has_meta(&"net_hash")):
			continue
		var way := -who.get_slide_collision(i).get_normal().slide(Vector3.UP)
		if way.length() < 0.4:
			continue                       # he stands on it
		way = way.normalized()
		var want := clampf(pace.dot(way), 0.0, 7.0) * 60.0 / (60.0 + thing.mass)
		var have := thing.linear_velocity.dot(way)
		if want > have + 0.2:
			thing._nudged = Engine.get_physics_frames()
			thing._wake()
			thing.linear_velocity += way * (want - have)

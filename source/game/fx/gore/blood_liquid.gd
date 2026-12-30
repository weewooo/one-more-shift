extends Node3D
## All liquid blood in the world: one MultiMesh each for stains (blood_surface.gdshader), drops and strings in the air
## (blood_drop.gdshader) and the short red mist of a hit (blood_haze.gdshader).
## Script writes an instance once when it is born. Flying, landing, spreading, running, growing and drying happen in the shaders
## from the age, so a room full of blood costs two or three draw calls and as many uniforms per frame.
## Child of DecalPool: shares its budget, its reset on a new scene or when gore is switched off, and its shift when the streamer
## moves the world (FxDirector.rebase_world moves every visible top-level child of that pool, so this node as a whole).

const FxTex := preload("res://game/fx/fx_textures.gd")
const CAST := 0
const SPLAT := 3
const WALL := 6
const SMEAR := 9
const POOL := 100.0
const BLOBS := 8
const POOL_HALF := 1.6            ## metres from the middle of a pool box to its side
const TRACES := 8                 ## ballistic traces per physics tick, two rays each at most
const DRIFT := 1500.0             ## m the streamer may move this node before its content is written back around the origin
const EDGES := 4                  ## puddles waiting for a look over the edge
const G := 13.0
const TAPS := 8                   ## short jets out of bodies at the same time that stay with their wound
const PIECE := 0.034              ## seconds of one piece of a jet
const PUFFS := 40                 ## clouds of mist at the same time, three behind him and one in front per hit
const PUFF_LIFE := 0.36
const UNDER_BACK := 0.22          ## m behind the exit where the mark below him lies
const UNDER_SECONDS := 6.0        ## a mark takes further hits this long
## Where the thrown core sits in its picture, as a share of the length from the middle (tests/bake_blood_fields.gd).
const ROOT := 0.267               ## wall
const ROOT_CAST := 0.31

var now := 0.0
var placed := 0
var _stains: MultiMesh
var _drops: MultiMesh
var _stain_draw: MultiMeshInstance3D
var _drop_draw: MultiMeshInstance3D
var _haze: MultiMesh
var _haze_draw: MultiMeshInstance3D
var _mist: ShaderMaterial
var _next_puff := 0
var _taps: Array[Dictionary] = []
var _hazy := 0.0                  ## time when the last mist is gone
var _surface: ShaderMaterial
var _soak: ShaderMaterial
var _air: ShaderMaterial
var _splashes := 0                ## slots [0, _splashes) are a ring, the pools follow
var _next := 0
var _next_drop := 0
var _airborne := 0.0              ## time when the last drop has landed
var _pools: Array[Dictionary] = []
var _next_pool := 0
var _pool_image: Image
var _pool_tex: ImageTexture
var _shifted := Vector3.ZERO      ## shifts already written into the content
var _tick := -1
var _traces := 0
var _edges: Array[Dictionary] = []
var _at: Array[Transform3D] = []  ## the stains, own space
var _fresh: Array[Vector4] = []   ## last large splashes: place and time
var _under: Array[Dictionary] = []  ## last marks below somebody: slot, stamp, place (own space), size, time, hits
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	name = "Liquid"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_surface = ShaderMaterial.new()
	_surface.shader = preload("res://game/fx/gore/blood_surface.gdshader")
	_surface.render_priority = -40
	# First darken the floor below every stain, then lay the liquid on top.
	_soak = ShaderMaterial.new()
	_soak.shader = preload("res://game/fx/gore/blood_soak.gdshader")
	_soak.render_priority = -41
	_surface.next_pass = _soak
	_tell(&"fields", FxTex.blood_fields())
	_air = ShaderMaterial.new()
	_air.shader = preload("res://game/fx/gore/blood_drop.gdshader")
	_stain_draw = _layer(BoxMesh.new(), _surface)
	_drop_draw = _layer(_ribbon(), _air)
	_mist = ShaderMaterial.new()
	_mist.shader = preload("res://game/fx/gore/blood_haze.gdshader")
	_mist.set_shader_parameter(&"fields", FxTex.blood_fields())
	var card := QuadMesh.new()
	card.size = Vector2(2, 2)
	_haze_draw = _layer(card, _mist)
	_haze = _haze_draw.multimesh
	_stains = _stain_draw.multimesh
	_drops = _drop_draw.multimesh

func _tell(what: StringName, value: Variant) -> void:
	_surface.set_shader_parameter(what, value)
	_soak.set_shader_parameter(what, value)

func _layer(mesh: Mesh, material: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	var draw := MultiMeshInstance3D.new()
	draw.multimesh = mm
	draw.material_override = material
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	draw.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	draw.custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)
	draw.visible = false
	# The streamer shifts the direct top-level children of the effect groups. Here the parent of both is that child.
	add_child(draw)
	return draw

## A strip along Y from 0 (head) to 1 (tail). The shader turns it towards the camera.
static func _ribbon() -> ArrayMesh:
	const STEPS := 30
	var at := PackedVector3Array()
	var index := PackedInt32Array()
	for i in STEPS + 1:
		at.append(Vector3(-1, float(i) / STEPS, 0))
		at.append(Vector3(1, float(i) / STEPS, 0))
		if i < STEPS:
			index.append_array([i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 3, i * 2 + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = at
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func configure(budget: int) -> void:
	_splashes = clampi(budget * 3 / 4, 0, 96)
	var rows := clampi(budget / 6, 0, 16)
	_stains.instance_count = 0
	_stains.instance_count = _splashes + rows
	_at.resize(_splashes + rows)
	_drops.instance_count = 0
	_drops.instance_count = clampi(budget * 3, 0, 384)
	_haze.instance_count = 0
	_haze.instance_count = PUFFS if budget > 0 else 0
	_pools.clear()
	_pools.resize(rows)
	_pool_image = Image.create(BLOBS + 1, maxi(rows, 1), false, Image.FORMAT_RGBAF)
	_pool_tex = ImageTexture.create_from_image(_pool_image)
	_tell(&"pools", _pool_tex)
	clear()

func clear() -> void:
	var gone := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	_at.fill(gone)
	for mm: MultiMesh in [_stains, _drops, _haze]:
		for i in mm.instance_count:
			mm.set_instance_transform(i, gone)
	for i in _pools.size():
		_pools[i] = {}
	_edges.clear()
	_taps.clear()
	_fresh.clear()
	_under.clear()
	_next = 0
	_next_pool = 0
	_next_drop = 0
	placed = 0
	_airborne = 0.0
	_stain_draw.visible = false
	_drop_draw.visible = false
	_haze_draw.visible = false
	if is_inside_tree() and top_level:
		_shifted += global_position
		global_position = Vector3.ZERO

func count() -> int:
	var n := mini(placed, _splashes)
	for p in _pools:
		n += int(not p.is_empty())
	return n

func pool_count() -> int:
	return _pools.reduce(func(n: int, p: Dictionary) -> int: return n + int(not p.is_empty()), 0)

func _process(dt: float) -> void:
	now += dt
	if not _taps.is_empty():
		_run_taps()
	if top_level and global_position.length_squared() > DRIFT * DRIFT:
		_anchor()
	if _stain_draw.visible:
		_tell(&"now", now)
	if _drop_draw.visible:
		_air.set_shader_parameter(&"now", now)
		if now > _airborne:
			_drop_draw.visible = false
	if _haze_draw.visible:
		_mist.set_shader_parameter(&"now", now)
		if now > _hazy:
			_haze_draw.visible = false

## World to own space. The streamer may have shifted this node.
func _home() -> Transform3D:
	return global_transform.affine_inverse() if is_inside_tree() else Transform3D.IDENTITY

## A long run shifts the world again and again. Far from its origin this node would lose precision and leave its culling box.
func _anchor() -> void:
	var by := global_transform
	for i in _at.size():
		_at[i].origin = by * _at[i].origin
		_stains.set_instance_transform(i, _at[i])
	# What is in the air at this moment is gone, its stain is already placed.
	_drop_draw.visible = false
	_haze_draw.visible = false
	_airborne = 0.0
	for p in _pools:
		if not p.is_empty():
			p.frame = by * (p.frame as Transform3D)
	for e in _edges:
		e.at = by * (e.at as Vector3)
	for i in _fresh.size():
		var at := by * Vector3(_fresh[i].x, _fresh[i].y, _fresh[i].z)
		_fresh[i] = Vector4(at.x, at.y, at.z, _fresh[i].w)
	for u in _under:
		u.at = by * (u.at as Vector3)
	_shifted += global_position
	global_transform = Transform3D.IDENTITY

## How far the streamer has moved the world since the start.
func _shift() -> Vector3:
	return _shifted + (global_position if is_inside_tree() else Vector3.ZERO)

# --- stains -------------------------------------------------------------------------------------------------------------

func _put(i: int, at: Transform3D, birth: float, layer: float, arrive: float, pick: int) -> void:
	_at[i] = _home() * at
	_stains.set_instance_transform(i, _at[i])
	_stains.set_instance_custom_data(i, Color(birth, layer, fposmod(pick * 0.6180339, 1.0), arrive))
	if not _stain_draw.visible:
		_stain_draw.visible = true
		_tell(&"now", now)

## One splash. `size` = width in metres, `along` = direction of flight at the impact (its length does not matter), `delay` until it lands.
## `pick` chooses the shape, by default the next one. Returns the slot, -1 when there is no budget.
func splash(at: Vector3, normal: Vector3, size: float, along := Vector3.ZERO, delay := 0.0, long := 1.0, pick := -1) -> int:
	if _splashes <= 0 or size < 0.02:
		return -1
	var n := normal.normalized() if not normal.is_zero_approx() else Vector3.UP
	if pick < 0:
		pick = placed
	var variant := pick % 3
	var layer := SPLAT + variant
	var down := Vector3.DOWN.slide(n)
	var slide := along.slide(n)
	var share := slide.length() / maxf(along.length(), 0.001)      ## 0 head-on .. 1 grazing
	var forward := slide.normalized()
	var length := size * 1.5
	var origin := at
	var arrive := 0.16
	if down.length_squared() > 0.45 and size > 0.3:
		layer = WALL + variant
		forward = -down.normalized()
		size *= 1.2
		length = size * 1.7
		origin = at - forward * length * ROOT
		arrive = 4.0 + 3.0 * fposmod(pick * 0.7548777, 1.0)
	elif share > 0.35:
		layer = CAST + variant
		length = size * lerpf(1.3, 1.9, smoothstep(0.4, 0.98, share)) * long
		origin = at + forward * length * ROOT_CAST
	else:
		if forward.is_zero_approx():
			forward = n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.FORWARD).normalized()
		forward = forward.rotated(n, fposmod(pick * 0.5698403, 1.0) * TAU)
	var basis_ := Basis(n.cross(-forward), n, -forward)
	var i := _next
	_next = (_next + 1) % _splashes
	placed += 1
	_put(i, Transform3D(basis_ * Basis.from_scale(Vector3(size, 0.26 if layer >= WALL else 0.17, length)), origin), now + delay, layer, arrive, pick)
	return i

## A puddle that grows for about ten seconds. Close ones become one pool with one outline.
func pool(at: Vector3, normal: Vector3, radius: float, delay := 0.0) -> void:
	if _pools.is_empty() or normal.y < 0.80 or radius < 0.03:
		return
	radius = minf(radius, 1.1)
	var row := -1
	var spot := Vector2.ZERO
	for i in _pools.size():
		if _pools[i].is_empty():
			continue
		var q: Vector3 = (_pools[i].frame as Transform3D).affine_inverse() * (_home() * at)
		if absf(q.y) < 0.07 and maxf(absf(q.x), absf(q.z)) < POOL_HALF - radius * 1.25:
			row = i
			spot = Vector2(q.x, q.z)
			break
	if row < 0:
		row = _next_pool
		_next_pool = (_next_pool + 1) % _pools.size()
		var x := normal.cross(Vector3.FORWARD).normalized()
		var frame := Transform3D(Basis(x, normal, x.cross(normal)), at)
		_pools[row] = {"frame": _home() * frame, "blobs": []}
		_put(_splashes + row, Transform3D(frame.basis * Basis.from_scale(Vector3(POOL_HALF * 2.0, 0.13, POOL_HALF * 2.0)), at), now + delay, POOL + row, 0.0, row)
	var blobs: Array = _pools[row].blobs
	if blobs.size() >= BLOBS:
		return
	blobs.append(Vector4(spot.x, spot.y, radius, now + delay))
	_pool_image.set_pixel(0, row, Color(blobs.size(), 0, 0, 0))
	var b: Vector4 = blobs[-1]
	_pool_image.set_pixel(blobs.size(), row, Color(b.x, b.y, b.z, b.w))
	_pool_tex.update(_pool_image)
	if _edges.size() < EDGES:
		_edges.append({"at": (_home() * at), "normal": normal, "radius": radius, "step": 0})

## True when the point stands in a puddle that is still wet.
func wet_at(at: Vector3) -> bool:
	for p in _pools:
		if p.is_empty():
			continue
		var q: Vector3 = (p.frame as Transform3D).affine_inverse() * (_home() * at)
		if absf(q.y) > 0.4:
			continue
		for b: Vector4 in p.blobs:
			if now - b.w < 40.0 and Vector2(q.x - b.x, q.z - b.y).length() < b.z * 0.9:
				return true
	return false

## A wiped trail. Pass the returned slot again to lengthen the same trail instead of placing a new one.
func smear(from: Vector3, to: Vector3, normal: Vector3, width: float, slot := -1) -> int:
	var along := (to - from).slide(normal)
	if _splashes <= 0 or along.length_squared() < 0.0004:
		return slot
	var i := slot
	if i < 0:
		i = _next
		_next = (_next + 1) % _splashes
		placed += 1
	var forward := along.normalized()
	var length := along.length() * 1.12
	_put(i, Transform3D(Basis(normal.cross(-forward), normal, -forward) * Basis.from_scale(Vector3(width, 0.17, length)), (from + to) * 0.5),
			now - 0.1, SMEAR + i % 2, 0.05, i)
	return i

## True when this slot was given to another stain since `stamp` (the value of `placed` when it was taken).
func recycled(stamp: int) -> bool:
	return placed - stamp >= _splashes

# --- in the air -----------------------------------------------------------------------------------------------------------

func _drop(from: Vector3, speed: Vector3, plane: Dictionary, radius: float, stretch: float, snap: float, delay := 0.0, span := 0.0) -> void:
	if _drops.instance_count == 0:
		return
	var i := _next_drop
	_next_drop = (_next_drop + 1) % _drops.instance_count
	var n: Vector3 = plane.normal
	var height := maxf(0.02, n.dot(from - (plane.at as Vector3)))
	_drops.set_instance_transform(i, Transform3D(Basis(speed, n, Vector3(height, radius, stretch)), (_home() * from)))
	_drops.set_instance_custom_data(i, Color(now + delay, _rng.randf(), snap, span))
	_airborne = maxf(_airborne, now + delay + span + 1.7)
	if not _drop_draw.visible:
		_drop_draw.visible = true
		_air.set_shader_parameter(&"now", now)

## The red cloud of a hit, `width` metres at its largest. Behind him three clouds: one at the hole, one that flies ahead and one that
## comes out beside him, otherwise his own body would hide the cloud from the one who shot. In front a single small one.
func mist(at: Vector3, axis: Vector3, power: float, width := 0.6, behind := true) -> void:
	# Drawn first and always: how many clouds there is room for must not change the numbers of the other player.
	var turn := _rng.randf_range(-0.5, 0.5) + (PI if _rng.randf() < 0.5 else 0.0)
	var seeds := [_rng.randf(), _rng.randf(), _rng.randf()]
	if _haze.instance_count == 0:
		return
	var side := axis.cross(Vector3.UP)
	side = side.normalized() if side.length_squared() > 0.001 else Vector3.RIGHT
	var beside := side * cos(turn) + side.cross(axis) * absf(sin(turn))
	var size := width * 0.72 * (0.72 + 0.28 * minf(power, 1.5)) * _reads(at)
	for i in 3 if behind else 1:
		var part: float = [1.0, 0.72, 0.85][i]
		var speed: Vector3 = [axis * 1.8, axis * 6.0 + beside * 1.2, axis * 2.2 + beside * 3.2][i] * (0.75 + 0.25 * power) if behind else axis * 2.2
		var from: Vector3 = at + axis * 0.05 + (beside * 0.10 if i == 2 else Vector3.ZERO)
		_haze.set_instance_transform(_next_puff, Transform3D(Basis(speed, Vector3(size * part, float(seeds[i]), clampf(0.72 + 0.22 * power, 0.6, 1.0)), Vector3.ZERO), _home() * from))
		_haze.set_instance_custom_data(_next_puff, Color(now, PUFF_LIFE * (1.0 if i != 1 else 0.8), 0, 0))
		_next_puff = (_next_puff + 1) % _haze.instance_count
	_hazy = now + PUFF_LIFE
	if not _haze_draw.visible:
		_haze_draw.visible = true
		_mist.set_shader_parameter(&"now", now)

## Far away everything gets a little larger, so that a hit still reads at 20 m.
func _reads(at: Vector3) -> float:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return 1.0 + 0.40 * smoothstep(7.0, 22.0, cam.global_position.distance_to(at)) if cam != null else 1.0

## The mark on the floor right below somebody who was hit. It is there at once and shows where he stood. More hits on the same spot make the
## same mark larger and, from the third on, a puddle, so a long burst does not eat up the places. `far` = metres to the first wall behind.
func under(at: Vector3, axis: Vector3, size: float, far: float, pick: int) -> void:
	if _splashes <= 0 or size < 0.15 or not is_inside_tree():
		return
	var flat := axis.slide(Vector3.UP)
	var from := at + flat.normalized() * minf(UNDER_BACK, far * 0.5) if flat.length_squared() > 0.01 else at
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.25, from + Vector3.DOWN * 2.4, 1))
	if hit.is_empty() or hit.normal.y < 0.7 or not holds(hit.collider):
		return
	var here := _home() * (hit.position as Vector3)
	for u in _under:
		if now - u.time > UNDER_SECONDS or here.distance_to(u.at) > maxf(0.30, float(u.size) * 0.38) or recycled(u.stamp):
			continue
		u.hits += 1
		u.first = maxf(u.first, size)
		u.time = now
		var next := minf(maxf(u.size, size) * 1.14, float(u.first) * 1.55)
		var t := _at[u.slot]
		_at[u.slot] = Transform3D(t.basis * Basis.from_scale(Vector3(next / u.size, 1.0, next / u.size)), t.origin)
		_stains.set_instance_transform(u.slot, _at[u.slot])
		u.size = next
		if u.hits == 3:
			pool(hit.position, hit.normal, next * 0.24, 0.1)
		return
	var stamp := placed
	# It is pressed out, not dropped: faster than a free fall from the chest.
	var delay := clampf((at.y - hit.position.y) * 0.11, 0.02, 0.18)
	var slot := splash(hit.position, hit.normal, size, Vector3.DOWN, delay, 1.0, pick)
	if slot < 0:
		return
	_under.append({"slot": slot, "stamp": stamp, "at": here, "size": size, "first": size, "time": now, "hits": 1})
	if _under.size() > 10:
		_under.pop_front()

## Where blood that leaves here with this speed comes down: {at, normal, time, speed, solid}. Two rays, limited per tick.
func trace(from: Vector3, speed: Vector3) -> Dictionary:
	var guess := {"at": from + Vector3.DOWN * 1.2, "normal": Vector3.UP, "time": 0.0, "speed": speed, "solid": false}
	if not is_inside_tree():
		return guess
	var tick := Engine.get_physics_frames()
	if tick != _tick:
		_tick = tick
		_traces = 0
	if _traces >= TRACES:
		return guess
	_traces += 1
	var space := get_world_3d().direct_space_state
	var a := from
	var t0 := 0.0
	for t1: float in [0.22, 0.95]:
		var b := from + speed * t1 + Vector3.DOWN * (G * 0.5 * t1 * t1)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))
		if not hit.is_empty():
			var t := lerpf(t0, t1, a.distance_to(hit.position) / maxf(a.distance_to(b), 0.001))
			return {"at": hit.position, "normal": hit.normal, "time": t, "speed": speed + Vector3.DOWN * G * t,
				"solid": holds(hit.collider)}
		a = b
		t0 = t1
	return guess

## Glass breaks and loose things move away, a stain would stay behind in the air.
static func holds(collider: Object) -> bool:
	var body := collider as Node
	return body != null and not body is RigidBody3D and not body.is_in_group(&"surface_glass") and StringName(body.get_meta(&"surface", &"")) != &"glass"

## Everything one hit throws: strings and drops in flight, and the stains where they land. `form` is a row of BloodFx.FORMS.
## Returns where the main jet came down. Given back as `known`, the next pulse of the same source flies there without rays or stains.
## `anchor`: the part of the body the short jet stays with while it runs, a falling body takes it along.
## `key` names this hit. Both players pass the same one and get the same pattern, whatever each of them has seen before.
func burst(at: Vector3, dir: Vector3, form: Dictionary, strength: float, known := {}, key := 0, anchor: Node3D = null) -> Dictionary:
	if strength <= 0.01 or _drops.instance_count == 0:
		return {}
	var axis := dir.normalized() if not dir.is_zero_approx() else Vector3.UP
	_rng.seed = key if key != 0 else hash(Vector3i((axis * 256.0).round()))
	var side := axis.cross(Vector3.UP)
	side = side.normalized() if side.length_squared() > 0.001 else Vector3.RIGHT
	var up := side.cross(axis)
	var power := clampf(strength, 0.15, 1.9)
	var lean := deg_to_rad(float(form.spread))
	var planes: Array[Dictionary] = []
	var ways: Array[Vector3] = []
	for i in int(form.rays) if power > 0.45 and known.is_empty() else 1:
		var turn := TAU * (i * 0.382 + _rng.randf() * 0.2)
		var off := lean * (0.0 if i == 0 or form.line else _rng.randf_range(0.45, 0.8))
		var way := (axis + (side * cos(turn) + up * sin(turn) * 0.6) * tan(off) + Vector3.UP * float(form.lift)).normalized()
		var pace: float = lerpf(0.85, 0.05, float(i) / maxi(1, int(form.rays) - 1)) if form.line else 0.75 if i == 0 else _rng.randf_range(0.2, 0.7)
		var speed := way * lerpf(form.slow, form.fast, pace) * (0.75 + 0.25 * power)
		# Drawn before the ray: a ray that finds nothing on one PC must not change the numbers after it.
		var pick := _rng.randi_range(0, 9999)
		var share := 1.0 if i == 0 else _rng.randf_range(0.32, 0.55)
		var land := trace(at, speed) if known.is_empty() else _moved(known)
		planes.append(land)
		ways.append(speed)
		if land.solid and known.is_empty():
			var size: float = form.stain * sqrt(power) * share
			var crowded := _crowded(land.at, size)
			if crowded and size < 0.5:
				continue                # one more small spot on a wet one changes nothing and costs a place
			if crowded:
				# Fresh blood is there already: a floor puddle grows, a wall gets small splashes instead of another full set of runs.
				pool(land.at, land.normal, size * 0.26, land.time)
				size *= 0.36
			splash(land.at, land.normal, size, land.speed, land.time, form.long, pick)
			if i == 0 and size > 0.7:
				pool(land.at, land.normal, size * 0.20, land.time + 0.1)
	var scale_ := 0.55 + 0.45 * minf(power, 1.4)
	for i in roundi(float(form.strings) * scale_):
		var k := i % ways.size()
		var v := _scatter(ways[k], side, up, lean * 0.35) * _rng.randf_range(0.75, 1.1)
		_drop(at, v, planes[k], _rng.randf_range(0.006, 0.011) * float(form.thick), _rng.randf_range(0.45, 1.0) * float(form.stretch), _rng.randf_range(0.20, 0.38))
	for i in roundi(float(form.drops) * scale_):
		var k := i % ways.size()
		var v := _scatter(ways[k], side, up, lean * 0.6) * _rng.randf_range(0.45, 1.2)
		# The pressure is gone after a tenth of a second: what leaves later is slower.
		var late := pow(_rng.randf(), 1.5)
		_drop(at, v * (1.0 - 0.55 * late), planes[k], (0.0042 + 0.008 * pow(_rng.randf(), 3.0)) * float(form.thick), 0.0, 0.0, late * 0.13)
	# The tap that is open for a moment: two strands side by side, the pressure falls and with it the reach.
	var gush: float = form.gush
	if gush > 0.0 and anchor != null and _taps.size() < TAPS:
		var back := anchor.global_transform.affine_inverse()
		planes[0]["shift"] = _shift()
		_taps.append({"src": weakref(anchor), "at": back * at, "way": back.basis * ways[0], "land": planes[0], "start": now, "next": 0.0,
				"span": gush * (0.7 + 0.3 * power), "thick": float(form.thick) * sqrt(scale_)})
	elif gush > 0.0:
		for i in 2:
			var v := _scatter(ways[0], side, up, 0.05) * (1.0 if i == 0 else _rng.randf_range(0.74, 0.90))
			_drop(at, v, planes[0], (0.0105 if i == 0 else 0.0070) * float(form.thick) * sqrt(scale_), 0.62, 1.0, i * 0.02, gush * (0.7 + 0.3 * power) * (1.0 if i == 0 else 0.75))
	if known.is_empty():
		var pick := _rng.randi_range(0, 9999)
		if form.under > 0.0 and power > 0.3:
			var wall: float = at.distance_to(planes[0].at) if planes[0].solid and absf((planes[0].normal as Vector3).y) < 0.5 else 1.0
			under(at, axis, float(form.under) * clampf(sqrt(power), 0.5, 1.25), wall, pick)
		if form.mist > 0.0:
			mist(at, axis, power, form.mist, form.gush <= 0.0)
	planes[0]["shift"] = _shift()
	return planes[0]

## The jets out of bodies: a new piece whenever the last one has left, from where the wound is now.
func _run_taps() -> void:
	for i in range(_taps.size() - 1, -1, -1):
		var tap := _taps[i]
		var src := (tap.src as WeakRef).get_ref() as Node3D
		var age: float = now - tap.start
		if src == null or not src.is_inside_tree() or tap.next >= tap.span:
			_taps.remove_at(i)
			continue
		if age < tap.next:
			continue
		tap.next = maxf(age, tap.next) + PIECE
		var part := clampf(age / tap.span, 0.0, 0.9)
		var push := 1.0 - 0.62 * part
		stream(src.global_transform * (tap.at as Vector3), src.global_basis * (tap.way as Vector3) * push, _moved(tap.land), 0.0105 * float(tap.thick) * (1.0 - 0.45 * part),
				PIECE, 0.62 * PIECE / tap.span / push)

## One piece of a running stream: leaves during the next `span` seconds, losing `fade` of its speed, and joins the pieces before and after.
func stream(from: Vector3, speed: Vector3, land: Dictionary, radius: float, span: float, fade: float) -> void:
	_drop(from, speed, land, radius, clampf(fade, 0.0, 0.9), 0.0, 0.0, span)

func drip(from: Vector3, land: Dictionary) -> void:
	_drop(from, Vector3(_rng.randf_range(-0.1, 0.1), -0.1, _rng.randf_range(-0.1, 0.1)), land, _rng.randf_range(0.007, 0.011), 0.0, 0.0)

## A landing place from an earlier pulse, after the streamer may have shifted the world.
func _moved(land: Dictionary) -> Dictionary:
	var out := land.duplicate()
	out.at = (land.at as Vector3) + _shift() - (land.get("shift", _shift()) as Vector3)
	return out

func _crowded(at: Vector3, size: float) -> bool:
	var here := (_home() * at)
	for mark in _fresh:
		if now - mark.w < 6.0 and here.distance_to(Vector3(mark.x, mark.y, mark.z)) < maxf(size * 0.42, 0.16):
			return true
	if size > 0.25:
		_fresh.append(Vector4(here.x, here.y, here.z, now))
		if _fresh.size() > 8:
			_fresh.pop_front()
	return false

func _scatter(v: Vector3, side: Vector3, up: Vector3, lean: float) -> Vector3:
	return v + (side * _rng.randfn(0.0, 0.6) + up * _rng.randfn(0.0, 0.6)) * tan(minf(lean, 1.2)) * v.length()

# --- over the edge --------------------------------------------------------------------------------------------------------

## One direction of one puddle per tick: where the floor ends inside the puddle, the blood runs down the side and drips.
func _physics_process(_dt: float) -> void:
	if _edges.is_empty():
		return
	var e := _edges[0]
	var n: Vector3 = e.normal
	var out := n.cross(Vector3.FORWARD if absf(n.z) < 0.9 else Vector3.RIGHT).normalized().rotated(n, e.step * PI * 0.5)
	var at := to_global(e.at)
	e.step += 1
	if e.step >= 4:
		_edges.pop_front()
	var space := get_world_3d().direct_space_state
	var beyond: Vector3 = at + out * e.radius * 1.05
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(beyond + n * 0.1, beyond - n * 0.28, 1)).is_empty():
		return
	var face := space.intersect_ray(PhysicsRayQueryParameters3D.create(beyond - n * 0.12, at - n * 0.12, 1))
	if face.is_empty() or absf((face.normal as Vector3).y) > 0.4:
		return
	var width := clampf(e.radius * 1.3, 0.32, 0.8)
	splash(face.position + Vector3.UP * 0.09, face.normal, width, Vector3.ZERO, 1.6)
	var lip: Vector3 = face.position + face.normal * 0.02
	var below := space.intersect_ray(PhysicsRayQueryParameters3D.create(lip, lip + Vector3.DOWN * 6.0, 1))
	if below.is_empty():
		return
	for i in 5:
		var slip: Vector3 = face.normal.cross(Vector3.UP) * _rng.randf_range(-0.3, 0.3) * width
		_drop(lip + slip, face.normal * 0.12, {"at": below.position, "normal": below.normal}, _rng.randf_range(0.010, 0.016), 0.0, 0.0, 2.2 + i * 0.8 + _rng.randf() * 0.4)
	splash(below.position, below.normal, 0.24, Vector3.ZERO, 2.6)

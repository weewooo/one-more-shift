extends RefCounted
## Floors of the zombie map: crisp painted shapes on a calm base. Repairs, cracks, tyre tracks and oil are thin
## opaque facets with torn edges, laid out where the work left them, so nothing repeats and nothing turns soft under the feet.

const Paint := preload("res://game/world/zmap/zmap_paint.gd")
## Height of each layer above the floor. Two layers never share a plane.
const Y := {&"field": 0.002, &"repair": 0.005, &"track": 0.007, &"crack": 0.009, &"oil": 0.011, &"litter": 0.0105}

static func build(m: ZombieMap, id: StringName) -> void:
	match id:
		&"court": _court(m)
		&"canteen": _canteen(m)
		&"street": _street(m)
		&"dock": _dock(m)
		&"hall": _hall(m)
		&"cold": _cold(m)
		&"shed": _shed(m)
		&"rail": _rail(m)
		&"power": _power(m)
		&"boiler": _boiler(m)

static func _rng(at: Vector3) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(at.snapped(Vector3.ONE * 0.01))
	return rng

static func _fan(m: ChunkBase, mat: StringName, centre: Vector3, ring: PackedVector3Array) -> void:
	var e := m._surf(mat)
	var v: PackedVector3Array = e.v
	var n: PackedVector3Array = e.n
	var ix: PackedInt32Array = e.i
	var base := v.size()
	var all := AABB(centre, Vector3.ZERO)
	for p in ring:
		all = all.expand(p)
	var lift := Vector3.UP * ChunkBase._face_lift(m._layers, 2, all) if all.size.y < 0.0005 else Vector3.ZERO
	v.append(centre + lift)
	n.append(Vector3.UP)
	for p in ring:
		v.append(p + lift)
		n.append(Vector3.UP)
	for k in ring.size():
		var next := (k + 1) % ring.size()
		var flip := (ring[k] - centre).cross(ring[next] - centre).y > 0.0
		ix.append_array(PackedInt32Array([base, base + 1 + (next if flip else k), base + 1 + (k if flip else next)]))
	e.v = v
	e.n = n
	e.i = ix

## Opaque patch, long axis along `yaw`. The two long sides are fairly straight, the ends are torn like a dry brush. grow widens
## the same outline, for a rim below it. Without `torn` the ends are only uneven: anything dark or framed with teeth looks like a spiked plate.
static func patch(m: ChunkBase, mat: StringName, at: Vector3, length: float, width: float, yaw := 0.0, grow := 0.0, torn := true) -> void:
	var rng := _rng(at)
	var b := Basis(Vector3.UP, yaw)
	var ring := PackedVector3Array()
	var hl := length * 0.5
	var hw := width * 0.5
	for side: float in [1.0, -1.0]:
		var steps := maxi(4, int(length / 0.45))
		for k in steps + 1:   # long side
			var t := lerpf(-0.86, 0.86, float(k) / steps) * side
			var bow := 1.0 - 0.22 * t * t
			ring.append(Vector3(t * hl, 0, -side * hw * bow * rng.randf_range(0.88, 1.0)))
		var teeth := maxi(3, int(width / 0.16)) if torn else 3
		for k in teeth:       # torn end: long and short bristles in turn
			var w := lerpf(-0.74, 0.74, (k + 0.5) / teeth) * side
			ring.append(Vector3(side * hl * (rng.randf_range(0.93, 1.0) if not torn else (rng.randf_range(0.9, 1.06) if k % 2 == 0 else rng.randf_range(0.74, 0.88))), 0, w * hw))
	for i in ring.size():
		var p := ring[i]
		ring[i] = at + b * (p + p.normalized() * grow)
	_fan(m, mat, at, ring)

## Old repair: darker or paler top layer. No seam drawn round it, an outline turns it into a plate.
static func repair(m: ChunkBase, at: Vector3, length: float, width: float, yaw := 0.0, mat: StringName = &"tarmac_new") -> void:
	patch(m, mat, at + Vector3.UP * Y.repair, length, width, yaw, 0.0, false)

## Repairs, cracks and one oil stain of an ordinary street. list: [x, z, length, width, yaw]. The street is black asphalt: a repair
## in one of the yard tones is far paler than the road and looks like milk glass or a puddle.
static func old_street(m: ChunkBase, list: Array) -> void:
	for i in list.size():
		var r: Array = list[i]
		var p := Vector3(r[0], 0, r[1])
		repair(m, p, r[2], r[3], r[4], &"asphalt_patch")
		crack(m, p + Vector3(1.6, 0, 1.2), r[4] + 1.1, 3.4)
		if i % 2:
			patch(m, &"asphalt_patch", p + Vector3(-1.8, 0, 0.8) + Vector3.UP * Y.oil, 1.6, 1.0, r[4], 0.0, false)

## One flat stain a shade darker than the floor. No black core and no drops, they looked like something set into the ground.
static func oil(m: ChunkBase, at: Vector3, size: float, yaw := 0.0) -> void:
	patch(m, &"tarmac_track", at + Vector3.UP * Y.oil, size * 1.8, size * 1.1, yaw, 0.0, false)

## Strip with straight sides and torn ends along a curve.
static func _strip(m: ChunkBase, mat: StringName, pts: PackedVector3Array, width: float, y: float, rng: RandomNumberGenerator, rough := 0.06) -> void:
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var d := (b - a).normalized()
		var s0 := d.cross(Vector3.UP) if i == 0 else (b - pts[i - 1]).normalized().cross(Vector3.UP)
		var s1 := d.cross(Vector3.UP) if i == pts.size() - 2 else (pts[i + 2] - a).normalized().cross(Vector3.UP)
		var w0 := width * 0.5 * (0.7 if i == 0 else 1.0)
		var w1 := width * 0.5 * (0.7 if i == pts.size() - 2 else 1.0)
		var j := width * rough * rng.randf()
		Paint._quad(m._surf(mat), [a + s0 * w0 + Vector3.UP * y, a - s0 * w0 + Vector3.UP * y, b - s1 * (w1 - j) + Vector3.UP * y, b + s1 * (w1 - j) + Vector3.UP * y])

## Two wheel tracks along a quadratic curve, broken where the tyres lost grip.
static func tracks(m: ChunkBase, a: Vector3, bend: Vector3, b: Vector3, gauge := 1.7, width := 0.26, mat: StringName = &"tarmac_track") -> void:
	var rng := _rng(a + b)
	var length := a.distance_to(bend) + bend.distance_to(b)
	var n := maxi(6, int(length / 0.7))
	for side: float in [-1.0, 1.0]:
		var run := PackedVector3Array()
		var left := rng.randi_range(5, 11)
		for k in n + 1:
			var t := float(k) / n
			var p := a.lerp(bend, t).lerp(bend.lerp(b, t), t)
			var d := (bend - a).lerp(b - bend, t).normalized()
			run.append(p + d.cross(Vector3.UP) * side * gauge * 0.5)
			left -= 1
			if left == 0 or k == n:
				if run.size() > 2:       # two ribs with the groove between them: one solid bar looks like a grey board
					for rib: float in [-0.29, 0.29]:
						var line := PackedVector3Array()
						for q in run.size():
							var along := (run[mini(q + 1, run.size() - 1)] - run[maxi(q - 1, 0)]).normalized()
							line.append(run[q] + along.cross(Vector3.UP) * rib * width)
						_strip(m, mat, line, width * 0.3, Y.track, rng, 0.25)
				run = PackedVector3Array()
				left = rng.randi_range(5, 12)

## Crack that thins out, with side branches.
static func crack(m: ChunkBase, at: Vector3, yaw: float, length: float, width := 0.035, branches := 2) -> void:
	var rng := _rng(at)
	var p := at
	var a := yaw
	var left := length
	var last := p
	while left > 0.0:
		var st := rng.randf_range(0.16, 0.42)
		a = clampf(a + rng.randf_range(-0.6, 0.6), yaw - 0.8, yaw + 0.8)
		p += Vector3(cos(a), 0, sin(a)) * st
		left -= st
		var w := width * clampf(left / length, 0.18, 1.0)
		var s := (p - last).normalized().cross(Vector3.UP) * 0.5
		var w0 := width * clampf((left + st) / length, 0.18, 1.0)
		var up := Vector3.UP * Y.crack
		Paint._quad(m._surf(&"tar"), [last + s * w0 + up, last - s * w0 + up, p - s * w + up, p + s * w + up])
		if branches > 0 and rng.randf() < 0.3:
			crack(m, p, a + (0.9 if rng.randf() < 0.5 else -0.9), left * 0.5, w * 0.7, 0)
			branches -= 1
		last = p

## Paint worn through along a walking line: small torn flakes, dense on the line and lost beside it, never one big patch.
static func wear(m: ChunkBase, at: Vector3, length: float, width: float, yaw: float) -> void:
	var rng := _rng(at)
	var b := Basis(Vector3.UP, yaw)
	for k in int(length * 3.4):
		var side := rng.randfn(0.0, 0.32) * width
		var size := rng.randf_range(0.16, 0.55) * clampf(1.2 - absf(side) / width, 0.4, 1.0)
		patch(m, &"floor_worn", at + b * Vector3(rng.randf_range(-0.5, 0.5) * length, 0.0002 * k, side), size, size * rng.randf_range(0.3, 0.55), yaw + rng.randf_range(-0.35, 0.35))

## Large field of another ground: a big calm outline whose rim is broken by steps and tongues, never round and never soft.
static func field(m: ChunkBase, mat: StringName, at: Vector3, half: Vector2, yaw := 0.0, y := 0.002, seed_ := 0) -> void:
	var rng := _rng(at + Vector3.ONE * seed_)
	var b := Basis(Vector3.UP, yaw)
	var ring := PackedVector3Array()
	var n := maxi(18, int((half.x + half.y) * 3.2))
	var slow := rng.randf_range(0.0, TAU)
	var jut := 0.0
	for k in n:
		var a := TAU * k / n
		# A squared-off ellipse, so that a field reads as something laid down and worn, not as a blot.
		var d := pow(pow(absf(cos(a)), 3.2) + pow(absf(sin(a)), 3.2), -1.0 / 3.2)
		if k % 3 == 0:
			jut = rng.randf_range(-0.10, 0.05)
		var r := d * (0.93 + 0.06 * sin(a * 2.0 + slow) + jut + (rng.randf_range(-0.05, 0.03) if k % 2 else 0.0))
		ring.append(at + b * Vector3(cos(a) * half.x * r, 0, sin(a) * half.y * r) + Vector3.UP * y)
	_fan(m, mat, at + Vector3.UP * y, ring)

## Painted floor with straight sides and chipped corners. Bites show the floor below.
static func coat(m: ChunkBase, mat: StringName, x0: float, x1: float, z0: float, z1: float, y := 0.003) -> void:
	var rng := _rng(Vector3(x0, z0, x1))
	var ring := PackedVector3Array()
	var corners := [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]
	var c := Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5)
	for i in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		var inward := (c - (a + b) * 0.5).normalized()
		var length := a.distance_to(b)
		var t := rng.randf_range(0.3, 0.7)
		ring.append(a.lerp(b, t / length))
		while t < length - 1.0:
			t += rng.randf_range(0.7, 2.6)
			if t > length - 0.6:
				break
			var w := rng.randf_range(0.12, 0.5)
			var deep := rng.randf_range(0.05, 0.22)
			ring.append(a.lerp(b, t / length))
			ring.append(a.lerp(b, (t + w * 0.2) / length) + inward * deep)
			ring.append(a.lerp(b, (t + w * 0.7) / length) + inward * deep * 0.8)
			ring.append(a.lerp(b, minf(1.0, (t + w) / length)))
			t += w
		ring.append(b.lerp(a, rng.randf_range(0.2, 0.5) / length))
	_fan(m, mat, c, ring)

## Pieces of coal that rolled out, thick in the middle, single ones further off. Below ankle height.
static func coal(m: ZombieMap, at: Vector3, half: Vector2) -> void:
	var rng := _rng(at)
	for k in 46:
		var a := rng.randf_range(0.0, TAU)
		var r := pow(rng.randf(), 0.7) * 1.15
		var size := rng.randf_range(0.06, 0.16) * (1.25 - 0.5 * r)
		m.vboxc(at + Vector3(cos(a) * r * half.x, size * 0.35, sin(a) * r * half.y), Vector3(size, size * 0.8, size * 1.1), &"rubber" if k % 5 else &"trim",
			Basis(Vector3(rng.randf(), 1, rng.randf()).normalized(), rng.randf() * TAU))

## Two rails flush with the floor in a dark groove.
static func flush_rails(m: ChunkBase, a: Vector3, b: Vector3, gauge := 1.0) -> void:
	var d := (b - a).normalized()
	var turn := Basis(Vector3.UP, atan2(d.x, d.z))
	for s: float in [-0.5, 0.5]:
		var c := (a + b) * 0.5 + d.cross(Vector3.UP) * s * gauge
		m.vboxc(c + Vector3.UP * 0.004, Vector3(0.2, 0.012, a.distance_to(b) + 0.01), &"tar", turn)
		m.vboxc(c + Vector3.UP * 0.008, Vector3(0.07, 0.016, a.distance_to(b)), &"steel_light", turn)

## Loose sheets in one heap that a draught has pulled apart.
static func papers(m: ChunkBase, at: Vector3, reach: float, n: int, mats := [&"paint_white", &"panel_sand", &"trim_light"]) -> void:
	var rng := _rng(at)
	for k in n:
		var a := rng.randf_range(0.0, TAU)
		var r := reach * pow(rng.randf(), 0.8)
		var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		m.vboxc(at + Vector3(cos(a) * r, Y.litter + 0.002 * (k % 5), sin(a) * r * 0.6), Vector3(0.3, 0.004, 0.21), mats[k % mats.size()], b)

## Flat concrete strip along a wall with a drawn joint every two metres and a dark gutter line towards the yard.
static func apron(m: ZombieMap, a: Vector3, b: Vector3, width: float, inward: Vector3) -> void:
	var along := absf(b.x - a.x) > absf(b.z - a.z)
	var length := a.distance_to(b)
	var mid := (a + b) * 0.5 + inward * width * 0.5
	m.vboxc(mid + Vector3.UP * 0.008, Vector3(length, 0.016, width) if along else Vector3(width, 0.016, length), &"concrete")
	var edge := (a + b) * 0.5 + inward * (width + 0.07)
	m.vboxc(edge + Vector3.UP * 0.005, Vector3(length, 0.010, 0.14) if along else Vector3(0.14, 0.010, length), &"tar")

static func _cone(m: ZombieMap, at: Vector3, fallen := false, yaw := 0.0) -> void:
	var b := Basis(Vector3.UP, yaw) * (Basis(Vector3.RIGHT, 1.38) if fallen else Basis.IDENTITY)
	var o := at + Vector3.UP * (0.15 if fallen else 0.0)
	m.vboxc(o + b * Vector3(0, 0.02, 0), Vector3(0.34, 0.04, 0.34), &"rubber", b)
	m.vcyl(o + b * Vector3(0, 0.04, 0), 0.115, 0.46, &"car_b", 8, b, 0.03)
	m.vcyl(o + b * Vector3(0, 0.22, 0), 0.085, 0.1, &"paint_white", 8, b, 0.066)

## Gate Court. Lorries came through the main gate and swung round to the dock door. Dark tarmac in the drive, bare trodden earth along the
## west side where nobody drove, a pale concrete slab in front of the gatehouse.
static func _court(m: ZombieMap) -> void:
	apron(m, Vector3(-10, 0, 31), Vector3(12, 0, 31), 1.3, Vector3.BACK)
	apron(m, Vector3(-10, 0, 32.44), Vector3(-10, 0, 55), 1.0, Vector3.RIGHT)
	apron(m, Vector3(12, 0, 32.44), Vector3(12, 0, 55), 1.0, Vector3.LEFT)
	field(m, &"dirt_dark", Vector3(-6.4, 0, 49.6), Vector2(3.0, 5.6), 0.08, 0.002)
	field(m, &"dirt", Vector3(-6.7, 0, 49.8), Vector2(2.5, 4.9), 0.08, 0.003)
	field(m, &"slab_pale", Vector3(5.0, 0, 36.0), Vector2(4.6, 2.2), 0.0, 0.003)
	field(m, &"dirt", Vector3(9.4, 0, 52.4), Vector2(1.9, 2.4), 0.4, 0.003)
	tracks(m, Vector3(0.6, 0, 54.6), Vector3(0.2, 0, 44.4), Vector3(10.6, 0, 45.6), 1.75, 0.3)
	tracks(m, Vector3(2.2, 0, 54.4), Vector3(2.6, 0, 47.0), Vector3(1.2, 0, 40.4), 1.6, 0.24)
	repair(m, Vector3(-1.9, 0, 39.6), 4.2, 1.5, 0.35)
	repair(m, Vector3(6.4, 0, 43.4), 3.0, 1.2, -0.5, &"tarmac_old")
	repair(m, Vector3(-1.4, 0, 51.4), 2.6, 1.6, 0.15, &"tarmac_old")
	repair(m, Vector3(6.4, 0, 50.6), 3.8, 1.1, 1.2)
	for k: Array in [[0.4, 40.4, 0.7, 5.2, 0.045], [-3.0, 45.6, 1.1, 4.0, 0.035], [9.8, 38.0, 2.3, 4.4, 0.04], [5.2, 53.6, -1.9, 3.6, 0.035], [-8.6, 36.6, 0.2, 3.4, 0.035]]:
		crack(m, Vector3(k[0], 0, k[1]), k[2], k[3], k[4], 3)
	oil(m, Vector3(3.0, 0, 46.0), 0.5, 1.4)
	Paint.band(m, Vector3(2.6, 0, 38.0), Vector3(7.6, 0, 38.0), 0.2)
	Paint.band(m, Vector3(5.2, 0, 47.9), Vector3(10.8, 0, 47.9), 0.13)
	papers(m, Vector3(1.6, 0, 33.6), 1.4, 9)
	for c: Array in [[Vector3(2.5, 0, 38.4), false], [Vector3(-0.1, 0, 36.9), true], [Vector3(-2.4, 0, 50.0), false], [Vector3(8.6, 0, 41.7), false], [Vector3(10.2, 0, 50.7), true]]:
		_cone(m, c[0], c[1], (c[0] as Vector3).x)

## Canteen: cream tiles, green tiles framing the kitchen side and a checkered strip to the counter.
static func _canteen(m: ZombieMap) -> void:
	# The kitchen behind the counter has its own red-brown tiles
	m.vbox(Vector3(-22.4, 0, 52.4), Vector3(14.0, 0.006, 5.0), &"tiles_red")
	m.vbox(Vector3(-22.4, 0, 49.85), Vector3(14.0, 0.008, 0.12), &"trim_light")
	for row in 3:
		for i in 30:
			if (i + row) % 2 == 0:
				m.vbox(Vector3(-29.95 + i * 0.5, 0.0, 44.0 + row * 0.5), Vector3(0.49, 0.006, 0.49), &"floor_green")
	for x: float in [-30.6, -14.4]:
		m.vbox(Vector3(x, 0, 37.6), Vector3(0.5, 0.006, 11.6), &"floor_green")
	m.vbox(Vector3(-22.5, 0, 31.5), Vector3(16.0, 0.006, 0.5), &"floor_green")
	# Spilled soup, sheets from the notice board
	field(m, &"spill", Vector3(-25.2, 0, 41.6), Vector2(0.9, 0.55), 0.5, 0.009)
	papers(m, Vector3(-19.6, 0, 37.2), 1.5, 10)
	papers(m, Vector3(-27.0, 0, 36.6), 1.0, 6)
	crack(m, Vector3(-16.6, 0, 42.4), 2.4, 3.2, 0.03)

static func _street(m: ZombieMap) -> void:
	for s: float in [-1.0, 1.0]:
		m.vboxc(Vector3(-45.0 + s * 6.9, 0.007, 22), Vector3(0.2, 0.018, 65.8), &"concrete_dark")
	field(m, &"dirt_dark", Vector3(-45.0, 0, 20.8), Vector2(2.3, 5.2), 0.0, 0.002)
	field(m, &"dirt", Vector3(-45.0, 0, 20.6), Vector2(1.9, 4.6), 0.0, 0.003)
	field(m, &"tarmac_old", Vector3(-43.6, 0, 46.4), Vector2(3.6, 4.4), 0.1, 0.003)
	field(m, &"tarmac_new", Vector3(-47.0, 0, 6.8), Vector2(3.0, 3.6), -0.1, 0.003)
	tracks(m, Vector3(-47.2, 0, 54), Vector3(-47.4, 0, 30), Vector3(-46.6, 0, -9), 1.6)
	tracks(m, Vector3(-42.6, 0, 52), Vector3(-42.2, 0, 24), Vector3(-43.0, 0, 0), 1.6, 0.22)
	for r: Array in [[-48.0, 46.0, 3.6, 1.4, 1.4], [-41.6, 33.0, 4.6, 1.3, 1.7], [-48.4, 14.5, 3.2, 1.3, 1.4], [-42.0, 1.0, 4.0, 1.3, 1.2]]:
		repair(m, Vector3(r[0], 0, r[1]), r[2], r[3], r[4], &"tarmac_new" if r[1] > 20 else &"tarmac_old")
	for k: Array in [[-50.6, 40.0, 0.4, 5.0], [-44.6, 27.0, 1.2, 5.5], [-39.6, 18.0, 2.6, 4.2], [-49.8, 4.0, 0.7, 4.6], [-43.0, -5.6, 2.2, 3.6]]:
		crack(m, Vector3(k[0], 0, k[1]), k[2], k[3], 0.04)
	oil(m, Vector3(-44.0, 0, 38.0), 0.6, 0.8)
	papers(m, Vector3(-42.4, 0, 14.8), 1.6, 12, [&"panel_sand", &"paint_white", &"trim_light"])
	papers(m, Vector3(-37.6, 0, 47.4), 1.2, 7)

## Loading Dock: tarmac lanes, a pale container apron in the middle and earth washed in from the south wall.
static func _dock(m: ZombieMap) -> void:
	field(m, &"slab_pale", Vector3(34.2, 0, 37.4), Vector2(8.6, 3.6), 0.0, 0.002)
	field(m, &"slab_pale", Vector3(35.6, 0, 48.4), Vector2(5.4, 2.7), 0.0, 0.002)
	field(m, &"dirt_dark", Vector3(24.0, 0, 52.4), Vector2(7.0, 2.7), 0.04, 0.002)
	field(m, &"dirt", Vector3(23.6, 0, 52.9), Vector2(6.2, 2.1), 0.04, 0.003)
	field(m, &"dirt", Vector3(34.6, 0, 20.4), Vector2(4.6, 1.3), -0.03, 0.003)
	tracks(m, Vector3(17.0, 0, 46.0), Vector3(30, 0, 47.0), Vector3(45.0, 0, 37.0), 1.8, 0.3)
	tracks(m, Vector3(22.0, 0, 22.0), Vector3(23, 0, 36.0), Vector3(44.0, 0, 33.6), 1.8, 0.3)
	repair(m, Vector3(21.0, 0, 30.6), 4.2, 1.6, 0.4)
	repair(m, Vector3(28.6, 0, 44.6), 3.4, 1.3, -0.3, &"tarmac_old")
	repair(m, Vector3(36.0, 0, 29.0), 3.8, 1.4, 1.1)
	for k: Array in [[20.0, 30.0, 0.6, 5.0], [32.0, 41.0, 0.2, 5.6], [28.0, 49.0, -0.5, 4.4], [44.0, 30.0, 2.5, 4.4], [18.0, 42.0, 0.9, 4.0]]:
		crack(m, Vector3(k[0], 0, k[1]), k[2], k[3], 0.04)
	oil(m, Vector3(39.0, 0, 36.0), 0.9, 0.3)
	oil(m, Vector3(29.6, 0, 32.2), 0.7, 1.0)
	papers(m, Vector3(33.4, 0, 30.4), 1.5, 9, [&"panel_sand", &"packing_board", &"paint_white"])

## Sorting Hall: green painted walkways round both lines, red bays under the machines, bare floor worn through where people turned.
static func _hall(m: ZombieMap) -> void:
	for x: float in [-15.55, -3.95]:
		coat(m, &"floor_red", x - 5.0, x + 5.0, 4.9, 11.1, 0.002)
	coat(m, &"floor_green", -22.6, 3.2, 1.9, 4.6, 0.003)
	coat(m, &"floor_green", -22.6, 3.2, 11.4, 14.0, 0.003)
	coat(m, &"floor_green", -22.8, -20.8, 4.6, 11.4, 0.003)
	coat(m, &"floor_green", 1.4, 3.4, 4.6, 11.4, 0.003)
	for z: float in [1.8, 4.7, 11.3, 14.1]:
		Paint.band(m, Vector3(-22.6, 0, z), Vector3(3.2, 0, z), 0.11)
	# Trolley rails let into the floor, from the canteen side to the dock door
	flush_rails(m, Vector3(-30.4, 0, 24.8), Vector3(-1.0, 0, 24.8))
	flush_rails(m, Vector3(-1.0, 0, 24.8), Vector3(11.8, 0, 23.0))
	papers(m, Vector3(-14.0, 0, 23.9), 1.8, 16, [&"packing_board", &"paint_white", &"panel_sand"])
	for w: Array in [[-21.6, 3.2, 1.7, 1.0, 0.7], [2.2, 12.8, 1.5, 1.1, -0.6], [-9.8, 3.2, 2.2, 0.8, 0.05], [-9.8, 12.8, 1.8, 0.7, 0.0], [2.4, 7.4, 0.8, 1.7, 0.1]]:
		wear(m, Vector3(w[0], 0.006, w[1]), maxf(w[2], w[3]) * 2.8, minf(w[2], w[3]) * 0.8, w[4] + (PI * 0.5 if w[3] > w[2] else 0.0))
	coat(m, &"floor_dark", -29.0, -22.4, 11.8, 16.8, 0.002)
	tracks(m, Vector3(11.4, 0, 23.0), Vector3(-2.0, 0, 24.6), Vector3(-19.6, 0, 25.6), 1.1, 0.16, &"track_soft")
	tracks(m, Vector3(8.8, 0, 20.0), Vector3(8.6, 0, 8.0), Vector3(-6.0, 0, -1.0), 1.1, 0.16, &"track_soft")
	oil(m, Vector3(-1.8, 0, 14.9), 0.7, 0.3)
	oil(m, Vector3(-17.2, 0, 3.0), 0.5, 1.2)
	field(m, &"spill", Vector3(7.4, 0, 14.2), Vector2(1.2, 0.7), 0.4, 0.009)
	papers(m, Vector3(-19.2, 0, 0.8), 1.7, 14)
	papers(m, Vector3(-25.6, 0, 17.4), 1.3, 10)
	papers(m, Vector3(0.6, 0, -2.4), 1.5, 9, [&"packing_board", &"paint_white", &"panel_sand"])
	for k: Array in [[-28.0, 24.0, 0.4, 5.0], [8.0, 1.0, 1.9, 4.0], [-12.0, 25.4, 0.1, 4.2]]:
		crack(m, Vector3(k[0], 0, k[1]), k[2], k[3], 0.03)

## Cold Store: icy tiles, one marked way. Rime and meltwater lie under the evaporators and along the outer walls.
static func _cold(m: ZombieMap) -> void:
	# One marked way from the dock door to the Power House door
	coat(m, &"floor_blue", 34.8, 37.2, -7.4, 14.6, 0.002)
	coat(m, &"floor_blue", 34.8, 45.2, -9.4, -7.0, 0.003)
	for l: Array in [[34.7, 14.6, 34.7, -9.5], [37.3, 14.6, 37.3, -6.9], [37.3, -6.9, 45.3, -6.9], [34.7, -9.5, 42.6, -9.5]]:
		Paint.band(m, Vector3(l[0], 0, l[1]), Vector3(l[2], 0, l[3]), 0.1, 0.014, &"paint_white")
	for r: Array in [[20.0, 1.8, 1.7, 1.1, 0.2], [50.0, 1.8, 1.6, 1.1, -0.3], [33.4, 1.8, 1.2, 1.0, 0.1], [17.0, -7.6, 0.8, 1.8, 0.0], [54.0, 6.4, 0.8, 2.2, 0.0]]:
		field(m, &"rime", Vector3(r[0], 0, r[1]), Vector2(r[2], r[3]), r[4], 0.007)
	tracks(m, Vector3(36.4, 0, 14.0), Vector3(36.2, 0, 2.0), Vector3(43.6, 0, -8.6), 1.1, 0.16, &"track_soft")
	papers(m, Vector3(29.6, 0, -8.8), 1.3, 8)

## Engine Shed: oily dark floor, red-brown machine bays, a pale worn path along the track.
static func _shed(m: ZombieMap) -> void:
	coat(m, &"floor_red", -46.2, -34.6, -36.4, -34.6, 0.002)
	coat(m, &"floor_sand", -54.4, -47.6, -21.8, -17.6, 0.002)
	coat(m, &"floor_sand", -35.4, -28.0, -23.8, -17.6, 0.002)
	field(m, &"ballast", Vector3(-39.0, 0, -26.0), Vector2(15.8, 1.55), 0.0, 0.003)
	for z: float in [-24.2, -27.8]:
		Paint.band(m, Vector3(-54.0, 0, z), Vector3(-24.0, 0, z), 0.12)
	for w: Array in [[-45.0, -21.8, 2.2, 1.1, 0.1], [-26.6, -28.4, 1.5, 2.6, 0.1]]:
		wear(m, Vector3(w[0], 0.005, w[1]), maxf(w[2], w[3]) * 2.8, minf(w[2], w[3]) * 0.8, w[4] + (PI * 0.5 if w[3] > w[2] else 0.0))
	for o: Array in [[-44.6, -22.6, 1.3, 0.2], [-33.8, -20.8, 0.9, 1.0], [-36.8, -29.8, 1.1, -0.3], [-28.6, -33.4, 0.8, 0.5], [-52.0, -25.0, 0.7, 1.4]]:
		oil(m, Vector3(o[0], 0, o[1]), o[2], o[3])
	papers(m, Vector3(-27.0, 0, -31.4), 1.2, 7)
	crack(m, Vector3(-53.0, 0, -29.8), 0.3, 4.6, 0.035)
	crack(m, Vector3(-30.0, 0, -17.0), 2.8, 4.0, 0.035)

## Rail Yard: warm ballast under both tracks, pale aprons for the running lanes, dark cinders by the tower.
static func _rail(m: ZombieMap) -> void:
	for z: float in [-26.5, -39.5]:
		field(m, &"dirt_dark", Vector3(3.5, 0, z), Vector2(22.6, 2.9), 0.0, 0.002, 1)
		field(m, &"ballast", Vector3(3.5, 0, z), Vector2(22.4, 2.45), 0.0, 0.003, 2)
	field(m, &"cinder", Vector3(18.6, 0, -50.0), Vector2(4.6, 3.6), 0.2, 0.014)
	field(m, &"dirt", Vector3(-16.4, 0, -33.4), Vector2(1.9, 3.6), 0.0, 0.003)
	field(m, &"dirt", Vector3(21.6, 0, -31.0), Vector2(3.4, 2.0), 0.1, 0.003)
	for r: Array in [[-13.6, -32.6, 3.4, 1.6, 1.4], [16.6, -33.4, 3.4, 1.2, 1.3]]:
		repair(m, Vector3(r[0], 0, r[1]), r[2], r[3], r[4], &"tarmac_old")
	for k: Array in [[-10.0, -34.0, 0.4, 3.0], [15.0, -30.6, 1.0, 3.0], [22.0, -45.0, 2.9, 4.8]]:
		crack(m, Vector3(k[0], 0, k[1]), k[2], k[3], 0.04)
	oil(m, Vector3(-9.0, 0, -29.6), 0.8, 0.2)
	oil(m, Vector3(15.4, 0, -42.6), 0.7, 1.2)
	# The aprons: an old siding let into the concrete, a loading box, repairs, water that stands where the slabs sank
	flush_rails(m, Vector3(-19.0, 0, -20.6), Vector3(26.0, 0, -20.6), 1.5)
	flush_rails(m, Vector3(-4.0, 0, -47.6), Vector3(26.0, 0, -46.6), 1.5)
	for y: Array in [[-12.6, -17.6, -4.8, 2.6], [4.0, -17.8, 7.0, 2.2]]:
		for e: float in [0.0, 1.0]:
			Paint.band(m, Vector3(y[0], 0, y[1] - e * y[3]), Vector3(y[0] + y[2], 0, y[1] - e * y[3]), 0.13)
			Paint.band(m, Vector3(y[0] + e * y[2], 0, y[1]), Vector3(y[0] + e * y[2], 0, y[1] - y[3]), 0.13)
	for r: Array in [[-6.2, -19.0, 3.6, 1.7, 0.1, &"tarmac_new"], [6.8, -22.0, 3.0, 1.2, -0.1, &"tarmac_old"], [-14.6, -47.6, 3.0, 1.6, 0.2, &"tarmac_new"], [3.0, -50.2, 4.0, 1.3, 0.0, &"concrete_dark"]]:
		repair(m, Vector3(r[0], 0.013, r[1]), r[2], r[3], r[4], r[5])
	field(m, &"dirt", Vector3(-17.4, 0, -49.0), Vector2(1.6, 4.6), 0.0, 0.015)
	tracks(m, Vector3(13.0, 0.01, -17.0), Vector3(2.0, 0.01, -18.6), Vector3(-15.0, 0.01, -22.0), 1.7, 0.24, &"track_soft")
	tracks(m, Vector3(-16.0, 0.01, -46.0), Vector3(0.0, 0.01, -50.6), Vector3(16.0, 0.01, -46.4), 1.7, 0.24, &"track_soft")
	papers(m, Vector3(8.0, 0.95, -32.0), 1.0, 8)

## Power House: a red machine island, green deck lanes, chequered plate in front of the switches.
static func _power(m: ZombieMap) -> void:
	coat(m, &"floor_red", 38.6, 46.4, -39.8, -24.6, 0.002)
	for x: float in [37.8, 47.2]:
		Paint.band(m, Vector3(x, 0, -40.6), Vector3(x, 0, -23.8), 0.14)
	for z: float in [-40.6, -23.8]:
		Paint.band(m, Vector3(37.8, 0, z), Vector3(47.2, 0, z), 0.14)
	coat(m, &"floor_green", 31.0, 54.0, -46.0, -43.2, 0.003)
	coat(m, &"floor_green", 48.8, 52.0, -43.2, -19.0, 0.003)
	coat(m, &"floor_green", 33.0, 36.2, -43.2, -29.0, 0.003)
	for w: Array in [[34.6, -44.4, 1.6, 1.1, 0.3], [50.4, -30.8, 1.2, 2.2, 0.0], [50.2, -44.6, 1.6, 1.0, -0.2], [43.8, -17.6, 2.6, 1.2, 0.1]]:
		wear(m, Vector3(w[0], 0.006, w[1]), maxf(w[2], w[3]) * 2.8, minf(w[2], w[3]) * 0.8, w[4] + (PI * 0.5 if w[3] > w[2] else 0.0))
	for o: Array in [[40.2, -26.4, 0.9, 0.4], [46.0, -36.2, 1.0, 1.1], [48.6, -23.4, 0.8, 0.2]]:
		oil(m, Vector3(o[0], 0, o[1]), o[2], o[3])
	papers(m, Vector3(37.0, 1.25, -51.6), 1.4, 12)
	papers(m, Vector3(33.4, 0, -33.0), 1.2, 7)
	crack(m, Vector3(31.4, 0, -40.0), 1.2, 4.4, 0.035)

## Boiler Vault: ash and coal dust spread from the firebox doors over a dark floor.
static func _boiler(m: ZombieMap) -> void:
	coat(m, &"floor_red", -38.0, -29.2, -49.8, -45.4, 0.002)
	for a: Array in [[-38.6, -47.5, 1.0, 1.3, 0.0], [-28.6, -47.7, 1.0, 1.3, 0.0], [-46.0, -43.7, 1.9, 1.0, 0.1]]:
		field(m, &"ash", Vector3(a[0], 0, a[1]), Vector2(a[2], a[3]) * 1.25, a[4], 0.004)
		coal(m, Vector3(a[0], 0, a[1]), Vector2(a[2], a[3]))
	Paint.band(m, Vector3(-46.8, 0, -48.8), Vector3(-39.6, 0, -48.8), 0.16)
	tracks(m, Vector3(-46.0, 0, -43.4), Vector3(-41.0, 0, -44.0), Vector3(-38.6, 0, -46.6), 0.7, 0.12, &"track_soft")
	oil(m, Vector3(-51.2, 0, -51.6), 0.8, 0.4)
	papers(m, Vector3(-25.6, 0, -43.2), 1.1, 6)
	crack(m, Vector3(-53.0, 0, -45.6), 0.1, 4.8, 0.035)

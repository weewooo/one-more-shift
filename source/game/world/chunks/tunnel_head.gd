extends RefCounted
## Head of a tunnel in a rock face, one closed body: headwall, two side walls that run into the bank, a slab over them and the rock that
## grows out of the slab up to the height of the hill beside it. Every room with a mine gate uses this one.
## Before, each room set a rock wall made for flat ground on top of its gate. Its foot reached 3 m out into the air, and beside and above
## the gate one looked through between the two pieces.
const Forest := preload("res://game/world/chunks/forest_mesh.gd")
const HallKit := preload("res://game/world/chunks/hall_kit.gd")

const HALF := 3.9          ## half width of the slab
const SLAB := 4.95         ## underside of the slab
const LIP := 2.8           ## how far the slab stands out of the end of the room
## Rock over the slab: [distance from the end of the room, height above the slab as a part of the whole, wander].
const ROCK := [[2.66, -0.012, 0.0], [2.62, 0.075, 0.12], [2.2, 0.16, 0.2], [1.72, 0.2, 0.2], [1.5, 0.37, 0.25], [1.28, 0.52, 0.25], [0.8, 0.57, 0.2], [0.62, 0.77, 0.2], [0.5, 0.95, 0.15], [0.04, 1.0, 0.2]]
## The columns: [distance from the middle of the gate, how far they stand out, how far down they start (metres above the ground)].
const COLUMNS := [[-7.4, 0.02, -0.2], [-6.4, 0.3, 0.0], [-5.3, 0.66, 0.7], [-4.3, 0.95, 1.7], [-3.7, 1.0, 5.45], [-2.4, 1.04, 5.45], [-1.1, 0.96, 5.45], [0.3, 1.0, 5.45], [1.5, 1.05, 5.45], [2.7, 0.98, 5.45], [3.7, 1.0, 5.45], [4.3, 0.95, 1.7], [5.3, 0.66, 0.7], [6.4, 0.3, 0.0], [7.4, 0.02, -0.2]]

## Steep faces: the main one, larger outcrops, single facets that catch the light.
const GREEN := [&"moss_dark", &"rock_dark", &"moss_dark"]
const GREY := [&"rock_dark", &"moss_dark", &"rock"]
const DRY := [&"sandstone", &"sandstone_dark", &"sandstone_light"]

## `z` end of the room, `into` +1/-1 along z into the room, `top` height of the rock over the ground: x-, middle, x+.
## `mats`: they have to be the rock of the hill beside the gate.
static func build(c: ChunkLvl, land: Forest, x: float, z: float, into: float, y := 0.0, top := Vector3(15.5, 15.8, 15.5), mats: Array = GREEN, flat: StringName = &"moss_dark") -> void:
	c.wall_z(z + into * 0.25, x - HALF, x + HALF, y, y + SLAB + 0.1, [x], &"concrete_dark")
	HallKit.mine_gate(c, x, z + into * 0.5, into, y)
	for s: float in [-1.0, 1.0]:
		c.box(Vector3(x + s * (HALF - 0.32), y - 0.2, z + into * (0.5 + LIP - 0.2) * 0.5), Vector3(0.62, SLAB + 0.2, LIP - 0.7), &"concrete_dark")
	for s: float in [-1.0, 1.0]:              # behind the rock, so that no crack beside the side walls looks out into the open
		c.box(Vector3(x + s * (HALF + 0.55), y, z + into * 0.7), Vector3(1.1, SLAB + 0.2, 1.2), mats[0])
		c.box(Vector3(x + s * (HALF + 2.1), y, z + into * 0.4), Vector3(2.4, 2.6, 0.7), mats[0])
	c.box(Vector3(x, y + SLAB, z + into * LIP * 0.5), Vector3(HALF * 2.0 + 0.24, 0.6, LIP - 0.02), &"concrete_dark")
	c.vbox(Vector3(x, y + SLAB - 0.16, z + into * (LIP - 0.42)), Vector3(HALF * 2.0 - 1.3, 0.17, 0.3), &"concrete")
	c.colbox(Vector3(x, y + SLAB + 0.6, z + into * 0.25), Vector3(HALF * 2.0, minf(minf(top.x, top.z), 14.0) - SLAB - 0.6, 0.5))
	_rock(land, x, z, into, y, top, mats, flat)

## The rock that stood over these gates before drew 303 numbers from the dice of the land. They are still drawn, so that every tree and
## every stone of the finished rooms stays where it was.
static func keep_dice(land: Forest) -> void:
	for i in 303:
		land.rng.randf()

static func _rock(land: Forest, x: float, z: float, into: float, y: float, top: Vector3, mats: Array, flat: StringName) -> void:
	var rng := RandomNumberGenerator.new()          # its own, so that the rest of the land stays as it is
	rng.seed = hash([x, z, into])
	var kept := land.rng.state
	var last := PackedVector3Array()
	for i in COLUMNS.size():
		var col: Array = COLUMNS[i]
		var rim := i == 0 or i == COLUMNS.size() - 1
		var out_: float = clampf(col[0] / 7.4, -1.0, 1.0)
		var high := lerpf(top.y, top.x if out_ < 0.0 else top.z, out_ * out_) + (0.0 if rim else rng.randf_range(-0.6, 0.8))
		var from: float = col[2]
		var row := PackedVector3Array()
		for j in ROCK.size():
			var r: Array = ROCK[j]
			var w: float = 0.0 if rim else r[2]
			var up := lerpf(from, high, r[1]) + rng.randf_range(-w, w)
			row.append(Vector3(x + col[0] + rng.randf_range(-w, w), y + up, z + into * maxf(0.03, r[0] * col[1] + rng.randf_range(-w, w) * 0.7)))
		for j in ROCK.size() - 1:
			if i == 0:
				break
			var a := last[j]
			var b := row[j]
			var d := row[j + 1]
			var e := last[j + 1]
			var outcrop := ((i / 2) * 5 + (j / 3) * 3) % 4 == 1
			for t: Array in ([[a, b, d], [a, d, e]] if (i + j) % 2 else [[a, b, e], [b, d, e]]):
				var n := ((t[1] as Vector3) - (t[0] as Vector3)).cross((t[2] as Vector3) - (t[0] as Vector3)).normalized()
				var out := Vector3(0, 0.6, into)
				var mat: StringName = flat if absf(n.y) > 0.6 else (mats[1] if outcrop else mats[2 if (i * 3 + j) % 7 == 0 else 0])
				land.facet(t[0], t[1], t[2], out, mat)
				land.facet(t[0], t[1], t[2], -out, mat, false)          # seen from the room behind, over its lower gate
		last = row
	# Growth on the brow and where the slab carries the rock.
	for i in 7:
		var p := Vector3(x + lerpf(-3.4, 3.4, (i + rng.randf()) / 7.0), y + SLAB + 0.59, z + into * 2.7)
		land.ferns(p, rng.randf_range(0.22, 0.42))
	land.rng.state = kept

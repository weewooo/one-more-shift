class_name GenMath
extends RefCounted
## Exact quarter-turn placement math (no sin/cos, so connector transforms coincide bit for bit).

static func rot(v: Vector3, q: int) -> Vector3:
	for i in posmod(q, 4):
		v = Vector3(v.z, v.y, -v.x)
	return v

static func basis_q(q: int) -> Basis:
	return Basis(rot(Vector3.RIGHT, q), Vector3.UP, rot(Vector3.BACK, q))

static func xform(origin: Vector3, q: int) -> Transform3D:
	return Transform3D(basis_q(q), origin)

static func world_aabb(local: AABB, origin: Vector3, q: int) -> AABB:
	var a := rot(local.position, q) + origin
	var b := rot(local.end, q) + origin
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	return AABB(lo, hi - lo)

## Quarter turn q so that a local entry facing `n_local` points opposite to world exit facing `f_world`.
static func q_for(n_local: Vector3, f_world: Vector3) -> int:
	for q in 4:
		if rot(n_local, q) == -f_world:
			return q
	return -1

static func overlaps(a: AABB, b: AABB, shrink := 0.05) -> bool:
	return a.grow(-shrink).intersects(b.grow(-shrink))

extends RefCounted
## Walls, floors and ceilings of a room as occluders: what stands behind them is not drawn at all. Made of the large flat faces of the
## opaque surfaces that are drawn anyway, so nothing hides behind glass, a grating or an opening. Safe on worker threads.

const LEAST := 1.6                     ## m, both edges of a face. Smaller ones hide too little to pay for their test
const INSET := 0.04                    ## m, faces stay behind the drawn edge: nothing next to it may disappear

## `parts`: [[material, vertices, indices], ...] as in shadow_mesh.gd. Box faces come as four corners with six indices.
static func build(parts: Array, casts: Callable) -> OccluderInstance3D:
	var v := PackedVector3Array()
	var ii := PackedInt32Array()
	for part: Array in parts:
		if not casts.call(part[0]):
			continue
		var from: PackedVector3Array = part[1]
		var index: PackedInt32Array = part[2]
		var k := 0
		while k + 5 < index.size():
			var b := index[k]
			if index[k + 1] != b + 2 or index[k + 2] != b + 1 or index[k + 3] != b or index[k + 4] != b + 3 or index[k + 5] != b + 2:
				k += 3
				continue
			k += 6
			var a := from[b]
			var u := from[b + 1] - a
			var w := from[b + 3] - a
			var wide := u.length()
			var high := w.length()
			if wide < LEAST or high < LEAST or not (a + u + w).is_equal_approx(from[b + 2]):
				continue
			u *= INSET / wide
			w *= INSET / high
			var at := v.size()
			v.append(a + u + w)
			v.append(from[b + 1] - u + w)
			v.append(from[b + 2] - u - w)
			v.append(from[b + 3] + u - w)
			for n: int in [0, 1, 2, 0, 2, 3]:
				ii.append(at + n)
	if ii.is_empty():
		return null
	var shape := ArrayOccluder3D.new()
	shape.set_arrays(v, ii)
	var out := OccluderInstance3D.new()
	out.name = "Occluder"
	out.occluder = shape
	return out

extends RefCounted
## Builders for attachments, in model-space millimetres. The fixed trim of the long guns is part of their models (blender/oms_weapons/base/detail.json).

static func _pad(c: ChunkBase, p: Vector3, size: Vector3, surface: StringName, r := 1.0, b := Basis.IDENTITY) -> void:
	ChunkDress.bevel_box(c, p * 0.001, size * 0.001, surface, r * 0.001, b)

static func _pin(c: ChunkBase, p: Vector3, axis: Vector3, radius: float, surface: StringName, steps := 12) -> void:
	c.vpipe(p * 0.001, (p + axis) * 0.001, radius * 0.001, surface, steps)


## A machined ferrule around a clear bore. The cap faces are annular, never a disc across a sight.
static func _ring(c: ChunkBase, y: float, z: float, r: float, bore: float, length: float, finish: StringName) -> void:
	var surface := c._surf(finish)
	var profile := PackedVector2Array([Vector2(bore, 0), Vector2(r - 0.6, 0), Vector2(r, 0.6),
			Vector2(r, length - 0.6), Vector2(r - 0.6, length), Vector2(bore, length)])
	for i in 28:
		var a := i * TAU / 28.0
		var b := (i + 1) * TAU / 28.0
		var left := Vector3(cos(a), sin(a), 0)
		var right := Vector3(cos(b), sin(b), 0)
		for j in profile.size():
			var p := profile[j]
			var q := profile[(j + 1) % profile.size()]
			var n := ((left + right) * 0.5 * (q.y - p.y) - Vector3.BACK * (q.x - p.x)).normalized()
			var index: int = surface.v.size()
			for v: Vector3 in [left * p.x + Vector3.BACK * p.y, right * p.x + Vector3.BACK * p.y,
					right * q.x + Vector3.BACK * q.y, left * q.x + Vector3.BACK * q.y]:
				surface.v.append((v + Vector3(0, y, z)) * 0.001)
				surface.n.append(n)
			surface.i.append_array(PackedInt32Array([index, index + 2, index + 1, index, index + 3, index + 2]))

extends RefCounted
## Hand-drawn weapon outlines for wall purchases.

# Original side profiles on a 100-unit grid. First stroke traces the outer
# contour, subsequent strokes pick out the action, sight and magazine.
const PROFILES := {
	&"sniper": [
		[1,6, 14,6, 17,3, 26,3, 28,7, 33,7, 33,10, 26,10, 26,16, 33,16, 36,14, 50,14, 54,17, 61,17, 61,10, 53,10, 50,8, 48,8, 48,6, 64,6, 66,4, 94,4, 94,6, 100,6, 100,0, 94,0, 94,2, 65,2, 64,-2, 47,-2, 46,-11, 38,-11, 38,-5, 31,-5, 27,-14, 21,-13, 24,-4, 18,-2, 4,-9, 1,-9, 1,6],
		[34,10,48,10], [4,2,15,2,5,-4,4,2], [30,3,45,3], [53,3,61,3]],
	&"revolver": [
		[18,7, 24,7, 27,11, 32,10, 32,8, 46,8, 48,6, 78,6, 80,9, 83,9, 83,-2, 51,-2, 47,-5, 41,-5, 39,-11, 30,-11, 28,-8, 23,-20, 12,-17, 18,-4, 17,1, 18,7],
		[28,5,45,5,45,-3,28,-3,28,5], [30,1,43,1], [51,1,77,1], [34,-6,36,-9], [19,-5,25,-5]],
	&"smg": [
		[1,6, 4,6, 4,8, 24,8, 27,11, 33,11, 33,8, 70,8, 73,12, 76,12, 76,6, 87,6, 87,4, 97,4, 97,-1, 84,-1, 83,-5, 65,-5, 67,-23, 58,-24, 56,-6, 50,-6, 49,-11, 39,-11, 36,-20, 28,-19, 32,-5, 25,-4, 24,2, 8,2, 5,-9, 1,-9, 1,6],
		[34,4, 52,4], [41,-5, 45,-7], [58,3, 74,3], [60,-18, 66,-17], [77,4, 77,-4]],
	&"pump": [
		[0,4, 19,5, 27,7, 42,7, 46,6, 87,6, 89,8, 91,6, 99,6, 99,3, 90,3, 90,0, 76,0, 74,-3, 54,-3, 52,0, 43,0, 40,-2, 37,-6, 31,-6, 28,-2, 22,-2, 12,-7, 1,-11, 0,4],
		[28,5, 28,0], [32,4, 41,4, 41,2, 32,2], [57,2, 57,-2], [62,2, 62,-2], [67,2, 67,-2], [72,2, 72,-2]],
	&"ar": [
		[0,6, 17,6, 18,4, 25,4, 26,8, 31,8, 32,11, 35,11, 35,8, 71,8, 75,13, 77,13, 77,5, 93,5, 93,6, 99,6, 99,1, 76,1, 74,-3, 53,-3, 54,-10, 59,-17, 51,-21, 46,-13, 44,-6, 40,-6, 38,-9, 32,-9, 29,-17, 23,-16, 27,-4, 25,-1, 17,-1, 5,-8, 0,-8, 0,6],
		[4,3, 14,3, 5,-3, 4,3], [30,4, 44,4], [52,5, 52,-2], [58,3, 70,3], [49,-12, 53,-14]],
	&"carbine": [
		[1,6, 18,6, 18,4, 25,4, 25,8, 32,8, 33,12, 48,12, 51,8, 76,8, 78,11, 80,11, 80,5, 92,5, 92,7, 99,7, 99,-1, 92,-1, 92,1, 81,1, 79,-5, 57,-5, 54,-18, 45,-17, 46,-6, 41,-6, 39,-9, 32,-9, 30,-17, 23,-16, 27,-5, 23,-1, 15,-1, 7,-9, 1,-9, 1,6],
		[34,8, 47,8], [31,4, 48,4], [57,6, 57,-3], [63,4, 74,4], [62,0, 73,0], [47,-13, 54,-14]],
	&"dmr": [
		[0,5, 8,5, 9,7, 22,7, 23,4, 28,4, 29,7, 34,7, 34,10, 27,10, 27,15, 34,15, 37,14, 42,14, 42,16, 46,16, 46,14, 51,14, 56,17, 61,17, 61,10, 50,11, 48,7, 72,7, 73,4, 94,4, 94,5, 100,5, 100,1, 72,1, 70,-2, 54,-2, 52,-12, 45,-12, 45,-4, 40,-4, 38,-7, 33,-7, 31,-14, 25,-13, 28,-4, 22,-1, 5,-8, 0,-8, 0,5],
		[36,10, 48,10], [4,2, 15,2, 5,-4, 4,2], [32,3, 46,3], [56,3, 68,3]],
	&"lmg": [
		[0,7, 15,7, 18,4, 23,4, 24,9, 32,9, 33,12, 55,12, 58,9, 71,9, 73,6, 82,6, 84,10, 86,10, 86,5, 94,5, 94,7, 100,7, 100,1, 82,1, 79,-3, 69,-3, 72,-12, 69,-12, 65,-4, 61,-4, 61,-17, 57,-20, 42,-20, 39,-17, 39,-6, 34,-8, 30,-8, 28,-16, 22,-15, 25,-5, 20,-1, 13,-1, 5,-9, 0,-9, 0,7],
		[29,7, 54,7], [42,-5, 58,-5, 58,-15, 42,-15, 42,-5], [44,-7, 55,-13], [60,5, 68,5]],
}

static func outline(id: StringName) -> ArrayMesh:
	# A broken, dry second pass leaves scuffs alongside the main stroke.
	# Bake once per wall into one opaque surface, without lights or decals.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var pen := SurfaceTool.new()
	pen.begin(Mesh.PRIMITIVE_TRIANGLES)
	var scale_m := 0.0105 if id in [&"ar", &"pump"] else (0.013 if id == &"smg" else 0.016)
	for line: Array in PROFILES[id]:
		var start := Vector3(line[0] - 50, line[1], 0) * scale_m
		for i in range(2, line.size(), 2):
			var stop := Vector3(line[i] - 50, line[i + 1], 0) * scale_m
			var across := start.direction_to(stop).cross(Vector3.BACK)
			var steps := maxi(1, ceili(start.distance_to(stop) / 0.028))
			var a := start
			for n in steps:
				var b := start.lerp(stop, float(n + 1) / steps) + across * rng.randf_range(-0.002, 0.002)
				var width := rng.randf_range(0.006, 0.010)
				_stroke(pen, a, b, across * width, rng.randf_range(0.70, 1.0))
				if rng.randf() < 0.53:
					var scratch := across * width * rng.randf_range(1.3, 1.85)
					_stroke(pen, a + scratch, b + scratch, across * 0.0016, rng.randf_range(0.39, 0.72))
				a = b
			start = stop
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pen.set_material(mat)
	return pen.commit()

static func _stroke(pen: SurfaceTool, a: Vector3, b: Vector3, half: Vector3, pressure: float) -> void:
	pen.set_color(Color(0.78 * pressure, 0.74 * pressure, 0.63 * pressure))
	for point: Vector3 in [a - half, a + half, b + half, a - half, b + half, b - half]:
		pen.add_vertex(point)

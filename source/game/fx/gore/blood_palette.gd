extends RefCounted
## Blood colours for scripts, read from blood.gdshaderinc so shaders, stamps and particles can never drift apart.

const SOURCE := "res://game/fx/gore/blood.gdshaderinc"
static var _set := {}

## Linear colour: &"FRESH" (body of a stain, drops), &"DEEP" (thick middle), &"EDGE" (thin rim).
static func linear(tone: StringName) -> Color:
	if _set.is_empty():
		var find := RegEx.create_from_string("BLOOD_(\\w+) = vec3\\(([^)]+)\\)")
		for hit in find.search_all((load(SOURCE) as ShaderInclude).code):
			var v := hit.get_string(2).split_floats(",")
			_set[StringName(hit.get_string(1))] = Color(v[0], v[1], v[2])
	return _set.get(tone, Color.MAGENTA)

## Exposure: the same red that reads well in a dim hall bleaches to salmon in the sun. 1.0 in shade, lower the more sun
## falls on the spot. One ray per stain or burst, only where a sun shines at all.
const SUN_GAIN := 0.75

static func shade(node: Node3D, at: Vector3, normal: Vector3) -> float:
	if not node.is_inside_tree():
		return 1.0
	var sun := node.get_tree().get_first_node_in_group(&"fx_sun") as DirectionalLight3D
	if sun == null or not sun.is_visible_in_tree() or sun.light_energy < 0.05:
		return 1.0
	var way := sun.global_basis.z
	var fall := way.dot(normal)
	if fall <= 0.02:
		return 1.0
	if sun.shadow_enabled:
		var from := at + normal * 0.05
		if not node.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * 60.0, 1)).is_empty():
			return 1.0
	return 1.0 / (1.0 + SUN_GAIN * sun.light_energy * fall)

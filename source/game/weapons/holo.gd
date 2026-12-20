extends RefCounted
## Compact square-window sight. The clamp uses the same rail datum as the reflex.
const Reflex := preload("res://game/weapons/revolver_reflex.gd")
const RETICLE := preload("res://game/weapons/holo.gdshader")
const CENTER := Vector3(0, 0.023, 0)
const WINDOW := Vector2(0.032, 0.024)

static func mount(model: Node3D) -> void:
	var rail := model.get_node_or_null("RedDot") as Node3D
	if rail == null:
		return
	var root := Node3D.new()
	root.name = "Holo"
	root.visible = false
	root.position = rail.position + Vector3(0, 0.1216, Reflex.CENTER.z)
	model.add_child(root)
	var marker := Marker3D.new()
	marker.name = "SightPoint_Holo"
	marker.position = CENTER
	root.add_child(marker)
	# Shared rail height across receivers, including the sniper's low dovetail.
	var foot := (rail.get_node("Riser") as MeshInstance3D).get_aabb().position.y * 1000.0 - 121.6
	Reflex._plate(root, "Clamp", "Blue steel", PackedVector2Array([
		Vector2(-11,foot+4), Vector2(11,foot+4), Vector2(12,foot), Vector2(-12,foot)]), -30, 30, 0.6)
	for sign_x in [-1, 1]:
		var x := 8.0 * float(sign_x)
		Reflex._plate(root, "Support"+str(sign_x), "Phosphate", PackedVector2Array([
			Vector2(x-3,4),Vector2(x+3,4),Vector2(x+2,foot+2),Vector2(x-2,foot+2)]), -24, 24, 0.45)
		var side := Reflex._plate(root, "Guard"+str(sign_x), "Phosphate", PackedVector2Array([
			Vector2(16,35),Vector2(19,35),Vector2(20,7),Vector2(16,7)]), -16, 16, 0.45)
		side.rotation.y = PI if sign_x < 0 else 0.0
		var dial := Reflex._turned(root, "Trim"+str(sign_x), "Machined edges", 5, [
			Vector3(24,0,0), Vector3(24,3,0), Vector3(28,3,0.3), Vector3(29,2.4,0), Vector3(29,0,0)], 18)
		dial.position.x = x * 0.001
	Reflex._plate(root, "Bridge", "Blue steel", PackedVector2Array([
		Vector2(-20,35),Vector2(-16,39),Vector2(16,39),Vector2(20,35)]), -16,16,0.55)
	Reflex._plate(root, "Emitter", "Blue steel", PackedVector2Array([
		Vector2(-20,11),Vector2(20,11),Vector2(20,4),Vector2(14,-1),
		Vector2(-14,-1),Vector2(-20,4)]), -31,26,0.8)
	var glass := MeshInstance3D.new()
	glass.name = "HoloLens"
	var plane := QuadMesh.new()
	plane.size = WINDOW
	var mat := ShaderMaterial.new()
	mat.shader = RETICLE
	mat.render_priority = 6
	plane.material = mat
	glass.mesh = plane
	glass.position = CENTER
	glass.set_meta(&"reflex_surface", true)
	root.add_child(glass)

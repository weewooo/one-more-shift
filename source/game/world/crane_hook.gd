class_name CraneHook
extends StaticBody3D
## Warehouse crane hook on a cable. Static steel the Q hook can attach to (swing point), and a hazard "hook":
## a launched enemy that touches it dies with tag `environment:hook` (hung up by the crane).
@export var cable_top := 13.9
@export var hazard_type := "hook"

func _ready() -> void:
	add_to_group(&"hazard")
	collision_layer = 1
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.5
	cs.shape = sh
	add_child(cs)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("30363a")
	steel.metallic = 0.8
	steel.roughness = 0.4
	var yellow := StandardMaterial3D.new()
	yellow.albedo_color = Color("c99a2e")
	var cable := CylinderMesh.new()
	cable.top_radius = 0.025
	cable.bottom_radius = 0.025
	var rise := cable_top - global_position.y if is_inside_tree() else 8.0
	cable.height = rise
	cable.material = steel
	var c := MeshInstance3D.new()
	c.mesh = cable
	c.position.y = rise * 0.5
	add_child(c)
	var block := BoxMesh.new()
	block.size = Vector3(0.45, 0.4, 0.3)
	block.material = yellow
	var b := MeshInstance3D.new()
	b.mesh = block
	b.position.y = 0.45
	add_child(b)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.24
	ring.outer_radius = 0.36
	ring.material = steel
	var r := MeshInstance3D.new()
	r.mesh = ring
	r.rotation.x = PI * 0.5
	add_child(r)
	var tip := TorusMesh.new()
	tip.inner_radius = 0.1
	tip.outer_radius = 0.17
	tip.material = steel
	var t := MeshInstance3D.new()
	t.mesh = tip
	t.position = Vector3(0.1, -0.38, 0)
	t.rotation.x = PI * 0.5
	add_child(t)

extends Node3D
## A single luminous hexagonal token. The player has to reach its side of the wall.
const Wave := preload("res://game/modes/survival_wave.gd")
var option: Dictionary
var age := 0.0
var gem: MeshInstance3D

func _ready() -> void:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 6
	mesh.top_radius = 0.23
	mesh.bottom_radius = 0.23
	mesh.height = 0.085
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("57ffb6")
	mat.emission_enabled = true
	mat.emission = mat.albedo_color
	mat.emission_energy_multiplier = 1.4
	mesh.material = mat
	gem = MeshInstance3D.new()
	gem.mesh = mesh
	gem.rotation.x = PI * 0.5
	gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(gem)
	var label := Label3D.new()
	label.position.y = 1.0
	label.text = "PERK  /  " + str(option.name).to_upper()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 34
	label.outline_size = 10
	label.modulate = mat.albedo_color
	label.visibility_range_end = 18.0
	add_child(label)

func collect(player: Node3D, dt: float) -> bool:
	age += dt
	gem.position.y = 0.55 + 0.08 * sin(age * 3.0)
	gem.rotation.y = age * 2.7
	if age >= Wave.TUNE.perk_seconds:
		queue_free()
		return false
	if player.global_position.distance_to(global_position) > Wave.TUNE.perk_radius:
		return false
	var ray := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP, gem.global_position, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

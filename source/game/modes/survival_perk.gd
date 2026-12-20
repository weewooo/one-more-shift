extends Node3D
## Physical pickups remain low to the ground. Only their mesh moves, so an
## alternate perk remains on its own validated patch of floor.
const Wave := preload("res://game/modes/survival_wave.gd")
const PickupModel := preload("res://game/modes/survival_pickup_model.gd")
const MAX_AMMO := &"max_ammo"
const COLORS := {
	"ammo": Color("ffc24e"), "survive": Color("7cffad"), "movement": Color("56e8ff"),
	"lash": Color("ad94ff"), "weapon": Color("62ffc2"), "kick": Color("ff8b67"), "supply": Color("94e6ff")
}
var alternate: Node3D
var option: Dictionary
var age := 0.0
var gem: MeshInstance3D
var _label: Label3D
var _ring: MeshInstance3D
var _glow: StandardMaterial3D
var _reduced := false
var _ammo := false
var _spent := false
var _side := 1.0

func _ready() -> void:
	_ammo = option.id == MAX_AMMO
	_reduced = bool(FxQuality.read_setting(&"flash_reduction"))
	var kind := "ammo" if _ammo else str(option.get("kind", "weapon"))
	var color: Color = COLORS.get(kind, UiStyle.VITAL)
	gem = MeshInstance3D.new()
	gem.mesh = PickupModel.model(kind)
	_glow = gem.mesh.surface_get_material(1).duplicate() as StandardMaterial3D
	_glow.albedo_color = color
	_glow.emission = color
	gem.set_surface_override_material(1, _glow)
	gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(gem)
	var ring_mesh := TorusMesh.new()
	ring_mesh.outer_radius = 0.56 if _ammo else 0.32
	ring_mesh.inner_radius = ring_mesh.outer_radius - 0.017
	ring_mesh.rings = 36
	ring_mesh.ring_segments = 5
	ring_mesh.material = _glow
	_ring = MeshInstance3D.new()
	_ring.mesh = ring_mesh
	_ring.position.y = 0.025
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	_label = Label3D.new()
	_label.position.y = 0.94
	_label.text = "MAX AMMO" if _ammo else str(option.name).to_upper()
	_label.font = UiStyle.head_font()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 48 if _ammo else 36
	_label.outline_size = 9
	_label.modulate = color
	_label.visibility_range_end = 32.0 if _ammo else 17.0
	add_child(_label)
	_side = -1.0 if get_parent().get_script() == get_script() else 1.0
	_present()

static func opacity(seconds: float, lifetime: float) -> float:
	return 1.0 - smoothstep(lifetime - minf(lifetime, 3.0), lifetime, seconds)

func _present() -> void:
	var fade := opacity(age, Wave.TUNE.perk_seconds)
	var pulse := 0.5 if _reduced else 0.5 + 0.5 * sin(age * 3.1)
	gem.position.y = 0.105 + pulse * 0.055
	gem.rotation.y = _side * age * (0.50 if _ammo else 0.85)
	_glow.emission_energy_multiplier = 0.75 + pulse * 1.12
	_ring.scale = Vector3.ONE * (0.96 + pulse * 0.08)
	_ring.transparency = 1.0 - 0.72 * fade
	gem.transparency = 1.0 - fade
	_label.modulate.a = fade

func collect(player: Node3D, dt: float) -> bool:
	if _spent:
		return false
	age += dt
	if age >= Wave.TUNE.perk_seconds:
		queue_free()
		return false
	if is_instance_valid(alternate) and alternate.collect(player, dt):
		option = alternate.option
		_spent = true
		return true
	_present()
	if player.global_position.distance_to(global_position) > Wave.TUNE.perk_radius:
		return false
	var centre := gem.global_position + Vector3.UP * 0.25
	var ray := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP, centre, 1)
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		return false
	_spent = true
	# These slots already have a fixed graphics-preset budget and expire on
	# their own even after the pickup has left the tree.
	HazardKit.fx(get_tree(), "dust" if _reduced else "spark", centre, Vector3.UP, 0.52 if _ammo else 0.3)
	return true

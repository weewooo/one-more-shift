extends RefCounted
## Outfits of the players as their partner sees them. Every seat wears its own: head, cut and colours differ, so two
## players never look alike and neither looks like an enemy. Flat cloth, no camouflage.
const Garments := preload("res://game/enemies/human_kit.gd")
const MUTED := 0.72
const LOOKS: Array[Dictionary] = [
	{   # Yard crew: cream parka, blue trousers, brimmed cap
		"model": "res://assets/characters/mercenary.glb", "cut": 1,
		"c_top": Color("d9cba8"), "c_top2": Color("b8a884"), "c_pants": Color("35506a"), "c_vest": Color("2c4157"),
		"c_pouch": Color("7a5a3c"), "c_glove": Color("7a5a3c"), "c_boot": Color("2b2f38"), "c_helmet": Color("35506a"),
		"c_gear": Color("26313d"), "c_face": Color("3b4654"),
	},
	{   # Salvage crew: brick red jacket, grey trousers, gas mask and broad carrier
		"model": "res://assets/characters/mercenary_b.glb", "cut": 3,
		"c_top": Color("a8483a"), "c_top2": Color("7d352f"), "c_pants": Color("6b6660"), "c_vest": Color("3a3436"),
		"c_pouch": Color("c9b48a"), "c_glove": Color("2f2c30"), "c_boot": Color("2f2a2b"), "c_helmet": Color("8c3b32"),
		"c_gear": Color("2a282d"), "c_face": Color("4b4347"),
	},
	{   # Dock crew: teal overall, sand carrier
		"model": "res://assets/characters/mercenary.glb", "cut": 2,
		"c_top": Color("3f7f7a"), "c_top2": Color("2f625f"), "c_pants": Color("2f5552"), "c_vest": Color("c2a878"),
		"c_pouch": Color("8a7450"), "c_glove": Color("33302c"), "c_boot": Color("2c2a28"), "c_helmet": Color("c2a878"),
		"c_gear": Color("2a3133"), "c_face": Color("38484a"),
	},
	{   # Night crew: plum jacket, light trousers, gas mask
		"model": "res://assets/characters/mercenary_b.glb", "cut": 0,
		"c_top": Color("6d5078"), "c_top2": Color("533d5e"), "c_pants": Color("a59c93"), "c_vest": Color("3b3346"),
		"c_pouch": Color("57506a"), "c_glove": Color("2c2833"), "c_boot": Color("332d38"), "c_helmet": Color("533d5e"),
		"c_gear": Color("292632"), "c_face": Color("453b52"),
	},
]

static func of(id: int) -> Dictionary:
	return LOOKS[posmod(id - 1, LOOKS.size())]   # the host is number 1

## Own material per body. The colour of the player card comes on top, see tint().
static func dress(mesh: MeshInstance3D, look: Dictionary, accent: Color) -> ShaderMaterial:
	var file: String = look.model.get_file()
	EnemySkin.apply(mesh, look.model, &"flanker", false)
	mesh.mesh = Garments.dress(EnemySkin.MESH[file], mesh, mesh.get_node_or_null(mesh.skeleton) as Skeleton3D, look.cut)
	var kit := mesh.material_override.duplicate() as ShaderMaterial
	for key: String in look:
		if key.begins_with("c_"):
			var dye: Color = look[key]
			dye.s *= MUTED   # the grade of the maps adds saturation
			kit.set_shader_parameter(key, dye)
	kit.set_shader_parameter("camo", 0.0)
	kit.set_shader_parameter("detail", 0.16)
	kit.set_shader_parameter("accent", 0.0)   # the armband mask of these meshes is ragged up close
	tint(kit, accent)
	kit.set_shader_parameter("bulk", 0.012 if look.cut >= 2 else 0.0)
	mesh.material_override = kit
	return kit

## The colour of the player card shows on the knee and elbow pads.
static func tint(kit: ShaderMaterial, accent: Color) -> void:
	kit.set_shader_parameter("c_pad", accent.darkened(0.18))

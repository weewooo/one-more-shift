extends RefCounted
## Model surface name -> sRGB base, metallic, roughness. Shared by held and world weapons.
const MATERIALS := {
	"Blue steel": [Color("545f71"), 0.48, 0.61],
	"Machined edges": [Color("8592a0"), 0.58, 0.48],
	"Phosphate": [Color("434c57"), 0.33, 0.72],
	"Polymer": [Color("313942"), 0.02, 0.80],
	"Rubber": [Color("202630"), 0.0, 0.90],
	"Witness paint": [Color("c59338"), 0.0, 0.75],
}

static func for_surface(material_name: String) -> Array:
	return MATERIALS.get(material_name.replace("_", " "), [])

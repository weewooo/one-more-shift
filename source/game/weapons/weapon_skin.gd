class_name WeaponSkin
extends Resource
## One weapon skin as data. Slots, pattern files and rules: docs/UNLOCKS.md. The stock look is no skin at all (null).

@export var id: StringName
@export var title := ""                               ## shown name
@export_range(1, 5) var rarity := 1                   ## 1 quiet to 5 wild; the unlock system decides price and order
@export_group("Palette")
## Real surface colours. Alpha 0 keeps the dark stock finish of that slot.
@export var body := Color(0, 0, 0, 0)
@export var furniture := Color(0, 0, 0, 0)
@export var accent := Color(0, 0, 0, 0)
@export var metal := Color(0, 0, 0, 0)
@export var sight := Color(0, 0, 0, 0)
@export_group("Pattern")
@export var pattern: Texture2D                        ## red, green and blue are the masks of colours a, b and c
@export var pattern_slots: Array[StringName] = [&"body", &"furniture"]
@export_range(0.05, 1.0, 0.01, "suffix:m") var pattern_size := 0.25
@export var pattern_a := Color.GRAY
@export var pattern_b := Color.GRAY
@export var pattern_c := Color.GRAY
@export_group("Surface")
@export_range(0.0, 1.0) var wear := 0.35              ## share of rubbed edges
@export var wear_color := Color("5c666f")
@export_range(-0.3, 0.3) var gloss := 0.0             ## lowers the roughness of painted slots
@export_range(0.0, 1.0) var strokes := 0.5            ## strength of the painted strokes

func colour(slot: StringName) -> Color:
	return get(slot) if slot in [&"body", &"furniture", &"accent", &"metal", &"sight"] else Color(0, 0, 0, 0)

class_name PropCatalog
extends RefCounted
## Lashable / throwable prop kinds (ENV-L1). Every LashableProp with `prop_kind` set takes model, collision, mass and
## behaviour from here. Models: CC0 env props (assets/models/env, see CATALOG.md). Scenes: game/world/props/*.tscn.
##   weight: LIGHT = staggers an enemy it hits, MEDIUM = knocks him down (ragdoll) + heavy damage, HEAVY = kills.
##   surface: impact sound / particles (wood, metal, card, plastic, rubber, fabric).
##   sound: own hit sound in assets/audio/, the one of the surface until it exists.
##   harm: factor on the damage. roll: 1/s of speed lost while it touches something.
##   bounce, friction (0..1), special (see LooseProp), hue (colour of the splash), shape (cylinder, sphere, otherwise the hull of the model or its box): only read by LooseProp, the kind of thing that
##   lies around in the halls. Where they lie: loose_fill.gd.
##   breakable: splinters into pooled debris (PropDebris) on a hard hit or enough bullet damage (`health`).

enum Weight { LIGHT, MEDIUM, HEAVY }

const ENV := "res://assets/models/env/"
const KICK := "res://assets/models/kick/"
const KINDS := {
	&"crate_wood_long":  {"model": ENV + "containers/crate_wood_long.glb",  "mass": 14.0, "weight": Weight.MEDIUM, "surface": &"wood",    "breakable": true,  "health": 45.0, "debris": &"wood"},
	&"crate_wood_large": {"model": ENV + "containers/crate_wood_large.glb", "mass": 24.0, "weight": Weight.MEDIUM, "surface": &"wood",    "breakable": true,  "health": 70.0, "debris": &"wood"},
	&"military_crate":   {"model": ENV + "containers/military_crate.glb",   "mass": 30.0, "weight": Weight.HEAVY,  "surface": &"wood",    "breakable": true,  "health": 90.0, "debris": &"wood"},
	&"plastic_crate":    {"model": ENV + "containers/plastic_crate.glb",    "mass": 3.0,  "weight": Weight.LIGHT,  "surface": &"plastic", "breakable": false, "health": 0.0,  "debris": &""},
	&"cardboard_box":    {"model": ENV + "containers/cardboard_box.glb",    "mass": 2.5,  "weight": Weight.LIGHT,  "surface": &"card",    "breakable": true,  "health": 12.0, "debris": &"card"},
	&"cement_bag":       {"model": ENV + "containers/cement_bag.glb",       "mass": 25.0, "weight": Weight.MEDIUM, "surface": &"fabric",  "breakable": false, "health": 0.0,  "debris": &""},
	&"trash_can_metal":  {"model": ENV + "containers/trash_can_metal.glb",  "mass": 9.0,  "weight": Weight.MEDIUM, "surface": &"metal",   "breakable": false, "health": 0.0,  "debris": &"", "sound": &"prop_bin_clang"},
	&"barrel_steel":     {"model": ENV + "containers/barrel_steel_blue.glb","mass": 20.0, "weight": Weight.MEDIUM, "surface": &"metal",   "breakable": false, "health": 0.0,  "debris": &"", "bounce": 0.25, "friction": 0.45, "roll": 0.22, "sound": &"prop_drum_bong"},
	&"tyre":             {"model": ENV + "street/tyre_old.glb",             "mass": 9.0,  "weight": Weight.LIGHT,  "surface": &"rubber",  "breakable": false, "health": 0.0,  "debris": &"", "bounce": 0.72, "friction": 0.8, "roll": 0.3, "sound": &"prop_tyre_bounce"},
	&"tool_chest":       {"model": ENV + "industrial/tool_chest.glb",       "mass": 45.0, "weight": Weight.HEAVY,  "surface": &"metal",   "breakable": false, "health": 0.0,  "debris": &""},
	&"hand_truck":       {"model": ENV + "industrial/hand_truck.glb",       "mass": 16.0, "weight": Weight.MEDIUM, "surface": &"metal",   "breakable": false, "health": 0.0,  "debris": &""},
	&"flat_cart":        {"model": KICK + "flat_cart.glb",    "mass": 22.0, "weight": Weight.MEDIUM, "surface": &"metal",   "breakable": false, "health": 0.0, "debris": &"", "bounce": 0.1,  "friction": 0.05, "special": &"wheels", "roll": 0.35, "sound": &"prop_cart_hit"},
	&"office_chair":     {"model": KICK + "office_chair.glb", "mass": 11.0, "weight": Weight.LIGHT,  "surface": &"plastic", "breakable": false, "health": 0.0, "debris": &"", "bounce": 0.15, "friction": 0.06, "special": &"castors", "roll": 0.6, "sound": &"prop_chair_roll"},
	&"gas_bottle":       {"model": KICK + "gas_bottle.glb",   "mass": 26.0, "weight": Weight.HEAVY,  "surface": &"metal",   "breakable": false, "health": 0.0, "debris": &"", "bounce": 0.3,  "friction": 0.5,  "special": &"rocket", "shape": &"cylinder", "roll": 0.7, "sound": &"prop_bottle_hit"},
	&"paint_bucket":     {"model": KICK + "paint_bucket.glb", "mass": 6.0,  "weight": Weight.LIGHT,  "surface": &"metal",   "breakable": false, "health": 0.0, "debris": &"", "bounce": 0.2,  "friction": 0.6,  "special": &"paint", "shape": &"cylinder", "hue": Color("c59338")},
	&"football":         {"model": KICK + "football.glb",     "mass": 0.5,  "weight": Weight.LIGHT,  "surface": &"rubber",  "breakable": false, "health": 0.0, "debris": &"", "bounce": 0.82, "friction": 0.7,  "special": &"ball", "shape": &"sphere", "roll": 0.45, "harm": 0.15, "sound": &"prop_ball_bounce"},
	&"trash_bag":        {"model": ENV + "containers/trash_bag.glb",        "mass": 4.0,  "weight": Weight.LIGHT,  "surface": &"fabric",  "breakable": false, "health": 0.0,  "debris": &""},
}

## Damage a thrown prop deals by weight class at ~10 m/s (scaled by speed, see LashableProp.hit_victim).
const DAMAGE := {Weight.LIGHT: 18.0, Weight.MEDIUM: 60.0, Weight.HEAVY: 400.0}
const WEIGHT_TAG := {Weight.LIGHT: "prop_light", Weight.MEDIUM: "prop_medium", Weight.HEAVY: "prop_heavy"}

## Impact sound base per surface (Sfx path relative to res://assets/audio/, generated by blender/props_lash/synth_prop_sfx.py).
const SFX := "../models/props_lash/sfx/"
const SURFACE_SFX := {&"wood": &"prop_wood_hit", &"metal": &"prop_metal_hit", &"card": &"prop_card_hit",
		&"plastic": &"prop_plastic_hit", &"rubber": &"prop_rubber_hit", &"fabric": &"prop_card_hit"}

static func has(kind: StringName) -> bool:
	return KINDS.has(kind)

static func get_def(kind: StringName) -> Dictionary:
	return KINDS.get(kind, {})

static func sfx(name: StringName) -> StringName:
	return StringName(SFX + String(name))

## Scene path of a kind (game/world/props/<kind>.tscn).
static func scene_path(kind: StringName) -> String:
	return "res://game/world/props/%s.tscn" % kind

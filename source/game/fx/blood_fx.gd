class_name BloodFx
extends RefCounted
## The one call for blood. Presentation only: checks the gore setting, never touches damage, and may be called on host and client.
##   BloodFx.hit(actor, point, direction, &"pump", &"arm_l", 1.0)              a shot
##   BloodFx.hit(actor, point, direction, &"limb", &"leg_r", 1.0, stump)       a limb comes off and pulses for a few seconds
## `weapon`: a weapon id (&"pump", &"sniper", &"smg" ...), a wound kind from docs/GORE.md (&"tear", &"slice", &"blast" ...) or &"limb".
## `direction`: flight of the blood, normally that of the shot. `strength`: 0 to 1.9, 1 = a full hit.
## `stump`: a Node3D whose +Y points out of the body. Passing the same one again restarts its pulse, it never pulses twice.

## strings and drops in the air, spread in degrees, speed in m/s, lift of the jet, stain = width in metres where the spray comes down, long = how
## far that stain is drawn out, stretch = how long the strings get, rays = separate stains: beside each other, with `line` one behind the other,
## under = width of the mark right below him, there within a quarter of a second (about 40 % of a width is the closed middle, the rest specks),
## mist = width in metres of the red cloud at its largest, 0 = none, gush = seconds in which a closed thin jet runs, like a tap opened for a moment.
## Measured against GTA (docs/GORE.md, Part 7): cloud and mark below him are what a player sees from 5 to 20 m, everything finer is for close up.
const FORMS := {
	&"pistol": {"strings": 3, "drops": 14, "spread": 12.0, "slow": 2.2, "fast": 5.0, "lift": 0.12, "rays": 1, "stain": 0.70, "long": 0.9, "thick": 0.95, "stretch": 0.13, "line": false, "under": 0.95, "mist": 0.56, "gush": 0.0},
	# Many hits a second: each one smaller, together more than a pistol.
	&"smg": {"strings": 2, "drops": 10, "spread": 13.0, "slow": 2.2, "fast": 5.2, "lift": 0.12, "rays": 1, "stain": 0.60, "long": 0.9, "thick": 0.90, "stretch": 0.13, "line": false, "under": 0.75, "mist": 0.48, "gush": 0.0},
	&"bullet": {"strings": 4, "drops": 18, "spread": 14.0, "slow": 2.8, "fast": 6.4, "lift": 0.14, "rays": 1, "stain": 1.05, "long": 1.1, "thick": 1.0, "stretch": 0.15, "line": false, "under": 1.15, "mist": 0.68, "gush": 0.0},
	# A broad heavy sheet close to the body, thick round drops, no long threads.
	&"shotgun": {"strings": 7, "drops": 32, "spread": 36.0, "slow": 1.8, "fast": 5.8, "lift": 0.14, "rays": 2, "stain": 1.85, "long": 0.85, "thick": 1.15, "stretch": 0.12, "line": false, "under": 1.60, "mist": 0.95, "gush": 0.0},
	# Narrow and fast: long threads and three stains in a row, far behind the target.
	&"sniper": {"strings": 7, "drops": 24, "spread": 4.0, "slow": 4.0, "fast": 13.0, "lift": 0.07, "rays": 3, "stain": 1.55, "long": 1.55, "thick": 1.0, "stretch": 0.20, "line": true, "under": 1.25, "mist": 0.82, "gush": 0.0},
	# One heartbeat out of a stump.
	&"limb": {"strings": 6, "drops": 12, "spread": 9.0, "slow": 1.8, "fast": 3.4, "lift": 0.30, "rays": 1, "stain": 1.10, "long": 1.0, "thick": 1.00, "stretch": 0.16, "line": false, "under": 0.0, "mist": 0.0, "gush": 0.0},
	# What a player sees of his own hit: a puff out of the entry hole, a few drops that fall in front of the feet.
	&"entry": {"strings": 0, "drops": 7, "spread": 24.0, "slow": 0.8, "fast": 2.3, "lift": 0.22, "rays": 1, "stain": 0.42, "long": 0.8, "thick": 1.0, "stretch": 0.10, "line": false, "under": 0.0, "mist": 0.30, "gush": 0.20},
	&"blast": {"strings": 8, "drops": 32, "spread": 62.0, "slow": 3.0, "fast": 8.5, "lift": 0.35, "rays": 3, "stain": 2.30, "long": 1.0, "thick": 1.10, "stretch": 0.15, "line": false, "under": 1.60, "mist": 1.0, "gush": 0.0},
	&"blade": {"strings": 6, "drops": 18, "spread": 22.0, "slow": 3.0, "fast": 6.5, "lift": 0.25, "rays": 2, "stain": 1.80, "long": 1.3, "thick": 1.00, "stretch": 0.20, "line": false, "under": 1.20, "mist": 0.65, "gush": 0.0},
	&"crush": {"strings": 4, "drops": 20, "spread": 48.0, "slow": 1.6, "fast": 4.0, "lift": 0.10, "rays": 2, "stain": 1.80, "long": 0.9, "thick": 1.00, "stretch": 0.11, "line": false, "under": 1.20, "mist": 0.60, "gush": 0.0},
}
const FORM_OF := {
	&"pump": &"shotgun", &"kiln_scatter": &"shotgun", &"shotgun": &"shotgun", &"splitter": &"shotgun", &"tear": &"shotgun",
	&"sniper": &"sniper", &"dmr": &"sniper", &"ridgeback": &"sniper", &"puncture": &"sniper",
	&"pistol": &"pistol", &"smg": &"smg", &"midge": &"smg", &"tacker": &"pistol",
	&"revolver": &"bullet", &"ar": &"bullet", &"carbine": &"bullet", &"lmg": &"bullet", &"bullet": &"bullet", &"impale": &"bullet", &"spikes": &"bullet",
	&"blast": &"blast", &"limb": &"limb", &"entry": &"entry",
	&"slice": &"blade", &"blade": &"blade", &"fan": &"blade", &"roller": &"blade",
	&"crush": &"crush", &"press": &"crush",
}
const DRY: Array[StringName] = [&"shock", &"burn"]      ## these wounds do not bleed
const PART := {&"head": 1.2, &"torso": 1.0, &"arm_l": 0.72, &"arm_r": 0.72, &"leg_l": 0.85, &"leg_r": 0.85}

static func form_of(weapon: StringName) -> Dictionary:
	return FORMS[FORM_OF.get(weapon, &"bullet")]

static func hit(context: Node, at: Vector3, direction: Vector3, weapon: StringName, part: StringName = &"torso", strength := 1.0, stump: Node3D = null) -> void:
	var gore := FxQuality.gore()
	if gore <= 0.01 or weapon in DRY or not at.is_finite() or not is_instance_valid(context) or not context.is_inside_tree():
		return
	var fx := context.get_node_or_null("/root/FxDirector")
	if fx == null or not fx.visuals or fx.impacts == null:
		return
	var force := strength * gore * float(PART.get(part, 1.0))
	fx.impacts.burst(at, direction, weapon, force)
	if stump != null:
		preload("res://game/fx/gore/gore_bleed.gd").spurt(context, stump, force)

## The four shaders that blood draws with (each costs 40 to 70 MB of memory, do not add one), for the loading picture. The stains and the drops are drawn as MultiMeshes with custom data;
## CombatWarm._blood puts one of each on the warm-up stage in exactly that form, a plain mesh would compile other pipelines.
static func warm_materials() -> Array[Material]:
	var out: Array[Material] = []
	for shader: Shader in [preload("res://game/fx/gore/blood_soak.gdshader"), preload("res://game/fx/gore/blood_surface.gdshader"), preload("res://game/fx/gore/blood_drop.gdshader"),
			preload("res://game/fx/gore/blood_haze.gdshader")]:
		var m := ShaderMaterial.new()
		m.shader = shader
		out.append(m)
	return out

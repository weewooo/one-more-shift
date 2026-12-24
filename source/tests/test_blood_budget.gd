extends RefCounted

const Gore := preload("res://game/fx/gore_parts.gd")
const Pump := preload("res://game/data/weapons/pump.tres")
const Sniper := preload("res://game/data/weapons/sniper.tres")
const Smg := preload("res://game/data/weapons/smg.tres")

func run() -> Array:
	var failures: Array = []
	for level: float in [0.0, 0.1, 0.5]:
		if Gore.corpse_part("mixamorig_LeftArm", Pump, level) != 0:
			failures.append("Reduced gore must preserve the rig")
	if Gore.corpse_part("mixamorig_RightForeArm", Pump, 1.0) != 2 or Gore.corpse_part("mixamorig_LeftFoot", Sniper, 1.0) != 3:
		failures.append("Sever only the struck side")
	if Gore.corpse_part("mixamorig_Spine2", Pump, 1.0) != 0 or Gore.corpse_part("mixamorig_Head", Smg, 1.0) != 0:
		failures.append("Keep the rig core and limit detachment to heavy weapons")
	var fx := ImpactFx.new()
	fx.pools = FxPools.new()
	fx.decals = DecalPool.new()
	fx.tuning = load("res://game/fx/data/fx_tuning.tres")
	var quality := FxQuality.load_preset("low")
	var high := FxQuality.load_preset("high")
	if Gore.extra_jets(true, 1.45, quality.blood_slots) != 1 or Gore.extra_jets(true, 1.45, high.blood_slots) != 4:
		failures.append("Blast fan must respect the preset")
	if Gore.extra_jets(false, 0.0, quality.blood_slots) != 0:
		failures.append("Zero intensity emitted an extra jet")
	fx.pools.setup(quality, fx.tuning)
	fx.decals.configure(8, 40.0)
	for i in 50:
		fx.blood(Vector3.UP, Vector3.FORWARD, 0.1, Vector3.ZERO)
	if fx.pools.pools.blood.size() != quality.blood_slots or fx.decals.count() != 0 or fx.decals.liquid.count() != 6:
		failures.append("Repeated impacts exceeded the low preset budget")
	for puff: GPUParticles3D in fx.pools.pools.blood:
		if puff.amount_ratio <= 0.0 or puff.amount_ratio > 0.66:
			failures.append("Low graphics should retain a smaller blood burst")
	fx.decals.free()
	fx.pools.free()
	return failures

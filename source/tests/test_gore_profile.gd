extends RefCounted
## Pure mode selection, projected overkill and shared admission limits.
const P := preload("res://game/fx/gore_profile.gd")
const Trails := preload("res://game/fx/blood_trails.gd")
const RIFLE := preload("res://game/data/weapons/sniper.tres")

func run() -> Array:
	var f := []
	for level: float in [0.0, 0.1, 0.74, NAN]:
		if P.choose(level, true, false, false, false, false, true, false) != P.OFF:
			f.append("Pro must respect the local intensity")
	if P.choose(1.0, false, false, false, false, false, true, false) != P.OFF:
		f.append("Disabled toggle still produces a pro profile")
	if P.choose(1.0, true, true, false, false, false, false, false) != P.OFF:
		f.append("Training has no character enhancement")
	var modes := [
		P.choose(1, true, false, false, false, false, true, false),
		P.choose(1, true, false, true, false, false, true, false),
		P.choose(1, true, false, false, false, true, false, true),
		P.choose(1, true, false, false, false, false, false, true),
		P.choose(1, true, false, false, false, false, false, false),
		P.choose(0.75, true, false, false, true, false, false, true)
	]
	if modes != [P.ARENA, P.ZOMBIE, P.DAILY, P.PUSH, P.ENDLESS, P.ONLINE]:
		f.append("Wrong profile precedence")
	if P.strength(P.ARENA, true) <= P.strength(P.ARENA, false) or P.reach(P.PUSH) <= P.reach(P.DAILY):
		f.append("Expected contrasting ballistic and finisher profiles")
	for mode: StringName in modes:
		if P.part_lifetime(mode, false) > 5.5 or P.part_cap(mode, true) > 6 or P.part_cap(mode, false) > 14:
			f.append("Part lifetime or rigid-body budget exceeded")
	var hit := {"lethal": true, "health_before": 1.0, "distance": 1.0}
	var original := hit.duplicate(true)
	if not P.finisher(hit, RIFLE) or hit != original:
		f.append("Overkill classification must not edit the hit")
	hit.armor = true
	if P.finisher(hit, RIFLE) or P.finisher({"lethal": false, "impact_stage": 3}, RIFLE):
		f.append("Protected or non-lethal contact promoted")
	if not P.finisher({"source": "hazard", "lethal": true}, null):
		f.append("Execution priority lost")
	var budget := P.new()
	for i in 100:
		if budget.admit(P.ZOMBIE, false, 8, 24, 120) != (i == 0):
			f.append("Crowd effect budget failed")
			break
	if not budget.admit(P.ZOMBIE, true, 8, 25, 120) or budget.admit(P.ZOMBIE, true, 8, 26, 120):
		f.append("Missing or repeated priority reservation")
	if not budget.admit(P.ZOMBIE, false, 8, 30, 120) or budget.admit(P.OFF, true, 8, 31, 120):
		f.append("Frame budget did not reset or emitted while inactive")
	if not P.reduced(4) or Trails.PACK_AGES.size() >= Trails.SAMPLE_AGES.size() or Trails.CLOSE_AGES.size() <= Trails.SAMPLE_AGES.size():
		f.append("Expected compact crowd, laptop and arena samples")
	# No display required. Exercise the real GPU ring configuration, including
	# reuse after a mode change without pushing decals or damage events.
	var fx := ImpactFx.new()
	fx.pools = FxPools.new()
	fx.decals = DecalPool.new()
	fx.tuning = preload("res://game/fx/data/fx_tuning.tres")
	var quality := FxQuality.load_preset("high")
	fx.pools.setup(quality, fx.tuning)
	fx.blood(Vector3.UP, Vector3.RIGHT, 1.0, Vector3.INF, Vector3.UP, true, &"concrete", P.DAILY)
	var first := fx.pools.pools.blood[0] as GPUParticles3D
	var mat := first.process_material as ParticleProcessMaterial
	if mat.spread > 8.0 or mat.initial_velocity_max < 11.0:
		f.append("Directional stream missing")
	for i in quality.blood_slots:
		fx.blood(Vector3.UP, Vector3.RIGHT, 0.2)
	if mat.spread != 42.0 or mat.initial_velocity_max >= 5.0 or fx.decals.placed != 0:
		f.append("Particle slot retained a premium override")
	var before: int = fx.pools.emitted.blood
	fx.confirmed_hit(Vector3.UP, Vector3.RIGHT, 0.0, true, true, P.ONLINE)
	if fx.pools.emitted.blood != before:
		f.append("Zero intensity replicated hit emitted blood")
	fx.decals.free()
	fx.pools.free()
	return f

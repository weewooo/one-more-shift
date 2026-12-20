extends RefCounted

func run() -> Array:
	var failures: Array = []
	for preset: String in ["low", "high", "ultra"]:
		var quality := load(FxQuality.PRESETS[preset]) as FxQuality
		var tuning := FxTuning.new()
		var pools := FxPools.new()
		pools.setup(quality, tuning)
		var total := pools.particle_total()
		var fx := ExplosionFx.new()
		fx.setup(pools, null, null, tuning, quality)
		fx.flash_scale = 0.0
		fx.detonate(Vector3.ZERO, tuning.blast_radius, null, null)
		var slot: GPUParticles3D = pools.pools["smoke_column"][0]
		var smoke := slot.process_material as ParticleProcessMaterial
		var ramp := (smoke.color_ramp as GradientTexture1D).gradient
		var pressure := (smoke.radial_velocity_curve as CurveTexture).curve
		if ramp.sample(0).a > 0 or ramp.sample(0.22).a <= 0 or ramp.sample(1).a > 0:
			failures.append(preset + " smoke must fade in and out")
		if pressure.sample(0) <= pressure.sample(0.1) or pressure.sample(0.3) > 0:
			failures.append(preset + " pressure must decay before plume rises")
		var fire: GPUParticles3D = pools.pools["fireball"][0]
		var growth := (fire.process_material.scale_curve as CurveTexture).curve
		if growth.sample(0.28) <= growth.sample(0) or growth.sample(1) >= growth.sample(0.62):
			failures.append(preset + " fire must expand then contract")
		fx.detonate(Vector3.ONE, tuning.blast_radius, null, null)
		fx.detonate(Vector3.UP, tuning.blast_radius, null, null)
		if pools.emitted["smoke_column"] != 2 or pools.emitted["fireball"] != 3 or fx.storm_skips != 1:
			failures.append(preset + " storm budget")
		if pools.particle_total() != total or fx.is_processing():
			failures.append(preset + " pool or reduced flash budget")
		fx.free()
		pools.free()
	return failures

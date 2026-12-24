extends RefCounted
## Headless logic tests for game/fx: presets, budgets, surface detection, decal FIFO, pools, screen fx state, LUT.

func run() -> Array:
	var f := []
	var low := FxQuality.load_preset("low")
	var high := FxQuality.load_preset("high")
	var ultra := FxQuality.load_preset("ultra")
	if not (low.particle_scale < high.particle_scale and high.particle_scale < ultra.particle_scale):
		f.append("particle scale must grow Low < High < Ultra")
	if not (low.decal_max < high.decal_max and high.decal_max < ultra.decal_max):
		f.append("decal budget must grow with preset")
	if low.ssr or low.ssil or low.volfog or not ultra.ssil or not ultra.ssr or not high.volfog:
		f.append("preset feature ladder wrong (Low none, High ssr+volfog, Ultra +ssil)")
	if FxQuality.resolve() == null:
		f.append("resolve returned null")
	var tuning := load("res://game/fx/data/fx_tuning.tres") as FxTuning
	if tuning == null or tuning.light_energy <= 0.0:
		f.append("fx_tuning.tres missing")
	# surfaces
	var n := StaticBody3D.new()
	if FxSurface.of(n) != &"concrete":
		f.append("default surface must be concrete")
	n.add_to_group(&"surface_wood")
	if FxSurface.of(n) != &"wood":
		f.append("group surface_wood not detected")
	var m := StaticBody3D.new()
	m.set_meta(&"surface", &"glass")
	if FxSurface.of(m) != &"glass":
		f.append("meta surface not detected")
	var fl := StaticBody3D.new()
	fl.add_to_group(&"metal_floor")
	if FxSurface.of(fl) != &"metal":
		f.append("metal_floor group should read as metal")
	# decal FIFO
	var dp := DecalPool.new()
	dp.configure(5, 40.0)
	for i in 23:
		dp.add("hole", Vector3(i, 0, 0), Vector3.UP, 0.3)
	if dp.count() != 5 or dp.placed != 23:
		f.append("decal pool must recycle at its budget (count %d placed %d)" % [dp.count(), dp.placed])
	dp.configure(0, 40.0)
	if dp.add("hole", Vector3.ZERO, Vector3.UP, 0.3) != null:
		f.append("zero decal budget must place nothing")
	dp.free()
	# pools
	var pools := FxPools.new()
	pools.setup(low, tuning)
	var low_slots := pools.slot_total()
	var low_particles := pools.particle_total()
	pools.emit("spark", Vector3.ZERO, Vector3.UP)
	pools.emit("spark", Vector3.ZERO, Vector3.UP)
	if pools.emitted["spark"] != 2 or pools.cursor["spark"] != 2 % low.impact_slots:
		f.append("pool cursor must advance round robin")
	for i in 40:
		pools.emit("dust", Vector3.ZERO)
	if pools.pools["dust"].size() != low.impact_slots:
		f.append("pool must never grow past its slot count")
	pools.free()
	var up := FxPools.new()
	up.setup(ultra, tuning)
	if up.slot_total() <= low_slots or up.particle_total() <= low_particles:
		f.append("Ultra must carry more slots/particles than Low")
	up.free()
	# impact routing + gore off
	var impacts := ImpactFx.new()
	impacts.pools = FxPools.new()
	impacts.pools.setup(high, tuning)
	impacts.decals = DecalPool.new()
	impacts.decals.configure(8, 40.0)
	impacts.tuning = tuning
	if impacts.bullet(n, Vector3.ZERO, Vector3.UP) != &"wood" or impacts.counts["wood"] != 1:
		f.append("impact must route by surface")
	if impacts.blood(Vector3.ZERO, Vector3.UP, 0.0):
		f.append("gore 0 must disable blood")
	if not impacts.blood(Vector3.ZERO, Vector3.UP, 1.0, Vector3.ZERO, Vector3.UP) or impacts.decals.liquid.count() != 1:
		f.append("gore 1 must emit blood puff and decal")
	if impacts.landing(Vector3.ZERO, 3.0) or not impacts.landing(Vector3.ZERO, 12.0):
		f.append("landing dust only above min impact speed")
	impacts.pools.free()
	impacts.decals.free()
	# screen fx state
	var sfx := ScreenFx.new()
	sfx.hit_pulse(1.0)
	if sfx.pulse_state()["ca"] < 0.99:
		f.append("hit pulse must set aberration")
	sfx.shock(Vector2(0.5, 0.5), 0.0)
	if sfx.shock_events != 0:
		f.append("zero power shock must be ignored")
	sfx.shock(Vector2(0.5, 0.5), 0.8)
	if sfx.shock_events != 1 or sfx.pulse_state()["shock"] < 0.0:
		f.append("shock must start")
	sfx.free()
	# LUT
	var prof := load("res://game/fx/data/profile_hall.tres") as FxProfile
	var neutral := LutBuilder.grade(Color(0.5, 0.5, 0.5), prof)
	if absf(neutral.get_luminance() - 0.5) > 0.12:
		f.append("grade must keep mid grey near mid grey")
	if LutBuilder.build(prof).get_width() != LutBuilder.SIZE:
		f.append("LUT size")
	# post application on a bare environment
	var env := Environment.new()
	PostFx.apply_environment(env, prof, ultra, true)
	if env.tonemap_mode != Environment.TONE_MAPPER_AGX or not env.ssr_enabled or not (env.ssil_enabled or env.sdfgi_enabled) or not env.volumetric_fog_enabled or env.adjustment_color_correction == null:
		f.append("Ultra environment missing AgX / SSR / SSIL or SDFGI / volumetric fog / LUT")
	PostFx.apply_environment(env, prof, low, true)
	if env.ssr_enabled or env.ssil_enabled or env.volumetric_fog_enabled:
		f.append("Low environment must drop SSR / SSIL / volumetric fog")
	PostFx.apply_environment(env, prof, ultra, false)
	if env.ssao_enabled or env.glow_enabled:
		f.append("post_processing off must disable the whole stack")
	if env.glow_hdr_threshold < 1.0:
		f.append("bloom needs a threshold so lit walls do not glow")
	var barrel := StaticBody3D.new()
	barrel.add_to_group(&"lashable")
	if FxSurface.of(barrel) != &"metal":
		f.append("lashable props must read as metal (sparks, no blood)")
	for body in [n, m, fl, barrel]:
		body.free()
	return f

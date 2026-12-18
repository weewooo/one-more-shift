extends Node3D
## Bounded environmental fragments, short lighting envelope and flash-reduction regression.
var errors := []

func check(condition: bool, label: String) -> void:
	if not condition:
		errors.append(label)

func _ready() -> void:
	var q := FxQuality.load_preset("low")
	var fx := ImpactFx.new()
	fx.pools = FxPools.new()
	fx.decals = DecalPool.new()
	fx.tuning = preload("res://game/fx/data/fx_tuning.tres")
	add_child(fx.pools)
	add_child(fx.decals)
	fx.pools.setup(q, fx.tuning)
	fx.decals.configure(q.decal_max, 40)
	var budget := fx.pools.particle_total()
	var blast := ExplosionFx.new()
	add_child(blast)
	blast.setup(fx.pools, fx.decals, null, fx.tuning, q)
	var lamp := OmniLight3D.new()
	lamp.light_energy = 2.0
	add_child(lamp)
	blast.scan_scene(self)
	for kind in FxSurface.KINDS:
		set_meta(&"surface", kind)
		check(fx.bullet(self, Vector3.ZERO, Vector3.UP) == kind, "surface " + kind)
	check(fx.decals.placed == 3, "glass should not keep a hole")
	check(fx.pools.emitted.splinter == 2 and fx.pools.emitted.dust == 2, "wood and concrete chips")
	check(fx.pools.pools.glass[0].draw_pass_1 is PrismMesh, "faceted glass")
	check(fx.pools.pools.splinter[0].draw_pass_1 != fx.pools.pools.splinter[1].draw_pass_1, "wood and stone shapes")
	for i in 5:
		blast.detonate(Vector3.ZERO, 9.0, null, null)
	check(blast.storm_skips == 3 and fx.pools.emitted.debris == 2, "storm limit")
	check(blast._lights.size() == 1 and blast._lights[0].visible, "low light pool")
	var peak := blast._lights[0].light_energy
	blast._process(0.10)
	check(blast._lights[0].light_energy < peak, "light decay")
	blast._process(0.25)
	check(not blast._lights[0].visible, "brief flash")
	blast._process(1.0)
	check(lamp.light_energy == 2.0 and blast.active_flickers() == 0, "restore lamp")
	blast._recent.clear()
	blast.flash_scale = 0.4
	blast.detonate(Vector3.ZERO, 9.0, null, null)
	check(not blast._lights[0].visible and blast.active_flickers() == 0, "flash reduction")
	check(fx.pools.particle_total() == budget, "particle budget")
	print("BLAST FX ", "PASS" if errors.is_empty() else errors)
	get_node("/root/AudioDirector").quit_game(int(not errors.is_empty()))

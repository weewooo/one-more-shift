extends Node
## Headless coverage for surface intensity, per-target pellet bounds and directional splatter.
const Gore := preload("res://game/fx/gore_parts.gd")
const PUMP := preload("res://game/data/weapons/pump.tres")
const SMG := preload("res://game/data/weapons/smg.tres")
const SNIPER := preload("res://game/data/weapons/sniper.tres")
var failures := []

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func _ready() -> void:
	failures.append_array(preload("res://tests/test_fx.gd").new().run())
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(12, 0.1, 12)
	shape.position.y = -0.05
	floor_body.add_child(shape)
	add_child(floor_body)
	var fx := ImpactFx.new()
	fx.pools = FxPools.new()
	fx.decals = DecalPool.new()
	fx.tuning = preload("res://game/fx/data/fx_tuning.tres")
	add_child(fx.pools)
	add_child(fx.decals)
	var q := FxQuality.load_preset("low")
	fx.pools.setup(q, fx.tuning)
	fx.decals.configure(q.decal_max, 40)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var info := {"point": Vector3.UP, "normal": Vector3.BACK, "dir": Vector3.FORWARD, "weapon": PUMP}
	fx.character_hit(self, info, 0.0)
	check(fx.pools.emitted.blood == 0 and fx.decals.count() == 0, "Gore off must disable all blood")
	for pellet in PUMP.pellets:
		fx.character_hit(self, info, 1.0)
	check(fx.pools.emitted.blood == 1 and fx.decals.count() == 1, "Group pellets per target")
	fx.character_hit(floor_body, info, 1.0)
	check(fx.pools.emitted.blood == 2, "A second target needs its own puff")
	await get_tree().physics_frame
	info.distance = 35.0
	fx.character_hit(self, info, 1.0)
	check(fx.pools.emitted.blood == 3, "New physics tick must admit a new blast")
	if fx.decals.count() == 3:
		check(fx.decals._decals[0].position.z < -0.05, "Stain should land beyond the hit")
		check(fx.decals._decals[2].size.x < fx.decals._decals[0].size.x, "Pump falloff must reduce stain size")
	else:
		failures.append("Expected three stains on floor")
	info.weapon = SMG
	info.armor = true
	fx.character_hit(self, info, 1.0)
	check(fx.pools.emitted.blood == 3 and fx.pools.emitted.spark == 1, "Armor hit must read as armor")
	info.erase("armor")
	info.helmet = true
	fx.character_hit(self, info, 1.0)
	check(fx.pools.emitted.blood == 3, "Helmet break must not cause blood")
	info.erase("helmet")
	await get_tree().physics_frame
	info.distance = 5.0
	var marks := fx.decals._decals
	var last_stain := 0.0
	var last_hole := 0.0
	for gun in [SMG, preload("res://game/data/weapons/ar.tres"), preload("res://game/data/weapons/revolver.tres"), SNIPER, PUMP]:
		info.weapon = gun
		fx.character_hit(self, info, 1.0)
		fx.bullet(floor_body, Vector3.ZERO, Vector3.UP, true, gun)
		check(marks[-2].size.x > last_stain, "Unexpected blood intensity for " + gun.id)
		check(marks[-1].size.x > last_hole, "Unexpected hole size for " + gun.id)
		last_stain = marks[-2].size.x
		last_hole = marks[-1].size.x
	check(marks.size() == 13, "Expected two marks per weapon")
	info.weapon = SMG
	info.zone = WeaponDef.Zone.HEAD
	fx.character_hit(self, info, 1.0)
	check(marks[-1].size.x > marks[3].size.x, "Headshot must exceed body hit")
	var blast := {"point": Vector3.UP, "source": "explosion", "blast_falloff": 1.0}
	fx.character_hit(self, blast, 1.0)
	blast.blast_falloff = 0.2
	fx.character_hit(self, blast, 1.0)
	check(marks[-1].size.x < marks[-2].size.x, "Explosion falloff must reduce stain size")
	for i in 40:
		fx.character_hit(self, info, 0.1)
	check(fx.pools.pools.blood.size() == q.blood_slots and fx.decals.count() == q.decal_max, "Preset limits")
	check(fx.decals._decals[0].modulate.a <= 0.11, "Low intensity must reduce stain opacity")
	fx.decals.configure(0, 40)
	var bursts: int = fx.pools.emitted.blood
	fx.character_hit(self, info, 1.0)
	check(fx.pools.emitted.blood == bursts + 1 and fx.decals.count() == 0, "Zero decal budget must preserve particles")
	_check_pellet_clusters()
	_check_flow(fx)
	print("IMPACT FX ", "PASS" if failures.is_empty() else failures)
	get_node("/root/AudioDirector").quit_game(int(not failures.is_empty()))

func _check_pellet_clusters() -> void:
	var saved := FxQuality.gore()
	GameSettings.set_value(&"gore", 1.0, false)
	var info := {"weapon": PUMP, "pellet_hits": 1, "pellet_zones": {&"head": 1}}
	check(Gore.cuts(info, 1.0, null).is_empty(), "A single stray pellet cannot sever")
	var light := ImpactFx.pellet_power(info, PUMP.pellets)
	info.pellet_hits = 2
	info.pellet_zones = {&"head": 2}
	check(Gore.cuts(info, 1.0, null) == [5], "Focused head hits")
	check(ImpactFx.pellet_power(info, PUMP.pellets) > light, "More pellets must strengthen hit feedback")
	info.pellet_hits = 6
	info.pellet_zones = {&"arm_l": 3, &"leg_r": 3}
	check(Gore.cuts(info, 1.0, null) == [1, 4], "Keep pellet counts separate by side and limb")
	check(Gore.cuts(info, 0.6, null).is_empty(), "Falloff must suppress weak clusters")
	check(Gore.cuts(info, 0.0, null).is_empty(), "Zero strength must suppress clustered cuts")
	var split := ImpactFx.pellet_power(info, PUMP.pellets)
	info.pellet_zones = {&"belly": 6}
	check(Gore.cuts(info, 1.0, null).is_empty(), "Abdominal hit must preserve the rig core")
	check(ImpactFx.pellet_power(info, PUMP.pellets) > split, "Concentrated abdominal hit must outrank split spray")
	GameSettings.set_value(&"gore", saved, false)

func _check_flow(fx: ImpactFx) -> void:
	fx.decals.configure(1, 40)
	fx.blood(Vector3.UP, Vector3.RIGHT, 1.0, Vector3.ZERO, Vector3.FORWARD, true)
	var mark := fx.decals._decals[0]
	var start := mark.position
	var length := mark.size.z
	var drip := mark.get_meta(&"blood_flow") as Tween
	drip.custom_step(0.52)
	check(mark.size.z > length and mark.position.y < start.y, "Wall trails must run downhill")
	check(is_equal_approx(mark.position.y + mark.size.z * 0.25, 0.0), "Wall stain must stay anchored at impact")
	fx.blood(Vector3.UP, Vector3.RIGHT, 1.0, Vector3.ZERO, Vector3.UP, true)
	check(not drip.is_valid() and fx.decals.count() == 1, "Reusing a slot must retire its previous tween")
	var spread := mark.get_meta(&"blood_flow") as Tween
	var width := mark.size.x
	start = mark.position
	spread.custom_step(0.25)
	check(mark.size.x > width and mark.position.is_equal_approx(start), "Floor stain must widen in place")
	fx.blood(Vector3.UP, Vector3.RIGHT, 0.1, Vector3.ZERO, Vector3.UP)
	check(not spread.is_valid() and not mark.has_meta(&"blood_flow"), "Low gore must stop pooled spread")
	check(mark.modulate.a <= 0.11, "Reused low-gore stain must keep its reduced opacity")

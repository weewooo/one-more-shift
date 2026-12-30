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
	check(fx.pools.emitted.blood == 0 and fx.decals.liquid.count() == 0, "Gore off must disable all blood")
	var stains := fx.decals.liquid
	for pellet in PUMP.pellets:
		fx.character_hit(self, info, 1.0)
	check(fx.pools.emitted.blood == 1 and stains.placed > 0 and stains.placed <= 3, "Group pellets per target")
	check(stains._at[0].origin.z < -0.05, "Stain should land beyond the hit")
	var near := stain_width(stains, 0)
	fx.character_hit(floor_body, info, 1.0)
	check(fx.pools.emitted.blood == 2, "A second target needs its own puff")
	await get_tree().physics_frame
	info.distance = 35.0
	stains.clear()
	fx.character_hit(self, info, 1.0)
	check(fx.pools.emitted.blood == 3, "New physics tick must admit a new blast")
	check(stains.placed > 0 and stain_width(stains, 0) < near, "Pump falloff must reduce stain size")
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
	var last_hole := 0.0
	for gun in [SMG, preload("res://game/data/weapons/ar.tres"), preload("res://game/data/weapons/revolver.tres"), SNIPER, PUMP]:
		info.weapon = gun
		await get_tree().physics_frame
		# Clean floor for every gun: on a wet spot a further hit enlarges the mark that is there (checked below).
		stains.clear()
		fx.character_hit(self, info, 1.0)
		fx.bullet(floor_body, Vector3.ZERO, Vector3.UP, true, gun)
		check(stains.placed > 0, "No stain for " + gun.id)
		check(marks[-1].size.x > last_hole, "Unexpected hole size for " + gun.id)
		last_hole = marks[-1].size.x
	info.weapon = SMG
	stains.clear()
	for i in 12:
		await get_tree().physics_frame
		fx.character_hit(self, info, 1.0)
		if i == 0:
			check(stains._under.size() == 1, "The mark below him is missing")
	check(stains._under.size() == 1 and stains._under[0].hits == 12 and stains._under[0].size > stains._under[0].first * 1.3, "A burst on one spot must enlarge one mark")
	check(stains.placed <= 6 and stains.pool_count() <= 2, "A burst on one spot takes %d places and %d pools" % [stains.placed, stains.pool_count()])
	check(marks.size() == 5, "Expected one hole per weapon and no blood in the decal ring")
	info.weapon = SMG
	info.zone = WeaponDef.Zone.HEAD
	var blast := {"point": Vector3.UP, "source": "explosion", "blast_falloff": 1.0}
	await get_tree().physics_frame
	stains.clear()
	fx.character_hit(self, blast, 1.0)
	var wide := stain_width(stains, 0) if stains.placed > 0 else 0.0
	stains.clear()
	blast.blast_falloff = 0.2
	fx.character_hit(self, blast, 1.0)
	check(stains.placed > 0 and stain_width(stains, 0) < wide, "Explosion falloff must reduce stain size")
	for i in 40:
		await get_tree().physics_frame
		fx.character_hit(self, info, 0.5)
	check(fx.pools.pools.blood.size() == q.blood_slots and stains.count() <= stains._stains.instance_count, "Preset limits")
	fx.decals.configure(0, 40)
	var bursts: int = fx.pools.emitted.blood
	fx.character_hit(self, info, 1.0)
	check(fx.pools.emitted.blood == bursts + 1 and stains.count() == 0, "Zero decal budget must preserve particles")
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

func stain_width(stains: Node3D, slot: int) -> float:
	return stains._at[slot].basis.x.length()

func _check_flow(fx: ImpactFx) -> void:
	fx.decals.configure(24, 40)
	var stains := fx.decals.liquid
	fx.blood(Vector3.UP, Vector3.RIGHT, 1.0, Vector3.ZERO, Vector3.BACK, true)
	var wall: Transform3D = stains._at[0]
	check(wall.basis.z.normalized().dot(Vector3.DOWN) > 0.99, "Wall stain must run downhill")
	check(is_equal_approx(wall.origin.y + wall.basis.z.length() * stains.ROOT, 0.0), "Wall stain must stay anchored at impact")
	stains.pool(Vector3.ZERO, Vector3.UP, 0.4)
	stains.pool(Vector3(0.5, 0, 0), Vector3.UP, 0.4)
	check(stains.pool_count() == 1, "Close puddles must join")
	stains.pool(Vector3(4, 0, 0), Vector3.UP, 0.4)
	check(stains.pool_count() == 2 and stains.wet_at(Vector3(4, 0, 0)) and not stains.wet_at(Vector3(2.5, 0, 0)), "A far puddle is its own")
	for i in 60:
		stains.pool(Vector3(i * 5.0, 0, 0), Vector3.UP, 0.3)
		stains.splash(Vector3.ZERO, Vector3.UP, 0.5)
	check(stains.count() == stains._stains.instance_count, "Stains must recycle at their budget")
	fx.decals.configure(0, 40)
	fx.decals.configure(24, 40)
	check(stains.count() == 0 and not stains._stain_draw.visible and not stains._drop_draw.visible, "Gore off must remove every drop")
	fx.blood(Vector3.UP, Vector3.RIGHT, 1.0, Vector3.ZERO, Vector3.UP, true)
	check(stains.count() == 1 and stains._stain_draw.visible, "Blood must come back after gore was off")

extends ChunkLvl
## Kiln 09. The entry court stays open. SurvivalShop owns two production halls,
## their paid extensions and the four controlled cross passages.

const PATH := "res://game/world/survival_compound.tscn"
const ART := "res://assets/models/oms_survival/"
const Vehicle := preload("res://game/world/chunks/sw_vehicle.gd")
const DECK := 4.0
const CENTER := -19.0
static var _definition: ChunkDef

static func definition() -> ChunkDef:
	if _definition == null:
		ChunkMats.warm()
		var scene := (load(PATH) as PackedScene).instantiate() as ChunkLvl
		scene.build_static()
		_definition = scene.make_def(&"survival_compound", &"factory", 1.0, PackedStringArray(["combat_room","vroute"]))
		scene.free()
	return _definition

func fx_biome() -> StringName:
	return &"factory"

func _layout() -> void:
	set_bounds(-13.5, 13.5, -1.2, 10.5, -36.5, 0)
	entry(Vector3.ZERO)
	floor_(-13.5, 13.5, -36.5, 0, 0, &"concrete_wet", 1.2)
	var openings := [-7.5,-2.5,2.5,7.5]
	wall_z(-36.25,-13.5,13.5,0,7,openings,&"brick_dark",0.5,true,2.2,3.2)
	for x in openings:
		box(Vector3(x,0,-36.25),Vector3(2.2,0.9,0.5),&"concrete")
		vbox(Vector3(x,0.83,-36.25),Vector3(2.24,0.07,0.56),&"trim_light")
	wall_z(-0.25,-13.5,13.5,0,6,[-7.0,0.0,7.0],&"panel_blue",0.5,true,3.3,2.8)
	for s: float in [-1,1]:
		wall_x(s * 13.25,-36,0,0,8,[CENTER],&"corrugated",0.5,true,2.2,3.2)
		box(Vector3(s*13.25,0,CENTER),Vector3(0.5,0.9,2.2),&"concrete")
		vbox(Vector3(s*13.25,0.83,CENTER),Vector3(0.56,0.07,2.24),&"trim_light")
		_gallery(s)
		_firing_lane(s)
	_bridge()
	_entries()
	# Floor patrols and gallery intercepts use the same connected navigation mesh.
	for s: float in [-1,1]:
		for z in [-6,-14,-19,-25,-32]:
			slot(Vector3(7.5*s,0,z))
		for z in [-10,-28]:
			slot(Vector3(2*s,0,z))
		for z in [-14,-24]:
			slot(Vector3(11*s,DECK,z), &"elevated")
		slot(Vector3(4*s,DECK,CENTER), &"elevated")
		slot(Vector3(11*s,0,CENTER), &"flank")
	alt("gantry crossing")
	alt("service galleries")
	alt("cooling aisle")
	reverb(Vector3(0,3,-18), Vector3(26,9,36), &"warehouse")
	preload("res://game/world/survival_dress.gd").decorate(self)
	preload("res://game/world/kiln_lighting.gd").install(self)

func _gallery(s: float) -> void:
	var x := 11 * s
	# Keep a full turning lane at all four feet, even at slide speed.
	floor_(x-2,x+2,-25,-13,DECK,&"steel",0.42)
	for end: float in [-1,1]:
		var z := CENTER + 6 * end
		stairs(Vector3(x,0,z+end*6.8), Vector3(x,DECK,z), 3.2, &"steel_light")
		railing(Vector3(9.12*s,DECK,z), Vector3(9.12*s,DECK,z-1.11*end))
		var beam := Vector3(9.43*s,0,z-0.42*end)
		pillar(beam, 3.58, 0.6)
		vbox(beam + Vector3.UP*0.52,Vector3(0.65,0.62,0.65),&"hazard")
		vbox(Vector3(x,3.43,z-end*2),Vector3(2.4,0.15,0.26),&"lamp_warm")
		light(Vector3(x,3.15,z-end*2), 5, 1.65, Color("ffc582"))
	ChunkDress.pipe_collars(self,Vector3(12.55*s,3.12,-24.9),Vector3(12.55*s,3.12,-13.1),0.17,&"rust")
	ChunkDress.lane(self, 9.35*s,-25,-13,0.14,DECK,&"trim_light")
	# Mark the two existing rail breaks. Both give a straight drop into the outer loop.
	for z: float in [-15.5, -22.5]:
		ChunkDress.lane(self, 9.12 * s, z - 1.1, z + 1.1, 0.21, DECK, &"hazard")
		var tip := Vector3(9.78 * s, DECK + 0.016, z)
		for dz in [-0.39, 0.39]:
			vbar(tip, tip + Vector3(0.52 * s, 0, dz), 0.12, &"paint_white", 0.008)
	# A solid cantilever above each loop gives the grapple a landing line through a rail gap.
	var hook_z := -15.5 if s < 0 else -22.5
	box(Vector3(10.72 * s, 7.98, hook_z), Vector3(4.54, 0.32, 0.48), &"rust")
	for dx in [9.18,10.66]:
		vbox(Vector3(dx*s,8.0,hook_z),Vector3(0.115,0.28,0.492),&"paint_white")
	vbar(Vector3(8.7 * s, 8.13, hook_z), Vector3(8.7 * s, 8.13, CENTER - s * 1.9), 0.22, &"steel")
	vbox(Vector3(9.92 * s, 7.94, hook_z), Vector3(1.46, 0.045, 0.35), &"lamp_dim")
	anchor(Vector3(9.92 * s, 7.98, hook_z))

func _bridge() -> void:
	floor_(-9,9,-21,-17,DECK,&"steel_light",0.4)
	for end: float in [-1,1]:
		var z := CENTER + 1.9*end
		for s: float in [-1,1]:
			railing(Vector3(8.9*s,DECK,z), Vector3(3*s,DECK,z))
			pillar(Vector3(8.7*s,0,z), 8.5, 0.42)
			vbar(Vector3(8.7*s,2.1,z),Vector3(7.3*s,3.57,z),0.20,&"trim")
		boxc(Vector3(0,8.52,z),Vector3(18,0.46,0.52),&"rust")
		for y in [8.33,8.71]:
			vboxc(Vector3(0,y,z),Vector3(18.08,0.085,0.59),&"cable")
		for s: float in [-1,1]:
			var knee := Vector3(8.7*s,8.31,z)
			vbar(knee+Vector3.DOWN*0.94,knee+Vector3.LEFT*s*1.25,0.17,&"rust")
			vboxc(Vector3(8.68*s,8.52,z),Vector3(0.42,0.54,0.63),&"trim")
			for x in [0.63,0.87]:
				vboxc(Vector3(x*s,8.52,z),Vector3(0.108,0.29,0.535),&"trim_light",Basis(Vector3.BACK,s*0.32))
		ChunkDress.truss_span(self,-8.7,8.7,z,9.7,0.95)
		anchor(Vector3(0,8.24,z))
		# The plaque used to end at y=4, exactly coplanar with the walking deck.
		vboxc(Vector3(0,3.28,z+end*0.18),Vector3(5.4,0.68,0.32),&"trim")
		_mark("KILN   /   09", Vector3(0,3.28,z+end*0.37), end < 0, 0.006)
		vboxc(Vector3(0,2.91,z+end*0.18),Vector3(4.6,0.08,0.36),&"lamp_cool")
	light(Vector3(0,3.1,CENTER),8,2.25,Color("98dce7"))

func _firing_lane(s: float) -> void:
	# The abandoned repair van and coolant plant divide the two short loops.
	# Both sit outside the return aisle, with space to circle them under the bridge.
	var p := Vector3(4.6*s,0,CENTER + 5.2*s)
	if s < 0:
		cover_col(p, Vector3(1.9, 0.9, 4.4))
		Vehicle.place(self, p, 0.0, &"car_b", 1)
		ChunkDress.stain(self, p.x + 0.44, p.z + 2.37, 2.75, 2.41, 0, true)
		for x in [-0.78, 0.78]:
			var skid := p + Vector3(x, 0.009, -1.6)
			vbar(skid, skid + Vector3(0.41, 0, -3.48), 0.15, &"grime_heavy", 0.004)
	else:
		box(p,Vector3(2.1,2.5,3.5),&"panel_green",true)
		for end: float in [-1,1]:
			var edge := p + Vector3.BACK*end*1.65
			vbox(edge,Vector3(2.18,2.52,0.22),&"trim")
			vbox(edge + Vector3.UP*1.65,Vector3(2.21,0.3,0.24),&"hazard")
			var grille := edge + Vector3.BACK*end*0.126
			vbox(grille+Vector3.UP*0.24,Vector3(1.72,1.18,0.04),&"cable")
			for i in 9:
				vbox(grille+Vector3(0,0.29+i*0.125,end*0.041),Vector3(1.65,0.053,0.06),&"steel_light")
			for x in [-0.92,0.92]:
				vbox(grille+Vector3(x,0,0),Vector3(0.097,1.55,0.077),&"steel")
			vbox(grille+Vector3(0,2.1,0),Vector3(1.08,0.22,0.045),&"paint_green")
			_mark("C   /   04",grille+Vector3(0,2.21,0.03*end),end<0,0.0025)
			_covers.append(edge + Vector3.BACK*end*1.2)
		for side: float in [-1,1]:
			for z in [-1.4,-0.46,0.46,1.4]:
				vbox(p+Vector3(side*1.062,0,z),Vector3(0.052,2.48,0.08),&"trim")
			for y in [0.26,1.96]:
				ChunkDress.pipe_collars(self,p+Vector3(side*1.09,y,-1.49),p+Vector3(side*1.09,y,1.49),0.055,&"rust")
		for dx in [-0.69,0,0.69]:
			ChunkDress.pipe_collars(self,p+Vector3(dx,2.62,-1.55),p+Vector3(dx,2.62,1.55),0.14,&"pipe_brass")
	var cache := Vector3(4.65*s,0,CENTER-9*s)
	cover_col(cache,Vector3(1.56,0.94,0.86))
	if ResourceLoader.exists(ART + "salvage_cache.glb"):
		prop(ART+"salvage_cache.glb",cache)
	else:
		ChunkDress.kit(self,&"tool_chest",cache,Vector3(1.56,0.94,0.86))
	var console := Vector3(4.5*s,0,-35.44)
	cover_col(console,Vector3(1.3,1.8,0.84))
	if ResourceLoader.exists(ART+"power_console.glb"):
		prop(ART+"power_console.glb",console)
	else:
		ChunkDress.kit(self,&"electrical_cabinet_wide",console,Vector3(1.3,1.8,0.84))

func _entries() -> void:
	# A loading shutter, the maintenance canopy and the glazed control-room transom.
	# The clear aperture on each side still matches its moving gate.
	# A player looking back from either staircase sees what each gate buys.
	for side: int in [-1, 1]:
		var sign_at := Vector3(side * 7.0, 3.50, -1.12)
		vboxc(sign_at, Vector3(4.68, 0.62, 0.12), &"cable")
		_mark("FOUNDRY   /   UPGRADE" if side < 0 else "SECURITY   /   WEAPON BOX",
			sign_at + Vector3.FORWARD * 0.089, true, 0.0032)
	for x: float in [-7, 0, 7]:
		ChunkDress.door_surround(self, x, -0.5, -1.0, 0, 3.3, 2.8, false)
	# A raised clerestory hides the short shop roof even from a grappling arc.
	box(Vector3(0,6,-0.25), Vector3(27,4.5,0.44), &"corrugated")
	for bay: float in [-10.4, -5.2, 0, 5.2, 10.4]:
		ChunkDress.bay_window_cool(self, Vector3(bay, 8.15, -0.47), 4.86, 2.63, Vector3.FORWARD)
	ChunkDress.bay_window_cool(self, Vector3(7, 4.18, -0.5), 4.54, 1.24, Vector3.FORWARD)
	vbox(Vector3(-7, 3.15, -0.76), Vector3(4.48, 0.68, 0.52), &"rust")
	for i in 4:
		vbox(Vector3(-7, 3.23 + i * 0.14, -1.045), Vector3(4.13, 0.04, 0.07), &"steel_light")
	ChunkDress.pipe_collars(self, Vector3(-12.82, 4.62, -0.87), Vector3(-1.7, 4.62, -0.87), 0.16, &"pipe_brass")
	ChunkDress.valve(self, Vector3(-5.3, 4.62, -0.87), Vector3.FORWARD, 0.39)
	box(Vector3(0, 3.42, -1.26), Vector3(4.54, 0.2, 1.52), &"corrugated_rust")
	for x: float in [-2, 2]:
		vbar(Vector3(x, 4.6, -0.5), Vector3(x, 3.58, -1.96), 0.08, &"steel")
	ChunkDress.cage_light(self, Vector3(-0.74, 3.26, -1.5))
	light(Vector3(-0.74, 2.86, -1.7), 5.2, 1.35, Color("ffd2a5"))
	light(Vector3(-7, 2.55, -1.8), 4.8, 1.1, Color("ffa672"))
	light(Vector3(7, 3.6, -1.8), 4.8, 1.1, Color("a6cfe9"))

func _mark(text: String, at: Vector3, reverse: bool, pitch: float) -> void:
	var signboard := Label3D.new()
	signboard.text = text
	signboard.font = UiStyle.head_font()
	signboard.font_size = 100
	signboard.outline_size = 0
	signboard.pixel_size = pitch
	signboard.modulate = Color("f5e4ad")
	signboard.position = at
	signboard.rotation.y = PI if reverse else 0.0
	add_child(signboard)

func survival_windows() -> Array[Dictionary]:
	var bays: Array[Dictionary] = []
	for x: float in [-7.5,-2.5,2.5,7.5]:
		bays.append({"outside": Vector3(x,0,-37.5), "inside": Vector3(x,0,-34.25)})
	for s: float in [-1,1]:
		bays.append({"outside": Vector3(s*14.5,0,CENTER), "inside": Vector3(s*11,0,CENTER)})
	return bays

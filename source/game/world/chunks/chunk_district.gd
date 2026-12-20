extends ChunkLvl
## A freight stop splits at right angles. The street and the woodland cut
## turn independently, run alongside one another, then meet at a shared mill.
const Forest := preload("res://game/world/chunks/forest_mesh.gd")
const Fixtures := preload("res://game/world/chunks/dress_b.gd")

func meta() -> Dictionary:
	var tags := PackedStringArray(["combat_room"])
	if chunk_id == &"railway_fork":
		tags.append("fork")
	else:
		tags.append("district_lane")
	return {"biome": &"industrial", "weight": 0.62, "tags": tags}

func fx_biome() -> StringName:
	return &"street"

func _layout() -> void:
	# Use the streamer's 8 m exterior gap. Only the mill and rear handoff
	# connect to enclosed industrial rooms.
	entry(Vector3.ZERO, ConnectorDef.DOOR if chunk_id == &"railway_fork" else ConnectorDef.ROOFTOP)
	match chunk_id:
		&"railway_fork": _station()
		&"shop_street": _bend(false)
		&"pine_trail": _bend(true)
		&"walkup_block": _grounds(false)
		&"ranger_outpost": _grounds(true)

func _portal(p: Vector3, direction: Vector3, tint: StringName) -> void:
	var side := Vector3.UP.cross(direction)
	var base := p - direction * 0.62
	vbar(base + Vector3.UP * 3.8 - side * 1.65, base + Vector3.UP * 3.8 + side * 1.65, 0.16, tint)
	for s: float in [-1, 1]:
		var post := base + side * s * 1.7
		vbox(post, Vector3(0.20, 3.65, 0.20), &"steel")
		vbox(post + Vector3.UP * 0.36, Vector3(0.24, 0.58, 0.24), &"paint_yellow")
	for i in 3:
		var tip := base + Vector3.UP * 0.022 - direction * (1.1 + 1.22 * i)
		for s: float in [-1, 1]:
			vbar(tip, tip - direction * 0.56 + side * s * 0.73, 0.15, &"paint_yellow", 0.018)
	anchor(base + Vector3.UP * 4.65)

func _barricade(x: float, z: float, tint: StringName) -> void:
	var p := Vector3(x, 0, z)
	cover(p, Vector3(2.42, 1.03, 1.03), &"concrete")
	vbox(p + Vector3.UP * 0.72, Vector3(2.46, 0.19, 1.07), tint)
	for s: float in [-1, 1]:
		vbox(p + Vector3.RIGHT * s * 0.91, Vector3(0.125, 1.05, 1.10), &"trim")

func _station() -> void:
	set_bounds(-9, 9, -0.5, 15, -24, 0)
	floor_(-9, 9, -24, 0, 0, &"concrete_wet")
	wall_z(-0.25, -9, 9, 0, 6.5, [0.0], &"brick_dark")
	for s: float in [-1, 1]:
		var p := Vector3(s * 9, 0, -12)
		exit_(p, Vector3.RIGHT * s, ConnectorDef.ROOFTOP)
		# Open sky over the plaza and both thresholds. Short wing walls meet
		# the adjacent street and trail without exposing their loading seams.
		wall_x(s * 8.75, -8.0, -0.5, 0, 4.12, [], &"brick" if s < 0 else &"rock")
		_barricade(3.35*s, -6.5, &"paint_white")
		slot(Vector3(5.5*s, 0, -8.7))
		slot(Vector3(5.6*s, 0, -17.9))
		light(Vector3(6*s, 5.6, -12), 10, 2.2, Color("aedaff") if s < 0 else Color("ffc085"))
	# Shop awnings and a roofline on the left. The right edge is a pine bank.
	for i in 2:
		var z := -2.37 - i*3.74
		var h := 12.4 - i*3.1
		box(Vector3(-8.34, 0, z), Vector3(1.22, h, 3.71), &"brick_dark" if i else &"brick", true)
		for y: float in [1.85, 5.05, 7.88]:
			ChunkDress.bay_window_cool(self, Vector3(-7.71, y, z), 3.09, 2.03, Vector3.RIGHT, i)
		vbox(Vector3(-7.61, 3.84, z), Vector3(0.35, 0.21, 3.63), &"panel_blue")
		vbox(Vector3(-7.69, h-0.36, z), Vector3(0.45,0.36,3.71), &"trim_light")
		anchor(Vector3(-7.53, h-0.44, z))
	var land := Forest.new(self)
	for i in 4:
		var root := Vector3(7.85 - (i%2)*0.84, 0, -1.42-i*1.93)
		land.pine(root, 9.0 + ((i*7)%5), 1.86)
		land.ferns(root + Vector3.LEFT, 1.2)
		if i % 2 == 0:
			land.boulder(root + Vector3.LEFT*0.88, Vector3(1,1.3,1.1))
	# Broken asphalt gives way to a worn footpath between the two verges.
	for i in 8:
		var x := 4.15 + i*0.63
		var z := -11.9 + sin(i*1.35)*0.32
		land.patch(Vector3(x,0.011+i*0.0014,z),0.52,0.68+i*0.24,&"earth")
		for s: float in [-1,1]:
			_verge(land,Vector3(x,0,z+s*(1.15+i*0.18)),i,0.54)
	land.finish()
	# The edge of the crossing lines up with the west carriageway.
	for i in 8:
		vbox(Vector3(-7.12,0.006,-9.41-i*0.71),Vector3(1.95,0.009,0.34),&"paint_white")
	for s: float in [-1,1]:
		ChunkDress.lane_x(self,-12+s*2.88,-8.99,-3.42,0.12)
		for j in 4:
			vbox(Vector3(0,0.01,-8-j*1.33)+Vector3.RIGHT*s*1.65,Vector3(0.10,0.01,0.66),&"paint_yellow")
	for i in 7:
		var z := -1.14-i*1.05
		vbox(Vector3(-6.19,0,z),Vector3(0.24,0.084,1.01),&"concrete")
		vbox(Vector3(-6.94,0,z),Vector3(1.22,0.06,1.01),&"concrete_dark")
	for z: float in [-2.37,-6.11]:
		_awning(-7.7,z,1)
		vbox(Vector3(-7.5,0.56,z),Vector3(0.41,0.12,3.3),&"trim_light")
		for side: float in [-1,1]:
			vbox(Vector3(-7.57,0,z+side*1.69),Vector3(0.21,6.52,0.14),&"trim")
	_street_light(-6.45,-7.51,1)
	anchor(Vector3(7.65, 6.8, -4.1))
	_warehouse()
	# The west district supplies the town backdrop. Keep the east horizon clear.

func _warehouse() -> void:
	# Continue through the wide receiving door, or flank via either open bay.
	# Stairs inside cross the rear wall to a gallery over the loading doors.
	wall_z(-15, -8, 8, 0, 8.5, [-5.8, 0.0, 5.8], &"panel_blue", 0.5, true, 4.25, 3.54)
	wall_z(-23.75, -9, 9, 0, 8.5, [], &"brick_dark")
	floor_(-9, 9, -24, -14.2, 8.85, &"corrugated", 0.35)
	for s: float in [-1, 1]:
		wall_x(s*8.75,-23.5,-16.0,0,8.5,[],&"brick")
		box(Vector3(8.03*s,0,-15.63),Vector3(0.56,8.5,1.26),&"brick",true)
		box(Vector3(8.39*s,0,-16.18),Vector3(0.35,8.5,0.34),&"brick")
		var x := 3.0 * s
		vbox(Vector3(x,0,-14.53),Vector3(0.32,8.47,0.39),&"steel")
		vbox(Vector3(x,0.35,-14.53),Vector3(0.37,0.78,0.42),&"hazard")
		ChunkDress.bay_window_cool(self, Vector3(5.76*s,6.23,-14.71), 4.55,2.4,Vector3.BACK)
		Fixtures.strip(self, Vector3(5.8*s,3.98,-14.49), 3.42,true,&"lamp_dim")
		anchor(Vector3(x,7.36,-14.25))
		var ledge := 7.8*s
		floor_(minf(ledge,4*s),maxf(ledge,4*s),-22.9,-18.14,3.95,&"steel_light",0.31)
	floor_(-7.8,7.8,-18.14,-15.25,3.95,&"steel_light",0.31)
	stairs(Vector3(-4,0,-20.56),Vector3(4,3.95,-20.56),2.72,&"steel")
	railing(Vector3(-3.87,3.95,-18.06),Vector3(3.87,3.95,-18.06))
	_barricade(2.94, -17.72, &"paint_yellow")
	hazard_scene(&"roller",Vector3(-6.47,0,-21.58))
	slot(Vector3(-6.13,0,-19.05))
	slot(Vector3(0,0,-17.25))
	slot(Vector3(1.77,3.95,-16.93), &"elevated")
	ChunkDress.truss_span(self,-8.47,8.47,-20,8.12,0.65)
	Fixtures.strip(self, Vector3(0,7.28,-20),4.4,true,&"lamp_warm")
	light(Vector3(0,3.21,-17.44),9,2.3,Color("ffcc88"))
	light(Vector3(0,7.07,-20),10,2.52,Color("ffd4ad"))
	anchor(Vector3(0,7.12,-20.35))

func _build_extra_dynamic() -> void:
	if chunk_id != &"railway_fork":
		return
	for x: float in [-5.8, 0, 5.8]:
		var panel := Label3D.new()
		panel.text = "< TOWN" if x < 0 else ("WOODS >" if x > 0 else "WAREHOUSE")
		panel.font_size = 82
		panel.pixel_size = 0.009 if x else 0.008
		panel.outline_size = 18
		panel.position = Vector3(x, 4.55 if x else 5.4, -14.25)
		panel.modulate = Color("99daff") if x < 0 else (Color("ffd593") if x > 0 else Color("f7f1df"))
		_dyn.add_child(panel)

func _bend(woods: bool) -> void:
	var side := -1.0 if woods else 1.0
	set_bounds(-12, 12, -0.5, 16, -34, 0)
	var goal := Vector3(side*12, 0, -12)
	exit_(goal, Vector3.RIGHT * side, ConnectorDef.ROOFTOP)
	_perimeter(12, 34, woods, side, 0)
	if woods:
		_plant(12, 34)
		# A broken trestle. Cut under the deck or run up to the tree line.
		floor_(-7.3, 5.3, -29, -23, 3.3, &"wood")
		stairs(Vector3(3.5, 0, -15.5), Vector3(3.5, 3.3, -23), 2.6, &"wood")
		for x: float in [-6.9, 0, 4.9]:
			for z: float in [-28.55, -23.45]:
				pillar(Vector3(x, 0, z), 3, 0.46, &"wood")
			vbar(Vector3(x, 3, -28), Vector3(x, 1.3, -23.42), 0.27, &"wood")
		railing(Vector3(-7.2, 3.3, -28.9), Vector3(5.2, 3.3, -28.9))
		slot(Vector3(-3.2, 3.3, -26), &"elevated")
		hazard_scene(&"spikes", Vector3(-4, 1, -32.9))
	else:
		_storefront(12, 34)
		# A covered stop on the far pavement and two separate bus lanes.
		floor_(-8, 8, -30, -24, 4.45, &"panel_blue")
		for x: float in [-7, -2, 2, 7]:
			pillar(Vector3(x, 0, -29), 4, 0.32, &"trim")
			ChunkDress.lane(self, x, -21, -16, 0.1, 0, &"paint_white")
		Fixtures.strip(self, Vector3(0, 3.86, -26), 5, true, &"lamp_dim")
		anchor(Vector3(-2, 3.87, -25))
		hazard_scene(&"electric", Vector3(-3.6, 0, -32.95))
		slot(Vector3(4.5, 0, -27.1))
	_barricade(side*3.4, -8.3, &"paint_yellow")
	_barricade(7.0 if woods else -4.9, -16.7, &"paint_white")
	_barricade(side*3, -20.4, &"paint_white")
	for p in [Vector3(-side*6,0,-6), Vector3(side*4,0,-14), Vector3(0,0,-19),
			Vector3(-side*6,0,-21), Vector3(side*5,0,-25)]:
		slot(p)
	barrel(Vector3(-side*5, 0, -18.25))
	alt("trestle" if woods else "stop")

func _grounds(woods: bool) -> void:
	var x := -12.0 if woods else 12.0
	set_bounds(-21, 21, -0.5, 16, -42, 0)
	exit_(Vector3(x, 0, -42))
	_perimeter(21, 42, woods, 0, x)
	_portal(Vector3(x,0,-42), Vector3.FORWARD, &"lamp_green")
	if woods:
		_plant(21, 42)
		hazard_scene(&"roller", Vector3(9, 0, -39.6))
	else:
		_storefront(21, 42)
		hazard_scene(&"live_wire", Vector3(-10, 0, -40.5))
	_house(woods)
	_facade(woods)
	_barricade(-8.1, -9, &"paint_white")
	_barricade(7.1, -11.8, &"paint_yellow")
	_barricade(11.9, -24, &"paint_white")
	_barricade(-11.5, -27, &"paint_yellow")
	_barricade(2, -33, &"paint_yellow")
	for p in [Vector3(-11,0,-8),Vector3(10,0,-14),Vector3(13.9,0,-21),Vector3(-12.4,0,-23),
			Vector3(0,0,-20),Vector3(-3.4,0,-34),Vector3(4,4,-21)]:
		slot(p, &"elevated" if p.y > 0 else &"ground")
	barrel(Vector3(-9, 0, -31))
	barrel(Vector3(14, 0, -16))
	alt("loft")
	alt("side_window")

func _perimeter(w: float, depth: float, woods: bool, side: float, goal_x: float) -> void:
	var mat := &"rock" if woods else &"brick_dark"
	var h := 6.2 if woods else 10.0
	floor_(-w, w, -depth, 0, 0, &"earth" if woods else &"asphalt")
	wall_z(-0.25, -w, -4, 0, h, [], mat)
	wall_z(-0.25, 4, w, 0, h, [], mat)
	wall_z(-depth+0.25, -w, w, 0, h, [] if side else [goal_x], mat)
	for s: float in [-1, 1]:
		if s == side:
			wall_x(s*(w-0.25), -depth+0.5, -16, 0, h, [], mat)
			wall_x(s*(w-0.25), -8, -0.5, 0, h, [], mat)
		else:
			wall_x(s*(w-0.25), -depth+0.5, -0.5, 0, h, [], mat)
		for z: float in [-7, -21, -depth+3.1]:
			anchor(Vector3(s*(w-0.61), h-0.53, z))
	light(Vector3(1, 5.9, -7.5), 14, 2.1, Color("c2dfe5"))
	light(Vector3(goal_x, 5, -depth+7), 12, 2.5, Color("ffcc99"))
	if not woods:
		skyline(-10, w+142)

func _plant(w: float, depth: float) -> void:
	var land := Forest.new(self)
	for s: float in [-1, 1]:
		var count := int(depth/3.5)
		for i in count:
			var z := -2.0 - i*3.5
			if w < 15 and s < 0 and absf(z+12) < 5.2:
				continue
			var root := Vector3(s*(w-1.2-0.7*(i%3)), 0, z)
			land.pine(root, 9.4 + (i*7%5), 1.8+i%3*0.2)
			land.ferns(root - Vector3.RIGHT*s*0.86, 1.3)
			if i % 2 == 0:
				land.boulder(root - Vector3.RIGHT*s*0.9, Vector3(1.23,1.48,1.6))
		for i in 5:
			var p := Vector3(s*(w-4-i%3), 0.014+i*0.002, -3.4-i*6.4)
			land.patch(p, 2.2, 3.4, &"moss_dark" if i%2 else &"moss")
			land.ferns(p, 0.86)
	# Serrated skyline, with the doorway and its approach kept clear.
	for i in 7:
		var x := -w+2+i*(w-2)/3
		if depth > 40 and absf(x+12) < 3.3:
			continue
		land.pine(Vector3(x, 0, -depth+1.6), 10.4+i%4, 2.1)
	# Offset understory, gravel and scattered young firs break up the bare plane.
	for s: float in [-1,1]:
		for i in 22:
			var z := -1.52 - i*(depth-3.1)/22
			if w < 15 and s < 0 and absf(z+12) < 4.25:
				continue
			var x := s*(w-2.85 - 1.74*sin(i*1.9+s))
			_verge(land,Vector3(x,0,z),i,0.78)
		for j in 9:
			var z := -1.2 - j*1.59
			var x := (2.78+1.09*sin(j*0.88))*s
			_verge(land,Vector3(x,0,z),j,0.42)
	# Timber crib and safety stripes finish the line at the base of the trail.
	for i in 5:
		var p := Vector3((w-0.64), 1.25, -5.0-i*4.8)
		vbar(p+Vector3.BACK*2.36,p-Vector3.BACK*2.36,0.18,&"wood")
		vbox(p+Vector3(-0.02,-1.25,2.32), Vector3(0.23,1.59,0.21), &"wood")
		vbox(p+Vector3(-0.02,0.12,2.32), Vector3(0.25,0.15,0.23), &"paint_yellow")
	land.finish()

func _storefront(w: float, depth: float) -> void:
	for s: float in [-1, 1]:
		var face := s*(w-0.5)
		for i in int(depth/6):
			var z := -3.6-6*i
			if w < 15 and s > 0 and absf(z+12) < 4:
				continue
			_awning(face,z,-s)
			vbox(Vector3(face-s*1.48,0,z),Vector3(2.84,0.054,5.92),&"concrete_dark")
			for edge: float in [-1,1]:
				vbox(Vector3(face-s*2.92,0,z+1.47*edge),Vector3(0.27,0.096,2.91),&"concrete")
			if i % 3 == 0:
				_street_light(face-s*0.58,z+2.17,-s)
			for j in 4:
				vbox(Vector3(face-s*0.15,0.18+j*0.23,z),Vector3(0.22,0.16,4.76),&"trim")
			var height := 10.4 + (i*3+int(s)+1)%5
			box(Vector3(face, 10, z), Vector3(0.78, height-10, 5.82), &"brick")
			for y: float in [2.4, 6.4, height-1.6]:
				ChunkDress.bay_window_cool(self, Vector3(face-s*(0.43 if y > 10 else 0.04), y, z), 4.4, 1.86, Vector3.LEFT*s, i)
			vbox(Vector3(face-s*0.72, 3.8, z), Vector3(1.55, 0.28, 4.96), &"panel_green" if i%2 else &"paint_red")
			vbox(Vector3(face-s*0.36, 0.35, z+2.55), Vector3(0.65, 6, 0.22), &"trim")
		ChunkDress.lane(self, s*1.4, -12, -2, 0.085, 0, &"paint_white")

func _house(woods: bool) -> void:
	var panel := &"wood" if woods else &"brick"
	var roof := &"panel_green" if woods else &"panel_blue"
	# Both doors line up with open parkland. Stairs rise through a real cutout.
	for z: float in [-15, -28]:
		wall_z(z, -6, 6, 0, 4, [0.0], panel)
		wall_z(z, -6, 6, 4, 7.5, [-3.3, 3.3], panel, 0.5, true, 3.4, 2.8)
	for s: float in [-1, 1]:
		window_x(s*5.75,-27.75,-15.25,0,4,-21.5,4.2,0.65,3.55,panel)
		window_x(s*5.75,-27.75,-15.25,4,7.5,-21.5,5.3,0.55,3.2,panel)
		vbox(Vector3(s*5.78,3.68,-21.5), Vector3(0.68,0.28,12.6), &"trim")
	floor_(-5.5,-1.7,-18.3,-15.25,4,panel,0.3)
	floor_(-5.5,-1.7,-27.75,-26.3,4,panel,0.3)
	floor_(-1.7,5.5,-27.75,-15.25,4,panel,0.3)
	stairs(Vector3(-3.6,0,-26.3),Vector3(-3.6,4,-18.3),2.65,&"steel_light")
	railing(Vector3(-1.68,4,-25.9),Vector3(-1.68,4,-18.65))
	floor_(-6.55,6.55,-28.8,-14.2,7.92,roof,0.42)
	if woods:
		for s: float in [-1, 1]:
			ramp(Vector3(s*6.45,7.96,-21.5), Vector3(0,10.6,-21.5), 14.45, roof, 0.28)
		box(Vector3(3.7,7.9,-25.65), Vector3(1.2,3.15,1.1), &"brick")
	else:
		floor_(-6,6,-14.75,-12.2,4,&"steel_light",0.26)
		railing(Vector3(-5.9,4,-12.25),Vector3(2.4,4,-12.25))
		anchor(Vector3(4.25,4,-12.26))
	_barricade(3.1,-24.3,&"paint_white")
	for y: float in [3.45, 7.21]:
		Fixtures.strip(self,Vector3(0,y,-20),2.4,true,&"lamp_warm")
		light(Vector3(0,y-0.34,-20),8,2,Color("ffce93"))
	anchor(Vector3(0,7.48,-14.38))
	anchor(Vector3(0,7.48,-28.62))

# Scenery uses the room's batched surfaces. None of the strips, pebbles or
# foliage carve the navmesh or move the walkable contact planes.
func _verge(land: Forest, p: Vector3, index: int, scale_: float) -> void:
	var r := scale_ * (0.57+0.32*cos(index*3.71))
	land.patch(p+Vector3.UP*(0.024+index*0.0007),r*1.89,r*1.51,&"moss" if index%3 else &"moss_dark")
	land.ferns(p, r)
	for j in 3:
		var a := p + Vector3(cos(index+j*2.8),0,sin(index+j*2.8))*r
		var width := 0.06+0.09*absf(sin(index*2.41+j))
		vcyl(a,width,width*0.71,&"rock" if j else &"earth_dark",5,Basis.IDENTITY,width*0.5)

func _awning(x: float, z: float, d: float) -> void:
	for i in 9:
		var a := Vector3(x+d*0.1,3.62,z+0.38*(i-4))
		var b := a + Vector3(d*1.61,-0.65,0)
		var fabric := &"panel_green" if i%2 else &"panel_sand"
		vbar(a,b,0.378,fabric,0.075)
		vbox(b-Vector3.UP*0.17,Vector3(0.062,0.2,0.377),fabric)
	for s: float in [-1,1]:
		var a := Vector3(x+d*0.09,2.18,z+s*1.67)
		vbar(a,a+Vector3(d*1.48,0.74,0),0.07,&"trim")

func _street_light(x: float, z: float, d: float) -> void:
	var foot := Vector3(x,0,z)
	vcyl(foot,0.19,0.58,&"steel",8)
	vcyl(foot,0.083,4.56,&"trim",8)
	vbar(foot+Vector3.UP*4.15,foot+Vector3(d*1.51,4.69,0),0.098,&"steel")
	vbox(foot+Vector3(d*1.8,4.6,0),Vector3(0.82,0.17,0.42),&"trim")
	vbox(foot+Vector3(d*1.8,4.54,0),Vector3(0.69,0.064,0.35),&"lamp_warm")

func _facade(woods: bool) -> void:
	var beam := &"earth_dark" if woods else &"trim"
	for s: float in [-1,1]:
		for z: float in [-14.68,-28.32]:
			for x: float in [1.48,5.74]:
				vbox(Vector3(x*s,0,z),Vector3(0.31,7.53,0.32),beam)
			vbox(Vector3(3.43*s,3.67,z),Vector3(6.32,0.29,0.35),beam)
		for i in 9:
			vbox(Vector3(s*3.71,0.2+i*0.365,-14.725),Vector3(3.97,0.045,0.06),beam)
		# Slatted shutters and sloping braces framing the loading porch.
		var x := s*3.78
		vbox(Vector3(x,0.92,-14.58),Vector3(2.27,1.94,0.17),beam)
		for j in 7:
			vbox(Vector3(x,0.99+j*0.248,-14.45),Vector3(2.1,0.202,0.12),&"panel_green" if woods else &"panel_blue")
		vbox(Vector3(x,0.79,-14.36),Vector3(2.55,0.16,0.62),&"concrete")
		vbar(Vector3(s*1.52,2.56,-14.52),Vector3(s*1.52,3.52,-12.56),0.17,beam)
		if woods:
			vbar(Vector3(s*6.49,7.98,-14.23),Vector3(0,10.68,-14.23),0.28,beam)
			for i in 4:
				var ux := i*1.32
				vbox(Vector3(s*(ux+0.62),7.92,-14.42),Vector3(1.2,2.13-ux*0.39,0.13),&"wood")
			vbar(Vector3(s*5.56,6.98,-14.44),Vector3(s*2.07,8.96,-14.44),0.21,beam)
			vbox(Vector3(s*1.54,0,-12.68),Vector3(0.24,3.56,0.24),beam)
	if woods:
		vbox(Vector3(0,3.54,-13.53),Vector3(4.41,0.25,2.72),&"panel_green")
	Fixtures.strip(self,Vector3(0,3.31,-14.14),1.71,true,&"lamp_dim")

extends RefCounted
## Kiln 09. All wall relief stays outside the travel lanes. Window openings remain clear.
const BOARD := "res://assets/models/oms_survival/boarded_window.glb"

static func decorate(c: ChunkLvl) -> void:
	_yard(c)
	# Flush weathering under the chalk. Keep the 5 mm clearance to the drawing.
	_wall_wear(c, Vector3(-3.5, 1.55, -0.5), Vector3.FORWARD)
	_wall_wear(c, Vector3(0, 1.55, -36), Vector3.BACK)
	for side: float in [-1, 1]:
		var x := 13.0 * side
		_wall_wear(c, Vector3(x, 5.6, -19), Vector3.LEFT * side)
		# The gallery wall carries a faded paint course well below the chalk.
		c.vbox(Vector3(side * 12.985, 4.52, -19), Vector3(0.03, 0.21, 17.8),
			&"paint_red" if side < 0 else &"paint_blue")
		ChunkDress.wall_pipe(c, x, -side, 7.25, -35.6, -0.5, 0.13, &"rust")
		ChunkDress.wall_pipe(c, x, -side, 7.66, -35.6, -0.5, 0.1, &"pipe_brass")
		for z in [-6,-13,-24,-31]:
			c.vbox(Vector3(side * 12.88, 0, z), Vector3(0.24, 7, 0.36), &"trim")
			c.vbox(Vector3(side * 12.74, 4.1, z), Vector3(0.06, 2.86, 0.33), &"paint_red" if side < 0 else &"paint_blue")
		for z in [-8,-16,-22,-29]:
			c.prop(BOARD, Vector3(side * 12.86, 4.92, z), -side * PI / 2)
		for z in [-10.0,-28.0]:
			_cable(c, Vector3(x,7.15,z), Vector3(8.7*side,8.4,-19), 1.15)
		for i in 4:
			ChunkDress.stain(c, side*(2+i),-7-7*i,5.2,3.8,0,true)
		for strip in [[-34,-30.8],[-30.54,-21.6],[-21.45,-11.88],[-11.52,-3]]:
			ChunkDress.lane(c,side*2.7,strip[0],strip[1],0.105,0,&"trim_light")
		for z in [-9.6,-13,-24,-28.5]:
			var tip := Vector3(side*2.15,0.016,z)
			for dx: float in [-0.38,0.38]:
				c.vbar(tip,tip+Vector3(dx,0,-0.5),0.14,&"paint_white",0.012)
		# Exterior light wells behind the vault openings. No collision or spawn-plane furniture.
		# Return walls and a sill floor close grazing views through the broken boards.
		c.vbox(Vector3(side*17, -2,-19),Vector3(0.18,7,9),&"brick_dark")
		c.vbox(Vector3(side*15.25, -0.22,-19),Vector3(3.5,0.22,5),&"concrete_dark")
		for lip: float in [-21.4, -16.6]:
			c.vbox(Vector3(side*15.25,0,lip),Vector3(3.5,5,0.16),&"corrugated")
		c.vbox(Vector3(side*16.8, 2.6,-19),Vector3(0.06,0.16,4),&"lamp_red")
		for z in [-20.25,-17.75]:
			c.vbox(Vector3(12.91*side,0.82,z),Vector3(0.14,2.4,0.16),&"rust")
			c.vbox(Vector3(12.82*side,2.58,z),Vector3(0.06,0.44,0.14),&"lamp_red")
		c.light(Vector3(side*12.3,2.68,-19),4.3,1.3,Color("ff6638"))
		# Exterior skyline is scenery beyond the vaultable walls, never an extra walkable floor.
		var tops := c._vis_tops.size()
		_skyline(c,side)
		c._vis_tops.resize(tops)
	var before_roof := c._vis_tops.size()
	_kiln_roof(c)
	c._vis_tops.resize(before_roof)
	for x in [-10,-5,5,10]:
		c.vbox(Vector3(x,0,-35.92),Vector3(0.32,7.2,0.16),&"steel")
		c.vbox(Vector3(x,0.5,-35.82),Vector3(0.35,0.64,0.05),&"hazard")
	for x in [-5,5]:
		c.light(Vector3(x,3.55,-35.25),5.8,1.65,Color("ff7847"))
	for x in [-7.5,-2.5,2.5,7.5]:
		c.prop(BOARD, Vector3(x,4.14,-35.86))
		c.vbox(Vector3(x,3.32,-35.92),Vector3(2.6,0.24,0.16),&"trim")
		c.vbox(Vector3(x,3.36,-35.82),Vector3(1.7,0.08,0.06),&"lamp_red")
		c.vbox(Vector3(x,0,-40.0),Vector3(1.3,5,0.12),&"corrugated_rust")
	c.vbox(Vector3(0,-2,-41),Vector3(34,8,0.45),&"brick_dark")
	c.vbox(Vector3(0,-0.23,-38.75),Vector3(28,0.23,4.55),&"concrete_wet")
	for x: float in [-13.95, 13.95]:
		c.vbox(Vector3(x,0,-38.75),Vector3(0.18,6.1,4.55),&"corrugated")
	c.vbox(Vector3(0,6.6,-35.83),Vector3(26,0.2,0.34),&"trim")
	for z in [-10,-28]:
		_cable(c,Vector3(-13,7.35,z),Vector3(13,7.35,z),1.85)
		_cable(c,Vector3(-13,7.57,z+0.16),Vector3(13,7.5,z+0.16),1.25)
		for i in [-1,0,1]:
			var a := Vector3(i*6,5.5+1.85*pow(i*6.0/13,2),z)
			c.vpipe(a,a+Vector3.DOWN*0.49,0.024,&"cable",5)
			var b := Basis(Vector3.BACK,0.36 if i == 1 else 0.0)
			c.vboxc(a+Vector3.DOWN*0.51,Vector3(2.3,0.14,0.34),&"steel",b)
			c.vboxc(a+Vector3.DOWN*0.51-b.y*0.09,Vector3(2.1,0.07,0.24),&"cable" if i == 1 else &"lamp_warm",b)
	ChunkDress.stain(c, -6.45, -1.9, 3.8, 2.6, 0, true)
	ChunkDress.puddle(c, 5.15, -2.95, 2.4, 1.15, 0, 0.24)

## The drawing sits 5 mm off the wall. Keep the centre bare and put the
## enamel corners and hood outside the strokes so grazing views stay clear.
static func chalk_mount(c: ChunkBase, p: Vector3, normal: Vector3) -> void:
	_wall_wear(c, p, normal)
	for side: float in [-1, 1]:
		for end: float in [-1, 1]:
			var corner := p + normal * 0.015 + Vector3(0, 0.54 * side, 1.06 * end)
			c.vboxc(corner, Vector3(0.03,0.18,0.04), &"paint_yellow")
			c.vboxc(corner + Vector3(0,0.07*side,-0.13*end), Vector3(0.03,0.04,0.22), &"paint_yellow")
	var hood := p + normal * 0.078 + Vector3.UP * 0.78
	c.vboxc(hood,Vector3(0.156,0.096,1.54),&"trim")
	c.vboxc(hood + Vector3.DOWN*0.058,Vector3(0.086,0.023,1.36),&"lamp_dim")

static func _yard(c: ChunkBase) -> void:
	# The moving lids belong to SurvivalRise. Keep all fixed trim outside
	# their swept interior and leave room for both warning strips.
	for p: Vector3 in preload("res://game/modes/survival_rise.gd").CENTERS:
		ChunkDress.stain(c,p.x,p.z,2.4,2.6,0.003,true)
		c.vbox(p,Vector3(1.62,0.024,1.71),&"cable")
		for s: float in [-1,1]:
			var edge := p + Vector3(s*0.733,0,0)
			c.vbox(edge,Vector3(0.126,0.062,1.64),&"rust")
			c.vbox(p + Vector3(0,0,s*0.804),Vector3(1.34,0.049,0.072),&"trim")
			for z in [-0.69,0.69]:
				c.vcyl(edge + Vector3(0,0.062,z),0.041,0.015,&"steel_light",6)
			c.vbox(edge+Vector3.UP*0.062,Vector3(0.092,0.003,0.46),&"hazard")
	for z in [-5.4,-15.8,-25.5,-32.8]:
		c.vboxc(Vector3(0,0.004,z),Vector3(24,0.005,0.025),&"concrete_dark")
	for x in [-7.3,6.6]:
		c.vboxc(Vector3(x,0.005,-18),Vector3(0.03,0.005,33),&"concrete_dark")
	c.vbox(Vector3(-0.2,0,-11.4),Vector3(3.7,0.006,0.28),&"cable")
	c.vbox(Vector3(0.8,0,-23),Vector3(2.6,0.006,0.28),&"cable")
	ChunkDress.trench_drain(c,Vector3(-0.2,0.014,-11.4),3.7)
	ChunkDress.trench_drain(c,Vector3(0.8,0.014,-23),2.6)
	ChunkDress.puddle(c,-1.28,-11.95,3.8,2.1,0,0.43)
	ChunkDress.puddle(c,3.94,-10.78,2.7,3.91,0,-0.26)
	# A broken pallet and loose packing slats beside the near salvage cache.
	for i in 8:
		var plank := Vector3(-5.84-0.18*i,0.018,-9.6+0.29*sin(5.1*i))
		c.vboxc(plank,Vector3(0.13,0.034,1.1+0.29*cos(i)),&"wood",Basis(Vector3.UP,0.32*sin(i)))
	for i in 19:
		var scrap := Vector3(-5.8+1.6*sin(i*2.7),0.006,-8.6+1.7*cos(i*4.8))
		c.vboxc(scrap,Vector3(0.074+0.046*sin(i),0.008,0.19),&"paint_white" if i%4==0 else &"rust",Basis(Vector3.UP,i))
	for side: float in [-1,1]:
		var tyre := Vector3(-4.6+side*0.73,0.008,-21.65)
		c.vbar(tyre,tyre+Vector3(0.27,0,4.6),0.18,&"grime_heavy",0.004)
		c.vbar(tyre+Vector3(0.27,0,4.6),tyre+Vector3(1.46,0,7.88),0.18,&"grime_heavy",0.004)

static func _wall_wear(c: ChunkBase, p: Vector3, normal: Vector3) -> void:
	var along := normal.cross(Vector3.UP)
	var width := along.abs()
	var patch := width * 2.64 + Vector3.UP * 1.48 + normal.abs() * 0.001
	ChunkDress._patch(c, p + normal * 0.002, patch, &"grime_heavy")
	for i in 3:
		var streak := width * 0.26 + Vector3.UP * (0.68 + i * 0.28) + normal.abs() * 0.001
		ChunkDress._patch(c, p + normal * 0.003 + along * (0.75 - i * 0.81) + Vector3.DOWN * 0.68, streak)

static func _cable(c: ChunkBase, a: Vector3, b: Vector3, sag: float) -> void:
	var last := a
	for i in range(1,13):
		var t := i / 12.0
		var point := a.lerp(b,t) - Vector3.UP*4*sag*t*(1-t)
		c.vpipe(last,point,0.042,&"cable",5)
		last = point

static func _kiln_roof(c: ChunkBase) -> void:
	# Kiln stack behind the bricked-up bay. Broad iron bands break the
	# taper even through the narrow gap between the two crane lintels.
	var foot := Vector3(-5.3,6.2,-39.2)
	c.vcyl(foot,2.38,12.6,&"brick_dark",20,Basis.IDENTITY,1.19)
	for level: float in [1.5,4.35,6.1,8.5,11.8]:
		c.vcyl(foot+Vector3.UP*level,2.49-level*0.094,0.2,&"trim",20)
	for level: float in [9.05,10.48]:
		c.vcyl(foot+Vector3.UP*level,2.42-level*0.094,0.71,&"paint_white",20,Basis.IDENTITY,2.35-level*0.094)
	c.vcyl(foot+Vector3.UP*12.58,1.36,0.38,&"rust",20)
	c.vcyl(foot+Vector3.UP*12.97,1.14,0.05,&"cable",20)
	var ring := foot + Vector3.UP*7.15
	c.vcyl(ring,2.69,0.21,&"steel",16)
	for i in 12:
		var a := ring + Basis(Vector3.UP,i*TAU/12).z*2.56
		var b := ring + Basis(Vector3.UP,(i+1)*TAU/12).z*2.56
		c.vbar(a,a+Vector3.UP*1.14,0.068,&"trim")
		c.vbar(a+Vector3.UP*1.14,b+Vector3.UP*1.14,0.087,&"trim")
	for s: float in [-1,1]:
		var post := foot+Vector3(s*1.24,11.84,0)
		c.vbar(post,post+Vector3.UP*1.49,0.092,&"steel")
		c.vcyl(post+Vector3.UP*1.49,0.15,0.25,&"lamp_red",8)
	# Enclosed feed belt climbs above the east half of the rear factory.
	var start := Vector3(-2.9,12.95,-39.2)
	var end := Vector3(9.8,16.9,-39.2)
	c.vbar(start,end,1.78,&"corrugated_rust",1.17)
	c.vbar(start+Vector3.UP*0.68,end+Vector3.UP*0.68,2.04,&"trim",0.17)
	for i in 8:
		var a := start.lerp(end,i/8.0) + Vector3.BACK*0.93
		var b := start.lerp(end,(i+1)/8.0) + Vector3.BACK*0.93
		c.vbar(a+Vector3.DOWN*0.6,b+Vector3.UP*0.6,0.105,&"steel_light")
		c.vbar(a+Vector3.UP*0.6,b+Vector3.DOWN*0.6,0.105,&"steel")
	c.vbox(Vector3(9.8,6.5,-39.2),Vector3(4.4,11.9,4.2),&"panel_green")
	c.vbox(Vector3(9.8,18.4,-39.2),Vector3(5,0.3,4.65),&"trim")
	for x in [8.44,9.8,11.16]:
		c.vbox(Vector3(x,15.46,-37.04),Vector3(1.19,1.46,0.15),&"glass_dark" if x==9.8 else &"pane_warm")
		c.vbox(Vector3(x,15.98,-36.95),Vector3(1.19,0.1,0.09),&"trim")
	_cable(c,Vector3(11.9,14,-37.1),Vector3(16,12,-14),3.7)
	_cable(c,Vector3(-7.8,14.4,-39.2),Vector3(-17,11,-20),2.65)
	# Uneven awning and weathered furnace returns above the boarded bays.
	# Only shallow masonry details project past the existing wall face.
	var sheet := Basis(Vector3.RIGHT,0.18)
	for i in 5:
		var lip := Vector3(-10.15+i*2.06,7.36,-35.82)
		c.vboxc(lip,Vector3(2.04,0.14,1.73 if i!=1 else 1.24),&"corrugated_rust",sheet)
		c.vbar(lip+Vector3(0,-1.14,-0.17),lip+Vector3(0,-0.21,0.67),0.108,&"trim")
	c.vbox(Vector3(-6,6.99,-36.23),Vector3(10.47,0.51,0.47),&"brick_dark")
	c.vpipe(Vector3(-11.86,7.13,-35.89),Vector3(-8.66,7.13,-35.89),0.115,&"rust")
	for x in [-11.86,-11.35,10.58]:
		ChunkDress.pipe_collars(c,Vector3(x,0,-35.89),Vector3(x,7.13,-35.89),0.115,&"rust")
		c.vcyl(Vector3(x,0.34,-35.89),0.15,0.44,&"paint_yellow",8)
	for i in 5:
		c.vbox(Vector3(4.5+i*1.51,5.97,-35.938),Vector3(1.47,0.21,0.13),&"paint_red" if i!=2 else &"rust")

static func _skyline(c: ChunkBase, side: float) -> void:
	# Cooling towers, warning bands and a stepped silhouette beyond the high walls.
	var support := Vector3(side*13.8,-1,-38)
	c.vbox(support,Vector3(0.58,11.55,0.58),&"steel")
	c.vbar(support+Vector3.UP*7,support+Vector3(-3*side,10,0),0.32,&"steel")
	c.vbox(support+Vector3.UP*11.56,Vector3(0.31,0.26,0.31),&"lamp_red")
	c.vbox(Vector3(8.5*side,0,-46),Vector3(15,12,8),&"corrugated_rust")
	for i in 6:
		c.vbox(Vector3((2.3+i*2.4)*side,8.35,-41.94),Vector3(2.07,2.26,0.1),&"pane_warm" if i%3 else &"glass_dark")
	c.vbox(Vector3(8.5*side,11.92,-46),Vector3(15.3,0.28,8.44),&"trim")
	c.vbox(Vector3(8.5*side,9.42,-41.84),Vector3(14.75,0.14,0.16),&"steel")
	for i in 4:
		var p := Vector3(side*(38+i%2*4 if i < 2 else 18+i%2*4),-1,-5-i*9)
		var h := 10.0 + (i*3 + int(side)+2)%5
		c.vbox(p,Vector3(8,h,8.95),&"corrugated_rust" if i%2 else &"brick_dark")
		c.vbox(p+Vector3.UP*h,Vector3(8.35,0.26,9.1),&"trim")
		for j in 4:
			c.vbox(p+Vector3(-4.05*side,h-2.2,-3+j*2),Vector3(0.13,1.08,1.62),&"pane_warm" if j != i else &"glass_dark")
		if i % 2:
			var base := p+Vector3.UP*h
			c.vcyl(base,1.76,9,&"brick_dark",12,Basis.IDENTITY,1.06)
			for k in 3:
				c.vcyl(base+Vector3.UP*(6+k),1.34-0.08*k,0.45,&"paint_white",12)
			c.vcyl(base+Vector3.UP*9,1.23,0.29,&"trim",12)
			c.vcyl(base+Vector3.UP*9.3,0.18,0.32,&"lamp_red",8)

static func shop(c: ChunkBase) -> void:
	# Leave the middle of the side walls bare for chalk, and both shutters clear.
	for side: float in [-1, 1]:
		var duct_x := 7.0 * side
		# The original wide grime patch would float across the new doorways.
		ChunkDress._patch(c, Vector3(side * 6.57, 1.6, 6.598), Vector3(1.33, 1.52, 0.001), &"grime_heavy")
		var pipe_x := -5.96 if side < 0 else 7.19
		ChunkDress.pipe_collars(c, Vector3(pipe_x, 0, 6.45), Vector3(pipe_x, 4, 6.45),
			0.09, &"rust" if side < 0 else &"steel_light")
		ChunkDress.stain(c, duct_x, 3.75, 2.4, 3.8, 0, true)
		ChunkDress.pipe_collars(c, Vector3(duct_x, 3.63, 5.94), Vector3(9.4 * side, 3.63, 5.94), 0.13, &"steel")
		for z in [1.83, 4.97]:
			var foot := Vector3(4.0 * side, 0, z)
			c.vbox(foot, Vector3(0.55, 3.19, 0.23), &"trim")
			c.vbox(foot + Vector3.UP * 0.56, Vector3(0.59, 0.44, 0.24), &"hazard")
		c.vbox(Vector3(side * 4, 3.38, 3.4), Vector3(0.6, 0.36, 3.43), &"corrugated_rust")
		for z in [1.5, 5.54]:
			c.vbox(Vector3(duct_x, 3.76, z), Vector3(5.4, 0.24, 0.18), &"trim")
	_workbench(c)
	_foundry(c)
	_security(c)

## Rear wall of the machine shop. Keep fixtures beyond the AI travel limit at z = 5.48.
static func _workbench(c: ChunkBase) -> void:
	var bench := Vector3(-0.49, 0, 6.22)
	c.colbox(bench, Vector3(3.84, 0.96, 0.72))
	ChunkDress.bevel_box(c, bench + Vector3.UP * 0.90, Vector3(3.84, 0.12, 0.72), &"wood", 0.025)
	for x: float in [-1.76, 1.76]:
		var p: Vector3 = bench + Vector3.RIGHT * x
		c.vbox(p, Vector3(0.15, 0.84, 0.6), &"rust")
		c.vbar(p + Vector3(0, 0.11, 0.3), p + Vector3(0, 0.83, -0.3), 0.072, &"steel")
	c.vbox(bench + Vector3.UP * 0.20, Vector3(3.6, 0.05, 0.54), &"steel")
	for i in 4:
		var p := bench + Vector3(-1.28 + i * 0.79, 0.25, 0)
		c.vbox(p, Vector3(0.69, 0.38, 0.49), &"paint_green" if i % 2 else &"panel_sand")
		c.vbox(p + Vector3.UP * 0.38, Vector3(0.71, 0.048, 0.52), &"trim")
		c.vbox(p + Vector3(0, 0.24, -0.25), Vector3(0.28, 0.042, 0.026), &"steel_light")
	# A wall rack with steel spanners and insulated screwdrivers.
	c.vbox(Vector3(-0.62, 1.28, 6.54), Vector3(2.94, 1.16, 0.10), &"trim")
	for y in [1.48, 2.18]:
		c.vbox(Vector3(-0.62, y, 6.47), Vector3(2.84, 0.052, 0.05), &"steel")
	for i in 6:
		var head := Vector3(-1.81 + i * 0.24, 2.12, 6.41)
		var tail := head - Vector3.UP * (0.32 + i * 0.066)
		c.vbar(head, tail, 0.054, &"steel_light")
		c.vpipe(head, head + Vector3.FORWARD * 0.046, 0.079, &"steel_light", 6)
		c.vpipe(head, head + Vector3.FORWARD * 0.05, 0.035, &"cable", 6)
		c.vbar(tail, tail + Vector3(0.06, -0.09, 0), 0.032, &"steel_light")
		c.vbar(tail, tail + Vector3(-0.06, -0.09, 0), 0.032, &"steel_light")
	for i in 5:
		var p := Vector3(-0.30 + i * 0.22, 1.56, 6.41)
		c.vcyl(p, 0.016, 0.38, &"steel_light", 6)
		c.vcyl(p + Vector3.UP * 0.38, 0.052, 0.24, &"paint_red" if i % 2 else &"paint_yellow", 8)
	var chest := Vector3(0.57, 0.96, 6.23)
	var size := Vector3(1.05, 0.44, 0.56)
	c._prop_cols[c._cols.size()] = true
	c.colbox(chest, size)
	ChunkDress.kit(c, &"tool_chest", chest, size, false, PI)
	# Fixed bench vise, spindle and sliding handle.
	var vise := Vector3(-1.73, 0.96, 6.13)
	c.colbox(vise, Vector3(0.67, 0.37, 0.42))
	c.vcyl(vise, 0.23, 0.09, &"steel", 12)
	c.vbox(vise + Vector3.UP * 0.09, Vector3(0.61, 0.15, 0.23), &"paint_blue")
	for dx in [-0.21, 0.14]:
		c.vbox(vise + Vector3(dx, 0.18, 0), Vector3(0.16, 0.21, 0.32), &"paint_blue")
		c.vbox(vise + Vector3(dx, 0.38, 0), Vector3(0.16, 0.04, 0.35), &"steel_light")
	c.vpipe(vise + Vector3.RIGHT * 0.29, vise + Vector3(0.29, 0.34, 0), 0.024, &"steel_light")
	ChunkDress.stain(c, -0.74, 5.22, 2.88, 1.51, 0, true)
	ChunkDress.cage_light(c, Vector3(-0.62, 2.62, 6.38))
	_spill(c, Vector3(-0.62, 2.46, 5.94), Color("ffce95"), 3.6, 1.65)
	_ammo_crate(c)

static func _ammo_crate(c: ChunkBase) -> void:
	var base := Vector3(2.42, 0, 6.25)
	c.colbox(base, Vector3(1.32, 0.89, 0.62))
	c.vbox(base, Vector3(1.32, 0.89, 0.62), &"wood")
	for x: float in [-0.5, 0.5]:
		c.vbox(base + Vector3.RIGHT * x, Vector3(0.09, 0.9, 0.64), &"steel")
	for i in 3:
		# The pickup ray ends just ahead of the tins, never inside their collision boxes.
		var p := base + Vector3((i - 1) * 0.4, 0.9, 0.09)
		c.colbox(p, Vector3(0.36, 0.33, 0.43))
		c.vbox(p, Vector3(0.36, 0.29, 0.43), &"paint_green")
		c.vbox(p + Vector3.UP * 0.29, Vector3(0.38, 0.04, 0.45), &"trim")
		c.vbox(p + Vector3(0, 0.21, -0.224), Vector3(0.09, 0.10, 0.03), &"steel_light")
		for j in [-1, 0, 1]:
			c.vbox(p + Vector3(j * 0.048, 0.06, -0.217), Vector3(0.03, 0.1, 0.012), &"pipe_brass")

static func _foundry(c: ChunkBase) -> void:
	_spill(c,Vector3(-32.68,1.62,-6.1),Color("ff7438"),4.5,0.68)
	c.vbox(Vector3(-33.54,0,-6.2),Vector3(0.12,4,6.6),&"brick_dark")
	for z in [-9.1,-7.97,-4.3,-3.23]:
		var foot := Vector3(-33.3,0,z)
		ChunkDress.pipe_collars(c,foot,foot+Vector3.UP*4,0.146,&"pipe_brass")
		ChunkDress.valve(c,foot+Vector3.UP*(1.3 if z < -6.5 else 1.7),Vector3.RIGHT,0.27)
	var machine := preload("res://game/world/kiln_machine.gd").new()
	machine.install(c)
	for z in [-7.1,-6.1,-5.1]:
		ChunkDress.pipe_collars(c,Vector3(-33.16,2.52,z),Vector3(-33.16,3.2,z),0.14,&"steel")
		c.vbox(Vector3(-33.3,3.2,z),Vector3(0.55,0.8,0.78),&"corrugated_rust")
	ChunkDress.stain(c,-32.5,-5.9,1.75,4.0,0,true)

static func _security(c: ChunkBase) -> void:
	# A wall-mounted cable reel and task lamp identify the salvage corner without
	# a price board. Everything stays above the moving lid and the raised tray.
	var reel := Vector3(30.57, 3.22, 6.56)
	c.vpipe(reel, reel + Vector3.FORWARD * 0.27, 0.39, &"cable", 16)
	for z: float in [0.02, 0.28]:
		c.vpipe(reel + Vector3.FORWARD * z, reel + Vector3.FORWARD * (z + 0.05), 0.45, &"rust", 16)
	c.vpipe(reel + Vector3.FORWARD * 0.32, reel + Vector3.FORWARD * 0.39, 0.13, &"pipe_brass", 8)
	for i in 5:
		var offset := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 5) * 0.28
		c.vpipe(reel + offset + Vector3.FORWARD * 0.32, reel + offset + Vector3.FORWARD * 0.34, 0.095, &"cable", 8)
	_cable(c, reel + Vector3(0.39, 0, -0.15), Vector3(31, 3.63, 5.94), 0.46)
	ChunkDress.cage_light(c, Vector3(30.57, 3.59, 5.54))
	_spill(c, Vector3(30.57, 2.68, 5.24), Color("ffce93"), 2.8, 1.18)
	_spill(c,Vector3(32.7,1.9,3.34),Color("41baff"),4.6,1.6)
	c.vbox(Vector3(33.52,0,3.3),Vector3(0.16,4,6.6),&"panel_blue")
	c.vbox(Vector3(33.36,0,3.36),Vector3(0.33,1.11,4.3),&"trim")
	c.vbox(Vector3(33.17,1.1,3.36),Vector3(0.55,0.09,4.36),&"steel_light")
	for i in 3:
		for j in 2:
			var p := Vector3(33.32,1.74+j*0.89,2+i*1.36)
			c.vboxc(p,Vector3(0.24,0.84,1.28),&"cable")
			c.vboxc(p+Vector3.LEFT*0.14,Vector3(0.06,0.7,1.16),&"glass_dark")
			c.vboxc(p+Vector3(-0.175,-0.38,0.46),Vector3(0.02,0.033,0.13),&"lamp_red" if j == i else &"lamp_green")
			if j == i:
				continue
			for k in 6:
				var tall := 0.19+0.28*absf(sin(i+j+k*2.7))
				c.vbox(p+Vector3(-0.18,-0.29,-0.43+k*0.17),Vector3(0.026,tall,0.12),&"pane_cool")
			c.vbox(p+Vector3(-0.19,0.24,0),Vector3(0.02,0.03,0.93),&"lamp_cool")
	for z in [0.65,6.02]:
		c.vbox(Vector3(33.35,0,z),Vector3(0.37,3.45,0.91),&"steel")
		for j in 12:
			c.vbox(Vector3(33.14,0.31+j*0.24,z),Vector3(0.08,0.19,0.8),&"trim")
			c.vbox(Vector3(33.09,0.37+j*0.24,z-0.24),Vector3(0.03,0.04,0.12),&"lamp_green" if j%4 else &"lamp_red")

static func _spill(c: ChunkBase, p: Vector3, color: Color, radius: float, energy: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = color
	lamp.position = p
	lamp.omni_range = radius
	lamp.light_energy = energy
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 11
	lamp.distance_fade_length = 5
	c.add_child(lamp)

extends RefCounted
## West extension of Kiln 09. The shop owns the envelope, ramps and gates.
## The casting cradle and mould cart match the two islands in its nav mesh.
const WELL := Vector3(-6.35,0,14.4)
const CART := Vector3(-3.82,0,18.3)

static func build(c: ChunkBase) -> void:
	_casting_bed(c)
	_ladle(c)
	_tooling(c)
	_sluice(c)
	_gallery(c)
	# Shop is built as a static chunk. These lights follow its lifetime.
	_spill(c,WELL+Vector3(0,2.38,-0.72),7.8,2.56,Color("ff803e"))
	_spill(c,Vector3(-12.2,5.25,16.3),7.4,1.94,Color("9fb5bd"))
	_spill(c,Vector3(-5.4,4.35,21.4),6.2,1.55,Color("ffba83"))

static func _casting_bed(c: ChunkBase) -> void:
	c.colbox(WELL,Vector3(2.65,1.08,2.1))
	ChunkDress.stain(c,WELL.x,WELL.z,5.6,4.2,0,true)
	ChunkDress.bevel_box(c,WELL+Vector3.UP*0.18,Vector3(2.65,0.36,2.1),&"concrete_dark",0.054)
	ChunkDress.bevel_box(c,WELL+Vector3.UP*0.62,Vector3(2.36,0.52,1.91),&"rust",0.055)
	ChunkDress.bevel_box(c,WELL+Vector3.UP*0.951,Vector3(2.61,0.145,2.04),&"trim",0.034)
	# Five ingot cavities at different stages of cooling.
	for i in 5:
		var p := WELL + Vector3((i-2)*0.46,1.018,0)
		c.vbox(p,Vector3(0.42,0.029,1.78),&"cable")
		ChunkDress.bevel_box(c,p+Vector3.UP*0.042,Vector3(0.34,0.04,1.59),
			&"lamp_red" if i in [1,2] else &"rust",0.019)
		if i == 2:
			c.vbox(p+Vector3.UP*0.063,Vector3(0.22,0.003,1.08),&"lamp_warm")
	for side: float in [-1,1]:
		var edge := WELL + Vector3(0,0.5,side*0.97)
		c.vbox(edge,Vector3(2.28,0.17,0.046),&"cable")
		c.vbox(edge+Vector3(0,0.03,0.028*side),Vector3(2.04,0.079,0.014),&"lamp_red")
		for i in 6:
			c.vbox(edge+Vector3((i-2.5)*0.429,-0.16,0.02*side),Vector3(0.099,0.58,0.12),&"steel")
		c.vpipe(WELL+Vector3(1.19*side,0.57,-0.71),WELL+Vector3(1.19*side,0.57,0.71),0.094,&"pipe_brass")

static func _ladle(c: ChunkBase) -> void:
	# Two longitudinal rails carry a transverse trolley and a canted slag pot.
	for z in [8.14,14.4,22.72]:
		ChunkDress.truss_span(c,-15.8,-1.2,z,7.88,0.92)
	for s: float in [-1,1]:
		var track := WELL + Vector3(s*1.82,6.65,1)
		c.vbox(track,Vector3(0.24,0.32,16.78),&"rust")
		c.vbox(track+Vector3.DOWN*0.078,Vector3(0.39,0.08,16.78),&"cable")
		c.vbox(WELL+Vector3(1.82*s,6.21,0),Vector3(0.52,0.36,1.82),&"steel")
		for z in [-0.56,0.56]:
			var axle := WELL+Vector3(1.82*s,6.45,z)
			c.vpipe(axle+Vector3.LEFT*0.29,axle+Vector3.RIGHT*0.29,0.182,&"trim")
	c.vbox(WELL+Vector3.UP*6.13,Vector3(3.82,0.32,0.95),&"corrugated_rust")
	var center := WELL + Vector3.UP*4.86
	var tilt := Basis(Vector3.RIGHT,-0.19)
	var base := center - tilt.y*0.66
	c.colbox(WELL+Vector3.UP*4.11,Vector3(2.18,1.72,2.18))
	c.vcyl(base,0.77,1.38,&"rust",12,tilt,1.17)
	c.vcyl(base-tilt.y*0.047,0.79,0.12,&"cable",12,tilt)
	for y in [0.27,0.63,1.26]:
		c.vcyl(base+tilt.y*y,0.86+y*0.29,0.104,&"trim",12,tilt)
	c.vcyl(base+tilt.y*1.38,1.07,0.016,&"lamp_red",12,tilt)
	for s: float in [-1,1]:
		var hub := center+Vector3.RIGHT*s*1.24
		c.vpipe(hub-Vector3.RIGHT*0.49*s,hub+Vector3.RIGHT*0.22*s,0.24,&"steel_light")
		c.vpipe(hub+Vector3.RIGHT*0.21*s,hub+Vector3.RIGHT*0.26*s,0.13,&"trim")
		c.vbar(hub,hub+Vector3(-s*0.09,1.4,0),0.18,&"steel",0.33)
		for dz: float in [-1,1]:
			c.vbar(hub+Vector3(0,0.38,0),hub+Vector3(-s*0.08,1.34,dz*0.43),0.092,&"trim")
	for i in 8:
		var arm := tilt*Basis(Vector3.UP,i*TAU/8).z
		c.vbar(base+arm*0.819+tilt.y*0.15,base+arm*1.13+tilt.y*1.22,0.073,&"pipe_brass")

static func _tooling(c: ChunkBase) -> void:
	c.colbox(CART,Vector3(1.55,0.95,1.02))
	ChunkDress.stain(c,CART.x,CART.z,2.4,1.75,0,true)
	for side: float in [-1,1]:
		for end: float in [-1,1]:
			var wheel := CART + Vector3(side*0.57,0.15,end*0.36)
			c.vpipe(wheel+Vector3.FORWARD*0.084,wheel+Vector3.BACK*0.084,0.15,&"rubber")
			c.vpipe(wheel,wheel+Vector3.BACK*end*0.097,0.065,&"steel_light")
	ChunkDress.bevel_box(c,CART+Vector3.UP*0.33,Vector3(1.55,0.18,1.02),&"paint_green")
	for i in 3:
		var frame := CART+Vector3.UP*(0.422+i*0.171)
		c.vbox(frame,Vector3(1.41,0.148,0.93),&"steel")
		c.vbox(frame+Vector3.UP*0.148,Vector3(1.3,0.021,0.84),&"earth_dark")
		for side: float in [-1,1]:
			c.vbox(frame+Vector3(0,0.06,side*0.472),Vector3(0.52,0.047,0.067),&"rust")
	for i in 4:
		c.vbox(CART+Vector3((i-1.5)*0.324,0.932,0),Vector3(0.231,0.017,0.73),&"cable")

static func _sluice(c: ChunkBase) -> void:
	# Slotted quench drain with a wet return along the open eastern lane.
	c.vbox(Vector3(-5.65,0,16.57),Vector3(8.7,0.006,0.45),&"cable")
	ChunkDress.trench_drain(c,Vector3(-5.65,0.019,16.57),8.7,0.45)
	for s: float in [-1,1]:
		ChunkDress.lane_x(c,16.57+s*0.31,-8.25,-2.14,0.054,0,&"trim_light")
	ChunkDress.puddle(c,-7.42,16.33,3.8,2.12,0,-0.36)
	ChunkDress.puddle(c,-2.44,15.92,1.9,3.6,0,0.51)
	ChunkDress.stain(c,-1.62,16.45,2.5,2.72,0,true)
	for dz in [-0.46,0.46]:
		var riser := Vector3(-1.35,0,16.57+dz)
		ChunkDress.pipe_collars(c,riser,riser+Vector3.UP*6.34,0.126,&"rust")
		c.vpipe(riser+Vector3.UP*6.34,Vector3(-4.42,6.34,riser.z),0.126,&"rust")
		ChunkDress.valve(c,riser+Vector3(-0.15,1.18+dz*0.36,0),Vector3.LEFT,0.205)
	c.vbox(Vector3(-1.26,0.09,16.57),Vector3(0.123,0.6,0.64),&"cable")
	for i in 5:
		c.vbox(Vector3(-1.33,0.13+i*0.115,16.57),Vector3(0.022,0.043,0.62),&"steel_light")
	for z in [10.26,19.5]:
		ChunkDress.lane_x(c,z,-9.6,-6.45,0.076,0,&"trim_light")
	for i in 5:
		var scuff := Vector3(-7.82+0.14*i,0.007,10.48)
		c.vbar(scuff,scuff+Vector3(-0.22,0,0.67),0.068,&"trim_light",0.005)

static func _gallery(c: ChunkBase) -> void:
	# The clerestory and return pipes clear both west vault openings below.
	for i in 3:
		var mid := Vector3(-15.8,5.62,10.11+i*5.16)
		ChunkDress.bay_window_cool(c,mid,4.34,2.03,Vector3.RIGHT,i)
		c.vbox(mid+Vector3(0.071,-1.18,0),Vector3(0.18,0.14,4.72),&"trim")
	for z in [7.6,12.7,17.92,23.12]:
		var post := Vector3(-15.71,0,z)
		c.vbox(post,Vector3(0.18,7.88,0.27),&"rust")
		c.vbar(post+Vector3.UP*5.2,post+Vector3(1.98,7.85,0),0.22,&"trim")
	for y in [3.42,3.93]:
		ChunkDress.wall_pipe(c,-15.8,1,y,7.05,23.75,0.17,&"pipe_brass",0.28)
	for end: float in [-1,1]:
		var mark := Vector3(-9.78,2.014,16+end*1.78)
		c.vbar(mark,mark+Vector3.LEFT*3.48,0.09,&"paint_white",0.008)
		var tip := Vector3(-11.07,2.016,16+end*1.2)
		for edge: float in [-1,1]:
			c.vbar(tip,tip+Vector3(edge*0.38,0,-end*0.44),0.103,&"trim_light",0.009)
	for point in [Vector3(-12.2,5.56,16.3),Vector3(-5.4,4.67,21.4)]:
		for dx: float in [-1,1]:
			c.vbar(point+Vector3.RIGHT*dx,Vector3(point.x+dx,7.94,point.z),0.042,&"cable")
		c.vbox(point,Vector3(2.42,0.19,0.54),&"trim")
		c.vbox(point+Vector3.DOWN*0.09,Vector3(2.27,0.085,0.32),&"lamp_dim" if point.z>20 else &"lamp_cool_dim")

static func _spill(c: ChunkBase, p: Vector3, reach: float, intensity: float, tint: Color) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = tint
	lamp.light_energy = intensity
	lamp.omni_range = reach
	lamp.position = p
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 17
	lamp.distance_fade_length = 6
	c.add_child(lamp)

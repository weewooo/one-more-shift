extends Node3D
## Two-stage induction press. Static castings are batched with the shop.
## Only the moving head, instrument and heated inserts need live nodes.
const BED := 0.99
const OPEN := 1.81
const AXLE := Vector3(0, 1.34, 0.51)
var _ram := Node3D.new()
var _axle := Node3D.new()
var _needle := Node3D.new()
var _inserts: Array[MeshInstance3D] = []
var _heat := StandardMaterial3D.new()
var _lamp := OmniLight3D.new()
var _model: Node3D
var _height := 0.0
var _target := 0
var _duration := 0.0
var _elapsed := 0.0
var _temperature := 0.0

func install(c: ChunkBase) -> void:
	name = "KilnMachine"
	position = Vector3(-33.46, 0, -6.1)
	rotation.y = PI / 2
	# Extend the existing pipe-wall collider to the face of the bolted feet.
	c.colbox(Vector3(-33.03,0,-6.1),Vector3(0.94,2.55,2.4))
	_frame(c)
	c.add_child(self)

func _cast(c: ChunkBase, point: Vector3, size: Vector3, finish: StringName, edge := 0.025) -> void:
	ChunkDress.bevel_box(c, transform * point, size, finish, edge, basis)

func _frame(c: ChunkBase) -> void:
	_cast(c, Vector3(0,0.09,0.45),Vector3(2.4,0.18,0.9),&"steel")
	_cast(c, Vector3(0,0.51,0.4),Vector3(2.22,0.66,0.8),&"paint_red",0.065)
	_cast(c, Vector3(0,0.91,0.46),Vector3(1.7,0.16,0.82),&"steel_light")
	_cast(c, Vector3(0,1.42,0.09),Vector3(2.02,1.17,0.18),&"cable")
	_cast(c, Vector3(0,2.2,0.44),Vector3(2.38,0.54,0.84),&"paint_yellow",0.076)
	_cast(c, Vector3(0,2.51,0.38),Vector3(2.08,0.08,0.64),&"trim")
	_cast(c, Vector3(0,2.2,0.875),Vector3(1.24,0.33,0.036),&"trim",0.012)
	_cast(c, Vector3(0,0.51,0.81),Vector3(1.42,0.47,0.06),&"cable")
	for i in 12:
		var x := (i - 5.5) * 0.112
		c.vboxc(transform * Vector3(x,0.51,0.855),Vector3(0.064,0.38,0.026),&"steel",basis)
		c.vpipe(transform * Vector3(x,1,0.208),transform * Vector3(x,1.92,0.208),0.032,&"pipe_brass")
	for side: float in [-1,1]:
		var post := side * 0.965
		_cast(c, Vector3(post,1.37,0.3),Vector3(0.38,1.33,0.57),&"paint_red",0.05)
		c.vpipe(transform * Vector3(post,0.8,0.69),transform * Vector3(post,2,0.69),0.088,&"steel_light",12)
		for y: float in [0.87,1.87]:
			_cast(c, Vector3(post,y,0.61),Vector3(0.36,0.17,0.5),&"trim")
			c.vboxc(transform * Vector3(post,y,0.862),Vector3(0.275,0.09,0.01),&"hazard",basis)
		for y: float in [0.34,0.68,2.05,2.35]:
			var bolt := Vector3(side*1.012,y,0.78)
			c.vpipe(transform * bolt,transform * (bolt + Vector3.BACK*0.114),0.044,&"trim_light",6)
	# Dial to the left, raised one- and two-notch punch marks to the right.
	var dial := Vector3(-0.807,2.2,0.862)
	c.vpipe(transform * dial,transform * (dial + Vector3.BACK*0.021),0.153,&"trim",20)
	c.vpipe(transform * dial,transform * (dial + Vector3.BACK*0.026),0.131,&"paint_white",20)
	for i in 9:
		var tick := Basis(Vector3.BACK, (i-4)*0.48)
		c.vboxc(transform * (dial + tick * Vector3(0,0.108,0.028)),Vector3(0.009,0.026,0.004),
			&"paint_red" if i < 2 else &"trim",basis * tick)
	_cast(c,Vector3(0.808,2.2,0.87),Vector3(0.32,0.26,0.025),&"cable",0.01)

func _init() -> void:
	_heat.emission_enabled = true
	_heat.albedo_color = Color("7c2513")
	_heat.emission = Color("ff661e")
	_heat.emission_energy_multiplier = 0.26
	_part(self, Vector3(0,1.45,0.185),Vector3(1.41,0.92,0.01),_heat)
	_part(self, Vector3(0,0.51,0.843),Vector3(1.31,0.36,0.005),_heat)
	add_child(_ram)
	_ram.position.y = OPEN
	_part(_ram,Vector3(0,0.103,0.52),Vector3(1.52,0.16,0.62),ChunkMats.get_mat(&"trim"))
	_part(_ram,Vector3(0,0.016,0.52),Vector3(1.29,0.032,0.45),_heat)
	for side: float in [-1,1]:
		_part(_ram,Vector3(side*0.44,0.43,0.5),Vector3(0.18,0.6,0.2),ChunkMats.get_mat(&"steel_light"))
		_part(_ram,Vector3(side*0.51,0.105,0.835),Vector3(0.35,0.054,0.016),_heat)
	add_child(_axle)
	_axle.position = AXLE
	add_child(_needle)
	_needle.position = Vector3(-0.807,2.2,0.893)
	_needle.rotation.z = 1.82
	_part(_needle,Vector3(0,0.045,0),Vector3(0.014,0.12,0.007),ChunkMats.get_mat(&"paint_red"))
	for x: float in [0.72,0.842,0.894]:
		_inserts.append(_part(self,Vector3(x,2.2,0.89),Vector3(0.03,0.17,0.015),ChunkMats.get_mat(&"steel_light")))
	var stamp := TextMesh.new()
	stamp.text = "KILN / 09"
	stamp.font_size = 60
	stamp.pixel_size = 0.0038
	stamp.depth = 0.01
	var plate := MeshInstance3D.new()
	plate.mesh = stamp
	plate.position = Vector3(0,2.2,0.898)
	plate.material_override = ChunkMats.get_mat(&"paint_white")
	add_child(plate)
	_lamp.position = Vector3(0,1.38,0.88)
	_lamp.light_color = Color("ff9140")
	_lamp.omni_range = 2.45
	_lamp.light_energy = 0
	_lamp.visible = false
	add_child(_lamp)

func _ready() -> void:
	set_process(_target > 0)

func _part(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = mat
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

## Hidden sight options would otherwise leave a gap between die and receiver.
func _visible_bounds(node: Node3D, parent_xf := Transform3D.IDENTITY) -> AABB:
	var xf := parent_xf * node.transform
	var box := AABB()
	if node is MeshInstance3D and node.mesh:
		box = xf * node.mesh.get_aabb()
	for child in node.get_children():
		if child is Node3D and child.visible:
			var part := _visible_bounds(child, xf)
			if part.size != Vector3.ZERO:
				box = part if box.size == Vector3.ZERO else box.merge(part)
	return box

func activate(gun: WeaponDef, target_tier: int, duration: float) -> void:
	cancel()
	if gun == null or duration <= 0.0:
		return
	var view = load("res://game/weapons/revolver_view.gd")
	if not view.MODELS.has(gun.id) and not view.KilnView.PATH.has(gun.id):
		return
	_model = view.weapon_model(gun.id)
	view.apply_sights(_model, view.KilnView.RIG.get(gun.id, gun.id), gun.optic)
	_model.rotate_y(PI / 2)
	# Cap both barrel length and swept radius, including the equipped optic.
	var bounds := _visible_bounds(_model)
	var diameter := Vector2(bounds.size.y,bounds.size.z).length()
	_model.scale *= minf(1.26 / maxf(0.01,bounds.size.x), 0.49 / maxf(0.01,diameter))
	bounds = _visible_bounds(_model)
	_model.position -= bounds.get_center()
	_height = bounds.size.y
	_axle.add_child(_model)
	_axle.position = AXLE
	_axle.rotation.x = 0.0
	_ram.position.y = OPEN
	_target = target_tier
	_duration = duration
	_elapsed = 0.0
	set_process(true)

func cancel() -> void:
	if _model:
		_model.hide()
		_model.queue_free()
		_model = null
	_target = 0
	_axle.rotation.x = 0.0
	_axle.position = AXLE

func set_tier(current_tier: int) -> void:
	if _target > 0 and current_tier == _target:
		cancel()
	# Stamped I and II stay dark until the shop confirms payment.
	for i in _inserts.size():
		var on := current_tier == (1 if i == 0 else 2)
		_inserts[i].material_override = ChunkMats.get_mat(&"lamp_cool" if on else &"steel_light")

func _process(delta: float) -> void:
	if _target > 0:
		_elapsed += delta
		var t := minf(1.0, _elapsed / _duration)
		var lower := smoothstep(0.49,0.64,t) - smoothstep(0.86,1.0,t)
		var press := smoothstep(0.61,0.76,t) - smoothstep(0.79,0.91,t)
		_axle.rotation.x = TAU * smoothstep(0.0,0.49,t)
		_axle.position.y = lerpf(AXLE.y, BED + _height * 0.5, lower)
		_ram.position.y = lerpf(OPEN, BED + _height, press)
		_temperature = smoothstep(0.0,0.67,t) - 0.38*smoothstep(0.8,1.0,t)
	else:
		_ram.position.y = move_toward(_ram.position.y, OPEN, delta * 4.5)
		_temperature = move_toward(_temperature, 0.0, delta * 1.65)
		if _temperature == 0.0 and _ram.position.y == OPEN:
			set_process(false)
	_needle.rotation.z = lerpf(1.82,-1.82,_temperature)
	_heat.emission = Color("ff511e").lerp(Color("ffbb65"), _temperature)
	_heat.emission_energy_multiplier = 0.26 + _temperature * 1.75
	_lamp.visible = _temperature > 0.01
	_lamp.light_energy = 1.15 * _temperature

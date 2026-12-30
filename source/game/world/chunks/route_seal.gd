extends Node3D
## Static shutter behind the retained route. The streamer owns lifetime, collision and the player clip.
## Local +Z points into the retired room. Follow the parent through origin shifts without a process loop.

const ExitSign := preload("res://game/world/chunks/exit_sign.gd")
static var _cache := {}
var _view: MeshInstance3D
var port_at := Vector3.INF          ## opening it closes, in the room

## Close every port of a room that has no neighbours (Arena waves): the same gate the streamer drops behind a player,
## plus a blocker for shots, thrown bodies and the hook. It sits outside the room, so nav and spawn data stay untouched.
static func close_room(room: ChunkBase) -> void:
	for port: ConnectorDef in room._ent + room._ext:
		var gate := new()
		gate.name = "PortGate%d" % room.get_child_count()
		room.add_child(gate)
		gate.setup(port)
		var size := Vector3(ChunkBase.DOOR_W, ChunkBase.DOOR_H, 0.25)
		match port.type:
			ConnectorDef.STREET: size = Vector3(16, 6, 0.25)
			ConnectorDef.ROOFTOP: size = Vector3(8, 4, 0.25)
		var stop := StaticBody3D.new()
		stop.name = "Block"
		stop.collision_layer = 1
		stop.collision_mask = 0
		stop.add_to_group(&"surface_metal")
		var body := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		body.shape = box
		body.position = Vector3(0, size.y, size.z) * 0.5
		stop.add_child(body)
		gate.add_child(stop)

func setup(port: ConnectorDef) -> void:
	port_at = port.pos
	ExitSign.put_out(get_parent() as ChunkBase, port.pos)
	var direction := port.facing
	transform = Transform3D(Basis(Vector3.UP, atan2(direction.x, direction.z)), port.pos)
	var room := get_parent() as ChunkBase
	var wide := port.type == ConnectorDef.ROOFTOP and room != null and room.bounds.size.x > 9.0
	if _view == null:
		_view = MeshInstance3D.new()
		_view.name = "Shutter"
		add_child(_view)
	_view.mesh = _model(port.type, wide)

## Construct each variant once on the streamer's main thread. All other closures share it.
static func _model(kind: StringName, wide: bool) -> ArrayMesh:
	var key := &"roof_wide" if wide else kind
	if _cache.has(key):
		return _cache[key]
	ChunkMats.warm()
	var c := ChunkBase.new()
	match kind:
		ConnectorDef.STREET:
			# A ten-metre truck gate plus two independent sidewalk service bays.
			_gate(c, 0, 10.0, 6.0)
			for side: float in [-1.0, 1.0]:
				var x := side * 6.5
				_gate(c, x, 3.0, 3.5)
				_louver(c, Vector3(x, 4.75, 0.209), 3.0, 2.5)
			_gatehouse(c)
		ConnectorDef.ROOFTOP:
			_gate(c, 0, 8.0, 4.0)
			_plant(c, wide)
		_:
			_gate(c, 0, 3.0, 3.5)
			# Cover shallow oblique views through the recess behind the lintel and sill.
			c.vbox(Vector3(0, -0.22, 0.289), Vector3(3.44, 3.94, 0.076), &"trim")
	c._flush_mesh()
	var mesh := (c.get_node("Mesh") as MeshInstance3D).mesh as ArrayMesh
	c.free()
	_cache[key] = mesh
	return mesh

## The frame reaches z=0. Nothing protrudes into the retained room.
static func _gate(c: ChunkBase, x: float, w: float, h: float) -> void:
	var wide := w > 4.0
	var jamb := 0.25 if wide else 0.15
	var head := 0.39 if wide else 0.28
	var opening := w - 2.0 * jamb
	var height := h - head
	c.vbox(Vector3(x, 0, 0.215), Vector3(w, h, 0.07), &"trim")
	# Individual folded roller leaves seat in channels on both sides. A backing closes the joints.
	var rows := maxi(5, roundi((height - 0.16) / (0.50 if wide else 0.34)))
	var pitch := (height - 0.16) / rows
	for i in rows:
		var y := 0.16 + pitch * (i + 0.5)
		ChunkDress.bevel_box(c, Vector3(x, y, 0.144), Vector3(opening + 0.06, pitch - 0.009, 0.088), &"steel", 0.018)
		c.vboxc(Vector3(x, y - pitch * 0.27, 0.099), Vector3(opening, 0.027, 0.023), &"trim_light")
	for side: float in [-1.0, 1.0]:
		var edge := x + side * (w - jamb) * 0.5
		ChunkDress.bevel_box(c, Vector3(edge, height * 0.5, 0.119), Vector3(jamb, height, 0.208), &"trim", 0.019)
		c.vbox(Vector3(edge - side * jamb * 0.48, 0.07, 0.067), Vector3(0.035, height - 0.07, 0.131), &"trim_light")
		for y: float in [0.26, height - 0.34]:
			c.vboxc(Vector3(edge, y, 0.013), Vector3(jamb * 0.68, 0.118, 0.024), &"paint_yellow")
	ChunkDress.bevel_box(c, Vector3(x, 0.08, 0.121), Vector3(opening, 0.16, 0.138), &"trim", 0.017)
	ChunkDress.bevel_box(c, Vector3(x, h - head * 0.5, 0.121), Vector3(w, head, 0.224), &"trim", 0.027)
	# Locking dogs engage both guide rails. One amber stripe sits below the red stop signal.
	var y_lock := height * 0.42
	c.vboxc(Vector3(x, y_lock, 0.082), Vector3(opening, 0.206, 0.062), &"trim")
	c.vboxc(Vector3(x, y_lock, 0.044), Vector3(opening - 0.16, 0.046, 0.018), &"paint_yellow")
	for side: float in [-1.0, 1.0]:
		var lock := Vector3(x + side * (opening * 0.5 - 0.126), y_lock, 0.049)
		ChunkDress.bevel_box(c, lock, Vector3(0.22, 0.335, 0.078), &"trim_light", 0.013)
		for dy: float in [-0.085, 0.085]:
			c.vboxc(lock + Vector3(0, dy, -0.024), Vector3(0.118, 0.031, 0.045), &"trim")
	var indicator := Vector3(x, height - 0.13, 0.067)
	ChunkDress.bevel_box(c, indicator, Vector3(0.78, 0.244, 0.112), &"trim", 0.02)
	c.vboxc(indicator - Vector3.BACK * 0.055, Vector3(0.54, 0.082, 0.024), &"lamp_red")

static func _louver(c: ChunkBase, center: Vector3, w: float, h: float) -> void:
	c.vboxc(center, Vector3(w, h, 0.2), &"steel")
	c.vboxc(center - Vector3.BACK * 0.117, Vector3(w * 0.77, h * 0.65, 0.035), &"trim")
	for i in 6:
		c.vboxc(center + Vector3(0, (i - 2.5) * h * 0.103, -0.149),
				Vector3(w * 0.74, h * 0.056, 0.061), &"trim_light", Basis(Vector3.RIGHT, 0.32))

## Extend into the unloaded side. The lintel carries two rows of recessed factory glazing.
static func _gatehouse(c: ChunkBase) -> void:
	c.vbox(Vector3(0, -0.55, 1.96), Vector3(17.34, 13.0, 3.4), &"brick_dark")
	for side: float in [-1.0, 1.0]:
		c.vbox(Vector3(side * 5.0, 6, 0.217), Vector3(0.25, 6.45, 0.20), &"steel")
	for y: float in [7.6, 10.55]:
		for i in 6:
			var p := Vector3((i - 2.5) * 2.56, y, 0.205)
			c.vboxc(p, Vector3(2.07, 1.55, 0.148), &"trim")
			c.vboxc(p - Vector3.BACK * 0.095, Vector3(2.18, 0.074, 0.108), &"steel")
			c.vboxc(p - Vector3.BACK * 0.099, Vector3(0.06, 1.55, 0.08), &"steel")
			if (i == 1 and y < 9.0) or (i == 4 and y > 9.0):
				c.vboxc(p + Vector3(-0.49, 0.347, -0.085), Vector3(0.93, 0.63, 0.032), &"lamp_dim")
	for y: float in [6.1, 9.02, 12.36]:
		c.vboxc(Vector3(0, y, 0.173), Vector3(16.2, 0.171, 0.29), &"trim_light")

## The roof plant sits on a continuous service core. Broad landings have playable side decks 5 m lower.
static func _plant(c: ChunkBase, wide: bool) -> void:
	var width := 20.0 if wide else 8.0
	c.vbox(Vector3(0, -13.0, 1.91), Vector3(width, 17.12, 3.3), &"panel_blue")
	c.vbox(Vector3(0, 4.12, 1.91), Vector3(width + 0.16, 0.146, 3.48), &"trim_light")
	for s: float in [-1.0, 1.0]:
		_louver(c, Vector3(s * 1.73, 5.14, 1.06), 3.46, 1.75)
		c.vbox(Vector3(s * 1.73, 4.266, 1.979), Vector3(3.46, 1.75, 1.64), &"steel")
		if wide:
			var x := s * 6.95
			_louver(c, Vector3(x, -1.74, 0.209), 4.3, 2.4)
			for dx: float in [-2.64, 2.64]:
				c.vbox(Vector3(x + dx, -8.0, 0.13), Vector3(0.195, 12.12, 0.26), &"steel")
			c.vbox(Vector3(x, -5.3, 0.137), Vector3(5.5, 1.02, 0.26), &"trim")

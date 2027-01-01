extends ChunkLvl
## The four duel halls beside the ring: a shared closed shell with one skylight, and one theme each. Everything is built for one
## player and turned by 180 degrees for the other: same collision, other colour (s = 1 is the end at +Z, s = -1 the one at -Z).
## Built by online_maps.gd. No network state, loot or moving obstacles: both peers build the same from the map number.

const Paint := preload("res://game/world/chunks/room_paint.gd")
const Vegetation := preload("res://game/world/dress/vegetation.gd")
const Kit := preload("res://game/world/chunks/hall_kit.gd")
const WX := 18.6                      ## inner half width
const WZ := 17.0                      ## inner half length
const TOP := 15.1
const EAVE := 8.0

var s := 1.0
var team := &"paint_red"

func _layout() -> void:
	set_bounds(-20, 20, 0, 15, -20, 20)
	match chunk_id:
		&"duel_freight_yard":
			_roof(Rect2(-11.7, 4.6, 10.0, 10.0))
		&"duel_turbine_bay":
			_roof(Rect2(-10.7, 6.1, 8.0, 7.0))
		&"duel_skybridge":
			_roof(Rect2(-14.7, 2.1, 16.0, 15.0))
		_:
			_roof(Rect2())
	for side: float in [1.0, -1.0]:
		s = side
		team = &"paint_red" if s > 0.0 else &"paint_blue"
		match chunk_id:
			&"duel_freight_yard":
				_shell(&"wall_teal", &"panel_blue", &"pane_warm")
				_start(9.2, 2.5, 0.0, 0.0, &"panel_blue", 5.4)
				_freight()
			&"duel_turbine_bay":
				_shell(&"concrete", &"roof_dark", &"pane_cool")
				_start(9.2, 2.3, 0.0, 0.0, &"glaze_navy", 4.6)
				_turbine()
			&"duel_skybridge":
				_shell(&"concrete", &"brick_dark", &"pane_cool")
				_start(10.25, 3.75, 3.75, 3.5, &"concrete_dark", 5.2)
				_garden_side()
			&"duel_relay_court":
				_shell(&"concrete", &"panel_green", &"pane_cool")
				_start(10.25, 4.3, 4.3, 3.5, &"panel_green", 5.2)
				_relay()
	match chunk_id:
		&"duel_freight_yard":
			_crane()
		&"duel_turbine_bay":
			_gate()
		&"duel_skybridge":
			_skybridge()
		&"duel_relay_court":
			_relay_coil()

# ---- shared ---------------------------------------------------------------------------------------------------------

func _p(x: float, y: float, z: float) -> Vector3:
	return Vector3(x * s, y, z * s)

## Flat piece on a wall of this half: `side` = the long wall at x = WX, otherwise the end wall behind the start. u runs along it.
func _on(side: bool, u: float, y: float, w: float, h: float, d: float, mat: StringName, off := 0.0) -> void:
	if side:
		vbox(_p(WX - off - d * 0.5, y, u), Vector3(d, h, w), mat)
	else:
		vbox(_p(u, y, WZ - off - d * 0.5), Vector3(w, h, d), mat)

## Plates over the whole hall except one opening. Drawn only: the hook found no hold up there before either.
func _roof(hole: Rect2) -> void:
	const E := 20.6
	const Y := 15.2
	if hole.size.x <= 0.0:
		vbox(Vector3(0, Y, 0), Vector3(E * 2, 0.3, E * 2), &"roof_dark")
		return
	var a := hole.position
	var b := hole.end
	vbox(Vector3(0, Y, (a.y - E) * 0.5), Vector3(E * 2, 0.3, a.y + E), &"roof_dark")
	vbox(Vector3(0, Y, (b.y + E) * 0.5), Vector3(E * 2, 0.3, E - b.y), &"roof_dark")
	vbox(Vector3((a.x - E) * 0.5, Y, (a.y + b.y) * 0.5), Vector3(a.x + E, 0.3, hole.size.y), &"roof_dark")
	vbox(Vector3((b.x + E) * 0.5, Y, (a.y + b.y) * 0.5), Vector3(E - b.x, 0.3, hole.size.y), &"roof_dark")
	var m := hole.get_center()
	for e: float in [-1.0, 1.0]:
		vbox(Vector3(m.x + e * hole.size.x * 0.5, Y - 0.3, m.y), Vector3(0.22, 0.7, hole.size.y + 0.4), &"trim")
		vbox(Vector3(m.x, Y - 0.3, m.y + e * hole.size.y * 0.5), Vector3(hole.size.x, 0.7, 0.22), &"trim")

## Inner walls up to the roof: one flat face to run along, a painted foot, a sheet above it, a window band, lamps in the corners.
func _shell(wall: StringName, upper: StringName, pane: StringName) -> void:
	box(_p((WX + 20.0) * 0.5, 0, 0), Vector3(20.0 - WX, TOP, 40), wall, true)
	box(_p(0, 0, (WZ + 20.0) * 0.5), Vector3(WX * 2, TOP, 20.0 - WZ), wall, true)
	for side: bool in [true, false]:
		var l := (WZ if side else WX) * 2.0
		_on(side, 0, 0, l, 0.22, 0.09, &"trim")
		_on(side, 0, 0.22, l, 1.15, 0.05, upper if side else team)
		_on(side, 0, 1.37, l, 0.09, 0.08, &"trim_light")
		_on(side, 0, EAVE, l, 0.34, 0.2, &"trim")
		_on(side, 0, EAVE + 0.34, l, TOP - EAVE - 0.34, 0.04, upper)
		_on(side, 0, 9.55, l, 0.14, 0.12, &"trim")
		_on(side, 0, 12.45, l, 0.14, 0.12, &"trim")
		var n := 7 if side else 8
		for i in n:
			var u := (i + 0.5) * l / n - l * 0.5
			_on(side, u, 9.69, l / n - 0.5, 2.76, 0.06, pane)
			_on(side, u, 9.69, 0.08, 2.76, 0.1, &"trim")
			if i > 0:
				_on(side, u - l / n * 0.5, 0, 0.26, TOP, 0.09, &"trim")
	for x: float in [-1.0, 1.0]:                             # corner posts
		vbox(_p(x * (WX - 0.2), 0, WZ - 0.2), Vector3(0.4, TOP, 0.4), &"trim")

## Painted field on the floor, corners cut, for this half.
func _field(x: float, z: float, w: float, d: float, mat: StringName, lift := 0.011, cut := 0.5) -> void:
	var a := w * 0.5
	var b := d * 0.5
	Paint.poly(self, _p(x, 0, z), Paint.FLOOR_U, Paint.FLOOR_V, PackedVector2Array([Vector2(-a + cut, -b), Vector2(a - cut, -b), Vector2(a, -b + cut),
		Vector2(a, b - cut), Vector2(a - cut, b), Vector2(-a + cut, b), Vector2(-a, b - cut), Vector2(-a, -b + cut)]), mat, lift)

## Screen in front of a start, with a wall at each side where a high deck would look in. Ways out: left and right of the screen and
## to both flanks. Nobody shoots straight into it. The big number at the back
## tells which end this is.
func _start(z: float, height: float, wing: float, length: float, coat: StringName, w := 3.8) -> void:
	var at := _p(0, 0, z)
	box(at, Vector3(w, height, 1.2), coat, true)
	vbox(at, Vector3(w + 0.1, 0.24, 1.3), &"trim")
	vbox(at + Vector3.UP * height, Vector3(w + 0.12, 0.12, 1.32), &"trim")
	vbox(at + Vector3.UP * 0.9, Vector3(w + 0.04, 0.7, 1.24), team)
	for e: float in [-1.0, 1.0]:
		vbox(_p(e * (w * 0.5 - 0.02), 0.24, z), Vector3(0.16, height - 0.24, 1.3), &"trim")
		if length > 0.0:
			var side := _p(5.0 * e, 0, z - 0.6 + length * 0.5)       # stands apart: a way out between it and the screen
			box(side, Vector3(0.28, wing, length), coat, true)
			vbox(side, Vector3(0.36, 0.24, length + 0.04), &"trim")
			vbox(side + Vector3.UP * wing, Vector3(0.36, 0.12, length + 0.06), &"trim")
			vbox(side + Vector3.UP * 0.9, Vector3(0.32, 0.7, length + 0.02), team)
	_on(false, 0, 1.46, 7.6, 6.1, 0.06, &"trim")
	_on(false, 0, 1.6, 7.3, 5.8, 0.09, team)
	var number := Label3D.new()
	number.text = "1" if s > 0.0 else "2"
	number.font = UiStyle.head_font()
	number.font_size = 256
	number.pixel_size = 0.0175
	number.outline_size = 0
	number.modulate = Color("cad1c4")
	number.shaded = true
	number.double_sided = false
	number.position = _p(0, 4.5, WZ - 0.12)
	number.rotation.y = PI if s > 0.0 else 0.0
	add_child(number)

func _kit_cover(id: StringName, p: Vector3, size: Vector3, sideways := false) -> void:
	cover_col(p, size)
	ChunkDress.contact(self, p, size)
	ChunkDress.kit(self, id, p, size, sideways)

## Freight container, long side along z (or x): pressed ribs on the long sides, frame, doors with two lock bars at both ends.
func _container(base: Vector3, size: Vector3, coat: StringName, solid := true) -> void:
	if solid:
		colbox(base, size, true)
	var along_x := size.x > size.z
	var l := size.x if along_x else size.z
	var w := size.z if along_x else size.x
	var h := size.y
	var b := Basis(Vector3.UP, PI * 0.5) if along_x else Basis.IDENTITY
	var c := base + Vector3.UP * h * 0.5
	vboxc(c, Vector3(w - 0.12, h - 0.06, l - 0.12), coat, b)
	for e: float in [-1.0, 1.0]:
		var n := roundi((l - 0.5) / 0.52)
		for i in n:
			vboxc(c + b * Vector3(e * (w * 0.5 - 0.045), 0, (i + 0.5) * (l - 0.5) / n - (l - 0.5) * 0.5), Vector3(0.09, h - 0.36, 0.24), coat, b)
		for y: float in [-1.0, 1.0]:
			vboxc(c + b * Vector3(e * (w * 0.5 - 0.09), y * (h * 0.5 - 0.09), 0), Vector3(0.18, 0.18, l), &"trim", b)
			vboxc(c + b * Vector3(0, y * (h * 0.5 - 0.09), e * (l * 0.5 - 0.09)), Vector3(w - 0.3, 0.18, 0.18), &"trim", b)
		for x: float in [-1.0, 1.0]:
			vboxc(c + b * Vector3(x * (w * 0.5 - 0.1), 0, e * (l * 0.5 - 0.1)), Vector3(0.2, h, 0.2), &"trim", b)
			vboxc(c + b * Vector3(x * 0.42, 0, e * (l * 0.5 - 0.03)), Vector3(0.07, h - 0.36, 0.06), &"steel_light", b)
		vboxc(c + b * Vector3(0, 0, e * (l * 0.5 - 0.05)), Vector3(0.05, h - 0.36, 0.04), &"trim", b)

# ---- freight: a container swings under the yellow crane, the last sun falls on the pale floor -------------------------

func _freight() -> void:
	_field(12, 0, 5.4, 28, &"floor_worn")
	# Bank of two containers in line: a long side to run along, a slope up at this end, a way behind it.
	var bank := _p(12, 0, 0)
	if s > 0.0:
		for e: float in [-1.0, 1.0]:
			colbox(Vector3(12 * e, 0, 0), Vector3(4, 3, 16), true)
	for e: float in [-1.0, 1.0]:
		_container(bank + Vector3(0, 0, 4.0 * e), Vector3(4, 3, 7.96), &"wall_teal" if e * s > 0.0 else &"panel_blue", false)
	_wedge(12, -10.5, 5.0)
	# Goods at the free end of the bank: chest-high, against the container doors.
	_kit_cover(&"pallet_drums", _p(11.1, 0, 9.0), Vector3(1.8, 1.35, 1.7))
	_kit_cover(&"ibc_tote", _p(13.1, 0, 8.9), Vector3(1.5, 1.35, 1.5))
	# Flat loads in the corners, long side to the end wall.
	_long_crate(-9.5, 12.9)
	# End wall: the yard goes on, container behind container.
	for col in 14:
		var u := (col - 6.5) * 2.6
		if absf(u) < 4.2:
			continue
		for row in 3:
			var coat: StringName = [&"wall_blue", &"wall_teal", &"panel_blue", &"wall_green", &"wall_sand", &"panel_blue", &"wall_teal"][(col * 3 + row * 5) % 7]
			_on(false, u, row * 2.6 + 0.06, 2.5, 2.5, 0.12, &"trim")
			_on(false, u, row * 2.6 + 0.2, 2.24, 2.22, 0.1, coat, 0.06)
			_on(false, u, row * 2.6 + 0.2, 0.05, 2.22, 0.03, &"trim", 0.15)
			for q: float in [-0.42, 0.42]:
				_on(false, u + q, row * 2.6 + 0.2, 0.07, 2.22, 0.05, &"steel_light", 0.15)
	_gates(&"wall_sand", 2)
	light(_p(12, 6.5, 11), 13, 2.2, Color("ffcf96"))
	light(_p(12, 6.5, -11), 13, 1.5, Color("9fd0dc"))

## Closed loading gates in the long wall, flush enough to run along.
func _gates(coat: StringName, first: int) -> void:
	for i in 4:
		var u := (i - 1.5) * 8.4
		_on(true, u, 0, 5.5, 5.5, 0.07, &"trim")
		_on(true, u, 0.1, 5.0, 5.1, 0.09, coat)
		for k in 9:
			_on(true, u, 0.5 + k * 0.55, 5.0, 0.07, 0.11, &"trim")
		_on(true, u, 5.55, 5.7, 0.3, 0.3, &"trim")
		_on(true, u, 5.5, 3.6, 0.06, 0.2, &"lamp_warm" if (i + first) % 2 else &"lamp_dim")

func _crane() -> void:
	const H := 9.0
	for e: float in [-1.0, 1.0]:                             # it sits on brackets in the side walls
		vbox(Vector3((WX - 0.3) * e, H - 1.6, 0), Vector3(0.6, 1.5, 1.6), &"trim")
		vbar(Vector3((WX - 0.2) * e, 6.0, 0), Vector3((WX - 2.4) * e, H, 0), 0.3, &"trim")
	box(Vector3(0, H, 0), Vector3(37.2, 0.9, 0.9), &"crane_yellow")
	vbox(Vector3(0, H + 0.9, 0), Vector3(37.1, 0.12, 1.1), &"trim")
	vbox(Vector3(0, H - 0.12, 0), Vector3(37.1, 0.12, 1.06), &"trim")
	# The load: broadside to both starts, daylight under it.
	_container(Vector3(0, 4.3, 0), Vector3(11, 2.9, 2.9), &"glaze_teal")
	for x: float in [-3.6, 3.6]:
		box(Vector3(x, 8.5, 0), Vector3(0.9, 0.6, 1.3), &"trim")
		vbar(Vector3(x, 7.1, 0), Vector3(x, 8.6, 0), 0.14, &"cable")
		vbox(Vector3(x, 7.2, 0), Vector3(0.5, 0.2, 2.7), &"trim")
		anchor(Vector3(x, H - 0.1, 0))
	light(Vector3(0, 3.2, 0), 9, 1.6, Color("ffcf96"))

## Slope up to a bank, closed below. Rises from the outer end towards the middle.
func _wedge(x: float, z: float, l: float) -> void:
	var e := signf(z)
	ramp(_p(x, 0, z + e * l * 0.5), _p(x, 3, z - e * l * 0.5), 4, &"steel")
	var n := 10
	for i in n:                                          # closed flanks in steps below the plate
		var h := 3.0 * (i + 0.5) / n - 0.25
		if h > 0.1:
			box(_p(x, 0, z + e * (l * 0.5 - (i + 0.5) * l / n)), Vector3(3.9, h, l / n), &"trim")
	for q: float in [-1.96, 1.96]:
		vbar(_p(x + q, -0.1, z + e * l * 0.5), _p(x + q, 2.9, z - e * l * 0.5), 0.12, &"steel_light", 0.3)

# ---- turbine: two raised fans make a gate in the middle -----------------------------------------------------------------

func _turbine() -> void:
	_field(11, 0, 5.4, 26, &"floor_dark")
	var x := 5.5
	# Turbine housing: painted steel case with stiffening ribs, a deep louvred intake to each start, the exhaust duct up into the roof.
	# The two housings leave a throat of 4 m.
	box(_p(x, 0, 0), Vector3(7, 6.8, 5), &"paint_green", true)
	vbox(_p(x, 0, 0), Vector3(7.1, 0.5, 5.1), &"concrete_dark")
	vbox(_p(x, 6.8, 0), Vector3(7.2, 0.3, 5.2), &"trim")
	for q: float in [-1.0, 1.0]:                             # the long sides: ribs and one service door
		for k in 4:
			vbox(_p(x + q * 3.5, 0.5, -1.86 + k * 1.24), Vector3(0.14, 6.3, 0.18), &"steel")
		vbox(_p(x + q * 3.51, 0.5, 0), Vector3(0.1, 2.1, 0.94), &"steel_light")
	for e: float in [-1.0, 1.0]:
		var z := 2.5 * e
		vbox(_p(x, 1.1, z), Vector3(5.2, 4.5, 0.16), &"cable")
		for q: float in [-1.0, 1.0]:
			vbox(_p(x + q * 2.7, 0.9, z), Vector3(0.24, 4.9, 0.34), &"trim")
			vbox(_p(x + q * 3.38, 0.5, z), Vector3(0.24, 6.3, 0.24), &"steel")
		for y: float in [0.9, 5.56]:
			vbox(_p(x, y, z), Vector3(5.6, 0.24, 0.34), &"trim")
		for k in 11:
			vboxc(_p(x, 1.34 + k * 0.4, z + 0.09 * e), Vector3(5.16, 0.05, 0.3), &"steel_light", Basis(Vector3.RIGHT, 0.6 * e * s))
		vbox(_p(x, 5.98, z), Vector3(1.3, 0.42, 0.12), &"paint_yellow")
	vcyl(_p(x, 7.1, 0), 1.25, 0.4, &"trim", 20)
	vcyl(_p(x, 7.4, 0), 1.05, TOP - 7.6, &"steel_light", 20)
	for y: float in [9.2, 11.4, 13.6]:
		vcyl(_p(x, y, 0), 1.15, 0.16, &"trim", 20)
	# Bank beside it: flat in the middle, a slope to each side, a run behind it.
	box(_p(11, 0, 0), Vector3(4, 3, 6), &"concrete", true)
	vbox(_p(11, 2.8, 0), Vector3(4.06, 0.22, 6.02), &"steel_light")
	for e: float in [-1.0, 1.0]:
		ramp(_p(11, 0, 12 * e), _p(11, 3, 3 * e), 4, &"slab_pale")
		var n := 12
		for i in n:
			var h := 3.0 * (i + 0.5) / n - 0.3
			if h > 0.1:
				box(_p(11, 0, (12 - (i + 0.5) * 9.0 / n) * e), Vector3(3.94, h, 9.0 / n), &"concrete")
		for q: float in [-1.97, 1.97]:
			vbar(_p(11 + q, -0.1, 12 * e), _p(11 + q, 2.9, 3 * e), 0.1, &"concrete_dark", 0.3)
	_kit_cover(&"electrical_cabinet_wide", _p(12, 3.003, 0), Vector3(1.5, 1.85, 0.75))
	_kit_cover(&"pallet_boxes", _p(15.4, 0, 1.6), Vector3(1.65, 1.5, 1.4))
	_kit_cover(&"pallet_boxes", _p(15.4, 0, -1.6), Vector3(1.65, 1.1, 1.4))
	_rotor(6.2, 12.9)
	_long_crate(-6.4, 12.9)
	# Baffles: tall dark ribs, quiet between them.
	for i in 27:
		_on(true, i * 1.22 - 15.86, 1.46, 0.34, 6.4, 0.05, &"roof_dark")
	# Air intakes in the wall left and right of the number.
	for q: float in [-1.0, 1.0]:
		_on(false, q * 11.2, 2.3, 5.4, 4.6, 0.12, &"trim")
		_on(false, q * 11.2, 2.5, 5.0, 4.2, 0.13, &"cable")
		for k in 9:
			_on(false, q * 11.2, 2.62 + k * 0.46, 5.0, 0.2, 0.2, &"steel")
	light(_p(0, 6.4, 15.6), 13, 3.2, Color("ffe6c2"))
	light(_p(12, 6.0, 7.5), 12, 3.6, Color("e4ecf2"))
	light(_p(-12, 6.0, 7.5), 12, 3.6, Color("e4ecf2"))
	light(_p(5, 5.0, 7.2), 7, 1.6, Color("ffcf8c"))

## Spare rotor on its cradle: chest-high cover with a shape of its own.
func _rotor(x: float, z: float) -> void:
	var at := _p(x, 0, z)
	cover_col(at, Vector3(4.6, 1.7, 1.7))
	ChunkDress.contact(self, at, Vector3(4.6, 1.7, 1.7))
	vpipe(at + Vector3(-2.3, 0.86, 0), at + Vector3(2.3, 0.86, 0), 0.22, &"steel_light", 12)
	for i in 6:
		var r := 0.84 - 0.05 * i
		var dx := (-1.7 + i * 0.62) * s
		vpipe(at + Vector3(dx - 0.14, 0.86, 0), at + Vector3(dx + 0.14, 0.86, 0), r, &"steel_light" if i % 2 else &"bronze", 20)
	for e: float in [-1.0, 1.0]:
		vbox(at + Vector3(e * 2.05, 0, 0), Vector3(0.24, 0.78, 1.5), &"trim")
		vbox(at + Vector3(0, 0, e * 0.7), Vector3(4.5, 0.16, 0.18), &"trim")

func _long_crate(x: float, z: float) -> void:
	var at := _p(x, 0, z)
	cover_col(at, Vector3(4.2, 1.15, 1.5))
	ChunkDress.contact(self, at, Vector3(4.2, 1.15, 1.5))
	vbox(at, Vector3(4.2, 0.95, 1.5), &"wood")
	vbox(at + Vector3.UP * 0.95, Vector3(4.26, 0.2, 1.56), &"wood_old")
	for i in 4:
		vbox(at + Vector3(i * 1.3 - 1.95, 0, 0), Vector3(0.2, 1.0, 1.6), &"trim")

func _gate() -> void:
	# Lintel over the throat: closes the gate and holds the hook.
	box(Vector3(0, 6.0, 0), Vector3(4, 0.8, 2.6), &"steel_light")
	vbox(Vector3(0, 6.8, 0), Vector3(4.2, 0.3, 2.8), &"trim")
	vbox(Vector3(0, 5.94, 0), Vector3(2.4, 0.06, 0.4), &"lamp_warm")
	anchor(Vector3(0, 5.95, 0))
	light(Vector3(0, 4.6, 0), 8, 1.6, Color("ffcf8c"))

# ---- skybridge: plant nursery, brick foot and glass all round, a steel footbridge over the beds --------------------------------------------------------

func _garden_side() -> void:
	for side: bool in [true, false]:                         # panes from the brick foot up to the eaves, on all four walls
		var l := (WZ if side else WX) * 2.0
		var n := 14 if side else 15
		for i in n:
			var u := (i + 0.5) * l / n - l * 0.5
			if side or absf(u) > 4.4:
				_on(side, u, 1.6, l / n - 0.14, 6.2, 0.05, &"pane_cool")
				_on(side, u + l / n * 0.5, 1.46, 0.12, 6.5, 0.09, &"trim_light")
		for y: float in [3.6, 5.7]:
			for q: float in [-1.0, 1.0]:
				var gap := 0.0 if side else 4.0
				_on(side, q * (l * 0.5 + gap) * 0.5, y, l * 0.5 - gap, 0.1, 0.09, &"trim_light")
	light(_p(13, 7.0, 10), 16, 4.0, Color("fff2dc"))
	light(_p(13, 7.0, -10), 16, 4.0, Color("fff2dc"))
	light(_p(14.5, 3.4, -2), 11, 3.0, Color("fff2dc"))
	light(_p(0, 6.4, 15.6), 13, 4.0, Color("fff2dc"))      # the start behind the screens, dark against all the glass
	light(_p(6.5, 5.2, 3.0), 11, 2.6, Color("fff2dc"))
	light(_p(0, 4.4, 6.5), 8, 2.4, Color("fff2dc"))         # the inner face of the screens

func _skybridge() -> void:
	var garden := SkyGarden.new()
	garden.name = "AtriumGarden"
	garden.chunk_id = chunk_id
	garden.position.z = 21.0
	garden.build_static()
	add_child(garden)
	# One shallow arch over the bridge: two ribs outside the railings, tied at the crown.
	var last := []
	for i in 19:
		var t := i / 18.0 * 2.0 - 1.0
		var at := Vector3(8.7 * t, 3.75 + 7.2 * (1.0 - t * t), 0)
		if i > 0:
			for e: float in [-1.85, 1.85]:
				var a: Vector3 = last[0] + Vector3.BACK * e
				var b := at + Vector3.BACK * e
				var d := b - a
				var frame := Basis.looking_at(d, Vector3.UP)
				_col_xf(Transform3D(frame, (a + b) * 0.5), Vector3(0.36, 0.6, d.length()), false)
				vboxc((a + b) * 0.5, Vector3(0.36, 0.6, d.length() + 0.12), &"steel_light", frame)
				vboxc((a + b) * 0.5, Vector3(0.44, 0.12, d.length() + 0.1), &"trim", frame)
		if i % 3 == 0 and absf(t) < 0.7:
			vbar(at + Vector3(0, 0, -1.85), at + Vector3(0, 0, 1.85), 0.2, &"steel_light")
			for e: float in [-1.85, 1.85]:
				vbar(at + Vector3(0, 0, e), Vector3(at.x, 4.0, e * 0.8), 0.05, &"steel_light")
		last = [at]

# Keep the Endless garden bridge and its planting kit in their authored coordinates.
# Shorter galleries leave a clear cross aisle behind the foot of every staircase.
class SkyGarden extends "res://game/world/chunks/chunk_atrium_garden.gd":
	const MID := -21.0

	func _layout() -> void:
		set_bounds(-15, 15, 0, 10, MID - 14, MID + 14)
		_bridge()
		var plants := Vegetation.new(self)
		for side: float in [-1, 1]:
			var x := 11.5 * side
			floor_(x - 3, x + 3, MID - 6, MID + 6, DECK, &"steel", 0.38)
			# One long planted bank between gallery and outer lane.
			_planter(plants, Vector3(15.6 * side, 0, MID - 2 * side), Vector3(2.4, 1.15, 17))
			for end: float in [-1, 1]:
				var foot := Vector3(x, 0, MID + end * 13.75)
				var landing := Vector3(x, DECK, MID + end * 6)
				stairs(foot, landing, 3.2, &"steel")
				var edge := Vector3(8.6 * side, DECK, landing.z)
				railing(edge, edge - Vector3.BACK * end * 3.8)
				pillar(Vector3(9 * side, 0, MID + end * 5.55), 3.62, 0.44)
				# Beds: high and low in turn below the bridge, trees and low beds before the stairs.
				_planter(plants, Vector3(5.75 * side, 0, MID + 5.5 * end), Vector3(3.4, 1.45 if end == side else 0.9, 2.6))
				if end == side:
					var bed := Vector3(7.3 * side, 0, MID + 12.3 * end)
					_planter(plants, bed, Vector3(3.6, 0.9, 3.0))
					plants.tree(bed + Vector3.UP * 0.82, 6.2)
			# Suspension stays from _bridge meet the two steel cross beams.
			var z := MID + side * 3
			boxc(Vector3(0, 8.42, z), Vector3(29, 0.26, 0.30), &"steel")
			var hook := Vector3(2.7 * side, 8.17, z)
			box(hook, Vector3(1.05, 0.12, 0.48), &"paint_yellow")
			anchor(hook)
			vboxc(hook - Vector3.UP * 0.018, Vector3(0.72, 0.036, 0.24), &"lamp_warm")
			box(Vector3(5.75 * side, 0, MID), Vector3(0.65, 3.68, 0.65), &"steel", true)
		plants.finish()

	func _planter(plants: Vegetation, base: Vector3, size: Vector3) -> void:
		cover_col(base, size)
		ChunkDress.contact(self, base, size)
		vbox(base, Vector3(size.x - 0.06, size.y - 0.1, size.z - 0.06), &"concrete")
		vbox(base, Vector3(size.x, 0.16, size.z), &"trim")
		vbox(base + Vector3.UP * (size.y - 0.14), Vector3(size.x - 0.2, 0.06, size.z - 0.2), &"earth_dark")
		for e: float in [-1.0, 1.0]:
			vbox(base + Vector3(e * (size.x * 0.5 - 0.08), size.y - 0.18, 0), Vector3(0.16, 0.18, size.z), &"trim_light")
			vbox(base + Vector3(0, size.y - 0.18, e * (size.z * 0.5 - 0.08)), Vector3(size.x - 0.32, 0.18, 0.16), &"trim_light")
		# Broad leaves in a row, big enough to read from the other end.
		var leaves := Kit.new(self)
		leaves.at(base)
		var long_x := size.x > size.z
		var n := maxi(3, roundi(maxf(size.x, size.z) / 0.72))
		var row := (minf(size.x, size.z) - 0.4) * 0.27
		for i in n * 2:
			var u := ((i / 2 + 0.25 + 0.5 * (i % 2)) / n - 0.5) * (maxf(size.x, size.z) - 0.4)
			var v := row if i % 2 else -row
			leaves.bush(u if long_x else v, size.y - 0.1, v if long_x else u, 0.62 + 0.09 * (i % 3))

	# The dynamic instance has no scene path for ChunkLvl's per-scene support
	# cache. All walkable surfaces above have explicit collision.
	func _support_tops() -> void:
		_vis_tops.clear()

# ---- relay: relay station, transformers and switch cabinets, one busbar duct across the hall ------------------------------------------------------------------------

func _relay() -> void:
	_field(9, 4, 10.4, 10.4, &"floor_dark")
	_relay_house()
	# Transformers in the free quarter and halfway along the flank.
	_transformer(_p(6.4, 0, -8.6), Vector3(3.4, 2.5, 2.4))
	_transformer(_p(15.5, 0, -5.2), Vector3(1.9, 2.1, 3.4))
	# Switchgear beside the start: a row of cabinets as chest-high cover.
	var row := _p(-9.2, 0, 11.4)
	cover_col(row, Vector3(5.6, 1.5, 1.2))
	ChunkDress.contact(self, row, Vector3(5.6, 1.5, 1.2))
	vbox(row, Vector3(5.6, 1.4, 1.14), &"paint_green")
	vbox(row, Vector3(5.66, 0.16, 1.22), &"trim")
	vbox(row + Vector3.UP * 1.38, Vector3(5.7, 0.12, 1.26), &"trim")
	for i in 5:                                                # doors with a vent, a handle and one signal lamp each
		var door := row + Vector3(i * 1.12 - 2.24, 0, 0)
		vbox(door + Vector3.UP * 0.22, Vector3(1.0, 1.08, 1.2), &"steel_light")
		for e: float in [-1.0, 1.0]:
			for k in 4:
				vbox(door + Vector3(0, 0.34 + k * 0.09, e * 0.6), Vector3(0.6, 0.04, 0.04), &"trim")
			vbox(door + Vector3(0.36, 0.8, e * 0.61), Vector3(0.05, 0.24, 0.05), &"trim")
			vbox(door + Vector3(-0.3, 1.12, e * 0.6), Vector3(0.08, 0.08, 0.04), &"lamp_green")
	# Switchboard along the end wall, switch cabinets along the sides, cable trays above them.
	for q: float in [-1.0, 1.0]:
		for k in 4:
			var u := q * (5.9 + k * 3.3)
			_on(false, u, 1.5, 3.0, 5.6, 0.07, &"trim")
			_on(false, u, 1.7, 2.7, 5.2, 0.09, &"steel_light")
			_on(false, u, 4.2, 2.7, 0.12, 0.12, &"trim")
			for m in 3:                                              # dials over handles
				_on(false, u + (m - 1) * 0.8, 5.3, 0.5, 0.5, 0.12, &"paint_white")
				_on(false, u + (m - 1) * 0.8, 3.0, 0.12, 0.5, 0.16, &"trim")
	for i in 6:
		var u := (i - 2.5) * 5.6
		_on(true, u, 1.5, 4.4, 5.2, 0.06, &"trim")
		for m in 3:
			_on(true, u + (m - 1) * 1.4, 1.62, 1.3, 4.9, 0.09, &"steel_light")
			_on(true, u + (m - 1) * 1.4, 5.5, 0.9, 0.5, 0.11, &"cable")
			_on(true, u + (m - 1) * 1.4 + 0.45, 3.4, 0.08, 0.5, 0.13, &"trim")
			for y: float in [2.0, 2.2, 2.4, 2.6]:
				_on(true, u + (m - 1) * 1.4, y, 0.8, 0.07, 0.11, &"trim")
	_on(true, 0, 7.0, WZ * 2.0, 0.12, 0.42, &"steel")           # cable tray under the eaves
	for k in 4:
		_on(true, 0, 7.12 + 0.03 * (k % 2), WZ * 2.0, 0.09, 0.14 + k * 0.08, &"cable")
	light(_p(0, 6.4, 15.6), 13, 3.6, Color("ffe6c2"))
	light(_p(14, 5.5, 11), 15, 4.4, Color("ffe6c2"))
	light(_p(14, 5.5, -9), 15, 4.4, Color("e4ecf2"))
	light(_p(-6, 5.5, 12), 13, 3.6, Color("e4ecf2"))

func _transformer(at: Vector3, size: Vector3) -> void:
	colbox(at, size, true)
	ChunkDress.contact(self, at, size)
	var h := size.y - 0.35
	vbox(at, Vector3(size.x - 0.5, h, size.z - 0.5), &"panel_blue")
	vbox(at, Vector3(size.x, 0.22, size.z), &"trim")
	vbox(at + Vector3.UP * (h - 0.06), Vector3(size.x - 0.2, 0.16, size.z - 0.2), &"trim")
	var nx := roundi(size.x / 0.34)
	for i in nx:
		vbox(at + Vector3((i + 0.5) * size.x / nx - size.x * 0.5, 0.4, 0), Vector3(0.1, h - 0.7, size.z - 0.06), &"steel")
	for i in 3:
		var x := (i - 1) * size.x * 0.29 if size.x > size.z else 0.0
		var z := 0.0 if size.x > size.z else (i - 1) * size.z * 0.29
		vcyl(at + Vector3(x, h + 0.1, z), 0.16, 0.25, &"glaze_ivory", 10, Basis.IDENTITY, 0.1)

func _relay_coil() -> void:
	# Busbar duct across the hall: three copper bars on insulators in an open steel frame, hung high enough to be seen over both screens.
	box(Vector3(0, 7.4, 0), Vector3(10.4, 0.34, 0.5), &"trim")
	colbox(Vector3(0, 6.5, 0), Vector3(9.2, 2.14, 1.8))
	vbox(Vector3(0, 8.5, 0), Vector3(9.2, 0.14, 1.8), &"steel")
	vbox(Vector3(0, 6.5, 0), Vector3(9.2, 0.14, 1.8), &"steel")
	for i in 5:
		var x := (i - 2) * 2.27
		for z: float in [-0.84, 0.84]:
			vbox(Vector3(x, 6.5, z), Vector3(0.14, 2.14, 0.12), &"steel_light")
	for z: float in [-0.5, 0.0, 0.5]:
		vbox(Vector3(0, 7.82, z), Vector3(9.4, 0.3, 0.09), &"bronze")
		for i in 4:
			vcyl(Vector3((i - 1.5) * 2.27, 8.12, z), 0.12, 0.38, &"glaze_ivory", 10)
	for e: float in [-1.0, 1.0]:
		anchor(Vector3(3 * e, 6.45, 0))
	light(Vector3(0, 5.4, 0), 10, 2.2, Color("e4ecf2"))

## A through passage on the ground, two opposite flights and an open firing gallery.
func _relay_house() -> void:
	var deck := _p(9, 3, 4)
	box(deck, Vector3(8, 0.4, 8), &"steel_light")
	vbox(deck + Vector3.UP * 0.02, Vector3(8.1, 0.36, 8.1), &"trim")
	for dx: float in [-1, 1]:
		var x := (9 + dx * 3.83) * s
		for z: float in [0.17, 7.83]:
			var inner := dx < 0.0 and z < 1.0                  # this one carries the coil
			box(Vector3(x, 0, z * s), Vector3(0.5, 8.3 if inner else 3.0, 0.5), &"trim", true)
		# Offset side doors and high windows leave the cross aisle open at z = 4.
		for z: float in [1.32, 6.68]:
			box(Vector3(x, 0, z * s), Vector3(0.28, 3, 2.0), &"panel_blue", true)
			box(Vector3(x, 3.4, z * s), Vector3(0.2, 1.05, 2.2), &"steel_light")
			vbox(Vector3(x, 3.9, z * s), Vector3(0.24, 0.3, 2.2), team)
		railing(Vector3(x, 3.4, 2.5 * s), Vector3(x, 3.4, 5.5 * s))
		# The stair on the spawn side climbs on the inside, the other climbs outside.
		var stair_x := (9 - dx * 2) * s
		var edge := (4 + dx * 4) * s
		stairs(Vector3(stair_x, 0, edge + dx * s * 6), Vector3(stair_x, 3.4, edge), 2.6, &"steel")
		vbox(Vector3(stair_x, 3.4, edge - dx * s * 0.13), Vector3(2.6, 0.012, 0.24), &"paint_white")
		box(Vector3((9 + dx * 2.35) * s, 3.4, edge - dx * s * 0.12), Vector3(2.9, 1.05, 0.2), &"steel_light")
		vbox(Vector3((9 + dx * 2.35) * s, 3.9, edge - dx * s * 0.12), Vector3(2.9, 0.3, 0.24), team)
	_kit_cover(&"electrical_cabinet_wide", _p(11.5, 3.4, 5.4), Vector3(1.6, 1.68, 0.66))
	light(_p(9, 2.4, 4), 6.5, 1.8, Color("e4ecf2"))
	# Split the central duel into short peeks without blocking the straight run between screens.
	_transformer(_p(2.65, 0, 2.3), Vector3(1.55, 2.46, 2.9))

## Everything one can stand on has its own collision.
func _support_tops() -> void:
	_vis_tops.clear()

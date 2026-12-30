extends ChunkLvl
## "Hatchery 7": the old clarifier became a fish farm. When dirty runoff reached the baths the crew left the eggs half sorted,
## hoisted the breeding trout into the hanging drum and fled. Own shell, nothing shared with the pumping station.
## Three ways: both floor lanes around the basin, the rim (closed over both gates), the gallery in the west.

const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const DressB := preload("res://game/world/chunks/dress_b.gd")
const Paint := preload("res://game/world/chunks/room_paint.gd")
const ROOMS := "res://assets/models/oms_rooms/"
const CENTER := Vector3(0, 0, -21)
const RADIUS := 6.4
const DECK := 2.4
const HIGH := 4.2
const W := 18.0
const CUT := 8.0
const COOL := Color("bcecff")
const ROSE := Color("ffaba2")
const FISH := [0.5, 0.0, 0.32, 0.12, 0.02, 0.17, -0.25, 0.07, -0.5, 0.2, -0.41, 0.0, -0.5, -0.2, -0.25, -0.07, 0.02, -0.17, 0.32, -0.12]
var kit: HallKit

func meta() -> Dictionary:
	return {"biome": &"factory", "weight": 0.8, "tags": PackedStringArray(["combat_room", "vroute"])}

func fx_biome() -> StringName:
	return &"factory"

func _layout() -> void:
	set_bounds(-W, W, -1.2, 11.6, -42, 0)
	entry(Vector3.ZERO)
	exit_(Vector3(0, 0, -42))
	kit = HallKit.new(self)
	_shell()
	_basin()
	_carousel()
	_deck_west()
	_baths()
	_east()
	_floor_paint()
	hazard_scene(&"electric", CENTER + Vector3(17.262, 0, 0), -PI * 0.5)
	for p: Vector3 in [Vector3(-6, 0, -7), Vector3(-6, 0, -35), Vector3(10, 0, -14), Vector3(10, 0, -28), Vector3(-12.4, 0, -21), Vector3(14.45, 0, -18.2), Vector3(7.4, 0, -7.1), Vector3(6.4, 0, -35), Vector3(9.4, 0, -21), Vector3(-9.2, 0, -17.6)]:
		slot(p, &"flank" if absf(p.x) > 9.5 else &"ground")
	slot(CENTER + Vector3(3, 0, 0))
	slot(CENTER + Vector3(-3, 0, 0))
	for end: float in [-1, 1]:
		slot(CENTER + Vector3(0, DECK, end * RADIUS), &"elevated")
		slot(CENTER + Vector3(-12.4, HIGH, end * 4), &"elevated")
	alt("clarifier rim")
	alt("drain gates")
	alt("upper sampling deck")
	reverb(Vector3(0, 5.4, -21), Vector3(2 * W, 11, 42), &"hall")

func _shell() -> void:
	floor_(-W, W, -42, 0, 0, &"concrete_dark", 1.2)
	HallKit.open_roof(self, -W, W, -42, 0, 11.5, &"corrugated", 0.5,
		[Rect2(-10.5, -14.6, 11.0, 5.2), Rect2(-10.5, -26.6, 11.0, 5.2), Rect2(-7.0, -38.6, 9.0, 5.0)])
	for end: float in [-1, 1]:
		var z := -21 + end * 20.75
		var face := z - end * 0.25
		wall_z(z, CUT - W, W - CUT, 0, 11, [0.0], &"lab")
		ChunkDress.door_surround(self, 0, face, -end, 0, DOOR_W, DOOR_H, end < 0)
		for x: float in [-9.7, -2.05, 2.05, 9.7]:
			vbox(Vector3(x, 0, face - end * 0.08), Vector3(0.32, 11, 0.24), &"trim")
		for x: float in [-5.87, 5.87]:
			vbox(Vector3(x, 0.02, face - end * 0.05), Vector3(7.3, 1.5, 0.1), &"tiles_red")
			vbox(Vector3(x, 1.52, face - end * 0.06), Vector3(7.3, 0.1, 0.14), &"trim_light")
			ChunkDress.bay_window_cool(self, Vector3(x, 6.3, face), 5.4, 4.2, Vector3(0, 0, -end), int(x) + 7)
			light(Vector3(x * 0.85, 6.0, z - end * 4.4), 12, 1.9, COOL)
		for side: float in [-1, 1]:
			_return(end, side, z)
		var s := end
		wall_x(s * (W - 0.25), -42 + CUT, -CUT, 0, 11, [], &"lab")
		_long_wall(s)
	for z: float in [-9, -15, -21, -27, -33]:
		ChunkDress.truss_span(self, 0.5 - W, W - 0.5, z, 11, 1.65)
		boxc(Vector3(0, 9.16, z), Vector3(2 * W - 1, 0.32, 0.4), &"trim")
		for side: float in [-1, 1]:
			var p := Vector3(4.5 * side, 8.84, z)
			box(p, Vector3(0.9, 0.18, 0.5), &"paint_yellow")
			anchor(p)
			vbox(p - Vector3.UP * 0.04, Vector3(0.66, 0.04, 0.3), &"lamp_warm")

## Splayed corner wall with its bank of three extraction fans and the duct they feed.
func _return(end: float, side: float, z: float) -> void:
	var a := Vector3((W - CUT) * side, 5.5, z)
	var b := Vector3((W - 0.25) * side, 5.5, z - end * (CUT - 0.25))
	var turn := Basis.looking_at(b - a, Vector3.UP)
	var mid := (a + b) * 0.5
	boxx(Transform3D(turn, mid), Vector3(0.5, 11, a.distance_to(b) + 0.15), &"panel_blue", true)
	var n := Vector3(-side, 0, -end).normalized()
	var u := Vector3.UP.cross(n).normalized()
	var o := mid + n * 0.25
	o.y = 0.0
	for k: float in [-5.1, 0.0, 5.1]:
		vboxc(o + u * k + n * 0.07 + Vector3.UP * 5.5, Vector3(0.24, 11, 0.3), &"trim", turn)
	vboxc(o + n * 0.05 + Vector3.UP * 0.75, Vector3(0.12, 1.5, 10.6), &"tiles_red", turn)
	vboxc(o + n * 0.07 + Vector3.UP * 1.56, Vector3(0.16, 0.1, 10.6), &"trim_light", turn)
	vpipe(o + n * 0.55 + u * -5.0 + Vector3.UP * 8.9, o + n * 0.55 + u * 5.0 + Vector3.UP * 8.9, 0.46, &"steel_light", 14)
	for k: float in [-4.2, -1.4, 1.4, 4.2]:
		vpipe(o + n * 0.55 + u * (k - 0.07) + Vector3.UP * 8.9, o + n * 0.55 + u * (k + 0.07) + Vector3.UP * 8.9, 0.52, &"trim", 14)
	for i in 3:
		var c := o + u * ((i - 1) * 2.7) + Vector3.UP * 5.9
		Paint.arc(self, c, u, Vector3.UP, 0.0, 1.12, 0, 1, &"glass_dark", 20, 0.02)
		Paint.arc(self, c, u, Vector3.UP, 1.0, 1.24, 0, 1, &"steel_light", 20, 0.12)
		for k in 5:
			var blade := Vector2.from_angle(TAU * (k + 0.3 * i) / 5.0)
			Paint.poly(self, c, u, Vector3.UP, PackedVector2Array([blade * 0.14, blade.rotated(-0.32) * 1.02, blade.rotated(0.3) * 1.03]), &"trim_light", 0.107 + 0.004 * (k % 2))
		vcyl(c + n * 0.04, 0.2, 0.14, &"trim", 10, Basis(u, n, u.cross(n)))
		vpipe(c + Vector3.UP * 1.1 + n * 0.4, c + Vector3.UP * 2.7 + n * 0.4, 0.24, &"steel_light", 10)
		# Condensation ran down below every fan.
		Paint.poly(self, c, u, Vector3.UP, PackedVector2Array([Vector2(-0.7, -1.3), Vector2(-0.45, -2.6), Vector2(-0.5, -4.2), Vector2(0.05, -4.2), Vector2(0.1, -3.0), Vector2(0.4, -2.2), Vector2(0.65, -1.3)]), &"glaze_deep", 0.012)

func _long_wall(s: float) -> void:
	var x := s * (W - 0.5)
	var u := Vector3.FORWARD if s < 0.0 else Vector3.BACK
	vbox(Vector3(x - s * 0.05, 0, -21), Vector3(0.1, 2.5, 26), &"tiles_red")
	vbox(Vector3(x - s * 0.07, 2.5, -21), Vector3(0.14, 0.12, 26), &"trim_light")
	vbox(Vector3(x - s * 0.06, 8.1, -21), Vector3(0.14, 0.16, 26), &"trim")
	for i in 14:
		vbox(Vector3(x - s * 0.11, 0.1, -8.5 - i * 1.92), Vector3(0.05, 2.3, 0.14), &"trim")
	for i in 5:
		vbox(Vector3(x - s * 0.09, 0, -8.2 - i * 6.4), Vector3(0.22, 11, 0.32), &"trim")
	for i in 4:
		var c := Vector3(x, 5.5, -11.4 - i * 6.4)
		Paint.arc(self, c, u, Vector3.UP, 0.0, 2.05, 0, 1, &"pane_cool", 28, 0.03)
		Paint.arc(self, c, u, Vector3.UP, 2.0, 2.34, 0, 1, &"trim", 28, 0.12)
		for k in 28:
			var a := Vector2.from_angle(TAU * k / 28.0) * 2.0
			var b := Vector2.from_angle(TAU * (k + 1) / 28.0) * 2.0
			var in_ := Vector3(-s * 0.06, 0, 0)
			vbar(c + u * a.x + Vector3.UP * a.y + in_, c + u * b.x + Vector3.UP * b.y + in_, 0.1, &"trim_light", 0.14)
		vboxc(c - Vector3(s * 0.07, 0, 0), Vector3(0.09, 4.0, 0.1), &"trim")
		vboxc(c - Vector3(s * 0.07, 0, 0), Vector3(0.08, 0.1, 4.0), &"trim")

func _basin() -> void:
	vcyl(CENTER, 4.82, 0.03, &"water_lit", 48)
	Paint.arc(self, CENTER, Paint.FLOOR_U, Paint.FLOOR_V, 4.3, 4.8, 0, 1, &"glaze_mid", 48, 0.036)
	Paint.arc(self, CENTER, Paint.FLOOR_U, Paint.FLOOR_V, 0.0, 1.7, 0, 1, &"glaze_deep", 32, 0.036)
	for i in 9:
		var a := i * 2.4
		Paint.patch(self, cos(a) * (2.2 + 0.25 * (i % 4)), CENTER.z + sin(a) * (2.2 + 0.25 * (i % 4)), 0.95, 0.16, 0.03, &"glaze_ivory", 700 + i, a, 0.008, 0.3)
	var step := TAU / 24
	for i in 24:
		var angle := i * step
		var b := Basis(Vector3.UP, angle)
		var radial := b.z
		var outer := CENTER + radial * 7.94
		var next := CENTER + Basis(Vector3.UP, angle + step).z * 7.94
		var gate := i % 12 in [5, 6, 7]
		var xf := Transform3D(b, CENTER + radial * RADIUS + Vector3.UP * DECK * 0.5)
		if gate:
			# The rim runs on over both gates as a thin steel deck: 2.2 m headroom below.
			boxx(Transform3D(b, CENTER + radial * RADIUS + Vector3.UP * (DECK - 0.09)), Vector3(2.12, 0.18, 3.2), &"steel_light", false)
			vboxc(outer + Vector3.UP * (DECK - 0.11), Vector3(2.1, 0.22, 0.12), &"trim", b)
			vboxc(CENTER + radial * 4.8 + Vector3.UP * (DECK - 0.11), Vector3(1.3, 0.22, 0.1), &"trim", b)
		else:
			boxx(xf, Vector3(2.1, DECK, 3.2), &"concrete", true)
			if i % 12 in [4, 8]:
				var jamb := xf.origin + b.x * (1.06 if i % 12 == 4 else -1.06)
				vboxc(jamb, Vector3(0.05, 2.36, 3.0), &"glaze_deep", b)
				vboxc(jamb + radial * 1.4, Vector3(0.09, 2.3, 0.16), &"lamp_cool_dim", b)
			# Outside: dark skirt, lit sight glasses, steel hoop. Inside: tiled wall over the water.
			vboxc(outer + Vector3.UP * 0.32, Vector3(2.1, 0.64, 0.1), &"trim", b)
			vboxc(outer + Vector3.UP * 1.32, Vector3(2.1, 1.3, 0.07), &"glaze_deep", b)
			for dx: float in [-0.52, 0.52]:
				vboxc(outer + radial * 0.045 + b.x * dx + Vector3.UP * 1.36, Vector3(0.82, 0.78, 0.04), &"water_lit", b)
			vboxc(outer + radial * 0.06 + Vector3.UP * 1.32, Vector3(0.12, 1.38, 0.1), &"trim", b)
			vboxc(outer + radial * 0.03 + Vector3.UP * 2.06, Vector3(2.12, 0.12, 0.14), &"steel_light", b)
			vboxc(CENTER + radial * 4.8 + Vector3.UP * 1.0, Vector3(1.28, 1.9, 0.06), &"glaze_mid" if i % 2 else &"glaze_teal", b)
			vboxc(CENTER + radial * 4.77 + Vector3.UP * 2.0, Vector3(1.26, 0.12, 0.1), &"lamp_cool_dim", b)
			if i % 12 in [2, 3, 8, 9]:
				railing(outer + Vector3.UP * DECK, next + Vector3.UP * DECK)
		vboxc(outer + Vector3.UP * (DECK - 0.03), Vector3(2.12, 0.1, 0.24), &"trim_light", b)
		vboxc(CENTER + radial * 4.98 + Vector3.UP * (DECK + 0.008), Vector3(1.34, 0.016, 0.22), &"paint_white", b)
		if i % 3 == 1:
			Paint.patch(self, (CENTER + radial * 6.4).x, (CENTER + radial * 6.4).z, 1.6, 1.1, DECK, &"concrete_wet", 720 + i, angle, 0.006)
	for end: float in [-1, 1]:
		stairs(CENTER + Vector3(0, 0, end * 13.2), CENTER + Vector3(0, DECK, end * 8.0), 3.2, &"concrete_dark")
		for x: float in [-1.66, 1.66]:
			vbar(CENTER + Vector3(x, 0.1, end * 13.2), CENTER + Vector3(x, DECK - 0.05, end * 8.0), 0.14, &"trim", 0.34)
		for i in 10:
			vboxc(CENTER + Vector3(0, DECK * (i + 0.5) / 10.0 + 0.005, end * (13.2 - 5.2 * (i + 0.12) / 10.0)), Vector3(3.0, 0.012, 0.07), &"slab_pale")
	# Valve chests on the rim: cover for whoever goes over the top. They stand at the inner edge, the outer 1.9 m stay free.
	for side: float in [-1, 1]:
		var chest := Transform3D(Basis(Vector3.UP, PI * 0.25), CENTER + Vector3(4.05 * side, DECK, 4.05 * side))
		_prop_cols[_cols.size()] = true
		_col_xf(chest.translated_local(Vector3(0, 0.45, 0)), Vector3(1.5, 0.9, 0.7), false)
		_covers.append(chest * Vector3(0, 0, 1.1))
		_covers.append(chest * Vector3(0, 0, -1.1))
		vboxc(chest * Vector3(0, 0.45, 0), Vector3(1.46, 0.8, 0.66), &"glaze_deep", chest.basis)
		vboxc(chest * Vector3(0, 0.06, 0), Vector3(1.5, 0.12, 0.7), &"trim", chest.basis)
		vboxc(chest * Vector3(0, 0.87, 0), Vector3(1.54, 0.08, 0.74), &"steel_light", chest.basis)
		for x: float in [-0.42, 0.42]:
			ChunkDress.valve(self, chest * Vector3(x, 0.5, 0.33), chest.basis.z, 0.16)
	# Aerator: breaks the line between both gates.
	cover_col(CENTER, Vector3(1.9, 2.25, 1.9))
	vcyl(CENTER, 0.98, 0.3, &"trim", 16, Basis.IDENTITY, 0.86)
	vcyl(CENTER + Vector3.UP * 0.3, 0.74, 1.3, &"glaze_deep", 16)
	for y: float in [0.55, 0.95, 1.35]:
		vcyl(CENTER + Vector3.UP * y, 0.8, 0.09, &"steel_light", 16)
	vcyl(CENTER + Vector3.UP * 1.6, 0.8, 0.3, &"paint_coral", 16, Basis.IDENTITY, 0.96)
	vcyl(CENTER + Vector3.UP * 1.9, 0.96, 0.1, &"trim", 16)
	vcyl(CENTER + Vector3.UP * 2.0, 0.7, 0.25, &"water_lit", 16, Basis.IDENTITY, 0.35)
	for k in 8:
		var d := Vector3(cos(TAU * k / 8.0), 0, sin(TAU * k / 8.0))
		vbar(CENTER + d * 0.9 + Vector3.UP * 1.7, CENTER + d * 1.02 + Vector3.UP * 0.35, 0.06, &"steel_light")
	light(CENTER + Vector3.UP * 1.5 + Vector3(0, 0, 2.4), 7.0, 1.6, Color("8fe8dc"))

func _model(id: String, p: Vector3, yaw := 0.0, k := 1.0) -> void:
	prop(ROOMS + id + ".glb", p, yaw, k)

## Round things: two crossed boxes, close to the drawn circle.
func _round(base: Vector3, r: float, h: float) -> void:
	cover_col(base, Vector3(r * 1.6, h, r * 1.6))
	_prop_cols[_cols.size()] = true
	_col_only(Transform3D(Basis(Vector3.UP, PI * 0.25), base + Vector3.UP * h * 0.5), Vector3(r * 1.6, h, r * 1.6))

func _carousel() -> void:
	var foot := CENTER + Vector3.UP * 5.42
	_model("brood_carousel", foot)
	_prop_cols[_cols.size()] = true
	colbox(foot, Vector3(4.6, 3.1, 4.6))
	_prop_cols[_cols.size()] = true
	_col_only(Transform3D(Basis(Vector3.UP, PI * 0.25), foot + Vector3.UP * 1.55), Vector3(4.6, 3.1, 4.6))
	for side: float in [-1, 1]:
		_model("lift_boom", CENTER + Vector3(5.4 * side, 5.07, 0), 0.0 if side > 0.0 else PI)
		vbar(CENTER + Vector3(1.6 * side, 8.5, 0), CENTER + Vector3(2.4 * side, 9.1, 0), 0.12, &"steel_light")
		vbar(CENTER + Vector3(2.9 * side, 6.9, 0), CENTER + Vector3(5.4 * side, 9.05, 0), 0.05, &"cable")
		vbar(CENTER + Vector3(0, 8.5, 1.6 * side), CENTER + Vector3(0, 9.05, 0.5 * side), 0.12, &"steel_light")
	light(foot + Vector3.DOWN * 0.5, 11, 3.2, COOL)

func _deck_west() -> void:
	const PX := -12.4
	floor_(PX - 2.4, PX + 2.4, -28, -14, HIGH, &"steel_light", 0.34)
	for z: float in [-14.4, -21.0, -27.6]:
		for x: float in [-14.48, -10.98]:
			if z == -21.0 and x > -12.0:
				continue
			pillar(Vector3(x, 0, z), HIGH - 0.34, 0.42, &"trim")
			vbox(Vector3(x, 0, z), Vector3(0.6, 0.3, 0.6), &"concrete")
		vboxc(Vector3(PX, HIGH - 0.5, z), Vector3(4.6, 0.32, 0.3), &"trim")
	vboxc(Vector3(PX + 2.42, HIGH - 0.17, -21), Vector3(0.08, 0.36, 14), &"glaze_deep")
	for end: float in [-1, 1]:
		var z := -21 + end * 7.0
		stairs(Vector3(PX, 0, z + end * 7.8), Vector3(PX, HIGH, z), 2.0, &"steel")
		for x0: float in [PX - 2.34, PX + 1.06]:
			railing(Vector3(x0, HIGH, z - end * 0.06), Vector3(x0 + 1.28, HIGH, z - end * 0.06))
	railing(Vector3(PX - 2.34, HIGH, -27.94), Vector3(PX - 2.34, HIGH, -14.06))
	railing(Vector3(PX + 2.34, HIGH, -27.94), Vector3(PX + 2.34, HIGH, -24.4))
	railing(Vector3(PX + 2.34, HIGH, -17.6), Vector3(PX + 2.34, HIGH, -14.06))
	# Oilskins over the rail, sampling table and a rack of jars.
	for i in 3:
		var z := -18.6 - i * 0.8
		vboxc(Vector3(PX - 2.28, HIGH + 0.72, z), Vector3(0.16, 0.72, 0.58), &"paint_coral" if i != 1 else &"crane_yellow", Basis(Vector3.RIGHT, 0.04 * i))
		vboxc(Vector3(PX - 2.32, HIGH + 1.1, z), Vector3(0.26, 0.08, 0.54), &"paint_coral" if i != 1 else &"crane_yellow")
	kit.put(&"bench", Vector3(PX - 1.75, HIGH, -24.6), PI * 0.5)
	for i in 5:
		vcyl(Vector3(PX - 1.7, HIGH + 1.0, -23.7 - i * 0.42), 0.11, 0.24, &"water_lit" if i % 2 else &"glaze_pale", 8)
	for z: float in [-15.6, -26.4]:
		vboxc(Vector3(PX, HIGH - 0.66, z), Vector3(1.6, 0.1, 0.24), &"lamp_cool")
		light(Vector3(PX, HIGH - 1.1, z), 7.0, 1.6, COOL)

func _baths() -> void:
	for b: Array in [[-3.27, -3.62, 1.18, -0.3], [3.32, -3.56, 1.18, 0.4], [-5.2, -9.8, 1.0, 0.0], [5.2, -9.8, 1.0, 0.8], [-5.2, -32.2, 1.0, PI], [5.2, -32.2, 1.0, 2.4], [12.4, -9.8, 1.0, 1.2], [12.4, -32.2, 1.0, 2.0], [12.6, -21.0, 1.0, -PI * 0.5],
			[-12.94, -17.0, 1.0, PI * 0.5], [-12.94, -25.0, 1.0, PI * 0.5], [3.3, -38.2, 1.0, 2.9]]:
		var at := Vector3(b[0], 0, b[1])
		_round(at, 1.1 * b[2], 1.3 * (1.0 if b[2] > 1.0 else 1.0))
		_model("fry_tub", at, b[3])
	for b: Array in [[-7.53, -4.05, 0.21], [7.53, -4.05, -0.21], [-7.53, -37.95, -0.21], [7.53, -37.95, 0.21], [-3.33, -38.1, PI]]:
		var at := Vector3(b[0], 0, b[1])
		cover_col(at, Vector3(2.4, 1.1, 1.2))
		_model("roe_sorter", at, b[2])
	for x: float in [-7.05, 7.05]:
		for z: float in [-12.36, -29.64]:
			barrel(Vector3(x, 0, z))
	# Heat lamps hang over the warm baths, the cool ones light the way.
	for l: Array in [[5.2, -9.8, 1], [-12.94, -25.0, 2], [3.3, -38.2, 1], [-3.27, -3.62, 0], [12.6, -21.0, 0]]:
		var at := Vector3(l[0], 2.95, l[1])
		var top: float = HIGH - 0.34 if l[2] == 2 else 9.0
		vbar(at + Vector3.UP * 0.3, Vector3(at.x, top, at.z), 0.045, &"trim")
		vcyl(at + Vector3.UP * 0.05, 0.46, 0.28, &"paint_coral" if l[2] else &"trim", 14, Basis.IDENTITY, 0.15)
		vcyl(at, 0.33, 0.06, &"lamp_rose" if l[2] else &"lamp_cool", 12)
		light(at + Vector3.DOWN * 0.4, 6.5, 2.2, ROSE if l[2] else COOL)

func _east() -> void:
	for z: float in [-14.6, -27.4]:
		var at := Vector3(14.25, 0, z)
		_round(at, 1.6, 3.8)
		_model("pellet_silo", at, -PI * 0.5)
		var last := at + Vector3.UP * 3.75
		for i in 6:
			var a := (i + 1) * PI / 12.0
			var bend := at + Vector3.UP * 3.75 + Vector3(1.0 - cos(a), 1.9 * sin(a) + 0.9 * sin(a), 0) * 1.1
			vpipe(last, bend, 0.24, &"steel_light", 12)
			last = bend
		ChunkDress.pipe_collars(self, last, Vector3(17.6, last.y, z), 0.24, &"steel_light", 1.0)
	# Feed store and tools along the outer wall.
	for piece: Array in [[&"rack", -10.6, 1.0], [&"sacks", -31.4, 1.0], [&"cabinets", -24.0, 1.0], [&"rack", -31.8, -1.0], [&"lockers", -10.6, -1.0], [&"bottles", -21.0, -1.0]]:
		kit.put(piece[0], Vector3((17.4 - HallKit.PIECES[piece[0]][1] * 0.5 - 0.1) * piece[2], 0, piece[1]), -PI * 0.5 * piece[2], false)
	for item: Array in [[&"breaker", 17.4, -18.4, -1], [&"clock", -17.4, -14.6, 1], [&"first_aid", 17.4, -29.6, -1]]:
		kit.at(Vector3(item[1], 0, item[2]), PI * 0.5 * item[3])
		kit.draw(item[0])
	kit.put(&"control_desk", Vector3(-14.1, HIGH, -16.4), PI * 0.5)
	kit.put(&"cleaning_cart", Vector3(-15.6, 0, -33.2), PI * 0.5)
	for item: Array in [[&"wall_pipes", 17.5, -16.0, -1], [&"fire_station", -17.5, -12.0, 1], [&"wall_cables", 17.5, -27.6, -1]]:
		kit.hang(item[0], Vector3(item[1], 0, item[2]), PI * 0.5 * item[3])
	for item: Array in [[&"floor_drain", 4.4, -6.8, 0.5], [&"floor_mop", -9.0, -6.4, 0.8], [&"floor_hose", 9.4, -12.0, 0.2], [&"floor_drain", -9.0, -29.6, 0.0], [&"floor_hose", -1.8, -34.9, 1.8]]:
		kit.at(Vector3(item[1], 0.02, item[2]), item[3])
		kit.draw(item[0])

func _floor_paint() -> void:
	# Damp oval around the basin, hose arcs, footprints of spray and pale residue at every bath.
	Paint.arc(self, CENTER, Paint.FLOOR_U * 0.86, Paint.FLOOR_V, 8.0, 13.2, 0, 1, &"lab", 48, 0.004)
	Paint.arc(self, CENTER, Paint.FLOOR_U * 0.86, Paint.FLOOR_V, 13.2, 13.75, 0, 1, &"tiles_red", 48, 0.004)
	for p: Array in [[-6.5, -13.0, 5.0, 3.4], [7.5, -28.6, 4.6, 5.0], [-9.4, -24.0, 2.4, 7.0], [9.6, -15.8, 3.2, 6.4], [0.5, -5.2, 4.2, 3.0], [-0.6, -36.9, 5.2, 3.0], [13.0, -11.2, 5.0, 3.4], [-13.0, -33.8, 5.0, 4.4], [13.4, -31.6, 5.6, 4.0], [-12.8, -7.0, 5.0, 4.0]]:
		var n := int(absf(p[0] * 11.0 + p[1] * 5.0)) + 800
		Paint.patch(self, p[0], p[1], p[2], p[3], 0, &"flood", n, 0.0, 0.008, 0.2)
		Paint.patch(self, p[0] + 0.3, p[1] + 0.3, p[2] * 0.3, 0.12, 0, &"glaze_pale", n + 1, 0.3, 0.012, 0.3)
		Paint.patch(self, p[0] - 0.5, p[1] - 0.4, p[2] * 0.22, 0.1, 0, &"glaze_pale", n + 2, 0.2, 0.012, 0.3)
	for side: float in [-1, 1]:
		for r: float in [9.2, 9.5]:
			Paint.arc(self, CENTER, Paint.FLOOR_U * side, Paint.FLOOR_V * side, r, r + 0.09, -0.11, 0.09, &"slab_pale", 14, 0.014)
	for b: Vector2 in [Vector2(-3.27, -3.62), Vector2(3.32, -3.56), Vector2(-5.2, -9.8), Vector2(5.2, -9.8), Vector2(-5.2, -32.2), Vector2(5.2, -32.2), Vector2(12.4, -9.8), Vector2(12.4, -32.2), Vector2(12.6, -21), Vector2(3.3, -38.2), Vector2(-12.94, -17), Vector2(-12.94, -25)]:
		var from := fmod(absf(b.x * 3.1 + b.y), 1.0)
		Paint.arc(self, Vector3(b.x, 0, b.y), Paint.FLOOR_U, Paint.FLOOR_V, 1.35, 1.75, from, from + 0.34, &"slab_pale", 10, 0.014)
		Paint.arc(self, Vector3(b.x, 0, b.y), Paint.FLOOR_U, Paint.FLOOR_V, 1.2, 1.32, from + 0.4, from + 0.8, &"glaze_pale", 10, 0.014)
	# The number on both sides of the entry stair foot.
	for side: float in [-1, 1]:
		var o := Vector3(6.9 * side, 0, -13.4)
		Paint.poly(self, o, Paint.FLOOR_U, Paint.FLOOR_V, PackedVector2Array([Vector2(-0.5, 0.8), Vector2(-0.5, 0.52), Vector2(0.16, 0.52), Vector2(-0.24, -0.8), Vector2(0.1, -0.8), Vector2(0.5, 0.56), Vector2(0.5, 0.8)]), &"paint_white", 0.016)

## Drawn only: the trout in the drum and two shoals over the basin floor.
const Drift := preload("res://game/world/chunks/slow_turn.gd")

func _build_extra_dynamic() -> void:
	for ring: Array in [[2.6, 7, 0.1], [3.7, 11, -0.092]]:
		var shoal := Drift.new()
		shoal.speed = ring[2]
		shoal.position = CENTER + Vector3.UP * 0.045
		var mesh := MeshInstance3D.new()
		mesh.mesh = _shoal(ring[0], ring[1], signf(ring[2]))
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shoal.add_child(mesh)
		_dyn.add_child(shoal)
	var path := ROOMS + "brood_fish.glb"
	if ResourceLoader.exists(path):
		var school := Drift.new()
		school.speed = TAU / 34.0
		school.position = CENTER + Vector3.UP * 6.53
		var fish := (load(path) as PackedScene).instantiate() as Node3D
		PropMats.style_environment(fish)
		school.add_child(fish)
		_dyn.add_child(school)

static var _shoals := {}
static func _shoal(r: float, count: int, way: float) -> ArrayMesh:
	var key := "%s %s" % [r, count]
	if _shoals.has(key):
		return _shoals[key]
	var flat := PackedVector2Array()
	for i in range(0, FISH.size(), 2):
		flat.append(Vector2(FISH[i], FISH[i + 1]))
	var tris := Geometry2D.triangulate_polygon(flat)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for k in count:
		var a := TAU * (k + 0.28 * sin(k * 2.3)) / count
		var at := Vector3(cos(a), 0, -sin(a)) * (r + 0.16 * sin(k * 1.7))
		var ahead := Vector3(-sin(a), 0, -cos(a)) * way
		var across := Vector3.UP.cross(ahead)
		var size := 0.62 + 0.12 * (k % 3)
		for i in range(0, tris.size(), 3):
			var p := [flat[tris[i]], flat[tris[i + 1]], flat[tris[i + 2]]]
			var v: Array = p.map(func(q: Vector2) -> Vector3: return at + (ahead * q.x + across * q.y) * size)
			if (v[1] - v[0]).cross(v[2] - v[0]).y > 0.0:
				v.reverse()
			for q: Vector3 in v:
				st.add_vertex(q)
	st.set_material(ChunkMats.get_mat(&"paint_coral"))
	_shoals[key] = st.commit()
	return _shoals[key]

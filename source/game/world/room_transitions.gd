class_name RoomTransitions
extends RefCounted
## Builds the east side of a warehouse: the always-open MAIN route to the next hall plus decoration and landmarks.
## Main route by hall number: 1 = breakable window, 2 = wall breach, 0 = catwalk / rooftop route from the mezzanine.
## The roller-door tunnel at z = 0 is the optional BONUS route (opened by the room goal or an explosion).
## All coordinates are room-local (hall is 50 x 40 m, east wall at x = 25).

const GLASS := 1
const BREACH := 2
const CATWALK := 0
const WALL_X := 25.5

static func variant_for(room_number: int) -> int:
	return room_number % 3

static func variant_name(v: int) -> String:
	return ["CATWALK", "WINDOW", "BREACH"][v]

## Builds walls + corridor for the main route and returns {point, zone, kind}. `point` is where the exit sign hangs.
static func build_main(a: EnemyArena, room_number: int) -> Dictionary:
	var v := variant_for(room_number)
	match v:
		CATWALK:
			return _catwalk(a, room_number)
		GLASS:
			return _window(a, room_number, true)
		_:
			return _window(a, room_number, false)

## East wall pieces on the +z side with an opening z0..z1 (y from `sill` up to `top`), 2..20 originally.
static func _window(a: EnemyArena, room_number: int, glass: bool) -> Dictionary:
	var z0 := 5.5
	var z1 := 9.5
	var sill := 0.6 if glass else 0.0
	var top := 4.2
	a._box("WallE-1", Vector3(WALL_X, 5, -11), Vector3(1, 10, 18), true)
	a._box("WallE1a", Vector3(WALL_X, 5, (2.0 + z0) * 0.5), Vector3(1, 10, z0 - 2.0), true)
	a._box("WallE1b", Vector3(WALL_X, 5, (z1 + 20.0) * 0.5), Vector3(1, 10, 20.0 - z1), true)
	a._box("WallE1Header", Vector3(WALL_X, (top + 10.0) * 0.5, (z0 + z1) * 0.5), Vector3(1, 10.0 - top, z1 - z0), true)
	var zc := (z0 + z1) * 0.5
	if glass:
		a._box("WallE1Sill", Vector3(WALL_X, sill * 0.5, zc), Vector3(1, sill, z1 - z0))
		var pane := BreakableGlass.new()
		pane.name = "GlassWindow"
		pane.add_to_group(&"surface_glass")
		pane.size = Vector3(0.12, top - sill - 0.012, z1 - z0 - 0.012)
		pane.position = Vector3(WALL_X, (top + sill) * 0.5, zc)
		a.add_child(pane)
	else:
		# rubble from the breach: low, jumpable, readable
		for r in [Vector3(24.1, 0.2, 6.9), Vector3(24.6, 0.28, 8.3), Vector3(25.5, 0.15, 7.6)]:
			a._box("Rubble%d" % a.get_child_count(), r, Vector3(0.9, r.y * 2.0, 0.8))
	# corridor outside
	a._box("OutFloor", Vector3(31.0, -0.5, zc), Vector3(10, 1, z1 - z0 + 0.8))
	a._box("OutWallA", Vector3(31.0, 2.5, z0 - 0.2), Vector3(10, 5, 0.4), true)
	a._box("OutWallB", Vector3(31.0, 2.5, z1 + 0.2), Vector3(10, 5, 0.4), true)
	a._box("OutBack", Vector3(36.2, 2.5, zc), Vector3(0.4, 5, z1 - z0 + 0.8), true)
	return {"point": Vector3(WALL_X, top, zc), "zone": AABB(Vector3(27.0, -0.5, z0 + 0.2), Vector3(8.0, 5.0, z1 - z0 - 0.4)),
			"corridor_end": Vector3(35.6, 2.2, zc), "kind": "WINDOW" if glass else "BREACH", "dir": 1}

static func _catwalk(a: EnemyArena, room_number: int) -> Dictionary:
	var z0 := -14.5
	var z1 := -10.5
	var deck := 3.6
	var top := 7.0
	var zc := (z0 + z1) * 0.5
	a._box("WallE1", Vector3(WALL_X, 5, 11), Vector3(1, 10, 18), true)
	a._box("WallE-1a", Vector3(WALL_X, 5, (-20.0 + z0) * 0.5), Vector3(1, 10, z0 + 20.0), true)
	a._box("WallE-1b", Vector3(WALL_X, 5, (z1 - 2.0) * 0.5), Vector3(1, 10, -2.0 - z1), true)
	a._box("WallE-1Under", Vector3(WALL_X, deck * 0.5, zc), Vector3(1, deck, z1 - z0))
	a._box("WallE-1Header", Vector3(WALL_X, (top + 10.0) * 0.5, zc), Vector3(1, 10.0 - top, z1 - z0), true)
	a._box("CatwalkDeck", Vector3(31.0, deck - 0.15, zc), Vector3(10, 0.3, z1 - z0))
	for z in [z0 + 0.1, z1 - 0.1]:
		a._box("CatwalkRail%d" % a.get_child_count(), Vector3(31.0, deck + 0.5, z), Vector3(10, 1.0, 0.2))
	for x in [29.0, 35.0]:
		a._box("CatwalkPost%d" % int(x), Vector3(x, deck * 0.5 - 0.15, zc), Vector3(0.5, deck - 0.3, 0.5))
	a._box("CatwalkBack", Vector3(36.2, deck + 2.0, zc), Vector3(0.4, 4.0, z1 - z0 + 0.8), true)
	return {"point": Vector3(WALL_X, top, zc), "zone": AABB(Vector3(27.0, deck - 0.2, z0 + 0.2), Vector3(8.0, 4.0, z1 - z0 - 0.4)),
			"corridor_end": Vector3(35.6, deck + 2.2, zc), "kind": "CATWALK", "dir": 1}

## Signs, lights, landmarks, environment reactions. Call after the walls exist; adds only render / light / prop nodes.
static func decorate(a: EnemyArena, room_number: int, main: Dictionary) -> void:
	var p: Vector3 = main.point
	var green := Color("7de0be")
	# exit sign above the opening, facing into the hall, plus a guiding light
	var exit_sign := _label("EXIT  %s" % main.kind, p + Vector3(-0.35, 0.75, 0), -PI * 0.5, 0.012, 64, green)
	a.add_child(exit_sign)
	var next := _label("HALL %02d" % (room_number + 1), main.corridor_end + Vector3(0.35, 0.2, 0), -PI * 0.5, 0.011, 90, Color("e8e2d4"))
	a.add_child(next)
	var guide := OmniLight3D.new()
	guide.light_color = Color("d8f5e8")
	guide.light_energy = 0.9
	guide.omni_range = 6.0
	guide.position = p + Vector3(-1.5, 0.2, 0)
	a.add_child(guide)
	var beacon := OmniLight3D.new()   # warm light in the next hall, visible through the opening from far away
	beacon.light_color = Color("ffd29a")
	beacon.light_energy = 3.0
	beacon.omni_range = 12.0
	beacon.position = main.corridor_end + Vector3(-2.0, 1.2, 0)
	a.add_child(beacon)
	# big number of this hall on the west wall, above the entrance
	a.add_child(_label("HALL %02d" % room_number, Vector3(-24.88, 6.2, 0), PI * 0.5, 0.03, 140, Color("d9d3c4")))
	# roller door bonus sign is created by the room goal; environment reactions below
	var beam_y := 8.25
	for pos in [Vector3(-6, beam_y, 0.0), Vector3(5.5, beam_y, 0.0), Vector3(8, beam_y, 0.0)]:
		var chain := SwingingFixture.new()
		chain.kind = SwingingFixture.Kind.CHAIN
		chain.length = 3.2 if pos.x < 0 else 2.2
		chain.position = pos
		a.add_child(chain)
	for pos in [Vector3(-14, 15.09, -6), Vector3(14, 15.09, 8)]:
		var lamp := SwingingFixture.new()
		lamp.kind = SwingingFixture.Kind.LAMP
		lamp.length = 5.49
		lamp.position = pos
		a.add_child(lamp)
	var i := 0
	for spot in [Vector3(-9, 6.3, -19.98), Vector3(-2, 5.4, -19.98), Vector3(10, 6.0, 19.98), Vector3(-12, 5.7, 19.98), Vector3(4, 6.4, 19.98)]:
		var panel := LoosePanel.new()
		panel.position = spot
		if spot.z > 0:
			panel.rotation.y = PI
		panel.panel_size = Vector2(2.2 + 0.3 * (i % 2), 1.2 + 0.2 * (i % 3))
		a.add_child(panel)
		i += 1
	if not a.has_meta(&"fx_biome"):
		a.set_meta(&"fx_biome", &"hall")
	for z in [[&"hall", Vector3(0, 7, 0), Vector3(50, 14, 40)], [&"tunnel", Vector3(29, 2, 0), Vector3(8, 4, 4)], [&"small", Vector3(31, 3, main.point.z), Vector3(10, 6, 4.4)]]:
		var zone := ReverbZone.new()
		zone.preset = z[0]
		zone.size = z[2]
		zone.position = z[1]
		a.add_child(zone)
	# the crane hook: swing point for the Q hook and a hazard for launched enemies
	var hook := CraneHook.new()
	hook.name = "CraneHook"
	hook.position = Vector3(3.0, 5.8, -6.0)
	a.add_child(hook)

static func _label(text: String, pos: Vector3, yaw: float, pixel: float, font: int, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.rotation.y = yaw
	l.pixel_size = pixel
	l.font_size = font
	l.modulate = color
	l.outline_size = 8
	l.shaded = false
	return l

extends Control
## Minimap, top-left. Player in the centre, view direction up. Shows zones, closed doors, zombies, partner, crate,
## power and press. Setting `zombie_minimap` hides it.
const UI := preload("res://game/ui/ui_style.gd")
const SIZE := 208.0
const RANGE := 30.0                 ## metres from the centre to the edge
const FLOOR := Color("51676b")
const LOCKED := Color("2a3639")
const GAS := Color("8f9a3c")
const DARK := Color("0c1012")
const FOE := Color("ff5d49")
const MATE := Color("76d9fd")
var game: Node                      ## survival_match.gd
var seat := 0
var _tick := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	process_mode = Node.PROCESS_MODE_PAUSABLE

static func enabled(settings: Node) -> bool:
	return settings == null or settings.get_value(&"zombie_minimap") != false

func _process(dt: float) -> void:
	visible = game != null and enabled(get_node_or_null("/root/GameSettings"))
	_tick -= dt
	if visible and _tick <= 0.0:
		_tick = 0.033
		queue_redraw()

## World metres to map pixels around the player, turned so the view points up.
static func project(world: Vector3, centre: Vector3, yaw: float, pixels: float) -> Vector2:
	var d := world - centre
	return Vector2(d.x, d.z).rotated(yaw) * (pixels * 0.5 / RANGE) + Vector2.ONE * pixels * 0.5

func _draw() -> void:
	if game == null or not is_instance_valid(game) or game.crew == null or game.crew.body(seat) == null:
		return
	var s := size.x
	var k := s / SIZE
	var me: Vector3 = game.crew.body(seat).global_position
	var look: Vector3 = game.crew.aim(seat)
	var yaw := atan2(-look.x, -look.z)
	draw_rect(Rect2(Vector2.ZERO, size), Color(UI.INK, 0.74))
	var level: float = game.to_map(me).y
	for id: StringName in game.zones:
		var z: Dictionary = game.zones[id]
		for b: AABB in z.boxes:
			var poly := PackedVector2Array()
			for c: Vector3 in [b.position, b.position + Vector3(b.size.x, 0, 0), b.position + Vector3(b.size.x, 0, b.size.z), b.position + Vector3(0, 0, b.size.z)]:
				poly.append(project(game.map.to_global(c), me, yaw, s))
			var here: bool = level >= b.position.y - 1.0 and level <= b.end.y + 1.0
			var ground := FLOOR if z.open else LOCKED
			if game.jobs.open() and id == game.jobs.target:
				ground = FLOOR.lerp(UI.ACCENT, 0.35)
			if game.events.kind != 0 and id == game.events.zone:
				ground = GAS if game.events.kind == 1 else DARK
				if game.events.warn > 0.0:
					ground = ground.lerp(FOE, 0.5 + 0.5 * sin(Time.get_ticks_msec() * TAU / 1000.0))
			draw_colored_polygon(poly, Color(ground, 0.92 if here else 0.4))
			poly.append(poly[0])
			draw_polyline(poly, Color(UI.TEXT if z.open else UI.TEXT_DIM, 0.42 if z.open else 0.16), maxf(1.0, 1.4 * k), true)
	for d: Dictionary in game.doors:
		var side: Vector3 = game.map.global_basis * Vector3.RIGHT.rotated(Vector3.UP, d.yaw) * float(d.size.x) * 0.5
		var at: Vector3 = game.map.to_global(d.pos)
		var a := project(at - side, me, yaw, s)
		var b := project(at + side, me, yaw, s)
		var usable: bool = game.zone_open(d.zones[0]) or game.zone_open(d.zones[1])
		var tint := Color(UI.TEXT, 0.35) if d.open else (UI.ACCENT if usable else UI.ACCENT_DIM)
		draw_line(a, b, tint, (2.0 if d.open else 4.0) * k, true)
	for st: Dictionary in game.stations:
		match st.kind:
			&"box":
				if st.ref == int(game.box.spot):
					_mark(project(st.at, me, yaw, s), MATE, k)
			&"breaker":
				if not game.breakers[st.ref].on and game.zone_open(st.zone):
					draw_circle(project(st.at, me, yaw, s), 3.0 * k, UI.DANGER)
			&"zip":
				var ready: bool = game.quote(seat, st).has("action")
				_line(project(st.at, me, yaw, s), project(game.zips[st.ref].path[-1], me, yaw, s), Color(UI.VITAL if ready else UI.TEXT_DIM, 0.75 if ready else 0.35), k)
			&"power":
				if not game.power:
					_mark(project(st.at, me, yaw, s), UI.DANGER, k)
			&"upgrade":
				if game.power:
					_mark(project(st.at, me, yaw, s), UI.ACCENT, k)
			&"perk":
				if game.power:
					draw_circle(project(st.at, me, yaw, s), 2.4 * k, Color("e8d9ff"))
	for at: Vector3 in game.jobs.places():
		_ticket(project(at, me, yaw, s).clamp(Vector2.ONE * 10.0 * k, size - Vector2.ONE * 10.0 * k), k)
	for item: Dictionary in game.drops:
		draw_circle(project(item.node.global_position, me, yaw, s), 4.0 * k, UI.VITAL)
	var few: bool = game.phase == 1 and game.remaining() <= 5
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
	for unit: Node3D in game.crew.units():
		var p := project(unit.global_position, me, yaw, s)
		var rim := 7.0 * k
		var outside := p.x < rim or p.y < rim or p.x > s - rim or p.y > s - rim
		if outside:
			# The last ones stay on the rim, so a stray zombie always has a direction.
			var away := (p - size * 0.5)
			p = size * 0.5 + away * (s * 0.5 - rim) / maxf(absf(away.x), absf(away.y))
		var dy := unit.global_position.y - me.y
		var r := (4.6 if game.crew.kind_of(unit) == 2 else 3.4) * k
		if few:
			draw_circle(p, r + (1.5 + 2.5 * pulse) * k, Color(FOE, 0.35))
		draw_circle(p, r, Color(FOE, 0.55 if outside and not few else 1.0))
		if absf(dy) > 2.2:
			draw_line(p + Vector2(0, -signf(dy) * 6.5) * k + Vector2(-2.5, 0) * k, p + Vector2(0, -signf(dy) * 6.5) * k + Vector2(2.5, 0) * k, FOE, 1.6 * k)
	for i in game.crew.seats():
		if i == seat or game.crew.body(i) == null:
			continue
		var p := project(game.crew.body(i).global_position, me, yaw, s).clamp(Vector2.ONE * 8.0 * k, size - Vector2.ONE * 8.0 * k)
		draw_circle(p, 5.0 * k, UI.INK)
		draw_circle(p, 4.0 * k, UI.DANGER if game.down[i] else MATE)
	var c := size * 0.5
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8) * k, c + Vector2(5.4, 6) * k, c + Vector2(0, 3) * k, c + Vector2(-5.4, 6) * k]), UI.VITAL)
	draw_rect(Rect2(Vector2.ZERO, size), Color(UI.TEXT, 0.2), false, maxf(1.0, k))

## The sign of the running job, the same shape as in the world. Stays on the rim while the place is further away.
func _ticket(p: Vector2, k: float) -> void:
	draw_rect(Rect2(p - Vector2(8.5, 6.5) * k, Vector2(17, 13) * k), UI.INK)
	draw_colored_polygon(PackedVector2Array([p + Vector2(-7, -5) * k, p + Vector2(0, -2.5) * k, p + Vector2(0, 5) * k, p + Vector2(-7, 2.5) * k]), UI.ACCENT)
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, -2.5) * k, p + Vector2(7, -5) * k, p + Vector2(7, 2.5) * k, p + Vector2(0, 5) * k]), UI.ACCENT.darkened(0.22))

## A cable: thin line, a ring where it starts.
func _line(a: Vector2, b: Vector2, tint: Color, k: float) -> void:
	draw_line(a, b, Color(tint, tint.a * 0.5), maxf(1.0, 1.2 * k), true)
	draw_arc(a, 4.0 * k, 0.0, TAU, 14, tint, 1.8 * k, true)

func _mark(p: Vector2, tint: Color, k: float) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, -5.5) * k, p + Vector2(5.5, 0) * k, p + Vector2(0, 5.5) * k, p + Vector2(-5.5, 0) * k]), tint)

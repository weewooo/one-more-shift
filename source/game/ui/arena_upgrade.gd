class_name ArenaUpgrade
extends CanvasLayer
const _ML := preload("res://game/core/mouse_lock.gd")
const Paint := preload("res://game/ui/perk_paint.gd")
const Juice := preload("res://game/fx/juice.gd")
const Sound := preload("res://game/fx/juice_sound.gd")
## The perk choice after a won wave: up to three rows on the left, the world of the one who picks stands still behind them.
## Shows on Events.mode_upgrade_offer, answers with Events.mode_upgrade_picked(id). The picked row then flies up and stays as
## a receipt into the next room. For two the receipt carries "WAITING FOR ..." until both have picked (arena_link.gd).
## Design: 1920 x 1080 units, all measures below. Numbers come from PerkFacts.

enum Phase { CLOSED, CHOICE, FLIGHT, RECEIPT }
const TOP := 206.0
const HEIGHT := 230.0
const STEP := 244.0                ## row height and the gap of 14
const REST := 800.0
const WIDE := 904.0
const CUT := 84.0
const TEXT_X := 276.0
const TEXT_END := 714.0
const APPEAR := 0.16
const SETTLE := 0.3                ## nothing can be picked before this, and not before the hand has been quiet for QUIET
const QUIET := 0.25                ## s without a press of anything that picks: the last shots of a fight never pick
const SLIDE := 0.1
const LET_GO := 0.08               ## the rest fades
const FLY := 0.24                  ## the row becomes the receipt
const NAMED := 0.08                ## its words appear
const HOLD := 2.0                  ## s of the receipt in the new room
const LEAVE := 0.16
const DIM := 0.12                  ## the old room goes dark, so the stop while the next one is built looks meant
const BRIGHT := 0.3
const LONGEST_FRAME := 0.05        ## building a room stops the picture, not the movement of this screen
const STICK_ON := 0.55
const STICK_OFF := 0.3

var phase := Phase.CLOSED
var focus := 0
var armed := false                 ## a fresh press picks
var perks: Array[Dictionary] = []  ## PerkFacts of the offer
var waiting := ""                  ## for two: whose choice is missing
var ready_name := ""               ## for two: who has picked already
var _run: ArenaRun
var _view: Control
var _paint := Paint.new()
var _status: Array = []            ## [text, vital]
var _wave := 1
var _t := 0.0
var _widths: Array[float] = [REST, REST, REST]
var _still := 0.0
var _fire_held := false            ## fire is down since before the screen came
var _mouse := Vector2.INF
var _stick := false
var _hold := INF
var _left := 0.0                   ## time of the last fade
var _from := 0                     ## the picked row
var _prev_captured := true
var _dark := 0.0
var _dark_in := INF                ## s until the room is changed

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_view = Control.new()
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_view.draw.connect(_draw_all)
	add_child(_view)
	_events().mode_upgrade_offer.connect(show_offer)
	_close()

func is_open() -> bool:
	return phase == Phase.CHOICE

## Seconds the run waits before it builds the next room: the receipt is in its place and the old room is dark.
func room_wait() -> float:
	return _dark_in if _dark_in != INF else 0.0

func _flight_left() -> float:
	return maxf(0.0, LET_GO + FLY + NAMED - _t) if phase == Phase.FLIGHT else 0.0

func show_offer(options: Array) -> void:
	if options.is_empty():
		return
	_run = get_parent().get_node_or_null("ArenaRun") as ArenaRun
	perks.clear()
	_paint._known.clear()
	for o: Dictionary in options.slice(0, 3):
		perks.append(PerkFacts.of(o.id, _run.mods, _run._player, _run._base_motion))
	_wave = _run.wave
	_status = _settled()
	waiting = ""
	ready_name = ""
	focus = 0
	_widths = [REST, REST, REST]
	_t = 0.0
	_still = 0.0
	armed = false
	_fire_held = _fire_down()
	_stick = true
	_mouse = Vector2.INF
	_hold = INF
	_dark = 0.0
	_dark_in = INF
	_prev_captured = _ML.is_captured()
	_ML.release()
	get_tree().paused = true
	phase = Phase.CHOICE
	layer = 40
	_view.show()
	_show_hud(false)
	_view.queue_redraw()

## What the wave left: health and rounds with the aid already in them, points of the wave and of the run, the goal.
func _settled() -> Array:
	var health: Damageable = _run._player.health.damageable
	var out := [["%d / %d HP" % [ceili(health.health), ceili(health.max_health)], true],
		["%d ROUNDS" % _run._player.weapon_holder.total_ammo(), false],
		["+%d PTS" % _run.progress.wave_score, false], ["%d TOTAL" % _run.score, false],
		["GOAL COMPLETE" if _run.progress.goal_met() else "GOAL MISSED", false]]
	var aid := PackedStringArray()
	if _run.aid_health > 0:
		aid.append("+%d HP" % _run.aid_health)
	if _run.aid_rounds > 0:
		aid.append("+%d ROUNDS" % _run.aid_rounds)
	if not aid.is_empty():
		out.append([" ".join(aid), _run.aid_health > 0])
	return out

func _show_hud(on: bool) -> void:
	var ui := get_parent().get_node_or_null("UI")
	if ui is UiRoot:
		(ui as UiRoot).show_choice(not on)

func _calm() -> bool:
	return float(get_node("/root/GameSettings").get_value(&"motion_scale")) < 0.05

func _process(dt: float) -> void:
	if phase == Phase.CLOSED:
		return
	dt = minf(dt, LONGEST_FRAME)
	_t += dt
	if _dark_in != INF:
		_dark_in = maxf(0.0, _dark_in - dt)
		_dark = clampf(1.2 - _dark_in / DIM, 0.0, 1.0)
		_view.queue_redraw()
	elif _dark > 0.0:
		_dark = maxf(0.0, _dark - dt / BRIGHT)
		_view.queue_redraw()
	match phase:
		Phase.CHOICE:
			var ui := get_parent().get_node_or_null("UI") as UiRoot
			if ui != null and ui.is_menu_open():      # the match for two has ended meanwhile
				get_tree().paused = false
				_close()
				return
			_arm(dt)
			for i in 3:
				var goal := WIDE if i == focus else REST
				_widths[i] = goal if _calm() else move_toward(goal, _widths[i], absf(goal - _widths[i]) * exp(-dt / SLIDE * 4.0))
			_view.queue_redraw()
		Phase.FLIGHT:
			_view.queue_redraw()
			if _flight_left() <= 0.0:
				phase = Phase.RECEIPT
		Phase.RECEIPT:
			_stay(dt)

## The receipt stays through the change of rooms, then for HOLD seconds of play. Never over a menu.
func _stay(dt: float) -> void:
	var ui := get_parent().get_node_or_null("UI") as UiRoot
	_view.visible = not get_tree().paused and (ui == null or not ui.is_menu_open())
	if _hold == INF or get_tree().paused:
		return
	_hold -= dt
	if _hold > 0.0:
		return
	_left += dt
	_view.queue_redraw()
	if _left >= LEAVE:
		_close()

func _close() -> void:
	phase = Phase.CLOSED
	perks.clear()
	waiting = ""
	_dark = 0.0
	_dark_in = INF
	layer = 3
	_view.hide()

## The run goes on. Without an own pick the offer is gone (the host did not wait).
func run_moved(state: int) -> void:
	if state == ArenaRun.State.PICK or phase == Phase.CLOSED:
		return
	if waiting != "":
		waiting = ""
		_view.queue_redraw()
	if phase == Phase.CHOICE:
		_back_to_game()
		_close()
	elif state == ArenaRun.State.OVER:
		_close()
	elif state == ArenaRun.State.TRANSITION:
		_dark_in = maxf(_flight_left(), DIM)

func room_stands(_number: int, _room: StringName) -> void:
	if phase in [Phase.FLIGHT, Phase.RECEIPT]:
		_hold = HOLD
		_left = 0.0
		_dark_in = INF

func wait_for(title: String) -> void:
	waiting = title
	_view.queue_redraw()

func partner_ready(title: String) -> void:
	ready_name = title
	if phase == Phase.CHOICE:
		Sfx.play(&"ui_hover", 0.03)

# --- hands --------------------------------------------------------------------------------------------------------------

static func _fire_down() -> bool:
	return Input.is_action_pressed(&"fire") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

static func _any_pick_down() -> bool:
	if _fire_down() or Input.is_physical_key_pressed(KEY_ENTER) or Input.is_physical_key_pressed(KEY_KP_ENTER):
		return true
	for i in 3:
		if Input.is_physical_key_pressed((KEY_1 + i) as Key) or Input.is_physical_key_pressed((KEY_KP_1 + i) as Key):
			return true
	for pad in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(pad, JOY_BUTTON_A):
			return true
	return false

func _arm(dt: float) -> void:
	if _fire_held and not _fire_down():
		_fire_held = false
	if armed:
		return
	_still = 0.0 if _any_pick_down() else _still + dt
	armed = _t >= SETTLE and _still >= QUIET

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		armed = false
		_still = 0.0
		_stick = true

## Everything is swallowed while the choice stands, so the pause menu does not open on top.
func _unhandled_input(event: InputEvent) -> void:
	if not is_open():
		return
	get_viewport().set_input_as_handled()
	if event is InputEventMouseMotion:
		# Only a hand that moves takes the mark. The cursor also reports when it is released or lies still.
		if _t >= APPEAR and event.relative != Vector2.ZERO and event.position != _mouse:
			_mouse = event.position
			_mark(row_at(event.position))
		return
	if event is InputEventJoypadMotion:
		if event.axis == JOY_AXIS_LEFT_Y:
			if absf(event.axis_value) < STICK_OFF:
				_stick = false
			elif absf(event.axis_value) >= STICK_ON and not _stick:
				_stick = true
				_step(signi(roundi(event.axis_value * 2.0)))
		return
	if not event.is_pressed() or event.is_echo():
		return
	var row := -1
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		row = row_at(event.position)
	elif event is InputEventKey:
		var key: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if key >= KEY_1 and key <= KEY_3:
			row = key - KEY_1
		elif key >= KEY_KP_1 and key <= KEY_KP_3:
			row = key - KEY_KP_1
		elif key in [KEY_ENTER, KEY_KP_ENTER]:
			row = focus
		elif key in [KEY_UP, KEY_LEFT]:
			_step(-1)
			return
		elif key in [KEY_DOWN, KEY_RIGHT]:
			_step(1)
			return
		else:
			return
	elif event is InputEventJoypadButton:
		match event.button_index:
			JOY_BUTTON_A: row = focus
			JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT: _step(-1)
			JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT: _step(1)
	else:
		return
	if row < 0:
		return
	if not armed:
		_still = 0.0
		return
	if row >= perks.size():
		return
	# The press that picks must not shoot, jump or change the gun a moment later.
	for action in InputMap.get_actions():
		if event.is_action(action) and Input.is_action_pressed(action):
			Input.action_release(action)
	_pick(perks[row].id)

func _step(by: int) -> void:
	_mark(clampi(focus + by, 0, perks.size() - 1))

func _mark(row: int) -> void:
	if row < 0 or row == focus:
		return
	focus = row
	Sfx.play(&"ui_hover", 0.03)

## Row under a point of the window, -1 between the rows. A row reacts on its plate at rest, the marked one on its tip as well.
func row_at(at: Vector2) -> int:
	var p := Paint.to_stage(at, _view.size)
	for i in perks.size():
		var down := p.y - TOP - i * STEP
		var w := _widths[i] if i == focus else REST
		if down >= 0.0 and down < HEIGHT and p.x >= 0.0 and p.x < w - CUT * down / HEIGHT:
			return i
	return -1

func _pick(id: StringName) -> void:
	if not is_open():
		return
	_from = perks.find_custom(func(p: Dictionary) -> bool: return p.id == id)
	if _from < 0:
		return
	focus = _from
	_t = 0.0
	_hold = INF
	_left = 0.0
	phase = Phase.FLIGHT
	Sound.play(&"juice_press_lock", 1.0, 0.0, 0.0, &"UI")
	Juice.pad(&"go")
	_back_to_game()
	_view.queue_redraw()
	_events().mode_upgrade_picked.emit(id)

func _back_to_game() -> void:
	layer = 3
	_show_hud(true)
	if _prev_captured:
		_ML.capture()
	else:
		_ML.release()
	get_tree().paused = false

func _events() -> Node:
	return get_node("/root/Events")

# --- picture ------------------------------------------------------------------------------------------------------------

func _draw_all() -> void:
	if phase == Phase.CLOSED:
		return
	var p := _paint
	p.begin(_view, _view.size)
	if _dark > 0.0:
		_view.draw_rect(Rect2(Vector2.ZERO, _view.size), Color(Paint.INK, smoothstep(0.0, 1.0, _dark)))
	if phase == Phase.CHOICE:
		p.alpha = clampf(_t / APPEAR, 0.0, 1.0)
		_header(p)
		for i in perks.size():
			_row(p, i, p.alpha)
		_footer(p)
		return
	var rest := clampf(1.0 - _t / LET_GO, 0.0, 1.0) if phase == Phase.FLIGHT and not _calm() else 0.0
	if rest > 0.0:
		p.alpha = rest
		_header(p)
		_footer(p)
		for i in perks.size():
			if i != _from:
				_row(p, i, rest)
	if phase == Phase.RECEIPT or _calm():
		p.alpha = clampf(_t / 0.06, 0.0, 1.0) if phase == Phase.FLIGHT else clampf(1.0 - _left / LEAVE, 0.0, 1.0)
		_receipt(p, p.alpha)
		return
	# The picked plate becomes the receipt.
	var way := clampf((_t - LET_GO) / FLY, 0.0, 1.0)
	way = 4.0 * way ** 3 if way < 0.5 else 1.0 - (2.0 - 2.0 * way) ** 3 * 0.5
	var y := TOP + _from * STEP
	p.alpha = 1.0
	if rest > 0.0:
		_row(p, _from, rest, true)
	else:
		p.plate(lerpf(y, 40.0, way), lerpf(_widths[_from], 630.0, way), lerpf(HEIGHT, 82.0, way), lerpf(CUT, 30.0, way))
	if rest <= 0.0:
		p.icon(perks[_from].id, lerpf(110.0, 40.0, way), lerpf(y + 46.0, 49.0, way), lerpf(128.0, 64.0, way))
	var words := clampf((_t - LET_GO - FLY) / NAMED, 0.0, 1.0)
	if words > 0.0:
		_receipt(p, words, true)

func _header(p: Paint) -> void:
	p.plate(20, 524, 124, 48)
	p.text("WAVE %02d  /  CLEAR" % _wave, 46, 30, 390, 29, 33, Paint.SOFT, UiStyle.hud_font(), HORIZONTAL_ALIGNMENT_LEFT, 2.0)
	p.text("PICK A PERK", 44, 65, 426, 73, 92)
	var font := UiStyle.hud_font()
	var size := 27
	var need := 0.0
	while true:
		need = 36.0 * (_status.size() - 1)
		for part: Array in _status:
			need += p.width(part[0], size, font, 0.5)
		if need <= 720.0 or size <= Paint.SMALLEST:
			break
		size -= 1
	p.plate(144, 46.0 + maxf(720.0, need) + 38.0, 46, 18, Paint.STRIP)
	var x := 46.0
	for i in _status.size():
		if i > 0:
			p.slash(x + 12.0, 156)
			x += 36.0
		x = p.text(_status[i][0], x, 148, 2000, 37, size, Paint.VITAL if _status[i][1] else Paint.TEXT, font, HORIZONTAL_ALIGNMENT_LEFT, 0.5)

func _row(p: Paint, i: int, shown: float, solid := false) -> void:
	var f := perks[i]
	var y := TOP + i * STEP
	var w := _widths[i]
	var marked := i == focus
	var semi := UiStyle.hud_font()
	p.alpha = 1.0 if solid else shown
	p.plate(y, w, HEIGHT, CUT)
	p.alpha = shown
	if marked:
		p.poly([Vector2(0, y + 222), Vector2(w - 92, y + 222), Vector2(w - 11, y), Vector2(w, y), Vector2(w - CUT, y + HEIGHT), Vector2(0, y + HEIGHT)], Paint.AMBER)
	p.poly([Vector2(0, y), Vector2(246, y), Vector2(206, y + 222), Vector2(0, y + 222)], Paint.RAIL)
	p.poly([Vector2(46, y + 24), Vector2(110, y + 24), Vector2(96, y + 96), Vector2(32, y + 96)], Paint.AMBER if marked else Paint.TEXT)
	p.text(str(i + 1), 46, y + 24, 50, 72, 70, Paint.INK, null, HORIZONTAL_ALIGNMENT_CENTER)
	p.box(251, y + 24, 3, 174, Paint.DIVIDER)
	p.alpha = 1.0 if solid else shown
	p.icon(f.id, 110, y + 46, 128)
	p.alpha = shown
	var ranks: int = f.top
	var x := p.text(f.name, TEXT_X, y + 14, TEXT_END - TEXT_X - (19 * ranks + 79 if ranks > 0 else 0), 52, 54) + 20.0
	for n in ranks:
		p.poly([Vector2(x + 5, y + 28), Vector2(x + 18, y + 28), Vector2(x + 13, y + 52), Vector2(x, y + 52)], Paint.TEXT if n < f.level else Paint.EMPTY)
		x += 19.0
	if ranks > 0:
		p.text("%d/%d" % [f.level, ranks], x + 10, y + 24, TEXT_END - x - 10, 32, 27, Paint.SOFT, semi)
	x = p.text(f.gain, TEXT_X, y + 69, 255 if f.id == &"regen_on" else 211, 73, 86, Paint.VITAL if f.vital and (marked or f.id == &"regen_on") else Paint.TEXT) + 17.0
	if f.lines.size() == 1:
		p.text(f.lines[0], x, y + 77, TEXT_END - x, 59, 39)
	else:
		var small := mini(p.fit(f.lines[0], TEXT_END - x, 33, UiStyle.head_font()), p.fit(f.lines[1], TEXT_END - x, 33, UiStyle.head_font()))
		p.text(f.lines[0], x, y + 77, TEXT_END - x, 30, small)
		p.text(f.lines[1], x, y + 108, TEXT_END - x, 30, small)
	if f.after != "" or f.limit != "":
		p.box(TEXT_X, y + 147, TEXT_END - TEXT_X, 2, Paint.RULE)
	var second: String = f.note if f.note != "" else (f.cost if f.after != "" else "")
	if f.after != "":
		_values(p, f, y + (170 if second != "" else 183), marked, second != "")
		p.text(second, TEXT_X, y + 191, TEXT_END - TEXT_X, 25, 28, Paint.COST if f.cost != "" else Paint.SOFT)
	elif f.limit != "":
		var long: bool = f.id == &"wall_relay"
		p.text(f.limit, TEXT_X, y + 155, TEXT_END - TEXT_X, 30 if second != "" else 54, 27 if long else (36 if second != "" else 43))
		p.text(second, TEXT_X, y + 190, TEXT_END - TEXT_X, 26, 28, Paint.VITAL if f.note_vital else Paint.SOFT, semi)
	elif f.cost != "":
		p.text(f.cost, TEXT_X, y + 155, TEXT_END - TEXT_X, 56, 52, Paint.COST)

## GUN / STAT  before -> after, as large as the line allows.
func _values(p: Paint, f: Dictionary, mid: float, marked: bool, small: bool) -> void:
	var bold := UiStyle.head_font()
	var semi := UiStyle.hud_font()
	var room := TEXT_END - TEXT_X
	var gun: String = f.gun
	var sizes := [[28, 38, 53], [26, 34, 48], [24, 30, 42], [22, 28, 37], [20, 25, 32], [20, 22, 25]]
	var use: Array = sizes[-1]
	var gap := 8.0
	for i in range(1 if small else 0, sizes.size()):
		var z: Array = sizes[i]
		gap = 12.0 if z[2] >= 37 else 8.0
		if _values_width(p, f, gun, z, gap) <= room:
			use = z
			break
	while gun.length() > 2 and _values_width(p, f, gun, use, gap) > room:
		gun = gun.trim_suffix("…").left(-1).strip_edges() + "…"
	var x := TEXT_X
	if gun != "":
		x = p.text(gun, x, mid - 22, room, 44, use[0]) + gap
		p.slash(x - 2, mid - 11)
		x += 7.0 + gap
	x = p.text(f.stat, x, mid - 22, room, 44, use[0], Paint.SOFT, semi) + gap
	x = p.text(f.before, x, mid - 22, room, 44, use[1]) + gap
	p.arrow(x, mid, 34)
	p.text(f.after, x + 34 + gap, mid - 22, room, 44, use[2], Paint.AMBER if marked else Paint.TEXT, bold)

func _values_width(p: Paint, f: Dictionary, gun: String, z: Array, gap: float) -> float:
	var bold := UiStyle.head_font()
	var w := p.width(f.stat, z[0], UiStyle.hud_font()) + p.width(f.before, z[1], bold) + p.width(f.after, z[2], bold) + 34.0 + gap * 3.0
	return w if gun == "" else w + p.width(gun, z[0], bold) + 7.0 + gap * 2.0

func _footer(p: Paint) -> void:
	var semi := UiStyle.hud_font()
	var body := UiStyle.body_font()
	p.plate(950, 824, 96, 38)
	var at := func(points: Array) -> PackedVector2Array:
		return PackedVector2Array(points.map(func(v: Vector2) -> Vector2: return v + Vector2(48, 966)))
	p.poly(at.call([Vector2(0, 6), Vector2(7, 0), Vector2(18, 0), Vector2(25, 6), Vector2(25, 29), Vector2(19, 35), Vector2(6, 35), Vector2(0, 29)]), Paint.TEXT)
	p.poly(at.call([Vector2(3, 16), Vector2(22, 16), Vector2(22, 27), Vector2(17, 32), Vector2(8, 32), Vector2(3, 27)]), Paint.INK)
	p.poly(at.call([Vector2(14, 3), Vector2(17, 3), Vector2(22, 8), Vector2(22, 13), Vector2(14, 13)]), Paint.INK)
	p.text("CLICK", 86, 963, 74, 40, 32)
	for i in perks.size():
		p.box(185 + 40 * i, 966, 32, 34, Paint.TEXT)
		p.text(str(i + 1), 185 + 40 * i, 966, 32, 34, 30, Paint.INK, null, HORIZONTAL_ALIGNMENT_CENTER)
	p.slash(325, 967, 33)
	p.slash(560, 967, 33)
	p.text("UP / DOWN", 362, 963, 115, 40, 29, Paint.SOFT, semi)
	p.text("MOVE", 480, 963, 72, 40, 30)
	p.text("ENTER", 595, 963, 75, 40, 30)
	var disc := PackedVector2Array()
	for i in 24:
		disc.append(Vector2(691, 983) + Vector2.from_angle(TAU * i / 24.0) * 17.0)
	p.poly(disc, Paint.TEXT)
	p.text("A", 674, 966, 34, 34, 30, Paint.INK, null, HORIZONTAL_ALIGNMENT_CENTER)
	p.text("PICK", 719, 963, 60, 40, 30)
	p.text("RELEASE FIRE BEFORE PICKING" if _fire_held else "PAUSED  /  NO TIME LIMIT", 47, 1009, 360, 27, 21, Paint.SOFT, body, HORIZONTAL_ALIGNMENT_LEFT, 1.0)
	if ready_name != "":
		var tail := " HAS PICKED"
		var title := p.shorten(ready_name, 332.0 - p.width(tail, 21, body, 1.0) - 6.0, 21, body, 1.0)
		p.text(title + tail, 420, 1009, 332, 27, 21, Paint.SOFT, body, HORIZONTAL_ALIGNMENT_RIGHT, 1.0)

func _receipt(p: Paint, shown: float, words_only := false) -> void:
	var f := perks[_from]
	var semi := UiStyle.hud_font()
	p.alpha = shown
	if waiting != "":
		p.plate(122, 518, 49, 18, Paint.STRIP)
		var lead := "WAITING FOR "
		p.text(lead + p.shorten(waiting, 440.0 - p.width(lead, 31, semi, 1.0) - 8.0, 31, semi, 1.0), 46, 126, 440, 41, 31, Paint.TEXT, semi, HORIZONTAL_ALIGNMENT_LEFT, 1.0)
	if not words_only:
		p.plate(40, 630, 82, 30)
		p.icon(f.id, 40, 49, 64)
	var room := 163.0 if f.top > 0 else 210.0
	if p.width(f.name, 26, UiStyle.head_font()) > room and str(f.name).contains(" "):
		var cut := str(f.name).find(" ")
		p.text(str(f.name).left(cut), 120, 50, room, 27, 23)
		p.text(str(f.name).substr(cut + 1), 120, 79, room, 27, 23)
	else:
		p.text(f.name, 120, 55, room, 52, 39)
	if f.top > 0:
		p.text("%d/%d" % [f.level, f.top], 290, 55, 42, 52, 29, Paint.SOFT, semi)
	p.box(340, 59, 2, 44, Paint.DIVIDER)
	if f.after == "":
		p.text(f.short[0], 358, 50, 236, 29, 27)
		p.text(f.short[1], 358, 80, 236, 29, 24, Paint.COST if f.id == &"regen_on" else Paint.SOFT, semi)
		return
	var stat: String = "SLIDE RELOAD" if f.id == &"slide_reload" else f.stat
	var bold := UiStyle.head_font()
	if f.cost == "" and p.width(stat, 28, semi) <= 110.0 and p.width(f.before, 34, bold) <= 45.0 and p.width(f.after, 39, bold) <= 50.0:
		var next := p.text(stat, 358, 55, 110, 52, 28, Paint.SOFT, semi) + 14.0
		next = p.text(f.before, next, 55, 45, 52, 34) + 7.0
		p.arrow(next, 81, 25)
		p.text(f.after, next + 32, 55, 50, 52, 39)
		return
	if f.cost != "":
		var end := p.text(stat + "  ·  ", 358, 50, 100, 25, 23, Paint.SOFT, semi)
		p.text(str(f.cost).get_slice("  ·  ", 0).replace("DAMAGE ", ""), end + 8, 50, 594 - end - 8, 25, 23, Paint.COST, semi)
	else:
		p.text(stat, 358, 50, 236, 25, 23, Paint.SOFT, semi)
	var x := p.text(f.before, 358, 78, 100, 34, 28) + 8.0
	p.arrow(x, 95, 25)
	p.text(f.after, x + 33, 78, 594 - x - 33, 34, 28)

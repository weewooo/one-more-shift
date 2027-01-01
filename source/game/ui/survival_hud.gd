extends Control
## Zombie overlay for solo and co-op. Minimap top-left, round bottom-left above the health bar, points bottom-right
## above the weapon, one line for the current interaction. Health, abilities, weapon and crosshair stay with hud.gd.
const UI := preload("res://game/ui/ui_style.gd")
const Rules := preload("res://game/modes/survival_rules.gd")
const Radar := preload("res://game/ui/survival_radar.gd")
const Site := preload("res://game/world/survival_site.gd")
const GOLD := UI.ACCENT
const GREEN := UI.VITAL
const RED := Color("ff8269")
var run: Node                      ## solo: ArenaRun
var game: Node                     ## survival_match.gd
var seat := 0
var gains := true
var _radar: Radar
var _offer := {}
var _receipt := ""
var _receipt_tone := GREEN
var _receipt_left := 0.0
var _notice := ""
var _notice_tone := GREEN
var _notice_left := 0.0
var _round_flash := 0.0
var _stamp_left := 0.0             ## the stamp of a finished round
var _stamp := ""
var _stamp_pay := ""
const ROUND_SHOW := 2.6
const STAMP_SHOW := 2.4
var _points := -1
var _deltas: Array[Dictionary] = []   ## {v, t}
var _hurt := 0
var _hurt_left := 0.0
var _zone := ""
var _zone_left := 0.0
var _scan := 0.0
var _job_was := 0
var _job_left := 0.0               ## s for which a finished or missed job still shows
var _alarm_was := 0                ## kind of the zone event that is still to come
var _alarm_left := 0.0             ## s for which its start shows
const ALARM_SHOW := 2.6
const ALARM_LAST := 3              ## the last seconds are counted large

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = PROCESS_MODE_PAUSABLE
	_radar = Radar.new()
	add_child(_radar)
	get_node("/root/Events").player_damaged.connect(_damage)
	if game != null:
		bind(game, seat)

func bind(game_: Node, seat_: int) -> void:
	game = game_
	seat = seat_
	_radar.game = game
	_radar.seat = seat
	game.sold.connect(_sold)
	game.announced.connect(_announced)
	game.round_began.connect(func(_n: int) -> void:
		_round_flash = ROUND_SHOW
		_stamp_left = 0.0)
	game.round_cleared.connect(func(n: int) -> void:
		_stamp = "ROUND %02d CLEARED" % n
		_stamp_pay = "+%d" % game.bonus
		_stamp_left = STAMP_SHOW)

func _damage(amount: float, _info: Dictionary) -> void:
	_hurt = (_hurt if _hurt_left > 0.6 else 0) + ceili(amount)
	_hurt_left = 0.95

func _sold(who: int, item: String, cost: int, ok: bool) -> void:
	if who != seat:
		return
	_receipt_tone = GREEN if ok else RED
	_receipt = ("%s   -%d" % [item.to_upper(), cost] if cost > 0 else item.to_upper()) if ok else "%d POINTS SHORT" % maxi(1, cost - game.points[seat])
	_receipt_left = 1.1

func _announced(text: String, tone: StringName) -> void:
	_notice = text
	_notice_tone = {&"good": GREEN, &"warn": RED}.get(tone, UI.TEXT)
	_notice_left = 3.2

func _process(dt: float) -> void:
	if game == null:
		if not is_instance_valid(run):
			var arena := get_parent().get_parent().get_parent()
			run = arena.get_node_or_null("ArenaRun") if arena != null else null
		if run != null and run.get(&"solo") != null and run.solo.game != null:
			bind(run.solo.game, NetShare.seat())
		return
	if not is_instance_valid(game):
		return
	_offer = game.prompt(seat)
	if _offer.get("action", "") == "REVIVE":
		_offer = {}   # the partner tag shows it
	if not _offer.is_empty() and float(_offer.get("hold", 0.0)) > 0.0:
		_receipt_left = 0.0
	if _points < 0:
		_points = game.points[seat]
	elif _points != game.points[seat]:
		_deltas.append({"v": game.points[seat] - _points, "t": 0.0})
		if _deltas.size() > 6:
			_deltas.pop_front()
		_points = game.points[seat]
	for d in _deltas:
		d.t += dt
	while not _deltas.is_empty() and _deltas[0].t > 0.9:
		_deltas.pop_front()
	_scan -= dt
	if _scan <= 0.0 and game.crew.body(seat) != null:
		_scan = 0.3
		var id: StringName = game.zone_at(game.crew.body(seat).global_position)
		if id != &"" and str(game.zones[id].name) != _zone:
			_zone = str(game.zones[id].name)
			_zone_left = 3.0
	for key: StringName in [&"_receipt_left", &"_notice_left", &"_round_flash", &"_stamp_left", &"_hurt_left", &"_zone_left", &"_job_left"]:
		set(key, maxf(0.0, float(get(key)) - dt))
	if game.jobs.state != _job_was:
		_job_was = game.jobs.state
		_job_left = 3.0
	# Read from the event itself, not from a message: the guest has the same fields, so both see the same countdown.
	var coming: int = game.events.kind if game.events.warn > 0.0 else 0
	if _alarm_was != 0 and coming == 0 and game.events.running():
		_alarm_left = ALARM_SHOW
	_alarm_was = coming
	_alarm_left = maxf(0.0, _alarm_left - dt) if game.events.kind != 0 else 0.0
	_place_radar()
	queue_redraw()

func _k() -> float:
	return clampf(size.y / 1080.0, 0.6, 3.0) * float(get_node("/root/GameSettings").get_value(&"hud_scale"))

func _place_radar() -> void:
	var k := _k()
	var top := 28.0 * k + (22.0 if get_node("/root/GameSettings").get_value(&"fps_counter") else 0.0)
	_radar.position = Vector2(28.0 * k, top).round()
	_radar.size = (Vector2.ONE * Radar.SIZE * k).round()
	# The bounty banner of the shared UI starts top-left as well.
	var ui := get_parent().get_parent() if get_parent() != null else null
	var bounty: Variant = ui.get(&"bounty") if ui != null else null
	if bounty is CanvasLayer:
		bounty.offset.y = maxf(0.0, _radar.position.y + (_radar.size.y if _radar.visible else 0.0) - 110.0 * k)

func has_prompt() -> bool:
	return game != null and (_receipt_left > 0.0 or not _offer.is_empty())

func _draw() -> void:
	if game == null or not is_instance_valid(game) or game.phase == 2 or size.y <= 0.0:
		return
	var k := _k()
	if game.events.kind == 1 and game.events.running() and game.events.inside(seat) and not game.down[seat]:
		_draw_fumes(k)
	_draw_round(k)
	_draw_points(k)
	_draw_effects(k)
	_draw_grenades(k)
	_draw_top(k)
	_draw_tasks(k)
	if _zone_left > 0.0 and _radar.visible:
		UI.hud_text(self, _zone.to_upper(), _radar.position + Vector2(2.0 * k, _radar.size.y + 22.0 * k), maxi(11, int(18 * k)), Color(UI.TEXT, minf(1.0, _zone_left)))
	if game.down[seat]:
		_draw_down(k)
	elif not _offer.is_empty() and _receipt_left <= 0.0:
		_draw_prompt(prompt_parts(_offer, game.points[seat]), k)
	elif _receipt_left > 0.0:
		_draw_prompt({"key": "", "target": _receipt, "note": "", "tone": _receipt_tone, "hold": 0.0}, k)
	if _alarm_was != 0 or _alarm_left > 0.0:
		_draw_alarm(k)
	if _stamp_left > 0.0:
		_draw_stamp(k)
	if game.phase == 0 and not game.down[seat]:
		_draw_pause(k)
	if _notice_left > 0.0:
		_strip(_notice, size.y * 0.235, _notice_tone, k, minf(1.0, _notice_left * 3.0))
	if _hurt_left > 0.0:
		UI.hud_text(self, "-%d" % _hurt, Vector2(306.0 * k, size.y - 58.0 * k), maxi(12, int(24 * k)), Color(RED, minf(_hurt_left * 4.0, 1.0)))

func _draw_round(k: float) -> void:
	var rest: bool = game.phase == 0
	var base := Vector2(46.0 * k, size.y - 146.0 * k)
	var digits := str(game.wave)
	var big := int(96 * k)
	var tint := GOLD
	if _round_flash > 0.0 or rest:
		tint = GOLD.lerp(Color.WHITE, 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006))
	UI.hud_shadow(self, Rect2(base + Vector2(-30, -92) * k, Vector2(250, 118) * k))
	UI.hud_text(self, digits, base, big, tint, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.head_font())
	var x := base.x + UI.text_width(digits, big, UI.head_font()) + 14.0 * k
	var small := maxi(12, int(21 * k))
	var line := "NEXT IN %d" % ceili(game.rest_left) if rest else "%d LEFT" % game.remaining()
	UI.hud_text(self, line, Vector2(x, base.y - 6.0 * k), small, UI.TEXT)
	UI.hud_text(self, "ROUND" if not Rules.boss(game.wave) else "TYRANT", Vector2(x, base.y - 34.0 * k), small, UI.TEXT_DIM if not Rules.boss(game.wave) else RED)
	var tile := 38.0 * k
	for i in game.perks[seat].size():
		var index := Rules.perk_index(game.perks[seat][i])
		var at := Vector2(x + 96.0 * k + i * (tile + 7.0 * k), base.y - 44.0 * k)
		var color: Color = Rules.PERKS[index].color
		draw_rect(Rect2(at, Vector2.ONE * tile), Color(UI.INK, 0.86))
		draw_rect(Rect2(at + Vector2(0, tile - 3.0 * k), Vector2(tile, 3.0 * k)), color)
		for bar: Array in Site.EMBLEMS[Rules.PERKS[index].id]:
			draw_set_transform(at + Vector2.ONE * tile * 0.5 + Vector2(bar[0].x, -bar[0].y) * tile * 1.35, -float(bar[2]), Vector2.ONE)
			draw_rect(Rect2(-bar[1] * tile * 0.675, bar[1] * tile * 1.35), color)
		draw_set_transform(Vector2.ZERO)

func _draw_points(k: float) -> void:
	var right := size.x - 48.0 * k
	var y := size.y - 146.0 * k
	var text := str(game.points[seat])
	var big := int(50 * k)
	var w := UI.text_width(text, big, UI.head_font())
	UI.hud_shadow(self, Rect2(Vector2(right - w - 40.0 * k, y - 58.0 * k), Vector2(w + 80.0 * k, 84.0 * k)))
	UI.hud_text(self, text, Vector2(right - w, y), big, GREEN if game.double_left > 0.0 else GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.head_font())
	for d in _deltas:
		var t: float = d.t / 0.9
		var size_px := maxi(12, int(24 * k))
		UI.hud_text(self, "%+d" % d.v, Vector2(right - w - (22.0 + 58.0 * t) * k - UI.text_width("%+d" % d.v, size_px), y - (8.0 + 34.0 * t) * k), size_px, Color(GREEN if d.v > 0 else RED, 1.0 - t * t))
	for i in game.crew.seats():
		if i != seat:
			var mate := "%d" % game.points[i]
			var px := maxi(12, int(24 * k))
			UI.hud_text(self, mate, Vector2(right - UI.text_width(mate, px), y - 54.0 * k), px, Radar.MATE)

## In the gas: olive edges that breathe, the middle stays clear.
func _draw_fumes(_k: float) -> void:
	var deep := 0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.004)
	for i in 10:
		var a := 0.05 * deep
		var in_x := size.x * 0.013 * (i + 1)
		var in_y := size.y * 0.016 * (i + 1)
		var tone := Color(0.36, 0.38, 0.13, a)
		draw_rect(Rect2(0, 0, in_x, size.y), tone)
		draw_rect(Rect2(size.x - in_x, 0, in_x, size.y), tone)
		draw_rect(Rect2(0, 0, size.x, in_y), tone)
		draw_rect(Rect2(0, size.y - in_y, size.x, in_y), tone)

## A zone turns against the players: what, where and the seconds until then, large enough to read while shooting. Under it what to do.
func _draw_alarm(k: float) -> void:
	var ev: RefCounted = game.events
	var gas: bool = ev.kind == 1
	var here: bool = ev.inside(seat)
	var coming: bool = ev.warn > 0.0
	var left := ceili(float(ev.warn))
	var last := coming and left <= ALARM_LAST
	var head := str(ev.title())
	var note := ""
	if coming:
		note = "GET OUT" if here else "STAY OUT"
	else:
		head = ("GAS RELEASED  /  %s" if gas else "LIGHTS OUT  /  %s") % str(game.zones[ev.zone].name).to_upper()
		note = ("GET OUT" if here else "A GRENADE LIGHTS IT") if gas else ("WATCH FOR THEIR EYES" if here else "STAY OUT")
	var alpha := 1.0 if coming else minf(1.0, _alarm_left * 3.0)
	var px := int(40 * k)
	var small := maxi(13, int(22 * k))
	var count := str(left) if coming else ""
	var big := int(74 * k)
	var room := 84.0 * k if coming else 0.0
	var text := maxf(UI.text_width(head, px, UI.head_font()), UI.text_width(note, small))
	var w := text + 48.0 * k + room
	var r := Rect2(Vector2((size.x - w) * 0.5, size.y * 0.115), Vector2(w, 88.0 * k))
	UI.hud_plate(self, r, k, 0.94 * alpha, RED)
	UI.hud_text(self, head, r.position + Vector2(24.0, 45.0) * k, px, Color(UI.TEXT, alpha), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.head_font())
	UI.hud_text(self, note, r.position + Vector2(24.0, 74.0) * k, small, Color(RED if here else UI.TEXT_DIM, alpha))
	if not coming:
		return
	# Every second lands with a punch, the last three on a red field.
	var warn: float = ev.warn
	var age := fposmod(-warn, 1.0)
	var field := Rect2(r.end - Vector2(room, r.size.y), Vector2(room, r.size.y))
	if last:
		draw_rect(field, RED)
	draw_set_transform(field.get_center(), 0.0, Vector2.ONE * (1.0 + (0.55 if last else 0.12) * pow(1.0 - minf(1.0, age / 0.2), 2.0)))
	UI.hud_text(self, count, Vector2(-room, big * 0.36), big, UI.INK if last else RED, HORIZONTAL_ALIGNMENT_CENTER, room * 2.0, UI.head_font())
	draw_set_transform(Vector2.ZERO)

## One line per task under the minimap: what, how far, what for.
func _draw_tasks(k: float) -> void:
	var rows: Array = []          ## [text, right, tone, filled share, alpha]
	var ev: RefCounted = game.events
	if ev.kind != 0:
		var coming: bool = ev.warn > 0.0
		var most: float = Rules.TUNE.event_warning if coming else Rules.TUNE.event_seconds
		var time: float = ev.warn if coming else ev.left
		var cost := "   -%d HP/S" % roundi(Rules.TUNE.gas_damage / Rules.TUNE.gas_step) if ev.kind == 1 and not coming and ev.inside(seat) else ""
		if ev.kind == 1 and not coming and not ev.inside(seat):
			cost = "   [%s] LIGHTS IT" % Keybinds.prompt(&"grenade")
		rows.append([ev.title() + cost, ("IN %d" if coming else "%d S") % ceili(time), RED, time / most, 1.0])
	var job: RefCounted = game.jobs
	if job.open():
		var left := "   %d S" % ceili(job.left) if job.left < 30.0 else ""
		rows.append(["%s  %s%s" % [job.title(), job.progress(), left], "+%d" % job.pay, GOLD, job.done / float(job.need), 1.0])
	elif job.state != 0 and _job_left > 0.0:
		var ok: bool = job.state == 2
		rows.append(["JOB COMPLETE" if ok else "JOB MISSED", "+%d" % job.pay if ok else "", GREEN if ok else UI.TEXT_DIM, 1.0 if ok else 0.0, minf(1.0, _job_left)])
	var at := _radar.position + Vector2(0.0, (_radar.size.y if _radar.visible else 0.0) + 34.0 * k)
	var fs := maxi(12, int(18 * k))
	for row: Array in rows:
		var wide := UI.text_width(row[0], fs) + UI.text_width(row[1], fs) + 46.0 * k
		var r := Rect2(at, Vector2(maxf(_radar.size.x, wide), 36.0 * k))
		var a: float = row[4]
		UI.hud_plate(self, r, k, 0.92 * a, row[2])
		UI.hud_text(self, row[0], at + Vector2(12, 24) * k, fs, Color(UI.TEXT, a))
		UI.hud_text(self, row[1], at + Vector2(0.0, 24.0 * k), fs, Color(row[2], a), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 10.0 * k)
		draw_rect(Rect2(at + Vector2(3, 33) * k, Vector2((r.size.x - 3.0 * k) * clampf(row[3], 0.0, 1.0), 3.0 * k)), Color(row[2], a))
		at.y += 42.0 * k

func _draw_grenades(k: float) -> void:
	var count: int = game.grenades[seat]
	# hud.gd puts the roll icon beside this place in solo and on it in co-op.
	var at: Vector2 = load("res://game/ui/hud.gd").grenade_center(size, k) + Vector2(86.0 * k if game.crew.seats() > 1 else 0.0, 0.0)
	UI.ability(self, at, k, &"grenade", 0.0 if count > 0 else 1.0, 1.0, "%s x%d" % [Keybinds.prompt(&"grenade"), count])

func _draw_effects(k: float) -> void:
	var list: Array = []
	if game.one_hit_left > 0.0:
		list.append(["ONE HIT", game.one_hit_left, RED])
	if game.double_left > 0.0:
		list.append(["DOUBLE SHIFT", game.double_left, GREEN])
	var fs := maxi(12, int(22 * k))
	var x := size.x * 0.5 - list.size() * 95.0 * k
	for e: Array in list:
		var blink: float = 1.0 if e[1] > 5.0 else 0.45 + 0.55 * absf(sin(e[1] * 5.0))
		var r := Rect2(Vector2(x, size.y - 104.0 * k), Vector2(182, 36) * k)
		UI.hud_plate(self, r, k, blink, e[2])
		UI.hud_text(self, "%s  %d" % [e[0], ceili(e[1])], r.position + Vector2(0, 25.0 * k), fs, Color(UI.TEXT, blink), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		draw_rect(Rect2(r.position + Vector2(3, 33) * k, Vector2(179.0 * clampf(e[1] / Rules.TUNE.effect_seconds, 0, 1), 3) * k), e[2])
		x += 190.0 * k

func _draw_top(k: float) -> void:
	var boss: Node3D = null
	for unit: Node3D in game.crew.units():
		if game.crew.kind_of(unit) == 2:
			boss = unit
	if boss != null:
		var w := 460.0 * k
		var at := Vector2((size.x - w) * 0.5, 34.0 * k)
		UI.hud_plate(self, Rect2(at, Vector2(w, 50.0 * k)), k, 0.92, RED)
		UI.hud_text(self, "BLOOM TYRANT", at + Vector2(16, 26) * k, maxi(12, int(22 * k)), UI.TEXT)
		UI.segments(self, Rect2(at + Vector2(16, 35) * k, Vector2(w - 32.0 * k, 7.0 * k)), 20, game.crew.health_share(boss), RED)
	elif _round_flash > 0.0:
		var alpha := minf(1.0, _round_flash) * minf(1.0, (2.6 - _round_flash) * 4.0)
		var title := "ROUND %d" % game.wave if not Rules.boss(game.wave) else "ROUND %d   /   TYRANT" % game.wave
		# The number punches in and settles.
		var age := ROUND_SHOW - _round_flash
		var grow := 1.0 + 1.1 * pow(1.0 - minf(1.0, age / 0.22), 2.0) + 0.06 * exp(-age * 9.0) * sin(age * 30.0)
		draw_set_transform(Vector2(size.x * 0.5, size.y * 0.15), 0.0, Vector2.ONE * grow)
		var wide := UI.text_width(title, int(64 * k), UI.head_font())
		draw_rect(Rect2(Vector2(-wide * 0.5 - 24.0 * k, -36.0 * k), Vector2(wide + 48.0 * k, 68.0 * k)), Color(UI.INK, 0.72 * alpha))
		UI.hud_text(self, title, Vector2(-size.x * 0.5, 20.0 * k), int(64 * k), Color(GOLD if not Rules.boss(game.wave) else RED, alpha), HORIZONTAL_ALIGNMENT_CENTER, size.x, UI.head_font())
		draw_set_transform(Vector2.ZERO)

## The stamp of a finished round: lands large and crooked, stays, fades. The money stands under it.
func _draw_stamp(k: float) -> void:
	var age := STAMP_SHOW - _stamp_left
	var alpha := minf(1.0, age / 0.05) * minf(1.0, _stamp_left / 0.4)
	var hit := pow(1.0 - minf(1.0, age / 0.14), 2.0)
	var px := int(46 * k)
	var wide := UI.text_width(_stamp, px, UI.head_font())
	var plate := Rect2(Vector2(-wide * 0.5 - 26.0 * k, -40.0 * k), Vector2(wide + 52.0 * k, 62.0 * k))
	draw_set_transform(Vector2(size.x * 0.5, size.y * 0.165), -0.045, Vector2.ONE * (1.0 + 0.7 * hit))
	draw_rect(plate, Color(UI.INK, 0.72 * alpha))
	draw_rect(plate.grow(-5.0 * k), Color(GREEN, 0.9 * alpha), false, 3.0 * k)
	UI.hud_text(self, _stamp, Vector2(-wide * 0.5, 9.0 * k), px, Color(UI.TEXT, alpha), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.head_font())
	draw_set_transform(Vector2.ZERO)
	var late := clampf((age - 0.25) / 0.15, 0.0, 1.0) * alpha
	UI.hud_text(self, _stamp_pay, Vector2(0, size.y * 0.165 + 66.0 * k), int(34 * k), Color(GREEN, late), HORIZONTAL_ALIGNMENT_CENTER, size.x, UI.head_font())

## In a pause: three signal lamps for the last seconds, before that the key for an early start.
func _draw_pause(k: float) -> void:
	var last: float = Rules.TUNE.rest_last
	var at := Vector2(46.0 * k, size.y - 266.0 * k)
	if game.rest_left <= last:
		for i in 3:
			var on: bool = game.rest_left <= last - i
			var c := at + Vector2((14.0 + i * 34.0) * k, 12.0 * k)
			draw_circle(c, 13.0 * k, UI.INK)
			draw_circle(c, 9.0 * k, Color("ffb347") if on else Color("3a332a"))
			if on:
				draw_circle(c, 16.0 * k, Color(1.0, 0.7, 0.28, 0.16))
		return
	if game.wave == 1:
		return                        # the first seconds belong to looking around
	var fs := maxi(12, int(19 * k))
	var mine: float = game.ready_share(seat)
	var text := "[%s]  HOLD TO START NOW" % Keybinds.prompt(&"grapple")
	if game.eager[seat]:
		text = "READY   /   WAITING FOR YOUR PARTNER"
	elif game.crew.seats() > 1 and game.eager[1 - seat]:
		text = "[%s]  PARTNER IS READY" % Keybinds.prompt(&"grapple")
	var w := UI.text_width(text, fs) + 24.0 * k
	draw_rect(Rect2(at, Vector2(w, 30.0 * k)), Color(UI.INK, 0.7))
	draw_rect(Rect2(at + Vector2(0, 27.0 * k), Vector2(w * mine, 3.0 * k)), GOLD)
	UI.hud_text(self, text, at + Vector2(12.0 * k, 21.0 * k), fs, UI.TEXT if mine > 0.0 else UI.TEXT_DIM)

func _draw_down(k: float) -> void:
	var alone: bool = game.crew.seats() == 1
	var band := size.y * 0.16
	for i in 8:
		var a := 0.075 * (8 - i)
		draw_rect(Rect2(0, i * band / 8.0, size.x, band / 8.0), Color(0.45, 0.03, 0.02, a))
		draw_rect(Rect2(0, size.y - (i + 1) * band / 8.0, size.x, band / 8.0), Color(0.45, 0.03, 0.02, a))
	var total: float = Rules.TUNE.self_revive_seconds if alone else Rules.TUNE.bleed_seconds
	var title := "DOWN"
	var note := "SECOND WIND   %d" % ceili(game.bleed[seat]) if alone else "PARTNER CAN REVIVE YOU   %d" % ceili(game.bleed[seat])
	var share: float = 1.0 - game.bleed[seat] / total if alone else game.bleed[seat] / total
	var tone := GREEN if alone else RED
	if game.gone[seat]:
		title = "OUT"
		note = "BACK NEXT ROUND"
		share = 0.0
	elif game.revive[seat] > 0.0:
		note = "PARTNER IS HELPING"
		share = game.revive[seat]
		tone = GREEN
	var y := size.y * 0.60
	UI.hud_text(self, title, Vector2(0, y), int(64 * k), tone, HORIZONTAL_ALIGNMENT_CENTER, size.x, UI.head_font())
	UI.hud_text(self, note, Vector2(0, y + 34.0 * k), maxi(13, int(24 * k)), UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	UI.segments(self, Rect2(size.x * 0.5 - 150.0 * k, y + 50.0 * k, 300.0 * k, 8.0 * k), 15, share, tone)

static func weapon_title(weapon: Resource) -> String:
	var tier := int(weapon.get_meta(&"kiln_tier", 0))
	return str(weapon.get("display_name")).to_upper() + ("" if tier == 0 else "   /   TIER %d" % tier)

## Text of the interaction line. `key` is empty when nothing can be done right now.
static func prompt_parts(data: Dictionary, points: int) -> Dictionary:
	var target := ("%s  %s" % [str(data.get("action", "")), str(data.get("name", ""))]).strip_edges().to_upper()
	if data.get("idle", false):
		return {"key": "", "target": target, "note": str(data.get("note", "")), "tone": UI.TEXT_DIM, "hold": 0.0}
	var cost := int(data.get("cost", 0))
	var notes := PackedStringArray()
	if data.has("desc"):
		notes.append(str(data.desc))
	if data.has("note"):
		notes.append(str(data.note))
	if cost > 0:
		notes.append(str(cost))
	if int(data.get("reward", 0)) > 0:
		notes.append("+%d" % int(data.reward))
	var tone := GREEN if cost == 0 else GOLD
	if cost > points:
		tone = RED
		notes.append("%d SHORT" % (cost - points))
	return {"key": "Hold [%s]" % Keybinds.prompt(&"weapon_pickup"), "target": target, "note": "   ".join(notes), "tone": tone, "hold": clampf(float(data.get("hold", 0.0)), 0.0, 1.0)}

func _draw_prompt(parts: Dictionary, k: float) -> void:
	var fs := maxi(13, int(25 * k))
	var limit := size.x * 0.56
	var wide := UI.text_width(str(parts.key) + str(parts.target) + str(parts.note), fs) + 60.0 * k
	if wide > limit:
		fs = maxi(11, floori(fs * limit / wide))
	var gap := 14.0 * k
	var widths := [UI.text_width(parts.key, fs), UI.text_width(parts.target, fs), UI.text_width(parts.note, fs)]
	var w := 28.0 * k
	for v: float in widths:
		w += v + (gap if v > 0.0 else 0.0)
	w -= gap
	var h := fs + 20.0 * k
	var at := Vector2((size.x - w) * 0.5, size.y * 0.60)
	draw_rect(Rect2(at, Vector2(w, h)), Color(UI.INK, 0.82))
	var pos := at + Vector2(14.0 * k, h * 0.5 + fs * 0.35)
	for i in 3:
		var text := str([parts.key, parts.target, parts.note][i])
		if text.is_empty():
			continue
		UI.hud_text(self, text, pos, fs, [GOLD, UI.TEXT if parts.key != "" else parts.tone, parts.tone][i])
		pos.x += widths[i] + gap
	draw_rect(Rect2(at + Vector2(0, h - 3.0 * k), Vector2(w, 3.0 * k)), Color(parts.tone, 0.3))
	if parts.hold > 0.0:
		draw_rect(Rect2(at + Vector2(0, h - 4.0 * k), Vector2(w * parts.hold, 4.0 * k)), parts.tone)

func _strip(message: String, y: float, tint: Color, k: float, alpha: float) -> void:
	var fs := maxi(13, int(26 * k))
	var w := UI.text_width(message, fs) + 40.0 * k
	if w > size.x * 0.7:
		fs = floori(fs * size.x * 0.7 / w)
		w = size.x * 0.7
	var r := Rect2(Vector2((size.x - w) * 0.5, y), Vector2(w, 44.0 * k))
	UI.hud_plate(self, r, k, alpha * 0.9, tint)
	UI.hud_text(self, message, r.position + Vector2(0, 22.0 * k + fs * 0.35), fs, Color(tint, alpha), HORIZONTAL_ALIGNMENT_CENTER, w)

extends Node
## Wire format of survival_match.gd. The host writes the whole match state, the guest checks every value against the local
## map before it touches anything. One-off messages (receipts, notices, sounds) ride along once, the channel is reliable.
const Match := preload("res://game/modes/survival_match.gd")
const Rules := preload("res://game/modes/survival_rules.gd")
enum Note { SAY, SOLD, CUE, RISE, THROW }
const TONES: Array[StringName] = [&"info", &"good", &"warn"]
const MAX_NOTES := 12
var _crew: Node
var game: Match
var _notes: Array[Dictionary] = []

func setup(crew: Node, game_: Match) -> void:
	_crew = crew
	game = game_
	if crew.mine == 0:
		game.announced.connect(func(text: String, tone: StringName) -> void: _note({"k": Note.SAY, "a": maxi(0, TONES.find(tone)), "text": text}))
		game.sold.connect(func(seat: int, text: String, cost: int, ok: bool) -> void: _note({"k": Note.SOLD, "a": seat * 2 + int(ok), "cost": cost, "text": text}))
		game.cued.connect(func(name_: StringName, at: Vector3) -> void: _note({"k": Note.CUE, "a": maxi(0, Sfx.SURVIVAL_CUES.keys().find(name_)), "at": at}))
		game.rise_warned.connect(func(at: Vector3) -> void: _note({"k": Note.RISE, "a": 0, "at": at}))
		game.round_began.connect(_round_sound)
	else:
		game.round_began.connect(_round_sound)

func _round_sound(n: int) -> void:
	var p: Node3D = _crew.players[_crew.mine]
	Sfx.survival_cue(p, p.global_position, &"elite_wave" if Rules.boss(n) else &"wave")

func _note(n: Dictionary) -> void:
	_notes.append(n)
	if _notes.size() > MAX_NOTES:
		_notes.pop_front()

func throw_grenade(seat: int, at: Vector3, speed: Vector3) -> void:
	_crew.horde.throw(seat, at, speed)
	_note({"k": Note.THROW, "a": seat, "at": at, "speed": speed})

static func _pos(w: Wire.Writer, p: Vector3) -> void:
	w.i16(roundi(p.x * 100)).i16(roundi(p.y * 100)).i16(roundi(p.z * 100))

static func _vec(r: Wire.Reader) -> Vector3:
	return Vector3(r.i16(), r.i16(), r.i16()) * 0.01

func write(w: Wire.Writer) -> void:
	w.u16(game.wave).u8(game.phase).u16(ceili(maxf(0.0, game.rest_left) * 100)).u8(game.quota).u8(game.kills)
	for i in 2:
		var bits := 0
		for id: StringName in game.perks[i]:
			bits |= 1 << Rules.perk_index(id)
		w.u32(game.points[i]).u8(bits).u8(int(game.down[i]) | int(game.gone[i]) << 1)
		w.u8(ceili(maxf(0.0, game.bleed[i]) * 4)).u8(roundi(clampf(game.revive[i], 0, 1) * 200)).u8(game.focus[i] + 2).u8(roundi(clampf(game.progress[i], 0, 1) * 200)).u8(game.grenades[i])
	var mask := 0
	for i in game.doors.size():
		mask |= int(game.doors[i].open) << i
	w.u8(int(game.power)).u32(mask)
	w.u8(game.box.spot).u8(game.box.state).u8(floori(game.box.t * 20)).u8(game.box.gun + 1).u8(game.box.seat + 1)
	w.u8(ceili(game.one_hit_left * 8)).u8(ceili(game.double_left * 8))
	for t in game.traps:
		w.u8(ceili(t.left * 8)).u8(ceili(t.cool * 4))
	for j in range(0, game.windows.size(), 4):
		var b := 0
		for k in 4:
			if j + k < game.windows.size():
				b |= game.windows[j + k].gate.boards << (k * 2)
		w.u8(b)
	w.u8(game.drops.size())
	for d in game.drops:
		w.u8(d.kind).u8(floori(d.age * 8))
		_pos(w, d.node.global_position)
	w.u8(_notes.size())
	for n in _notes:
		w.u8(n.k).u8(n.a)
		match n.k:
			Note.SAY: w.text(n.text, 80)
			Note.SOLD: w.u16(n.cost).text(n.text, 80)
			Note.THROW:
				_pos(w, n.at)
				_pos(w, n.speed)
			_: _pos(w, n.at)
	_notes.clear()

func read(r: Wire.Reader) -> bool:
	var wave := r.u16()
	var phase := r.u8()
	var rest := r.u16() * 0.01
	var quota := r.u8()
	var kills := r.u8()
	if r.bad or wave < game.wave or wave > game.wave + 1 or phase > Match.Phase.OVER or kills > quota:
		return false
	var rows: Array[Dictionary] = []
	for i in 2:
		var row := {"points": r.u32(), "perks": r.u8(), "flags": r.u8(), "bleed": r.u8() / 4.0, "revive": r.u8() / 200.0, "focus": r.u8() - 2, "progress": r.u8() / 200.0, "grenades": r.u8()}
		if row.perks >= 1 << Rules.PERKS.size() or row.flags > 3 or row.revive > 1.0 or row.progress > 1.0 or row.grenades > Rules.TUNE.grenade_limit or row.focus >= game.stations.size():
			return false
		rows.append(row)
	var power := r.u8()
	var mask := r.u32()
	var box := {"spot": r.u8(), "state": r.u8(), "t": r.u8() / 20.0, "gun": r.u8() - 1, "seat": r.u8() - 1}
	var one_hit := r.u8() / 8.0
	var double := r.u8() / 8.0
	if r.bad or power > 1 or mask >= 1 << game.doors.size() or box.spot >= game.site.box_count() or box.state > Match.Box.LEAVE \
			or box.gun >= Rules.BOX_POOL.size() or box.seat > 1:
		return false
	var times: Array[Vector2] = []
	for t in game.traps:
		times.append(Vector2(r.u8() / 8.0, r.u8() / 4.0))
	var boards := r.bytes((game.windows.size() + 3) >> 2)
	var count := r.u8()
	if r.bad or count > 12:
		return false
	var drops: Array[Dictionary] = []
	for j in count:
		var d := {"kind": r.u8(), "age": r.u8() / 8.0, "at": _vec(r)}
		if d.kind >= Rules.DROPS.size() or not game.map.bounds.grow(2.0).has_point(game.map.to_local(d.at)):
			return false
		drops.append(d)
	var notes: Array[Dictionary] = []
	var n := r.u8()
	if n > MAX_NOTES:
		return false
	for j in n:
		var note := {"k": r.u8(), "a": r.u8()}
		match note.k:
			Note.SAY: note.text = r.text()
			Note.SOLD:
				note.cost = r.u16()
				note.text = r.text()
			Note.CUE, Note.RISE: note.at = _vec(r)
			Note.THROW:
				note.at = _vec(r)
				note.speed = _vec(r)
				if note.a > 1 or note.speed.length() > 25.0:
					return false
			_: return false
		notes.append(note)
	if r.bad:
		return false
	_apply(wave, phase, rest, quota, kills, rows, power == 1, mask, box, one_hit, double, times, boards, drops, notes)
	return true

func _apply(wave: int, phase: int, rest: float, quota: int, kills: int, rows: Array[Dictionary], power: bool, mask: int, box: Dictionary,
		one_hit: float, double: float, times: Array[Vector2], boards: PackedByteArray, drops: Array[Dictionary], notes: Array[Dictionary]) -> void:
	var began: bool = phase == Match.Phase.FIGHT and game.phase == Match.Phase.REST
	game.wave = wave
	game.phase = phase
	game.rest_left = rest
	game.quota = quota
	game.kills = kills
	for i in 2:
		var row := rows[i]
		game.points[i] = row.points
		var owned: Array[StringName] = []
		for k in Rules.PERKS.size():
			if row.perks & (1 << k):
				owned.append(Rules.PERKS[k].id)
		# Keep the order of purchase for the HUD where nothing changed.
		var same: bool = owned.size() == game.perks[i].size() and owned.all(func(id: StringName) -> bool: return game.perks[i].has(id))
		if not same:
			game.perks[i] = owned
			_crew.perks_changed(i)
		game.down[i] = row.flags & 1 != 0
		game.gone[i] = row.flags & 2 != 0
		game.bleed[i] = row.bleed
		game.revive[i] = row.revive
		game.focus[i] = row.focus
		game.progress[i] = row.progress
		game.grenades[i] = row.grenades
	var fresh: bool = power != game.power or box.spot != game.box.spot
	game.power = power
	for key in box:
		game.box[key] = box[key]
	for i in game.doors.size():
		if mask & (1 << i) and not game.doors[i].open:
			game.open_door(i)
	game.one_hit_left = one_hit
	game.double_left = double
	for i in times.size():
		game.traps[i].left = times[i].x
		game.traps[i].cool = times[i].y
	for j in game.windows.size():
		var want := mini((boards[j >> 2] >> ((j & 3) * 2)) & 3, 3)
		var gate: Node3D = game.windows[j].gate
		while gate.boards > want:
			gate.tear()
		while gate.boards < want:
			gate.mend()
	for j in range(game.drops.size() - 1, -1, -1):
		var kept := false
		for d in drops:
			kept = kept or (d.kind == game.drops[j].kind and d.at.distance_to(game.drops[j].node.global_position) < 0.1)
		if not kept:
			game.remove_drop(j)
	for d in drops:
		var known := false
		for old in game.drops:
			known = known or (d.kind == old.kind and d.at.distance_to(old.node.global_position) < 0.1)
		if not known:
			game.add_drop(d.kind, d.at, d.age)
	if fresh:
		game.site.refresh()
	if began:
		game.round_began.emit(wave)
	for note in notes:
		match note.k:
			Note.SAY: game.announced.emit(note.text, TONES[mini(note.a, TONES.size() - 1)])
			Note.SOLD: game.sold.emit(note.a >> 1, note.text, note.cost, note.a & 1 == 1)
			Note.CUE: Sfx.survival_cue(game, note.at, Sfx.SURVIVAL_CUES.keys()[mini(note.a, Sfx.SURVIVAL_CUES.size() - 1)])
			Note.RISE: game.site.warn_riser(note.at)
			Note.THROW: _crew.horde.throw(note.a, note.at, note.speed)

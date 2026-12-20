extends "res://game/net/coop.gd"
## Host-authoritative two-player arena. Movement and fire stay on the normal
## co-op command stream. A room clear opens one independent draft per peer.
const INTERMISSION := 15 * Wire.TICK_RATE
const ELITE_PERIOD := 5
const EXTRA := 8
enum Benefit { POWER, ARMOR, DRAIN, SCAVENGE, HEAL, SUPPLY, RELIEF }
const BENEFITS := ["+12% DAMAGE", "-10% DAMAGE TAKEN", "+4 HP / KILL", "+3 AMMO / KILL",
	"+45 HP", "FULL RESERVE", "TEAM +15 HP / +8 AMMO"]
var ranks := [0, 0] # four permanent skills, two bits each, capped at three
var choices := [0, 0] # one-based benefit ID, zero while deciding
var deadline := 0
var _again := [false, false]
var _offer_label: Label
var _buttons := []
var _cards := [[], []]
var _draft_wave := -1

func start(network: Node) -> void:
	super.start(network)
	_offer_label = UiStyle.label("", false, 23)
	_label.get_parent().add_child(_offer_label)
	_offer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_offer_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_offer_label.offset_top = 110
	_offer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_offer_label.add_theme_constant_override("outline_size", 6)
	_offer_label.add_theme_color_override("font_outline_color", UiStyle.INK)
	_offer_label.modulate = Color("ffe6ae")
	_offer_label.hide()
	for action: StringName in [&"weapon_1", &"weapon_2", &"weapon_pickup"]:
		_buttons.append(Keybinds.prompt(action))

static func rank(bits: int, perk: int) -> int:
	return (bits >> (perk * 2)) & 3

static func cards(seed_value: int, stage: int, peer: int, bits: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, stage, peer, "arena"])
	var deck := []
	for id in BENEFITS.size():
		if id >= Benefit.HEAL or rank(bits, id) < 3:
			deck.append(id)
	var result := []
	for i in 3:
		result.append(deck.pop_at(rng.randi_range(0, deck.size() - 1)))
	return result

func _deal() -> void:
	if _draft_wave != wave:
		_draft_wave = wave
		for i in 2:
			_cards[i] = cards(net.session.seed, wave, i, ranks[i])

func _role(j: int) -> int:
	var role := super._role(j)
	if wave > 0 and wave % ELITE_PERIOD == 0:
		if j == 0:
			return Guard.Role.SUPPORT
		if role == Guard.Role.SUPPORT:
			return Guard.Role.RIFLEMAN
	return role

func _guard_health(stage_no: int, index: int) -> int:
	if stage_no % ELITE_PERIOD == 0 and index == 0:
		return 240
	return mini(165, GUARD_HP + 5 * ((stage_no - 1) / 2))

func _shot_damage(i: int) -> int:
	return roundi(gun(i).damage * (1.0 + 0.12 * rank(ranks[i], Benefit.POWER)))

func _incoming_damage(i: int, damage: int) -> int:
	return maxi(1, roundi(damage * (1.0 - 0.1 * rank(ranks[i], Benefit.ARMOR))))

func _award_kill(i: int) -> void:
	super._award_kill(i)
	hp[i] = mini(HP, hp[i] + rank(ranks[i], Benefit.DRAIN) * 4)
	reserve[i] = mini(MAX_RESERVE, reserve[i] + rank(ranks[i], Benefit.SCAVENGE) * 3)
	if enemies.max() > 0:
		return
	deadline = net.tick + INTERMISSION
	_deal()
	for peer in 2:
		# A partner downed before the last shot also earns a choice.
		hp[peer] = mini(HP, maxi(30, hp[peer]) + 10)
		_revive_at[peer] = 0
		reload_at[peer] = 0

func available(index: int) -> bool:
	return deadline == 0 and super.available(index)

func _exit_choice() -> int:
	# Never make a downed partner walk to an exit. Only command() closes a draft.
	return -1 if deadline > 0 else 0

func _at_exit() -> bool:
	return false

func _select_card(i: int, slot: int) -> void:
	if mine != 0 or deadline == 0 or choices[i] != 0 or slot < 0 or slot >= 3:
		return
	var id: int = _cards[i][slot]
	choices[i] = id + 1
	match id:
		Benefit.HEAL:
			hp[i] = mini(HP, hp[i] + 45)
		Benefit.SUPPLY:
			reserve[i] = MAX_RESERVE
		Benefit.RELIEF:
			for peer in 2:
				hp[peer] = mini(HP, hp[peer] + 15)
				reserve[peer] = mini(MAX_RESERVE, reserve[peer] + 8)
		_:
			ranks[i] += 1 << (id * 2)
	# Reliable state includes the selected benefit, never a client-supplied rank.
	_send(Action.TRACK, i)

func command(player: Node, cmd: InputCmd) -> void:
	if mine != 0 or not net.is_host():
		return
	var i := players.find(player)
	if i < 0 or not is_instance_valid(players[1-i]):
		return
	if winner >= 0:
		if cmd.live and cmd.pressed(InputCmd.B.PICKUP):
			_again[i] = true
			if _again[0] and _again[1]:
				_restart()
		return
	if deadline == 0:
		super.command(player, cmd)
		return
	var now: int = net.tick
	if now >= deadline:
		for peer in 2:
			_select_card(peer, 0)
	elif cmd.live and now >= deadline - INTERMISSION + Wire.TICK_RATE / 3:
		if cmd.slot in [1,2]:
			_select_card(i, cmd.slot - 1)
		elif cmd.pressed(InputCmd.B.PICKUP):
			_select_card(i, 2)
	if choices.min() > 0:
		choices.fill(0)
		deadline = 0
		_begin_wave(now)

func _restart() -> void:
	var equipped: int = weapon_ids[mine]
	_again.fill(false)
	choices.fill(0)
	ranks.fill(0)
	score.fill(0)
	weapon_ids.fill(0)
	reserve.fill(24)
	deadline = 0
	_draft_wave = -1
	winner = -1
	wave = 0
	branch = 0
	team_points = 0
	_source = 0
	if equipped != 0 and is_instance_valid(_view):
		_show_pickup(mine)
	_begin_wave(net.tick)

func state_size() -> int:
	return ENDLESS_BYTES + EXTRA

func _write_extension(w: Wire.Writer) -> void:
	w.u32(deadline).u8(choices[0]).u8(choices[1]).u8(ranks[0]).u8(ranks[1])

func _accept_extension(data: PackedByteArray, event: int, actor: int, current: int, stamp: int) -> bool:
	var until := data.decode_u32(ENDLESS_BYTES)
	var picks := [data[ENDLESS_BYTES+4], data[ENDLESS_BYTES+5]]
	var levels := [data[ENDLESS_BYTES+6], data[ENDLESS_BYTES+7]]
	var cleared := true
	for j in 4:
		if data[44 + j * 6] > 0:
			cleared = false
	if data[REWARD_OFFSET] != 0 or cleared != (until > 0):
		return false
	if event == Event.START:
		if until != 0 or picks != [0,0] or levels != ranks or (current > 1 and choices.min() == 0):
			return false
		for j in 4:
			var expected := _guard_health(current, j) if j <= current else 0
			if data[44 + j * 6] != expected:
				return false
	elif deadline == 0:
		if picks != [0,0] or levels != ranks:
			return false
		if cleared and (event != Event.POINT or until != stamp + INTERMISSION):
			return false
	else:
		if event != Action.TRACK or until != deadline or choices[actor] != 0:
			return false
		var other := 1 - actor
		if picks[other] != choices[other] or levels[other] != ranks[other]:
			return false
		var id := int(picks[actor]) - 1
		if id not in cards(net.session.seed, current, actor, ranks[actor]):
			return false
		var next := int(ranks[actor]) + ((1 << (id * 2)) if id < Benefit.HEAL else 0)
		if levels[actor] != next:
			return false
	deadline = until
	choices = picks
	ranks = levels
	return true

func receive(data: PackedByteArray) -> void:
	if winner < 0:
		super.receive(data)
		return
	# A rematch starts at wave one but never rewinds the reliable sequence.
	if mine != 1 or data.size() != state_size() or data.decode_u32(0) != _sequence + 1:
		return
	if data[4] != Event.START or data.decode_u32(6) != 1 or data[10] != 0 or data[15] != 0:
		return
	if data.decode_u32(16) != 0 or data.decode_u32(30) != 0:
		return
	var previous := [winner, wave, team_points, weapon_ids, ranks]
	winner = -1
	wave = 0
	team_points = 0
	weapon_ids = [0,0]
	ranks = [0,0]
	super.receive(data)
	if wave == 0:
		winner = previous[0]
		wave = previous[1]
		team_points = previous[2]
		weapon_ids = previous[3]
		ranks = previous[4]
		return
	_draft_wave = -1
	if previous[3][mine] != 0 and is_instance_valid(_view):
		_show_pickup(mine)

func _present(event: int, actor: int) -> void:
	super._present(event, actor)
	if is_instance_valid(_exit_marker):
		_exit_marker.hide()
		_alt_marker.hide()
	if deadline > 0:
		_deal()

func _process(dt: float) -> void:
	super._process(dt)
	if not is_instance_valid(_offer_label) or route.is_empty():
		return
	var count := 0
	for health in enemies:
		if health > 0:
			count += 1
	var title := "ARENA  %02d   /   %s   ·   %d LEFT   ·   %d TEAM PTS" % [wave, String(route.id).replace("_", " ").to_upper(), count, team_points]
	var note := "ALLY %d HP   ·   %d KILLS TOGETHER" % [hp[1-mine], score[0]+score[1]]
	_offer_label.visible = deadline > 0 or winner >= 0
	if winner >= 0:
		note = "TEAM DOWN   ·   ESC TO LEAVE"
		_offer_label.text = "BOTH PRESS [%s] TO RESTART" % _buttons[2]
	elif deadline > 0:
		note = "WAVE CLEAR   ·   %d s   ·   ALLY %s" % [maxi(0, ceili((deadline - net.tick) / float(Wire.TICK_RATE))), "READY" if choices[1-mine] else "CHOOSING"]
		if choices[mine]:
			_offer_label.text = "LOCKED   /   %s" % BENEFITS[choices[mine]-1]
		else:
			var lines := PackedStringArray(["CHOOSE ONE   ·   FIRST PICK ON TIMEOUT"])
			for index in 3:
				lines.append("[%s]   %s" % [_buttons[index], BENEFITS[_cards[mine][index]]])
			_offer_label.text = "\n".join(lines)
	elif hp[mine] == 0:
		note = "RESPAWN  %d" % maxi(0, ceili((_revive_at[mine] - net.tick) / float(Wire.TICK_RATE)))
	elif net.tick < ready_at:
		note = "READY  %d   ·   ALLY %d HP" % [ceili((ready_at - net.tick) / float(Wire.TICK_RATE)), hp[1-mine]]
	elif Time.get_ticks_msec() < _hit_until:
		note = _feedback
	elif reload_at[mine] > net.tick:
		note = "RELOADING"
	if wave % ELITE_PERIOD == 0 and enemies[0] > 0:
		_markers[0].text = "CAPTAIN  " + _markers[0].text
		if winner < 0:
			note += "   ·   BREAK THE SUPPORT LINK"
	_label.text = title + "\n" + note

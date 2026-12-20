extends Node
## Only the host chooses a station and commits a sale. No prices, positions,
## weapon choices or hold durations are accepted from the purchasing peer.
const Shop := preload("res://game/world/survival_shop.gd")
const Forge := preload("res://game/world/survival_forge.gd")
const Salvage := preload("res://game/world/survival_salvage.gd")
const Kiln := preload("res://game/weapons/kiln_arsenal.gd")
const Hud := preload("res://game/ui/survival_hud.gd")
const CUES := [&"", &"shop_purchase", &"shop_door", &"forge_claim", &"shop_denied"]
var shop: Node3D
var _game: Node
var _machine: Node
var _label: Label
var _seq := [-1, -1]
var _last_command := [-1, -1]
var _focus := [0, 0]
var _key := [[], []]
var _progress := [0.0, 0.0]
var _owner := -1
var _cooldown := 0.0
var _stamp := 0
var _receipt := 0
var _station := 0
var _cue := 0
var _stock := {}

func setup(game: Node, room: Node3D) -> void:
	_game = game
	shop = Shop.new()
	room.add_child(shop)
	shop.setup_network(room)
	_machine = shop.get_node_or_null("KilnMachine")
	var layer := CanvasLayer.new()
	layer.layer = 14
	add_child(layer)
	var map := preload("res://game/ui/survival_radar.gd").new()
	map.site = shop
	map.player = game.players[game.mine]
	map.partner = game.players[1-game.mine]
	if game.mine == 1:
		for slot: NetSlot in game.net.slots.values():
			if not slot.is_local:
				map.partner = slot.remote
	layer.add_child(map)
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_override("font", UiStyle.head_font())
	_label.add_theme_font_size_override("font_size", 21)
	_label.add_theme_color_override("font_outline_color", Color("111617"))
	_label.add_theme_constant_override("outline_size", 5)
	layer.add_child(_label)
	_label.set_anchors_preset(Control.PRESET_CENTER)
	_label.offset_left = -360
	_label.offset_right = 360
	_label.offset_top = 72
	_label.offset_bottom = 132
	_label.hide()

func focused(i: int) -> bool:
	return _focus[i] != 0

func _offer(i: int, station: Dictionary) -> Dictionary:
	var side := int(station.side)
	if station.door:
		return shop.quote(side, true)
	var gun := _game.gun(i) as WeaponDef
	if not gun:
		return {}
	if side == Shop.FORGE:
		var upgrade := Kiln.quote(gun, i)
		var tier := int(upgrade.get("tier", Kiln.tier(gun)))
		return {"name": "%s · TIER %d" % [gun.display_name, tier], "tier": tier,
			"action": "OVERCLOCK", "cost": upgrade.get("cost", 0), "maxed": upgrade.is_empty(), "cooldown": _cooldown}
	if side == Shop.SALVAGE:
		var tray := shop._salvage as Salvage
		if not tray.gun:
			return {"name": "Weapon box", "action": "DRAW", "cost": Salvage.PRICE, "max_cost": Salvage.SPECIAL_PRICE}
		if tray.elapsed < Salvage.DRAW_TIME:
			return {"name": "Salvaging", "action": "WAIT", "cost": 0}
		if _game.owns(i, tray.gun.id):
			return {}
		return {"name": tray.gun.display_name, "action": "CLAIM", "id": tray.gun.id,
			"cost": Salvage.SPECIAL_PRICE if tray.gun.id in Salvage.SPECIAL else Salvage.PRICE}
	if side in Shop.GUNS:
		var spec: Array = Shop.GUNS[side]
		if gun.id != spec[0] and _game.owns(i, spec[0]):
			return {}
		if gun.id != spec[0]:
			if not _stock.has(side):
				_stock[side] = Kiln.stock(spec[0])
			return {"name": _stock[side].display_name, "id": spec[0], "cost": spec[1]}
	elif not Shop.is_ammo(side):
		return {}
	return Shop.refill_quote(WeaponState.new(gun, int(_game.reserve[i])), i)

func _stop(i: int) -> void:
	_key[i] = []
	_progress[i] = 0.0
	if _owner == i:
		_owner = -1
		if _machine:
			_machine.cancel()

func command(i: int, cmd: InputCmd) -> void:
	if _game.mine != 0 or i not in [0, 1]:
		return
	if cmd == null or not cmd.live or _game.hp[i] <= 0 or not is_instance_valid(_game.players[i]):
		_focus[i] = 0
		_stop(i)
		return
	if cmd.seq <= _seq[i]:
		return
	_seq[i] = cmd.seq
	_last_command[i] = Engine.get_physics_frames()
	var player: Node3D = _game.players[i]
	var eye: Vector3 = player.global_position + Vector3.UP * player.locomotion.eye_height
	var aim := -Basis.from_euler(Vector3(cmd.pitch, cmd.yaw, 0)).z
	var station: Dictionary = shop.focus_from(eye, aim) if eye.is_finite() and aim.is_finite() else {}
	_focus[i] = shop._stations.find(station) + 1 if not station.is_empty() else 0
	if not focused(i) or not cmd.held(InputCmd.B.PICKUP):
		_stop(i)
		return
	var offer := _offer(i, station)
	var forge: bool = station.side == Shop.FORGE and not station.door
	if int(offer.get("cost", 0)) <= 0 or (forge and (_cooldown > 0.0 or _owner not in [-1, i])):
		_stop(i)
		return
	var gun := _game.gun(i) as WeaponDef
	var key := [_focus[i], gun.id, Kiln.tier(gun), offer.cost, offer.get("action", ""), offer.get("id", &""), offer.get("count", 0)]
	if cmd.pressed(InputCmd.B.PICKUP) and _key[i].is_empty():
		if _game.points[i] < offer.cost:
			_event(i, 4)
			return
		_key[i] = key
		if forge:
			_start_forge(i)
	if key != _key[i]:
		_stop(i)
		return
	var seconds := Forge.HOLD_SECONDS if forge else Shop.HOLD_TIME
	_progress[i] += 1.0 / (Engine.physics_ticks_per_second * seconds)
	if _progress[i] < 1.0:
		return
	_event(i, _commit(i, station, offer))
	_stop(i)
	_focus[i] = 0

func _commit(i: int, station: Dictionary, offer: Dictionary) -> int:
	var cost := int(offer.cost)
	if cost <= 0 or _game.points[i] < cost:
		return 4
	var cue := 1
	if station.door:
		if not shop.open_gate(station.side):
			return 4
		cue = 2
	elif station.side == Shop.FORGE:
		if _owner != i or not _game.upgrade(i, offer.tier):
			return 4
		_cooldown = Forge.COOLDOWN
		_stamp = int(offer.tier)
		if _machine:
			_machine.set_tier(_stamp)
		cue = 3
	elif offer.has("count"):
		_game.reserve[i] += int(offer.count)
	elif offer.get("action") == "DRAW":
		var held := [WeaponState.new(_game.gun(i))]
		if _game.spare[i] != null:
			held.append(WeaponState.new(_game.spare[i]))
		return 1 if shop._salvage.draw(held, _game.points[i]) else 4
	elif not _game.equip(i, offer.id):
		return 4
	elif station.side == Shop.SALVAGE:
		shop._salvage.clear_offer()
	_game.points[i] -= cost
	return cue

func _start_forge(i: int) -> void:
	_owner = i
	var gun := _game.gun(i) as WeaponDef
	if _machine and gun:
		_machine.activate(gun, Kiln.tier(gun) + 1, Forge.HOLD_SECONDS)
	Sfx.play_at(shop, shop.to_global(Forge.TARGET), &"forge_start")

func _event(i: int, cue: int) -> void:
	_receipt = (_receipt + 1) & 0xffff
	_station = _focus[i]
	_cue = cue
	_sound(_station, cue)

func _sound(index: int, cue: int) -> void:
	if index > 0 and cue > 0:
		Sfx.play_at(shop, shop.to_global(shop._stations[index - 1].at), CUES[cue])

func prompt() -> Dictionary:
	var i := int(_game.mine)
	if not focused(i) or _game.hp[i] <= 0:
		return {}
	var station: Dictionary = shop._stations[_focus[i] - 1]
	var offer := _offer(i, station)
	if not offer.is_empty():
		offer.door = station.door
		offer.hold = _progress[i]
	return offer

func _physics_process(dt: float) -> void:
	if not is_instance_valid(shop) or not is_instance_valid(_game):
		return
	if _game.mine == 0:
		for i in 2:
			# A disconnected or downed buyer must never retain the shared press.
			if focused(i) and (_game.hp[i] <= 0 or Engine.get_physics_frames() - int(_last_command[i]) > 12):
				_stop(i)
				_focus[i] = 0
	shop._salvage.advance(dt, [])
	if _cooldown > 0.0:
		_cooldown = maxf(0.0, _cooldown - dt)
		if _cooldown == 0.0:
			Sfx.play_at(shop, shop.to_global(Forge.TARGET), &"forge_ready")
	var offer := prompt()
	_label.visible = not offer.is_empty()
	if _label.visible:
		var parts := Hud.prompt_parts(offer, _game.points[_game.mine])
		var progress := "   %d%%" % int(parts.hold * 100) if parts.hold > 0 else ""
		_label.text = "%s   %s\n%s%s" % [parts.key, parts.target, parts.note, progress]
		_label.modulate = parts.tone

## Fixed 13-byte extension. The host transmits indices into the same local
## station table and gun pool on both peers. No dynamic paths cross the wire.
func write(w: Wire.Writer) -> void:
	var tray := shop._salvage as Salvage
	var draw := Salvage.POOL.find(tray.gun.id) + 1 if tray.gun else 0
	w.u16(shop.gate_mask()).u8(_focus[1]).u8(roundi(_progress[1] * 255.0))
	w.u8(_owner + 1).u8(ceili(_cooldown * 20)).u8(_stamp)
	w.u16(_receipt).u8(_station).u8(_cue).u8(draw).u8(floori(tray.elapsed * 20))

func read(r: Wire.Reader) -> bool:
	var mask := r.u16()
	var focus := r.u8()
	var progress := r.u8()
	var forge_user := r.u8() - 1
	var cool := r.u8()
	var tier := r.u8()
	var serial := r.u16()
	var origin := r.u8()
	var cue := r.u8()
	var draw := r.u8()
	var age := r.u8()
	if r.bad or _game.mine != 1 or mask >= (1 << Shop.GATE_BITS.size()):
		return false
	if focus > shop._stations.size() or origin > shop._stations.size() or cue >= CUES.size():
		return false
	if forge_user > 1 or cool > ceili(Forge.COOLDOWN * 20) or tier >= Kiln.COST.size():
		return false
	if draw > Salvage.POOL.size() or age > ceili((Salvage.DRAW_TIME + Salvage.CLAIM_TIME) * 20):
		return false
	if mask != shop.gate_mask():
		shop.apply_open(mask)
	_focus[1] = focus
	_progress[1] = progress / 255.0
	_cooldown = cool / 20.0
	if _owner != forge_user:
		if _owner >= 0:
			_stop(_owner)
		if forge_user >= 0:
			_start_forge(forge_user)
	if _stamp != tier and _machine:
		_machine.set_tier(tier)
	_stamp = tier
	if serial != _receipt:
		_sound(origin, cue)
		_receipt = serial
	_sync_draw(draw, age)
	return true

func _sync_draw(index: int, age: int) -> void:
	var tray := shop._salvage as Salvage
	if tray.gun and (index == 0 or tray.gun.id != Salvage.POOL[index - 1]):
		tray.clear_offer()
	if index == 0:
		return
	if not tray.gun:
		# Restrict the existing animation to the single authoritative draw.
		var excluded := []
		for id: StringName in Salvage.POOL:
			if id != Salvage.POOL[index - 1]:
				excluded.append(WeaponState.new(Kiln.stock(id)))
		tray.draw(excluded)
	tray.elapsed = age / 20.0

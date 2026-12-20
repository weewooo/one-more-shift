extends Node
## Endless co-op only. Display the room's shared supplies without attaching
## solo pickup scripts or collision shapes. Claims come from the host.
const AID := preload("res://assets/models/oms_recovery/aid_cassette.glb")
const LID_HEIGHT := 0.26
var _game: Node
var _items: Array[Node3D] = []
var _signs: Array[Label3D] = []
var _offers: Array[WeaponDef] = [null, null]
var _models: Array[Node3D] = [null, null]
var _prompt: Label
var _partner: RemotePlayer.Body
var _partner_id := &""
var _supply_notice_until := 0
var _message_until := 0

func setup(game: Node) -> void:
	_game = game
	if _items.is_empty():
		_build()
	for i in _items.size():
		var item := _items[i]
		item.hide()
		item.global_position = game.route.loot[i]
		if i < _offers.size():
			_show_offer(i, game.offer(i))
		item.reset_physics_interpolation()
	_prompt.hide()
	_supply_notice_until = 0
	_message_until = 0

## Use the same room offer as the host's pickup rules. A case may change
## from a short SMG to a long rifle without changing its pickup position.
func _show_offer(index: int, weapon: WeaponDef) -> void:
	if _offers[index] == weapon:
		return
	if is_instance_valid(_models[index]):
		_models[index].free()
	_offers[index] = weapon
	_signs[index].text = weapon.display_name.to_upper()
	var model := (EnemySkin.GUNS[weapon.id] as PackedScene).instantiate() as Node3D
	_models[index] = model
	model.basis = Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.FORWARD, PI / 2.0)
	_items[index].add_child(model)
	# Each GLB is authored around its hand grip. Centre the actual visible
	# geometry instead, keeping the lowest surface just above the case lid.
	var bounds := AABB()
	for piece: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not piece.visible or piece.mesh == null:
			continue
		var pose := piece.transform
		var parent := piece.get_parent()
		while parent != _items[index]:
			if parent is Node3D:
				pose = (parent as Node3D).transform * pose
			parent = parent.get_parent()
		var part := pose * piece.get_aabb()
		bounds = part if not bounds.has_volume() else bounds.merge(part)
	model.position = Vector3(-bounds.get_center().x, LID_HEIGHT + 0.003 - bounds.position.y, -bounds.get_center().z)

func _build() -> void:
	var crate := AmmoDrop.CRATE.instantiate()
	var shell := (crate.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	crate.free()
	for i in 4:
		var item := Node3D.new()
		item.name = "Supply%d" % i
		add_child(item)
		_items.append(item)
		var tint := UiStyle.VITAL if i == 2 else UiStyle.ACCENT
		# A solid equipment case supports each rifle. Retain the original
		# crate material and align its lid with the prop, regardless of pivot.
		var chest := MeshInstance3D.new()
		chest.mesh = shell
		var bounds := shell.get_aabb()
		var height := LID_HEIGHT if i < 2 else 0.21
		var size := Vector3(1.05, height, 0.44) if i < 2 else Vector3(0.52, height, 0.32)
		chest.scale = size / bounds.size
		chest.position = Vector3.UP * height * 0.5 - bounds.get_center() * chest.scale
		item.add_child(chest)
		if i == 2:
			var kit := AID.instantiate() as Node3D
			kit.position.y = height
			item.add_child(kit)
		var sign := Label3D.new()
		_signs.append(sign)
		if i >= 2:
			sign.text = "FIRST AID" if i == 2 else "AMMUNITION"
		sign.position.y = 0.64
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.font = UiStyle.hud_font()
		sign.font_size = 48
		sign.outline_size = 10
		sign.modulate = tint
		sign.pixel_size = 0.0026
		sign.visibility_range_end = 10.0
		item.add_child(sign)
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	_prompt = UiStyle.label("", false, 23)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_override("font", UiStyle.hud_font())
	_prompt.add_theme_constant_override("outline_size", 7)
	_prompt.add_theme_color_override("font_outline_color", UiStyle.INK)
	layer.add_child(_prompt)
	_prompt.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_prompt.anchor_top = 0.67
	_prompt.anchor_bottom = 0.67
	_prompt.offset_bottom = 36

func _sync_partner(other: int) -> void:
	if not is_instance_valid(_partner):
		for slot: NetSlot in _game.net.slots.values():
			if slot.is_local:
				continue
			if is_instance_valid(slot.sim):
				_partner = slot.sim.body
			elif is_instance_valid(slot.remote):
				_partner = slot.remote.body
		_partner_id = &""
	if not is_instance_valid(_partner) or not _partner.is_node_ready():
		return
	var gun: WeaponDef = _game.gun(other)
	if _partner_id == gun.id:
		return
	_partner.equip_coop(gun.id)
	if not _partner_id.is_empty():
		_message_until = Time.get_ticks_msec() + 1600
	_partner_id = gun.id

func _physics_process(_dt: float) -> void:
	if not is_instance_valid(_game) or _game.route.is_empty():
		return
	var mine: int = _game.mine
	_sync_partner(1 - mine)
	for i in _items.size():
		_items[i].visible = _game.available(i)
		if _items[i].visible and _supply_notice_until == 0:
			_supply_notice_until = Time.get_ticks_msec() + 2100
	if _game.winner >= 0 or _game.hp[mine] <= 0 or _game.net.tick < _game.ready_at:
		_prompt.hide()
		return
	var choice: int = _game.nearest(mine)
	if choice >= 0:
		_prompt.show()
		_prompt.modulate = UiStyle.VITAL if choice == 2 else UiStyle.ACCENT
		var action: String
		if choice < _offers.size():
			action = "Swap for " + _offers[choice].display_name
		elif choice == 2:
			action = "Heal  +%d HP" % mini(30, _game.HP - _game.hp[mine])
		elif choice == 3:
			action = "Resupply  +%d rounds" % mini(_game.gun(mine).mag_size, _game.MAX_RESERVE - _game.reserve[mine])
		_prompt.text = "[%s]   %s" % [Keybinds.prompt(&"weapon_pickup"), action]
	elif Time.get_ticks_msec() < _message_until:
		_prompt.modulate = UiStyle.TEXT
		_prompt.text = "Partner equipped %s" % _game.gun(1 - mine).display_name
		_prompt.show()
	elif Time.get_ticks_msec() < _supply_notice_until:
		_prompt.modulate = UiStyle.TEXT
		_prompt.text = "Shared supplies near the entrance"
		_prompt.show()
	else:
		_prompt.hide()

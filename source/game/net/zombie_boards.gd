extends Node
## Cooperative Kiln windows. Window indices follow map bake order, never the
## order in which the team buys doors. The host resolves every repair and
## breach. Snapshots contain enough state to recover from a lost board event.
const Barricade := preload("res://game/modes/survival_barricade.gd")
const Wave := preload("res://game/modes/survival_wave.gd")
const WARNING := 4
const LOCKED := 8

var _game: Node
var _shop: Node3D
var _gates: Array[Barricade] = []
var _inside: Array[Vector3] = []
var _annex: Array[int] = []
var _delay: Array[float] = []
var _focus: Array[int] = [-1, -1]
var _working: Array[int] = [-1, -1]
var _last_frame: Array[int] = [-2, -2]
var _last_seq: Array[int] = [-1, -1]
var _paid := 0
var _wave := -1
var _hint: Label
var _remote_hold := 0

func setup(game: Node, room: Node3D) -> void:
	_game = game
	_shop = game.shop.shop
	for entry: Dictionary in room.survival_windows():
		_install(room, entry)
	for entry: Dictionary in _shop.annex_windows():
		_install(_shop, entry)
	if DisplayServer.get_name() == "headless":
		return
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_hint = UiStyle.heading("", 24, UiStyle.TEXT)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint.add_theme_color_override("font_outline_color", Color(0.03, 0.045, 0.05, 0.95))
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.visible = false
	layer.add_child(_hint)
	_hint.set_anchors_preset(Control.PRESET_CENTER)
	_hint.anchor_top = 0.72
	_hint.anchor_bottom = 0.72
	_hint.offset_left = -290
	_hint.offset_right = 290
	_hint.offset_top = -22
	_hint.offset_bottom = 22

func _install(parent: Node3D, entry: Dictionary) -> void:
	var gate := Barricade.new()
	var inside := parent.to_global(entry.inside)
	gate.setup(parent, parent.to_global(entry.outside), inside, float(entry.get("sill", 0.9)))
	_gates.append(gate)
	_inside.append(inside)
	_annex.append(int(entry.get("annex", 0)))
	_delay.append(0.0)

func _available(index: int) -> bool:
	return _annex[index] == 0 or _shop.annex_open(_annex[index])

func _reward() -> int:
	return clampi(Wave.TUNE.repair_cap - _paid, 0, Wave.TUNE.repair_points)

func _warn(index: int) -> void:
	var gate := _gates[index]
	if not gate.warning:
		gate.warn(true)
		Sfx.survival_cue(gate, _inside[index], &"breach")

## Called when the horde reserves a spawn. Multiple inquiries during one
## warning cannot extend it, pay a reward or replay the cue.
func delay_at(spawn: Vector3) -> float:
	if _game.mine != 0:
		return 0.0
	for j in _inside.size():
		if _inside[j].distance_squared_to(spawn) > 0.01 or not _available(j):
			continue
		if _delay[j] > 0.0:
			return _delay[j]
		var gate := _gates[j]
		_delay[j] = gate.locked + Wave.TUNE.window_warning + gate.boards * Wave.TUNE.plank_delay
		if gate.locked <= 0.0:
			_warn(j)
		return _delay[j]
	return 0.0

func _physics_process(dt: float) -> void:
	if not is_instance_valid(_game) or not is_instance_valid(_shop):
		return
	for j in _gates.size():
		var gate := _gates[j]
		if not is_instance_valid(gate):
			continue
		gate.animate(dt)
		if _game.mine != 0 or _delay[j] <= 0.0:
			continue
		_delay[j] = maxf(0.0, _delay[j] - dt)
		if gate.locked <= 0.0 and not gate.warning:
			_warn(j)
		if _delay[j] <= 0.0:
			gate.break_open()
	if _game.mine == 0:
		for i in 2:
			if _last_frame[i] < Engine.get_physics_frames() - 1 or _game.hp[i] <= 0:
				_release(i)
	_update_hint()

func _release(i: int) -> void:
	if _working[i] >= 0:
		_gates[_working[i]].progress = 0.0
	_working[i] = -1
	_focus[i] = -1

## Use the host pose and accepted look angles for both players. The remote
## player's render camera does not exist on a dedicated host.
func _select(i: int, cmd: InputCmd) -> int:
	var player := _game.players[i] as Node3D
	if not cmd.live or not is_instance_valid(player) or _game.hp[i] <= 0 or _game.shop.focused(i):
		return -1
	var eye: Vector3 = player.global_position + Vector3.UP * player.locomotion.eye_height
	var forward := -Basis.from_euler(Vector3(cmd.pitch, cmd.yaw, 0.0)).z
	if not eye.is_finite() or not forward.is_finite():
		return -1
	var best := -1
	var dot := -1.0
	for j in _gates.size():
		var gate := _gates[j]
		if gate.boards == Barricade.ANGLES.size() or gate.locked > 0.0 or gate.warning or _working[1 - i] == j:
			continue
		var point := gate.global_position + Vector3.UP * 0.84 + gate.global_basis.z * 0.12
		var offset := point - eye
		if offset.length_squared() > Wave.TUNE.repair_reach ** 2 or offset.dot(gate.global_basis.z) >= 0.0:
			continue
		var alignment := forward.dot(offset.normalized())
		if alignment < Wave.TUNE.repair_alignment or alignment <= dot or not _available(j):
			continue
		var ray := PhysicsRayQueryParameters3D.create(eye, point, 1)
		if gate.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			dot = alignment
			best = j
	return best

func command(i: int, cmd: InputCmd) -> void:
	if _game.mine != 0 or i < 0 or i >= 2:
		return
	if cmd == null or not cmd.live or _game.hp[i] <= 0:
		_release(i)
		return
	var frame := Engine.get_physics_frames()
	if _last_frame[i] == frame or cmd.seq <= _last_seq[i]:
		return
	_last_frame[i] = frame
	_last_seq[i] = cmd.seq
	if _wave != _game.wave:
		_wave = _game.wave
		_paid = 0
	var j := _select(i, cmd)
	var held := cmd.held(InputCmd.B.PICKUP)
	if j != _working[i] or not held:
		_release(i)
	_focus[i] = j
	if j < 0 or not held:
		return
	_working[i] = j
	if _gates[j].interact(true, true, get_physics_process_delta_time()):
		var amount := _reward()
		_paid += amount
		_game.points[i] += amount
		_release(i)

func _percent(i: int) -> int:
	if _working[i] < 0:
		return 0
	return clampi(roundi(_gates[_working[i]].progress * 100.0 / Wave.TUNE.repair_seconds), 0, 100)

func _update_hint() -> void:
	if _hint == null:
		return
	var i: int = _game.mine
	var j := _focus[i]
	_hint.visible = false
	if j < 0 or _game.hp[i] <= 0 or _game.shop.focused(i):
		return
	var gate := _gates[j]
	if gate.warning or gate.locked > 0.0 or gate.boards >= Barricade.ANGLES.size():
		return
	var percent := _remote_hold if i == 1 else _percent(i)
	var points := "   +%d PTS" % _reward() if _reward() > 0 else ""
	_hint.text = "HOLD %s   REPAIR WINDOW  %d/%d   %d%%%s" % [Keybinds.prompt(&"weapon_pickup"), gate.boards, Barricade.ANGLES.size(), percent, points]
	_hint.visible = true

func _bits(j: int) -> int:
	if j >= _gates.size():
		return 0
	var gate := _gates[j]
	return gate.boards | (WARNING if gate.warning else 0) | (LOCKED if gate.locked > 0.0 else 0)

## One nibble per window, plus the guest's server-selected prompt and the
## team's remaining allowance. Point balances travel with the player state.
func write(w: Wire.Writer) -> void:
	w.u8(_gates.size()).u8(_focus[1] + 1).u8(_percent(1)).u16(_paid)
	for j in range(0, _gates.size(), 2):
		w.u8(_bits(j) | (_bits(j + 1) << 4))

func read(r: Wire.Reader) -> bool:
	var count := r.u8()
	var focus := r.u8() - 1
	var hold := r.u8()
	var paid := r.u16()
	if _game.mine != 1 or count != _gates.size() or focus >= count or hold > 100 or paid > Wave.TUNE.repair_cap:
		return false
	var states := r.bytes((count + 1) >> 1)
	if r.bad:
		return false
	_focus[1] = focus
	_remote_hold = hold
	_paid = paid
	for j in count:
		var flags := (states[j >> 1] >> ((j & 1) * 4)) & 15
		_reconcile(j, flags)
	return true

func _reconcile(j: int, flags: int) -> void:
	var gate := _gates[j]
	var boards := flags & 3
	var warning := (flags & WARNING) != 0
	if gate.boards > boards:
		gate.break_open()
	if gate.boards < boards:
		# A skipped snapshot may span both a breach and a repair. Complete
		# the previous falling animation before restoring each missing pair.
		gate.animate(Wave.TUNE.plank_fall)
		gate.warn(false)
		gate.locked = 0.0
		for k in range(gate.boards, boards):
			gate.interact(true, true, Wave.TUNE.repair_seconds)
	if warning:
		_warn(j)
	elif gate.warning:
		gate.warn(false)
	gate.locked = 0.15 if flags & LOCKED else 0.0

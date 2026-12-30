extends Node3D
## Visual boards on the interior jambs. No physics bodies or extra ray blockers.
## Rotate each half about its nail and let it drop clear of the sill.
const Rules := preload("res://game/modes/survival_rules.gd")
const ANGLES := [-0.085, 0.125, -0.035]
const HALF := 0.605
var boards := ANGLES.size()
var progress := 0.0
var locked := 0.0
var warning := false
var _fall: Array[float] = [0.0, 0.0, 0.0]   ## seconds left of each board's drop
var _parts: Array[Node3D] = []
var _indicator: MeshInstance3D

func setup(room: Node3D, outside: Vector3, inside: Vector3, sill: float) -> void:
	room.add_child(self)
	var normal := (inside - outside).normalized()
	# The vault's ledge is 1.25 m in from the outside start. Lay boards just
	# beyond the 25 cm interior lip, including the two perpendicular side bays.
	global_position = outside + normal * 1.58 + Vector3.UP * sill
	look_at(global_position + normal, Vector3.UP, true)
	var plank := BoxMesh.new()
	plank.size = Vector3(HALF * 2.0, 0.225, 0.069)
	plank.material = ChunkMats.get_mat(&"wood")
	var art: Mesh = null
	if ResourceLoader.exists("res://assets/models/oms_zombie/window_plank.glb"):
		var source := (load("res://assets/models/oms_zombie/window_plank.glb") as PackedScene).instantiate()
		for found: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
			art = found.mesh
		source.free()
	var stud := BoxMesh.new()
	stud.size = Vector3(0.064, 0.072, 0.028)
	stud.material = ChunkMats.get_mat(&"steel_light")
	for i in ANGLES.size():
		for side in [-1, 1]:
			var pivot := Node3D.new()
			add_child(pivot)
			_parts.append(pivot)
			_set_pose(i, side, pivot, 0.0)
			_prop(pivot, art if art != null else plank, Vector3(-side * HALF, 0, 0))
			_prop(pivot, stud, Vector3(-side * 0.075, 0, 0.04))
	var lamp := BoxMesh.new()
	lamp.size = Vector3(0.22, 0.085, 0.05)
	lamp.material = ChunkMats.get_mat(&"lamp_red")
	_indicator = _prop(self, lamp, Vector3(0, 2.38, 0.05))
	_indicator.visible = false

func _prop(parent: Node3D, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

func _set_pose(i: int, side: int, pivot: Node3D, fall: float) -> void:
	var angle: float = ANGLES[i]
	var edge := float(side) * HALF * 2.0
	var drop := 2.4 * fall * fall
	pivot.position = Vector3(edge * cos(angle), 0.32 + i * 0.7 + edge * sin(angle) - drop, fall * 0.85)
	pivot.rotation = Vector3(0.7 * fall, side * fall * 0.88, angle + side * fall * 1.65)

func warn(active: bool) -> void:
	warning = active
	_indicator.visible = active
	if active:
		progress = 0.0


func break_open() -> void:
	warn(false)
	locked = Rules.TUNE.window_reset
	if boards <= 0:
		return
	for i in boards:
		_fall[i] = Rules.TUNE.plank_fall * (1.0 + i * 0.12)
	boards = 0
	Sfx.play_at(self, global_position + Vector3.UP, &"impact_wood", &"panel_rattle", 0.12)

## One board, torn off by the zombie standing outside.
func tear() -> void:
	if boards <= 0:
		return
	boards -= 1
	_fall[boards] = Rules.TUNE.plank_fall
	Sfx.play_at(self, global_position + Vector3.UP, &"impact_wood", &"panel_rattle", 0.12)

## One board back in place.
func mend(audible := true) -> void:
	if boards >= ANGLES.size():
		return
	_fall[boards] = 0.0
	for j in 2:
		var pivot := _parts[2 * boards + j]
		_set_pose(boards, j * 2 - 1, pivot, 0.0)
		pivot.visible = true
	boards += 1
	if audible:
		Sfx.play_at(self, global_position + Vector3.UP, &"board_mend", &"impact_wood", 0.04, -3.0)

func restore() -> void:
	while boards < ANGLES.size():
		mend(false)

func animate(dt: float) -> void:
	if locked <= 0.0 and _fall.max() <= 0.0:
		return
	locked = maxf(0.0, locked - dt)
	for i in ANGLES.size():
		if _fall[i] <= 0.0:
			continue
		_fall[i] = maxf(0.0, _fall[i] - dt)
		var t := clampf(1.0 - _fall[i] / Rules.TUNE.plank_fall, 0.0, 1.0)
		for j in 2:
			var part := _parts[2 * i + j]
			part.visible = t < 1.0
			_set_pose(i, j * 2 - 1, part, t)

func aim(camera: Camera3D) -> float:
	if boards == ANGLES.size() or warning or locked > 0.0:
		return -1.0
	var point := global_position + Vector3.UP * 0.84 + global_basis.z * 0.12
	var offset := point - camera.global_position
	if offset.length() > Rules.TUNE.repair_reach or offset.dot(global_basis.z) >= 0.0:
		return -1.0
	var alignment := -camera.global_basis.z.dot(offset.normalized())
	if alignment < Rules.TUNE.repair_alignment:
		return -1.0
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, point, 1)
	return alignment if get_world_3d().direct_space_state.intersect_ray(ray).is_empty() else -1.0

## Returns one completion, never more than one board per input step.
func work(held: bool, dt: float) -> bool:
	if not held or warning or locked > 0.0 or boards >= ANGLES.size():
		progress = 0.0
		return false
	progress += dt
	if progress < Rules.TUNE.repair_seconds:
		return false
	progress = 0.0
	boards += 1
	return true

func interact(selected: bool, held: bool, dt: float) -> bool:
	var done := work(selected and held, dt)
	if done:
		for j in 2:
			var pivot := _parts[2 * (boards - 1) + j]
			_set_pose(boards - 1, j * 2 - 1, pivot, 0.0)
			pivot.visible = true
		Sfx.play_at(self, global_position + Vector3.UP, &"board_mend", &"impact_wood", 0.04, -3.0)
	return done

extends "res://tests/sw_arsenal.gd"
## 2560 x 1440 at fixed 60 FPS. Compare the imported sight and the open replacement in one scene.
const OUT := "res://docs/reports/SWARM/arsenal"
var stage := "before"

class Board extends StaticBody3D:
	var hits := 0

	func apply_hit(_damage: float, _info: Dictionary) -> void:
		hits += 1

func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame

func _panel(board: Board, size: Vector3, pos: Vector3, tone: Color, ring := false) -> void:
	var mi := MeshInstance3D.new()
	if ring:
		var disc := CylinderMesh.new()
		disc.top_radius = size.x
		disc.bottom_radius = size.x
		disc.height = size.z
		disc.radial_segments = 64
		mi.mesh = disc
		mi.rotation.x = PI * 0.5
	else:
		var box := BoxMesh.new()
		box.size = size
		mi.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tone
	mat.roughness = 0.9
	mi.material_override = mat
	mi.position = pos
	board.add_child(mi)

func _board(arena: EnemyArena) -> Board:
	var board := Board.new()
	board.name = "OpticTarget"
	board.collision_layer = 1
	board.collision_mask = 0
	var body := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.34, 1.58, 0.04)
	body.shape = shape
	board.add_child(body)
	var dark := Color("23333a")
	var light := Color("d7d9c8")
	_panel(board, shape.size, Vector3.ZERO, dark)
	_panel(board, Vector3(1.24, 1.48, 0.004), Vector3(0,0,0.022), light)
	for side in [-1, 1]:
		_panel(board, Vector3(0.055, 1.05, 0.055), Vector3(side * 0.43, -1.25, 0.0), dark)
	for i in 6:
		_panel(board, Vector3(0.48 - i * 0.076, 0, 0.001), Vector3(0, 0, 0.025 + i * 0.001),
				dark if i % 2 == 0 else light, true)
	arena.add_child(board)
	return board

## Keep the current gun and gloves. Recreate only the earlier imported optic, hidden glass, rear notch,
## blade and sight point. No historical game code is shipped or switched on in the game itself.
func _legacy(v: RevolverView) -> void:
	var original := preload("res://assets/models/weapons/revolver.glb").instantiate()
	var sight := original.find_child("RedDotSight", true, false) as Node3D
	var mark := original.find_child("SightPoint_RedDot", true, false) as Node3D
	v._collimator = null
	v._inst.find_child("RedDotSight", true, false).free()
	# Detach imported ownership before moving the legacy sight into this comparison scene.
	for child in sight.get_children():
		child.owner = null
	sight.owner = null
	sight.get_parent().remove_child(sight)
	v._inst.add_child(sight)
	v._sight_node.position = mark.position
	original.free()
	var mats: Array[ShaderMaterial] = []
	ViewMaterials.convert_tree(sight, mats)
	var reticle := sight.find_child("RedDotReticle", true, false) as MeshInstance3D
	var dot := ViewMaterials.solid(Color("ff1008"), 0.0, 0.7, true)
	reticle.material_override = dot
	mats.append(dot)
	v._mats.append_array(mats)
	v._gun_mats.append_array(mats)
	v._apply_fov()
	(sight.find_child("RedDotLens", true, false) as Node3D).visible = false
	for name_ in ["Rib", "RearSight"]:
		(v._inst.find_child(name_, true, false) as Node3D).visible = true

func _capture(label: String, expect_dot: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	var file := "%s/optic_%s_%s.jpg" % [OUT, stage, label]
	_check(frame.get_size() == Vector2i(2560, 1440) and frame.save_jpg(file, 0.98) == OK, file)
	if not expect_dot:
		return
	var mid := frame.get_size() / 2
	var sum := Vector2.ZERO
	var count := 0
	for y in range(-10, 11):
		for x in range(-10, 11):
			var c := frame.get_pixel(mid.x + x, mid.y + y)
			if c.r > 0.58 and c.r > c.g * 1.45 and c.r > c.b * 1.35:
				sum += Vector2(x + 0.5, y + 0.5)
				count += 1
	var offset := sum.length() / count if count > 0 else INF
	print("REFLEX ", stage, " ", label, " red pixels=", count, " offset px=", snappedf(offset, 0.01))
	if stage == "after":
		_check(count >= 8 and count < 90 and offset < 1.25, "%s red dot size or centring" % label)

func _fire_at(h: WeaponHolder, board: Board, dist: float, label: String, fov := 90.0, vm := 70.0) -> void:
	var cam := h.rig.camera
	GameSettings.set_value(&"fov", fov, false)
	GameSettings.set_value(&"viewmodel_fov", vm, false)
	board.global_transform = cam.global_transform.translated_local(Vector3.FORWARD * (dist + 0.02))
	await _frames(55)
	var red := h.view.optic == &"red_dot"
	var ray := -cam.global_basis.z
	if stage == "after" and red:
		var dot := h.view._collimator
		_check(dot != null and dot.is_visible_in_tree(), "%s hidden dot" % label)
		var aim := cam.to_local(dot.global_position)
		_check(Vector2(aim.x, aim.y).length() < 0.0001, "%s collimator off axis" % label)
		for name_ in ["Rib", "RearSight", "FrontInsert"]:
			_check(not (h.view.model.find_child(name_, true, false) as Node3D).is_visible_in_tree(), "%s occluding %s" % [label, name_])
	await _capture(label, red)
	var hits := board.hits
	_fire(true)
	_fire(false)
	var hit: Dictionary = h.last_shot.get("hit", {})
	_check(board.hits == hits + 1 and hit.get("collider") == board, "%s missed target" % label)
	if not hit.is_empty():
		var path: Vector3 = hit["position"] - h.last_shot["origin"]
		var angle := rad_to_deg(ray.angle_to(path))
		print("REFLEX ", stage, " ", label, " distance=", snappedf(path.length(), 0.001), " angle=", angle, " FOV=", fov, "/", vm)
		_check(absf(path.length() - dist) < 0.03 and angle < 0.1, "%s distance or angle" % label)
	await _frames(36)

func _pass(legacy: bool) -> void:
	stage = "before" if legacy else "after"
	seed(72)
	Loadout.reset(false)
	_check(Loadout.optic_of(&"revolver") == &"red_dot", "fresh default")
	var arena := preload("res://game/world/enemy_arena.tscn").instantiate() as EnemyArena
	arena.spawn_on_start = false
	arena.build_hazards = false
	add_child(arena)
	var h := (arena.get_node("Player") as Player).weapon_holder
	h.rig.yaw = -PI / 2
	h.rig.pitch = 0.0
	if legacy:
		_legacy(h.view)
	var board := _board(arena)
	await _frames(30)
	board.global_transform = h.rig.camera.global_transform.translated_local(Vector3.FORWARD * 10.02)
	await _frames(12)
	await _capture("hip", false)
	Input.action_press("ads")
	await _fire_at(h, board, 10.0, "ads10")
	await _fire_at(h, board, 25.0, "ads25")
	if not legacy:
		await _fire_at(h, board, 10.0, "narrow", 60.0, 40.0)
		await _fire_at(h, board, 25.0, "wide", 120.0, 100.0)
		h.view.set_optic(&"iron")
		_check(not (h.view.model.find_child("RedDotSight", true, false) as Node3D).visible, "iron retained reflex")
		await _fire_at(h, board, 10.0, "iron")
	Input.action_release("ads")
	arena.queue_free()
	await _frames(3)

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	GameSettings.set_value(&"aim_assist", false, false)
	GameSettings.set_value(&"fov", 90.0, false)
	GameSettings.set_value(&"viewmodel_fov", 70.0, false)
	await _pass(true)
	await _pass(false)
	for problem in failures:
		printerr("REFLEX FAIL ", problem)
	if failures.is_empty():
		print("SW REFLEX PASSED")
	AudioDirector.quit_game(int(not failures.is_empty()))

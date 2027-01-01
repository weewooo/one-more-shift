extends Node
## A real gun in the running Arena beside a prop: one row of single rounds across it, seen from cover, then every impact marked.
##   .\tools\bg.ps1 res://tests/qa_solid_game.tscn --resolution 1280x720 --fixed-fps 60 '--' --fx-nowarm --room=<id> --prop=x,y,z --from=x,y,z --out=./solid/x [--old]
## The view goes from `from` over `prop`. --wide=2.4 metres swept at the prop, --rows=3 heights, --rise=0.35 metres between them, --shots=24.
## Red ball: the bullet stopped there and nothing is drawn within 3 cm. Green: it is on the picture. --old: rays of 0.4.3.

const Survey := preload("res://tests/qa_solid.gd")
const Hand := preload("res://tests/qa_hits_game.gd").Hand

func _arg(key: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.substr(key.length() + 3)
	return fallback

func _v(text: String) -> Vector3:
	var p := text.split_floats(",")
	return Vector3(p[0], p[1], p[2])

func _ready() -> void:
	OS.add_logger(preload("res://tests/log_guard.gd").new())
	var out := _arg("out", "user://qa/solid/shot")
	var old := OS.get_cmdline_user_args().has("--old")
	var id := StringName(_arg("room", "warehouse_hall"))
	var seed_ := 1
	while ArenaRun.pick_room(ChunkLibrary.all(), seed_, 1).id != id:
		seed_ += 1
		if seed_ > 5000:
			printerr("SCRIPT ERROR: the Arena never uses " + id)
			get_tree().quit(1)
			return
	Loadout.set_slots(&"assault_rifle", &"pistol")
	ArenaRun.begin(get_tree(), seed_)
	var arena := preload("res://game/world/enemy_arena.tscn").instantiate() as EnemyArena
	add_child(arena)
	var run: ArenaRun = arena.rogue
	while run.room_id != id:
		await get_tree().physics_frame
	run.set_physics_process(false)              # nobody comes, the room stays as it is
	for i in 30:
		await get_tree().physics_frame
	get_tree().call_group(&"enemy", &"queue_free")
	var room: Node3D = run._room_node
	var player := arena.get_node("Player") as Player
	var hand := Hand.new()
	hand.drives_look = true
	player.input = hand
	if old:
		for body: Node in room.find_children("*", "PhysicsBody3D", true, false):
			if body.has_meta(BulletRay.PICTURE):
				body.remove_meta(BulletRay.PICTURE)
	var faces := TriangleMesh.new()
	faces.create_from_faces(Survey.drawn(room))
	var prop := _v(_arg("prop", "0,1,0"))
	player.global_position = _v(_arg("from", "0,0,5"))
	player.reset_physics_interpolation()
	var wide := float(_arg("wide", "2.4"))
	var shots := int(_arg("shots", "24"))
	var rows := int(_arg("rows", "3"))
	var gun := player.weapon_holder
	var marks: Array = []
	var air := 0
	for i in 60:
		_look(player, hand, prop)
		await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out + "_clear.jpg", 0.92)
	for row in rows:
		for i in shots:
			var eye := player.camera_rig.camera.global_position
			var side := (prop - eye).cross(Vector3.UP).normalized()
			var goal := prop + side * wide * ((i + 0.5) / shots - 0.5) + Vector3.UP * (row - (rows - 1) * 0.5) * float(_arg("rise", "0.35"))
			for k in 4:
				_look(player, hand, goal)
				await get_tree().physics_frame
			await get_tree().process_frame
			gun.state().mag = 30
			gun.bloom = 0.0
			gun.burst = 0
			gun._shoot(gun.state().def)
			var hit: Dictionary = gun.last_shot.hit
			if hit.is_empty():
				continue
			var from: Vector3 = gun.last_shot.origin
			var way: Vector3 = (hit.position - from).normalized()
			var near := false
			for k in 9:
				var off := side.rotated(way, TAU * k / 8.0) * (Survey.TOL if k < 8 else 0.0)
				near = near or not faces.intersect_segment(hit.position + off - way * 0.06, hit.position + off + way * 0.06).is_empty()
			air += int(not near)
			marks.append([hit.position, near])
			for k in 5:
				await get_tree().physics_frame
	print("SOLID GAME %s %s: %d rounds, %d stopped somewhere, %d of them in the air" % [id, "old" if old else "now", rows * shots, marks.size(), air])
	for m: Array in marks:
		var ball := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.022
		s.height = 0.044
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.2, 1, 0.3) if m[1] else Color(1, 0.1, 0.1)
		mat.disable_fog = true
		s.material = mat
		ball.mesh = s
		add_child(ball)
		ball.global_position = m[0]
	for i in 90:
		_look(player, hand, prop)
		await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out + ".jpg", 0.92)
	# The same from the side, where a stop in the air is plain to see.
	var cam := Camera3D.new()
	add_child(cam)
	var away := player.global_position - prop
	away.y = 0
	cam.global_position = prop + away.normalized().rotated(Vector3.UP, 1.1) * 2.6 + Vector3.UP * 1.0
	cam.look_at(prop)
	cam.fov = 60
	cam.current = true
	for i in 30:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out + "_side.jpg", 0.92)
	print("SOLID GAME DONE")
	get_node("/root/AudioDirector").quit_game(0)

func _look(player: Player, hand: Hand, at: Vector3) -> void:
	var to := at - player.camera_rig.camera.global_position
	hand.yaw = atan2(-to.x, -to.z)
	hand.pitch = asin(to.normalized().y)
	player.camera_rig.yaw = hand.yaw
	player.camera_rig.pitch = hand.pitch

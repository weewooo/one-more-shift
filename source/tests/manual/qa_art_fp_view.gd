extends Node
## Debug viewer: side view of a weapon with the magazine carved out (magenta) and pulled down. args: id out.png
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var inst := RevolverView.weapon_model(StringName(a[0]))
	add_child(inst)
	var gm: Array[ShaderMaterial] = []
	ViewMaterials.convert_tree(inst, gm)
	var anim := MagAnim.new(inst, 0.1)
	_report(inst)
	if anim.mag != null:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1, 0, 1)
		anim.mag.material_override = m
		anim.mag.position = Vector3(0, -0.12, 0)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.3,0.3,0.35)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_energy = 0.8
	add_child(env)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 30, 0); add_child(l)
	var cam := Camera3D.new(); add_child(cam)
	cam.position = Vector3(0.7, 0.0, -0.1)
	cam.look_at(Vector3(0, 0.0, -0.1)); cam.fov = 40
	for i in 5: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a[1])
	get_tree().quit()

func _report(inst: Node3D) -> void:
	var mi := inst.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var arr := mi.mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var rows := {}
	for t in idx.size() / 3:
		var c := (vs[idx[t*3]] + vs[idx[t*3+1]] + vs[idx[t*3+2]]) / 3.0
		if c.z < -0.1 and c.z > -0.27 and absf(c.x) < 0.03 and c.y < 0.08 and c.y > -0.12:
			var k := int(floor(c.y / 0.01))
			if not rows.has(k): rows[k] = [0, AABB(c, Vector3.ZERO)]
			rows[k][0] += 1
			rows[k][1] = rows[k][1].expand(c)
	var keys := rows.keys(); keys.sort()
	for k in keys: print("ROW y", k * 0.01, " n", rows[k][0], " ", rows[k][1])

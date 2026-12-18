extends RefCounted
## GP-2.4 viewmodel light rig: tuning math (dark room never glows, backlight boosts, ambient clamps) and the layer
## contract (rig lights reach only the viewmodel layer; viewmodel meshes sit only there, so world geometry gets no rig light).

func run() -> Array:
	var f: Array = []
	var t := load("res://game/data/weapons/viewmodel_light.tres") as ViewmodelLightTuning
	if t == null:
		return ["tuning resource missing"]
	# dark room: clamped to the minimum scale, no runaway
	if absf(t.rig_scale(0.0, 0.0) - t.scale_min) > 1e-5:
		f.append("dark room scale %f != min %f" % [t.rig_scale(0.0, 0.0), t.scale_min])
	if t.rig_scale(100.0, 0.0) > t.scale_max + 1e-5:
		f.append("bright room scale exceeds max")
	if t.rig_scale(t.local_ref, 1.0) <= t.rig_scale(t.local_ref, 0.0):
		f.append("backlight does not raise the rig")
	if t.floor_for(1.0) <= t.floor_for(0.0):
		f.append("backlight does not raise the minimum fill")
	var a0 := t.ambient(0.0, Color.WHITE)
	var a9 := t.ambient(99.0, Color(1.0, 0.6, 0.3))
	if a0.get_luminance() < t.ambient_min * 0.9:
		f.append("ambient below floor in the dark")
	if maxf(a9.r, maxf(a9.g, a9.b)) > t.ambient_max * 2.5:
		f.append("ambient not clamped")
	if not (a9.r > a9.b):
		f.append("warm tint lost")
	# layer contract
	var mask := t.mask()
	if mask == 0 or (mask & 1) != 0:
		f.append("viewmodel layer must not include world layer 1")
	var rig := ViewmodelLight.new()
	for l in [rig.key, rig.fill, rig.rim]:
		if (l as Light3D).light_cull_mask != mask:
			f.append("rig light reaches layers %d" % (l as Light3D).light_cull_mask)
		if (l as Light3D).shadow_enabled:
			f.append("rig light casts shadows")
	rig.free()
	# (arm lofts set the same layer; first_person_arms needs autoloads, so the imported-model path is checked here)
	var piece := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.material = StandardMaterial3D.new()
	piece.mesh = box
	var mats: Array[ShaderMaterial] = []
	ViewMaterials.convert_tree(piece, mats)
	if piece.layers != mask or mats.size() != 1:
		f.append("converted weapon mesh not on the viewmodel layer")
	piece.free()
	# registry: materials receive the pushed ambient
	var m := ViewMaterials.solid(Color.GRAY)
	ViewMaterials.set_lighting(Color(0.1, 0.2, 0.3), 0.05)
	var v: Vector3 = m.get_shader_parameter(&"vm_ambient")
	if not v.is_equal_approx(Vector3(0.1, 0.2, 0.3)) or not is_equal_approx(float(m.get_shader_parameter(&"vm_fill")), 0.05):
		f.append("set_lighting did not reach a registered material")
	return f

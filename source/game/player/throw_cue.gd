extends RefCounted
## The sign for a throw or kick into a hazard: ring and words. Built here so that the warm-up (ItemWarm) can draw it once before a
## fight. The first one used to stop the picture for 77 ms.

static func label() -> Label3D:
	var cue := Label3D.new()
	cue.name = "ThrowHint"
	cue.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	cue.modulate = Color("ffc464")
	cue.outline_modulate = Color("14191e")
	cue.font_size = 34
	cue.outline_size = 9
	cue.pixel_size = 0.003
	cue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return cue

static var _torus: TorusMesh        ## kept, or the engine would forget its shader

static func ring() -> MeshInstance3D:
	if _torus == null:
		_torus = TorusMesh.new()
		_torus.inner_radius = 0.33
		_torus.outer_radius = 0.36
		_torus.rings = 40
		_torus.ring_segments = 4
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 0.72, 0.3, 0.75)
		_torus.material = mat
	var out := MeshInstance3D.new()
	out.name = "ThrowRing"
	out.mesh = _torus
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out

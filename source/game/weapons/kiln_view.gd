extends RefCounted
## Survival receivers reuse the established grip and reload rigs. Keep them out
## of the normal workbench model catalogue and never mutate shared GLB materials.
const AttachmentVisuals := preload("res://game/weapons/attachment_visuals.gd")
const RIG := {&"kiln_arc": &"ar", &"kiln_scatter": &"pump"}
const PATH := {
	&"kiln_arc": "res://assets/models/oms_kiln/kiln_arc.glb",
	&"kiln_scatter": "res://assets/models/oms_kiln/kiln_scatter.glb",
}
const ARC := Color("40fadd")
const FIRE := Color("ff8124")
const CHARGED := Color("579bff")
const MAXED := Color("ea67ff")

## Barrel radius at the tip of the guns from guns.py, metres. The sawn-off gets one ring per barrel.
const TIP := {&"pistol": 0.0088, &"midge": 0.0092, &"splitter": 0.0142, &"ridgeback": 0.0112, &"tacker": 0.025}

var shell: Node3D

func fit(view: Node3D, inst: Node3D, id: StringName, rig: StringName, tier: int,
		mats: Array[ShaderMaterial], flash: ShaderMaterial, light: OmniLight3D) -> void:
	var color := FIRE if id == &"kiln_scatter" else ARC
	if tier > 0:
		color = CHARGED if tier == 1 else MAXED
		var muzzle := inst.find_child("Muzzle", true, false) as Node3D
		if muzzle:
			_bands(muzzle, id, rig, tier, color, mats)
	flash.set_shader_parameter(&"charge_color", color)
	light.light_color = color
	if not RIG.has(id):
		return
	var surface := inst.find_child("Coil" if id == &"kiln_arc" else "Vents", true, false) as MeshInstance3D
	if surface:
		for i in surface.mesh.get_surface_count():
			var paint := surface.get_surface_override_material(i) as ShaderMaterial
			if paint:
				paint.set_shader_parameter(&"albedo", color)
				paint.set_shader_parameter(&"emission_color", color)
				paint.set_shader_parameter(&"emission_energy", 1.15 + tier * 0.48)
	if id == &"kiln_scatter":
		shell = Node3D.new()
		shell.name = "FurnaceShell"
		view.add_child(shell)
		_case_part(0.0092, 0.049, -0.006, Color("bc3216"), 0.05, mats)
		_case_part(0.0098, 0.012, 0.0245, Color("dba15a"), 0.8, mats)
		shell.hide()

## One band per upgrade. The vented pump has only 18 mm between bore and
## sight line, so leave a gap around twelve o'clock on the collar.
func _bands(muzzle: Node3D, id: StringName, rig: StringName, tier: int, color: Color, mats: Array[ShaderMaterial]) -> void:
	var radius := 0.0185
	if id == &"kiln_arc":
		radius = 0.042
	elif id == &"kiln_scatter":
		radius = 0.014
	elif TIP.has(id):
		radius = TIP[id]
	elif AttachmentVisuals.TIP.has(rig):
		var tip: Vector4 = AttachmentVisuals.TIP[rig]
		radius = tip.x * 0.001
	var strip := ViewMaterials.solid(color, 0.22, 0.32, true)
	strip.set_shader_parameter(&"emission_energy", 1.9)
	mats.append(strip)
	# The P9 slide hides the barrel from behind while in battery. Repeat the
	# band count on its moving shoulders, below the front sight and clear of the notch.
	if rig == &"pistol":
		var own := id == &"midge"   # its knob moves, the shroud under the stripes does not
		var slide := muzzle.get_parent().find_child("Frame" if own else "Slide", true, false) as Node3D
		if slide:
			var pad := BoxMesh.new()
			pad.size = Vector3(0.007, 0.0016, 0.0038)
			for k in tier:
				for side: float in [-1, 1]:
					var stripe := MeshInstance3D.new()
					stripe.mesh = pad
					_attach(slide, stripe, strip)
					stripe.transform = slide.transform.affine_inverse() * Transform3D(Basis.IDENTITY, Vector3(side * 0.0068, 0.0646 if own else 0.0676, -0.134 + k * 0.008))
	if id == &"splitter":
		for side: float in [-1, 1]:
			_ring(muzzle, id, rig, tier, radius, strip).position = muzzle.basis.inverse() * Vector3(side * 0.0126, 0, 0)
	else:
		_ring(muzzle, id, rig, tier, radius, strip)

func _ring(muzzle: Node3D, id: StringName, rig: StringName, tier: int, radius: float, strip: ShaderMaterial) -> MeshInstance3D:
	var band := SurfaceTool.new()
	band.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gap := 0.86 if rig == &"pump" else 0.0
	for k in tier:
		var z := (0.012 + k * 0.012) if id == &"kiln_arc" else (0.003 + k * 0.007)
		for j in 24:
			var a := lerpf(gap, TAU - gap, j / 24.0)
			var b := lerpf(gap, TAU - gap, (j + 1) / 24.0)
			var u := Vector3(sin(a), cos(a), 0.0)
			var v := Vector3(sin(b), cos(b), 0.0)
			var outer := radius + 0.002
			var inner := 0.024 if id == &"kiln_arc" else radius * 0.78
			var front := Vector3.BACK * (z - 0.0022)
			var back := Vector3.BACK * (z + 0.0022)
			_quad(band, u * outer + front, v * outer + front, v * outer + back, u * outer + back)
			_quad(band, u * outer + back, v * outer + back, v * inner + back, u * inner + back)
			_quad(band, v * outer + front, u * outer + front, u * inner + front, v * inner + front)
	band.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "OverclockBands"
	mi.mesh = band.commit()
	_attach(muzzle, mi, strip)
	mi.basis = muzzle.basis.inverse()
	return mi

static func _quad(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for point: Vector3 in [a, b, c, a, c, d]:
		mesh.add_vertex(point)

static func _attach(parent: Node3D, mesh: MeshInstance3D, paint: ShaderMaterial) -> void:
	mesh.material_override = paint
	mesh.layers = ViewMaterials.LAYER
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.extra_cull_margin = 4.0
	parent.add_child(mesh)

func _case_part(radius: float, length: float, z: float, color: Color, metal: float, mats: Array[ShaderMaterial]) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = length
	cylinder.radial_segments = 12
	var piece := MeshInstance3D.new()
	piece.mesh = cylinder
	piece.rotation.x = PI * 0.5
	piece.position.z = z
	var paint := ViewMaterials.solid(color, metal, 0.42)
	mats.append(paint)
	_attach(shell, piece, paint)

## Reuse one shell for every scheduled insert, including partial and extended
## tubes. Fetch follows the actual glove. Final seating follows the receiver.
func feed(t: float, plan: Array[float], hand: Node3D, model: Node3D) -> void:
	if shell == null:
		return
	shell.hide()
	if t < 0.0:
		return
	for i in range(1, plan.size() - 1):
		var remaining := plan[i] - t
		if remaining < 0.0 or remaining > minf(0.22, (plan[i] - plan[i - 1]) * 0.86):
			continue
		var seat := 1.0 - smoothstep(0.0, 0.06, remaining)
		var palm := hand.position + Vector3(0.017, 0.028, -0.02)
		shell.position = palm.lerp(model.transform * Vector3(0, -0.014, -0.104), seat)
		shell.rotation = Vector3(0.16, -0.24, 0.0) * (1.0 - seat)
		shell.show()
		return

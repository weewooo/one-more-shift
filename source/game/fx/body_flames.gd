extends MultiMeshInstance3D
## A handful of large drawn flames on the limbs of a burning body, one draw call. They stay upright whatever he does.
## Bone, size (m), height above it, metres in front of it. Face and gun stay clear.
const SPOTS := [["Spine2", 0.62, 0.05, 0.0], ["Head", 0.42, 0.05, -0.05], ["LeftArm", 0.44, 0.0, 0.17], ["RightArm", 0.46, 0.0, 0.0], ["LeftForeArm", 0.34, 0.0, 0.10],
	["RightForeArm", 0.36, 0.0, 0.10], ["Hips", 0.46, -0.05, 0.24], ["LeftUpLeg", 0.38, -0.1, 0.0], ["RightUpLeg", 0.36, -0.15, 0.19], ["Spine", 0.50, 0.0, 0.0], ["LeftLeg", 0.32, -0.05, 0.15]]
const HIPS := 6                       ## place in SPOTS
const MAX_LIGHTS := 2
static var _mesh: QuadMesh
static var _lights := 0
var actor: Rifleman
var strength := 1.0
var _light: OmniLight3D
var _age := 0.0
var _was := PackedVector3Array()
var _bones := PackedInt32Array()
var _buffer := PackedFloat32Array()   ## per flame: 3 rows of the transform, then the custom data
var _limbs: Array[PhysicalBone3D] = []
var _seen := true

static func flame() -> QuadMesh:
	if _mesh == null:
		var mat := ShaderMaterial.new()
		mat.shader = load("res://game/fx/painted_flame.gdshader")
		_mesh = QuadMesh.new()
		_mesh.size = Vector2(0.72, 1.0)
		_mesh.center_offset = Vector3(0, 0.42, 0)
		_mesh.material = mat
	return _mesh

static func sheet(count: int) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	m.mesh = flame()
	m.instance_count = count
	return m

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	multimesh = sheet(SPOTS.size())
	for spot: Array in SPOTS:
		_bones.append(actor.skeleton.find_bone(EnemyRig.P + spot[0]))
		_limbs.append(actor.physical.by_name.get(spot[0]) as PhysicalBone3D)
	_was.resize(SPOTS.size())
	_buffer.resize(SPOTS.size() * 16)
	if _lights < MAX_LIGHTS and "lights" not in FxPools.skip:
		_lights += 1
		_light = OmniLight3D.new()
		_light.light_color = Color("ff9a3c")
		_light.omni_range = 4.5
		_light.shadow_enabled = false
		add_child(_light)

func _exit_tree() -> void:
	if _light != null:
		_lights -= 1
		_light = null

func _process(dt: float) -> void:
	if not is_instance_valid(actor) or not actor.is_inside_tree():
		return
	_age += dt
	var grow := strength * smoothstep(0.0, 0.18, _age)
	var middle := actor.aim_point()
	var loose := actor.physical.simulating or actor.is_dead()
	if loose and is_instance_valid(_limbs[HIPS]):
		middle = _limbs[HIPS].global_position
	custom_aabb = AABB(middle - Vector3.ONE * 2.5, Vector3.ONE * 5.0)
	if _in_view(middle):
		_place(dt, grow, loose)
	if _light != null:
		_light.global_position = middle + Vector3.UP * 0.2
		_light.light_energy = 1.6 * grow * (0.9 + 0.1 * sin(_age * 17.0))

func _in_view(at: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	var now := cam == null or (at - cam.global_position).dot(-cam.global_basis.z) > -3.0
	if now and not _seen:
		_was.fill(Vector3.INF)       # the limbs are somewhere else by now: no swing out of the old place
	_seen = now
	return now

## All flames go to the graphics card in one piece: forty burning bodies have more than four hundred of them.
func _place(dt: float, grow: float, loose: bool) -> void:
	var sk := actor.skeleton
	var body := sk.global_transform
	var first := _age <= dt * 1.5
	var inv := 1.0 / maxf(dt, 0.001)
	var out := _buffer
	for i in SPOTS.size():
		var at := Vector3.ZERO
		var limb: PhysicalBone3D = _limbs[i] if loose else null
		if is_instance_valid(limb):
			at = limb.global_position
		elif _bones[i] >= 0:
			at = body * sk.get_bone_global_pose(_bones[i]).origin
		var pace := Vector3.ZERO if first or not _was[i].is_finite() else ((at - _was[i]) * inv).limit_length(4.0)
		var lean := clampf(-pace.x * 0.12, -0.6, 0.6)
		_was[i] = at
		var spot: Array = SPOTS[i]
		var size: float = spot[1]
		var k := i * 16
		out[k] = size
		out[k + 3] = at.x - pace.x * 0.02
		out[k + 5] = size * 1.35
		out[k + 7] = at.y + float(spot[2]) - pace.y * 0.02
		out[k + 10] = size
		out[k + 11] = at.z - pace.z * 0.02
		out[k + 12] = i * 0.37
		out[k + 13] = grow
		out[k + 14] = lean
		out[k + 15] = spot[3]
	multimesh.buffer = out

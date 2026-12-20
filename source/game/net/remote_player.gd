class_name RemotePlayer
extends Node3D
## Presentation of another player on a client: a node that follows an InterpBuffer filled from host snapshots.
##
## DEBUG PLACEHOLDER BODY: the capsule and the nose box below are not art. They only make a remote player visible and show
## which way it faces. The real third-person body (mercenary rig, skin kit, hitboxes) arrives with MP-9; replace
## `make_body()` then and keep the rest.

const INTERP_DELAY := 2.5 / 30.0   ## 2.5 snapshot intervals behind the newest data
const PALETTE: Array[Color] = [Color(0.2, 0.6, 1.0), Color(1.0, 0.55, 0.15), Color(0.3, 0.9, 0.4), Color(0.9, 0.3, 0.8)]

var net_id := 0
var buf := InterpBuffer.new()
var last: Dictionary = {}       ## last applied sample (pos, vel, yaw, pitch, flags)
var body: Node3D

static func color_for(id: int) -> Color:
	return PALETTE[id % PALETTE.size()]

## Debug capsule (1.8 m x 0.35 m radius) with a nose box on the -Z side. Not art, see the class comment.
static func make_body(color: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "DebugBody"
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var cap := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.35
	cm.height = 1.8
	cap.mesh = cm
	cap.position.y = 0.9
	cap.material_override = m
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(cap)
	var nose := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 0.12, 0.4)
	nose.mesh = bm
	nose.position = Vector3(0.0, 1.45, -0.4)
	nose.material_override = m
	nose.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(nose)
	return root

static func create(id: int) -> RemotePlayer:
	var r := RemotePlayer.new()
	r.net_id = id
	r.name = "RemotePlayer%d" % id
	r.body = make_body(color_for(id))
	r.add_child(r.body)
	return r

func push_sample(host_time: float, e: Dictionary) -> void:
	buf.push(host_time, e)

## Place the node at host time `t` (already delayed by the caller).
func apply(t: float) -> void:
	var s := buf.sample(t)
	if s.is_empty():
		return
	last = s
	global_position = s["pos"]
	rotation.y = float(s["yaw"])
	visible = (int(s["flags"]) & Wire.F_ALIVE) != 0

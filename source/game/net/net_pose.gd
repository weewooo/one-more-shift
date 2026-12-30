class_name NetPose
extends RefCounted
## What a PC tells about its own player, 30 times a second: 46 bytes, 58 on the rope.

const STATE := 0x0F            ## Locomotion.State
const CROUCH := 0x10
const ROPE := 0x20
const LIVE := 0x40             ## he plays, no menu is open
const JUMP := 0x80             ## he was moved: do not draw the way there

static func write(time: float, p: Player, zero: Vector3, jumped: bool, uses: int, shots: int, kicks: int) -> PackedByteArray:
	var held := p.lash.hanging() if p.lash != null else null
	var rope := p.grapple.is_attached() or held != null
	var flags := int(p.locomotion.state) & STATE
	flags |= (CROUCH if p.locomotion.crouching else 0) | (ROPE if rope else 0) | (LIVE if p.cmd.live else 0) | (JUMP if jumped else 0)
	var v := p.velocity
	var w := Wire.Writer.new().u8(Wire.Msg.POSE).f64(time).vec3(p.global_position + zero)
	w.i16(roundi(v.x * 100.0)).i16(roundi(v.y * 100.0)).i16(roundi(v.z * 100.0))
	w.u16(roundi(fposmod(p.camera_rig.yaw, TAU) / InputCmd.YAW_STEP) & 0xFFFF).i16(roundi(p.camera_rig.pitch / InputCmd.PITCH_STEP))
	w.u16(flags).u16(p.cmd.buttons).u8(p.weapon_holder.current).u8(uses).u8(shots).u8(kicks)
	var gun := p.weapon_holder.state() if not p.weapon_holder.states.is_empty() else null
	w.u8(1 + roundi(gun.reload_progress() * 254.0) if gun != null and gun.reloading else 0)
	if rope:
		w.vec3((Launch.point_of(held) if held != null else p.grapple.anchor) + zero)
	return w.data()

## {time, pose} or {} when it makes no sense.
static func read(r: Wire.Reader) -> Dictionary:
	var time := r.f64()
	var pose := {"pos": r.vec3()}
	pose["vel"] = Vector3(r.i16(), r.i16(), r.i16()) * 0.01
	pose["yaw"] = r.u16() * InputCmd.YAW_STEP
	pose["pitch"] = clampf(r.i16() * InputCmd.PITCH_STEP, -PI * 0.5, PI * 0.5)
	var flags := r.u16()
	pose["flags"] = flags
	pose["buttons"] = r.u16()
	pose["slot"] = r.u8()
	pose["uses"] = r.u8()
	pose["shots"] = r.u8()
	pose["kicks"] = r.u8()
	pose["reload"] = r.u8()              ## 0 = no, 1 to 255 = how far
	if flags & ROPE:
		pose["anchor"] = r.vec3()
	if flags & JUMP:
		pose["jump"] = true
	if r.bad or r.left() != 0 or not is_finite(time) or not (pose["pos"] as Vector3).is_finite() or flags & STATE > Locomotion.State.ROLL \
			or not (pose.get("anchor", Vector3.ZERO) as Vector3).is_finite():
		return {}
	return {"time": time, "pose": pose}

class_name InputCmd
extends RefCounted
## One per-physics-tick player command. Everything the simulation reads from the player's controls lives here, so a
## recorded, scripted or networked command stream drives the same code as the local keyboard.
## `buttons` are held states (sprint / crouch / ads already resolved from hold or toggle). `edges` are presses since the
## previous command. `live` is false while the UI owns the mouse (gated actions are then zero, as before).

enum B {
	JUMP = 1, CROUCH = 2, SPRINT = 4, ADS = 8, FIRE = 16, GRAPPLE = 32, KICK = 64, ROLL = 128,
	GRENADE = 256, LASH = 512, PICKUP = 1024, RELOAD = 2048, INSPECT = 4096, SWAP_NEXT = 8192, SWAP_PREV = 16384,
	READY = 32768,  ## the guest has built his map, a match that waits for it may start
}

var seq := 0
var move := Vector2.ZERO      ## x = right, y = back (Input.get_vector order), each axis -1..1
var yaw := 0.0
var pitch := 0.0
var buttons := 0
var edges := 0
var slot := 0                 ## requested weapon slot, 1-based, 0 = none
var live := true
var magnet := 0               ## hazard magnet level 0..3 of this player (HazardMagnet), also in the slot byte
var assist := 0               ## hook assist level 0..3 of this player (HookAssist), travels in the top bits of the slot byte

func held(bit: int) -> bool:
	return buttons & bit != 0

func pressed(bit: int) -> bool:
	return edges & bit != 0

func set_held(bit: int, on := true) -> void:
	buttons = (buttons | bit) if on else (buttons & ~bit)

func duplicate_cmd() -> InputCmd:
	var c := InputCmd.new()
	c.seq = seq
	c.move = move
	c.yaw = yaw
	c.pitch = pitch
	c.buttons = buttons
	c.edges = edges
	c.slot = slot
	c.live = live
	c.assist = assist
	c.magnet = magnet
	return c

## Same command with the one-shot parts cleared (a repeated command must not fire its edges twice).
func repeated(new_seq: int) -> InputCmd:
	var c := duplicate_cmd()
	c.seq = new_seq
	c.edges = 0
	c.slot = 0
	return c

func equals(o: InputCmd) -> bool:
	return o != null and to_bytes() == o.to_bytes()

# --- wire format (15 bytes): seq u32, move 2x i8, yaw u16, pitch i16, buttons u16, edges u16, slot u8 ----------------

const YAW_STEP := TAU / 65536.0
const PITCH_STEP := deg_to_rad(90.0) / 16384.0

static func _q8(v: float) -> int:
	return clampi(roundi(v * 127.0), -127, 127)

func to_bytes() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u32(seq & 0xFFFFFFFF)
	b.put_8(_q8(move.x))
	b.put_8(_q8(move.y))
	b.put_u16(int(roundf(fposmod(yaw, TAU) / YAW_STEP)) & 0xFFFF)
	b.put_16(clampi(roundi(pitch / PITCH_STEP), -32768, 32767))
	b.put_u16(buttons & 0xFFFF)
	b.put_u16(edges & 0xFFFF)
	b.put_u8((slot & 0x0F) | (magnet & 3) << 4 | (assist & 3) << 6)
	return b.data_array

static func from_bytes(data: PackedByteArray) -> InputCmd:
	if data.size() < 15:
		return null
	var b := StreamPeerBuffer.new()
	b.data_array = data
	var c := InputCmd.new()
	c.seq = b.get_u32()
	c.move = Vector2(b.get_8() / 127.0, b.get_8() / 127.0)
	c.yaw = b.get_u16() * YAW_STEP
	c.pitch = b.get_16() * PITCH_STEP
	c.buttons = b.get_u16()
	c.edges = b.get_u16()
	var tail := b.get_u8()
	c.slot = tail & 0x0F
	c.magnet = tail >> 4 & 3
	c.assist = tail >> 6
	return c

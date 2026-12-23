class_name WoundCode
extends RefCounted
## The wounds of one actor as 32 bits: six zones of 3 bits (0 to 3 = stage, 4 = severed), 4 low-cut bits, 4 bits for the
## last kind, 6 spare bits that must be zero. State, not events: a lost packet repairs itself with the next one.

static func pack(model: WoundModel) -> int:
	var code := 0
	for i in WoundModel.ZONES.size():
		code |= int(model.stages.get(WoundModel.ZONES[i], 0)) << (i * 3)
	for i in 4:
		code |= int(bool(model.low.get(WoundModel.ZONES[i + 2], false))) << (18 + i)
	var last := 0
	for zone in model.kinds:
		last = maxi(last, WoundModel.KINDS.find(model.kinds[zone]))
	return code | (last << 22)

static func valid(code: int) -> bool:
	if code < 0 or code >> 26 != 0 or (code >> 22) & 15 >= WoundModel.KINDS.size() or (code >> 3) & 7 > 3:
		return false
	for i in 6:
		if (code >> (i * 3)) & 7 > WoundModel.SEVERED:
			return false
	return true

static func stage_in(code: int, index: int) -> int:
	return (code >> (index * 3)) & 7

static func low_in(code: int, index: int) -> bool:
	return index >= 2 and (code >> (16 + index)) & 1 == 1

static func kind_in(code: int) -> StringName:
	return WoundModel.KINDS[(code >> 22) & 15]

extends Node
## The stop moments. Kills: the body that was hit, its blood and its sparks stand still, everything of the player goes on. The own
## death: the last picture stays on the screen (a copy made by the graphics card, no Engine.time_scale), shows who did it, then
## the view falls slowly and the colour goes out. In a match for two only the own picture stands, the other one notices nothing.
## Child of juice_body.gd. Values: juice.gd, STOP and DIE.

const Juice := preload("res://game/fx/juice.gd")
const Sound := preload("res://game/fx/juice_sound.gd")
const GREY := """
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform float grey = 0.0;
uniform float punch = 0.0;
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	COLOR = vec4(clamp((mix(c, vec3(l), grey) - 0.42) * (1.0 + punch) + 0.42, 0.0, 1.0), 1.0);
}
"""
const STILL := """
shader_type canvas_item;
render_mode unshaded;
uniform float grey = 0.0;
uniform float punch = 0.0;      // contrast
uniform float dark = 0.0;
uniform float edge = 0.0;
void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = mix(c, vec3(l), grey);
	c = clamp((c - 0.42) * (1.0 + punch) + 0.42, 0.0, 1.0) * (1.0 - dark);
	c *= 1.0 - edge * smoothstep(0.375, 0.707, length(UV - vec2(0.5)));
	COLOR = vec4(c, COLOR.a);
}
"""

var player: Player
var rig: CameraRig
var kills := 0                   ## tests
var last_kind := &""
var last_time := 0.0
var _clock := 0.0
var _last := -9.0
var _held: Array = []            ## [particles, their speed]
var _hold_at := -1.0
var _free_at := -1.0
var _liquid: Node
var _where := Vector3.ZERO
var _falls: Array = []           ## zombies that hang in a moment: [body, when, how long, pace after that, how long]

# the own death
var dying := false
var _way: Dictionary
var _scale := 1.0
var _t := 0.0
var _phase := 0                  ## 1 still, 2 slow fall, 3 the rest
var _world := true               ## solo: the enemies slow down as well
var _layer: CanvasLayer          ## the still
var _photo: SubViewport
var _picture: TextureRect
var _marks: Control
var _grade_layer: CanvasLayer
var _grade: ColorRect
var _killer: Variant             ## where the deadly hit came from
var _by: Node3D
var _scare_t := -1.0
var _scare: Array = []
var _scared := -99.0
var _safe := true                ## had enough health since the last scare
var _was_down := [false, false]

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	process_priority = 200           # after the camera, the marks need its final place
	player.health.damageable.damaged.connect(_hurt)
	var events := get_node_or_null("/root/Events")
	if events != null:
		events.health_changed.connect(func(now: float, _most: float) -> void:
			_safe = _safe or now > Juice.SCARE_AGAIN
			if now > 0.0 and dying:
				_end())

func _exit_tree() -> void:
	_release()

# --- kills ----------------------------------------------------------------------------------------------------------------
func kill(target: Node, kind: StringName, auto := false) -> void:
	var k := Juice.stop_scale()
	if k <= 0.0 or not is_instance_valid(target):
		return
	var rank := Juice.STOP.keys().find(kind)
	var big := kind in [&"last", &"boss"]
	if not big and _clock - _last < (Juice.STOP_GAP_AUTO if auto else Juice.STOP_GAP) and (auto or rank <= Juice.STOP.keys().find(last_kind)):
		return
	var d: Dictionary = Juice.STOP[kind]
	kills += 1
	last_kind = kind
	last_time = d.time * k
	if Launch.is_launched(target) and not big:
		last_time = minf(last_time, Juice.STOP_AIR)
	_last = _clock
	# A zombie first gives way for three pictures, then hangs in the fall, still moving a little. Stopped in the tick of the shot he stood there
	# like a statue and fell only afterwards (owner, 2026-12-30). The picture of the hit, blood and sparks stop as before.
	var undead: bool = target is Rifleman and (target as Rifleman).hunt != null
	if undead:
		_falls.append([target, _clock + Juice.STOP_FALL_AT, last_time, d.get("around", 0.0), last_time + float(d.get("slow", 0.0)) * k])
	else:
		Launch.hit_stop.call_deferred(target, last_time, 0.02)
	var at := (target as Node3D).global_position + Vector3.UP
	if DisplayServer.get_name() != "headless":
		_release()
		_hold_at = _clock + Juice.STOP_FX_AT
		_free_at = _hold_at + d.fx * k
		_where = at
	if d.has("around") and not NetShare.online():        # for two the living ones belong to both
		for e in get_tree().get_nodes_in_group(&"enemy"):
			if e != target and e is Node3D and (e as Node3D).global_position.distance_to(at) < d.radius:
				Launch.slowmo(e, &"stop", d.around, last_time + d.slow * k)
	if d.has("around") and not undead:
		_after.call_deferred(target, d.around, last_time + d.slow * k)

## Out of the still the body falls on slowly instead of jumping back to full speed.
func _after(target: Node, pace: float, seconds: float) -> void:
	if is_instance_valid(target) and target.get("local_time") is LocalTime:
		(target.get("local_time") as LocalTime).push(&"stop", pace, seconds)

func _hold_fx() -> void:
	var fx := get_node_or_null("/root/FxDirector")
	if fx == null:
		return
	var pools: Variant = fx.get("pools")
	var all: Array = []
	if pools != null and pools.get("pools") is Dictionary:
		for kind in pools.pools:
			all.append_array(pools.pools[kind])
	all.append_array(EnemyFx._active.filter(func(p: Variant) -> bool: return is_instance_valid(p)))
	for p in all:
		if p.visible and p.emitting and (p as Node3D).global_position.distance_to(_where) < Juice.STOP_NEAR and p.speed_scale > 0.0:
			_held.append([p, p.speed_scale])
			p.speed_scale = 0.0
	var decals: Variant = fx.get("decals")
	_liquid = decals.get("liquid") if decals != null else null
	if is_instance_valid(_liquid):
		_liquid.set_process(false)          # blood in the air flies by the age in its shader

func _release() -> void:
	for h in _held:
		if is_instance_valid(h[0]) and h[0].speed_scale == 0.0:
			h[0].speed_scale = h[1]
	_held.clear()
	if is_instance_valid(_liquid):
		_liquid.set_process(true)
	_liquid = null
	_hold_at = -1.0
	_free_at = -1.0

# --- hurt -----------------------------------------------------------------------------------------------------------------
func _hurt(_amount: float, info: Dictionary) -> void:
	_killer = DamageIndicator.source_of(info, player.global_position)
	var by: Variant = info.get("shooter", info.get("attacker"))
	_by = by as Node3D if by is Node3D and is_instance_valid(by) else null
	var left := player.health.damageable.health
	if left > 0.0 and left < Juice.SCARE_HEALTH and _safe and not NetShare.down(player):
		_safe = false
		scare(&"near_death")

## Colour goes for a moment and comes back. The picture itself never stands: the player is still in control.
func scare(what: StringName) -> void:
	if Juice.stop_scale() <= 0.0 or dying or _clock - _scared < Juice.SCARE_GAP:
		return
	_scared = _clock
	_scare = Juice.SCARE[what]
	_scare_t = 0.0
	_need_grade()
	Sound.play(&"juice_vise_lock", 1.0, float(_scare[2]))
	Juice.pad(&"hurt")

# --- the own death --------------------------------------------------------------------------------------------------------
func die() -> void:
	var net := get_node_or_null("/root/Net")
	var two: bool = net != null and net.active
	var name_ := &"solo" if not two else (&"duel" if StringName(net.mode) == &"duel" else &"team")
	_scale = Juice.stop_scale()
	if Juice.on(&"death"):
		Sound.cancel()                   # what still wanted to confirm a kill has no meaning now
		Sound.play(&"juice_vise_lock", 1.0, 0.0, 0.0, &"UI")
		Juice.pad(&"lock")
		if name_ != &"duel" or _scale > 0.0:
			Sound.world(-70.0, 0.005)
	if _scale <= 0.0:
		return
	_way = Juice.DIE[name_]
	_world = not two
	dying = true
	_t = 0.0
	_phase = 1
	var still: float = _way.still * _scale
	var fall: float = _way.fall * _scale
	rig.death_pace = 0.0
	if _world:
		for e in get_tree().get_nodes_in_group(&"enemy"):
			var clock: Variant = e.get("local_time")
			if clock is LocalTime:
				(clock as LocalTime).hit_stop(0.02, still)
				(clock as LocalTime).push(&"death", _way.foes, still + fall * 0.6)
		player.set_physics_process(false)
	var ui := get_tree().current_scene.get_node_or_null(^"UI") as UiRoot if get_tree().current_scene != null else null
	if ui != null and ui.feedback != null and name_ != &"duel":
		ui.feedback.set("fade_after", still + Juice.DIE_BLACK * _scale)
		ui.feedback.set("fade_time", Juice.DIE_BLACK_IN)
		ui.feedback.set("death_t", -(still + Juice.DIE_BLACK * _scale))
	_take_picture()
	_need_grade()

## What was last on the screen, copied once. It lies over everything but menus.
func _take_picture() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var root := get_viewport()
	_photo = SubViewport.new()
	_photo.size = Vector2i(root.get_visible_rect().size)
	_photo.disable_3d = true
	_photo.use_hdr_2d = root.use_hdr_2d
	_photo.render_target_update_mode = SubViewport.UPDATE_ONCE
	var source := TextureRect.new()
	source.texture = root.get_texture()
	source.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	source.size = Vector2(_photo.size)
	_photo.add_child(source)
	add_child(_photo)
	_layer = CanvasLayer.new()
	_layer.layer = 9
	_picture = TextureRect.new()
	_picture.texture = _photo.get_texture()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = STILL
	_picture.material = mat
	_layer.add_child(_picture)
	_marks = Control.new()
	_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_killer)
	_layer.add_child(_marks)
	add_child(_layer)

func _need_grade() -> void:
	if _grade != null or DisplayServer.get_name() == "headless":
		return
	_grade_layer = CanvasLayer.new()
	_grade_layer.layer = -9                    # over the world, under the HUD
	_grade = ColorRect.new()
	_grade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = GREY
	_grade.material = mat
	_grade_layer.add_child(_grade)
	add_child(_grade_layer)
	_set_grade(0.0, 0.0)

func _set_grade(grey: float, punch: float) -> void:
	if _grade != null:
		_grade.visible = grey > 0.001
		(_grade.material as ShaderMaterial).set_shader_parameter(&"grey", grey)
		(_grade.material as ShaderMaterial).set_shader_parameter(&"punch", punch)

func _physics_process(dt: float) -> void:
	_clock += dt
	while not _falls.is_empty() and _clock >= float(_falls[0][1]):
		var f: Array = _falls.pop_front()
		if is_instance_valid(f[0]):
			Launch.hit_stop(f[0], f[2], Juice.STOP_FALL)
			if f[3] > 0.0:
				_after(f[0], maxf(f[3], Juice.STOP_FALL_AFTER), f[4])

func _process(dt: float) -> void:
	if _hold_at >= 0.0 and _clock >= _hold_at:
		_hold_at = -1.0
		_hold_fx()
	if _free_at >= 0.0 and _clock >= _free_at:
		_release()
	if NetShare.online():
		_watch_team()
	if _scare_t >= 0.0 and not dying:
		_scare_t += dt
		var left := 1.0 - clampf(_scare_t / float(_scare[1]), 0.0, 1.0)
		_set_grade(float(_scare[0]) * left, 0.0 if Juice.calm() else 0.12 * left)
		if left <= 0.0:
			_scare_t = -1.0
	if dying:
		_die_step(dt)

func _die_step(dt: float) -> void:
	_t += dt
	var still: float = _way.still * _scale
	var fall: float = _way.fall * _scale
	var loud := Juice.on(&"death")
	var bright := not Juice.calm()
	if _phase == 1 and _t >= still:
		_phase = 2
		rig.death_pace = player.health.tuning.death_cam_time / fall     # on the floor after `fall`
		player.set_physics_process(true)
		if is_instance_valid(_picture):
			_picture.hide()                  # the view starts from exactly this picture
		if loud:
			Sound.play(&"juice_gate_strike", 0.72, 4.0, 0.0, &"UI")
			Sound.world(-18.0 if _way.fall > 0.5 else 0.0, 0.035)     # duel: the next round is heard
			Juice.pad(&"release")
	if _phase == 2 and _way.fall > 0.5 and _t >= still + Juice.DIE_HUSH * _scale:
		_phase = 3
		if loud:
			Sound.world(-70.0, 0.2)
	if _phase >= 2 and _phase < 4 and _t >= still + fall:
		_phase = 4
		rig.death_pace = 1.0
		if loud:
			Sound.play(&"juice_floor_drop", 1.0, 0.0, 0.0, &"UI")
			Juice.pad(&"floor")
	if is_instance_valid(_layer):
		var going := clampf((_t - still) / Juice.DIE_MELT, 0.0, 1.0)
		_marks.modulate.a = 1.0 - going
		_marks.queue_redraw()
		if _t < still:
			var mat := _picture.material as ShaderMaterial
			mat.set_shader_parameter(&"grey", Juice.DIE_GREY * (1.0 if bright else clampf(_t / 0.1, 0.0, 1.0)))
			mat.set_shader_parameter(&"punch", Juice.DIE_CONTRAST if bright else 0.0)
			mat.set_shader_parameter(&"dark", Juice.DIE_DARK if bright else 0.0)
			mat.set_shader_parameter(&"edge", Juice.DIE_EDGE)
		if going >= 1.0:
			_drop_picture()
	if _t >= still:
		var out := smoothstep(0.0, 1.0, (_t - still) / (Juice.DIE_COLOUR * _scale))
		_set_grade(lerpf(Juice.DIE_GREY, 1.0, out), lerpf(Juice.DIE_CONTRAST, 0.1, out) if bright else 0.0)

func _drop_picture() -> void:
	if is_instance_valid(_layer):
		_layer.queue_free()
		_photo.queue_free()
	_layer = null

func _end() -> void:
	dying = false
	_phase = 0
	rig.death_pace = 1.0
	player.set_physics_process(true)
	_set_grade(0.0, 0.0)
	_drop_picture()

## Four corners that close around the chest of the one who did it, or a mark at the edge of the picture that points to him.
func _draw_killer() -> void:
	if _killer == null:
		return
	var cam := rig.camera
	var k := _marks.size.y / 1080.0
	var shut := 1.0 if Juice.calm() else Juice.out(_t / Juice.DIE_MARK_IN)
	var amber := UiStyle.ACCENT
	if is_instance_valid(_by) and _by.is_inside_tree() and _by != player:
		var chest := _by.global_position + Vector3.UP * 1.3
		var at := cam.unproject_position(chest)
		if cam.is_position_in_frustum(chest) and Rect2(Vector2.ZERO, _marks.size).has_point(at):
			var half := lerpf(Juice.DIE_MARK.x, Juice.DIE_MARK.y, shut) * 0.5 * k
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := at + c * half
				var angle := PackedVector2Array([p - Vector2(c.x * 22.0 * k, 0), p, p - Vector2(0, c.y * 22.0 * k)])
				_marks.draw_polyline(angle, Color(UiStyle.INK, 0.9), 8.0 * k)
				_marks.draw_polyline(angle, amber, 4.0 * k)
			return
	var dir := Vector2.UP.rotated(DamageIndicator.screen_angle(cam.global_transform, _killer))
	var mid := _marks.size * 0.5
	var inset := (48.0 + 12.0 * shut) * k
	var reach := minf((mid.x - inset) / maxf(absf(dir.x), 0.001), (mid.y - inset) / maxf(absf(dir.y), 0.001))
	var tip := mid + dir * reach
	var side := dir.orthogonal()
	_marks.draw_colored_polygon(PackedVector2Array([tip + dir * 5.0 * k, tip - dir * 34.0 * k + side * 20.0 * k, tip - dir * 34.0 * k - side * 20.0 * k]), Color(UiStyle.INK, 0.9))
	_marks.draw_colored_polygon(PackedVector2Array([tip, tip - dir * 30.0 * k + side * 15.0 * k, tip - dir * 30.0 * k - side * 15.0 * k]), amber)

# --- the two of a match -----------------------------------------------------------------------------------------------------
func _watch_team() -> void:
	for seat in 2:
		var p := NetShare.player(seat)
		var is_down := is_instance_valid(p) and NetShare.down(p)
		if is_down and not _was_down[seat] and not dying:
			scare(&"down" if seat == NetShare.seat() else &"friend_down")
		_was_down[seat] = is_down

extends Node

const DT := 1.0 / 120
const GUN := preload("res://game/data/weapons/sniper.tres")
var failures: Array[String] = []
var player: Player
var view: RevolverView
var frames: Array[Image] = []

func _ready() -> void:
	var room := preload("res://game/world/test_room.tscn").instantiate()
	add_child(room)
	player = preload("res://game/player/player.tscn").instantiate()
	player.position = Vector3(0,0.1,15)
	var holder := player.get_node("CameraRig/Camera3D/WeaponHolder") as WeaponHolder
	holder.defs.assign([GUN, preload("res://game/data/weapons/smg.tres")])
	add_child(player)
	for i in 12:
		await get_tree().physics_frame
	holder.set_physics_process(false)
	holder.set_process(false)
	player.grenade.set_physics_process(false)
	player.kick.leg.set_process(false)
	view = holder.view
	var sn := view.anim as SniperAnim
	var max_gap := 0.0
	var contacts := {&"bolt": 0, &"feed": 0}
	for i in 70:
		view.update_view(DT,0,true,false,0,false)
	await _capture()
	for time: float in [0.20,0.33,0.45,0.63,0.92]:
		var state := WeaponState.new(GUN)
		state.mag = 2
		state.start_reload()
		var plan := WeaponState.reload_plan(state.reload_total, 3)
		view.reload_time = state.reload_total
		view.reload_events.assign([&"bolt_open",&"insert",&"insert",&"insert",&"bolt_close"])
		view.begin_reload(3,2,plan)
		for tick in roundi(time / DT):
			state.tick(DT)
			view.update_view(DT,0,true,false,state.reload_progress(),true)
			# hand_amount stays high during inserts. The same hand feeds the rounds.
			var step := view.arms.moves.hand(false, state.reload_progress() * state.reload_total)
			if step[0] == step[1] and contacts.has(step[0]):
				contacts[step[0]] += 1
				var anchor: Transform3D = view.arms.grip(step[0])[0]
				max_gap = maxf(max_gap, view.arms.right.position.distance_to(anchor.origin))
		if time in [0.33,0.45]:
			await _capture()
		var before := view.arms.left.position
		var inserted := state.cancel_reload()
		view.update_view(DT,0,true,false,0,false)
		var snap := before.distance_to(view.arms.left.position)
		print("cancel ",time," rounds ",inserted," support distance ",snap)
		if snap > 0.015 or state.mag + state.reserve != 2 + GUN.reserve_max:
			failures.append("cancel at %.2f" % time)
		for tick in 27:
			view.update_view(DT,0,true,false,0,false)
		if sn.bolt_amount() > 0.001 or sn.hand_amount() > 0.001 or view.arms.left.position.distance_to(view.arms.grip(&"hold_l")[0].origin) > 0.001:
			failures.append("return at %.2f" % time)
	await _capture()
	print("handle gap ",max_gap, " contact frames ", contacts)
	if contacts[&"bolt"] == 0 or contacts[&"feed"] == 0:
		failures.append("missing bolt or feed contact")
	if max_gap > 0.001:
		failures.append("bolt hand contact")
	await _actions()
	_finish()

func _capture() -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.resize(520,292,Image.INTERPOLATE_BILINEAR)
	img.convert(Image.FORMAT_RGB8)
	frames.append(img)

func _finish() -> void:
	if frames:
		var sheet := Image.create_empty(1040,292 * ceili(frames.size() / 2.0),false,Image.FORMAT_RGB8)
		for i in frames.size():
			sheet.blit_rect(frames[i],Rect2i(0,0,520,292),Vector2i((i%2)*520,(i/2)*292))
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/reports/grip"))
		var tag := "before" if "--before" in OS.get_cmdline_user_args() else "after"
		sheet.save_png("res://docs/reports/grip/" + tag + ".png")
	print("GRIP FAILURES ",failures)
	AudioDirector.quit_game(int(not failures.is_empty()))

func _actions() -> void:
	var grenade := player.grenade
	if not grenade.try_throw():
		failures.append("throw unavailable")
		return
	grenade.tick(grenade.RELEASE * grenade.THROW_TIME - 0.001)
	if grenade.projectile.is_physics_processing():
		failures.append("premature projectile")
	grenade.tick(0.001001)
	view.update_view(DT,0,true,false,0,false)
	var socket := view.arms.left.to_global(Vector3(0.035,0.023,-0.030))
	var gap := socket.distance_to(grenade.projectile.global_position)
	print("release gap ",gap)
	if not grenade.projectile.is_physics_processing() or gap > 0.002:
		failures.append("throw handoff")
	await _capture()
	grenade.interrupt()
	view.update_view(DT,0,true,false,0,false)
	var leg := player.kick.leg
	leg.play()
	leg.contact()
	print("impact ",leg.position)
	if leg.position.x >= 0.0 or leg.position.z > -1.0 or leg.since_kick < ViewChoreo.KICK_CONTACT:
		failures.append("strike not extended to the left at impact")
	await _capture()
	leg._process(leg.KICK_LEN)
	if leg.visible:
		failures.append("kick recovery")
	for fov: float in [70,95]:
		GameSettings.set_value(&"viewmodel_fov", fov, false)
		leg._slide = 1.0
		leg._process(DT)
		await _capture()
	leg.interrupt()
	player.camera_rig.pitch = deg_to_rad(-79.0)
	for i in 6:
		await get_tree().physics_frame
	leg._process(DT)
	if not leg.visible or not leg.off.visible or not leg._feet[0].ready:
		failures.append("ground pose missing under downward camera")
		return
	for shoe in leg._feet:
		var sole := shoe.current.origin - shoe.current.basis.z * shoe.SOLE
		if absf(sole.y - player.global_position.y) > 0.025:
			failures.append("floating boot at rest")
	await _capture()
	Input.action_press("move_forward")
	for speed in ["walk", "sprint"]:
		if speed == "sprint":
			Input.action_press("sprint")
		var pinned := false
		for i in 55:
			await get_tree().physics_frame
			leg._process(DT)
			for shoe in leg._feet:
				if shoe.grounded and shoe.previous.origin.is_equal_approx(shoe.current.origin):
					pinned = true
		if not pinned:
			failures.append("no planted contact during " + speed)
		await _capture()
	Input.action_release("move_forward")
	Input.action_release("sprint")
	leg.play()
	leg.contact()
	if leg.position.z > -1.0 or not leg.off.visible:
		failures.append("downward kick or support leg")
	await _capture()

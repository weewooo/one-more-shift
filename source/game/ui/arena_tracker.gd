extends Control
## Separate from the normal ammo, combo and damage HUD. Hidden while any menu owns focus.
var run: Node

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(_dt: float) -> void:
	visible = is_instance_valid(run) and not get_tree().paused and run.state == ArenaRun.State.FIGHT
	if visible:
		queue_redraw()

func _draw() -> void:
	if not is_instance_valid(run) or run.progress.goal.is_empty():
		return
	var k := clampf(minf(size.x / 1600.0, size.y / 900.0), 0.58, 2.4)
	var title := maxi(13, roundi(23.0 * k))
	var body := maxi(11, roundi(17.0 * k))
	var main := "WAVE %02d    /    %d LEFT    /    %d PTS" % [run.wave, maxi(0, run._quota - run.kills), run.score]
	var goal := "%s    %d/%d    +%d PTS" % [run.progress.goal.name, run.progress.goal_count, run.progress.required, run.TUNE.goal_points]
	var accent := UiStyle.VITAL if run.progress.goal_met() else UiStyle.ACCENT
	var panel := Rect2(Vector2(size.x * 0.5 - 240.0 * k, 14.0 * k), Vector2(480.0, 68.0) * k)
	UiStyle.hud_plate(self, panel, k, 0.8)
	UiStyle.hud_text(self, main, Vector2(0, 40.0 * k), title, UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER, size.x, UiStyle.head_font())
	UiStyle.hud_text(self, goal, Vector2(0, 65.0 * k), body, accent, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	var fraction: float = float(run.kills) / maxf(run._quota, 1)
	draw_rect(Rect2(panel.position.x, panel.end.y - 3.0 * k, panel.size.x * fraction, 3.0 * k), accent)
	if run._notice_left > 0.0 and not run._notice.is_empty():
		UiStyle.hud_text(self, run._notice, Vector2(0, 113.0 * k), body, UiStyle.VITAL, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	if not is_instance_valid(run.medkit):
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var point: Vector3 = run.medkit.global_position + Vector3.UP
	var aim := cam.unproject_position(point)
	var dist := roundi(cam.global_position.distance_to(point))
	if cam.is_position_behind(point):
		aim = Vector2(size.x if cam.to_local(point).x > 0 else 0.0, size.y * 0.5)
	var at := aim.clamp(Vector2(52.0, 145.0) * k, size - Vector2(52.0, 125.0) * k)
	draw_circle(at, 15.0 * k, Color(UiStyle.INK, 0.9))
	for dir in [Vector2.RIGHT, Vector2.DOWN]:
		draw_line(at - dir * 9.0 * k, at + dir * 9.0 * k, UiStyle.VITAL, 5.0 * k)
	UiStyle.hud_text(self, "%d m" % dist, at + Vector2(-42, 34) * k, body, UiStyle.VITAL, HORIZONTAL_ALIGNMENT_CENTER, 84.0 * k)

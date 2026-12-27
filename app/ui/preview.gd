extends SubViewportContainer
## The picture in the middle: stage, camera, the person. A changed person is built beside the shown one and then takes its place,
## so the picture never stops.

signal built(fig: Node3D)
signal clicked(at: Vector2)

const Figure := preload("res://core/figure.gd")
const Stage := preload("res://core/stage.gd")
const Orbit := preload("orbit.gd")

var vp := SubViewport.new()
var stage := Stage.new()
var cam := Orbit.new()
var fig: Node3D
var spare: Node3D
var others: Array[Node3D] = []       ## a group
var follow := true
var busy := false
var overlay := Control.new()
var _want: RefCounted
var _task := -1
var _down := Vector2.ZERO
var grabbed := false                  ## something on top of the picture holds the mouse


func _ready() -> void:
	stretch = true
	focus_mode = Control.FOCUS_CLICK
	vp.msaa_3d = Viewport.MSAA_4X
	stage.sharp_shadows(vp)
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	vp.own_world_3d = true
	set_quality(ProjectSettings.get_setting("menschen/view_scale", 1.5))
	vp.handle_input_locally = false
	add_child(vp)
	vp.add_child(stage)
	stage.set_mood("studio")
	vp.add_child(cam)
	cam.current = true
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fig = Figure.new()
	spare = Figure.new()


## Draws larger and scales down: fine hair needs it.
func set_quality(k: float) -> void:
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = k
	vp.msaa_3d = Viewport.MSAA_4X


## Asks for a new build. Only the newest wish counts.
func show_person(r: RefCounted) -> void:
	_want = r.copy()


func _process(dt: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		busy = false
		var old := fig
		fig = spare
		spare = old
		if old.get_parent():
			vp.remove_child(old)
		vp.add_child(fig)
		built.emit(fig)
	if _task < 0 and _want != null:
		var r := _want
		_want = null
		busy = true
		_task = WorkerThreadPool.add_task(func() -> void: spare.build(r), true)
	var at := Vector3.ZERO
	if follow and fig.is_inside_tree() and others.is_empty():
		at = fig.skeleton.get_bone_global_pose(fig.skeleton.find_bone("Hips")).origin
		at.y = 0.0
	cam.step(dt, at)


## Colours and skin values need no new build.
func show_look(r: RefCounted) -> void:
	if fig.is_inside_tree():
		fig.recipe = r.copy()
		Figure.Look.apply(fig.mats, r)


func _gui_input(e: InputEvent) -> void:
	if grabbed:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_down = e.position
			grab_focus()
		elif e.position.distance_to(_down) < 4.0:
			clicked.emit(e.position)
	cam.mouse(e, size.y)


func height() -> float:
	return fig.joints.HeadTop.y if fig.is_inside_tree() else 1.75


func view(n: String, at_once := false) -> void:
	var h := height()
	var eye := h - 0.115
	match n:
		"half": cam.view(Vector3(0, h * 0.77, 0), 2.7, Vector2(0.3, 0.02), at_once)
		"face": cam.view(Vector3(0, eye - 0.015, 0.05), 1.0, Vector2(0.3, 0.0), at_once)
		"side": cam.view(Vector3(0, h * 0.53, 0), h * 2.9, Vector2(PI * 0.5, 0.03), at_once)
		"back": cam.view(Vector3(0, h * 0.53, 0), h * 2.9, Vector2(PI + 0.3, 0.05), at_once)
		"hands": cam.view(Vector3(0, h * 0.5, 0.05), 1.7, Vector2(0.5, 0.1), at_once)
		"feet": cam.view(Vector3(0, 0.12, 0.05), 1.5, Vector2(0.6, 0.2), at_once)
		_: cam.view(Vector3(0, h * 0.53, 0), h * 2.9, Vector2(0.35, 0.05), at_once)


func set_group(l: Array[Node3D]) -> void:
	for f in others:
		f.queue_free()
	others = l
	fig.visible = l.is_empty()
	for f in l:
		if f.get_parent() == null:
			vp.add_child(f)


## Only at the very end: a change of language takes the picture out of the window and puts it back.
func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	for f: Variant in [spare, fig]:
		if is_instance_valid(f) and f.get_parent() == null:
			f.free()

extends Control
## Joints on top of the picture: click one, turn it at the ring.

const Kit := preload("kit.gd")
const Words := preload("words.gd")
const MAIN := ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes", "RightUpperLeg", "RightLowerLeg", "RightFoot", "RightToes"]
const RING := 58.0

var desk: Node
var view: Control        ## preview.gd
var _turn := false
var _last := 0.0
var _over := ""


func _init(d: Node, v: Control) -> void:
	desk = d
	view = v
	mouse_filter = Control.MOUSE_FILTER_PASS
	set_anchors_preset(Control.PRESET_FULL_RECT)


func place(b: String) -> Vector2:
	var sk: Skeleton3D = view.fig.skeleton
	var i := sk.find_bone(b)
	return view.cam.unproject_position(sk.global_transform * sk.get_bone_global_pose(i).origin) if i >= 0 else Vector2(-99, -99)


func shown() -> Array:
	var l := MAIN.duplicate()
	if view.cam.distance < 2.0:     # near: fingers as well
		for s: String in ["Left", "Right"]:
			l.append_array([s + "ThumbMetacarpal", s + "ThumbProximal", s + "ThumbDistal"])
			for f: String in ["Index", "Middle", "Ring", "Little"]:
				for p: String in ["Proximal", "Intermediate", "Distal"]:
					l.append(s + f + p)
	return l


func _process(_dt: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if not view.fig.is_inside_tree():
		return
	var f := get_theme_default_font()
	var b: String = desk.joint()
	for n: String in shown():
		var p := place(n)
		var r := 5.0 if n in MAIN else 3.5
		draw_circle(p, r + 1.5, Color(0, 0, 0, 0.6))
		draw_circle(p, r, Kit.ACCENT if n == b else (Color.WHITE if n == _over else Color(0.85, 0.88, 0.92, 0.8)))
	var c := place(b)
	draw_arc(c, RING, 0, TAU, 72, Color(0, 0, 0, 0.45), 6.0, true)
	draw_arc(c, RING, 0, TAU, 72, Kit.ACCENT, 2.5 if not _turn else 4.0, true)
	draw_string(f, c + Vector2(RING + 10, 4), Words.bone(b), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Kit.TEXT)


func _gui_input(e: InputEvent) -> void:
	if not view.fig.is_inside_tree():
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			var best := ""
			var near := 11.0
			for n: String in shown():
				var d := place(n).distance_to(e.position)
				if d < near:
					near = d
					best = n
			if best != "":
				desk.set_joint(best)
				accept_event()
				return
			var c := place(desk.joint())
			if absf(e.position.distance_to(c) - RING) < 10.0:
				_turn = true
				_last = (e.position - c).angle()
				accept_event()
		elif _turn:
			_turn = false
			desk.commit()
			accept_event()
	elif e is InputEventMouseMotion:
		if _turn:
			var a = (e.position - place(desk.joint())).angle()
			_spin(-wrapf(a - _last, -PI, PI))
			_last = a
			accept_event()
		else:
			_over = ""
			for n: String in shown():
				if place(n).distance_to(e.position) < 11.0:
					_over = n


## Turns the joint about the line of sight.
func _spin(a: float) -> void:
	var sk: Skeleton3D = view.fig.skeleton
	var b: String = desk.joint()
	var now := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b))).basis.get_rotation_quaternion()
	var axis: Vector3 = now.inverse() * view.cam.global_basis.z.normalized()
	var k := Quaternion.from_euler(desk.motion_pages.key_now() * (PI / 180.0)) * Quaternion(axis.normalized(), a)
	desk.motion_pages.set_key(k.normalized().get_euler() * (180.0 / PI))

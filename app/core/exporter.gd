extends Node
## Writes models and motions: GLB (model, detail levels, expressions, animations), BVH (motion), Godot scene.

const GameModel := preload("game_model.gd")
const Motion := preload("motion.gd")
const Rig := preload("rig.gd")
const FPS := 30.0

var _maker: Node


func _ready() -> void:
	_maker = GameModel.new()
	add_child(_maker)


## Model as GLB. motions: performances (performance.gd) that go in as animations.
func glb(fig: Node3D, path: String, motions := [], options := {}) -> Dictionary:
	var root: Node3D = await _maker.make(fig, options)
	var sk: Skeleton3D = root.get_node("Skeleton")
	if not motions.is_empty():
		_player(root, fig, motions, options)
	var info := {triangles = GameModel.triangles(root, options.get("verbose", false)), bones = sk.get_bone_count()}
	info.error = write(root, path)
	info.path = path
	root.free()
	if info.error == OK:
		info.bytes = FileAccess.get_file_as_bytes(path).size()
	return info


## Person for games with the small rig of 54 bones, as a Godot resource (addons/menschen/game_rig.gd shows how to use it).
func res(fig: Node3D, path: String, options := {}, motions := []) -> Dictionary:
	var root: Node3D = await _maker.make(fig, options)
	var keep := _state(fig)
	var Rig54: GDScript = load("res://core/game_rig_export.gd")
	var o: Resource = Rig54.convert(fig, root, Rig54.standard(), true, motions)
	_restore(fig, keep)
	var info := {triangles = GameModel.triangles(root, options.get("verbose", false)), bones = 54, path = path}
	root.free()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	info.error = ResourceSaver.save(o, path, ResourceSaver.FLAG_COMPRESS)
	if info.error == OK:
		info.bytes = FileAccess.get_file_as_bytes(path).size()
	return info


## Skeleton and animations only, for a shared library: every person of the program can play it.
func motions_glb(fig: Node3D, path: String, motions: Array, options := {}) -> Dictionary:
	var root := Node3D.new()
	root.name = "Motions"
	var s := Skeleton3D.new()
	s.name = "Skeleton"
	var sk: Skeleton3D = fig.skeleton
	for i in sk.get_bone_count():
		s.add_bone(sk.get_bone_name(i))
	for i in sk.get_bone_count():
		s.set_bone_parent(i, sk.get_bone_parent(i))
		s.set_bone_rest(i, sk.get_bone_rest(i))
	s.reset_bone_poses()
	root.add_child(s)
	s.owner = root
	# glTF keeps a skeleton only when something hangs on it
	var mi := MeshInstance3D.new()
	mi.name = "Marker"
	var am := ArrayMesh.new()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3(0.001, 0, 0), Vector3(0, 0, 0.001)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP])
	a[Mesh.ARRAY_BONES] = PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	a[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array([1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	mi.mesh = am
	s.add_child(mi)
	mi.owner = root
	mi.skeleton = NodePath("..")
	mi.skin = GameModel._skin(fig, s)
	var o := options.duplicate()
	o.expressions = false
	_player(root, fig, motions, o)
	var e := write(root, path)
	root.free()
	return {error = e, path = path, bytes = FileAccess.get_file_as_bytes(path).size() if e == OK else 0}


static func write(root: Node3D, path: String) -> Error:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var doc := GLTFDocument.new()
	doc.image_format = "PNG"
	var st := GLTFState.new()
	st.copyright = "Made with Menschenwerkstatt"
	var e := doc.append_from_scene(root, st, 32)
	if e != OK:
		return e
	return doc.write_to_filesystem(st, path)


func _player(root: Node3D, fig: Node3D, motions: Array, options: Dictionary) -> void:
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	ap.owner = root
	var lib := AnimationLibrary.new()
	for m: RefCounted in motions:
		var n: String = m.name.validate_node_name().replace(" ", "_")
		while lib.has_animation(n) or n == "":
			n += "_2"
		lib.add_animation(n, animation(fig, m, options.get("expressions", true)))
	ap.add_animation_library("", lib)


## One motion as an animation with a key for every frame; helper bones included, so nothing has to be solved later.
func animation(fig: Node3D, perf: RefCounted, faces := true) -> Animation:
	var sk: Skeleton3D = fig.skeleton
	var a := Animation.new()
	var len: float = perf.length()
	var n := maxi(1, int(round(len * FPS)))
	a.length = n / FPS
	a.loop_mode = Animation.LOOP_LINEAR if perf.loops() else Animation.LOOP_NONE
	var rot := []
	var pos := {}
	var ex := {}
	for i in sk.get_bone_count():
		rot.append([])
	var keep := _state(fig)
	for f in n + 1:
		var e: Dictionary = fig.show_moment(perf, minf(f / FPS, len))
		for i in sk.get_bone_count():
			rot[i].append(sk.get_bone_pose_rotation(i))
		for b: String in ["Root", "Hips"]:
			pos.get_or_add(b, []).append(sk.get_bone_pose_position(sk.find_bone(b)))
		if faces:
			for k: String in e.expression:
				if not ex.has(k):
					ex[k] = PackedFloat32Array()
					ex[k].resize(n + 1)
				ex[k][f] = clampf(e.expression[k], 0.0, 1.2)
	_restore(fig, keep)
	for i in sk.get_bone_count():
		var t := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(t, "Skeleton:" + sk.get_bone_name(i))
		var last: Quaternion = rot[i][0]
		var still: bool = rot[i].all(func(q: Quaternion) -> bool: return absf(q.dot(last)) > 0.9999995)
		for f in (1 if still else n + 1):
			var q: Quaternion = rot[i][f]
			if q.dot(last) < 0.0:
				q = -q
			a.rotation_track_insert_key(t, f / FPS, q)
			last = q
	for b: String in pos:
		var still: bool = pos[b].all(func(q: Vector3) -> bool: return q.distance_to(pos[b][0]) < 1e-5)
		if still and b == "Root":
			continue
		var t := a.add_track(Animation.TYPE_POSITION_3D)
		a.track_set_path(t, "Skeleton:" + b)
		for f in (1 if still else n + 1):
			a.position_track_insert_key(t, f / FPS, pos[b][f])
	for k: String in ex:
		var top := 0.0
		for x: float in ex[k]:
			top = maxf(top, x)
		if top < 0.01:
			continue
		var t := a.add_track(Animation.TYPE_BLEND_SHAPE)
		a.track_set_path(t, "Skeleton/Face_LOD0:" + k)
		for f in n + 1:
			# only where the line bends
			if f == 0 or f == n or absf(ex[k][f] * 2.0 - ex[k][f - 1] - ex[k][f + 1]) > 0.002:
				a.blend_shape_track_insert_key(t, f / FPS, ex[k][f])
	return a


static func _state(fig: Node3D) -> Dictionary:
	var sk: Skeleton3D = fig.skeleton
	var r := []
	for i in sk.get_bone_count():
		r.append(sk.get_bone_pose(i))
	return {bones = r, face = fig.expression}


static func _restore(fig: Node3D, s: Dictionary) -> void:
	for i in s.bones.size():
		fig.skeleton.set_bone_pose(i, s.bones[i])
	fig.set_expression(s.face)


## Motion as BVH in centimetres, T pose at rest, without helper bones.
func bvh(fig: Node3D, perf: RefCounted, path: String) -> Error:
	var sk: Skeleton3D = fig.skeleton
	var names := PackedStringArray()
	for b in Rig.bone_order():
		if b != "Root" and not b.ends_with("Eye"):
			names.append(b)
	var kids := {}
	for b in names:
		var up := sk.get_bone_name(sk.get_bone_parent(sk.find_bone(b)))
		kids.get_or_add(up, []).append(b)
	var out := PackedStringArray(["HIERARCHY"])
	var order := []
	_bvh_bone(sk, "Hips", kids, out, order, 0)
	var len: float = perf.length()
	var n := maxi(1, int(round(len * FPS)))
	out.append("MOTION")
	out.append("Frames: %d" % (n + 1))
	out.append("Frame Time: %.6f" % (1.0 / FPS))
	var rest := {}
	for b in names:
		rest[b] = sk.get_bone_global_rest(sk.find_bone(b)).basis.get_rotation_quaternion()
	var keep := _state(fig)
	for f in n + 1:
		fig.show_moment(perf, minf(f / FPS, len))
		var line := PackedStringArray()
		var g := {}
		for b: String in order:
			var i := sk.find_bone(b)
			g[b] = sk.get_bone_global_pose(i).basis.get_rotation_quaternion() * rest[b].inverse()
			if b == "Hips":
				var p := sk.get_bone_global_pose(i).origin * 100.0
				line.append("%.4f %.4f %.4f" % [p.x, p.y, p.z])
			var up := sk.get_bone_name(sk.get_bone_parent(i))
			var q: Quaternion = (g[up].inverse() if g.has(up) else Quaternion.IDENTITY) * g[b]
			var e := Basis(q.normalized()).get_euler(EULER_ORDER_ZXY) * (180.0 / PI)
			line.append("%.4f %.4f %.4f" % [e.z, e.x, e.y])
		out.append(" ".join(line))
	_restore(fig, keep)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string("\n".join(out) + "\n")
	return OK


func _bvh_bone(sk: Skeleton3D, b: String, kids: Dictionary, out: PackedStringArray, order: Array, deep: int) -> void:
	var t := "\t".repeat(deep)
	order.append(b)
	var i := sk.find_bone(b)
	var o := sk.get_bone_global_rest(i).origin
	if deep > 0:
		o -= sk.get_bone_global_rest(sk.get_bone_parent(i)).origin
	else:
		o = Vector3.ZERO
	o *= 100.0
	out.append(t + ("ROOT " if deep == 0 else "JOINT ") + b)
	out.append(t + "{")
	out.append(t + "\tOFFSET %.4f %.4f %.4f" % [o.x, o.y, o.z])
	out.append(t + "\tCHANNELS " + ("6 Xposition Yposition Zposition " if deep == 0 else "3 ") + "Zrotation Xrotation Yrotation")
	for k: String in kids.get(b, []):
		_bvh_bone(sk, k, kids, out, order, deep + 1)
	if not kids.has(b):
		var e := sk.get_bone_global_rest(i).basis.y.normalized() * (2.0 if deep > 6 else 8.0)
		out.append(t + "\tEnd Site")
		out.append(t + "\t{")
		out.append(t + "\t\tOFFSET %.4f %.4f %.4f" % [e.x, e.y, e.z])
		out.append(t + "\t}")
	out.append(t + "}")

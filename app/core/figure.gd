extends Node3D
## A whole person: skeleton, skin, eyes, hair and clothes, built from a recipe.

const BodyData := preload("body_data.gd")
const Recipe := preload("recipe.gd")
const Shape := preload("shape.gd")
const Rig := preload("rig.gd")
const Look := preload("look.gd")
const Hair := preload("hair.gd")
const Cloth := preload("cloth.gd")
const Motion := preload("motion.gd")
const FACE_PARTS := ["head", "mouth", "teeth", "tear", "eyeshade", "lash"]

var recipe: RefCounted = Recipe.new()
var data: RefCounted
var points: PackedVector3Array
var normals: PackedVector3Array
var joints: Dictionary
var binds: Dictionary
var skeleton: Skeleton3D
var skin: Skin
var face: MeshInstance3D
var body: MeshInstance3D
var eyes: MeshInstance3D
var hair: MeshInstance3D
var face_hair: MeshInstance3D
var beard: MeshInstance3D
var clothes: Array[MeshInstance3D] = []
var hidden := PackedByteArray()         ## skin points covered by clothes
var mats: Dictionary
var fitted := {}                        ## measures for motion
var with_shapes := true                 ## expressions as blend shapes
var expression := {}
var _surf := {}
var _helper_cache := {}
static var _touch := {}     ## expression -> per part list of triangles that move


func _init() -> void:
	data = BodyData.get_one()
	for s: Dictionary in data.surfaces:
		_surf[s.name] = s
	mats = Look.materials()
	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton"
	add_child(skeleton)
	face = _part("Face")
	body = _part("Body")
	eyes = _part("Eyes")
	hair = _part("Hair")
	face_hair = _part("FaceHair")
	beard = _part("Beard")
	skeleton.skeleton_updated.connect(_turn_beard)


func _part(n: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = n
	skeleton.add_child(m)
	m.skeleton = NodePath("..")
	m.extra_cull_margin = 0.5
	return m


## Full build from the recipe.
func build(r: RefCounted = null) -> void:
	if r != null:
		recipe = r
	points = Shape.build(recipe)
	var lift = Cloth.lift(recipe)
	if lift > 0.0:
		for i in points.size():
			points[i].y += lift
	normals = make_normals(points)
	Hair.guard(points, normals)
	joints = Rig.joints(points)
	binds = Rig.bind(joints)
	if skeleton.get_bone_count() == 0:
		Rig.make_skeleton(skeleton, binds)
	else:
		Rig.set_rests(skeleton, binds)
	skeleton.set_meta("lift", lift)
	fitted = Motion.fit(skeleton)
	fitted.ankle = [joints.LeftFoot.y, joints.RightFoot.y]      # over the ground as the person was built, shoes included
	fitted.merge(_girth())
	fitted.who = {male = recipe.sex > 0.5, age = recipe.age, own = recipe.self_().hash(), gait = Motion.Gait().own(recipe.sex, recipe.age, recipe.self_())}
	skin = Rig.make_skin(skeleton, binds)
	# clothes, hair and face do not need each other
	var got := {}
	_color("head")      # shared tables first, so that the tasks only read them
	_bones("body")
	var jobs := [
		WorkerThreadPool.add_task(func() -> void: got.worn = Cloth.dress(self), true),
		WorkerThreadPool.add_task(func() -> void: got.hair = _hair_meshes(), true)]
	face.mesh = _mesh(FACE_PARTS, with_shapes)
	for j: int in jobs:
		WorkerThreadPool.wait_for_task_completion(j)
	_put_on(got.worn)
	body.mesh = _mesh(["body"], false)
	eyes.mesh = _mesh(["eye"], false)
	hair.mesh = got.hair[0]
	face_hair.mesh = got.hair[1]
	beard.mesh = got.hair[2]
	for m: MeshInstance3D in [face, body, eyes, hair, face_hair, beard]:
		m.skin = skin
	if with_shapes:
		set_expression(expression if not expression.is_empty() else recipe.expression)
	Look.apply(mats, recipe)


## How thick thighs and trunk are, so that hands stay outside.
func _girth() -> Dictionary:
	var a: Vector3 = joints.LeftUpperLeg
	var b: Vector3 = joints.LeftLowerLeg
	var ax := (b - a).normalized()
	var len := (b - a).length()
	var r := [0.0, 0.0, 0.0]
	var c := [0, 0, 0]
	var mid: float = (joints.Hips.z + joints.Chest.z) * 0.5
	var rows := []
	rows.resize(8)
	for i in 8:
		rows[i] = [0.0, 0.0, 0.0]
	var y0: float = joints.LeftUpperLeg.y
	var y1: float = joints.LeftUpperArm.y
	for i: int in _surf["body"].point:
		var p := points[i]
		if p.x > 0.01 and p.y < a.y and p.y > b.y:
			var t := (p - a).dot(ax)
			var k := clampi(int(t / len * 3.0), 0, 2)
			r[k] += (p - a - ax * t).length()
			c[k] += 1
		if p.y > y0 and p.y < y1 and absf(p.x) < joints.LeftUpperArm.x * 0.95:
			var q: Array = rows[clampi(int((p.y - y0) / (y1 - y0) * 8.0), 0, 7)]
			q[0] = maxf(q[0], absf(p.x))
			q[1] = maxf(q[1], p.z - mid)
			q[2] = maxf(q[2], mid - p.z)
	for k in 3:
		r[k] = r[k] / maxf(c[k], 1.0) + 0.012
	var lo := Vector3(9, 9, 9)
	var hi := -lo
	var face := PackedVector3Array()      # mouth, jaw and chin
	var nod: int = Array(data.bones).find("Head")
	for s: String in ["head", "body"]:
		for i: int in _surf[s].point:
			var p := points[i]
			if p.y > joints.Head.y + 0.02 and absf(p.x) < 0.076:      # without the ears
				lo = lo.min(p)
				hi = hi.max(p)
			elif p.y < joints.Head.y - 0.02 and p.y > joints.Neck.y and p.z > joints.Head.z and _mostly(i) == nod:
				face.append(p)
	lo.y = joints.Head.y - 0.025
	var chin := 1.0      # as many times as far from the middle as the skull would end there
	for p in face:
		chin = maxf(chin, ((p - (lo + hi) * 0.5) / ((hi - lo) * 0.5)).length())
	return {skull = [(lo + hi) * 0.5 - joints.Head, (hi - lo) * 0.5], chin = chin, thigh = r, trunk = rows, trunk_from = y0 - joints.Hips.y, trunk_to = y1 - joints.Hips.y, trunk_z = mid - joints.Hips.z}


## The bone that moves a point most.
func _mostly(point: int) -> int:
	var best := 0
	for k in 8:
		if data.bone_weights[point * 8 + k] > data.bone_weights[point * 8 + best]:
			best = k
	return data.bone_ids[point * 8 + best]


## Area weighted normals over all parts; scan head and body share their points, so the seam stays smooth.
func make_normals(p: PackedVector3Array) -> PackedVector3Array:
	var n := PackedVector3Array()
	n.resize(p.size())
	for s: Dictionary in data.surfaces:
		var t := point_triangles(s.name)
		for i in range(0, t.size(), 3):
			var a := p[t[i]]
			var c := (p[t[i + 2]] - a).cross(p[t[i + 1]] - a)
			n[t[i]] += c
			n[t[i + 1]] += c
			n[t[i + 2]] += c
	for i in n.size():
		n[i] = n[i].normalized()
	return n


static var _ptri := {}


func point_triangles(part: String) -> PackedInt32Array:
	if not _ptri.has(part):
		var s: Dictionary = _surf[part]
		var t := PackedInt32Array()
		var l: PackedInt32Array = s.lods[0]
		t.resize(l.size())
		for i in l.size():
			t[i] = s.point[l[i]]
		_ptri[part] = t
	return _ptri[part]


static var _colors := {}


## Vertex colour: R light reaching the spot (inside of mouth), G beard/scalp or gum mask, A lash cover.
func _color(part: String) -> PackedColorArray:
	if part not in ["head", "body"] and _colors.has(part):
		return _colors[part]
	var s: Dictionary = _surf[part]
	var c := PackedColorArray()
	c.resize(s.point.size())
	c.fill(Color(1, 0, 0, 0))
	if part in ["head", "body"]:
		var sc := Hair.scalp()
		var br := Hair.brow_ground(recipe) if part == "head" else PackedFloat32Array()
		var hold := Hair.hold()
		var rim := Hair.rim()
		var light := Hair.light()
		var gone := Hair.recession(recipe)
		var own := Hair.HairMap.ground(recipe.photo.get("hair", {}), points.size()) if recipe.hair.style == "photo" else PackedFloat32Array()
		for i in c.size():
			c[i].g = sc[s.point[i]] / 255.0 * smoothstep(gone - 0.05, gone + 0.16, hold[s.point[i]] / 255.0) if own.is_empty() else own[s.point[i]]
			c[i].a = rim[s.point[i]] / 255.0
			c[i].r = light[s.point[i]] / 255.0
			c[i].b = br[s.point[i]] if part == "head" else 0.0
	if part in ["mouth", "teeth"]:
		var z := -INF
		for q: int in _surf["teeth"].point:
			z = maxf(z, data.base[q].z)
		for i in c.size():
			var d: float = z - data.base[s.point[i]].z
			c[i] = Color(clampf(exp(-maxf(d - 0.004, 0.0) / 0.016), 0.02, 1.0), 0, 0)
	_colors[part] = c
	return c


func _arrays(part: String) -> Array:
	var s: Dictionary = _surf[part]
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var n: int = s.point.size()
	var v := PackedVector3Array()
	var m := PackedVector3Array()
	v.resize(n)
	m.resize(n)
	for i in n:
		v[i] = points[s.point[i]]
		m[i] = normals[s.point[i]]
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = m
	a[Mesh.ARRAY_TEX_UV] = s.uv
	a[Mesh.ARRAY_COLOR] = _color(part)
	var w := _bones(part)
	a[Mesh.ARRAY_BONES] = w[0]
	a[Mesh.ARRAY_WEIGHTS] = w[1]
	a[Mesh.ARRAY_INDEX] = s.lods[0]
	if part == "body" and not hidden.is_empty():
		a[Mesh.ARRAY_INDEX] = _visible(s.lods[0], s.point)
	return a


func _visible(t: PackedInt32Array, pt: PackedInt32Array) -> PackedInt32Array:
	var o := PackedInt32Array()
	for i in range(0, t.size(), 3):
		if not (hidden[pt[t[i]]] and hidden[pt[t[i + 1]]] and hidden[pt[t[i + 2]]]):
			o.append(t[i])
			o.append(t[i + 1])
			o.append(t[i + 2])
	return o


static func joints_height(p: PackedVector3Array) -> float:
	return Shape.stature(p)


func _put_on(worn: Dictionary) -> void:
	for m in clothes:
		m.free()
	clothes.clear()
	hidden = worn.hidden
	for g: Dictionary in worn.parts:
		var m := _part("Cloth_" + g.name)
		var am := ArrayMesh.new()
		if g.arrays[Mesh.ARRAY_INDEX].is_empty():
			continue
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, g.arrays, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
		am.surface_set_name(0, g.name)
		am.surface_set_material(0, g.material)
		m.mesh = am
		m.skin = skin
		clothes.append(m)


static var _bw := {}


func _bones(part: String) -> Array:
	if not _bw.has(part):
		_bw[part] = bones_for(_surf[part].point)
	return _bw[part]


func bones_for(pts: PackedInt32Array) -> Array:
	var b := PackedInt32Array()
	var w := PackedFloat32Array()
	b.resize(pts.size() * 8)
	w.resize(pts.size() * 8)
	for i in pts.size():
		var o := pts[i] * 8
		for k in 8:
			b[i * 8 + k] = data.bone_ids[o + k]
			w[i * 8 + k] = data.bone_weights[o + k]
	return [b, w]


func _mesh(parts: Array, shapes: bool) -> ArrayMesh:
	var am := ArrayMesh.new()
	var ex: Array = []
	if shapes:
		am.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
		for e: String in data.expressions:
			am.add_blend_shape(e)
		ex = _shape_points(parts)
	for part: String in parts:
		if _surf[part].point.is_empty():
			continue
		var bs: Array[Array] = []
		var pts: PackedInt32Array = _surf[part].point
		for e: Array in ex:
			var v := PackedVector3Array()
			var n := PackedVector3Array()
			v.resize(pts.size())
			n.resize(pts.size())
			var ep: PackedVector3Array = e[0]
			var en: PackedVector3Array = e[1]
			for i in pts.size():
				v[i] = ep[pts[i]]
				n[i] = en[pts[i]]
			bs.append([v, n, null] as Array)
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(part), bs, {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		am.surface_set_name(am.get_surface_count() - 1, part)
		am.surface_set_material(am.get_surface_count() - 1, mats[part])
	return am


func _hair_meshes() -> Array:
	var head: ArrayMesh = null
	var a := Hair.strands(self)
	if not a.is_empty():
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(0, mats.hair)
		head = m
	var fm := ArrayMesh.new()
	if with_shapes:
		fm.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
		for e: String in data.expressions:
			fm.add_blend_shape(e)
	var bm: ArrayMesh = null
	var bh := Hair.face_hair(self, "beard")
	if not bh.is_empty():
		bm = ArrayMesh.new()
		bm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, bh[0], [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		bm.surface_set_material(0, mats.beard)
	for part: String in ["brow"]:
		var f := Hair.face_hair(self, part)
		if f.is_empty():
			continue
		var bs: Array[Array] = []
		if with_shapes:
			for e: String in data.expressions:
				bs.append(_moved(f[0], f[1], f[2], data.target("expr/" + e)))
		fm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, f[0], bs)
		fm.surface_set_name(fm.get_surface_count() - 1, part)
		fm.surface_set_material(fm.get_surface_count() - 1, mats[part])
	return [head, fm if fm.get_surface_count() > 0 else null, bm]


## Shape of hairs on the skin under one expression.
func _moved(a: Array, ids: PackedInt32Array, w: PackedFloat32Array, t: Array) -> Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX].duplicate()
	if _dense.size() != points.size():
		_dense.resize(points.size())
	var idx: PackedInt32Array = t[0]
	var off: PackedVector3Array = t[1]
	for i in idx.size():
		_dense[idx[i]] = off[i]
	for i in v.size():
		v[i] += _dense[ids[i * 3]] * w[i * 3] + _dense[ids[i * 3 + 1]] * w[i * 3 + 1] + _dense[ids[i * 3 + 2]] * w[i * 3 + 2]
	for i in idx:
		_dense[i] = Vector3.ZERO
	return [v, a[Mesh.ARRAY_NORMAL], null]


var _dense := PackedVector3Array()


## Points and normals of every expression at full strength.
func _shape_points(parts: Array) -> Array:
	var out := []
	out.resize(data.expressions.size())
	for part: String in parts:
		point_triangles(part)
	var job := func(k: int) -> void:
		var nm: String = data.expressions[k]
		var t: Array = data.target("expr/" + nm)
		var v := points.duplicate()
		var idx: PackedInt32Array = t[0]
		var off: PackedVector3Array = t[1]
		for i in idx.size():
			v[idx[i]] += off[i]
		out[k] = [v, _shape_normals(v, nm, idx, parts)]
	var g := WorkerThreadPool.add_group_task(job, out.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(g)
	return out


static var _touch_lock := Mutex.new()


func _shape_normals(v: PackedVector3Array, nm: String, idx: PackedInt32Array, parts: Array) -> PackedVector3Array:
	_touch_lock.lock()
	var tr: Variant = _touch.get(nm)
	_touch_lock.unlock()
	if tr == null:
		var hit := PackedByteArray()
		hit.resize(v.size())
		for i in idx:
			hit[i] = 1
		var near := hit.duplicate()   # neighbours of moved points change their normal as well
		var all := []
		for part: String in parts:
			all.append(_ptri[part])
		for t: PackedInt32Array in all:
			for i in range(0, t.size(), 3):
				if hit[t[i]] | hit[t[i + 1]] | hit[t[i + 2]]:
					near[t[i]] = 1
					near[t[i + 1]] = 1
					near[t[i + 2]] = 1
		var list := PackedInt32Array()
		for t: PackedInt32Array in all:
			for i in range(0, t.size(), 3):
				if near[t[i]] | near[t[i + 1]] | near[t[i + 2]]:
					list.append(t[i])
					list.append(t[i + 1])
					list.append(t[i + 2])
		var pt := PackedInt32Array()
		for i in near.size():
			if near[i]:
				pt.append(i)
		tr = [list, pt]
		_touch_lock.lock()
		_touch[nm] = tr
		_touch_lock.unlock()
	var acc := normals.duplicate()
	var li: PackedInt32Array = tr[0]
	var pts: PackedInt32Array = tr[1]
	for i in pts:
		acc[i] = Vector3.ZERO
	for i in range(0, li.size(), 3):
		var a := v[li[i]]
		var c := (v[li[i + 2]] - a).cross(v[li[i + 1]] - a)
		acc[li[i]] += c
		acc[li[i + 1]] += c
		acc[li[i + 2]] += c
	for i in pts:
		acc[i] = acc[i].normalized()
	return acc


## Expression by name -> 0..1. Also drives the wrinkle maps.
func set_expression(e: Dictionary) -> void:
	expression = e
	if face.mesh == null or face.mesh.get_blend_shape_count() == 0:
		return
	for i in face.mesh.get_blend_shape_count():
		face.set_blend_shape_value(i, clampf(e.get(String(face.mesh.get_blend_shape_name(i)), 0.0), -0.3, 1.7 if String(face.mesh.get_blend_shape_name(i)).begins_with("brow") else 1.35))
	if face_hair.mesh != null and face_hair.mesh.get_blend_shape_count() > 0:
		for i in face_hair.mesh.get_blend_shape_count():
			face_hair.set_blend_shape_value(i, face.get_blend_shape_value(i))
	if beard.mesh != null:
		var im := Hair.beard_moves(e)
		if _beard_moves == null or _beard_moves.get_height() != im.get_height():
			_beard_moves = ImageTexture.create_from_image(im)
			mats.beard.set_shader_parameter("moves", _beard_moves)
			mats.beard.set_shader_parameter("on_face", true)
		else:
			_beard_moves.update(im)
	mats.head.set_shader_parameter("face_wrinkle", wrinkles_of(e))


var _beard_moves: ImageTexture


## Expressions move the beard in the resting head; the head itself turns.
func _turn_beard() -> void:
	if beard.mesh != null:
		var b := skeleton.find_bone("Head")
		mats.beard.set_shader_parameter("turn", skeleton.get_bone_global_pose(b).basis * binds["Head"].basis.inverse())


static func wrinkles_of(e: Dictionary) -> Vector4:
	var g := func(n: String) -> float: return (e.get(n + "_L", 0.0) + e.get(n + "_R", 0.0)) * 0.5
	return Vector4(
		clampf(g.call("browInnerUp") * 0.5 + g.call("browOuterUp") * 0.6, 0, 1),
		clampf(g.call("browDown") * 0.9 + g.call("noseSneer") * 0.35, 0, 1),
		clampf(g.call("eyeSquint") * 0.45 + g.call("cheekSquint") * 0.6 + g.call("eyeBlink") * 0.1 + g.call("mouthSmile") * 0.3, 0, 1),
		clampf(g.call("mouthSmile") * 0.9 + g.call("mouthStretch") * 0.4 + g.call("noseSneer") * 0.5 + g.call("mouthUpperUp") * 0.4, 0, 1))


## Pose by bone name -> local rotation (or Transform3D for the hips).
func set_pose(p: Dictionary) -> void:
	for n: String in p:
		var b := skeleton.find_bone(n)
		if b < 0:
			continue
		if p[n] is Quaternion:
			skeleton.set_bone_pose_rotation(b, p[n])
		elif p[n] is Transform3D:
			skeleton.set_bone_pose_position(b, p[n].origin)
			skeleton.set_bone_pose_rotation(b, p[n].basis.get_rotation_quaternion())
	Rig.solve_helpers(skeleton, _helper_cache)


func a_pose() -> void:
	set_pose(Rig.a_pose(binds))


func show_pose(p: RefCounted, root := Transform3D.IDENTITY) -> Dictionary:
	return Motion.apply(skeleton, p, fitted, _helper_cache, root, true)


## Shows a moment of a performance (performance.gd).
func show_moment(perf: RefCounted, t: float) -> Dictionary:
	var e: Dictionary = perf.evaluate(t, fitted)
	var s := Motion.solve(e.pose, fitted)
	Motion.to_rest(s, e.pose, fitted)
	Motion.to_touch(s, e.pose, fitted)
	for g: Dictionary in e.reach:
		var i := Motion.bone("LeftHand" if g.side == 0 else "RightHand")
		var b := Basis.from_euler(g.euler * (PI / 180.0)) * Basis(s.g[i]) if g.euler != Vector3.ZERO else Basis(s.g[i])
		Motion.reach(s, fitted, g.side, Transform3D(b, g.at), g.weight, g.euler != Vector3.ZERO)
		e.pose.touch[2] *= 1.0 - float(g.weight)      # a hand that is wanted elsewhere lets go of the other one
	Motion.to_lap(s, fitted)
	Motion.keep_out(s, fitted, e.pose)
	Motion.clasp(s, e.pose, fitted)
	Motion.to_head(s, fitted)
	Motion.write(skeleton, s, fitted, _helper_cache, e.root)
	look(e.eyes[0], e.eyes[1])
	for k: String in recipe.expression:      # the resting face of the person stays below everything else
		e.expression[k] = clampf(maxf(e.expression.get(k, 0.0), recipe.expression[k]), 0.0, 1.2)
	set_expression(e.expression)
	return e


## Turns the eyeballs: degrees to the left of the person and up.
func look(left: Vector2, right: Vector2) -> void:
	for i in 2:
		var b := skeleton.find_bone(["LeftEye", "RightEye"][i])
		if b < 0:
			continue
		var a: Vector2 = [left, right][i]
		var h := skeleton.get_bone_global_rest(skeleton.get_bone_parent(b)).basis.get_rotation_quaternion()
		var d := Quaternion(Vector3.UP, deg_to_rad(a.x)) * Quaternion(Vector3.RIGHT, deg_to_rad(-a.y))
		skeleton.set_bone_pose_rotation(b, (h.inverse() * d * h) * skeleton.get_bone_rest(b).basis.get_rotation_quaternion())

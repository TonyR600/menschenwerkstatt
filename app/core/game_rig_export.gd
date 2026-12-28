extends RefCounted
## Turns the light model of a person into one for the small game rig (addons/menschen/game_rig.gd).
## The body is brought into the rest pose of that rig, joint onto joint, and scaled to its height, so that motions made
## for the rig fit every person. Shoulders and hips keep the width of the person.

const Small := preload("res://addons/menschen/game_rig.gd")
const GameModel := preload("game_model.gd")
const TURN := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1))

## left half of the joints; the right side is the mirrored one unless a profile file is given
const REST_FILE := "res://data/game_rig.json"

## our bone -> small bones and shares
static var _map := _table()


static func _table() -> Dictionary:
	var m := {Root = [[0, 1.0]], Hips = [[0, 1.0]], Spine = [[1, 1.0]], Chest = [[2, 1.0]], UpperChest = [[3, 1.0]],
		Neck = [[4, 1.0]], NeckTwist = [[4, 0.5], [5, 0.5]], Head = [[5, 1.0]], LeftEye = [[5, 1.0]], RightEye = [[5, 1.0]]}
	for k in 2:
		var s: String = ["Left", "Right"][k]
		var a := 6 + k * 4
		var l := 14 + k * 4
		var t := 22 + k
		m[s + "Shoulder"] = [[a, 1.0]]
		m[s + "ShoulderLow"] = [[a, 0.75], [a + 1, 0.25]]
		m[s + "ShoulderHalf"] = [[a, 0.5], [a + 1, 0.5]]
		m[s + "ShoulderTop"] = [[a, 0.25], [a + 1, 0.75]]
		for q: String in ["UpperArm", "UpperArmRoll0", "UpperArmRoll1"]:
			m[s + q] = [[a + 1, 1.0]]
		m[s + "ElbowHalf"] = [[a + 1, 0.5], [a + 2, 0.5]]
		m[s + "LowerArm"] = [[a + 2, 1.0]]
		m[s + "LowerArmRoll1"] = [[t, 1.0]]
		m[s + "LowerArmRoll2"] = [[t, 1.0]]
		m[s + "WristHalf"] = [[t, 0.5], [a + 3, 0.5]]
		m[s + "Hand"] = [[a + 3, 1.0]]
		m[s + "HipHalf"] = [[0, 0.5], [l, 0.5]]
		for q: String in ["UpperLeg", "UpperLegRoll0", "UpperLegRoll1"]:
			m[s + q] = [[l, 1.0]]
		m[s + "KneeHalf"] = [[l, 0.5], [l + 1, 0.5]]
		m[s + "LowerLeg"] = [[l + 1, 1.0]]
		m[s + "AnkleHalf"] = [[l + 1, 0.5], [l + 2, 0.5]]
		m[s + "Foot"] = [[l + 2, 1.0]]
		m[s + "Toes"] = [[l + 3, 1.0]]
		var f := 24 + k * 15
		for i in 5:
			var n: String = ["Thumb", "Index", "Middle", "Ring", "Little"][i]
			var seg := ["Metacarpal", "Proximal", "Distal"] if i == 0 else ["Proximal", "Intermediate", "Distal"]
			for q in 3:
				m[s + n + seg[q]] = [[f + i * 3 + q, 1.0]]
	return m


static func standard() -> PackedVector3Array:
	return _read(JSON.parse_string(FileAccess.get_file_as_string(REST_FILE)).rest)


static func _read(l: Array) -> PackedVector3Array:
	var o := PackedVector3Array()
	for q: Array in l:
		o.append(Vector3(q[0], q[1], q[2]))
	return o


## Joint name of ours at a small bone.
static func _joint(i: int) -> String:
	for n: String in _map:
		if _map[n][0][0] == i and _map[n][0][1] == 1.0 and n != "Root" and not "Roll" in n and not n.ends_with("Eye"):
			return n
	return ""


## For every small bone the affine move of our bind pose, and the rest positions for this person.
static func fit(fig: Node3D, target := standard()) -> Dictionary:
	var own := PackedVector3Array()
	own.resize(54)
	for i in 54:
		var n := _joint(i)
		if n != "":
			own[i] = TURN * (fig.joints[n] as Vector3)
	for k in 2:
		own[22 + k] = own[8 + k * 4].lerp(own[9 + k * 4], 0.55)
	var crown := 0.0
	for p: Vector3 in fig.points:
		crown = maxf(crown, p.y)
	# as tall as the rig asks for: judged by the joints, since hair and shoes differ
	var size: float = (target[5].y - (target[16].y + target[20].y) * 0.5) / (own[5].y - (own[16].y + own[20].y) * 0.5)
	var rest := target.duplicate()
	for k in 2:
		var a := 6 + k * 4
		var side: float = [-1.0, 1.0][k]
		var dx := clampf((absf(own[a + 1].x) * size - absf(target[a + 1].x)), -0.03, 0.035) * side
		for i in [a + 1, a + 2, a + 3, 22 + k]:
			rest[i].x += dx
		for i in 15:
			rest[24 + k * 15 + i].x += dx
		rest[a].x += dx * 0.25
		var hx := clampf((absf(own[14 + k * 4].x) * size - absf(target[14 + k * 4].x)), -0.02, 0.02) * side
		for i in 4:
			rest[14 + k * 4 + i].x += hx
	# the trunk moves as one piece, from the hip joints to the shoulder joints; the neck closes the gap to the head
	var m: Array[Transform3D] = []
	m.resize(54)
	var low := (own[14].y + own[18].y) * 0.5
	var high := (own[7].y + own[11].y) * 0.5
	var low_to := (rest[14].y + rest[18].y) * 0.5
	var up := ((rest[7].y + rest[11].y) * 0.5 - low_to) / (high - low)
	var back := ((rest[7].z + rest[11].z + rest[14].z + rest[18].z) - (own[7].z + own[11].z + own[14].z + own[18].z) * size) * 0.25
	for i in 4:
		m[i] = Transform3D(Basis.from_scale(Vector3(size, up, size)), Vector3(0, low_to - low * up, back))
	var neck := m[3] * own[4]
	var long := (rest[5].y - neck.y) / (own[5].y - own[4].y)
	m[4] = Transform3D(Basis.from_scale(Vector3(size, long, size)), Vector3(0, neck.y - own[4].y * long, back))
	m[5] = Transform3D(Basis.from_scale(Vector3(size, size, size)), Vector3(0, rest[5].y - own[5].y * size, back))
	for k in 2:
		var a := 6 + k * 4
		m[a] = _move(own[a], own[a + 1], rest[a], rest[a + 1], Basis.IDENTITY, size)
		m[a].origin = (m[a] * own[a + 1] - m[a].basis * own[a + 1]) + (rest[a + 1] - m[a] * own[a + 1])      # shoulder joint exactly
		m[a + 1] = _move(own[a + 1], own[a + 2], rest[a + 1], rest[a + 2], Basis.IDENTITY, size)
		var ra := m[a + 1].basis.orthonormalized()
		m[a + 2] = _move(own[a + 2], own[a + 3], rest[a + 2], rest[a + 3], ra, size)
		var f := 24 + k * 15
		var hand := _frame(own[f + 6] - own[a + 3], own[f + 3] - own[f + 12])
		var there := _frame(rest[f + 6] - rest[a + 3], rest[f + 3] - rest[f + 12])
		var rh := there * hand.inverse()
		var reach := rest[a + 3].distance_to(rest[f + 6]) / own[a + 3].distance_to(own[f + 6])
		m[a + 3] = _place(own[a + 3], rest[a + 3], rh, own[f + 6] - own[a + 3], reach, lerpf(size, reach, 0.5))
		# half of the turn between forearm and hand
		var rf := m[a + 2].basis * Basis.from_scale(Vector3.ONE / m[a + 2].basis.get_scale())
		var axis := (rest[a + 3] - rest[a + 2]).normalized()
		var d := (rh * rf.orthonormalized().inverse()).get_rotation_quaternion()
		var tw := _about(d, axis)
		var half := Transform3D(Basis(Quaternion.IDENTITY.slerp(tw, 0.5)), Vector3.ZERO)
		m[22 + k] = Transform3D(Basis.IDENTITY, rest[a + 2]) * half * Transform3D(Basis.IDENTITY, -rest[a + 2]) * m[a + 2]
		for i in 5:
			var r := rh
			for q in 3:
				var j := f + i * 3 + q
				if q < 2:
					m[j] = _move(own[j], own[j + 1], rest[j], rest[j + 1], r, lerpf(size, reach, 0.5))
					r = Basis(Quaternion((r * (own[j + 1] - own[j])).normalized(), (rest[j + 1] - rest[j]).normalized())) * r
				else:
					m[j] = _place(own[j], rest[j], r, own[j] - own[j - 1], reach, lerpf(size, reach, 0.5))
		var l := 14 + k * 4
		m[l] = _move(own[l], own[l + 1], rest[l], rest[l + 1], Basis.IDENTITY, size)
		var rl := Basis(Quaternion((own[l + 1] - own[l]).normalized(), (rest[l + 1] - rest[l]).normalized()))
		m[l + 1] = _move(own[l + 1], own[l + 2], rest[l + 1], rest[l + 2], rl, size)
		# feet stay flat: turned and stretched along the ground only
		var u := own[l + 3] - own[l + 2]
		var v := rest[l + 3] - rest[l + 2]
		u.y = 0.0
		v.y = 0.0
		var flat := Basis(Quaternion(u.normalized(), v.normalized()))
		var b := flat * Basis.from_scale(Vector3(size, rest[l + 2].y / own[l + 2].y, size))
		m[l + 2] = Transform3D(b, rest[l + 2] - b * own[l + 2])
		m[l + 3] = m[l + 2]
	if OS.is_stdout_verbose():
		print("size ", size, " trunk ", up, " neck ", long)
	return {move = m, rest = rest, size = size, crown = crown}


## A motion on the small rig, 30 pictures a second. The figure is left in the last pose.
static func motion(fig: Node3D, perf: RefCounted, f: Dictionary, faces := true) -> Animation:
	const FPS := 30.0
	var sk: Skeleton3D = fig.skeleton
	var rest: PackedVector3Array = f.rest
	var bone := PackedInt32Array()
	var undo: Array[Basis] = []      # the turn from our bind pose into the rest pose of the rig is taken back first
	for i in 54:
		var n = _joint(i) if i < 22 or i > 23 else ["Left", "Right"][i - 22] + "LowerArmRoll1"
		bone.append(sk.find_bone(n))
		undo.append(_bind(fig.skin, sk, bone[i]).basis.orthonormalized() * TURN * _turn_of(f.move[i].basis).inverse())
	var start := PackedVector3Array()
	for i in [0, 14, 16, 18, 20]:
		start.append(TURN * _bind(fig.skin, sk, bone[i]).affine_inverse().origin)
	var k: float = (rest[14].y - rest[16].y) / (start[1].y - start[2].y)      # as the legs, so are the steps
	var len: float = perf.length()
	var n := maxi(1, int(round(len * FPS)))
	var rot := []
	for i in 54:
		rot.append([])
	var hips := []
	var ex := {}
	for q in n + 1:
		var e: Dictionary = fig.show_moment(perf, minf(q / FPS, len))
		var g: Array[Basis] = []
		var x := PackedVector3Array()
		for i in 54:
			g.append((TURN * sk.get_bone_global_pose(bone[i]).basis * undo[i]).orthonormalized())
			var p: int = Small.PARENTS[i]
			if p < 0:
				x.append(TURN * sk.get_bone_global_pose(bone[0]).origin * k + g[0] * (rest[0] - start[0] * k))      # also when lying
			else:
				x.append(x[p] + g[p] * (rest[i] - rest[p]))
		hips.append(x[0])
		for side in 2:      # the soles come down where they do on the person
			var l := 14 + side * 4
			var a: Vector3 = TURN * sk.get_bone_global_pose(bone[l + 2]).origin
			_leg(g, x, rest, l, a * k + g[l + 2] * Vector3(0, rest[l + 2].y - start[2 + side * 2].y * k, 0))
		for i in 54:
			var p: int = Small.PARENTS[i]
			rot[i].append((g[i] if p < 0 else g[p].inverse() * g[i]).get_rotation_quaternion())
		if faces:
			for s: String in e.expression:
				if not ex.has(s):
					ex[s] = PackedFloat32Array()
					ex[s].resize(n + 1)
				ex[s][q] = clampf(e.expression[s], 0.0, 1.2)
	var a := Animation.new()
	a.length = n / FPS
	a.loop_mode = Animation.LOOP_LINEAR if perf.loops() else Animation.LOOP_NONE
	var t := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(t, ".:" + Small.NAMES[0])
	for q in n + 1:
		a.position_track_insert_key(t, q / FPS, hips[q])
	for i in 54:
		t = a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(t, ".:" + Small.NAMES[i])
		for q in n + 1:
			a.rotation_track_insert_key(t, q / FPS, rot[i][q])
	for s: String in ex:
		if Array(ex[s]).max() < 0.01:
			continue
		t = a.add_track(Animation.TYPE_BLEND_SHAPE)
		a.track_set_path(t, "Face_LOD0:" + s)
		for q in n + 1:
			if q == 0 or q == n or absf(ex[s][q] * 2.0 - ex[s][q - 1] - ex[s][q + 1]) > 0.002:
				a.blend_shape_track_insert_key(t, q / FPS, ex[s][q])
	return a


static func _bind(skin: Skin, sk: Skeleton3D, b: int) -> Transform3D:
	for i in skin.get_bind_count():
		if skin.get_bind_bone(i) == b or String(skin.get_bind_name(i)) == sk.get_bone_name(b):
			return skin.get_bind_pose(i)
	return sk.get_bone_global_rest(b).affine_inverse()


## The turn in a basis that also stretches.
static func _turn_of(b: Basis) -> Basis:
	for i in 12:
		var c := b.inverse().transposed()
		b = Basis((b.x + c.x) * 0.5, (b.y + c.y) * 0.5, (b.z + c.z) * 0.5)
	return b.orthonormalized()


## Brings the ankle to a place, the knee stays in its plane.
static func _leg(g: Array[Basis], x: PackedVector3Array, rest: PackedVector3Array, l: int, to: Vector3) -> void:
	var a := rest[l].distance_to(rest[l + 1])
	var b := rest[l + 1].distance_to(rest[l + 2])
	var d := to - x[l]
	var far := clampf(d.length(), absf(a - b) + 0.01, (a + b) * 0.9995)
	d = d.normalized()
	var side := x[l + 1] - x[l]
	side = side - d * side.dot(d)
	if side.length() < 0.002:
		side = g[0] * Vector3(0, 0, -1)
		side -= d * side.dot(d)
	var along := (a * a + far * far - b * b) / (2.0 * far)
	var knee := x[l] + d * along + side.normalized() * sqrt(maxf(a * a - along * along, 0.0))
	var foot := x[l] + d * far
	g[l] = Basis(Quaternion((x[l + 1] - x[l]).normalized(), (knee - x[l]).normalized())) * g[l]
	g[l + 1] = Basis(Quaternion((x[l + 2] - x[l + 1]).normalized(), (foot - knee).normalized())) * g[l + 1]
	x[l + 1] = knee
	x[l + 2] = foot


static func _about(d: Quaternion, axis: Vector3) -> Quaternion:
	var p := axis * Vector3(d.x, d.y, d.z).dot(axis)
	var q := Quaternion(p.x, p.y, p.z, d.w)
	return q.normalized() if q.length_squared() > 1e-8 else Quaternion.IDENTITY


static func _frame(y: Vector3, x: Vector3) -> Basis:
	y = y.normalized()
	x = (x - y * x.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


## Segment a-b onto c-d: turned from r the short way, as long as there, wide scaled across.
static func _move(a: Vector3, b: Vector3, c: Vector3, d: Vector3, r: Basis, wide: float) -> Transform3D:
	var turn := Basis(Quaternion((r * (b - a)).normalized(), (d - c).normalized())) * r
	return _place(a, c, turn, b - a, c.distance_to(d) / a.distance_to(b), wide)


static func _place(a: Vector3, c: Vector3, turn: Basis, along: Vector3, long: float, wide: float) -> Transform3D:
	var n := along.normalized()
	var k := long - wide
	var s := Basis(Vector3(wide, 0, 0) + n * n.x * k, Vector3(0, wide, 0) + n * n.y * k, Vector3(0, 0, wide) + n * n.z * k)
	var b := turn * s
	return Transform3D(b, c - b * a)


## root: what game_model.gd made. Returns the resource to save.
static func convert(fig: Node3D, root: Node3D, target := standard(), small_textures := true, motions := []) -> Resource:
	var f := fit(fig, target)
	var parts := {}
	var mats := {}
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		parts[String(mi.name)] = _mesh(mi, f.move, mats, small_textures)
	var o := Resource.new()
	var r: RefCounted = fig.recipe
	o.set_meta("parts", parts)
	o.set_meta("rest", f.rest)
	if not motions.is_empty():
		var l := {}
		for p: RefCounted in motions:
			l[p.name] = motion(fig, p, f, parts.has("Face_LOD0") and parts.Face_LOD0.get_blend_shape_count() > 0)
		o.set_meta("motions", l)
	o.set_meta("info", {name = r.name, sex = r.sex, age = r.age, scale = 1.0 / f.size, tall = f.crown})
	return o


static func _mesh(mi: MeshInstance3D, move: Array[Transform3D], mats: Dictionary, small: bool) -> ArrayMesh:
	var src: ArrayMesh = mi.mesh
	var out := ArrayMesh.new()
	out.resource_name = src.resource_name
	var shapes := src.get_blend_shape_count()
	if shapes > 0:
		out.blend_shape_mode = src.blend_shape_mode
		for i in shapes:
			out.add_blend_shape(src.get_blend_shape_name(i))
	var normal: Array[Basis] = []
	for t in move:
		normal.append(t.basis.inverse().transposed())
	var binds := []
	for i in mi.skin.get_bind_count():
		var n := String(mi.skin.get_bind_name(i))
		if n == "":
			n = (mi.get_parent() as Skeleton3D).get_bone_name(mi.skin.get_bind_bone(i))
		assert(_map.has(n), "bone without place in the small rig: " + n)
		binds.append(_map[n])
	for s in src.get_surface_count():
		var a := src.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ib: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var iw: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var ob := PackedInt32Array()
		var ow := PackedFloat32Array()
		ob.resize(v.size() * 4)
		ow.resize(v.size() * 4)
		var mv: Array[Transform3D] = []
		var mn: Array[Basis] = []
		mv.resize(v.size())
		mn.resize(v.size())
		for i in v.size():
			var w := {}
			for j in 4:
				var x := iw[i * 4 + j]
				if x > 0.0:
					for q: Array in binds[ib[i * 4 + j]]:
						w[q[0]] = w.get(q[0], 0.0) + x * q[1]
			var ks := w.keys()
			ks.sort_custom(func(p: int, q: int) -> bool: return w[p] > w[q])
			var sum := 0.0
			for j in mini(4, ks.size()):
				sum += w[ks[j]]
			var t := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
			var nb := Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
			for j in mini(4, ks.size()):
				var x: float = w[ks[j]] / sum
				ob[i * 4 + j] = ks[j]
				ow[i * 4 + j] = x
				var g := move[ks[j]]
				var h := normal[ks[j]]
				t.basis.x += g.basis.x * x
				t.basis.y += g.basis.y * x
				t.basis.z += g.basis.z * x
				t.origin += g.origin * x
				nb.x += h.x * x
				nb.y += h.y * x
				nb.z += h.z * x
			t.basis = t.basis * TURN
			mv[i] = t
			mn[i] = nb * TURN
		a[Mesh.ARRAY_BONES] = ob
		a[Mesh.ARRAY_WEIGHTS] = ow
		_moved(a, mv, mn)
		GameModel._tangents(a)
		var bs: Array[Array] = []
		if shapes > 0:
			for b: Array in src.surface_get_blend_shape_arrays(s):
				var c := [b[0], b[1], null]
				_moved(c, mv, mn)
				c[2] = a[Mesh.ARRAY_TANGENT]
				bs.append(c)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, bs)
		out.surface_set_name(s, src.surface_get_name(s))
		var m := src.surface_get_material(s)
		if not mats.has(m):
			mats[m] = _material(m, small)
		out.surface_set_material(s, mats[m])
	out.custom_aabb = AABB(Vector3(-1.2, -0.4, -1.3), Vector3(2.4, 2.7, 2.9))
	return out


static func _moved(a: Array, mv: Array[Transform3D], mn: Array[Basis]) -> void:
	var v: PackedVector3Array = a[0]
	var n: PackedVector3Array = a[1]
	for i in v.size():
		v[i] = mv[i] * v[i]
		n[i] = (mn[i] * n[i]).normalized()
	a[0] = v
	a[1] = n


## Same material with pictures the graphics card reads directly: a quarter of the memory.
static func _material(m: StandardMaterial3D, small: bool) -> StandardMaterial3D:
	var o := m.duplicate() as StandardMaterial3D
	if not small:
		return o
	for k: String in ["albedo_texture", "normal_texture", "roughness_texture", "ao_texture"]:
		var t: Texture2D = o.get(k)
		if t == null or (k == "ao_texture" and t == m.roughness_texture):
			continue
		var im := t.get_image()
		if not im.is_compressed():
			im.generate_mipmaps(k == "normal_texture")
			im.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_NORMAL if k == "normal_texture" else (Image.COMPRESS_SOURCE_SRGB if k == "albedo_texture" else Image.COMPRESS_SOURCE_GENERIC))
		var n := ImageTexture.create_from_image(im)
		n.resource_name = t.resource_name
		o.set(k, n)
		if k == "roughness_texture" and m.ao_texture == m.roughness_texture:
			o.ao_texture = n
	return o

extends RefCounted
## Library of motions (motion.mwd plus the user's own) and everything that turns a pose into bone positions.

const Pose := preload("pose.gd")
const Rig := preload("rig.gd")
const Hands := preload("hands.gd")
const PATH := "res://data/motion.mwd"

static var _head: Dictionary
static var _file: PackedByteArray
static var _start := 0
static var _clips := {}
static var _bones: PackedStringArray
static var _pairs: PackedInt32Array
static var _index := {}


static func open() -> Dictionary:
	if _head.is_empty():
		_file = FileAccess.get_file_as_bytes(PATH)
		var n := _file.decode_u32(4)
		_head = JSON.parse_string(_file.slice(8, 8 + n).get_string_from_utf8())
		_start = 8 + n
		_bones = PackedStringArray(_head.bones)
		for i in _bones.size():
			_index[_bones[i]] = i
		for b in _bones:
			var o := b.replace("Left", "Right") if b.begins_with("Left") else b.replace("Right", "Left")
			_pairs.append(_index[o])
	return _head


static func bones() -> PackedStringArray:
	open()
	return _bones


static func bone(n: String) -> int:
	open()
	return _index.get(n, -1)


static func pairs() -> PackedInt32Array:
	open()
	return _pairs


static func names(tag := "") -> PackedStringArray:
	var o := PackedStringArray()
	for n: String in open().clips:
		if tag == "" or _head.clips[n].tag == tag:
			o.append(n)
	return o


static func info(n: String) -> Dictionary:
	return open().clips.get(n, {})


static func length(n: String) -> float:
	var c := info(n)
	return (float(c.frames) - 1.0) / float(_head.fps) if not c.is_empty() else 0.0


static func _block(r: Array) -> PackedByteArray:
	var a := _start + int(r[0])
	return _file.slice(a, a + int(r[1])).decompress(int(r[2]), FileAccess.COMPRESSION_DEFLATE)


static func clip(n: String) -> Dictionary:
	if not _clips.has(n):
		var h: Dictionary = open().clips[n]
		var raw := _block(h.rot)
		var rot: Array[Quaternion] = []
		rot.resize(raw.size() / 8)
		for i in rot.size():
			rot[i] = Quaternion(raw.decode_s16(i * 8) / 32767.0, raw.decode_s16(i * 8 + 2) / 32767.0, raw.decode_s16(i * 8 + 4) / 32767.0, raw.decode_s16(i * 8 + 6) / 32767.0).normalized()
		var c := {frames = int(h.frames), loop = bool(h.loop), speed = Vector3(h.speed[0], h.speed[1], h.speed[2]), rot = rot,
			hips = _block(h.hips).to_vector3_array(), ankle = _block(h.ankle).to_vector3_array(), contact = _block(h.contact), phase = 0.0}
		# runners make a loose fist and lean into their way; the sources were recorded on short tracks and stand too upright
		var pace: float = c.speed.length()
		if pace > 1.9 and c.speed.z > absf(c.speed.x):
			c.hand = ["loose", 0.9]
			c.lean = clampf((pace - 1.2) * 3.2, 2.0, 9.0)
		elif c.loop:
			c.hand = ["relaxed", 0.65]
		# phase 0 = left foot touches down
		if c.loop:
			var m: int = c.frames - 1
			for i in m:
				if c.contact[i * 2] and not c.contact[((i + m - 1) % m) * 2]:
					c.phase = i / float(m)
					break
		_clips[n] = c
	return _clips[n]


## Pose of a clip. t in seconds; loops repeat, others stay at their end.
static func sample(n: String, t: float) -> Pose:
	var c := clip(n)
	var f: float = t * _head.fps
	var last: int = c.frames - 1
	f = fposmod(f, last) if c.loop else clampf(f, 0.0, last)
	return at_frame(c, f)


static func at_frame(c: Dictionary, f: float) -> Pose:
	var last: int = c.frames - 1
	var i := mini(int(f), last - 1)
	var u := f - i
	var p := Pose.new()
	var nb := _bones.size()
	p.rot.resize(nb)
	var r: Array[Quaternion] = c.rot
	for k in nb:
		p.rot[k] = r[i * nb + k].slerp(r[(i + 1) * nb + k], u)
	p.hips = c.hips[i].lerp(c.hips[i + 1], u)
	for s in 2:
		p.ankle[s] = c.ankle[i * 2 + s].lerp(c.ankle[i * 2 + 2 + s], u)
		p.contact[s] = lerpf(1.0 if c.contact[i * 2 + s] else 0.0, 1.0 if c.contact[i * 2 + 2 + s] else 0.0, u)
	p.speed = c.speed
	if c.has("hand"):
		for s: String in ["Left", "Right"]:
			Hands.set_hand(p, s, Hands.SHAPES[c.hand[0]], c.hand[1])
	if c.has("lean"):
		Gait().bend(p, c.lean, 0.0)
	return p


static func Gait() -> GDScript:
	return load("res://core/gait.gd")


## Measures of a figure that poses need.
static func fit(sk: Skeleton3D) -> Dictionary:
	open()
	var o := {bone = PackedInt32Array(), parent = PackedInt32Array(), off = PackedVector3Array(), root = sk.find_bone("Root")}
	for b in _bones:
		var i := sk.find_bone(b)
		o.bone.append(i)
		o.off.append(sk.get_bone_rest(i).origin if i >= 0 else Vector3.ZERO)
		o.parent.append(_index.get(sk.get_bone_name(sk.get_bone_parent(i)), -1) if i >= 0 else -1)
	o.lift = float(sk.get_meta("lift", 0.0))
	o.hip = sk.get_bone_global_rest(sk.find_bone("LeftUpperLeg")).origin.y - o.lift
	o.ankle = [sk.get_bone_global_rest(sk.find_bone("LeftFoot")).origin.y, sk.get_bone_global_rest(sk.find_bone("RightFoot")).origin.y]
	o.legs = []
	for s: String in ["Left", "Right"]:
		var u: int = _index[s + "UpperLeg"]
		var l: int = _index[s + "LowerLeg"]
		var f: int = _index[s + "Foot"]
		o.legs.append([u, l, f, o.off[l].length(), o.off[f].length(), true])
	o.arms = []
	for s: String in ["Left", "Right"]:
		var u: int = _index[s + "UpperArm"]
		var l: int = _index[s + "LowerArm"]
		var f: int = _index[s + "Hand"]
		o.arms.append([u, l, f, o.off[l].length(), o.off[f].length(), false])
	return o


## Where the ankles are by the turns of the bones alone, in hip heights.
static func ankles(p: Pose, m: Dictionary) -> Array[Vector3]:
	var o: Array[Vector3] = []
	for l: Array in m.legs:
		var chain := []
		var i: int = l[2]
		while i > 0:
			chain.push_front(i)
			i = m.parent[i]
		var g := p.rot[0]
		var x := Vector3.ZERO
		for k: int in chain:
			x += g * m.off[k]
			g *= p.rot[k]
		o.append(x / m.hip)
	return o


## Global turns and places of all bones for a pose.
static func solve(p: Pose, m: Dictionary, planted := true) -> Dictionary:
	var nb := _bones.size()
	var g: Array[Quaternion] = []
	var x := PackedVector3Array()
	g.resize(nb)
	x.resize(nb)
	var base = p.hips * m.hip + Vector3(0, m.lift, 0)
	var rot := p.rot.duplicate()
	var fk := func(from: int) -> void:
		for i in range(from, nb):
			var q: int = m.parent[i]
			if q < 0:
				g[i] = rot[i]
				x[i] = base
			else:
				g[i] = g[q] * rot[i]
				x[i] = x[q] + g[q] * m.off[i]
	fk.call(0)
	# the shoulder girdle sinks when the arm hangs down
	for s in 2:
		var u: int = m.arms[s][0]
		var sh: int = m.parent[u]
		var arm := (x[m.arms[s][1]] - x[u]).normalized()
		var up := (x[_index.Neck] - x[_index.Chest]).normalized()
		var drop := 8.0 * smoothstep(0.35, 0.95, -arm.dot(up))
		if drop > 0.0:
			var ax := (x[u] - x[sh]).cross(up).normalized()
			var keep := g[u]
			g[sh] = (Quaternion(ax, -deg_to_rad(drop)) * g[sh]).normalized()
			rot[sh] = (g[m.parent[sh]].inverse() * g[sh]).normalized()
			rot[u] = (g[sh].inverse() * keep).normalized()
	fk.call(0)
	if planted:
		var goal: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
		var drop := 0.0
		for s in 2:
			var l: Array = m.legs[s]
			goal[s] = p.ankle[s] * m.hip
			goal[s].y += m.ankle[s] - _head.ankle * m.hip / _head.hip
			var d := x[l[0]] - goal[s]
			var reach: float = (l[3] + l[4]) * 0.9985
			if d.length() > reach:       # knees never snap straight: the pelvis comes down instead
				var flat := Vector2(d.x, d.z).length()
				if flat < reach:
					drop = maxf(drop, d.y - sqrt(reach * reach - flat * flat))
		if drop > 0.0:
			drop = minf(drop, 0.12)
			for i in nb:
				x[i].y -= drop
			base.y -= drop
		for s in 2:
			_limb(rot, g, x, m, m.legs[s], goal[s])
		# a foot in the air does not curl its toes up
		var pr := Rig.profile()
		for s in 2:
			var f: int = m.legs[s][2]
			var o: int = _index["LeftToes" if s == 0 else "RightToes"]
			var qf: Quaternion = Quaternion(pr["LeftFoot"].global).inverse()
			var qt: Quaternion = Quaternion(pr["LeftToes"].global).inverse()
			var ff := (g[f] * qf * Vector3(0, 0, 1)).normalized()
			var tf := (g[o] * qt * Vector3(0, 0, 1)).normalized()
			var pitch := asin(clampf(ff.y, -1, 1))
			var up := asin(clampf(tf.y, -1, 1)) - pitch
			var most := maxf(0.07, -pitch + 0.07)
			if up > most:
				g[o] = (Quaternion.IDENTITY.slerp(Quaternion(tf, ff), (up - most) / up) * g[o]).normalized()
				rot[o] = (g[f].inverse() * g[o]).normalized()
		# feet and toes after the legs moved
		for i in nb:
			var q: int = m.parent[i]
			if q >= 0:
				x[i] = x[q] + g[q] * m.off[i]
	return {rot = rot, g = g, x = x, base = base}


## Two-bone solver for leg or arm. l = [upper, lower, end, length, length]. The end keeps its turn in space.
static func _limb(rot: Array[Quaternion], g: Array[Quaternion], x: PackedVector3Array, m: Dictionary, l: Array, goal: Vector3) -> void:
	var u: int = l[0]
	var k: int = l[1]
	var f: int = l[2]
	var a: float = l[3]
	var b: float = l[4]
	var end := g[f]
	var top := x[u]
	var to := goal - top
	var d := clampf(to.length(), absf(a - b) + 0.01, (a + b) * 0.9995)
	var dir := to.normalized()
	var old := (x[k] - top).normalized()
	# the joint keeps pointing where it points; a straight limb bends about its hinge
	var pole := x[k] - top
	pole -= dir * pole.dot(dir)
	var h := g[k] * Vector3(1, 0, 0)
	var q := (dir.cross(h) if l[5] else h.cross(dir)).normalized()
	if l[5] and pole.dot(q) < 0.0:      # a knee never opens to the front
		pole -= q * (2.0 * pole.dot(q))
	if pole.length() < 0.02:
		pole = q * (0.02 - pole.length()) + pole if l[5] else -q * 0.02 + pole
	pole = pole.normalized()
	var ca := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var joint := top + dir * (a * ca) + pole * (a * sqrt(maxf(1.0 - ca * ca, 0.0)))
	var tip := top + dir * d
	var now := (joint - top).normalized()
	if old.dot(now) > -0.99:
		g[u] = (Quaternion(old, now) * g[u]).normalized()
	var low := g[u] * rot[k]
	var from := low * (m.off[f] as Vector3).normalized()
	var want := (tip - joint).normalized()
	if from.dot(want) > -0.99:
		low = Quaternion(from, want) * low
	g[k] = low.normalized()
	x[k] = joint
	x[f] = tip
	g[f] = end
	rot[u] = (g[m.parent[u]].inverse() * g[u]).normalized()
	rot[k] = (g[u].inverse() * g[k]).normalized()
	rot[f] = (g[k].inverse() * end).normalized()


## Puts a hand to a place in space (person's own space, metres). s: result of solve().
static func reach(s: Dictionary, m: Dictionary, side: int, goal: Transform3D, weight := 1.0, turned := true, blade := true) -> void:
	var l: Array = m.arms[side]
	var x: PackedVector3Array = s.x
	var g: Array[Quaternion] = s.g
	var rot: Array[Quaternion] = s.rot
	# the shoulder blade goes along when the arm has to reach far
	var sh: int = m.parent[l[0]]
	var far: float = (goal.origin - x[l[0]]).length() / (l[3] + l[4])
	if blade and far > 0.85:
		var base := x[l[0]] - x[sh]
		var q := Quaternion(base.normalized(), (goal.origin - x[sh]).normalized())
		q = Quaternion.IDENTITY.slerp(q, clampf((far - 0.85) * 1.2, 0.0, 0.3) * weight)
		g[sh] = (q * g[sh]).normalized()
		rot[sh] = (g[m.parent[sh]].inverse() * g[sh]).normalized()
		_down(s, m, sh)
	g[l[2]] = g[l[2]].slerp(goal.basis.get_rotation_quaternion(), weight)
	var wrist := rot[l[2]]
	_limb(rot, g, x, m, l, x[l[2]].lerp(goal.origin, weight))
	if not turned:      # the hand just goes along with the forearm
		rot[l[2]] = wrist
		g[l[2]] = (g[l[1]] * wrist).normalized()
	s.x = x
	_down(s, m, l[2])


static func _down(s: Dictionary, m: Dictionary, from: int) -> void:
	var x: PackedVector3Array = s.x
	var hit := {from: true}
	for i in range(from + 1, x.size()):
		var q: int = m.parent[i]
		if hit.has(q):
			hit[i] = true
			s.g[i] = s.g[q] * s.rot[i]
			x[i] = x[q] + s.g[q] * m.off[i]
	s.x = x


## Hands stay outside of thighs and trunk, whatever build the person has.
static func keep_out(s: Dictionary, m: Dictionary) -> void:
	if not m.has("thigh"):
		return
	for side in 2:
		var l: Array = m.arms[side]
		var hand: int = l[2]
		var name: String = "Left" if side == 0 else "Right"
		var x: PackedVector3Array = s.x
		var knuckle: Vector3 = x[_index[name + "MiddleProximal"]]
		var tip: Vector3 = x[_index[name + "MiddleDistal"]]
		# the elbow first: the whole arm swings out from the shoulder
		var top: Vector3 = x[l[0]]
		var out := _out_of(s, m, x[l[1]], 0.03)
		if out.length() > 0.001:
			_swing(s, m, l[0], x[l[1]] - top, x[l[1]] + out - top)
			x = s.x
			knuckle = x[_index[name + "MiddleProximal"]]
			tip = x[_index[name + "MiddleDistal"]]
		var move := Vector3.ZERO
		for turn in 3:
			var most := Vector3.ZERO
			for q: Array in [[x[hand].lerp(knuckle, 0.55), 0.026], [knuckle, 0.024], [tip, 0.014]]:
				var d := _out_of(s, m, q[0] + move, q[1])
				if d.length_squared() > most.length_squared():
					most = d
			if most.length() < 0.001:
				break
			move += most
		if move.length() > 0.001:
			var keep := Basis(s.g[hand])
			var goal := x[hand] + move
			_swing(s, m, l[0], x[hand] - top, goal - top)      # so the elbow stays on its side
			reach(s, m, side, Transform3D(keep, goal), 1.0, true, false)


static func _swing(s: Dictionary, m: Dictionary, b: int, from: Vector3, to: Vector3) -> void:
	var q := Quaternion(from.normalized(), to.normalized())
	s.g[b] = (q * s.g[b]).normalized()
	s.rot[b] = (s.g[m.parent[b]].inverse() * s.g[b]).normalized()
	_down(s, m, b)


## The way out of the body for a ball, or nothing.
static func _out_of(s: Dictionary, m: Dictionary, p: Vector3, r: float) -> Vector3:
	var x: PackedVector3Array = s.x
	for k in 2:
		var a: Vector3 = x[m.legs[k][0]]
		var ax: Vector3 = x[m.legs[k][1]] - a
		var t := (p - a).dot(ax) / ax.length_squared()
		if t > 0.12 and t < 1.05:
			var u := clampf(t * 3.0 - 0.5, 0.0, 2.0)
			var i := mini(int(u), 1)
			var w: float = lerpf(m.thigh[i], m.thigh[i + 1], u - i) + r
			var d := p - a - ax * t
			# the outermost parts fade in, so that nothing jumps
			w *= smoothstep(0.12, 0.25, t)
			if d.length() < w:
				# a lying thigh (sitting) lifts the hand onto it, never below it
				var lies := smoothstep(0.35, 0.75, 1.0 - absf(ax.normalized().y))
				var out := (d + Vector3.UP * 1.3 * w * lies).normalized()
				var along := d.dot(out)
				return out * (sqrt(maxf(along * along + w * w - d.length_squared(), 0.0)) - along)
	# trunk: ellipses of measured width and depth, stacked from hip to shoulder
	var low: Vector3 = (x[m.legs[0][0]] + x[m.legs[1][0]]) * 0.5
	var high: Vector3 = (x[m.arms[0][0]] + x[m.arms[1][0]]) * 0.5
	var up := high - low
	var t := (p - low).dot(up) / up.length_squared()
	if t > 0.0 and t < 0.92:
		var side := (x[m.legs[0][0]] - x[m.legs[1][0]]).normalized().slerp((x[m.arms[0][0]] - x[m.arms[1][0]]).normalized(), t)
		side = (side - up.normalized() * side.dot(up.normalized())).normalized()
		var front := side.cross(up.normalized())
		var row: Array = m.trunk[clampi(int(t * 8.0), 0, 7)]
		var nx: Array = m.trunk[clampi(int(t * 8.0) + 1, 0, 7)]
		var f := fposmod(t * 8.0, 1.0)
		var d := p - low - up * t
		var u := Vector2(d.dot(side), d.dot(front))
		var e := Vector2(lerpf(row[0], nx[0], f), lerpf(row[1], nx[1], f) if u.y > 0.0 else lerpf(row[2], nx[2], f)) + Vector2.ONE * (r + 0.008)
		e *= smoothstep(0.0, 0.08, t) * smoothstep(0.92, 0.8, t) + 0.0001
		var q := (u / e).length()
		if q < 1.0 and q > 0.05:
			var o := u / q - u
			return side * o.x + front * o.y
	return Vector3.ZERO


static func write(sk: Skeleton3D, s: Dictionary, m: Dictionary, cache: Dictionary, root := Transform3D.IDENTITY) -> void:
	if m.root >= 0:
		sk.set_bone_pose_position(m.root, root.origin)
		sk.set_bone_pose_rotation(m.root, root.basis.get_rotation_quaternion())
	for i in _bones.size():
		if m.bone[i] >= 0:
			sk.set_bone_pose_rotation(m.bone[i], s.rot[i])
	sk.set_bone_pose_position(m.bone[0], s.base)
	Rig.solve_helpers(sk, cache)


static func apply(sk: Skeleton3D, p: Pose, m: Dictionary, cache: Dictionary, root := Transform3D.IDENTITY, outside := false) -> Dictionary:
	var s := solve(p, m)
	if outside:
		keep_out(s, m)
	write(sk, s, m, cache, root)
	return s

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
static var _curved: PackedByteArray      ## 1 for all bones but the fingers
static var _index := {}


static func open() -> Dictionary:
	if _head.is_empty():
		var other := OS.get_environment("MENSCHEN_MOTION")      # another library, for building and testing
		_file = FileAccess.get_file_as_bytes(other if other != "" else PATH)
		var n := _file.decode_u32(4)
		_head = JSON.parse_string(_file.slice(8, 8 + n).get_string_from_utf8())
		_start = 8 + n
		_bones = PackedStringArray(_head.bones)
		for i in _bones.size():
			_index[_bones[i]] = i
		for b in _bones:
			var o := b.replace("Left", "Right") if b.begins_with("Left") else b.replace("Right", "Left")
			_pairs.append(_index[o])
			_curved.append(0 if ["Thumb", "Index", "Middle", "Ring", "Little"].any(func(f: String) -> bool: return b.contains(f)) else 1)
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


## Names of earlier versions still work.
static func real(n: String) -> String:
	return open().get("alias", {}).get(n, n)


static func info(n: String) -> Dictionary:
	return open().clips.get(real(n), {})


static func length(n: String) -> float:
	var c := info(n)
	return (float(c.frames) - 1.0) / fps(n) if not c.is_empty() else 0.0


static func fps(n: String) -> float:
	return float(info(n).get("fps", _head.fps))


## How many cycles a loop holds. Measured walks hold several different strides, so that no two follow each other alike.
static func cycles(n: String) -> int:
	return maxi(1, info(n).get("strides", [0, 1]).size() - 1)


static func _block(r: Array) -> PackedByteArray:
	var a := _start + int(r[0])
	return _file.slice(a, a + int(r[1])).decompress(int(r[2]), FileAccess.COMPRESSION_DEFLATE)


## Turns are stored bone by bone as differences from frame to frame, low bytes first (see pack in s09_motion.py).
static func _turns(raw: PackedByteArray, frames: int) -> Array[Quaternion]:
	var nb := _bones.size()
	var high := raw.size() / 2
	var rot: Array[Quaternion] = []
	rot.resize(frames * nb)
	var job := func(b: int) -> void:
		var o := b * 4 * frames
		var x := 0
		var y := 0
		var z := 0
		var w := 0
		for i in frames:
			x += raw[o + i] | (raw[high + o + i] << 8)
			y += raw[o + frames + i] | (raw[high + o + frames + i] << 8)
			z += raw[o + frames * 2 + i] | (raw[high + o + frames * 2 + i] << 8)
			w += raw[o + frames * 3 + i] | (raw[high + o + frames * 3 + i] << 8)
			# sums wrap around at 16 bits
			rot[i * nb + b] = Quaternion(((x + 32768) & 65535) - 32768, ((y + 32768) & 65535) - 32768, ((z + 32768) & 65535) - 32768, ((w + 32768) & 65535) - 32768).normalized()
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(job, nb, -1, true))
	return rot


static func clip(n: String) -> Dictionary:
	n = real(n)
	if not _clips.has(n):
		var h: Dictionary = open().clips[n]
		var rot := _turns(_block(h.turns), int(h.frames))
		var c := {frames = int(h.frames), loop = bool(h.loop), speed = Vector3(h.speed[0], h.speed[1], h.speed[2]), rot = rot,
			hips = _block(h.hips).to_vector3_array(), ankle = _block(h.ankle).to_vector3_array(), contact = _block(h.contact), phase = 0.0}
		# runners make a loose fist and lean into their way; the sources were recorded on short tracks and stand too upright
		var pace: float = c.speed.length()
		c.strides = PackedInt32Array(h.get("strides", []))
		if c.strides.size() > 1:
			c.hand = ["relaxed", 0.8]
		elif pace > 1.9 and c.speed.z > absf(c.speed.x):
			c.hand = ["loose", 0.9]
			if not String(h.source).begins_with("CMU"):
				c.lean = clampf((pace - 1.2) * 3.2, 2.0, 9.0)
		elif c.loop:
			c.hand = ["relaxed", 0.65]
		# phase 0 = left foot touches down
		if c.loop and c.strides.size() < 2:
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
	var f: float = t * fps(n)
	var last: int = c.frames - 1
	f = fposmod(f, last) if c.loop else clampf(f, 0.0, last)
	return at_frame(c, f)


## Frame of a loop for a phase that counts cycles: 0 = left foot touches down, 1 = again.
static func phase_frame(c: Dictionary, phase: float) -> float:
	if c.strides.size() < 2:
		return fposmod(phase + c.phase, 1.0) * (c.frames - 1)
	var p := fposmod(phase, c.strides.size() - 1.0)
	var i := mini(int(p), c.strides.size() - 2)
	return lerpf(c.strides[i], c.strides[i + 1], p - i)


static func at_frame(c: Dictionary, f: float) -> Pose:
	var last: int = c.frames - 1
	var i := mini(int(f), last - 1)
	var u := f - i
	var p := Pose.new()
	var nb := _bones.size()
	p.rot.resize(nb)
	var r: Array[Quaternion] = c.rot
	# a curve through the frames, not a straight line from one to the next: that would jerk thirty times a second
	var a := i - 1 if i > 0 else (last - 1 if c.loop else 0)
	var b := i + 2 if i + 2 <= last else (1 if c.loop else last)
	for k in nb:
		var q := r[i * nb + k]
		var o := r[(i + 1) * nb + k]
		p.rot[k] = q.spherical_cubic_interpolate(o, r[a * nb + k], r[b * nb + k], u) if _curved[k] and absf(q.dot(o)) < 0.9999995 else q.slerp(o, u)
	p.hips = c.hips[i].cubic_interpolate(c.hips[i + 1], c.hips[a], c.hips[b], u)
	for s in 2:
		p.ankle[s] = c.ankle[i * 2 + s].cubic_interpolate(c.ankle[i * 2 + 2 + s], c.ankle[a * 2 + s], c.ankle[b * 2 + s], u)
		p.contact[s] = lerpf(1.0 if c.contact[i * 2 + s] else 0.0, 1.0 if c.contact[i * 2 + 2 + s] else 0.0, u)
		p.load[s] = lerpf(c.contact[i * 2 + s], c.contact[i * 2 + 2 + s], u) / 255.0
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
	# measure of all ways: the hip height a body of the recordings has whose legs are as long
	var leg: float = sk.get_bone_rest(sk.find_bone("LeftLowerLeg")).origin.length() + sk.get_bone_rest(sk.find_bone("LeftFoot")).origin.length()
	o.hip = leg * float(_head.hip) / (float(_head.hip) - float(_head.ankle))
	o.ankle = [sk.get_bone_global_rest(sk.find_bone("LeftFoot")).origin.y, sk.get_bone_global_rest(sk.find_bone("RightFoot")).origin.y]
	# the legs swing from where they did in the recordings: not every pelvis has its joints equally high and far in front
	var own: Vector3 = (o.off[_index.LeftUpperLeg] + o.off[_index.RightUpperLeg]) * 0.5
	o.joint = Vector3(0, float(_head.joint[1]), float(_head.joint[2])) * (float(o.hip) / float(_head.hip)) - Vector3(0, own.y, own.z)
	# sole under the ball of the foot and under the heel, seen from the ankle, against the feet the motions were made for
	var toe := sk.get_bone_global_rest(sk.find_bone("LeftToes")).origin - sk.get_bone_global_rest(sk.find_bone("LeftFoot")).origin
	var k: float = o.hip / float(_head.hip)
	var ball := Vector3(0, 0, _head.ball - _head.ankle_z)
	o.sole = [Vector3(0, 0, toe.z) - ball * k, Vector3(0, 0, _head.heel * (toe.z / ball.z - k))]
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


## The pelvis rides as high as the legs carry it: length of the legs and height of the ankles are not the same share of
## the hip height in every body. A centimetre too low and everybody walks with bent knees.
static func _legs_say(y: float, m: Dictionary) -> float:
	var h: float = _head.hip
	var leg: float = (m.legs[0][3] + m.legs[0][4]) / (h - _head.ankle)
	var right: float = (y * h - _head.ankle) * leg + (m.ankle[0] + m.ankle[1]) * 0.5
	return (right - m.lift - y * m.hip) * smoothstep(0.30, 0.75, y)


## How the shoulder girdle goes along with the arm. No arm rises alone: collar bone and shoulder blade carry the joint
## up and back, little at first, 14 degrees with the arm level and 26 above the head; an arm to the front takes it along
## forwards. Slopes: Robert-Lachaine 2013 (collar bone 0.11, blade 0.34 degrees per degree), agreeing with the recorded
## speakers. The body is built with the arms half raised (height 0.3), there nothing is added; hanging arms end with the
## top of the shoulder at 82 percent of the body height as in ANSUR II. arm: direction of the upper arm seen from the
## chest. A motion only holds what somebody does with the shoulders beyond this.
static func girdle(arm: Vector3, left: bool) -> Quaternion:
	var m := 1.0 if left else -1.0
	var high := arm.y + 1.0
	var up := 14.0 * (high - 0.3)
	var front := 12.0 * arm.z - 6.0 * (high - 0.3)
	return Quaternion(Vector3.UP, deg_to_rad(-front) * m) * Quaternion(Vector3(0, 0, 1), deg_to_rad(up) * m)


## Global turns and places of all bones for a pose.
static func solve(p: Pose, m: Dictionary, planted := true) -> Dictionary:
	var nb := _bones.size()
	var g: Array[Quaternion] = []
	var x := PackedVector3Array()
	g.resize(nb)
	x.resize(nb)
	var base = p.hips * m.hip + Vector3(0, m.lift + _legs_say(p.hips.y, m), 0)
	base += p.rot[0] * (m.joint * Vector3(1, smoothstep(0.30, 0.75, p.hips.y), 1))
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
	for s in 2:
		var u: int = m.arms[s][0]
		var sh: int = m.parent[u]
		var keep := g[u]
		rot[sh] = (girdle(g[m.parent[sh]].inverse() * keep * Vector3.UP, s == 0) * rot[sh]).normalized()
		g[sh] = (g[m.parent[sh]] * rot[sh]).normalized()
		rot[u] = (g[sh].inverse() * keep).normalized()
	fk.call(0)
	if planted:
		var goal: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
		var rise := 0.0
		var load := 0.05
		# starts and stops carry no speed of their own, but their steps are long ones
		var apart := ((p.ankle[0] - p.ankle[1]) * Vector3(1, 0, 1)).length()
		var walks := maxf(smoothstep(0.1, 0.5, p.speed.length()), smoothstep(0.32, 0.50, apart))
		var upright := (1.0 - walks) * smoothstep(0.91, 0.97, p.hips.y)
		var bent := [0.0, 0.0]
		var lifted := [0.0, 0.0]
		for s in 2:
			bent[s] = 1.0 - (x[m.legs[s][0]] - x[m.legs[s][2]]).length() / (m.legs[s][3] + m.legs[s][4])
			lifted[s] = maxf((p.ankle[s].y - _head.ankle / _head.hip) * m.hip - 0.004, 0.0)
		var low := [0.0, 0.0]
		for s in 2:
			var l: Array = m.legs[s]
			goal[s] = p.ankle[s] * m.hip
			var high: float = m.ankle[s] - _head.ankle * m.hip / _head.hip
			goal[s].y += high
			# longer or shorter feet still roll over a point that stays where it is
			var f := g[l[2]] * Quaternion(Rig.profile()["LeftFoot"].global).inverse()
			var front := f * Vector3(0, 0, 1)
			var rim: Vector3 = m.sole[0].lerp(m.sole[1], smoothstep(-0.05, 0.05, front.y)) + Vector3(0, -high, 0)
			goal[s] += Quaternion(Vector3.UP, atan2(front.x, front.z)) * rim - f * rim
			# the leg that carries is bent as much as it was in the recording: that says how high the pelvis rides
			var own := (x[l[0]] - x[l[2]]).length_squared()
			var flat := Vector2(x[l[0]].x - goal[s].x, x[l[0]].z - goal[s].z).length_squared()
			var up := maxf(goal[s].y - m.ankle[s] - 0.005, 0.0)
			low[s] = 1.0 - smoothstep(0.02, 0.07, up)
			if own > flat:
				# someone standing hangs on the straighter leg, the other one just rests
				# (one that leaves the ground for a small step carries nothing, however straight it is)
				var alone := (1.0 - exp(-lifted[1 - s] / 0.016)) * upright
				var w := exp(-up / lerpf(0.03, 0.010, upright)) * lerpf(exp(-maxf(bent[s] - bent[1 - s], 0.0) / 0.004 * (1.0 - alone)), 1.0, walks)
				var straight: float = (l[3] + l[4]) * 0.9945
				own = lerpf(own, maxf(own, straight * straight), alone * smoothstep(0.055, 0.025, bent[s]))
				rise += clampf(goal[s].y + sqrt(own - flat) - x[l[0]].y, -0.05, 0.05) * w
				load += w
		rise *= lerpf(0.95, 0.5, walks) * smoothstep(0.72, 0.88, p.hips.y) / load
		# knees never snap straight: a foot left behind lifts its heel earlier, and the pelvis comes down softly
		var most := [1.0, 1.0]
		for s in 2:
			var l: Array = m.legs[s]
			var reach: float = (l[3] + l[4]) * 0.9994
			var top := x[l[0]] + Vector3(0, rise, 0)
			_roll(g, m, s, goal, top, minf((x[l[0]] - x[l[2]]).length(), reach * 0.9982))
			if (top - goal[s]).length() > reach:
				_heel_up(g, m, s, goal, top, reach)
			# a foot in front that does not carry yet comes along instead of pulling the pelvis down. The leg straightens as it
			# did in the recording: running into its full length it would stop dead from one picture to the next
			var far := (top - goal[s]).length()
			var own := minf((x[l[0]] - x[l[2]]).length(), reach * 0.999)
			var short: float = 0.004 * log(1.0 + exp((far - own) / 0.004)) * smoothstep(0.945, 0.985, far / reach)
			short *= (1.0 - p.load[s]) * smoothstep(0.0, 0.1, (g[0] * Vector3(0, 0, 1)).dot(goal[s] - top))
			goal[s] += (top - goal[s]).normalized() * short
			var flat := Vector2(top.x - goal[s].x, top.z - goal[s].z).length_squared()
			if flat < reach * reach:
				most[s] = goal[s].y + sqrt(reach * reach - flat) - x[l[0]].y + 0.15 * (1.0 - low[s])
		var soft := 0.002
		var least := minf(rise, minf(most[0], most[1]))
		rise = maxf(least - soft * log(exp((least - rise) / soft) + exp((least - most[0]) / soft) + exp((least - most[1]) / soft)), -0.12)
		for i in nb:
			x[i].y += rise
		base.y += rise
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
			var cap := maxf(0.07, -pitch + 0.07)
			if up > cap:
				g[o] = (Quaternion.IDENTITY.slerp(Quaternion(tf, ff), (up - cap) / up) * g[o]).normalized()
			rot[o] = (g[f].inverse() * g[o]).normalized()
		# feet and toes after the legs moved
		for i in nb:
			var q: int = m.parent[i]
			if q >= 0:
				x[i] = x[q] + g[q] * m.off[i]
	return {rot = rot, g = g, x = x, base = base}


## A foot left behind rolls over its ball so far that the knee is bent as it was in the recording (long: hip to ankle there).
## On other proportions the leg would else be stretched to the end for a moment and the knee would snap.
static func _roll(g: Array[Quaternion], m: Dictionary, s: int, goal: Array[Vector3], top: Vector3, long: float) -> void:
	var f: int = m.legs[s][2]
	var o: Vector3 = m.off[_index["LeftToes" if s == 0 else "RightToes"]]
	var ball := g[f] * o
	var front := Vector3(ball.x, 0, ball.z)
	var behind := front.normalized().dot(Vector3(top.x - goal[s].x, 0, top.z - goal[s].z))
	var up: float = goal[s].y - m.ankle[s]
	# once the ball leaves the ground there is nothing left to roll over
	var free: float = up + ball.y - (Quaternion(Rig.profile()["LeftFoot" if s == 0 else "RightFoot"].global) * o).y
	var w: float = smoothstep(0.02, 0.16, behind) * smoothstep(0.0, 0.030, up) * (1.0 - smoothstep(0.02, 0.11, free))
	# a foot that points along the leg no longer changes its length
	var ax := Vector3.UP.cross(front).normalized()
	w *= smoothstep(0.02, 0.125, ax.dot(ball.cross((goal[s] - top).normalized())))
	if w <= 0.0:
		return
	var place := goal[s] + ball
	var lo := -0.35
	var hi := 0.6
	for k in 10:
		var a := (lo + hi) * 0.5
		if (place - Quaternion(ax, a) * ball - top).length() > long:
			lo = a
		else:
			hi = a
	var turn := 0.24 * tanh((lo + hi) * 0.5 / 0.24) * w
	goal[s] = place - Quaternion(ax, turn) * ball
	g[f] = (Quaternion(ax, turn) * g[f]).normalized()


## Turns a foot over its ball, as far as the leg needs to reach it. The toes stay as they are.
static func _heel_up(g: Array[Quaternion], m: Dictionary, s: int, goal: Array[Vector3], top: Vector3, reach: float) -> void:
	var f: int = m.legs[s][2]
	var o: int = _index["LeftToes" if s == 0 else "RightToes"]
	var ball := g[f] * (m.off[o] as Vector3)
	var front := Vector3(ball.x, 0, ball.z)
	# only a foot left behind the body, and more the further behind: beside or in front of it the pelvis comes down instead
	var behind := front.normalized().dot(Vector3(top.x - goal[s].x, 0, top.z - goal[s].z))
	var much := smoothstep(0.02, 0.14, behind)
	if much <= 0.0:
		return
	var ax := Vector3.UP.cross(front).normalized()
	var place := goal[s] + ball
	var lo := 0.0
	var hi := 0.7
	for k in 9:
		var a := (lo + hi) * 0.5
		if (place - Quaternion(ax, a) * ball - top).length() > reach:
			lo = a
		else:
			hi = a
	hi *= much
	goal[s] = place - Quaternion(ax, hi) * ball
	g[f] = (Quaternion(ax, hi) * g[f]).normalized()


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
	var h := g[k] * Vector3(1, 0, 0)
	if l[5]:      # a leg turns as a whole to where the foot is now, else the knee falls inward as soon as the pelvis goes aside
		var was := (x[f] - top).normalized()
		if was.dot(dir) > -0.99:
			var go := Quaternion(was, dir)
			pole = go * pole
			h = go * h
	pole -= dir * pole.dot(dir)
	var q := (dir.cross(h) if l[5] else h.cross(dir)).normalized()
	if l[5] and pole.dot(q) < 0.0:      # a knee never opens to the front
		pole -= q * (2.0 * pole.dot(q))
	if not l[5]:      # an arm that is almost straight: the hinge has the more say the straighter it is, without a threshold
		pole -= q * 0.035 * (1.0 - smoothstep(0.0, 0.07, pole.length()))
	else:
		pole += q * 0.10 * (1.0 - smoothstep(0.0, 0.12, pole.length()))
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
	# the shoulder goes where the arm will be
	var sh: int = m.parent[l[0]]
	if blade:
		var chest := g[m.parent[sh]]
		var was := girdle(chest.inverse() * g[l[0]] * Vector3.UP, side == 0)
		var trial := {x = x.duplicate(), g = g.duplicate(), rot = rot.duplicate()}
		_limb(trial.rot, trial.g, trial.x, m, l, x[l[2]].lerp(goal.origin, weight))
		var keep := g[l[0]]
		rot[sh] = (girdle(chest.inverse() * (trial.g[l[0]] as Quaternion) * Vector3.UP, side == 0) * was.inverse() * rot[sh]).normalized()
		g[sh] = (chest * rot[sh]).normalized()
		rot[l[0]] = (g[sh].inverse() * keep).normalized()
		_down(s, m, sh)
		x = s.x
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


## Hands that lie in the lap stay there while the trunk moves.
static func to_rest(s: Dictionary, p: Pose, m: Dictionary) -> void:
	for side in 2:
		if p.rest[side] != null and p.rest[side][1] > 0.001:
			var at: Transform3D = p.rest[side][0]
			var q: Quaternion = s.g[0]
			reach(s, m, side, Transform3D(Basis(q * at.basis.get_rotation_quaternion()), s.x[0] + q * at.origin), p.rest[side][1], true, false)


## Where on hip and trunk a hand is: angle from the side to the front (radians), height between hip joints and shoulders.
static func hip_place(s: Dictionary, m: Dictionary, side: int) -> Vector2:
	var f := _trunk(s, m)
	var d: Vector3 = _palm(s, m, side) - f.low
	var t: float = d.dot(f.up) / f.up.length_squared()
	return Vector2(atan2(d.dot(f.front), d.dot(f.side) * (1.0 if side == 0 else -1.0)), t)


static func _palm(s: Dictionary, m: Dictionary, side: int) -> Vector3:
	var hand: int = m.arms[side][2]
	return (s.x[hand] as Vector3).lerp(s.x[_index["LeftMiddleProximal" if side == 0 else "RightMiddleProximal"]], 0.55)


static func _trunk(s: Dictionary, m: Dictionary) -> Dictionary:
	var x: PackedVector3Array = s.x
	var low: Vector3 = (x[m.legs[0][0]] + x[m.legs[1][0]]) * 0.5
	var up: Vector3 = (x[m.arms[0][0]] + x[m.arms[1][0]]) * 0.5 - low
	var side := (x[m.legs[0][0]] - x[m.legs[1][0]]).normalized()
	side = (side - up.normalized() * side.dot(up.normalized())).normalized()
	return {low = low, up = up, side = side, front = side.cross(up.normalized())}


## Hands that were on the hip, on a thigh or in each other in the recording are so on every build: the palm lies on, and stays.
static func to_touch(s: Dictionary, p: Pose, m: Dictionary) -> void:
	if not m.has("trunk") or not m.has("thigh"):
		return
	for side in 2:
		var sg := 1.0 if side == 0 else -1.0
		var w: float = p.touch[side]
		if w > 0.001:
			var f := _trunk(s, m)
			# two hands on the hips are never at the same place: one lies lower and more to the side, one further in front
			var t: float = clampf(p.place[side].y + (0.02 if side == 0 else -0.04), 0.08, 0.34)
			var a: float = p.place[side].x
			a = clampf(maxf(a - 0.22, minf(a, 0.05)) if side == 1 else a + 0.10, -0.9, 0.9)
			var row: Array = m.trunk[clampi(int(t * 8.0), 0, 7)]
			var nx: Array = m.trunk[clampi(int(t * 8.0) + 1, 0, 7)]
			var k := fposmod(t * 8.0, 1.0)
			var e := Vector2(lerpf(row[0], nx[0], k), lerpf(row[1], nx[1], k) if a > 0.0 else lerpf(row[2], nx[2], k))
			var u := Vector2(cos(a), sin(a))
			u /= (u / e).length()
			var n := Vector2(u.x / (e.x * e.x), u.y / (e.y * e.y)).normalized()
			var out: Vector3 = (f.side * n.x * sg + f.front * n.y).normalized()
			_lay(s, m, side, f.low + f.up * t + f.side * u.x * sg + f.front * u.y + out * 0.030, out, Vector3.ZERO, w)
		w = p.touch[3 + side]
		if w > 0.001:
			var a: Vector3 = s.x[m.legs[side][0]]
			var ax: Vector3 = s.x[m.legs[side][1]] - a
			w *= smoothstep(0.35, 0.75, 1.0 - absf(ax.normalized().y))
			var t := 0.60 + 0.06 * sg
			var up := (Vector3.UP - ax.normalized() * ax.normalized().y).normalized()
			var across := up.cross(ax).normalized() * sg      # away from the other leg
			up = (up - across * 0.10).normalized()
			var u := clampf(t * 3.0 - 0.5, 0.0, 2.0)
			var i := mini(int(u), 1)
			var to := (ax.normalized() - across * (0.42 if side == 0 else 0.26)).normalized()
			_lay(s, m, side, a + ax * t + up * (lerpf(m.thigh[i], m.thigh[i + 1], u - i) + 0.028), up, to, w)
	clasp(s, p, m)


## Hands that hold each other do so before a belly of any size: both together come as far forward as the fingers need, or each
## of them would be pushed aside for itself and they would part. to: where they are to lie instead of where the pose has them,
## x = beside the middle (metres), y = height between hip joints and shoulders, z = how far off the belly.
static func clasp(s: Dictionary, p: Pose, m: Dictionary, to: Variant = null) -> void:
	var w: float = p.touch[2]
	if w <= 0.001 or not m.has("trunk") or not m.has("thigh"):
		return
	var f := _trunk(s, m)
	var front: Vector3 = f.front
	var goal := Vector3.ZERO
	if to != null:
		var h: float = clampf(to.y, 0.0, 0.8) * 8.0
		goal = f.low + f.up * to.y + f.side * to.x + front * (lerpf(m.trunk[int(h)][1], m.trunk[int(h) + 1][1], fposmod(h, 1.0)) + to.z)
	var l := _palm(s, m, 0)
	var r := _palm(s, m, 1)
	var d := r - l
	if d.length() < 0.001:
		return
	var turn := 0.45 * smoothstep(0.015, 0.055, d.length())      # palms that lie in each other: from one to the other is no direction any more
	var mid := goal if to != null else (l + r) * 0.5
	var way := d.normalized() * minf(d.length(), 0.058) * 0.5
	for side in 2:
		var sg := 1.0 if side == 0 else -1.0      # to the other hand: that is where the palm looks
		_lay(s, m, side, mid - way * sg, -d.normalized() * sg, Vector3.ZERO, w, turn)
	# then both together: forward until nothing is in the body, and up until no elbow is stretched, which looks stiff. Drawn
	# together once only, else they would jump when this sets in
	for again in 3:
		var ahead := 0.0
		var far := 0.0
		var up := Vector3.ZERO
		for side in 2:
			var arm: Array = m.arms[side]
			var v: Vector3 = (s.x[arm[0]] as Vector3) - s.x[arm[2]]
			far = maxf(far, v.length() - 0.95 * (arm[3] + arm[4]))      # 35 degrees
			up += v.normalized() * 0.5
		for side in 2:
			var name: String = "Left" if side == 0 else "Right"
			for q: Array in [[_palm(s, m, side), 0.026], [s.x[_index[name + "MiddleProximal"]], 0.024], [s.x[_index[name + "MiddleDistal"]], 0.014]]:
				ahead = maxf(ahead, _soft(_out_of(s, m, q[0], q[1] + SOFT)).length())
		if ahead < 0.0001 and far <= 0.0:
			return
		for side in 2:
			var hand: int = m.arms[side][2]
			reach(s, m, side, Transform3D(Basis(s.g[hand] as Quaternion), (s.x[hand] as Vector3) + (front * ahead + up * far) * w), 1.0, true, false)


## Hands that lie together hang on from the forearms with loose wrists, instead of pointing ahead.
static func let_hang(s: Dictionary, m: Dictionary) -> void:
	var l := _palm(s, m, 0)
	var r := _palm(s, m, 1)
	var d := (r - l).normalized()
	if (r - l).length() < 0.01:
		return
	var a := 0.0
	for side in 2:
		var arm: Array = m.arms[side]
		var to := ((s.g[arm[1]] as Quaternion) * Vector3.UP + Vector3(0, -0.12, 0)).slide(d).normalized()
		a += (s.g[arm[2]] as Quaternion * Vector3.UP).slide(d).normalized().signed_angle_to(to, d) * 0.5
	var q := Quaternion(d, a)      # around the line through both palms: they stay together
	for side in 2:
		var hand: int = m.arms[side][2]
		reach(s, m, side, Transform3D(Basis((q * s.g[hand] as Quaternion).normalized()), l + q * (s.x[hand] - l)), 1.0, true, false)


## Puts a palm onto a place with this outside. to: where the fingers point (nothing = as they do), turn: how much the hand follows.
static func _lay(s: Dictionary, m: Dictionary, side: int, at: Vector3, out: Vector3, to: Vector3, w: float, turn := 0.9) -> void:
	var hand: int = m.arms[side][2]
	var g: Quaternion = s.g[hand]
	var palm := g * Vector3(0, 0, 1)
	turn *= smoothstep(-0.98, -0.5, palm.dot(-out))      # a palm that faces away: there both ways round are as long and it would jump
	var q := (Quaternion.IDENTITY.slerp(Quaternion(palm, -out), turn) if turn > 0.0 else Quaternion.IDENTITY) * g
	if to != Vector3.ZERO:
		var y := (to - out * to.dot(out)).normalized()
		q = Basis(y.cross(-out), y, -out).get_rotation_quaternion()
	q = _turned(g, q.normalized(), w, 1.0 if side == 0 else -1.0)
	var off: Vector3 = g.inverse() * (_palm(s, m, side) - s.x[hand])
	var goal := (s.x[hand] as Vector3).lerp(at - q * off, w)
	reach(s, m, side, Transform3D(Basis(q), goal), 1.0, true, false)


## Part of the way from one turn of a hand to another. Where both ways round are about as long the thumb goes over the top,
## as with everybody who turns a hand over: never now this way, now that.
static func _turned(from: Quaternion, to: Quaternion, w: float, sg: float) -> Quaternion:
	var d := (to * from.inverse()).normalized()
	if d.w < 0.0:
		d = -d
	var a := 2.0 * acos(clampf(d.w, -1.0, 1.0))
	if a < 0.001:
		return to
	var ax := Vector3(d.x, d.y, d.z).normalized()
	if a > 2.0 and ax.dot(from * Vector3(0, 1, 0)) * sg < 0.0:
		a -= TAU
	return (Quaternion(ax, a * w) * from).normalized()


## A hand just above a lying thigh is drawn onto it, and the fingers sink down: on every build it rests with its weight.
static func to_lap(s: Dictionary, m: Dictionary) -> void:
	if not m.has("thigh"):
		return
	for side in 2:
		var hand: int = m.arms[side][2]
		var name: String = "Left" if side == 0 else "Right"
		var x: PackedVector3Array = s.x
		var knuckle: Vector3 = x[_index[name + "MiddleProximal"]]
		var a := _above(s, m, x[hand].lerp(knuckle, 0.55), 0.029)
		var b := _above(s, m, knuckle, 0.027)
		var c := _above(s, m, x[_index[name + "MiddleDistal"]], 0.017)
		var least: Array = a
		var far := INF
		for q: Array in [a, b, c]:      # a part that is hardly above the thigh any more has less and less say
			var d: float = q[0] + (1.0 - q[1]) * 0.09
			if d < far:
				far = d
				least = q
		var near: float = least[1] * (1.0 - smoothstep(0.012, 0.060, far))
		if near <= 0.0:
			continue
		if least[0] > 0.0005:
			reach(s, m, side, Transform3D(Basis(s.g[hand]), x[hand] - Vector3(0, least[0] * near, 0)), 1.0, true, false)
			x = s.x
		# the end that is still up comes down too
		var palm: float = minf(a[0], b[0]) - least[0]
		var tip: float = c[0] - least[0]
		var front := (s.x[_index[name + "MiddleDistal"]] as Vector3) - x[hand]
		var l := front.length()
		var turn := clampf((tip - palm) / l, -0.35, 0.35) * near * minf(a[1], c[1])
		if absf(turn) > 0.004:
			var ax := Vector3.UP.cross(front).normalized()
			s.g[hand] = (Quaternion(ax, turn) * s.g[hand]).normalized()
			s.rot[hand] = (s.g[m.parent[hand]].inverse() * s.g[hand]).normalized()
			_down(s, m, hand)


## How high a ball is above a lying thigh, and how much that counts (0..1).
static func _above(s: Dictionary, m: Dictionary, p: Vector3, r: float) -> Array:
	var o := [INF, 0.0]
	for k in 2:
		var a: Vector3 = s.x[m.legs[k][0]]
		var ax: Vector3 = s.x[m.legs[k][1]] - a
		var t := (p - a).dot(ax) / ax.length_squared()
		if t < 0.12 or t > 1.12:
			continue
		var u := clampf(t * 3.0 - 0.5, 0.0, 2.0)
		var i := mini(int(u), 1)
		var d := p - a - ax * t
		var l := d.length()
		var w := smoothstep(0.35, 0.75, 1.0 - absf(ax.normalized().y)) * smoothstep(0.25, 0.7, d.y / maxf(l, 0.001)) * smoothstep(0.12, 0.25, t) * (1.0 - smoothstep(1.0, 1.12, t))
		var gap: float = maxf(l - lerpf(m.thigh[i], m.thigh[i + 1], u - i) - r, 0.0)
		if w > 0.0 and gap < o[0]:
			o = [gap, w]
	return o


## Hands stay outside of thighs and trunk, whatever build the person has. p: hands that lie somewhere (rest) stay there when
## the elbow has to make room.
static func keep_out(s: Dictionary, m: Dictionary, p: Pose = null) -> void:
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
		var out := _soft(_out_of(s, m, x[l[1]], 0.03 + SOFT))
		if out.length() > 0.001:
			var was := Transform3D(Basis(s.g[hand]), x[hand])
			_swing(s, m, l[0], x[l[1]] - top, x[l[1]] + out - top)
			if p != null and p.rest[side] != null:
				reach(s, m, side, was, p.rest[side][1], true, false)
			x = s.x
			knuckle = x[_index[name + "MiddleProximal"]]
			tip = x[_index[name + "MiddleDistal"]]
		var move := Vector3.ZERO
		for turn in 3:
			var most := Vector3.ZERO      # of the three places the one that is deepest inside counts, flowing from one to the other
			var all := 1e-12
			for q: Array in [[x[hand].lerp(knuckle, 0.55), 0.026], [knuckle, 0.024], [tip, 0.014]]:
				var d := _soft(_out_of(s, m, q[0] + move, q[1] + SOFT))
				var w := pow(d.length(), 3.0)
				most += d * w
				all += w
			most /= all
			if most.length() < 0.0002:
				break
			move += most
		if move.length() > 0.001:
			var keep := Basis(s.g[hand])
			var goal := x[hand] + move
			# the arm goes aside from the shoulder and straightens only as far as it can without running into its full length
			var was := x[hand].distance_to(top)
			var long := goal.distance_to(top)
			if long > was:
				var room := maxf((l[3] + l[4]) * 0.985 - was, 0.0)
				goal = top + (goal - top) * ((was + room * (1.0 - exp(-(long - was) / maxf(room, 0.0001)))) / long)
			_swing(s, m, l[0], x[hand] - top, goal - top)      # so the elbow stays on its side
			reach(s, m, side, Transform3D(keep, goal), 1.0, true, false)


## A hand that was at the head in the recording is at the head of every person, however long the arms are: what comes
## near is drawn onto it, what would go in stays outside.
static func to_head(s: Dictionary, m: Dictionary) -> void:
	if not m.has("skull"):
		return
	var h: int = _index.Head
	var q: Quaternion = (s.g[h] as Quaternion) * Quaternion(Rig.profile().Head.global).inverse()
	for side in 2:
		var hand: int = m.arms[side][2]
		var name: String = "Left" if side == 0 else "Right"
		var x: PackedVector3Array = s.x
		var mid := x[h] + q * (m.skull[0] as Vector3)
		if x[hand].distance_to(mid) > 0.36:
			continue
		var least := INF
		var out := Vector3.ZERO      # fingers that are inside: the deepest has the most to say, flowing from one to the other
		var all := 1e-12
		var near := INF      # the same for the skull alone
		var to := Vector3.ZERO
		for b: String in ["IndexDistal", "MiddleDistal", "RingDistal", "MiddleProximal", ""]:
			var p := x[_index[name + b]] if b != "" else x[hand].lerp(x[_index[name + "MiddleProximal"]], 0.6)
			var in_it := _in_head(m, q.inverse() * (p - mid), 0.0, side)
			var d: float = (in_it[0] - 1.0) * (p - mid).length() / maxf(in_it[0], 0.01) - 0.013
			least = minf(least, d)
			if d < 0.0:
				out += q * (in_it[1] as Vector3) * pow(-d, 4.0)
				all += pow(-d, 3.0)
			d = (in_it[2] - 1.0) * (p - mid).length() / maxf(in_it[2], 0.01) - 0.013
			if d < near:
				near = d
				to = q * (in_it[1] as Vector3)
		# the skull draws a hand, the chin only keeps it out: hands that fend something off are often in front of it
		out = out / all if least < 0.0 else to * -minf(near * (1.0 - smoothstep(0.015, 0.085, near)), least)
		if out.length() > 0.0005:
			reach(s, m, side, Transform3D(Basis(s.g[hand]), x[hand] + out), 1.0, true, false)
		_past_the_head(s, m, side)


## How far out a place in the head is (0 in the middle, 1 at the skin, more: that much around it), which way leads out (the
## nearest), and how far out it is in the skull alone. Deep inside it goes over the top on the arm's own side, or a hand on its way from behind to the front would jump
## through the middle from one picture to the next. The head is an ellipsoid that bulges towards the chin; this lies within
## 7 mm of the face on average.
static func _in_head(m: Dictionary, v: Vector3, more: float, side: int) -> Array:
	var half: Vector3 = m.skull[1]
	var d := (v / half).normalized()
	var bulge: float = (m.chin - 1.0) * pow(maxf(-d.y - 0.3, 0.0) / 0.7, 2.0) * smoothstep(-0.6, -0.1, d.z)
	var e := half * (1.0 + bulge) + Vector3.ONE * more
	var u := (v / (half + Vector3.ONE * more)).length()
	var n := (v / (e * e)).normalized() + Vector3(0, 0, 1.2 * bulge * (1.0 - absf(d.x)))
	return [(v / e).length(), (n.normalized() * minf(u, 1.0) + Vector3(0.5 if side == 0 else -0.5, 1.0, 0.0) * 1.5 * smoothstep(0.75, 0.15, u)).normalized(), u]


## Wrist and forearm stay outside of the head as well, for example in somebody who ducks and holds the arms over it.
static func _past_the_head(s: Dictionary, m: Dictionary, side: int) -> void:
	var l: Array = m.arms[side]
	var hand: int = l[2]
	var h: int = _index.Head
	var q: Quaternion = (s.g[h] as Quaternion) * Quaternion(Rig.profile().Head.global).inverse()
	for turn in 4:
		var x: PackedVector3Array = s.x
		var mid := x[h] + q * (m.skull[0] as Vector3)
		var name: String = "Left" if side == 0 else "Right"
		var knuckle: Vector3 = x[_index[name + "MiddleProximal"]]
		var most := Vector3.ZERO      # the deepest place has the most to say, flowing from one to the other
		var all := 1e-12
		var places := [[x[hand].lerp(knuckle, 0.5), 0.026, 1.0], [x[hand], 0.030, 1.0]]
		for b: String in ["ThumbProximal", "ThumbDistal", "IndexProximal", "MiddleProximal", "LittleProximal", "LittleDistal"]:
			places.append([x[_index[name + b]], 0.004, 1.0])
		for b: String in ["Index", "Middle", "Ring"]:      # the tips, as far behind the last joint as that is behind the one before
			var last: Vector3 = x[_index[name + b + "Distal"]]
			places.append([last + (last - x[_index[name + b + "Intermediate"]]) * 0.8, 0.003, 1.0])
		for k: Array in [[0.85, 0.033], [0.7, 0.038], [0.5, 0.042]]:
			places.append([x[l[1]].lerp(x[hand], k[0]), k[1], k[0]])
		for k: Array in places:
			var v := q.inverse() * ((k[0] as Vector3) - mid)
			var in_it := _in_head(m, v, float(k[1]) + SOFT, side)
			var u: float = in_it[0]
			if u >= 1.0:
				continue
			var d := _soft(q * (in_it[1] as Vector3) * ((1.0 - u) * v.length() / maxf(u, 0.2))) / float(k[2])      # the wrist goes further than the middle of the forearm
			var w := pow(d.length(), 3.0)
			most += d * w
			all += w
		most /= all
		if most.length() < 0.0005:
			return
		reach(s, m, side, Transform3D(Basis(s.g[hand]), x[hand] + most), 1.0, true, false)


## The way out of the body begins softly, so that a hand on its way past the thigh is not knocked aside.
const SOFT := 0.012

static func _soft(d: Vector3) -> Vector3:
	var l := d.length()
	if l < 1e-6:
		return Vector3.ZERO
	return d / l * (l * l / (4.0 * SOFT) if l < 2.0 * SOFT else l - SOFT)


static func _swing(s: Dictionary, m: Dictionary, b: int, from: Vector3, to: Vector3) -> void:
	var q := Quaternion(from.normalized(), to.normalized())
	s.g[b] = (q * s.g[b]).normalized()
	s.rot[b] = (s.g[m.parent[b]].inverse() * s.g[b]).normalized()
	_down(s, m, b)


## The way out of the body for a ball, or nothing. Between thigh and belly both have a say, the one it is deeper in the more.
static func _out_of(s: Dictionary, m: Dictionary, p: Vector3, r: float) -> Vector3:
	var x: PackedVector3Array = s.x
	var ways := Vector3.ZERO
	var all := 0.0
	for k in 2:
		var a: Vector3 = x[m.legs[k][0]]
		var ax: Vector3 = x[m.legs[k][1]] - a
		var t := (p - a).dot(ax) / ax.length_squared()
		if t > -0.04 and t < 1.05:
			var u := clampf(t * 3.0 - 0.5, 0.0, 2.0)
			var i := mini(int(u), 1)
			var w: float = lerpf(m.thigh[i], m.thigh[i + 1], u - i) + r
			var d := p - a - ax * t
			# the outermost parts fade in, so that nothing jumps
			w *= smoothstep(-0.04, 0.30, t)
			if d.length() < w:
				# a lying thigh (sitting) lifts the hand onto it; beside it the hand goes aside, both flow into each other
				var lies := smoothstep(0.35, 0.75, 1.0 - absf(ax.normalized().y))
				# deep inside it is the outer side that counts, or a finger past the middle would throw the hand between the legs
				var own := (a - (x[m.legs[1 - k][0]] as Vector3)).normalized()
				var out := (d + own * 2.5 * (w - d.length()) + Vector3.UP * 5.0 * (w - d.length()) * lies).normalized()
				var along := d.dot(out)
				var far := sqrt(maxf(along * along + w * w - d.length_squared(), 0.0)) - along
				ways += out * far * pow(far, 3.0)
				all += pow(far, 3.0)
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
			ways += (side * o.x + front * o.y) * pow(o.length(), 3.0)
			all += pow(o.length(), 3.0)
	return ways / all if all > 1e-12 else Vector3.ZERO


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
		to_rest(s, p, m)
		to_touch(s, p, m)
		to_lap(s, m)
		keep_out(s, m, p)
		clasp(s, p, m)
		to_head(s, m)
	write(sk, s, m, cache, root)
	return s

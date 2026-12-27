extends RefCounted
## Walking and running at any speed, mixed from captured cycles that run in step with each other.
## Step length and step rate share a change of speed the way people do it. Feet stay planted because the ground
## speed of every cycle is known.

const Motion := preload("motion.gd")
const Pose := preload("pose.gd")

## speed marks: which cycle is pure at which own speed
const SETS := {
	"male": {walk = ["walk_m", "walk_m2"], run = ["run_m2", "run_m", "sprint"]},
	"female": {walk = ["walk_w", "walk_m2"], run = ["run_m2", "run_m", "sprint"]},
	"box": {walk = ["walk_box_m"], run = ["run_m2"]},
	"back": {walk = ["walk_back_m", "walk_back_m2"], run = ["run_back_w"]},
	"left": {walk = ["step_left_w"], run = ["step_left_w"]},
	"right": {walk = ["step_right_w"], run = ["step_right_w"]},
	"crouch": {walk = ["crouch_walk"], run = ["crouch_walk"]},
}
const STYLE := {arms = 1.0, stride = 1.0, width = 0.0, lean = 0.0, stoop = 0.0, sway = 1.0, bounce = 1.0, heavy = 0.0, limp = 0.0, head = 0.0}

static var _mean := {}


## Mix for a speed in hip heights per second: [[clip, share]], blended ground speed, cycle length in seconds.
static func mix(u: float, set_name: String, bias := 0.0) -> Dictionary:
	var s: Dictionary = SETS.get(set_name, SETS.male)
	var run := smoothstep(2.05, 2.45, u + bias)
	var l := []
	for part: Array in [[s.walk, 1.0 - run], [s.run, run]]:
		var names: Array = part[0]
		var w: float = part[1]
		if w <= 0.0:
			continue
		var v := names.map(func(n: String) -> float: return Motion.clip(n).speed.length())
		if u <= v[0] or names.size() == 1:
			l.append([names[0], w])
		elif u >= v[-1]:
			l.append([names[-1], w])
		else:
			for i in names.size() - 1:
				if u < v[i + 1]:
					var f: float = (u - v[i]) / (v[i + 1] - v[i])
					l.append([names[i], w * (1.0 - f)])
					l.append([names[i + 1], w * f])
					break
	var speed := 0.0
	var rate := 0.0
	for e: Array in l:
		speed += Motion.clip(e[0]).speed.length() * e[1]
		rate += e[1] / Motion.length(e[0])
	return {parts = l, speed = speed, rate = rate}


## Turns per second of the cycle and stretch of the step for a wanted speed.
static func tempo(u: float, m: Dictionary) -> Vector2:
	var q := clampf(u / maxf(m.speed, 0.01), 0.05, 2.5)
	return Vector2(m.rate * pow(q, 0.45), pow(q, 0.55))


## u: speed in hip heights per second, phase 0..1 (0 = left foot touches down).
static func pose(u: float, phase: float, set_name := "male", style := {}) -> RefCounted:
	var m := mix(u, set_name)
	var st := STYLE.duplicate()
	st.merge(style, true)
	var ph = phase + st.limp * 0.055 * sin(phase * TAU)
	var out: RefCounted = null
	var sum := 0.0
	for e: Array in m.parts:
		var c := Motion.clip(e[0])
		var p := Motion.at_frame(c, fposmod(ph + c.phase, 1.0) * (c.frames - 1))
		_style(p, e[0], st)
		sum += e[1]
		if out == null:
			out = p
		else:
			out.blend(p, e[1] / sum)
	var k: float = tempo(u, m).y * st.stride
	var dir: Vector3 = out.speed.normalized()
	for i in 2:
		var a: Vector3 = out.ankle[i]
		var along: float = (a - out.hips * Vector3(1, 0, 1)).dot(dir)
		a += dir * along * (k - 1.0)
		a.x += (1.0 if i == 0 else -1.0) * st.width * 0.12
		out.ankle[i] = a
	# short steps lift the feet less, the pelvis moves less
	var calm := clampf(k, 0.35, 1.1)
	for i in 2:
		out.ankle[i].y = lerpf(minf(out.ankle[i].y, 0.071), out.ankle[i].y, calm)
	out.speed = dir * u
	_posture(out, st, phase)
	return out


static func _style(p: RefCounted, name: String, st: Dictionary) -> void:
	var mean := mean_of(name)
	if st.arms != 1.0:
		for b: String in ["LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftShoulder", "RightShoulder"]:
			var i := Motion.bone(b)
			p.rot[i] = _amplify(p.rot[i], mean.rot[i], st.arms)
	if st.sway != 1.0:
		p.hips.x = mean.hips.x + (p.hips.x - mean.hips.x) * st.sway
		for b: String in ["Hips", "Spine", "Chest", "UpperChest"]:
			var i := Motion.bone(b)
			p.rot[i] = _amplify(p.rot[i], mean.rot[i], st.sway)
	if st.bounce != 1.0:
		p.hips.y = mean.hips.y + (p.hips.y - mean.hips.y) * st.bounce


static func _amplify(q: Quaternion, mean: Quaternion, k: float) -> Quaternion:
	var d := mean.inverse() * q
	if d.w < 0.0:
		d = -d
	if k <= 1.0:
		return mean * Quaternion.IDENTITY.slerp(d, maxf(k, 0.0))
	var a := d.get_angle()
	return mean * Quaternion(d.get_axis(), minf(a * k, 2.6)) if a > 0.0005 else q


static func _posture(p: RefCounted, st: Dictionary, phase: float) -> void:
	bend(p, st.lean, st.stoop)
	if st.head != 0.0:
		turn(p, "Neck", Vector3(st.head * 0.4, 0, 0))
		turn(p, "Head", Vector3(st.head * 0.6, 0, 0))
	if st.heavy > 0.0:
		p.hips.y -= 0.022 * st.heavy * (1.0 + 0.45 * sin(phase * 2.0 * TAU - 0.7))
		p.hips.x *= 1.0 + 0.7 * st.heavy
		for i in 2:
			p.ankle[i].x *= 1.0 + 0.35 * st.heavy
		turn(p, "Spine", Vector3(3.0 * st.heavy, 0, 0))
	if st.limp > 0.0:
		var s = maxf(0.0, sin((phase - 0.05) * TAU)) * st.limp
		p.hips.y -= 0.018 * s
		turn(p, "Spine", Vector3(2.5 * s, 0, 5.0 * s))
		turn(p, "Hips", Vector3(0, 0, -3.0 * s))


## Leaning from the hips (degrees) and a round back.
static func bend(p: RefCounted, lean: float, stoop: float) -> void:
	if lean != 0.0:
		turn(p, "Spine", Vector3(lean * 0.6, 0, 0))
		turn(p, "Chest", Vector3(lean * 0.4, 0, 0))
		turn(p, "Neck", Vector3(-lean * 0.25, 0, 0))
		turn(p, "Head", Vector3(-lean * 0.35, 0, 0))
	if stoop != 0.0:
		turn(p, "Chest", Vector3(stoop * 9.0, 0, 0))
		turn(p, "UpperChest", Vector3(stoop * 12.0, 0, 0))
		turn(p, "Neck", Vector3(stoop * 6.0, 0, 0))
		turn(p, "Head", Vector3(-stoop * 19.0, 0, 0))


## Adds a turn in the axes of the bone, degrees.
static func turn(p: RefCounted, bone: String, e: Vector3) -> void:
	var i := Motion.bone(bone)
	p.rot[i] = (p.rot[i] * Quaternion.from_euler(e * (PI / 180.0))).normalized()


static func mean_of(name: String) -> RefCounted:
	if not _mean.has(name):
		var c := Motion.clip(name)
		var m: RefCounted = Motion.at_frame(c, 0)
		var n := 16
		for k in range(1, n):
			var q: RefCounted = Motion.at_frame(c, k / float(n) * (c.frames - 1))
			m.blend(q, 1.0 / (k + 1.0))
		_mean[name] = m
	return _mean[name]

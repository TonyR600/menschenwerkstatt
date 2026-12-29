extends RefCounted
## Walking and running at any speed, mixed from captured cycles that run in step with each other.
## Step length and step rate share a change of speed the way people do it. Feet stay planted because the ground
## speed of every cycle is known.

const Motion := preload("motion.gd")
const Pose := preload("pose.gd")

## speed marks: which cycle is pure at which own speed
const SETS := {
	"male": "m1",
	"female": "w1",
	"box": {walk = ["walk_box_m"], run = ["run_m2"]},
	"back": {walk = ["walk_back_m", "walk_back_m2"], run = ["run_back_w"]},
	"left": {walk = ["step_left_w"], run = ["step_left_w"]},
	"right": {walk = ["step_right_w"], run = ["step_right_w"]},
	"crouch": {walk = ["crouch_walk"], run = ["crouch_walk"]},
}
const STYLE := {arms = 1.0, stride = 1.0, width = 0.0, lean = 0.0, stoop = 0.0, sway = 1.0, bounce = 1.0, heavy = 0.0, limp = 0.0, head = 0.0, quick = 0.0, left = 1.0, right = 1.0, old = 0.0}

static var _mean := {}


## Walkers of the library: name -> {walk, run, sex, age}. Each is one measured person.
static func people() -> Dictionary:
	return Motion.open().get("gaits", {})


## The cycles of a way of walking: one of SETS or a person of the library.
static func walker(set_name: String) -> Dictionary:
	var s: Variant = SETS.get(set_name, set_name)
	return s if s is Dictionary else people().get(s, people().m1)


## Whose walk fits a person: same sex, near in age, and always the same one for the same name.
static func own(sex: float, age: float, key: String) -> String:
	var best := ""
	var least := INF
	for n: String in people():
		var p: Dictionary = people()[n]
		if (float(p.sex) > 0.5) != (sex > 0.5):
			continue
		var d := absf(float(p.age) - age) / 14.0 + rand_from_seed(("%s %s" % [key, n]).hash())[0] % 1000 / 1000.0 * 1.6
		if d < least:
			least = d
			best = n
	return best


## Mix for a speed in hip heights per second: [[clip, share]], blended ground speed, cycle length in seconds.
static func mix(u: float, set_name: String, bias := 0.0) -> Dictionary:
	var s := walker(set_name)
	var run := smoothstep(2.3, 2.52, u + bias)      # nobody does half of each: people change over within one or two steps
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
		rate += e[1] * Motion.cycles(e[0]) / Motion.length(e[0])
	return {parts = l, speed = speed, rate = rate}


## Turns per second of the cycle and stretch of the step for a wanted speed.
## quick: so much shorter and quicker are the steps at the same speed (older people)
static func tempo(u: float, m: Dictionary, quick := 0.0) -> Vector2:
	var q := clampf(u / maxf(m.speed, 0.01), 0.05, 2.5)
	return Vector2(m.rate * pow(q, 0.45) * (1.0 + quick), pow(q, 0.55) / (1.0 + quick))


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
		var p := Motion.at_frame(c, Motion.phase_frame(c, ph))
		_style(p, e[0], st, 0.55 * clampf(1.0 + (1.4 - u) * 1.8, 0.0, 1.7))
		sum += e[1]
		if out == null:
			out = p
		else:
			out.blend(p, e[1] / sum)
	var k: float = tempo(u, m, st.quick).y * st.stride
	var dir: Vector3 = out.speed.normalized()
	for i in 2:
		var a: Vector3 = out.ankle[i]
		var along: float = (a - out.hips * Vector3(1, 0, 1)).dot(dir)
		a += dir * (along + _rolled(out, i).dot(dir)) * (k - 1.0)
		a.x += (1.0 if i == 0 else -1.0) * st.width * 0.12
		out.ankle[i] = a
	var walks := 1.0 - 0.85 * smoothstep(2.3, 2.52, u)      # whoever runs at all has to push and to lift the feet
	st.heavy *= walks
	if st.old > 0.0:      # the push from the toes is what age takes first; knees and elbows stay a little bent
		for i in 2:
			_flatter(out, i, 0.62 * st.old * walks)
			out.ankle[i].y = lerpf(out.ankle[i].y, minf(out.ankle[i].y, 0.071), 0.32 * st.old * walks)      # the feet hardly come up
		out.hips.y -= 0.010 * st.old * walks
		# with every step the trunk goes over to the leg that carries, one side a little more than the other
		var over: float = -1.5 * st.old * (sin((ph - 0.04) * TAU) + 0.25)
		turn(out, "Spine", Vector3(0, 0, over * 0.5))
		turn(out, "Chest", Vector3(0, 0, over * 0.5))
		turn(out, "Neck", Vector3(0, 0, -over * 0.4))
		for side: String in ["Left", "Right"]:
			turn(out, side + "LowerArm", Vector3(9.0 * st.old, 0, 0))
	# short steps lift the feet less, the pelvis moves less
	var calm := clampf(k, 0.35, 1.1)
	for i in 2:
		out.ankle[i].y = lerpf(minf(out.ankle[i].y, 0.071), out.ankle[i].y, calm)
	out.speed = dir * u
	_posture(out, st, phase)
	return out


## Where the ball of the foot is, seen from the ankle, against a flat foot (hip heights): steps are shortened around the ball,
## which stays on the ground while the heel rises.
static func _rolled(p: RefCounted, i: int) -> Vector3:
	var side := "Left" if i == 0 else "Right"
	var g := Quaternion.IDENTITY
	for b: String in ["Hips", side + "UpperLeg", side + "LowerLeg", side + "Foot"]:
		g *= p.rot[Motion.bone(b)]
	var ball := Vector3(0, -0.075, 0.145)
	return g * Quaternion(Motion.Rig.profile()[side + "Foot"].global).inverse() * ball - ball


## A foot behind the body is rolled over its ball by less: the heel stays lower.
static func _flatter(p: RefCounted, i: int, much: float) -> void:
	var side := "Left" if i == 0 else "Right"
	var up: Quaternion = p.rot[0] * p.rot[Motion.bone(side + "UpperLeg")] * p.rot[Motion.bone(side + "LowerLeg")]
	var f := Motion.bone(side + "Foot")
	var rest := Quaternion(Motion.Rig.profile()[side + "Foot"].global)
	var g: Quaternion = up * p.rot[f]
	var front := g * rest.inverse() * Vector3(0, 0, 1)
	if front.y > 0.0:      # in front of the body the toes come up less: it is put down almost flat
		var low := Quaternion(Vector3.UP, atan2(front.x, front.z)) * rest
		var heel := rest.inverse() * Vector3(0, -0.075, -0.052)
		var m := g.slerp(low, minf(much * 1.5, 0.6))
		p.ankle[i] += g * heel - m * heel
		p.rot[f] = (up.inverse() * m).normalized()
		return
	var flat := Quaternion(Vector3.UP, atan2(front.x, front.z)) * rest
	var ball := rest.inverse() * Vector3(0, -0.075, 0.145)
	var n := g.slerp(flat, much)
	p.ankle[i] += g * ball - n * ball
	p.rot[f] = (up.inverse() * n).normalized()


## calm: whoever is recorded walking on a stage swings the arms further than people on the street. Measured there: the forearm
## goes through 22 degrees at 0.7 m/s, 53 at 1.3 and 87 at 1.8 (Mainka 2023), the upper arm through 25 at 1.3 (Kahn 2019).
static func _style(p: RefCounted, name: String, st: Dictionary, calm := 0.0) -> void:
	var mean := mean_of(name)
	for side: String in ["Left", "Right"]:
		for b: String in ["UpperArm", "LowerArm", "Shoulder"]:
			var k: float = st.arms * st[side.to_lower()] * (1.0 - (0.10 if b == "LowerArm" else 0.24) * calm)
			if k != 1.0:
				var i := Motion.bone(side + b)
				p.rot[i] = _amplify(p.rot[i], mean.rot[i], k)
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
	return mean * Quaternion(d.get_axis().normalized(), minf(a * k, 2.6)) if a > 0.0005 else q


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
	var f := (lean + stoop * 21.0) * 0.6      # arms hang down whatever the back does
	if absf(f) > 0.05:
		var g: Quaternion = p.rot[0] * p.rot[Motion.bone("Spine")] * p.rot[Motion.bone("Chest")] * p.rot[Motion.bone("UpperChest")]
		var ax: Vector3 = g * Quaternion(Motion.Rig.profile().UpperChest.global).inverse() * Vector3(-1, 0, 0)
		for side: String in ["Left", "Right"]:
			var s: Quaternion = g * p.rot[Motion.bone(side + "Shoulder")]
			var i := Motion.bone(side + "UpperArm")
			var hang: Vector3 = s * p.rot[i] * Vector3(0, 1, 0)
			var w := smoothstep(0.2, 0.8, -hang.y)      # only an arm that hangs
			p.rot[i] = (s.inverse() * Quaternion(ax.normalized(), deg_to_rad(f * w)) * s * p.rot[i]).normalized()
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
		var n := 16 * Motion.cycles(name)
		for k in range(1, n):
			var q: RefCounted = Motion.at_frame(c, k / float(n) * (c.frames - 1))
			m.blend(q, 1.0 / (k + 1.0))
		_mean[name] = m
	return _mean[name]

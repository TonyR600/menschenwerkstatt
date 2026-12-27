extends RefCounted
## A scene for one person: motions in a row, layers on top, hands, keys set by the user, speech, moods, gaze, breath.
## Saved as JSON. evaluate(t) gives everything needed to show that moment.

const Motion := preload("motion.gd")
const Pose := preload("pose.gd")
const Gait := preload("gait.gd")
const Hands := preload("hands.gd")
const Face := preload("face_motion.gd")

var name := "Motion"
## {clip, start, length, from, rate, blend, mirror, part, weight}; clip "@walk" = gait with speed, speed_to, set, style, turn
var clips: Array = [{clip = "idle", start = 0.0, length = 4.0}]
var keys := {}          ## bone -> [[t, x, y, z] degrees], added to the motion
var hips_keys: Array = []   ## [[t, x, y, z] metres]
var moods: Array = []   ## [{mood, start, length, strength, fade}]
var speech: Array = []  ## [{text, start, lang, rate}]
var hands := {left = "", right = ""}   ## name of a shape, "grip:0.02" or "" for what the motion brings
var reach: Array = []   ## [{side, start, length, fade, at = [x,y,z], euler = [x,y,z]}]
var life := {blink = true, glance = 0.6, breath = 0.5, look_at = null, exertion = 0.0}
var style := {}         ## see Gait.STYLE; lean, stoop and head act on every motion
var in_place := false
var seed := 1

const FIELDS := ["name", "clips", "keys", "hips_keys", "moods", "speech", "hands", "reach", "life", "style", "in_place", "seed"]
## which bones a layer moves
const PARTS := {
	upper = ["Spine", "Chest", "UpperChest", "Neck", "Head", "Shoulder", "Arm", "Hand", "Thumb", "Index", "Middle", "Ring", "Little"],
	arms = ["Shoulder", "Arm", "Hand", "Thumb", "Index", "Middle", "Ring", "Little"],
	left_arm = ["LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand", "LeftThumb", "LeftIndex", "LeftMiddle", "LeftRing", "LeftLittle"],
	right_arm = ["RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand", "RightThumb", "RightIndex", "RightMiddle", "RightRing", "RightLittle"],
	head = ["Neck", "Head"],
}

static var _masks := {}
var _spoken := {}
var _roots := []       ## start of every main clip in the world
var _roots_for := ""


func to_dict() -> Dictionary:
	var d := {format = "menschenwerkstatt-motion", version = 1}
	for f: String in FIELDS:
		d[f] = get(f)
	return d.duplicate(true)


static func from_dict(d: Dictionary) -> RefCounted:
	var p: RefCounted = new()
	for f: String in FIELDS:
		if d.has(f) and typeof(d[f]) == typeof(p.get(f)):
			if d[f] is Dictionary:
				var base: Dictionary = p.get(f)
				base.merge(d[f], true)
				p.set(f, base.duplicate(true))
			elif d[f] is Array:
				p.set(f, d[f].duplicate(true))
			else:
				p.set(f, d[f])
		elif d.has(f) and f == "seed":
			p.seed = int(d[f])
	for c: Dictionary in p.clips:
		if not String(c.get("clip", "")).begins_with("@") and Motion.info(c.get("clip", "")).is_empty():
			c.clip = "idle"
	return p


func save_file(path: String) -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(to_dict(), "  ", false))
	return OK


static func load_file(path: String) -> RefCounted:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary or d.get("format", "") != "menschenwerkstatt-motion":
		return null
	return from_dict(d)


## One motion alone.
static func of(clip: String) -> RefCounted:
	var p: RefCounted = new()
	p.name = clip
	p.clips = [{clip = clip, start = 0.0, length = Motion.length(clip) if not clip.begins_with("@") else 3.0}]
	return p


func length() -> float:
	var e := 0.1
	for c: Dictionary in clips:
		e = maxf(e, c.get("start", 0.0) + clip_length(c))
	for s: Dictionary in speech:
		e = maxf(e, s.get("start", 0.0) + _said(s).length)
	return e


## True when the end runs into the beginning.
func loops() -> bool:
	var m := main_clips()
	return m.size() == 1 and moods.is_empty() and speech.is_empty() and keys.is_empty() and (String(m[0].clip).begins_with("@") or bool(Motion.info(m[0].clip).get("loop", false)))


static func clip_length(c: Dictionary) -> float:
	if c.has("length") and float(c.length) > 0.0:
		return c.length
	return Motion.length(c.clip) / maxf(c.get("rate", 1.0), 0.05) if not String(c.clip).begins_with("@") else 3.0


func main_clips() -> Array:
	var l := clips.filter(func(c: Dictionary) -> bool: return c.get("part", "all") == "all")
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.get("start", 0.0) < b.get("start", 0.0))
	return l


static func mask(part: String) -> PackedFloat32Array:
	if not _masks.has(part):
		var m := PackedFloat32Array()
		for b in Motion.bones():
			var w := 0.0
			for q: String in PARTS.get(part, []):
				if b.contains(q):
					w = 1.0
			if part == "upper" and b in ["Spine"]:
				w = 0.5
			m.append(w)
		_masks[part] = m
	return _masks[part]


func _said(s: Dictionary) -> Dictionary:
	var k := "%s|%s|%s" % [s.get("text", ""), s.get("lang", "de"), s.get("rate", 1.0)]
	if not _spoken.has(k):
		_spoken[k] = Face.speak(s.get("text", ""), s.get("lang", "de"), s.get("rate", 1.0))
	return _spoken[k]


## Pose of one entry at its own time, and how far its ground has carried it (hip heights).
func _entry(c: Dictionary, t: float, hip: float) -> Array:
	var p: RefCounted
	var go := Transform3D.IDENTITY
	if String(c.clip).begins_with("@"):
		var set_name: String = c.get("set", "male")
		var v0: float = c.get("speed", 1.3)
		var v1: float = c.get("speed_to", v0)
		var len := maxf(clip_length(c), 0.01)
		var st: Dictionary = style.duplicate()
		st.merge(c.get("style", {}), true)
		# phase and way are sums over changing speed
		var n := maxi(1, int(ceil(t * 30.0))) if v1 != v0 else 1
		var phase: float = c.get("from", 0.0)
		var turn := deg_to_rad(c.get("turn", 0.0))
		var yaw := 0.0
		var pos := Vector3.ZERO
		var u := v0 / hip
		if v1 == v0:
			var te := Gait.tempo(u, Gait.mix(u, set_name))
			phase += te.x * t
			yaw = turn * t
			var d: Vector3 = _way(set_name)
			var straight := u * float(st.get("stride", 1.0)) * t
			pos = d * straight if absf(turn) < 0.001 else Vector3(1.0 - cos(yaw), 0, sin(yaw)) * (u * float(st.get("stride", 1.0)) / turn)
		else:
			var dt := t / n
			for i in n:
				u = lerpf(v0, v1, clampf((i + 0.5) * dt / len, 0, 1)) / hip
				phase += Gait.tempo(u, Gait.mix(u, set_name)).x * dt
				yaw += turn * dt
				pos += Basis(Vector3.UP, yaw) * _way(set_name) * (u * float(st.get("stride", 1.0)) * dt)
			u = lerpf(v0, v1, clampf(t / len, 0, 1)) / hip
		p = Gait.pose(u, fposmod(phase, 1.0), set_name, st)
		if turn != 0.0:    # lean into the curve
			Gait.turn(p, "Spine", Vector3(0, rad_to_deg(turn) * 0.06, -rad_to_deg(turn) * u * 0.035))
			Gait.turn(p, "Head", Vector3(0, rad_to_deg(turn) * 0.12, 0))
		go = Transform3D(Basis(Vector3.UP, yaw), pos)
	else:
		var tt: float = t * float(c.get("rate", 1.0)) + float(c.get("from", 0.0))
		p = Motion.sample(c.clip, tt)
		go.origin = p.speed * tt
		p.speed *= float(c.get("rate", 1.0))
		if style.get("lean", 0.0) != 0.0 or style.get("stoop", 0.0) != 0.0:
			Gait.bend(p, style.get("lean", 0.0), style.get("stoop", 0.0))
	if c.get("mirror", false):
		p = p.mirrored(Motion.pairs())
		go.origin.x = -go.origin.x
		go.basis = go.basis.inverse()
	return [p, go]


static func _way(set_name: String) -> Vector3:
	return Motion.clip(Gait.SETS.get(set_name, Gait.SETS.male).walk[0]).speed.normalized()


static func _ground(p: RefCounted, r: Transform3D) -> Transform3D:
	var f: Vector3 = r.basis * ((p.rot[0] * Quaternion(Motion.Rig.profile().Hips.local).inverse()) * Vector3(0, 0, 1))
	var o: Vector3 = r * p.hips
	return Transform3D(Basis(Vector3.UP, atan2(f.x, f.z)), Vector3(o.x, 0, o.z))


## Where every main clip starts: hips and heading fit the clip before.
func _starts(hip: float) -> Array:
	var key := JSON.stringify([clips, style, hip])
	if key == _roots_for:
		return _roots
	_roots_for = key
	_roots = []
	var l := main_clips()
	for i in l.size():
		var r := Transform3D.IDENTITY
		if i > 0:
			var t: float = l[i].get("start", 0.0)
			var before := _entry(l[i - 1], t - l[i - 1].get("start", 0.0), hip)
			var now := _entry(l[i], 0.0, hip)
			var a := _ground(before[0], _roots[i - 1] * before[1])
			var b := _ground(now[0], now[1])
			if l[i].get("keep_heading", false):
				a.basis = Basis.IDENTITY
				b.basis = Basis.IDENTITY
			r = a * b.affine_inverse()
		_roots.append(r)
	return _roots


## Moment t. m: measures of the figure (Motion.fit). -> {pose, root (metres), expression, eyes (degrees), hands goals}
func evaluate(t: float, m: Dictionary) -> Dictionary:
	var hip: float = m.hip
	var l := main_clips()
	var pose: RefCounted = null
	var root := Transform3D.IDENTITY
	var starts := _starts(hip)
	for i in l.size():
		var c: Dictionary = l[i]
		var s: float = c.get("start", 0.0)
		if t < s and pose != null:
			break
		if i + 1 < l.size():
			var nx: Dictionary = l[i + 1]
			if t > float(nx.get("start", 0.0)) + float(nx.get("blend", 0.3)):
				continue
		var e := _entry(c, maxf(t - s, 0.0), hip)
		var r: Transform3D = starts[i] * e[1]
		if pose == null:
			pose = e[0]
			root = r
			continue
		var bl := maxf(float(c.get("blend", 0.3)), 0.001)
		var w := smoothstep(0.0, 1.0, clampf((t - s) / bl, 0.0, 1.0))
		# the old pose seen from the new ground
		var to_new := r.affine_inverse() * root
		pose = _moved(pose, to_new)
		pose.blend(e[0], w)
		root = r
	if pose == null:
		pose = Motion.sample("idle", t)
	for c: Dictionary in clips:
		var part: String = c.get("part", "all")
		var s: float = c.get("start", 0.0)
		var len := clip_length(c)
		if part == "all" or t < s or t > s + len:
			continue
		var bl := maxf(float(c.get("blend", 0.3)), 0.001)
		var w := smoothstep(0.0, bl, t - s) * smoothstep(0.0, bl, s + len - t) * float(c.get("weight", 1.0))
		pose.blend(_entry(c, t - s, hip)[0], w, mask(part), false)
	for s: String in ["Left", "Right"]:
		var h: String = hands.get(s.to_lower(), "")
		if h.begins_with("grip:"):
			Hands.set_hand(pose, s, Hands.around(h.substr(5).to_float(), m, s))
		elif h != "":
			Hands.set_hand(pose, s, Hands.SHAPES.get(h, {}))
	_breathe(pose, t)
	var legs := keys.keys().any(func(b: String) -> bool: return b.contains("Leg"))
	var before := Motion.ankles(pose, m) if legs else ([] as Array[Vector3])
	for b: String in keys:
		if Motion.bone(b) >= 0:
			Gait.turn(pose, b, _key(keys[b], t))
	if legs:      # feet stay on their place unless a leg itself was turned
		var after := Motion.ankles(pose, m)
		for i in 2:
			pose.ankle[i] += after[i] - before[i]
	if not hips_keys.is_empty():
		pose.hips += _key(hips_keys, t) / hip
	var ex := expression(t)
	var eyes := _look(pose, t, ex, m)
	var o := {pose = pose, root = Transform3D(root.basis, root.origin * hip), expression = ex, eyes = eyes, reach = []}
	if in_place:
		o.root = Transform3D.IDENTITY
	for g: Dictionary in reach:
		var s: float = g.get("start", 0.0)
		var f := maxf(g.get("fade", 0.4), 0.01)
		var w := smoothstep(0.0, f, t - s) * smoothstep(0.0, f, s + float(g.get("length", 1.0)) - t)
		if w > 0.0:
			o.reach.append({side = 0 if g.get("side", "right") == "left" else 1, weight = w, at = _v(g.get("at", [0, 1, 0.4])), euler = _v(g.get("euler", [0, 0, 0]))})
	return o


static func _v(a: Variant) -> Vector3:
	return a if a is Vector3 else Vector3(a[0], a[1], a[2])


static func _moved(p: RefCounted, x: Transform3D) -> RefCounted:
	var o: RefCounted = p.copy()
	o.rot[0] = (x.basis.get_rotation_quaternion() * o.rot[0]).normalized()
	o.hips = x * o.hips
	for i in 2:
		o.ankle[i] = x * o.ankle[i]
	return o


## Keys with soft ways between them.
static func _key(k: Array, t: float) -> Vector3:
	if k.is_empty():
		return Vector3.ZERO
	if t <= k[0][0]:
		return Vector3(k[0][1], k[0][2], k[0][3])
	for i in k.size() - 1:
		if t < k[i + 1][0]:
			var w := smoothstep(float(k[i][0]), float(k[i + 1][0]), t)
			return Vector3(k[i][1], k[i][2], k[i][3]).lerp(Vector3(k[i + 1][1], k[i + 1][2], k[i + 1][3]), w)
	var e: Array = k[-1]
	return Vector3(e[1], e[2], e[3])


## Sets the place of a key; a key within half a frame is replaced.
static func put_key(k: Array, t: float, v: Vector3) -> void:
	for i in k.size():
		if absf(k[i][0] - t) < 0.017:
			k[i] = [k[i][0], v.x, v.y, v.z]
			return
	k.append([snappedf(t, 0.001), v.x, v.y, v.z])
	k.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


## Puts a clip behind the last one of the sequence.
func append(c: Dictionary) -> int:
	var l := main_clips()
	c = c.duplicate(true)
	if not l.is_empty():
		var e: Dictionary = l[-1]
		c.start = snappedf(maxf(e.get("start", 0.0) + 0.1, e.get("start", 0.0) + clip_length(e) - float(c.get("blend", 0.3))), 0.01)
	else:
		c.start = 0.0
	c.length = snappedf(clip_length(c), 0.01)
	clips.append(c)
	return clips.size() - 1


func _breathe(p: RefCounted, t: float) -> void:
	var b: float = life.get("breath", 0.5)
	if b <= 0.0:
		return
	var ex: float = life.get("exertion", 0.0)
	var f := lerpf(0.24, 0.62, ex)
	var x := fposmod(t * f + seed * 0.37, 1.0)
	# in faster than out, short rest at the end
	var v := smoothstep(0.0, 0.4, x) * (1.0 - smoothstep(0.42, 0.9, x))
	v = (v - 0.4) * b * (1.0 + 1.6 * ex)
	Gait.turn(p, "Chest", Vector3(-1.3 * v, 0, 0))
	Gait.turn(p, "UpperChest", Vector3(-1.5 * v, 0, 0))
	Gait.turn(p, "Neck", Vector3(1.8 * v, 0, 0))
	for s: String in ["Left", "Right"]:
		var i := Motion.bone(s + "Shoulder")
		var q := Motion.Rig.profile()[s + "Shoulder"].local as Basis
		var up := q.inverse() * Vector3(0, 0, 1.0 if s == "Left" else -1.0)
		p.rot[i] = (p.rot[i] * Quaternion(up.normalized(), deg_to_rad(1.6 * v))).normalized()


func expression(t: float) -> Dictionary:
	var o := {}
	for e: Dictionary in moods:
		var s: float = e.get("start", 0.0)
		var f := maxf(e.get("fade", 0.5), 0.02)
		var len: float = e.get("length", 3.0)
		var w := smoothstep(0.0, f, t - s) * smoothstep(0.0, f * 1.15, s + len - t) * float(e.get("strength", 1.0))
		if w > 0.0:
			Face.add(o, e.weights if e.has("weights") else Face.MOODS.get(e.get("mood", "neutral"), {}), w)
	var talking := false
	for s: Dictionary in speech:
		var sp := _said(s)
		var u: float = t - s.get("start", 0.0)
		if u < -0.1 or u > sp.length + 0.1:
			continue
		talking = true
		var mo := Face.mouth(sp, u)
		for n: String in mo:
			if n.begins_with("mouth") or n.begins_with("jaw"):
				o[n] = o.get(n, 0.0) * 0.55
		Face.add(o, mo, 1.0)
		for a: float in sp.stress:     # brows go with stressed words
			var h := sin(a * 91.7) * 0.5 + 0.5
			if h > 0.72:
				var w := exp(-pow((u - a - 0.05) / 0.16, 2)) * (h - 0.5) * 0.7
				Face.add(o, {browInnerUp = 0.5, browOuterUp = 0.45}, w)
	if life.get("blink", true):
		var b := Face.blink(t, seed, 26.0 if talking else 17.0)
		for s: String in ["_L", "_R"]:
			o["eyeBlink" + s] = maxf(o.get("eyeBlink" + s, 0.0), b)
			o["eyeWide" + s] = o.get("eyeWide" + s, 0.0) * (1.0 - b)
			o["eyeSquint" + s] = o.get("eyeSquint" + s, 0.0) * (1.0 - b * 0.8)
	# nobody is perfectly still or even
	for i in 4:
		var n: String = ["browInnerUp", "mouthPress", "eyeSquint", "mouthDimple"][i]
		var a := maxf(0.0, sin(t * (0.31 + 0.13 * i) + seed * 1.7 + i * 2.1) - 0.55) * 0.12
		Face.add(o, {n: a}, 1.0)
	return o


## Turns head and eyes to where the person looks. Returns eye turn in degrees (left, up) for both eyes.
func _look(p: RefCounted, t: float, ex: Dictionary, _m: Dictionary) -> Array:
	var g := Vector2.ZERO
	var k: float = life.get("glance", 0.6)
	if k > 0.0:
		g = Face.glance(t, seed, k)
	var focus := 0.0
	if life.get("look_at") != null:
		var a: Variant = life.look_at      # [degrees left, degrees up] seen from the chest
		g = g * 0.25 + Vector2(a[0], a[1])
		focus = 1.2
	# the head takes over what is more than a small turn
	var head := Vector2(signf(g.x) * maxf(absf(g.x) - 6.0, 0.0) * 0.72, signf(g.y) * maxf(absf(g.y) - 5.0, 0.0) * 0.55)
	head = head.clamp(Vector2(-72, -45), Vector2(72, 45))
	if life.get("look_at") != null and head.length() > 0.1:
		Gait.turn(p, "Neck", Vector3(-head.y * 0.4, head.x * 0.4, 0))
		Gait.turn(p, "Head", Vector3(-head.y * 0.6, head.x * 0.6, 0))
	else:
		head = Vector2.ZERO
	var e := (g - head).clamp(Vector2(-34, -28), Vector2(34, 24))
	var up := maxf(e.y, 0.0) / 30.0
	var dn := maxf(-e.y, 0.0) / 30.0
	Face.add(ex, {eyeLookUp = up * 0.9, eyeLookDown = dn * 0.95}, 1.0)
	Face.add(ex, {eyeLookOut_L = maxf(e.x, 0.0) / 34.0, eyeLookIn_R = maxf(e.x, 0.0) / 34.0, eyeLookIn_L = maxf(-e.x, 0.0) / 34.0, eyeLookOut_R = maxf(-e.x, 0.0) / 34.0}, 1.0)
	return [Vector2(e.x - focus, e.y), Vector2(e.x + focus, e.y)]

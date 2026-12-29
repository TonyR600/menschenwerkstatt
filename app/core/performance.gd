extends RefCounted
## A scene for one person: motions in a row, layers on top, hands, keys set by the user, speech, moods, gaze, breath.
## Saved as JSON. evaluate(t) gives everything needed to show that moment.

const Motion := preload("motion.gd")
const Pose := preload("pose.gd")
const Gait := preload("gait.gd")
const Hands := preload("hands.gd")
const Face := preload("face_motion.gd")
const Talk := preload("talk.gd")
const Waiting := preload("waiting.gd")

var name := "Motion"
## {clip, start, length, from, rate, blend, mirror, part, weight}; clip "@walk" = gait with speed, speed_to, set, style, turn
## (set "own": the walk that suits the person); clip "@talk" = talking with the hands on the stressed words, with energy;
## clips "@stand" and "@sit" = the way this person stands and sits; "@wait" = waiting, with energy (0 patient, 1 restless)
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
	trunk = ["Spine", "Chest"],
}

## recorded ways into and out of walking and running: clip, from (seconds), to (left foot touches down, or standing still)
const OWN_LENGTH := {"@talk": 10.0, "@wait": 20.0}      ## seconds, when nothing is said; the others 3
const LOOSE := [[15.0, 21.0, 9.0], [20.0, 25.0, 11.0], [24.0, 28.0, 12.0], [26.0, 28.0, 12.0]]      ## how far the fingers of a hanging hand are bent at least
const FLAT := 0.18      ## so long after it touched down a foot lies flat, seconds
const JOINS := {
	walk_start = ["start_walk_m", 0.2, 1.9], walk_start_w = ["start_walk_w", 0.62, 2.3], walk_stop = ["stop_walk_m", 0.6, 2.35],
	run_start = ["start_run_m", 0.05, 1.87], run_stop = ["stop_run_m", 0.77, 2.6],
}

static var _masks := {}
var _spoken := {}
var _roots := []       ## start of every main clip in the world
var _feet := []        ## how its feet stand on the places of the clip before, see _stay
var _for := ""         ## what the two below were made for
var _arrivals := []    ## when somebody has come to a stand, and to which side the weight goes then
var _lifts := []       ## when a foot is in the air, seconds
var _main := []        ## the main clips in order, talking already cut into recordings
var _over := []        ## the layers above them
var _who := {male = true, gait = "male"}
var _aged := {}        ## what age and the person's own way add to the style
var _drag := 0.0      # how far the pelvis has just moved aside: hanging arms come after it
var _clear := 0.15      # smallest angle between a hanging arm and the plumb line
var _old := 0.0        ## 0 = young, 1 = far over seventy
var _me := 1.0         ## a number of this person: nobody wavers in step with somebody else
var _pace := 1.0       ## how quickly this person's habits come and go
var _body := {}        ## measures of the figure
var _stand := {}       ## how this person stands when nobody asks, see _manner
var _folded := {}      ## the arms when the hands are folded, see _fold
static var _still := {}   ## where the hips of a recording are on average
var _places := {}      ## where on the hip the hands of a recording lie on this body
var _room := {}        ## how far the arms are held off the body, for every way of walking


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
	p.clips = [{clip = clip, start = 0.0, length = Motion.length(clip) if not clip.begins_with("@") else OWN_LENGTH.get(clip, 3.0)}]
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
	return m.size() == 1 and moods.is_empty() and speech.is_empty() and keys.is_empty() and (m[0].clip == "@walk" or bool(Motion.info(m[0].clip).get("loop", false)))


static func clip_length(c: Dictionary) -> float:
	if c.has("length") and float(c.length) > 0.0:
		return c.length
	return Motion.length(c.clip) / maxf(c.get("rate", 1.0), 0.05) if not String(c.clip).begins_with("@") else float(OWN_LENGTH.get(c.clip, 3.0))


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
			m.append(w)
		_masks[part] = m
	return _masks[part]


## Everything that is played at this person, worked out once.
func _prepare(m: Dictionary) -> void:
	_who = m.get("who", _who)
	_body = m
	var key := JSON.stringify([clips, style, speech, seed, _who, m.hip])
	if key == _for:
		return
	_for = key
	_main = []
	_over = []
	var own := absi(int(_who.get("own", 0)))
	_me = seed + fposmod(own * 0.6180339, 1.0) * 57.0
	_pace = 1.0 + 0.26 * _trait(own, 9)
	_aged = _age_style()
	_stand = _manner()
	_folded = {}
	var said := speech.map(func(s: Dictionary) -> Dictionary:
		var x := _said(s)
		return {start = float(s.get("start", 0.0)), length = x.length, stress = x.stress})
	for c: Dictionary in _joined(main_clips().map(_own_way), m.hip):
		if c.clip == "@talk":
			_main.append_array(Talk.plan(_calmer(c), said, _who.male, own % 9973 + seed, _own_way({clip = "@stand"})))
		elif c.clip == "@wait":
			_main.append_array(Waiting.plan(c, _who.male, float(_who.get("age", 30.0)), own % 9973 + seed, _own_way({clip = "@stand"})))
		else:
			_main.append(c)
	_live_on()
	_plan_hands()
	_arrive()
	for i in range(1, _main.size()):      # who sat down keeps the feet where they are
		var c: Dictionary = _main[i]
		var b: Dictionary = _main[i - 1]
		if c.get("own", false) and String(b.clip).begins_with("sit_down"):
			c.legs = b
	for c: Dictionary in clips:
		if c.get("part", "all") == "all":
			continue
		if c.clip != "@talk":
			_over.append(c)
			continue
		for e: Dictionary in Talk.plan(_calmer(c), said, _who.male, own % 9973 + seed, {}):
			if e.has("warp"):
				e.part = c.part
				e.weight = c.get("weight", 1.0)
				e.length += e.blend
				var voice := -INF
				for x: Dictionary in said:
					if x.start < e.start + e.length:
						voice = maxf(voice, x.start + x.length)
				if _sits_at(e.start + 0.5 * e.length) and voice > e.start and e.start + e.length > voice + 1.0:      # with the last word the hands go back onto the thighs
					e.length = maxf(voice + 1.0 - e.start, 1.5)
					_over.append(e)
					continue
				for n: Dictionary in _main:      # what ends shortly before the next motion flows over into that one
					var by: float = float(n.get("start", 0.0)) + 0.6 - float(e.start) - float(e.length)
					if n.get("start", 0.0) > 0.0 and by > 0.0 and by < 1.5:
						e.length += by
						e.blend = 0.7
				_over.append(e)
	_plan_steps()
	_starts(m.hip)
	# how far an arm has to stand off so that the hand passes the thigh: broad hips need more than broad shoulders
	if m.has("thigh"):
		var x: PackedVector3Array = Motion.solve(Motion.sample("stand_m", 0.0), m).x
		var hips := (x[m.legs[0][0]] - x[m.legs[1][0]]).length() * 0.5
		var shoulders := (x[m.arms[0][0]] - x[m.arms[1][0]]).length() * 0.5
		_clear = clampf(atan((hips + float(m.thigh[0]) + 0.022 - shoulders) / (float(m.arms[0][3]) + float(m.arms[0][4]))) + 0.015, 0.08, 0.21)


## A trait of a person, -1..1, always the same: number k. Somebody without a name has none.
static func _trait(own: int, k: int) -> float:
	return fposmod(sin((own % 10007) * 0.7391 + k * 78.233) * 43758.5453, 1.0) * 2.0 - 1.0 if own != 0 else 0.0


func _sits_at(t: float) -> bool:
	for i in range(_main.size() - 1, -1, -1):
		if float(_main[i].get("start", 0.0)) <= t:
			return not String(_main[i].clip).begins_with("@") and Motion.info(_main[i].clip).get("tag", "") == "sit"
	return false


## Older people talk with smaller gestures.
func _calmer(c: Dictionary) -> Dictionary:
	c = c.duplicate()
	# how often and how widely somebody gestures stays the same from talk to talk (Chu 2014: r = 0.76 and 0.62)
	c.energy = float(c.get("energy", 0.5)) - 0.15 * smoothstep(48.0, 72.0, float(_who.get("age", 30.0))) + 0.12 * _trait(absi(int(_who.get("own", 0))), 76)
	return c


## Metres per second when nobody asks for a speed: everybody has a pace of their own, older people a slower one.
func own_speed() -> float:
	var o := absi(int(_who.get("own", 0)))
	return snappedf(1.36 * (1.0 - 0.42 * smoothstep(42.0, 72.0, float(_who.get("age", 30.0)))) * (1.0 + 0.09 * _trait(o, 28)), 0.01)


## How this person stands or sits: always the same recording for the same person, half of them the other way round.
func _own_way(c: Dictionary) -> Dictionary:
	if c.clip == "@walk" and not c.has("speed"):
		c = c.duplicate()
		c.speed = own_speed()
	if c.clip not in ["@stand", "@sit"]:
		return c
	c = c.duplicate()
	var h: int = absi(int(_who.get("own", 0)) + seed * 7)
	var l: Array = (["stand", "stand2", "stand3", "listen"] if _who.male else ["stand", "listen", "stand", "listen"]) if c.clip == "@stand" else ["sit", "sit_relaxed", "sit_wait"]
	c.clip = l[h % l.size()] + ("_m" if _who.male else "_w")
	c.mirror = (h / 7) % 2 == 1
	c.from = float(h / 13 % 90) * 0.1
	if c.clip == "sit_relaxed_w":      # before that the ankles are crossed and one foot swings around the other
		c.from = 4.3 + fmod(c.from, 3.0)
	c.own = true
	return c


## A recording that is over does not leave anybody frozen: they go on standing or sitting in their own way.
func _live_on() -> void:
	var o := []
	for i in _main.size():
		var c: Dictionary = _main[i]
		o.append(c)
		if String(c.clip).begins_with("@") or c.has("warp") or not _planted(c) or bool(Motion.info(c.clip).get("loop", false)):
			continue
		var rate := maxf(float(c.get("rate", 1.0)), 0.05)
		var early := 0.12 if Motion.info(c.clip).get("tag", "") == "walk" else 0.45      # the last step is taken to its end
		var over: float = float(c.get("start", 0.0)) + (Motion.length(c.clip) - float(c.get("from", 0.0))) / rate - early
		var end: float = float(c.get("start", 0.0)) + clip_length(c)
		var nx: float = _main[i + 1].start if i + 1 < _main.size() else INF
		if minf(end, nx) - over < 0.9:
			continue
		var last := Motion.sample(c.clip, Motion.length(c.clip))
		var e := _own_way({clip = "@sit" if last.hips.y < 0.75 else "@stand"})
		e.start = over
		e.length = minf(end, nx) - over
		e.blend = 0.9
		c.length = over - float(c.get("start", 0.0))
		o.append(e)
	_main = o


## Whoever has just come to a stand does not freeze in that pose: a moment later the weight goes over to the other leg.
func _arrive() -> void:
	_arrivals = []
	for i in range(1, _main.size()):
		var c: Dictionary = _main[i]
		var b: Dictionary = _main[i - 1]
		if not c.get("own", false) or b.get("own", false) or b.has("warp") or String(b.clip).begins_with("sit_down"):
			continue
		var at := float(c.start) + 0.9 + 0.35 * _trait(absi(int(_who.get("own", 0))), 40 + i)
		var side: float = _rests(at + 0.6, 1, 2.1, 1.4).x
		_arrivals.append(Vector2(at, -1.25 if side > 0.0 else 1.25))


## Age shows in how somebody holds and moves the body, and everybody has a way of their own: long or short steps,
## arms that swing far or little, one more than the other.
func _age_style() -> Dictionary:
	var a := smoothstep(42.0, 72.0, float(_who.get("age", 30.0)))
	var o := absi(int(_who.get("own", 0)))
	_old = a
	return {lean = -3.0 * a + 1.1 * _trait(o, 21), stoop = 0.70 * a + 0.10 * _trait(o, 22), arms = -0.45 * a + 0.16 * _trait(o, 23), sway = 0.30 * a + 0.16 * _trait(o, 24), old = a, width = 0.30 * a,
		bounce = -0.25 * a + 0.12 * _trait(o, 25), quick = 0.01 * a + 0.075 * _trait(o, 26), left = 0.10 * _trait(o, 27), right = -0.10 * _trait(o, 27)}


## Nobody starts to walk or stops from one moment to the next: puts the recorded first and last steps between
## standing and walking. An entry with join = false stays as it is.
func _joined(l: Array, hip: float) -> Array:
	var o := []
	for c: Dictionary in l:
		c = c.duplicate()
		var b: Dictionary = o[-1] if not o.is_empty() else {}
		if not b.is_empty() and b.get("join", true) and c.get("join", true) and not (c if c.clip == "@walk" else b).get("mirror", false):
			var goes: bool = c.clip == "@walk" and _set_of(c) in Gait.people() or c.clip == "@walk" and c.get("set", "own") in ["male", "female"]
			var went: bool = b.clip == "@walk" and (_set_of(b) in Gait.people() or b.get("set", "own") in ["male", "female"])
			if goes and _stands(b):
				var v: float = c.get("speed", 1.3)
				var j: Array = (JOINS.walk_start if _who.male else JOINS.walk_start_w) if v < 2.1 else JOINS.run_start
				var rate := clampf(v / (1.35 if v < 2.1 else 3.1), 0.8, 1.15)
				var d: float = (j[2] - j[1]) / rate
				if v > 0.7 and clip_length(c) > d + 0.5:
					o.append({clip = j[0], start = c.start, length = d, from = j[1], rate = rate, blend = 0.5, still = true})
					c.length = clip_length(c) - d
					c.start += d
					c.from = 0.0
					c.blend = 0.75
					c.on_foot = true
			elif went and _stands(c):
				var v: float = b.get("speed_to", b.get("speed", 1.3))
				var j: Array = JOINS.walk_stop if v < 2.1 else JOINS.run_stop
				var rate := clampf(v / (1.35 if v < 2.1 else 3.0), 0.8, 1.15)
				var d: float = (j[2] - j[1]) / rate
				# the step before which the left foot touches down
				var x: float = c.start - b.start - d + 0.45
				var ph: float = _walked(b, x, hip).phase
				var before := x
				while before > 0.0 and floorf(_walked(b, before, hip).phase) == floorf(ph):
					before -= 1.0 / 60.0
				if v > 0.7 and before > 0.4:
					var end: float = c.start + clip_length(c)
					o.append({clip = j[0], start = b.start + before + 1.0 / 60.0, length = d, from = j[1], rate = rate, blend = 0.7, still = true, on_foot = true})
					c.start = b.start + before + d
					c.length = maxf(end - c.start, 0.3)
					c.blend = 0.7
		o.append(c)
	return o


func _set_of(c: Dictionary) -> String:
	var s: String = c.get("set", "own")
	return _who.gait if s == "own" else s


func _said(s: Dictionary) -> Dictionary:
	var k := "%s|%s|%s" % [s.get("text", ""), s.get("lang", "de"), s.get("rate", 1.0)]
	if not _spoken.has(k):
		_spoken[k] = Face.speak(s.get("text", ""), s.get("lang", "de"), s.get("rate", 1.0))
	return _spoken[k]


## Where a walk is after t seconds: {phase (steps of the left foot), yaw, pos (hip heights), u (speed)}
func _walked(c: Dictionary, t: float, hip: float) -> Dictionary:
	var set_name := _set_of(c)
	var v0: float = c.get("speed", 1.3)
	var v1: float = c.get("speed_to", v0)
	var len := maxf(clip_length(c), 0.01)
	var st: Dictionary = style.duplicate()
	st.merge(c.get("style", {}), true)
	for k: String in _aged:
		st[k] = float(st.get(k, Gait.STYLE[k])) + _aged[k]
	# phase and way are sums over changing speed
	var n := maxi(1, int(ceil(t * 30.0))) if v1 != v0 else 1
	var phase: float = c.get("from", 0.0)
	var turn := deg_to_rad(c.get("turn", 0.0))
	var yaw := 0.0
	var pos := Vector3.ZERO
	var u := v0 / hip
	if v1 == v0:
		phase += Gait.tempo(u, Gait.mix(u, set_name), float(st.get("quick", 0.0))).x * t
		yaw = turn * t
		var d: Vector3 = _way(set_name)
		var stride: float = u * float(st.get("stride", 1.0))
		pos = d * stride * t if absf(turn) < 0.001 else Vector3(1.0 - cos(yaw), 0, sin(yaw)) * (stride / turn)
	else:
		var dt := t / n
		for i in n:
			u = lerpf(v0, v1, clampf((i + 0.5) * dt / len, 0, 1)) / hip
			phase += Gait.tempo(u, Gait.mix(u, set_name), float(st.get("quick", 0.0))).x * dt
			yaw += turn * dt
			pos += Basis(Vector3.UP, yaw) * _way(set_name) * (u * float(st.get("stride", 1.0)) * dt)
		u = lerpf(v0, v1, clampf(t / len, 0, 1)) / hip
	return {phase = phase, yaw = yaw, pos = pos, u = u, turn = turn, style = st, set = set_name}


## Pose of one entry at its own time, and how far its ground has carried it (hip heights).
func _entry(c: Dictionary, t: float, hip: float) -> Array:
	var p: RefCounted
	var go := Transform3D.IDENTITY
	if String(c.clip).begins_with("@"):
		var g := _walked(c, t, hip)
		var walks := 1.0 - smoothstep(2.3, 2.52, float(g.u))
		g.style.lean = float(g.style.get("lean", 0.0)) + clampf((float(g.u) - 1.5) * 5.5, 0.0, 3.6) * lerpf(1.35, 1.0, walks)      # who hurries leans into it
		var way := "%s %.1f %s" % [g.set, g.u, g.style]
		if not _room.has(way):
			var st: Dictionary = g.style.duplicate()
			var more := st.duplicate()      # one swing in ten goes further than the others
			for side: String in ["left", "right"]:
				more[side] = float(st.get(side, 1.0)) + (0.25 if float(g.u) > 2.4 else 0.12)
			_room[way] = range(24).map(func(i: int) -> Vector2: return _wide([Gait.pose(g.u, i / 24.0, g.set, st), Gait.pose(g.u, i / 24.0, g.set, more)]))
			_room[way] = _round_the_thigh(_room[way])
		var ends := smoothstep(0.0, 0.5, t) * smoothstep(0.0, 0.5, clip_length(c) - t) * clampf(float(life.get("breath", 0.5)) * 2.0, 0.0, 1.0)
		for k in 2:      # no swing of an arm is like the one before
			var o := t * _pace + _me * 2.9 + k * 7.7
			var side := "left" if k == 0 else "right"
			g.style[side] = float(g.style.get(side, 1.0)) + (0.11 * sin(o * (0.71 + 0.11 * k)) + 0.07 * sin(o * 1.63 + 1.0)) * ends * (2.3 if float(g.u) > 2.4 else 1.0)
		p = Gait.pose(g.u, g.phase, g.set, g.style)
		var alive: float = clampf(float(life.get("breath", 0.5)) * 2.0, 0.0, 1.0) * walks
		if alive > 0.0:
			_footfalls(p, g.phase, float(c.get("from", 0.0)), _walked(c, clip_length(c), hip).phase, alive)
		var turn_ := fposmod(g.phase, 1.0) * 24.0
		_abduct(p, (_room[way][int(turn_) % 24] as Vector2).lerp(_room[way][(int(turn_) + 1) % 24], fposmod(turn_, 1.0)))
		if g.turn != 0.0:    # lean into the curve
			var a := rad_to_deg(g.turn)
			Gait.turn(p, "Spine", Vector3(0, a * 0.06, -a * g.u * 0.035))
			Gait.turn(p, "Head", Vector3(0, a * 0.12, 0))
		go = Transform3D(Basis(Vector3.UP, g.yaw), g.pos)
	else:
		var tt := _time(c, t)
		p = Motion.sample(c.clip, tt)
		if c.get("own", false):      # hands that somebody folded in passing: everybody does it in an own way and time, see _habit
			var at := fposmod(tt, Motion.length(c.clip))
			for h: Array in _lets_be(c.clip):
				if at > h[2] and at < h[3]:
					var q := Motion.sample(c.clip, h[2])
					q.blend(Motion.sample(c.clip, h[3]), smoothstep(h[2], h[3], at))
					p.blend(q, 1.0, mask("arms"), false)
		go.origin = p.speed * tt
		p.speed *= float(c.get("rate", 1.0))
		var stands := smoothstep(0.7, 0.9, p.hips.y)
		var lean: float = style.get("lean", 0.0) + _aged.get("lean", 0.0) * 0.6 * stands
		var stoop: float = style.get("stoop", 0.0) + _aged.get("stoop", 0.0)
		if lean != 0.0 or stoop != 0.0:
			Gait.bend(p, lean, stoop)
		if Motion.info(c.clip).get("tag", "") in ["walk", "run"]:
			if not _room.has(c.clip):
				var n := clampi(int(Motion.length(c.clip) * 6.0), 8, 24)
				_room[c.clip] = _wide(range(n).map(func(i: int) -> RefCounted: return Motion.sample(c.clip, i * Motion.length(c.clip) / n)))
			_abduct(p, _room[c.clip])
	if not String(c.clip).begins_with("@"):
		_held(p, c, _time(c, t))
	if c.get("mirror", false):
		p = p.mirrored(Motion.pairs())
		go.origin.x = -go.origin.x
		go.basis = go.basis.inverse()
	if c.has("legs"):
		var b: Dictionary = c.legs
		var q: RefCounted = Motion.sample(b.clip, Motion.length(b.clip))
		_seat(p, q.mirrored(Motion.pairs()) if b.get("mirror", false) else q)
	elif (c.get("own", false) or c.has("warp")) and p.hips.y > 0.8:      # who talks goes on standing like this person
		_stance(p, c)
		if c.get("own", false):
			_habit(p, c, t)
	if c.has("takes") and t < 3.2 and float(life.get("breath", 0.5)) > 0.0:      # hands that were folded stay so until they are wanted
		_folds(p, clip_length(c.takes[1]) + t, c.takes[0], c.takes[1])
	if c.has("moves"):
		_moves(p, c.moves, t)
	if c.has("warp") and _old > 0.0:      # with the years the hands do not go as far any more, and the trunk takes its time
		for n in 2:
			var q: RefCounted = Motion.sample(c.clip, clampf(_time(c, t) + [-0.26, 0.26][n], 0.0, Motion.length(c.clip) - 0.02))
			p.blend(q.mirrored(Motion.pairs()) if c.get("mirror", false) else q, [0.5, 0.33][n] * minf(_old * 1.3, 1.0), mask("trunk"), false)
		p.blend(Motion.sample("stand_m" if _who.male else "stand_w", 1.0), 0.24 * _old, mask("arms"), false)
	if c.has("warp") and p.hips.y > 0.8:      # every stroke of the hands goes through the whole body
		var into := _into(c, _time(c, t))
		p.hips += _facing(p) * Vector3(0, -0.0045, 0.008) * into
		Gait.turn(p, "Spine", Vector3(into * 1.1, 0, 0))
		Gait.turn(p, "Chest", Vector3(into * 0.8, 0, 0))
		Gait.turn(p, "Head", Vector3(into * 1.0, 0, 0))
	return [p, go]


## What the hands lie on at a time of the recording.
func _held(p: RefCounted, c: Dictionary, at: float) -> void:
	var i := Motion.info(c.clip)
	if bool(i.get("loop", false)):
		at = fposmod(at, Motion.length(c.clip))
	if c.get("own", false) and i.get("tag", "") == "sit":      # who only sits there lets both hands lie
		p.touch[3] = 1.0
		p.touch[4] = 1.0
		return
	if String(c.clip).begins_with("stand_up"):      # hands press on the thighs until the seat is free
		p.touch[3] = 1.0 - smoothstep(0.66, 0.86, p.hips.y)
		p.touch[4] = 1.0 - smoothstep(0.62, 0.82, p.hips.y)
		return
	for h: Array in i.get("held", []):
		var w := smoothstep(float(h[1]) - (0.30 if h[0] == "clasp" else 0.55), float(h[1]) + (0.10 if h[0] == "clasp" else -0.05), at) * (1.0 - smoothstep(float(h[2]) - 0.10, float(h[2]) + 0.30, at))
		if w <= 0.0:
			continue
		if h[0] == "clasp":
			if not c.get("own", false):
				p.touch[2] = maxf(p.touch[2], w)
			continue
		var side := 0 if h[0] == "hipL" else 1
		var key := "%s %s %s" % [c.clip, h[0], h[1]]
		if not _places.has(key):
			_places[key] = Motion.hip_place(Motion.solve(Motion.sample(c.clip, lerpf(h[1], h[2], 0.4)), _body), _body, side) if _body.has("trunk") else Vector2(0, 0.2)
		p.touch[side] = w
		p.place[side] = _places[key]


## Everybody has a stance of their own. One stands on both legs, another on one of them with the other foot put forward and turned
## out, a third with one foot in front; and everybody holds the arms, the back and the head a little differently and has a place
## for the hands. All of it belongs to the person: it is the same in every scene. Lengths in hip heights, angles in degrees.
## Measured: heels 17 to 19 cm apart, +- 4.5 (McIlroy and Maki 1997, Schmidle 2022), 14 to 16 degrees between the feet, about
## half of the time even on both legs, else clearly on one, women further than men, no side preferred (Prado-Rico 2019).
func _manner() -> Dictionary:
	var o := absi(int(_who.get("own", 0)))
	if o == 0:
		return {}
	var luck := func(k: int) -> float: return _trait(o, k) * 0.5 + 0.5
	var kind: String = "both" if luck.call(60) < 0.44 else "leg" if luck.call(60) < 0.82 else "stride"
	var side := 1.0 if _trait(o, 61) > 0.0 else -1.0      # the leg that carries: 1 = left
	var broad := 0.014 if _who.male else -0.012
	var d := {kind = kind, side = side, broad = 0.208 + broad + 0.072 * _trait(o, 62), ahead = 0.024 * _trait(o, 63), out = [7.5 + 5.5 * _trait(o, 64), 7.5 + 5.5 * _trait(o, 65)], bias = 0.2 * side}
	var free := 1 if side > 0.0 else 0
	if kind == "leg":
		d.ahead = -side * (0.055 + 0.050 * _trait(o, 63))
		d.out[free] = 15.0 + 8.0 * _trait(o, 65)
		d.out[1 - free] = 5.0 + 4.0 * _trait(o, 64)
		d.bias = side * ((0.78 if _who.male else 1.0) + 0.12 * _trait(o, 66)) * (1.0 - 0.35 * _old)
	elif kind == "stride":
		d.broad = maxf(d.broad - 0.020, 0.165)      # side by side or one behind the other, but never on a line
		d.ahead = -side * (0.120 + 0.030 * _trait(o, 63))
		d.out[1 - free] = 13.0 + 6.0 * _trait(o, 65)
		d.out[free] = 4.0 + 4.0 * _trait(o, 64)
		d.bias = side * 0.5
	d.broad = maxf(d.broad, 0.15)
	var h: float = luck.call(67)      # most let the arms hang, second come folded hands (Hladek and Seeber 2025)
	var hips := 0.08 if _who.male else 0.14
	d.hands = "clasp" if h < 0.22 + 0.14 * _old else "hipL" if h > 1.0 - hips * 0.5 else "hipR" if h > 1.0 - hips else ""
	return d


## How a recording stands on average: the left foot as seen from the right one, how far each is turned out, how far the pelvis
## is over to the left one (0 = above the right foot, 1 = above the left one), how far its left side is up.
static func _base(c: Dictionary) -> Array:
	var n := 0.0
	var way := Vector3.ZERO
	var yaw := [0.0, 0.0]
	var over := 0.0
	var roll := 0.0
	var some: bool = c.has("warp")      # of a talk only what is used of it
	for i in 16:
		var p := Motion.sample(c.clip, _time(c, clip_length(c) * i / 15.0) if some else Motion.length(c.clip) * i / 16.0)
		if minf(p.contact[0], p.contact[1]) < 0.9:
			continue
		if c.get("mirror", false):
			p = p.mirrored(Motion.pairs())
		var f := _facing(p).inverse()
		var apart: Vector3 = f * ((p.ankle[0] as Vector3) - p.ankle[1])
		way += apart
		over += (f * (p.hips - (p.ankle[1] as Vector3))).x / maxf(apart.x, 0.05)
		roll += asin(clampf((p.rot[0] * Quaternion(Motion.Rig.profile().Hips.local).inverse() * Vector3(1, 0, 0)).y, -1.0, 1.0))
		for k in 2:
			yaw[k] += _heading(f * _sole(p, k)) * (1.0 if k == 0 else -1.0)
		n += 1.0
	return [way / n, yaw[0] / n, yaw[1] / n, over / n, roll / n] if n > 0.0 else []


## The feet go to where this person puts them: the same way at any moment, a foot does not move because the other one does.
func _stance(p: RefCounted, c: Dictionary) -> void:
	if _stand.is_empty():
		return
	if not c.has("feet"):
		c.feet = _base(c)
	if c.feet.is_empty():
		return
	var face := _facing(p)
	var d := Vector3(_stand.broad - c.feet[0].x, 0, _stand.ahead - c.feet[0].z)
	d = d.limit_length(0.2) * 0.5
	for k in 2:
		var out := 1.0 if k == 0 else -1.0
		var was := _sole(p, k)
		p.ankle[k] += Quaternion(Vector3.UP, _heading(was) - out * float(c.feet[1 + k])) * d * out      # as this foot points: while it stands it stays, even when the pelvis turns
		var now := Quaternion(Vector3.UP, out * (deg_to_rad(_stand.out[k]) - c.feet[1 + k])) * was
		var ball := Quaternion(Motion.Rig.profile()["LeftFoot" if k == 0 else "RightFoot"].global).inverse() * Vector3(0, -0.075, 0.145)
		p.ankle[k] += (was * ball - now * ball) * 0.5
		_set_sole(p, k, now)
	# the pelvis in the middle: which leg carries is up to the person, not to whoever was recorded
	p.hips += face * Vector3((0.5 - c.feet[3]) * _stand.broad, 0, 0)
	var soles := [_sole(p, 0), _sole(p, 1)]
	var roll := -rad_to_deg(c.feet[4])
	Gait.turn(p, "Hips", Vector3(0, 0, roll))
	for k in 2:
		_set_sole(p, k, soles[k])
	Gait.turn(p, "Spine", Vector3(0, 0, -roll * 0.75))
	Gait.turn(p, "Chest", Vector3(0, 0, -roll * 0.25))


## What the hands of this person do while nothing is to be done: some fold them before the body, some put one on the hip, for a
## while, then they hang again. The others do what was recorded: once in a while they fold the hands as well. Worked out for
## every clip of quiet standing: [{what, on, off = [left, right]}], seconds in the clip.
func _plan_hands() -> void:
	var o := absi(int(_who.get("own", 0)))
	var what: String = "" if loops() else _stand.get("hands", "")
	var hold := 9.5 + 3.0 * _trait(o, 71)
	for i in _main.size():
		var c: Dictionary = _main[i]
		c.erase("takes")
	for i in _main.size():
		var c: Dictionary = _main[i]
		if not c.get("own", false):
			continue
		var long := clip_length(c)
		var last: bool = i + 1 == _main.size() or float(c.get("start", 0.0)) + long > length() - 0.2
		var first := float(c.get("start", 0.0)) <= 0.0
		var l := []
		if what != "":
			var on := -2.2 if first else 1.3 + 0.5 * _trait(o, 70)
			while on < long:
				l.append({what = what, on = on, off = on + hold})
				on += hold + 6.5 + 2.0 * _trait(o, 72)
		else:
			var rate := maxf(float(c.get("rate", 1.0)), 0.05)
			for h: Array in _lets_be(c.clip):
				var on: float = (h[0] - float(c.get("from", 0.0))) / rate
				while on < long:
					if on > 0.6 or loops() and on > -7.0:
						l.append({what = "clasp", on = on, off = on + 5.5 + 1.5 * _trait(o, 71)})
					on += Motion.length(c.clip) / rate
		c.habits = []
		for e: Dictionary in l:
			var off: float = e.off
			e.off = [off, off]
			if not last:
				# before something else begins they let go, not in the middle of it; only a hand that is wanted there goes straight on
				if e.on > long - 4.5:
					continue
				var up := _wanted(_main[i + 1]) if off > long - 2.0 else [-1.0, -1.0]
				var at := maxf(up[0], up[1])
				if up[0] >= 0.0 and up[1] >= 0.0:
					at = minf(up[0], up[1])
				for k in 2:
					e.off[k] = minf(off, long - 1.2) if at < 0.0 else long + (up[k] - 0.50 if up[k] >= 0.0 else at - 0.42)
				if at >= 0.0:
					e.quick = [up[0] >= 0.0, up[1] >= 0.0]
					if e.what == "clasp":
						_main[i + 1].takes = [e, c]
			c.habits.append(e)


func _habit(p: RefCounted, c: Dictionary, t: float) -> void:
	if float(life.get("breath", 0.5)) <= 0.0:
		return
	for e: Dictionary in c.get("habits", []):
		if t < e.on or t > maxf(e.off[0], e.off[1]) + 5.0:
			continue
		if e.what == "clasp":
			_folds(p, t, e, c)
			continue
		var k := 0 if e.what == "hipL" else 1
		var from: Array = ["listen2_m", 25.4, 27.2] if _who.male else ["stand2_w", 11.5, 14.0]
		var q: RefCounted = Motion.sample(from[0], lerpf(from[1], from[2], 0.5 + 0.5 * sin(t * 0.7 + _me)))
		if k == 1:
			q = q.mirrored(Motion.pairs())
		var w := _ease((t - e.on) / 1.2) * (1.0 - _ease((t - e.off[k]) / 1.35))
		_arm_to(p, q, k, w, _ease((t - e.on - 0.4) / 0.9) * (1.0 - _ease((t - e.off[k]) / 0.9)))
		if not _places.has(e.what):
			_places[e.what] = Motion.hip_place(Motion.solve(q, _body), _body, k) if _body.has("trunk") else Vector2(0, 0.2)
		p.touch[k] = w
		p.place[k] = _places[e.what]


## Arm k of a pose on its way to that of another one. w: shoulder to wrist, fingers: the fingers, 0..1.
static func _arm_to(p: RefCounted, q: RefCounted, k: int, w: float, fingers: float) -> void:
	var side := "Left" if k == 0 else "Right"
	for i in p.rot.size():
		var b: String = Motion.bones()[i]
		if b.begins_with(side) and not (b.contains("Leg") or b.contains("Foot") or b.contains("Toes") or b.contains("Eye")):
			p.rot[i] = p.rot[i].slerp(q.rot[i], w if b.contains("Arm") or b.contains("Shoulder") or b.ends_with("Hand") else fingers).normalized()


## The hands find each other before the body and let go of each other again, seldom both at once: one comes first and lies down,
## the other one lays itself over it and only then its fingers close. When they part the fingers open first, the hand on top
## leaves, the other one follows, and an arm that falls swings out. on: when it begins, off: when each hand lets go.
func _folds(p: RefCounted, t: float, e: Dictionary, c: Dictionary) -> void:
	var o := absi(int(_who.get("own", 0)))
	if _folded.is_empty():
		_folded = _fold("stand3_m", 8.9, c)
	var under: int = _folded.under
	var much := [0.0, 0.0]
	var closed := [0.0, 0.0]
	for k in 2:
		var side := "Left" if k == 0 else "Right"
		var quick: bool = e.has("quick") and e.quick[k]      # a hand that is wanted elsewhere
		var come: float = t - e.on - (0.0 if k == under else 0.34 + 0.12 * _trait(o, 77))
		var go: float = t - e.off[k] - (0.40 + 0.14 * _trait(o, 78) if k == under and not e.has("quick") else 0.0)
		var long := 1.20 + 0.18 * _trait(o, 79)
		much[k] = _ease(come / long) * (1.0 - _ease((go - 0.10) / (0.75 if quick else long + 0.15)))
		closed[k] = _ease((come - 0.62 * long) / 0.55) * (1.0 - _ease(go / 0.5))
		_arm_to(p, _folded.pose, k, much[k], closed[k])
		var wide := sin(PI * clampf((come - 0.15) / long, 0.0, 1.0)) if go < 0.0 else sin(PI * clampf(go / 0.9, 0.0, 1.0))      # an open hand arrives, an open hand leaves
		var out := go - 0.8 * long
		var swing := 4.5 * smoothstep(0.0, 0.4, out) * exp(-maxf(out, 0.0) / 0.5) * sin(out * TAU / 1.25) * (0.0 if quick else 1.0)
		Gait.turn(p, side + "UpperArm", Vector3(swing, 0, 0))
		Gait.turn(p, side + "LowerArm", Vector3(swing * 0.6, 0, 0))
		for f: String in Hands.FINGERS:
			Gait.turn(p, side + f + "Proximal", Vector3(-9.0 * wide, 0, 0))
			Gait.turn(p, side + f + "Intermediate", Vector3(-7.0 * wide, 0, 0))
	for k in 2:
		_lies(p, k, much[k], much[1 - k], t)
	# hands in each other are never quite still: the upper one takes hold anew, rubs along the other one for a moment, the thumbs move
	var held := minf(closed[0], closed[1])
	if held > 0.0:
		var top := "Right" if under == 0 else "Left"
		var anew := _rests(t, 94, 2.4, 0.9).y * held
		for f in 4:
			var late: float = _rests(t - 0.06 * f, 94, 2.4, 0.9).y * held
			Gait.turn(p, top + Hands.FINGERS[f] + "Proximal", Vector3(-24.0 * late, 0, 0))
			Gait.turn(p, top + Hands.FINGERS[f] + "Intermediate", Vector3(-16.0 * late, 0, 0))
		for k in 2:
			var side := "Left" if k == 0 else "Right"
			var x: float = _rests(t, 95 + k, 1.7, 0.5).x * 13.0 + sin(t * 6.3 + k) * 7.0 * _rubs(t) + anew * 6.0
			Gait.turn(p, side + "ThumbProximal", Vector3(x * held, 0, 0))
			Gait.turn(p, side + "ThumbDistal", Vector3(x * 0.8 * held, 0, 0))
	p.touch[2] = maxf(p.touch[2], smoothstep(0.75, 1.0, minf(much[0], much[1])))


## When the folded hands rub along each other: 0..1, for a second or two, some people often, some hardly ever.
func _rubs(t: float) -> float:
	return smoothstep(0.1, 0.7, _rests(t, 93, 4.6, 2.2).y) * smoothstep(-0.5, 0.4, _trait(absi(int(_who.get("own", 0))), 80))


## Hand k where it lies when both are folded: it comes in a bow around the belly, and there it does not lie still for ever.
## other: how much the other hand is there; alone it lies on the belly, palm to the body.
func _lies(p: RefCounted, k: int, w: float, other: float, t: float) -> void:
	if w <= 0.0 or not _folded.has("rest"):
		return
	var at: Transform3D = _folded.rest[k]
	var ax: Basis = _folded.axes      # to the left of the body, up, to the front
	var q := at.basis.get_rotation_quaternion()
	var move := Vector3(0.013 * _rests(t, 91, 3.6, 1.2).x, 0.018 * _rests(t, 92, 4.4, 1.3).x + 0.004 * _breath(t, 1.0), 0.05 * (1.0 - w))
	at.origin += ax * move
	if k != _folded.under:
		var rub := _rubs(t)
		at.origin += q * Vector3(0, 1, 0) * 0.013 * sin(t * 6.6) * rub + (ax.z * 0.007 + q * Vector3(0, -0.018, 0)) * _rests(t, 94, 2.4, 0.9).y      # off, a little back and on again
		q = q * Quaternion(Vector3(0, 0, 1), 0.07 * sin(t * 6.6 + 0.6) * rub)
	var palm := q * Vector3(0, 0, 1)
	var alone := 0.75 * smoothstep(0.15, 0.95, 1.0 - other)
	if alone > 0.0 and palm.dot(ax.z) < 0.98:
		q = Quaternion.IDENTITY.slerp(Quaternion(palm, -ax.z), alone) * q
	p.rest[k] = [Transform3D(Basis(q.normalized()), at.origin), w]


## When the left and the right hand are raised in a clip, seconds; -1 = not soon: until then they need not hang first.
static func _wanted(c: Dictionary) -> Array:
	var o := [-1.0, -1.0]
	if String(c.clip).begins_with("@"):
		return o
	for i in 16:
		var p := Motion.sample(c.clip, _time(c, i * 0.1))
		if c.get("mirror", false):
			p = p.mirrored(Motion.pairs())
		for k in 2:
			if o[k] < 0.0 and _up(p, k) > 0.45:
				o[k] = i * 0.1
	return o


## When the hands are folded in a recording of somebody who stands: [begin, end, from, to]; between from and to its arms are not used.
static func _lets_be(clip: String) -> Array:
	return Motion.info(clip).get("held", []).filter(func(h: Array) -> bool: return h[0] == "clasp").map(func(h: Array) -> Array: return [float(h[1]) - 1.1, float(h[2]), float(h[1]) - 1.3, float(h[2]) + 1.3])


## The arms of this person with the hands folded: one holds them before the belly, another lets them hang down before the belt,
## near the middle and close to the body, whatever build it has. c: how this person stands. -> {pose, under: the hand that lies below, rest: where both
## are, seen from the hips}
func _fold(clip: String, at: float, c: Dictionary) -> Dictionary:
	var o := absi(int(_who.get("own", 0)))
	var arms := Motion.sample(clip, at)
	if _trait(o, 73) > 0.0:
		arms = arms.mirrored(Motion.pairs())
	var own := Motion.sample(c.clip, 1.0)
	if c.get("mirror", false):
		own = own.mirrored(Motion.pairs())
	_carriage(own, 1.0)
	var hang: RefCounted = own.copy()
	own.blend(arms, 1.0, mask("arms"), false)
	for side: String in ["Left", "Right"]:      # the shoulders stay down and back: they were drawn up for something else in that recording
		var i := Motion.bone(side + "Shoulder")
		own.rot[i] = own.rot[i].slerp(hang.rot[i], 0.9)
	var q: RefCounted = own.copy()
	if not _body.has("trunk"):
		return {pose = q, under = o % 2}
	var s: Dictionary
	# as high as the elbows of this person are bent: arms that are stretched for it look stiff, whoever they belong to
	var bent := 45.0 + 15.0 * _trait(o, 74)
	for n in 14:
		q = own.copy()
		for side: String in ["Left", "Right"]:
			Gait.turn(q, side + "LowerArm", Vector3(-22, 0, 0))
			Gait.turn(q, side + "UpperArm", Vector3(-3, 0, 0))
		s = Motion.solve(q, _body)
		q.touch[2] = 1.0
		Motion.clasp(s, q, _body, Vector3(0.025 * _trait(o, 75), 0.06 + 0.035 * n, 0.04))      # between hip joints and shoulders
		for turn in 3:
			Motion.let_hang(s, _body)
		Motion.clasp(s, q, _body)
		for i in q.rot.size():
			if Motion.bones()[i].contains("Arm") or Motion.bones()[i].ends_with("Hand"):
				q.rot[i] = s.rot[i]
		var least := INF
		for k in 2:
			var arm: Array = _body.arms[k]
			least = minf(least, rad_to_deg(((s.x[arm[1]] as Vector3) - s.x[arm[0]]).angle_to((s.x[arm[2]] as Vector3) - s.x[arm[1]])))
		if least > bent:
			break
	q.touch[2] = 1.0      # as the hands lie on this body, with the fingers around each other
	for k in 2:
		for f in 4:
			for j in 3:
				var b: String = ("Left" if k == 0 else "Right") + Hands.FINGERS[f] + ["Proximal", "Intermediate", "Distal"][j]
				q.rot[Motion.bone(b)] = Quaternion(Motion.Rig.profile()[b].local) * Quaternion(Vector3.RIGHT, deg_to_rad([34.0, 48.0, 28.0][j] * (0.85 + 0.1 * f)))
	var rest := []
	var axes: Basis
	for n in 3:
		s = Motion.solve(q, _body)
		Motion.to_rest(s, q, _body)
		Motion.keep_out(s, _body, q)
		Motion.clasp(s, q, _body)
		var back := (s.g[0] as Quaternion).inverse()
		var trunk := Motion._trunk(s, _body)
		axes = Basis(back * (trunk.side as Vector3), back * ((trunk.up as Vector3).normalized()), back * (trunk.front as Vector3))
		rest = [0, 1].map(func(k: int) -> Transform3D:
			var hand: int = _body.arms[k][2]
			return Transform3D(Basis((back * s.g[hand] as Quaternion).normalized()), back * ((s.x[hand] as Vector3) - s.x[0])))
		q.rest = rest.map(func(at: Transform3D) -> Array: return [at, 1.0])
	return {pose = q, rest = rest, axes = axes, under = 0 if rest[0].origin.dot(axes.z) < rest[1].origin.dot(axes.z) else 1}


## The carriage: how the pelvis is tipped, the back bent and the head held, one shoulder lower than the other one.
func _carriage(p: RefCounted, alive: float) -> void:
	var o := absi(int(_who.get("own", 0)))
	var w := alive * smoothstep(0.72, 0.9, p.hips.y) * (1.0 - 0.6 * smoothstep(0.2, 0.8, p.speed.length()))
	if w <= 0.0 or o == 0:
		return
	var tip := _trait(o, 80) * 3.0
	var back := _trait(o, 81) * 4.0
	var side := _trait(o, 82) * 1.8
	var turn := _trait(o, 83) * 3.5 * (1.0 - smoothstep(0.2, 0.8, p.speed.length()))
	var soles := [_sole(p, 0), _sole(p, 1)]
	Gait.turn(p, "Hips", Vector3(tip, turn, 0) * w)
	for k in 2:
		_set_sole(p, k, soles[k])
	Gait.turn(p, "Spine", Vector3(-tip * 0.9, 0, side * 0.4) * w)
	Gait.turn(p, "Chest", Vector3(back * 0.4 - tip * 0.1, -turn * 0.3, side * 0.6) * w)
	Gait.turn(p, "UpperChest", Vector3(back * 0.6, 0, 0) * w)
	Gait.turn(p, "Neck", Vector3(back * 0.5, -turn * 0.35, -side * 0.5) * w)
	Gait.turn(p, "Head", Vector3(-back * 1.5 + _trait(o, 84) * 2.5, -turn * 0.35, -side * 0.5 + _trait(o, 85) * 2.2) * w)


## Who stands for long puts a foot somewhere else now and then. The recordings were made on a mark and hardly do it:
## where none of them lifts a foot for a while, this person does.
func _plan_steps() -> void:
	if loops() or float(life.get("breath", 0.5)) <= 0.0:
		return
	var h := absi(int(_who.get("own", 0))) + seed * 7
	var last := 0.0      # when a foot came down last
	var side := h % 2
	var n := 0
	for i in _main.size():
		var c: Dictionary = _main[i]
		var s: float = c.get("start", 0.0)
		var end := s + clip_length(c)
		c.erase("moves")
		if not _planted(c) or not _stands(c) or Motion.info(c.clip).get("tag", "") not in ["idle", "talk"]:
			last = end
			continue
		var air := _airs(c, s, end)
		var l := []
		if i > 0 and not _planted(_main[i - 1]):
			last = s
		while true:
			var often := Vector2(6.6, 1.8) if Motion.info(c.clip).get("tag", "") == "idle" else Vector2(8.0, 3.0)      # who has nothing to do moves sooner
			var t := maxf(last + often.x + often.y * _trait(h + 1, 40 + n), s + float(c.get("blend", 0.3)) + 1.0)
			var len := 0.42 + 0.05 * _trait(h + 1, 60 + n)
			var hit := true
			while hit:      # not while the recording moves a foot itself
				hit = false
				for a: Vector2 in air:
					if t + len > a.x - 1.6 and t < a.y + 1.6:
						t = a.y + 2.5 + 0.7 * _trait(h + 1, 80 + n)
						hit = true
			if t + len > end - 1.5:
				break
			if absf(_stand.get("bias", 0.0)) > 0.4 and n % 4 != 3:      # who stands on one leg moves the other foot
				side = 1 if _stand.side > 0.0 else 0
			l.append({side = side, from = t - s, to = t - s + len, d = Vector3.ZERO, yaw = 0.0, n = n})
			last = t + len
			side = 1 - side
			n += 1
		if not air.is_empty():
			last = maxf(last, (air[-1] as Vector2).y)
		if not l.is_empty():
			c.moves = l


## Where the small steps of main clip i go: to where this person puts that foot, never twice at the same place, seen from where
## both feet really are by then, which is not where the recording has them. So nobody ends up with the feet on one line.
func _aim(i: int) -> void:
	var c: Dictionary = _main[i]
	var f: Dictionary = _feet[i]
	var h := absi(int(_who.get("own", 0))) + seed * 7 + 1
	var at := [Vector3.ZERO, Vector3.ZERO]
	var to_yaw := [0.0, 0.0]
	for m: Dictionary in c.get("moves", []):
		var side: int = m.side
		var out := 1.0 if side == 0 else -1.0
		var q := Motion.sample(c.clip, _time(c, m.from))
		if c.get("mirror", false):
			q = q.mirrored(Motion.pairs())
		if c.get("own", false) or c.has("warp"):
			_stance(q, c)
		var turned := 0.0
		if f.has("d"):
			for k in 2:
				if m.from < f.till[k].y:
					q.ankle[k] += f.d[k]
					turned += f.yaw[k] if k == side else 0.0
		var face := _facing(q)
		var now: Vector3 = face.inverse() * ((q.ankle[side] as Vector3) + at[side] - q.ankle[1 - side] - at[1 - side])
		var ahead: float = float(_stand.get("ahead", 0.0)) * out + 0.050 * _trait(h, 120 + m.n)
		if absf(ahead - now.z) < 0.035:      # a step that is worth it
			ahead = now.z + (0.055 if ahead > now.z else -0.055)
		var broad := maxf(float(_stand.get("broad", 0.235)) + 0.030 * _trait(h, 100 + m.n), 0.14)
		var goal := Vector3(out * clampf(broad - now.x * out, -0.11, 0.17), 0, clampf(ahead - now.z, -0.14, 0.14))
		var yaw: float = out * deg_to_rad(clampf(5.0 * _trait(h, 160 + m.n) + float((_stand.get("out", [9.0, 9.0]) as Array)[side]) - rad_to_deg((_heading(face.inverse() * _sole(q, side)) + turned) * out), -16.0, 16.0))
		m.d = face * goal
		m.yaw = yaw - to_yaw[side]
		at[side] += face * goal
		to_yaw[side] = yaw


## The steps of _plan_steps: where the feet are at a moment, and how the body goes along.
static func _moves(p: RefCounted, l: Array, t: float) -> void:
	for m: Dictionary in l:
		var x := smoothstep(0.10, 0.92, (t - m.from) / (m.to - m.from))
		if x <= 0.0:
			break
		p.ankle[m.side] += m.d * x
		_set_sole(p, m.side, Quaternion(Vector3.UP, m.yaw * x) * _sole(p, m.side))
	for m: Dictionary in l:
		p.hips += (m.d as Vector3) * 0.58 * smoothstep(m.from - 0.1, m.to + 0.7, t)
		# the body takes the new direction with it: pelvis first, the head keeps looking where it looks
		var x := _ease((t - m.from + 0.3) / (m.to - m.from + 0.9)) * rad_to_deg(m.yaw)
		var soles := [_sole(p, 0), _sole(p, 1)]
		Gait.turn(p, "Hips", Vector3(0, x * 0.45, 0))
		Gait.turn(p, "Chest", Vector3(0, x * 0.25, 0))
		Gait.turn(p, "Neck", Vector3(0, -x * 0.3, 0))
		for k in 2:
			_set_sole(p, k, soles[k])
		_step(p, m.side, Vector2(m.from, m.to), maxf((m.d as Vector3).length() + absf(m.yaw) * 0.13, 0.11), t)


## Where the pelvis looks to, as a turn about the vertical.
static func _facing(p: RefCounted) -> Quaternion:
	var f: Vector3 = (p.rot[0] * Quaternion(Motion.Rig.profile().Hips.local).inverse()) * Vector3(0, 0, 1)
	return Quaternion(Vector3.UP, atan2(f.x, f.z))


## Legs of another pose under somebody who sits.
static func _seat(p: RefCounted, q: RefCounted) -> void:
	var turn := _facing(p) * _facing(q).inverse()
	var flat := Vector3(1, 0, 1)
	for k in 2:
		p.ankle[k] = p.hips * flat + turn * ((q.ankle[k] as Vector3) - q.hips * flat)
		p.contact[k] = q.contact[k]
		p.load[k] = q.load[k]
		var side := "Left" if k == 0 else "Right"
		for b: String in ["UpperLeg", "LowerLeg", "Foot", "Toes"]:
			var i := Motion.bone(side + b)
			p.rot[i] = q.rot[i]
		var up := Motion.bone(side + "UpperLeg")
		p.rot[up] = (p.rot[0].inverse() * turn * q.rot[0] * q.rot[up]).normalized()


## How strongly the hands strike at a time of the recording, 0..1.6.
static func _into(c: Dictionary, at: float) -> float:
	var into := 0.0
	for s: Array in Motion.info(c.clip).get("strokes", []):
		var u := at - float(s[0])
		if absf(u) < 1.2:
			into += float(s[1]) * exp(-pow((u - 0.06) / (0.22 if u < 0.06 else 0.42), 2.0))
	return minf(into, 1.6)


## Swinging arms pass the thighs. How far they have to be held off so that the hands never touch them: radians, left and right.
func _wide(poses: Array) -> Vector2:
	var o := Vector2.ZERO
	if not _body.has("thigh"):
		return o
	for p: RefCounted in poses:
		var need := Vector2.ZERO
		for n in 3:      # until nothing touches any more
			var q: RefCounted = p.copy()
			_abduct(q, need)
			var s := Motion.solve(q, _body)
			var side: Vector3 = (s.x[_body.legs[0][0]] as Vector3) - s.x[_body.legs[1][0]]
			side = side.normalized()
			var more := Vector2.ZERO
			for k in 2:
				var hand: int = _body.arms[k][2]
				var x: Vector3 = s.x[hand]
				var top: Vector3 = s.x[_body.arms[k][0]]
				var t := s.duplicate(true)
				Motion.keep_out(t, _body)
				var out: float = ((t.x[hand] as Vector3) - x).dot(side) * (1.0 if k == 0 else -1.0)
				more[k] = maxf(out / maxf(top.y - x.y, 0.25), 0.0)
			need += more
			if more.length() < 0.01:
				break
		o = o.max(need)
	return o.clamp(Vector2.ZERO, Vector2(0.24, 0.24))


## The way round the thigh in every 24th of a step cycle: an arm gives way where it passes, and is near the body before and after.
static func _round_the_thigh(need: Array) -> Array:
	var o := []
	var most := Vector2.ZERO
	for v: Vector2 in need:
		most = most.max(v)
	for i in 24:
		var b := most * 0.3
		for j in 24:
			var d := absi(i - j)
			d = mini(d, 24 - d)
			var v: Vector2 = need[j]
			var spare := Vector2(smoothstep(0.0, 0.01, v.x), smoothstep(0.0, 0.01, v.y)) * 0.026      # some swings are wider than others
			b = b.max((v + spare) * pow(cos(minf(d / 7.0, 1.0) * PI * 0.5), 2.0) if d > 1 else v + spare)
		o.append(b)
	var soft := []
	for i in 24:
		soft.append(((o[i - 1] as Vector2) + o[i] * 2.0 + o[(i + 1) % 24]) * 0.25 + most.clampf(0.0, 0.02))
	return soft


static func _abduct(p: RefCounted, a: Vector2) -> void:
	for k in 2:
		if a[k] < 0.002:
			continue
		var side := "Left" if k == 0 else "Right"
		var g := Quaternion.IDENTITY
		for b: String in ["Hips", "Spine", "Chest", "UpperChest", side + "Shoulder"]:
			g *= p.rot[Motion.bone(b)]
		var chest := g * Quaternion(Motion.Rig.profile()[side + "Shoulder"].global).inverse()
		var front := chest * Vector3(0, 0, 1)
		var i := Motion.bone(side + "UpperArm")
		p.rot[i] = (g.inverse() * Quaternion(front.normalized(), a[k] if k == 0 else -a[k]) * g * p.rot[i]).normalized()


static func _way(set_name: String) -> Vector3:
	return Motion.clip(Gait.walker(set_name).walk[0]).speed.normalized()


static func _ground(p: RefCounted, r: Transform3D) -> Transform3D:
	var f: Vector3 = r.basis * ((p.rot[0] * Quaternion(Motion.Rig.profile().Hips.local).inverse()) * Vector3(0, 0, 1))
	var o: Vector3 = r * p.hips
	return Transform3D(Basis(Vector3.UP, atan2(f.x, f.z)), Vector3(o.x, 0, o.z))


## Time in the recording for a time in the scene.
static func _time(c: Dictionary, t: float) -> float:
	return Talk.at(c.warp, t + float(c.start)) if c.has("warp") else t * float(c.get("rate", 1.0)) + float(c.get("from", 0.0))


## Recordings made on the spot: whoever comes from one to the next keeps the feet where they are.
static func _planted(c: Dictionary) -> bool:
	if String(c.clip).begins_with("@"):
		return false
	var i := Motion.info(c.clip)
	return Motion.clip(c.clip).speed.length() < 0.05 and i.get("tag", "") not in ["fall", "gait", "ground"]


## When a foot leaves the ground and when it is down again, seconds from the start of the entry: the first time, or the
## last time before a moment.
static func _lifted(c: Dictionary, side: int, before := -1.0) -> Vector2:
	var k := Motion.clip(c.clip)
	var on: PackedByteArray = k.contact
	var fps := Motion.fps(c.clip)
	if c.get("mirror", false):
		side = 1 - side
	var up := -1.0
	var t := 0.0
	var last := Vector2(1e6, 1e6)
	var end := clip_length(c) + 1.0 if before < 0.0 else before
	while t < end:
		var f := int(_time(c, t) * fps)
		f = f % (k.frames - 1) if k.loop else mini(f, k.frames - 1)
		if on[f * 2 + side] == 0:
			if up < 0.0:
				up = t
		elif up >= 0.0:
			if t - up > 0.12:
				last = Vector2(up, t)
				if before < 0.0:
					return last
			up = -1.0
		t += 1.0 / 60.0
	if before >= 0.0:
		return last if up < 0.0 else Vector2(1e6, 1e6)      # still in the air: no place yet
	return Vector2(up, up + 0.4) if up >= 0.0 else last


## Pose of main clip i with the feet where they were when it began. They get to the places of the recording with the
## first step it brings, or with a step of their own when it brings none. The last step before the next recording already
## lands where that one needs it.
func _own_feet(i: int, p: RefCounted, t: float) -> void:
	var f: Dictionary = _feet[i]
	var mean := Vector3.ZERO
	if f.has("d"):
		for k in 2:
			var from: float = f.till[k].x
			var to: float = f.till[k].y
			var w := 1.0 - _along(p, k, f.path[k], from, to, t)
			if f.own[k]:
				w = 1.0 - smoothstep(0.10, 0.92, (t - from) / (to - from))
			var d: Vector3 = f.d[k] * w
			p.ankle[k] += d
			mean += f.d[k] * 0.5 * (1.0 - smoothstep(from - 0.15, to + 0.25, t))
			if absf(f.yaw[k]) * w > 0.002:
				_set_sole(p, k, Quaternion(Vector3.UP, f.yaw[k] * w) * _sole(p, k))
	for e: Dictionary in f.land:
		var w := _along(p, e.side, e.path, e.from, e.to, t)
		p.ankle[e.side] += e.d * w
		mean += e.d * 0.5 * smoothstep(e.from - 0.15, e.to + 0.25, t)
		if absf(e.yaw) * w > 0.002:
			_set_sole(p, e.side, Quaternion(Vector3.UP, e.yaw * w) * _sole(p, e.side))
	p.hips += mean * smoothstep(0.62, 0.95, p.hips.y)      # who sits stays on the seat
	if f.has("d"):
		for k in 2:
			if f.own[k]:
				_step(p, k, f.till[k], (f.d[k] as Vector3).length() + absf(f.yaw[k]) * 0.13, t)


## How much of its way a foot has made in the recording, 0..1. A step that is to end elsewhere gets as much of the difference,
## so that it goes there straight and not in a detour.
static func _along(p: RefCounted, k: int, path: Array, from: float, to: float, t: float) -> float:
	var x := smoothstep(from, to, t)
	if path.is_empty() or t <= from or t >= to:
		return x
	var way: Vector3 = (path[1] - path[0]) * Vector3(1, 0, 1)
	var l := way.length()
	if l < 0.04:
		return x
	var y := clampf(((p.ankle[k] as Vector3) - path[0]).dot(way) / (l * l), 0.0, 1.0)
	y = lerpf(y, 1.0, smoothstep(0.85, 1.0, (t - from) / (to - from))) * smoothstep(0.0, 0.12, (t - from) / (to - from))
	return lerpf(x, y, smoothstep(0.04, 0.10, l))


## Where a foot stands in the recording before and after a step.
func _path(c: Dictionary, k: int, at: Vector2) -> Array:
	if at.x > 1e5 or String(c.clip).begins_with("@"):
		return []
	var a: RefCounted = _entry(c, at.x, 1.0)[0]
	var b: RefCounted = _entry(c, at.y, 1.0)[0]
	return [a.ankle[k], b.ankle[k]]


## A small step on the spot, as 98 of them in the recordings of real conversations go: the pelvis starts for the leg that stays
## three quarters of a second before, is almost above it while the other foot is in the air for a third of a second, and comes
## back over the next second. The hip of the free leg sinks, the trunk leans to the side that carries, the head stays level.
static func _step(p: RefCounted, k: int, at: Vector2, far: float, t: float) -> void:
	var len := at.y - at.x
	var lead := clampf(at.x + 0.1, 0.72, 1.0)
	if t < at.x - lead or t > at.y + 1.2 or far < 0.005:
		return
	var much := clampf(far / 0.14, 0.3, 1.0)
	var on := _ease((t - at.x + lead) / lead) * (1.0 - _ease((t - at.y + 0.08) / 1.25))
	on = (on + 0.22 * on * (1.0 - on)) * smoothstep(0.7, 0.9, p.hips.y)      # who sits has no weight on the feet
	var flat := Vector3(1, 0, 1)
	var other: Vector3 = p.ankle[1 - k] * flat
	var span: Vector3 = (p.ankle[k] as Vector3) * flat - other
	var wide := span.length()
	if wide > 0.02:
		var h: float = (p.hips * flat - other).dot(span) / (wide * wide)      # 0 = above the foot that stays, 1 = above the other one
		# not further than needed, and without a wall where it ends
		var way := h - 0.13
		p.hips -= span * (0.5 * (way + sqrt(way * way + 0.004))) * on
	var front := _facing(p) * Vector3(0, 0, 1)
	p.hips += front * clampf((other - p.hips * flat).dot(front) + 0.045, -0.05, 0.05) * 0.4 * on
	var roll := (-3.4 if k == 0 else 3.4) * on
	var soles := [_sole(p, 0), _sole(p, 1)]
	Gait.turn(p, "Hips", Vector3(0, 0, roll))
	Gait.turn(p, "Spine", Vector3(0, 0, -roll * 0.95))
	Gait.turn(p, "Chest", Vector3(0, 0, -roll * 0.75))
	Gait.turn(p, "Neck", Vector3(0, 0, roll * 0.25))
	Gait.turn(p, "Head", Vector3(0, 0, roll * 0.25))
	for i in 2:
		_set_sole(p, i, soles[i])
	_knee_over(p, k, on)
	var u := (t - at.x) / len
	var peel := smoothstep(-0.42, 0.18, u) * (1.0 - smoothstep(0.35, 0.94, u))
	var air := pow(sin(pow(clampf((u - 0.04) / 0.92, 0.0, 1.0), 0.85) * PI), 1.3)
	var sole := _sole(p, k)
	var y := _heading(sole)
	# a leg that is bent already needs less: the foot only just clears the ground
	var side := "Left" if k == 0 else "Right"
	var bent := absf(rad_to_deg((p.rot[Motion.bone(side + "LowerLeg")] as Quaternion).get_angle()))
	var little := lerpf(1.0, lerpf(0.9, 0.45, smoothstep(0.55, 0.75, p.hips.y)), smoothstep(12.0, 38.0, bent))      # on a chair one sees it
	var less := 1.0 - smoothstep(0.078, 0.105, p.ankle[k].y)      # the recording has it up already: not again on top of that
	var a := deg_to_rad(lerpf(11.0, 23.0, much)) * peel * little * less
	var ball := Quaternion(Vector3.UP, y) * Vector3(0, -0.075, 0.145)
	var q := Quaternion((Quaternion(Vector3.UP, y) * Vector3(1, 0, 0)).normalized(), a)
	p.ankle[k] += ball - q * ball + Vector3(0, air * (0.012 + 0.022 * much) * lerpf(little, 1.0, 0.5) * less, 0)
	_set_sole(p, k, q * sole)
	var toe := Motion.bone("LeftToes" if k == 0 else "RightToes")      # they stay flat as long as they are on the ground
	var flat_: Quaternion = (_sole(p, k).inverse() * sole * p.rot[toe]).normalized()
	p.rot[toe] = p.rot[toe].slerp(flat_, 1.0 - smoothstep(0.05, 0.35, u))
	if u > 0.04 and u < 0.95:
		p.contact[k] = 0.0
		p.load[k] = 0.0


static func _ease(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return u * u * u * (u * (u * 6.0 - 15.0) + 10.0)


## A knee that bends goes where the toes point.
static func _knee_over(p: RefCounted, k: int, much: float) -> void:
	var side := "Left" if k == 0 else "Right"
	var up := Motion.bone(side + "UpperLeg")
	var hips: Quaternion = p.rot[Motion.bone("Hips")]
	var sole := _sole(p, k)
	var front := Vector3.DOWN.cross(hips * p.rot[up] * p.rot[Motion.bone(side + "LowerLeg")] * Vector3(1, 0, 0))
	if Vector2(front.x, front.z).length() < 0.3:
		return
	var off := wrapf(_heading(sole) - atan2(front.x, front.z), -PI, PI)
	p.rot[up] = (hips.inverse() * Quaternion(Vector3.UP, clampf(off, -0.4, 0.4) * much) * hips * p.rot[up]).normalized()
	_set_sole(p, k, sole)


static func _set_sole(p: RefCounted, k: int, q: Quaternion) -> void:
	var side := "Left" if k == 0 else "Right"
	var g: Quaternion = p.rot[Motion.bone("Hips")] * p.rot[Motion.bone(side + "UpperLeg")] * p.rot[Motion.bone(side + "LowerLeg")]
	p.rot[Motion.bone(side + "Foot")] = (g.inverse() * q).normalized()


static func _heading(q: Quaternion) -> float:
	var f := q * Quaternion(Motion.Rig.profile()["LeftFoot"].global).inverse() * Vector3(0, 0, 1)
	return atan2(f.x, f.z)


## No step is like the one before: as measured on walking people the feet come down one or two centimetres and about two
## degrees elsewhere each time. The place stays as long as the foot is on the ground. first, last: phase of the whole walk;
## its first and last steps fit what comes before and after.
func _footfalls(p: RefCounted, phase: float, first: float, last: float, much: float) -> void:
	var front := _facing(p)
	var mean := Vector3.ZERO
	for k in 2:
		var x := phase - 0.5 * k
		var n := int(floorf(x))
		var at := []
		for i in 2:
			var here := n + i
			if here + 0.5 * k < first + 0.9 or here + 0.5 * k > last - 1.1:
				at.append([Vector3.ZERO, 0.0])
			else:
				var r := func(q: int) -> float: return fposmod(sin(_me * 3.7 + here * 12.9898 + k * 4.1 + q * 78.233) * 43758.5453, 1.0) * 2.0 - 1.0
				at.append([Vector3(r.call(1) * 0.016, 0, r.call(2) * 0.024), deg_to_rad(r.call(3) * 3.2)])
		var u := smoothstep(0.66, 0.96, x - n)
		var d: Vector3 = front * (at[0][0] as Vector3).lerp(at[1][0], u) * much
		var yaw: float = lerpf(at[0][1], at[1][1], u) * much
		p.ankle[k] += d
		mean += d * 0.5
		var was := _sole(p, k)
		var now := Quaternion(Vector3.UP, yaw) * was
		var ball := Quaternion(Motion.Rig.profile()["LeftFoot" if k == 0 else "RightFoot"].global).inverse() * Vector3(0, -0.075, 0.145)
		p.ankle[k] += was * ball - now * ball
		_set_sole(p, k, now)
	p.hips += mean * 0.6


## Where every main clip starts: hips and heading fit the clip before.
func _starts(hip: float) -> void:
	_roots = []
	_feet = []
	var l := _main
	for i in l.size():
		var r := Transform3D.IDENTITY
		_feet.append({land = []})
		if i > 0:
			var t: float = l[i].get("start", 0.0)
			var before := _entry(l[i - 1], t - l[i - 1].get("start", 0.0), hip)
			_own_feet(i - 1, before[0], t - l[i - 1].get("start", 0.0))
			var now := _entry(l[i], 0.0, hip)
			var a := _ground(before[0], _roots[i - 1] * before[1])
			var b := _ground(now[0], now[1])
			var turned := []
			if l[i].get("on_foot", false):      # the left foot has just come down and stays where it is: that is, where it lies flat
				var fa := _entry(l[i - 1], t + FLAT - l[i - 1].get("start", 0.0), hip)
				var fb := _entry(l[i], FLAT, hip)
				a.origin = (_roots[i - 1] * fa[1]) * (fa[0].ankle[0] as Vector3) * Vector3(1, 0, 1)
				b.origin = fb[1] * (fb[0].ankle[0] as Vector3) * Vector3(1, 0, 1)
				turned = [(_roots[i - 1].basis * fa[1].basis).get_rotation_quaternion() * _sole(fa[0], 0), fb[1].basis.get_rotation_quaternion() * _sole(fb[0], 0)]
			if l[i].get("keep_heading", false):
				a.basis = Basis.IDENTITY
				b.basis = Basis.IDENTITY
			elif l[i].get("follows", false):      # recordings of one talk share their front
				a.basis = _roots[i - 1].basis
				b.basis = Basis.IDENTITY
			r = a * b.affine_inverse()
			if not turned.is_empty():      # it is turned in the air to where the next recording has it, not on the ground
				var over: float = t - l[i - 1].get("start", 0.0)
				var yaw := wrapf(_heading(r.basis.get_rotation_quaternion() * turned[1]) - _heading(turned[0]), -PI, PI)
				_feet[i - 1].land.append({side = 0, d = Vector3.ZERO, yaw = clampf(yaw, -0.6, 0.6), from = over - 0.36, to = over - 0.03, path = []})
			if _planted(l[i - 1]) and _planted(l[i]):
				r = _stay(i, before[0], _roots[i - 1] * before[1], now[0], r, now[1])
		_aim(i)
		_roots.append(r)
	_off_ground()


## When a foot is in the air: spans of time of the whole scene.
func _off_ground() -> void:
	_lifts = []
	for i in _main.size():
		var c: Dictionary = _main[i]
		var s: float = c.get("start", 0.0)
		var end := s + clip_length(c)
		if i + 1 < _main.size():
			end = float(_main[i + 1].start) + float(_main[i + 1].get("blend", 0.3)) * 0.7
		if String(c.clip).begins_with("@") or Motion.clip(c.clip).speed.length() > 0.05:
			_lifts.append(Vector2(s, end))
			continue
		for k in 2:
			if _feet[i].get("own", [false, false])[k]:
				_lifts.append(_feet[i].till[k] + Vector2(s, s))
		for m: Dictionary in c.get("moves", []):
			_lifts.append(Vector2(s + m.from, s + m.to))
		_lifts.append_array(_airs(c, s, end))


## Spans of time in which a recording has a foot in the air, seconds of the scene.
static func _airs(c: Dictionary, s: float, end: float) -> Array:
	var o := []
	var m := Motion.clip(c.clip)
	var on: PackedByteArray = m.contact
	var fps := Motion.fps(c.clip)
	var from := -1.0
	var t := s
	while t < end:
		var f := int(_time(c, t - s) * fps)
		f = f % (m.frames - 1) if m.loop else mini(f, m.frames - 1)
		var up := on[f * 2] == 0 or on[f * 2 + 1] == 0
		if up and from < 0.0:
			from = t
		elif not up and from >= 0.0:
			o.append(Vector2(from, t))
			from = -1.0
		t += 1.0 / 60.0
	if from >= 0.0:
		o.append(Vector2(from, end))
	return o


## 1 while both feet stand, going down softly before one of them leaves the ground.
func _firm(t: float) -> float:
	var d := INF
	for l: Vector2 in _lifts:
		d = minf(d, maxf(l.x - t, t - l.y))
	return smoothstep(0.0, 0.8, d)


## From one recording on the spot to the next: which foot stays, how the other one gets to its place, and how far the
## ground of the new recording moves so that they fit. Returns that ground.
func _stay(i: int, a: RefCounted, ra: Transform3D, b: RefCounted, r: Transform3D, go: Transform3D) -> Transform3D:
	var c: Dictionary = _main[i]
	var bl := float(c.get("blend", 0.3))
	var rb := r * go
	var old := []
	var off: Array[Vector3] = []
	var yaw := [0.0, 0.0]
	var up: Array[Vector2] = [_lifted(c, 0), _lifted(c, 1)]
	for k in 2:
		var q := ra.basis.get_rotation_quaternion() * _sole(a, k)
		old.append([ra * (a.ankle[k] as Vector3), q])
		off.append(((old[k][0] as Vector3) - rb * (b.ankle[k] as Vector3)) * Vector3(1, 0, 1))
		yaw[k] = wrapf(_heading(q) - _heading(rb.basis.get_rotation_quaternion() * _sole(b, k)), -PI, PI)
	var move := Vector3.ZERO
	var step := -1
	var own := [false, false]
	var sits: bool = b.hips.y < 0.75
	if not sits and not c.get("follows", false):      # the feet say where the front is, not the pelvis, which turns to and fro: the trunk flows over
		var there := [1.0 if a.contact[0] > 0.5 else 0.0, 1.0 if a.contact[1] > 0.5 else 0.0]
		var n: float = there[0] + there[1]
		if n > 0.0:
			var turn := clampf((yaw[0] * there[0] + yaw[1] * there[1]) / n, -0.6, 0.6)
			var around: Vector3 = (((old[0][0] as Vector3) * there[0] + (old[1][0] as Vector3) * there[1]) / n) * Vector3(1, 0, 1)
			r = Transform3D(Basis.IDENTITY, around) * Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -around) * r
			rb = r * go
			for k in 2:
				off[k] = ((old[k][0] as Vector3) - rb * (b.ankle[k] as Vector3)) * Vector3(1, 0, 1)
				yaw[k] = wrapf(yaw[k] - turn, -PI, PI)
	if sits:
		var first := 0 if off[0].length() > off[1].length() else 1
		if off[1 - first].length() < 0.06:      # one of them is as good as there: it stays, somebody on a chair may slide a little
			move = off[1 - first]
		for k in 2:      # one after the other they are put where the new recording has them
			own[k] = (off[k] - move).length() > 0.02 or absf(yaw[k]) > 0.15
		var from := 0.06
		for k: int in [first, 1 - first]:      # the further, the longer it takes
			if own[k]:
				var len := clampf(0.34 + (off[k] - move).length() * 1.3, 0.36, 0.56)
				up[k] = Vector2(from, from + len)
				from += len - 0.04
	else:
		var mean := (off[0] + off[1]) * 0.5
		var before: Dictionary = _main[i - 1]
		var over: float = c.start - before.start
		var late: Array[Vector2] = [_lifted(before, 0, over), _lifted(before, 1, over)]
		var free := [a.contact[0] < 0.5 or up[0].x < bl * 0.7, a.contact[1] < 0.5 or up[1].x < bl * 0.7]
		if not free[0] and not free[1] and minf(late[0].x, late[1].x) < 1e5:      # the foot that came down last could have come down elsewhere
			free[0 if late[1].x > 1e5 or late[0].x < 1e5 and late[0].x > late[1].x else 1] = true
		var near: bool = (off[0] - mean).length() < 0.075 and absf(yaw[0]) < 0.42 and absf(yaw[1]) < 0.42
		if near and not free[0] and not free[1]:
			move = mean
		else:
			# the foot that carries stays; the other one steps to the place it has in the recording
			var cost := [off[0].length() + absf(yaw[0]) * 0.1 + (1.0 if free[0] else 0.0), off[1].length() + absf(yaw[1]) * 0.1 + (1.0 if free[1] else 0.0)]
			var stay := 0 if cost[0] < cost[1] else 1
			step = 1 - stay
			move = off[stay]
			yaw[stay] = clampf(yaw[stay], -0.5, 0.5)
			var way := off[step] - move
			if a.contact[step] < 0.5:      # in the air: it comes down there
				up[step] = Vector2(0.0, maxf(bl * 0.7, 0.3))
				own[step] = way.length() > 0.05      # and stays up on the way there
				step = -1
			elif up[step].x < 0.2 and way.length() > 0.03:      # the recording has it in the air already: it needs a step of its own
				up[step] = Vector2(0.02, maxf(up[step].y, 0.02 + clampf(0.34 + way.length() * 0.5, 0.36, 0.5)))
				own[step] = true
				step = -1
			elif up[step].x < bl + 0.5:      # the recording lifts it soon: that step brings it there
				step = -1
			elif late[step].x < 1e5 and way.length() < 0.35:      # the step before lands there at once
				var g := ra.basis.get_rotation_quaternion()
				_feet[i - 1].land.append({side = step, d = g.inverse() * -way, yaw = -yaw[step], from = late[step].x, to = late[step].y, path = _path(before, step, late[step])})
				old[step][0] -= way
				old[step][1] = Quaternion(Vector3.UP, -yaw[step]) * (old[step][1] as Quaternion)
				off[step] = move
				yaw[step] = 0.0
				step = -1
			else:
				var len := clampf(0.32 + way.length() * 0.5, 0.34, 0.5)
				if bl > 0.75:      # there is time for it, unless the recording lifts the other foot
					len = maxf(minf(clampf(0.42 + way.length() * 0.6, 0.46, 0.65), up[stay].x - 0.08), 0.30)
				var from := minf(0.34, up[stay].x - len - 0.05)
				up[step] = Vector2(maxf(from, 0.02), maxf(from, 0.02) + len)
				own[step] = true
	r.origin += move
	var back := (r * go).basis.inverse()
	_feet[i] = {land = [], path = [_path(c, 0, up[0]), _path(c, 1, up[1])], old = old, own = own, d = [back * (off[0] - move), back * (off[1] - move)], yaw = yaw, till = up}
	return r


## The trunk flows over from one recording into the next, the feet stay or one of them takes its step.
func _change(i: int, p: RefCounted, o: RefCounted, u: float, r: Transform3D) -> void:
	var f: Dictionary = _feet[i]
	var w := smoothstep(0.0, 1.0, u)
	var back := r.affine_inverse()
	var was := [[p.contact[0], p.contact[1]], [p.load[0], p.load[1]]]
	p.blend(o, w)
	for k in 2:
		var x := smoothstep(0.0, 0.5, u)      # both stand on the same places already
		if f.own[k] and f.till[k].x < 0.1:
			x = smoothstep(0.0, 0.2, u)
		var from: Vector3 = back * (f.old[k][0] as Vector3)
		var sole: Quaternion = back.basis.get_rotation_quaternion() * (f.old[k][1] as Quaternion)
		p.ankle[k] = from.lerp(o.ankle[k], x)
		_set_sole(p, k, sole.slerp(_sole(o, k), x))
		# and which of them carries says the new recording too: the one that is over may be lifting a foot by now
		var soon := smoothstep(0.0, 0.12, u)
		p.contact[k] = lerpf(was[0][k], o.contact[k], soon)
		p.load[k] = lerpf(was[1][k], o.load[k], soon)
	# one of them always stands: where both would be in the air they go down until one of them does
	if p.hips.y > 0.75:
		var low := INF
		for k in 2:
			var foot := _sole(p, k) * Quaternion(Motion.Rig.profile()["LeftFoot" if k == 0 else "RightFoot"].global).inverse()
			for z: float in [0.145, -0.055]:
				low = minf(low, p.ankle[k].y + (foot * Vector3(0, -0.071, z)).y)
		if low > 0.0:
			for k in 2:
				p.ankle[k].y -= low


## Moment t. m: measures of the figure (Motion.fit). -> {pose, root (metres), expression, eyes (degrees), hands goals}
func evaluate(t: float, m: Dictionary) -> Dictionary:
	var hip: float = m.hip
	_prepare(m)
	var l := _main
	var pose: RefCounted = null
	var root := Transform3D.IDENTITY
	var idle := 1.0      # somebody recorded while talking shifts the weight already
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
		_own_feet(i, e[0], maxf(t - s, 0.0))
		var r: Transform3D = _roots[i] * e[1]
		if pose == null:
			pose = e[0]
			root = r
			idle = _shifts(c)
			continue
		var bl := maxf(float(c.get("blend", 0.3)), 0.001)
		var w := smoothstep(0.0, 1.0, clampf((t - s) / bl, 0.0, 1.0))
		idle = lerpf(idle, _shifts(c), w)
		# the old pose seen from the new ground
		var to_new := r.affine_inverse() * root
		pose = _moved(pose, to_new)
		if t - s < bl and _feet[i].has("d"):
			_change(i, pose, e[0], (t - s) / bl, r)
		elif c.get("on_foot", false) and t - s < bl:      # the foot that lands goes over at once, before it lies flat
			var x := smoothstep(0.0, 0.12, t - s)
			var foot: Vector3 = pose.ankle[0].lerp(e[0].ankle[0], x)
			var sole := _sole(pose, 0).slerp(_sole(e[0], 0), x)
			var z := smoothstep(0.10, minf(0.40, bl), t - s)      # and the other one while it is in the air
			var foot_: Vector3 = pose.ankle[1].lerp(e[0].ankle[1], z)
			var sole_ := _sole(pose, 1).slerp(_sole(e[0], 1), z)
			pose.blend(e[0], w)
			pose.ankle[0] = foot
			pose.ankle[1] = foot_
			_set_sole(pose, 0, sole)
			_set_sole(pose, 1, sole_)
		else:
			pose.blend(e[0], w)
		root = r
	if pose == null:
		pose = Motion.sample("idle", t)
	for c: Dictionary in _over:
		var part: String = c.get("part", "all")
		var s: float = c.get("start", 0.0)
		var len := clip_length(c)
		if t < s or t > s + len:
			continue
		var bl := maxf(float(c.get("blend", 0.3)), 0.001)
		var w := smoothstep(0.0, bl, t - s) * smoothstep(0.0, bl, s + len - t) * float(c.get("weight", 1.0))
		var top: RefCounted = _entry(c, t - s, hip)[0]
		var on := mask(part)
		var lies := []
		if part == "upper":
			if c.has("warp") and pose.hips.y < 0.8:
				lies = [_hand(pose, m, 0), _hand(pose, m, 1)]
				var up := _raised(c, t - s, hip, m)
				on = _lap(on, up)
				_carried(top, c, t)
				for k in 2:
					lies[k] = [lies[k], (1.0 - up[k]) * smoothstep(0.0, 0.25, w)]
			_upright(top, pose)
		pose.blend(top, w, on, false)
		if part != "legs":
			var left := w * on[Motion.bone("LeftLowerArm")]
			var right := w * on[Motion.bone("RightLowerArm")]
			pose.lay(top, left, right, minf(left, right))
		if not lies.is_empty() and pose.touch[3] + pose.touch[4] <= 0.0:      # else the thighs take them
			pose.rest = lies
	for s: String in ["Left", "Right"]:
		var h: String = hands.get(s.to_lower(), "")
		if h.begins_with("grip:"):
			Hands.set_hand(pose, s, Hands.around(h.substr(5).to_float(), m, s))
		elif h != "":
			Hands.set_hand(pose, s, Hands.SHAPES.get(h, {}))
	var seam := 1.0      # what runs in a circle begins and ends alike
	if loops():
		seam = smoothstep(0.0, 0.5, t) * smoothstep(0.0, 0.5, length() - t)
	var alive := clampf(float(life.get("breath", 0.5)) * 2.0, 0.0, 1.0) * seam
	_breathe(pose, t, seam)
	_sway(pose, t, alive * idle)
	_carriage(pose, alive)
	_seated(pose, t, alive)
	_drift(pose, t, alive)
	_stress(pose, t, alive)
	_find_seat(pose, t)
	_stroll(pose, t, alive)
	_hang(pose, alive)
	_fingers(pose, t)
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


## Somebody who was recorded standing lets the arms hang between two gestures. On a chair they go back to where they rest:
## an arm of the layer counts as much as its hand is raised (up: left and right, 0..1).
static func _lap(on: PackedFloat32Array, up: Array) -> PackedFloat32Array:
	on = on.duplicate()
	for i in on.size():
		var n: String = Motion.bones()[i]
		for k in 2:
			if n.begins_with("Left" if k == 0 else "Right") and not (n.contains("Leg") or n.contains("Foot") or n.contains("Toes")):
				on[i] *= up[k]
	return on


## How much the hands of a layer are raised around a moment, 0..1: they leave the lap and come back in good time.
func _raised(c: Dictionary, t: float, hip: float, m: Dictionary) -> Array:
	var o := [0.0, 0.0]
	for i in 5:
		var p: RefCounted = _entry(c, maxf(t + (i - 2) * 0.13, 0.0), hip)[0]
		for k in 2:
			var from := Vector3.ZERO
			var at := Vector3.ZERO
			var g := Quaternion.IDENTITY
			var side := "Left" if k == 0 else "Right"
			for b: String in ["Hips", "Spine", "Chest", "UpperChest", side + "Shoulder", side + "UpperArm", side + "LowerArm", side + "Hand"]:
				var n := Motion.bone(b)
				at += g * (m.off[n] as Vector3)
				g *= p.rot[n]
				if b.ends_with("UpperArm"):
					from = at
			o[k] += smoothstep(-0.84, -0.55, (at - from).y / maxf(m.arms[0][3] + m.arms[0][4], 0.01)) * [0.12, 0.22, 0.32, 0.22, 0.12][i]
	return o


## Place and turn of a hand seen from the hips, metres.
static func _hand(p: RefCounted, m: Dictionary, k: int) -> Transform3D:
	var g := Quaternion.IDENTITY
	var at := Vector3.ZERO
	var side := "Left" if k == 0 else "Right"
	for b: String in ["Spine", "Chest", "UpperChest", side + "Shoulder", side + "UpperArm", side + "LowerArm", side + "Hand"]:
		var i := Motion.bone(b)
		at += g * (m.off[i] as Vector3)
		g *= p.rot[i]
	return Transform3D(Basis(g), at)


## Who talks standing moves the whole body with the words. On a chair the hips stay, so the trunk does what they did, and
## leans and nods a little into every stroke of the hands.
static func _carried(top: RefCounted, c: Dictionary, t: float) -> void:
	if not _still.has(c.clip):
		var mean := Vector3.ZERO
		for i in 24:
			mean += Motion.sample(c.clip, i * Motion.length(c.clip) / 24.0).hips / 24.0
		_still[c.clip] = mean
	var hips := Vector3.ZERO      # over a second: a step of the recording is not a jolt on the chair
	for i in 7:
		var x := (i - 3) * 0.17
		hips += Motion.sample(c.clip, clampf(Talk.at(c.warp, t) + x, 0.0, Motion.length(c.clip) - 0.02)).hips * [0.06, 0.13, 0.2, 0.22, 0.2, 0.13, 0.06][i]
	if c.get("mirror", false):
		hips.x = -hips.x
	var d: Vector3 = hips - (_still[c.clip] as Vector3) * (Vector3(-1, 1, 1) if c.get("mirror", false) else Vector3.ONE)
	var lean := clampf(d.z / 0.5, -0.05, 0.12)
	var side := clampf(-d.x / 0.5, -0.12, 0.12)
	var at := Talk.at(c.warp, t)
	var into := _into(c, at)
	Gait.turn(top, "Spine", Vector3(rad_to_deg(lean) * 0.8 + 5.0 + into * 2.8 + sin(at * 0.55) * 2.6 + sin(at * 1.13 + 1.0) * 1.2, sin(at * 0.7) * 2.4, rad_to_deg(side) * 0.8 + sin(at * 0.41 + 1.0) * 2.8))
	Gait.turn(top, "Chest", Vector3(rad_to_deg(lean) * 0.6 + 2.0 + into * 1.8, sin(at * 0.7) * 2.6, rad_to_deg(side) * 0.6 + sin(at * 0.63) * 1.2))
	Gait.turn(top, "Neck", Vector3(-2.5 + into * 1.2 - sin(at * 0.55) * 1.6, 0, -sin(at * 0.41 + 1.0) * 1.2))
	Gait.turn(top, "Head", Vector3(into * 1.4 - sin(at * 0.55) * 1.4, 0, -sin(at * 0.41 + 1.0) * 1.2))


## A layer for the upper body was recorded on other hips. Where they tilt much differently (someone sits), the lower
## back takes up the difference, so that the trunk is held as it was recorded.
static func _upright(top: RefCounted, base: RefCounted) -> void:
	var b := Quaternion(Motion.Rig.profile().Hips.local)
	var h: Quaternion = base.rot[0] * b.inverse()
	var l: Quaternion = top.rot[0] * b.inverse()
	var fh := h * Vector3(0, 0, 1)
	var fl := l * Vector3(0, 0, 1)
	var e: Quaternion = base.rot[0].inverse() * Quaternion(Vector3.UP, atan2(fh.x, fh.z) - atan2(fl.x, fl.z)) * top.rot[0]
	if e.w < 0.0:
		e = -e
	e = Quaternion.IDENTITY.slerp(e, smoothstep(deg_to_rad(8.0), deg_to_rad(16.0), e.get_angle()))
	var i := Motion.bone("Spine")
	var k := Motion.bone("Chest")
	var spine: Quaternion = Quaternion.IDENTITY.slerp(e, 0.5) * top.rot[i]
	top.rot[k] = (spine.inverse() * e * top.rot[i] * top.rot[k]).normalized()
	top.rot[i] = spine.normalized()


static func _stands(c: Dictionary) -> bool:
	return c.clip in ["@talk", "@wait"] or c.get("still", false) or not String(c.clip).begins_with("@") and Motion.info(c.clip).get("tag", "") in ["idle", "talk"]


## How much of the shifting of the weight is left to the program: who was recorded waiting does it all, who talked some of it.
static func _shifts(c: Dictionary) -> float:
	return 0.12 if c.get("waits", false) else 0.5 if c.has("warp") else 1.0


## Turn of a foot in space.
static func _sole(p: RefCounted, i: int) -> Quaternion:
	var side := "Left" if i == 0 else "Right"
	return p.rot[Motion.bone("Hips")] * p.rot[Motion.bone(side + "UpperLeg")] * p.rot[Motion.bone(side + "LowerLeg")] * p.rot[Motion.bone(side + "Foot")]


## Fingers are never quite still: slow small changes, every finger a little later than its neighbour.
func _fingers(p: RefCounted, t: float) -> void:
	for s in 2:
		var side := "Left" if s == 0 else "Right"
		if hands.get(side.to_lower(), "") != "":
			continue
		for k in 4:
			var u := _clock(t - k * 0.09, 4 + s) + s * 5.3 + _me * 1.9
			var a := sin(u * 0.83) * 1.7 + sin(u * 1.9 + k) * 0.8 + sin(u * 0.31 + 1.0) * 2.0
			a += (sin(u * 1.37 + 0.4) * 4.0 + sin(u * 0.59 + 2.0 + s) * 5.0) * smoothstep(0.3, 2.2, p.speed.length())      # who walks or runs opens and closes the hands
			var f: String = side + Hands.FINGERS[k]
			# bent fingers lie side by side, only stretched ones stand like a fan
			var q: Quaternion = Quaternion(Motion.Rig.profile()[f + "Proximal"].local).inverse() * p.rot[Motion.bone(f + "Proximal")]
			var bent := smoothstep(4.0, 24.0, rad_to_deg(2.0 * atan2(q.x, q.w)))
			Gait.turn(p, f + "Proximal", Vector3(a, 0, [-4.0, 0.0, 4.0, 9.0][k] * bent * (1.0 if s == 0 else -1.0)))
			Gait.turn(p, f + "Intermediate", Vector3(a * 1.2, 0, 0))
			# on a thigh the fingers lie down one beside the other, around the other hand they close
			for x: Array in [[p.touch[3 + s], [13.0, 20.0, 12.0], 0.75], [p.touch[2], [34.0, 48.0, 28.0], 0.8]]:
				if x[0] > 0.0:
					for j in 3:
						var b: String = f + ["Proximal", "Intermediate", "Distal"][j]
						var to: Quaternion = Quaternion(Motion.Rig.profile()[b].local) * Quaternion(Vector3.RIGHT, deg_to_rad(x[1][j] * (0.85 + 0.1 * k) + a * 0.8))
						var i := Motion.bone(b)
						p.rot[i] = p.rot[i].slerp(to, x[0] * x[2]).normalized()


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


## Somebody who stands is still for a while and then stirs again, never always the same amount: recordings of people who stand
## are still for a fifth to a third of the time. The clock of everything that wavers runs unevenly therefore, number k its own.
func _clock(t: float, k: int) -> float:
	var a := 0.71 + 0.07 * k
	var b := 1.17 - 0.05 * k
	return t - 0.56 / a * cos(t * a + _me * 5.1 + k * 2.3) - 0.40 / b * cos(t * b + _me * 3.3 + k * 4.1)


## The breath: 0 = rest between two, up to 1.5 with the ribs lifted, 3 when somebody pants. No breath is as deep as the one
## before, and once in a while there is a sigh.
func _breath(t: float, seam: float) -> float:
	var ex: float = life.get("exertion", 0.0)
	var all := t * lerpf(0.24, 0.62, ex) * (1.0 + 0.4 * (_pace - 1.0)) + _me * 0.37
	var x := fposmod(all, 1.0)
	var n := int(floor(all))
	var deep := 0.72 + 0.5 * fposmod(sin(n * 12.9898 + _me * 7.1) * 43758.5453, 1.0)
	if ex < 0.2 and posmod(n + int(_me * 13.0), 7) == 3:
		deep = 1.9
	# in faster than out, short rest at the end
	var v := smoothstep(0.0, 0.4, x) * (1.0 - smoothstep(0.42, 0.9, x)) * lerpf(deep, 1.0, clampf(ex * 1.5, 0.0, 1.0) if seam >= 1.0 else 1.0)
	return (v - 0.4) * 3.2 * float(life.get("breath", 0.5)) * seam * (1.0 + 1.0 * ex)


func _breathe(p: RefCounted, t: float, seam: float) -> void:
	var ex: float = life.get("exertion", 0.0)
	var v := _breath(t, seam)
	if float(life.get("breath", 0.5)) * seam <= 0.0:
		return
	var back := v * lerpf(0.30, 1.0, clampf(ex * 1.5, 0.0, 1.0))      # quiet breath lifts the ribs, it hardly bends the back: a degree or two
	Gait.turn(p, "Chest", Vector3(-2.7 * back, 0, 0))
	Gait.turn(p, "UpperChest", Vector3(-3.3 * back, 0, 0))
	Gait.turn(p, "Neck", Vector3(4.1 * back, 0, 0))
	for s: String in ["Left", "Right"]:
		var i := Motion.bone(s + "Shoulder")
		var q := Motion.Rig.profile()[s + "Shoulder"].local as Basis
		var up := q.inverse() * Vector3(0, 0, 1.0 if s == "Left" else -1.0)
		p.rot[i] = (p.rot[i] * Quaternion(up.normalized(), deg_to_rad((2.2 + 4.0 * ex) * v))).normalized()


## A value that rests, then goes to another place: number k of a row that belongs to this person. -> [value -1..1, 0..1 on the way]
func _rests(t: float, k: int, every: float, way: float) -> Vector2:
	var at := 0.0
	var n := 0
	var from := 0.0
	var h := (seed * 73 + k * 911 + int(_who.get("own", 0)) % 1000) * 0.137
	while true:
		var hold := every * (0.6 + 0.9 * fposmod(sin(h + n * 12.9898) * 43758.5453, 1.0))
		if t < at + hold:
			return Vector2(from, 0.0)
		at += hold
		var to := fposmod(sin(h * 1.7 + n * 78.233) * 24634.6345, 1.0) * 2.0 - 1.0
		if absf(to - from) < 0.7:      # a change that is worth it
			to += 1.0 if to < 0.0 else -1.0
		if t < at + way:
			var u := (t - at) / way
			return Vector2(lerpf(from, to, smoothstep(0.0, 1.0, u)), sin(u * PI) * minf(absf(to - from) * 2.0, 1.0))
		at += way
		from = to
		n += 1
	return Vector2.ZERO


## Nobody stands like a post: the weight wanders between the feet, now and then it is put onto the other leg.
func _sway(p: RefCounted, t: float, alive: float) -> void:
	var w: float = smoothstep(0.9, 0.96, p.hips.y) * _firm(t) * alive
	if w <= 0.0:
		return
	var u := _clock(t, 0) * _pace + _me * 3.7
	var way := func(at: float) -> float:      # nobody stands in the middle: always more on one leg
		var s: float = _rests(at, 1, 7.0 * (1.0 + 0.6 * _old), 1.6).x      # measured: a small shift every 50 seconds, a lasting one every three minutes
		var own: float = _stand.get("bias", 0.0)      # most come back to the leg they like
		s = clampf(s * (1.0 - 0.62 * absf(own)) + own * 0.8, -1.1, 1.1)
		for a: Vector2 in _arrivals:
			s = clampf(s + a.y * (smoothstep(0.0, 1.3, at - a.x) - smoothstep(2.3, 4.0, at - a.x)), -1.1, 1.1)
		var v := _clock(at, 0) * _pace + _me * 3.7
		return s * (1.35 - 0.35 * absf(s)) * 0.058 + sin(v * 0.97) * 0.006 + sin(v * 0.41 + 1.0) * 0.010
	var x: float = way.call(t)
	var late: float = way.call(t - 0.20)
	_drag = (x - late) * w
	var z := sin(u * 0.63 + 2.0) * 0.011 + sin(u * 1.23) * 0.004
	# never further out than the foot that carries
	var face := _facing(p)
	var to_left := face * Vector3(1, 0, 0)
	var left: float = ((p.ankle[0] as Vector3) - p.hips).dot(to_left)
	var right: float = ((p.ankle[1] as Vector3) - p.hips).dot(to_left)
	var lo := minf(left, right) + 0.015
	var hi := maxf(left, right) - 0.015
	x = minf(maxf(x, minf(lo, 0.0)), maxf(hi, 0.0))
	p.hips += face * Vector3(x, -absf(x) * 0.08, z) * w
	# the pelvis sinks on the side without weight, the trunk stays upright above it and the feet lie flat below it
	var roll := x / 0.046 * 4.4 * w
	var soles := [_sole(p, 0), _sole(p, 1)]
	Gait.turn(p, "Hips", Vector3(0, 0, roll))
	for k in 2:
		_set_sole(p, k, soles[k])
	# the ribs come after the pelvis, the head after the ribs
	var after := clampf(late, minf(lo, 0.0), maxf(hi, 0.0)) / 0.046 * 4.4 * w
	Gait.turn(p, "Spine", Vector3(0, 0, -after * 0.9))
	Gait.turn(p, "Chest", Vector3(0, sin(u * 0.31) * 1.2 * w, -after * 0.35))
	Gait.turn(p, "Head", Vector3(sin(u * 0.67) * 0.7 * w, sin(u * 0.43 + 0.5) * 1.3 * w, roll * 0.25 + sin(u * 0.29) * 0.8 * w))


## Nothing that is held is held still: arms and trunk wander slowly by a degree or two, each at its own pace.
func _drift(p: RefCounted, t: float, alive: float) -> void:
	var w := alive * (1.0 - smoothstep(0.3, 0.9, p.speed.length()))
	if w <= 0.0:
		return
	var u := _clock(t, 3) * _pace + _me * 2.3
	for k in 2:
		var side := "Left" if k == 0 else "Right"
		var o := _clock(t, 1 + k) * _pace + _me * 2.3 + k * 4.1
		var held := w * (0.65 + 1.65 * _up(p, k))      # a hand that is held up wanders more than one that hangs
		var a := _rests(t, 50 + k, 2.8, 0.8).x * smoothstep(0.7, 0.9, p.hips.y)      # an arm that hangs is held in another way now and then
		Gait.turn(p, side + "UpperArm", Vector3(a * 4.0, 0, 0) * w)
		Gait.turn(p, side + "LowerArm", Vector3(maxf(a, -0.4) * 10.0, a * 8.0, 0) * w)
		for j in 4:      # and the fingers of it close and open, the little one first
			var b: float = _rests(t - 0.08 * (3 - j), 54 + k, 2.2, 0.6).x * smoothstep(0.7, 0.9, p.hips.y)
			Gait.turn(p, side + Hands.FINGERS[j] + "Proximal", Vector3((-a * 5.0 + b * 7.0) * w, 0, 0))
			Gait.turn(p, side + Hands.FINGERS[j] + "Intermediate", Vector3(b * 10.0 * w, 0, 0))
		Gait.turn(p, side + "UpperArm", Vector3(sin(o * 0.77) * 1.2 + sin(o * 1.61 + 0.4) * 0.8, 0, sin(o * 0.59 + 1.3) * 1.0) * held)
		Gait.turn(p, side + "LowerArm", Vector3(sin(o * 0.93 + 2.0) * 2.2 + sin(o * 2.17) * 0.9, sin(o * 0.71) * 2.4, 0) * held)
		Gait.turn(p, side + "Hand", Vector3(sin(o * 1.13 + 0.7) * 2.6 + sin(o * 2.63) * 0.9, 0, sin(o * 0.87 + 2.2) * 1.7) * held)
	Gait.turn(p, "UpperChest", Vector3(sin(u * 0.47) * 0.8, sin(u * 0.36 + 0.8) * 1.3, sin(u * 0.29 + 2.0) * 0.6) * w)


## How far a forearm is raised: 0 = hangs, 1 = level or higher.
static func _up(p: RefCounted, k: int) -> float:
	var g := Quaternion.IDENTITY
	var side := "Left" if k == 0 else "Right"
	for b: String in ["Hips", "Spine", "Chest", "UpperChest", side + "Shoulder", side + "UpperArm", side + "LowerArm"]:
		g *= p.rot[Motion.bone(b)]
	return smoothstep(-0.85, -0.15, (g * Vector3(0, 1, 0)).y)


## Stressed words show in the whole body, also where the recording holds a gesture: the raised hands give a small beat,
## the wrist a little later, the head nods along.
func _stress(p: RefCounted, t: float, alive: float) -> void:
	if alive <= 0.0:
		return
	var now := 0.0
	var late := 0.0
	for s: Dictionary in speech:
		var u: float = t - float(s.get("start", 0.0))
		var said := _said(s)
		if u < -0.5 or u > said.length + 0.8:
			continue
		for a: float in said.stress:
			var much := 0.45 + 0.55 * fposmod(sin(a * 91.7 + _me) * 43758.5453, 1.0)
			now += _beat(u - a) * much
			late += _beat(u - a - 0.06) * much
	if absf(now) + absf(late) < 0.01:
		return
	var free := alive      # where the recording strikes itself nothing is added
	for c: Dictionary in _main + _over:
		var s: float = c.get("start", 0.0)
		if c.has("warp") and t >= s and t < s + clip_length(c):
			free = alive * (1.0 - clampf(_into(c, _time(c, t - s)) * 0.8, 0.0, 0.85))
	now = clampf(now, -1.0, 1.0) * free
	late = clampf(late, -1.0, 1.0) * free
	for k in 2:
		var side := "Left" if k == 0 else "Right"
		var w := lerpf(0.28, 1.0, _up(p, k)) * (1.0 if k == absi(int(_who.get("own", 0))) % 2 else 0.6)
		if w > 0.0:
			Gait.turn(p, side + "UpperArm", Vector3(-now * 2.0 * w, 0, 0))
			Gait.turn(p, side + "LowerArm", Vector3(-now * 6.0 * w, 0, 0))
			Gait.turn(p, side + "Hand", Vector3(-late * 7.0 * w, 0, 0))
			for f: String in Hands.FINGERS:
				Gait.turn(p, side + f + "Proximal", Vector3(-late * 4.0 * w, 0, 0))
	Gait.turn(p, "Neck", Vector3(now * 0.7, 0, 0))
	Gait.turn(p, "Head", Vector3(late * 1.3, 0, 0))


## An arm that has nothing to do hangs: close to the body, not far behind it, and the back of the hand looks to the front.
## In a recording thick marks, wide sleeves or a stiff moment hold it off.
func _hang(p: RefCounted, alive: float) -> void:
	var drag := _drag
	_drag = 0.0
	if alive <= 0.0 or not _body.has("thigh"):
		return
	var trunk := Quaternion.IDENTITY
	for b: String in ["Hips", "Spine", "Chest", "UpperChest"]:
		trunk *= p.rot[Motion.bone(b)]
	var front: Vector3 = trunk * Quaternion(Motion.Rig.profile().UpperChest.global).inverse() * Vector3(0, 0, 1) * Vector3(1, 0, 1)
	if front.length() < 0.3:
		return
	front = front.normalized()
	var left := Vector3.UP.cross(front)
	var walks := 1.0 - smoothstep(2.3, 2.52, p.speed.length())
	for k in 2:
		var side := "Left" if k == 0 else "Right"
		var sg := 1.0 if k == 0 else -1.0
		if hands.get(side.to_lower(), "") != "":
			continue
		var w := alive * walks * (1.0 - _up(p, k)) * (1.0 - maxf(maxf(p.touch[k], p.touch[2]), maxf(p.touch[3 + k], p.rest[k][1] if p.rest[k] != null else 0.0))) * smoothstep(0.72, 0.9, p.hips.y)
		if walks < 1.0:      # who runs loosens the hands a little behind the body and closes them before it
			var arm: Vector3 = trunk * p.rot[Motion.bone(side + "Shoulder")] * p.rot[Motion.bone(side + "UpperArm")] * Vector3(0, 1, 0)
			var s := clampf(rad_to_deg(atan2(arm.dot(front), -arm.y)) + 14.0, -34.0, 34.0) * alive * (1.0 - walks)
			for f in 4:
				Gait.turn(p, side + Hands.FINGERS[f] + "Proximal", Vector3(s * (0.12 + 0.02 * f), 0, 0))
				Gait.turn(p, side + Hands.FINGERS[f] + "Intermediate", Vector3(s * (0.16 + 0.03 * f), 0, 0))
		if w <= 0.0:
			continue
		for f in 4:      # the fingers of a hand that hangs are bent, more and more towards the little one
			for j in 3:
				var b: String = side + Hands.FINGERS[f] + ["Proximal", "Intermediate", "Distal"][j]
				var bent: Quaternion = Quaternion(Motion.Rig.profile()[b].local).inverse() * p.rot[Motion.bone(b)]
				var less: float = LOOSE[f][j] - wrapf(rad_to_deg(2.0 * atan2(bent.x, bent.w)), -180.0, 180.0)
				Gait.turn(p, b, Vector3(minf(log(1.0 + exp(clampf(less, -60.0, 60.0) / 4.0)) * 4.0, 30.0) * w, 0, 0))
		var i := Motion.bone(side + "UpperArm")
		var g: Quaternion = trunk * p.rot[Motion.bone(side + "Shoulder")]
		var q: Quaternion = g * p.rot[i]
		var u := q * Vector3(0, 1, 0)
		var a: Vector3 = u * 0.53 + q * p.rot[Motion.bone(side + "LowerArm")] * Vector3(0, 0.47, 0)
		# in front of the body and behind it there is no thigh in the way: there a hand comes closer to the middle
		var ahead := atan2(a.dot(front), -a.y)
		var out := maxf(atan2(a.dot(left) * sg, -a.y) - _clear + 0.13 * smoothstep(0.16, 0.42, ahead) + 0.07 * smoothstep(0.16, 0.42, -ahead), 0.0)
		var back := maxf(atan2(-u.dot(front), -u.y) - 0.45, 0.0)
		# who stands lets the arms hang beside the thigh or a little in front of it, everybody at another place, not across the body
		var stands := w * (1.0 - smoothstep(0.15, 0.6, p.speed.length()))
		var own := absi(int(_who.get("own", 0)))
		var place := 0.10 + 0.08 * _trait(own, 34 + k)
		var too_far := maxf(ahead - place, 0.0)
		var aside := atan2(a.dot(left) * sg, -a.y)
		var gap := maxf(0.085 + 0.045 * _trait(own, 36) + 0.015 * _trait(own, 37 + k) - aside, 0.0)
		q = Quaternion(left, too_far * 0.6 * stands) * Quaternion(front, sg * gap * 0.7 * stands) * Quaternion(front, -sg * out * out / (out + 0.05) * 0.85 * w - drag * 2.6 * w) * Quaternion(left, -back * 0.5 * w * smoothstep(0.3, 0.9, p.speed.length())) * q
		p.rot[i] = (g.inverse() * q).normalized()
		Gait.turn(p, side + "LowerArm", Vector3(-3.0 + 6.0 * _trait(own, 74) + 2.0 * _trait(own, 75 + k), 0, 0) * stands)      # one lets them hang long, another keeps them bent
		var hand := Motion.bone(side + "Hand")
		var palm: Vector3 = q * p.rot[Motion.bone(side + "LowerArm")] * p.rot[hand] * Vector3(0, 0, 1)
		var much := Vector2(palm.x, palm.z).length()
		var turned := clampf(-0.42 - atan2(palm.dot(front), palm.dot(left) * -sg), -0.7, 0.0) * w * smoothstep(0.3, 0.7, much)
		p.rot[hand] = (p.rot[hand] * Quaternion(Vector3.UP, -turned * sg * 0.9)).normalized()
		# nobody does anything with the fingers while the arms swing: they stay half closed the way they rest (24 to 32 degrees
		# in the knuckles, 25 to 36 in the middle joints, more towards the little finger: Lee and Jung 2010), also behind the
		# body, and only give a little with the swing
		var loose := 11.0 * _trait(own, 38 + k) * w      # one keeps the hand open, another half closed
		Gait.turn(p, side + "ThumbProximal", Vector3((loose * 0.6 + sin(_me + k) * 5.0) * w, 0, 0))
		var swing := clampf(rad_to_deg(ahead), -22.0, 34.0) * w * smoothstep(0.3, 0.9, p.speed.length())
		for f in 4:
			Gait.turn(p, side + Hands.FINGERS[f] + "Proximal", Vector3(swing * (0.09 + 0.02 * f) + loose * (0.7 + 0.12 * f), 0, 0))
			Gait.turn(p, side + Hands.FINGERS[f] + "Intermediate", Vector3(swing * (0.12 + 0.03 * f) + loose * (0.9 + 0.15 * f), 0, 0))


## A beat: up a little before, down on the syllable, and slowly back.
static func _beat(u: float) -> float:
	return exp(-pow((u - 0.03) / (0.08 if u < 0.03 else 0.24), 2.0)) - 0.5 * exp(-pow((u + 0.20) / 0.10, 2.0))


## Before somebody sits down there is a look over the shoulder where the seat is.
func _find_seat(p: RefCounted, t: float) -> void:
	for i in range(1, _main.size()):
		if not String(_main[i].clip).begins_with("sit_down") or not _stands(_main[i - 1]):
			continue
		var s: float = _main[i].start
		var w := smoothstep(s - 0.62, s - 0.08, t) * (1.0 - smoothstep(s + 0.18, s + 0.72, t))
		if w <= 0.0:
			continue
		var side := 1.0 if _trait(absi(int(_who.get("own", 0))), 33) > 0.0 else -1.0
		Gait.turn(p, "Spine", Vector3(1.5, side * 5.0, 0) * w)
		Gait.turn(p, "UpperChest", Vector3(1.0, side * 11.0, 0) * w)
		Gait.turn(p, "Neck", Vector3(8.0, side * 17.0, 0) * w)
		Gait.turn(p, "Head", Vector3(13.0, side * 27.0, side * 3.0) * w)


## Nobody walks like a clock: head, trunk and arms wander a little about the recorded steps.
func _stroll(p: RefCounted, t: float, alive: float) -> void:
	var w := alive * smoothstep(0.3, 0.9, p.speed.length())
	if w <= 0.0:
		return
	var u := t * _pace + _me * 3.1
	var runs := smoothstep(2.4, 3.0, p.speed.length())      # no stride of somebody running is like the one before
	Gait.turn(p, "UpperChest", Vector3(sin(u * 0.63) * 0.9, sin(u * 0.47 + 0.6) * 1.5, sin(u * 0.83 + 2.0) * 0.6) * w * (1.0 + 1.6 * runs))
	Gait.turn(p, "Spine", Vector3(sin(u * 1.71 + 0.3) * 1.6, sin(u * 2.23) * 2.2, sin(u * 1.37 + 1.0) * 1.2) * w * runs)
	p.hips.y += sin(u * 2.9 + 0.7) * 0.007 * w * runs
	Gait.turn(p, "Neck", Vector3(sin(u * 0.39 + 1.1) * 0.9, sin(u * 0.33) * 1.4, 0) * w)
	Gait.turn(p, "Head", Vector3(sin(u * 0.57) * 1.3 + sin(u * 1.27 + 0.8) * 0.6, sin(u * 0.41 + 2.2) * 2.0 + sin(u * 1.03) * 0.8, sin(u * 0.29 + 0.4) * 1.1) * w)
	for k in 2:
		var side := "Left" if k == 0 else "Right"
		var o := u + k * 5.3
		Gait.turn(p, side + "LowerArm", Vector3(sin(o * 0.89) * 2.6 + sin(o * 2.1 + 1.0) * 1.0 + sin(o * 2.7) * 5.0 * runs, sin(o * 0.53) * 2.5, 0) * w)
		Gait.turn(p, side + "Hand", Vector3(sin(o * 0.97 + 0.5) * 2.6, 0, sin(o * 0.67 + 1.9) * 1.6) * w)


## Legs of someone sitting: knees open and close a little, sometimes a foot is put somewhere else.
func _seated(p: RefCounted, t: float, alive: float) -> void:
	var w := (1.0 - smoothstep(0.58, 0.7, p.hips.y)) * smoothstep(0.35, 0.45, p.hips.y) * alive
	if w <= 0.0:
		return
	# the weight rolls on the seat: the pelvis tips and leans, the back takes half of it back
	var s := _rests(t, 40, 2.6, 1.3).x
	var z := _rests(t, 41, 3.4, 1.5).x
	var soles := [_sole(p, 0), _sole(p, 1)]
	Gait.turn(p, "Hips", Vector3(z * 3.4 * w, s * 2.6 * w, s * 2.4 * w))
	p.hips += _facing(p) * Vector3(-s * 0.012, 0, 0) * w
	Gait.turn(p, "Spine", Vector3(-z * 1.4 * w, -s * 1.6 * w, -s * 3.4 * w))
	Gait.turn(p, "Chest", Vector3(z * 1.2 * w, 0, -s * 1.2 * w))
	Gait.turn(p, "Neck", Vector3(-z * 2.0 * w, -s * 0.8 * w, s * 0.8 * w))
	for k in 2:
		_set_sole(p, k, soles[k])
	for k in 2:
		var side := "Left" if k == 0 else "Right"
		var out := 1.0 if k == 0 else -1.0
		var sole := _sole(p, k)
		var a := _rests(t, 10 + k, 2.8, 1.0)
		Gait.turn(p, side + "UpperLeg", Vector3(0, (a.x * 5.5 + sin(t * 0.7 + k * 2.0) * 0.8) * w, 0))
		# a foot is drawn back or put forward, over the ball; now and then only the heel comes up for a while
		var f := _rests(t, 20 + k, 4.6, 0.65)
		var g := _rests(t, 30 + k, 4.6, 0.65)
		var heel := maxf(_rests(t, 60 + k, 3.2, 0.5).x - 0.35, 0.0) * 0.9 * smoothstep(0.1, -0.3, f.x)
		var goes := maxf(f.y, g.y)
		var tip := deg_to_rad(minf(goes * 17.0 + heel * 26.0, 28.0)) * w
		var y := _heading(sole)
		var ball := Quaternion(Vector3.UP, y) * Vector3(0, -0.075, 0.145)
		var q := Quaternion((Quaternion(Vector3.UP, y) * Vector3(1, 0, 0)).normalized(), tip)
		p.ankle[k] += ball - q * ball + _facing(p) * Vector3(out * maxf(g.x, -0.3) * 0.03, goes * 0.036, f.x * 0.075) * w
		_set_sole(p, k, Quaternion(Vector3.UP, out * g.x * 0.12 * w) * q * sole)
		var toe := Motion.bone(side + "Toes")
		p.rot[toe] = p.rot[toe].slerp((_sole(p, k).inverse() * Quaternion(Vector3.UP, out * g.x * 0.12 * w) * sole * p.rot[toe]).normalized(), 1.0 - goes * 0.6)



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
	elif k > 0.0:      # eyes first, the head follows a part of the way
		var soft := Vector2.ZERO
		for i in 7:
			soft += Face.glance(maxf(t - 0.05 - i * 0.075, 0.0), seed, k) * [0.08, 0.13, 0.18, 0.22, 0.18, 0.13, 0.08][i]
		head = soft * 0.42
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

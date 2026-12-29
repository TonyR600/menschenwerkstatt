extends RefCounted
## Talking with the whole body. Recorded talks (people telling something, all fingers included) are cut and gently stretched
## so that the hands arrive on the stressed syllables. Between sentences that lie far apart the person stands and listens.

const Motion := preload("motion.gd")

const LEAD := 0.45        ## the body starts before the voice
const AFTER := 0.9        ## and comes to rest after it
const NEAR := 0.26        ## so far a stroke may be moved, seconds
const SLOW := 0.85        ## limits of the stretching
const FAST := 1.2
const CHANGE := 0.7       ## how much better two takes have to be than one


## talk: the entry {clip = "@talk", start, length, set, energy, take}; said: [{start, length, stress}] of the scene.
## Returns ordinary entries of the scene: {clip, start, length, blend, follows, warp}
## rest: the entry for the time without words; empty = the usual one
static func plan(talk: Dictionary, said: Array, male: bool, seed: int, idle: Dictionary) -> Array:
	var from: float = talk.get("start", 0.0)
	var to: float = from + float(talk.get("length", 4.0))
	if idle.is_empty():
		idle = {clip = "stand_m" if male else "stand_w"}
	var other := _left_handed(seed)
	var rest := func(at: float, length: float, blend: float, n: int) -> Dictionary:
		var e := idle.duplicate()
		e.merge({start = at, length = length, from = 3.0 + (seed * 7 + n * 5) % 11, blend = blend, follows = n > 0 and bool(e.get("mirror", false)) == other}, true)
		return e
	var parts := []      # [from, to, stresses]
	var list := said.duplicate()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.start < b.start)
	for s: Dictionary in list:
		var a := maxf(s.start - LEAD, from)
		var b := minf(s.start + s.length + AFTER, to)
		if b - a < 0.6:
			continue
		var st := []
		for x: float in s.stress:
			if s.start + x > a and s.start + x < b:
				st.append(s.start + x)
		if not parts.is_empty() and a - parts[-1][1] < 1.6:
			parts[-1][1] = b
			parts[-1][2].append_array(st)
			parts[-1][3].append(s.start)
		else:
			parts.append([a, b, st, [s.start]])
	if list.is_empty():      # no words in the scene: someone talks all the time
		parts.append([from, to, [], [from + LEAD]])
	var out := []
	var now := from
	var used := {}
	for p: Array in parts:
		if p[0] < now + 1.3:
			p[0] = now
		else:
			out.append(rest.call(now, p[0] - now, 0.95, out.size()))
		_take(out, p, talk, male, seed, used)
		now = p[1]
	if now < to - 0.2:
		out.append(rest.call(now, to - now, 1.1, out.size()))
	return out


## Nearly half of the people lead with the hand that was the other one in the recording.
static func _left_handed(seed: int) -> bool:
	return fposmod(sin(seed * 5.31 + 1.7) * 43758.5453, 1.0) < 0.45


## Nobody has all gestures of the world: every person draws on a quarter of the recordings, another one than the neighbour.
## (Of a hundred pairs of people 15 show the same gesture for the same words, with a third it was 21. Less costs quality: see test_own_gestures.)
static func _knows(take: String, seed: int) -> bool:
	return fposmod(sin(seed * 3.77 + (take.hash() % 7919) * 0.917) * 24634.6345, 1.0) < 0.24


static func takes(talk: Dictionary, male: bool) -> PackedStringArray:
	var one: String = talk.get("take", "")
	if one != "" and not Motion.info(one).is_empty():
		return PackedStringArray([one])
	var o := PackedStringArray()
	for n in Motion.names("talk"):
		if n.begins_with("speech_m" if male else "speech_w") or n.ends_with("_m" if male else "_w") and Motion.info(n).has("said"):
			o.append(n)
	return o


## Fills one stretch of speech. Longer ones are made of several takes.
static func _take(out: Array, p: Array, talk: Dictionary, male: bool, seed: int, used: Dictionary) -> void:
	var a: float = p[0]
	var energy: float = talk.get("energy", 0.5)
	while p[1] - a > 0.3:
		var best := {}
		var voice: float = p[3][0] if a <= p[3][0] else a      # the voice begins here
		for n in takes(talk, male):
			var c := Motion.info(n)
			var len := Motion.length(n)
			var strange := 0.0 if _knows(n, seed) else 8.0
			for q: Array in c.get("said", []):
				var o := float(q[0]) - (voice - a)      # time in the take when this stretch begins
				if o < 0.05:
					continue
				var liked := fposmod(sin(seed * 7.13 + (n.hash() % 9973) * 0.731 + floorf(o / 7.0) * 3.17) * 43758.5453, 1.0)      # everybody has an own manner
				liked = 6.0 * liked + 0.35 * fposmod(sin(seed * 12.9898 + o * 78.233 + n.hash() % 1000) * 43758.5453, 1.0) + 0.7 * used.get(n, 0) + strange
				for u: Array in used.get("at", []):
					if u[0] == n and absf(u[1] - o) < 12.0:
						liked += 9.0
				var most := minf(a + (len - o) - 1.0, p[1])      # some is left for the change to what follows
				var ends := PackedFloat32Array()
				if most - a >= minf(p[1] - a, 9.0):
					ends.append(most)
				for x in _rests(c.high, o + 4.2, o + 9.5):      # or as far as the hands are down again: the next thought is another recording
					if p[1] - (a + x - o) > 3.4 and a + x - o < most:
						ends.append(a + x - o)
				for end in ends:
					var cost := liked + rate(n, c, p[2], o, a, end, energy, a == p[0], true) + (0.0 if end > p[1] - 0.01 else CHANGE)
					if best.is_empty() or cost < best.cost:
						best = {cost = cost, clip = n, from = o, end = end, strokes = c.strokes, rests = end < most - 0.01}
		if best.is_empty():
			return
		var e := {clip = best.clip, start = a, length = best.end - a, blend = 0.85, follows = not out.is_empty()}
		if _left_handed(seed):
			e.mirror = true
		e.warp = _warp(best.strokes, p[2], best.from, a, best.end)
		if best.rests:      # the hands have to be down in the time of the scene, too
			var last: Vector2 = e.warp[-2]
			best.end = last.x + best.from + (best.end - a) - last.y
			e.length = best.end - a
		out.append(e)
		used[best.clip] = used.get(best.clip, 0) + 1
		used.get_or_add("at", []).append([best.clip, best.from])
		a = best.end


## Times between a and b (seconds in the take) at which both hands have been down for a moment.
static func _rests(high: Array, a: float, b: float) -> PackedFloat32Array:
	var o := PackedFloat32Array()
	for i in range(maxi(int(a * 2.0), 1), mini(int(b * 2.0), high.size() - 1)):
		if high[i] < -17 and high[i - 1] < -17:
			o.append(i * 0.5 + 0.1)
	return o


## How badly a stretch of a take suits these words. o: time in the take at which it begins, a to end: time in the scene.
static func rate(n: String, c: Dictionary, stress: Array, o: float, a: float, end: float, energy: float, first: bool, last: bool) -> float:
	var to := o + end - a
	var cost := _cost(c.strokes, stress, o, a, end, energy) + _size(c.high, o, end - a, energy, first, last)
	for f: Array in c.get("frozen", []):      # nobody holds an offered hand still for seconds
		cost += maxf(minf(f[1], to) - maxf(f[0], o) - 0.7, 0.0) * 0.9
	for f: Array in c.get("away", []):        # and who talks looks at the others
		cost += maxf(minf(f[1], to) - maxf(f[0], o) - 0.25, 0.0) * 0.8
	var doubt: Array = c.get("doubt", [])
	var sum := 0.0
	for i in range(int(o * 2.0), mini(int(to * 2.0), doubt.size())):      # hands that say nothing
		sum += float(doubt[i]) * float(doubt[i]) / 6.0      # one bad moment spoils more than two good ones mend
	cost += sum / maxf((end - a) * 2.0, 1.0) * 1.6 + _again(c.get("again", []), int(o * 2.0), int(to * 2.0)) * 13.0
	if n.begins_with("talk_excited"):
		cost += maxf(0.6 - energy, 0.0) * 4.0
	elif n.begins_with("talk_relaxed"):
		cost += maxf(energy - 0.6, 0.0) * 5.0
	return cost + float(c.get("plain", 0.0)) * 1.2


## How much of a stretch shows a gesture that was there before: nobody explains something four times with one and the same hand.
static func _again(list: Array, a: int, b: int) -> float:
	var o := 0.0
	for i in range(a, mini(b, list.size())):
		if int(list[i]) > 0 and i - int(list[i]) >= a:
			o += 1.25 - int(list[i]) / 44.0
	return o / maxf(b - a, 1.0)


## Wide gestures over the shoulders are for lively moments; a talk begins and ends with the hands down.
static func _size(high: Array, from: float, length: float, energy: float, begins: bool, ends: bool) -> float:
	var a := int(from * 2.0)
	var b := mini(int((from + length) * 2.0), high.size() - 1)
	var most := lerpf(-12.0, 26.0, energy)
	var sum := 0.0
	var up := 0.0
	var idle := 0.0
	var o := 0.0
	for i in range(a, b + 1):
		idle = 0.0 if high[i] > -19 else idle + 0.5
		if idle > 1.0 and i < b - 1:      # words for seconds without any gesture look forgotten
			o += lerpf(0.34, 0.44, energy)
		sum += maxf(float(high[i]) - most, 0.0)
		up += 1.0 if high[i] > -19 else 0.0
	o += sum / maxf(b - a + 1, 1.0) * 0.08
	o += absf(up / maxf(b - a + 1, 1.0) - lerpf(0.6, 1.0, energy)) * 1.1      # how long the hands are in use
	if begins:
		o += maxf(float(high[a]) + 23.0, 0.0) * 0.06
	if ends:
		o += maxf(float(high[b]) + 18.0, 0.0) * 0.012
	return o


## Small when the strong strokes of the take already lie near stressed syllables and there are as many as wished.
static func _cost(strokes: Array, stress: Array, from: float, a: float, end: float, energy: float) -> float:
	var sum := 0.0
	var k := 0
	var force := 0.0
	for s: Array in strokes:
		var t := float(s[0]) - from + a
		if t < a or t > end:
			continue
		force += minf(float(s[1]), 2.5)
		if s[1] < 0.7 or stress.is_empty():
			continue
		var d := INF
		for x: float in stress:
			d = minf(d, absf(x - t))
		sum += minf(d, 0.6)
		k += 1
	var rate := force / maxf(end - a, 0.5)      # strength of all strokes per second: about 0.3 calm, 2 very lively
	return (sum / k * 2.0 if k > 0 else 0.4) + absf(log((rate + 0.2) / lerpf(0.4, 2.6, energy))) * 1.1


## Places in time: [scene, take]. Strokes are drawn to the nearest stress, never faster or slower than looks natural.
static func _warp(strokes: Array, stress: Array, from: float, a: float, end: float) -> PackedVector2Array:
	var o := PackedVector2Array([Vector2(a, from)])
	var last := -INF
	for s: Array in strokes:
		var t := float(s[0]) - o[-1].y + o[-1].x      # where it would fall now
		if t < a + 0.45 or t > end - 0.3 or s[1] < 0.55:
			continue
		var best := INF
		for x: float in stress:
			var g := x + 0.03
			if absf(g - t) < absf(best - t) and g > last + 0.3:
				best = g
		if absf(best - t) > NEAR:
			continue
		var way := float(s[0]) - o[-1].y
		var time := clampf(best - o[-1].x, way / FAST, way / SLOW)
		if way < 0.4:
			continue
		o.append(Vector2(o[-1].x + time, s[0]))
		last = best
	o.append(Vector2(o[-1].x + 100.0, o[-1].y + 100.0))
	return o


## Time in the take for a time in the scene; the speed changes softly.
static func at(w: PackedVector2Array, t: float) -> float:
	var i := 0
	while i < w.size() - 2 and t > w[i + 1].x:
		i += 1
	var a := w[i]
	var b := w[i + 1]
	var d := (b.y - a.y) / (b.x - a.x)
	var before := (a.y - w[i - 1].y) / (a.x - w[i - 1].x) if i > 0 else 1.0
	var after := (w[i + 2].y - b.y) / (w[i + 2].x - b.x) if i + 2 < w.size() else 1.0
	var m0 := 2.0 * before * d / (before + d)      # harmonic mean: never runs backwards
	var m1 := 2.0 * after * d / (after + d)
	var h := b.x - a.x
	var u := (t - a.x) / h
	if h > 50.0:      # the open end
		return a.y + (t - a.x) + (m0 - 1.0) * 0.3 * (1.0 - exp(-(t - a.x) / 0.3))
	var u2 := u * u
	var u3 := u2 * u
	return (2.0 * u3 - 3.0 * u2 + 1.0) * a.y + (u3 - 2.0 * u2 + u) * h * m0 + (-2.0 * u3 + 3.0 * u2) * b.y + (u3 - u2) * h * m1

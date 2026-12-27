extends RefCounted
## Turns a recipe into points: which sliders act how strongly, then height.

const BodyData := preload("body_data.gd")
const AGES := {baby = 1.0, child = 12.0, young = 25.0, old = 90.0}


static func age_mix(age: float) -> Dictionary:
	var names := ["baby", "child", "young", "old"]
	for i in 3:
		var a: float = AGES[names[i]]
		var b: float = AGES[names[i + 1]]
		if age <= b:
			var t := clampf((age - a) / (b - a), 0.0, 1.0)
			return {names[i]: 1.0 - t, names[i + 1]: t}
	return {old = 1.0}


static func three(x: float, what: String) -> Dictionary:
	var lo := clampf(1.0 - x * 2.0, 0.0, 1.0)
	var hi := clampf(x * 2.0 - 1.0, 0.0, 1.0)
	return {"min" + what: lo, "average" + what: 1.0 - lo - hi, "max" + what: hi}


## All slider weights except height.
static func weights(r: RefCounted) -> Dictionary:
	var w := {}
	var add := func(n: String, x: float) -> void:
		if absf(x) > 1e-4:
			w[n] = w.get(n, 0.0) + x
	var ages := age_mix(r.age)
	var sexes := {female = 1.0 - r.sex, male = r.sex}
	var mix := maxf(1.0, r.african + r.asian)
	var origin := {african = r.african / mix, asian = r.asian / mix}
	origin.caucasian = 1.0 - origin.african - origin.asian
	var mus := three(r.muscle, "muscle")
	var wei := three(r.weight, "weight")
	var cup := three(r.bust, "cup")
	var firm := three(r.firmness, "firmness")
	for s: String in sexes:
		for a: String in ages:
			var sa: float = sexes[s] * ages[a]
			if sa <= 0.0:
				continue
			for o: String in origin:
				add.call("macro/%s-%s-%s" % [o, s, a], sa * origin[o])
			for m: String in mus:
				for g: String in wei:
					var f: float = sa * mus[m] * wei[g]
					if f <= 0.0:
						continue
					add.call("macro/universal-%s-%s-%s-%s" % [s, a, m, g], f)
					if r.proportions != 0.5:
						var p: float = (r.proportions - 0.5) * 2.0
						add.call("proportions/%s-%s-%s-%s-%s" % [s, a, m, g, "idealproportions" if p > 0 else "uncommonproportions"], f * absf(p))
					if s == "female":
						for c: String in cup:
							for i: String in firm:
								if cup[c] * firm[i] > 0.0 and not (c == "averagecup" and i == "averagefirmness"):
									add.call("breast/female-%s-%s-%s-%s-%s" % [a, m, g, c, i], f * cup[c] * firm[i])
	for i in mini(100, r.scan.size()):
		add.call("scan/%02d" % i, r.scan[i])
	for n: String in r.features:
		add.call("feature/" + n, r.features[n])
	for n: String in r.details:
		var v: float = r.details[n]
		var pair := pair_of(n)
		if pair.size() == 2:
			add.call(pair[1] if v > 0.0 else pair[0], absf(v))
		elif pair.size() == 1:
			add.call(pair[0], v)
	return w


const PAIRS := [["-decr", "-incr"], ["-down", "-up"], ["-in", "-out"], ["-backward", "-forward"], ["-concave", "-convex"], ["-compress", "-uncompress"]]


## Slider name without ending -> the two shapes behind it.
static func pair_of(n: String) -> Array:
	var b := BodyData.get_one()
	for p: Array in PAIRS:
		if b.has_target(n + p[0]) and b.has_target(n + p[1]):
			return [n + p[0], n + p[1]]
	return [n] if b.has_target(n) else []


static func height_weights(r: RefCounted, up: bool) -> Dictionary:
	var w := {}
	var ages := age_mix(r.age)
	var sexes := {female = 1.0 - r.sex, male = r.sex}
	var mus := three(r.muscle, "muscle")
	var wei := three(r.weight, "weight")
	for s: String in sexes:
		for a: String in ages:
			for m: String in mus:
				for g: String in wei:
					var f: float = sexes[s] * ages[a] * mus[m] * wei[g]
					if f > 0.0:
						w["height/%s-%s-%s-%s-%s" % [s, a, m, g, "maxheight" if up else "minheight"]] = f
	return w


## Points of the person, feet on the ground.
static func build(r: RefCounted) -> PackedVector3Array:
	var b := BodyData.get_one()
	var p: PackedVector3Array = b.apply(b.base, weights(r))
	if r.photo.has("push"):
		load("res://core/photo_fit.gd").add_push(p, r.photo.push)
	if r.height > 0.0:
		p = _to_height(b, p, r)
	_close_lips(b, p)
	# feet to the ground
	var lo := INF
	for i: int in sole_points():
		lo = minf(lo, p[i].y)
	var d := Vector3(0, -lo, 0)
	for i in p.size():
		p[i] += d
	return p


static var _lips := []


## Mixed faces often leave the mouth a little open (or shut too far): the jaw goes along until the lips just touch.
static func _close_lips(b: RefCounted, p: PackedVector3Array) -> void:
	var t: Array = b.target("expr/jawOpen")
	if _lips.is_empty():
		# upper and lower lip in the middle: next to each other at rest, far apart with an open jaw
		var move := {}
		for i in t[0].size():
			move[t[0][i]] = t[1][i]
		var up := []
		var lo := []
		for s: Dictionary in b.surfaces:
			if s.name != "head":
				continue
			for i: int in s.point:
				var q: Vector3 = b.base[i]
				if absf(q.x) < 0.012 and q.z > 0.1:
					var d: float = move.get(i, Vector3.ZERO).y
					if d < -0.02:
						lo.append(i)
					elif d > -0.008:
						up.append(i)
		for i: int in up:
			var best := 0.0035
			var hit := -1
			for k: int in lo:
				var d: float = b.base[i].distance_to(b.base[k])
				if d < best:
					best = d
					hit = k
			if hit >= 0:
				_lips.append([i, hit, move[hit].y - move.get(i, Vector3.ZERO).y])
	var w := []
	for l: Array in _lips:
		var gap: float = (p[l[0]].y - p[l[1]].y) - (b.base[l[0]].y - b.base[l[1]].y)
		w.append((gap + 0.0014) / l[2])
	if w.is_empty():
		return
	w.sort()
	var k: float = clampf(w[w.size() / 2], -0.3, 0.08)
	for i in t[0].size():
		p[t[0][i]] += t[1][i] * k


static func _to_height(b: RefCounted, p: PackedVector3Array, r: RefCounted) -> PackedVector3Array:
	var h0 := stature(p)
	var hw := height_weights(r, r.height > h0)
	var q: PackedVector3Array = b.apply(p, hw)
	var h1 := stature(q)
	if absf(h1 - h0) < 0.001:
		return p
	var t: float = (r.height - h0) / (h1 - h0)
	var k: float = clampf(t, 0.0, 1.15)
	for i in p.size():
		p[i] = p[i].lerp(q[i], k) if k <= 1.0 else p[i] + (q[i] - p[i]) * k
	var h := stature(p)
	if absf(h - r.height) > 0.002:   # very small and very tall people: scale the rest evenly
		var s: float = r.height / h
		for i in p.size():
			p[i] *= s
	return p


static var _soles := PackedInt32Array()
static var _tops := PackedInt32Array()


static func sole_points() -> PackedInt32Array:
	if _soles.is_empty():
		_find_ends()
	return _soles


static func _find_ends() -> void:
	var b := BodyData.get_one()
	var lo := INF
	var hi := -INF
	var used := PackedInt32Array()
	for s: Dictionary in b.surfaces:
		if s.name == "body" or s.name == "head":
			used.append_array(s.point)
	for i in used:
		lo = minf(lo, b.base[i].y)
		hi = maxf(hi, b.base[i].y)
	for i in used:
		if b.base[i].y < lo + 0.03:
			_soles.append(i)
		if b.base[i].y > hi - 0.05:
			_tops.append(i)


static func stature(p: PackedVector3Array) -> float:
	if _soles.is_empty():
		_find_ends()
	var lo := INF
	var hi := -INF
	for i in _soles:
		lo = minf(lo, p[i].y)
	for i in _tops:
		hi = maxf(hi, p[i].y)
	return hi - lo

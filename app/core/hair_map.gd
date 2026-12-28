extends RefCounted
## The hair of a real person: read from the pictures, kept as a small map of the scalp, grown again strand by strand.
## The map looks at the head from the crown: every place knows how thick the hair lies there, where it runs to,
## whether there is any, and how light the lock is.

const BodyData := preload("body_data.gd")
const Shape := preload("shape.gd")
const Fit := preload("photo_fit.gd")
const N := 192                          ## places across the map
const REACH := 2.6                      ## radians from the crown to the rim of the map
const CENTRE := Vector3(0, 0.775, 0.018)
const AXIS := Vector3(0, 0.9397, -0.3420)
const AHEAD := Vector3(0, 0.3420, 0.9397)
const THICK := 0.0004                   ## metres per step of the stored thickness
const MOST := 0.085                     ## hair further away from the skin than this is not looked for

static var _tab := {}
static var _lock := Mutex.new()
static var _grown := {}


## Place in the map (0..N) of a direction seen from the middle of the skull.
static func place(d: Vector3) -> Vector2:
	var u := d.normalized()
	var a := acos(clampf(u.dot(AXIS), -1.0, 1.0)) / REACH
	var s := Vector2(u.x, u.dot(AHEAD))
	s = s.normalized() if s.length_squared() > 1e-12 else Vector2(0, 1)
	return (s * a * 0.5 + Vector2(0.5, 0.5)) * N


## Which piece of skin lies below every place: three points and their shares. Once for all people.
static func table() -> Dictionary:
	_lock.lock()
	if _tab.is_empty():
		_tab = _make_table()
	_lock.unlock()
	return _tab


static func _make_table() -> Dictionary:
	var b := BodyData.get_one()
	var ids := PackedInt32Array()
	ids.resize(N * N * 3)
	var share := PackedVector3Array()
	share.resize(N * N)
	var far := PackedFloat32Array()
	far.resize(N * N)
	for name: String in ["head", "body"]:
		var s := Fit.surface(name)
		var t: PackedInt32Array = s.lods[0]
		for i in range(0, t.size(), 3):
			var q := [s.point[t[i]], s.point[t[i + 1]], s.point[t[i + 2]]]
			var p := [b.base[q[0]], b.base[q[1]], b.base[q[2]]]
			var m: Vector3 = (p[0] + p[1] + p[2]) / 3.0
			if m.y < 0.60 or absf(m.x) > 0.12:
				continue
			if absf(m.x) > 0.0785 and m.y > 0.680 and m.y < 0.753 and m.z > 0.010 and m.z < 0.055:      # the ear is not scalp
				continue
			var u := [place(p[0] - CENTRE), place(p[1] - CENTRE), place(p[2] - CENTRE)]
			var lo: Vector2 = u[0].min(u[1]).min(u[2])
			var hi: Vector2 = u[0].max(u[1]).max(u[2])
			if hi.x - lo.x > N * 0.2 or hi.y - lo.y > N * 0.2:      # wraps around the rim
				continue
			var det: float = (u[1] - u[0]).cross(u[2] - u[0])
			if absf(det) < 1e-9:
				continue
			for y in range(maxi(0, ceili(lo.y - 0.5)), mini(N - 1, floori(hi.y - 0.5)) + 1):
				for x in range(maxi(0, ceili(lo.x - 0.5)), mini(N - 1, floori(hi.x - 0.5)) + 1):
					var c: Vector2 = Vector2(x + 0.5, y + 0.5) - u[0]
					var e: float = c.cross(u[2] - u[0]) / det
					var f: float = (u[1] - u[0]).cross(c) / det
					if e < -1e-4 or f < -1e-4 or e + f > 1.0001:
						continue
					var r: float = (p[0] * (1.0 - e - f) + p[1] * e + p[2] * f - CENTRE).length()
					var o := y * N + x
					if r > far[o]:
						far[o] = r
						share[o] = Vector3(1.0 - e - f, e, f)
						for k in 3:
							ids[o * 3 + k] = q[k]
	var known := PackedFloat32Array()
	for r in far:
		known.append(1.0 if r > 0.0 else 0.0)
	var o := {ids = ids, share = share, known = known}
	o.merge(skin_of(o, b.base))
	# hair growth of the usual head, per place
	var sc: PackedByteArray = load("res://core/hair.gd").scalp()
	var grow := PackedFloat32Array()
	for i in N * N:
		var g := 0.0
		for k in 3:
			g += sc[ids[i * 3 + k]] * share[i][k] / 255.0
		grow.append(g if known[i] > 0.0 else 0.0)
	o.grow = grow
	# skin point -> place in the map, for the dark ground below the hair
	var at := {}
	for name: String in ["head", "body"]:
		for i: int in Fit.surface(name).point:
			var p: Vector3 = b.base[i]
			if p.y > 0.6 and absf(p.x) < 0.12 and not at.has(i):
				at[i] = place(p - CENTRE)
	o.at = at
	return o


## Skin and directions of a head in the map: p = place in space, n = outwards, e = along x of the map, f = along y.
static func skin_of(t: Dictionary, pts: PackedVector3Array) -> Dictionary:
	var p := PackedVector3Array()
	p.resize(N * N)
	var ids: PackedInt32Array = t.ids
	for i in N * N:
		if t.known[i] > 0.0:
			var s: Vector3 = t.share[i]
			p[i] = pts[ids[i * 3]] * s.x + pts[ids[i * 3 + 1]] * s.y + pts[ids[i * 3 + 2]] * s.z
	p = fill(p, t.known)
	var o := frame(p, 3)
	o.p = p
	return o


static func frame(p: PackedVector3Array, reach: int) -> Dictionary:
	var n := PackedVector3Array()
	var e := PackedVector3Array()
	var f := PackedVector3Array()
	n.resize(N * N)
	e.resize(N * N)
	f.resize(N * N)
	for y in N:
		for x in N:
			var i := y * N + x
			var a := p[y * N + mini(x + reach, N - 1)] - p[y * N + maxi(x - reach, 0)]
			var b := p[mini(y + reach, N - 1) * N + x] - p[maxi(y - reach, 0) * N + x]
			a /= mini(x + reach, N - 1) - maxi(x - reach, 0)
			b /= mini(y + reach, N - 1) - maxi(y - reach, 0)
			e[i] = a
			f[i] = b
			n[i] = b.cross(a)
	for i in N * N:
		n[i] = n[i].normalized()
	n = blur(n, 2)
	for i in N * N:
		n[i] = n[i].normalized()
	return {n = n, e = e, f = f}


## Closes holes softly: coarser and coarser pictures of what is known. w = 0..1 how sure a value is.
static func fill(v: PackedVector3Array, w: PackedFloat32Array) -> PackedVector3Array:
	var sizes := [N]
	var vs := [v]
	var ws := [w]
	while sizes[-1] > 2:
		var n: int = sizes[-1]
		var m := (n + 1) / 2
		var a: PackedVector3Array = vs[-1]
		var b: PackedFloat32Array = ws[-1]
		var c := PackedVector3Array()
		var d := PackedFloat32Array()
		c.resize(m * m)
		d.resize(m * m)
		for y in m:
			for x in m:
				var s := Vector3.ZERO
				var g := 0.0
				for k in 4:
					var i := mini(y * 2 + k / 2, n - 1) * n + mini(x * 2 + k % 2, n - 1)
					s += a[i] * b[i]
					g += b[i]
				c[y * m + x] = s / g if g > 0.0 else Vector3.ZERO
				d[y * m + x] = minf(g, 1.0)
		sizes.append(m)
		vs.append(c)
		ws.append(d)
	for l in range(sizes.size() - 2, -1, -1):
		var n: int = sizes[l]
		var m: int = sizes[l + 1]
		var a: PackedVector3Array = vs[l]
		var b: PackedFloat32Array = ws[l]
		var c: PackedVector3Array = vs[l + 1]
		var o := PackedVector3Array()
		o.resize(n * n)
		for y in n:
			for x in n:
				var g := b[y * n + x]
				if g >= 1.0:
					o[y * n + x] = a[y * n + x]
					continue
				var fx := clampf((x + 0.5) * 0.5 - 0.5, 0.0, m - 1.0)
				var fy := clampf((y + 0.5) * 0.5 - 0.5, 0.0, m - 1.0)
				var x0 := mini(int(fx), m - 2)
				var y0 := mini(int(fy), m - 2)
				var u := c[y0 * m + x0].lerp(c[y0 * m + x0 + 1], fx - x0).lerp(c[(y0 + 1) * m + x0].lerp(c[(y0 + 1) * m + x0 + 1], fx - x0), fy - y0)
				o[y * n + x] = u.lerp(a[y * n + x], g)
		vs[l] = o
	return vs[0]


static func blur(v: PackedVector3Array, turns: int) -> PackedVector3Array:
	for k in turns:
		for way in 2:
			var o := PackedVector3Array()
			o.resize(N * N)
			var s := 1 if way == 0 else N
			for y in N:
				for x in N:
					var i := y * N + x
					var c := x if way == 0 else y
					o[i] = v[i] * 0.5 + (v[i - s if c > 0 else i] + v[i + s if c < N - 1 else i]) * 0.25
			v = o
	return v


static func _pick(v: PackedFloat32Array, u: Vector2) -> float:
	var x := clampf(u.x - 0.5, 0.0, N - 1.001)
	var y := clampf(u.y - 0.5, 0.0, N - 1.001)
	var i := int(y) * N + int(x)
	var f := x - int(x)
	return lerpf(lerpf(v[i], v[i + 1], f), lerpf(v[i + N], v[i + N + 1], f), y - int(y))


static func _pick3(v: PackedVector3Array, u: Vector2) -> Vector3:
	var x := clampf(u.x - 0.5, 0.0, N - 1.001)
	var y := clampf(u.y - 0.5, 0.0, N - 1.001)
	var i := int(y) * N + int(x)
	var f := x - int(x)
	return v[i].lerp(v[i + 1], f).lerp(v[i + N].lerp(v[i + N + 1], f), y - int(y))


## Where hair usually runs: away from the whorl, forwards on top, down on the sides. In space, along the skin.
static func usual(p: Vector3, n: Vector3) -> Vector3:
	var v := (p - Vector3(0.008, 0.852, 0.008)).normalized() + Vector3(0.1, 0, 0.5) * smoothstep(0.780, 0.840, p.y)
	var s := smoothstep(0.810, 0.765, p.y)
	v = v * (1.0 - s) + Vector3(0, -1.0, -0.35) * s
	return (v - n * v.dot(n)).normalized()


## ---- reading

## The hair in the pictures of one person, as text to keep; empty if they do not show it well enough (busy background,
## hair and skin of the same colour, no hair at all). o, views: result of the fit. got: what the skin map found in every picture.
static func read(o: Dictionary, views: Array, images: Array, got: Array, show := {}) -> Dictionary:
	var t := table()
	var pts: PackedVector3Array = Shape.build(o.recipe)
	var ids: PackedInt32Array = Fit.surface("head").point
	var calm := Fit.View.new()
	calm.face.resize(Fit.LOCAL.size())
	var same := Fit.posed(o, calm)
	var off := Vector3.ZERO
	for i in ids.size():
		off += (same[i] - pts[ids[i]]) / ids.size()
	for i in pts.size():
		pts[i] += off
	var skin := skin_of(t, pts)
	var tri := _upper()
	var pics := []
	pics.resize(views.size())
	var g := WorkerThreadPool.add_group_task(func(k: int) -> void: pics[k] = _picture(views[k], images[k], got[k], ids, pts, tri), views.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(g)
	show.pics = pics
	var use := []
	for k in views.size():
		if not pics[k].has("why"):
			use.append(k)
	var flat := pics.filter(func(p: Dictionary) -> bool: return p.get("rise", 1.0) < 0.0035).size()
	if flat * 2 >= views.size():      # nothing stands out over the bare head
		show.style = "bald" if got.all(func(g: Dictionary) -> bool: return g.bare > 0.5) else "buzz"
		return {}
	if use.is_empty():
		return {}
	var hang := [0, 0, 0]
	for k: int in use:
		if pics[k].long >= 0:
			hang[pics[k].long] += 1
	if hang[1] + hang[2] > hang[0]:      # long hair falls by itself: the drawn styles do that better
		show.style = "long" if hang[2] >= hang[1] else "bob"
		return {}
	# how far the hair reaches out from the skin
	var bound := PackedFloat32Array()
	var out := PackedVector3Array()
	var sure := PackedFloat32Array()
	bound.resize(N * N)
	out.resize(N * N)
	sure.resize(N * N)
	g = WorkerThreadPool.add_group_task(func(row: int) -> void:
		for i in range(row * N, row * N + N):
			var p: Vector3 = skin.p[i]
			var n: Vector3 = skin.n[i]
			var least := MOST
			var tight := 0.0
			var hairy := 1.0
			for k: int in use:
				var v: Fit.View = views[k]
				var pic: Dictionary = pics[k]
				var side := sqrt(maxf(1.0 - pow((v.basis * n).z, 2.0), 0.0))
				if side < 0.35:
					continue
				for s in range(1, 86):
					if _filled(pic, v.pixel(p + n * (s * 0.001))) < 0.5:
						if s * 0.001 < least + 0.0005 * side:
							least = minf(least, s * 0.001)
							tight = side
							hairy = 0.0
							for b: float in [0.002, 0.004, 0.006]:
								hairy = maxf(hairy, _hair_at(pic, v.pixel(p + n * maxf(s * 0.001 - b, 0.0))))
						break
			bound[i] = least
			sure[i] = smoothstep(0.80, 0.97, tight) * t.known[i]
			out[i] = Vector3(least * smoothstep(0.3, 0.6, hairy), 0, 0), N, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(g)
	out = fill(out, sure)
	# where it grows, where it runs to, how light the locks are
	var way := PackedVector3Array()
	var way_w := PackedFloat32Array()
	var cover := PackedVector3Array()
	var cover_w := PackedFloat32Array()
	var light := PackedVector3Array()
	var light_w := PackedFloat32Array()
	var orders := PackedFloat32Array()
	for a: Variant in [orders, way, way_w, cover, cover_w, light, light_w]:
		a.resize(N * N)
	g = WorkerThreadPool.add_group_task(func(row: int) -> void:
		for i in range(row * N, row * N + N):
			var p: Vector3 = skin.p[i]
			var n: Vector3 = skin.n[i]
			var a: Vector3 = skin.e[i].normalized()
			var b: Vector3 = n.cross(a) * signf(n.cross(a).dot(skin.f[i]))
			var high := minf(out[i].x, bound[i])
			var w0 := 0.0
			var c := 0.0
			var tensor := Vector2.ZERO
			var w1 := 0.0
			var l := 0.0
			var w2 := 0.0
			for k: int in use:
				var v: Fit.View = views[k]
				var pic: Dictionary = pics[k]
				var cam: Vector3 = v.basis * p
				var to := (Vector3(-v.shift.x, -v.shift.y, 1.0 / maxf(v.near, 0.05)) - cam).normalized()
				var nc: Vector3 = v.basis * n
				var see := nc.dot(to)
				if see < 0.12:
					continue
				var q := v.pixel(p + n * minf(high, 0.003))
				if q.x < 2.0 or q.y < 2.0 or q.x > v.size.x - 3.0 or q.y > v.size.y - 3.0:
					continue
				if _depth_at(pic, q) > cam.z + 0.010:
					continue
				var w := smoothstep(0.12, 0.6, see) * (1.0 if v.outline.is_empty() else 0.8)
				c += _hair_at(pic, q) * w
				w0 += w
				# the hair is looked at where it lies, not on the skin below
				q = v.pixel(p + n * high * 0.8)
				if _hair_at(pic, q) < 0.5:
					continue
				var g3 := _tensor_at(pic, q)
				var sum := g3.x + g3.z
				if sum > 1e-9:
					var u := Vector2(g3.x - g3.z, 2.0 * g3.y)
					var coh := u.length() / sum
					var ang := atan2(u.y, u.x) * 0.5 + PI * 0.5      # along the hair, not across
					var d := Vector3(cos(ang), -sin(ang), 0)
					d.z = -(d.x * nc.x + d.y * nc.y) / maxf(nc.z, 0.2)
					d = v.basis.transposed() * d.normalized()
					var th := atan2(d.dot(b), d.dot(a))
					orders[i] = maxf(orders[i], coh * smoothstep(0.3, 0.6, see))
					var s := coh * w * w * smoothstep(0.2, 0.5, see)
					tensor += Vector2(cos(2.0 * th), sin(2.0 * th)) * s
					w1 += s
				var s2 := pow(w * see, 3.0)
				l += _light_at(pic, q) * s2
				w2 += s2
			cover[i] = Vector3(c / maxf(w0, 1e-6), 0, 0)
			cover_w[i] = minf(w0 * 2.0, 1.0)
			way[i] = Vector3(tensor.x, tensor.y, 0) / maxf(w1, 1e-6)
			way_w[i] = minf(w1 * 3.0, 1.0)
			light[i] = Vector3(l / maxf(w2, 1e-9), 0, 0)
			light_w[i] = minf(w2 * 4.0, 1.0), N, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(g)
	light = fill(light, light_w)
	# places no picture shows: as on the usual head. And no hair far away from where hair can grow.
	var can := PackedVector3Array()
	for i in N * N:
		can.append(Vector3(t.grow[i], 0, 0))
	var near := blur(can, 10)
	var grows := PackedVector3Array()
	var some := 0.0
	var all := 0.0
	for i in N * N:
		var c := lerpf(t.grow[i], smoothstep(0.25, 0.75, cover[i].x), cover_w[i])
		grows.append(Vector3(c * smoothstep(0.04, 0.16, near[i].x) * t.known[i], 0, 0))
		if t.grow[i] > 0.9 and cover_w[i] > 0.5:
			all += 1.0
			some += cover[i].x
	if all < 100.0 or some < all * 0.45:
		return {}
	# smooth hair shows its direction everywhere, curls hardly anywhere
	var order := 0.0
	var turns := Vector3.ZERO
	var both := 0.0
	var deep := 0.0
	var calm_way := blur(way, 3)
	for i in N * N:
		if grows[i].x > 0.9 and way_w[i] > 0.8 and cover[i].x > 0.9:
			order += orders[i]
			turns.x += calm_way[i].length()
			turns.y += way[i].length()
			both += 1.0
			deep += minf(out[i].x, bound[i])
	if both > 0.0 and turns.x / maxf(turns.y, 1e-6) < 0.62:
		show.style = "short_afro" if deep / both < 0.014 else ("curls" if turns.x / turns.y > 0.5 else "afro")
	show.order = [order / maxf(both, 1.0), turns.x / maxf(turns.y, 1e-6), deep / maxf(both, 1.0)]
	if show.has("style"):
		return {}
	grows = blur(grows, 1)
	var thick := blur(out, 2)
	# direction: undirected first, then the end that fits the usual growth and the neighbours
	var home := skin_of(t, BodyData.get_one().base)
	var flow := PackedVector3Array()
	for i in N * N:
		var a: Vector3 = home.e[i].normalized()
		var b: Vector3 = home.n[i].cross(a) * signf(home.n[i].cross(a).dot(home.f[i]))
		var u := usual(home.p[i], home.n[i])
		var th := atan2(u.dot(b), u.dot(a))
		var w := way_w[i] * grows[i].x
		flow.append(Vector3(cos(2.0 * th), sin(2.0 * th), 0) * (1.0 - w) * 0.35 + way[i] * w)
	flow = blur(flow, 2)
	var dir := PackedVector3Array()
	for i in N * N:
		var a: Vector3 = home.e[i].normalized()
		var b: Vector3 = home.n[i].cross(a) * signf(home.n[i].cross(a).dot(home.f[i]))
		var th := atan2(flow[i].y, flow[i].x) * 0.5
		var d := a * cos(th) + b * sin(th)
		var u := usual(home.p[i], home.n[i])
		dir.append(d * signf(d.dot(u) + 1e-6))
	for turn in 12:
		var soft := blur(dir, 3)
		for i in N * N:
			var u := usual(home.p[i], home.n[i])
			if dir[i].dot(soft[i] + u * 0.12) < 0.0:
				dir[i] = -dir[i]
	var raw := PackedByteArray()
	raw.resize(N * N * 4)
	for i in N * N:
		var a: Vector3 = home.e[i].normalized()
		var b: Vector3 = home.n[i].cross(a) * signf(home.n[i].cross(a).dot(home.f[i]))
		raw[i] = clampi(roundi(minf(thick[i].x, bound[i] + 0.002) / THICK), 0, 255)
		raw[N * N + i] = clampi(roundi(grows[i].x * 255.0), 0, 255)
		raw[N * N * 2 + i] = posmod(roundi(atan2(dir[i].dot(b), dir[i].dot(a)) / TAU * 256.0), 256)
		raw[N * N * 3 + i] = clampi(roundi(128.0 + light[i].x * 90.0), 0, 255)
	return {n = N, map = Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE))}


static var _up := PackedInt32Array()


## Triangles of head and neck, as numbers of skin points.
static func _upper() -> PackedInt32Array:
	if _up.is_empty():
		var base: PackedVector3Array = BodyData.get_one().base
		var o := PackedInt32Array()
		for name: String in ["head", "body"]:
			var s := Fit.surface(name)
			var t: PackedInt32Array = s.lods[0]
			for i in range(0, t.size(), 3):
				if base[s.point[t[i]]].y > 0.56 and absf(base[s.point[t[i]]].x) < 0.13:
					for k in 3:
						o.append(s.point[t[i + k]])
		_up = o
	return _up


static func _feature(c: Vector3) -> Vector3:
	var y := c.dot(Vector3(0.25, 0.65, 0.1))
	return Vector3(log(y + 0.006), log((c.x + 0.006) / (c.y + 0.006)), log((c.z + 0.006) / (c.y + 0.006)))


static func _lin8(d: PackedByteArray, i: int) -> Vector3:
	return Vector3(pow(d[i] / 255.0, 2.2), pow(d[i + 1] / 255.0, 2.2), pow(d[i + 2] / 255.0, 2.2))


## Middle and spread of colours, without the outermost ones.
static func _spread_of(f: Array) -> Array:
	f.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	var a := int(f.size() * 0.04)
	var b := maxi(int(f.size() * 0.96), a + 1)
	var m := Vector3.ZERO
	for i in range(a, b):
		m += f[i] / (b - a)
	var v := Vector3.ZERO
	for i in range(a, b):
		v += (f[i] - m) * (f[i] - m) / (b - a)
	return [m, v]


## One picture: background, colours of hair and skin, direction of the locks. {why} if it is of no use.
static func _picture(v: Fit.View, im: Image, g: Dictionary, ids: PackedInt32Array, pts: PackedVector3Array, tri: PackedInt32Array) -> Dictionary:
	var k := minf(1.0, 1700.0 / v.scale)      # 1.7 pixels per millimetre
	var w := int(im.get_width() * k) / 4 * 4
	var h := int(im.get_height() * k) / 4 * 4
	if w < 64 or h < 64:
		return {why = "small"}
	var kx := Vector2(float(w) / im.get_width(), float(h) / im.get_height())
	var s := im.duplicate() as Image
	s.clear_mipmaps()
	s.convert(Image.FORMAT_RGB8)
	s.resize(w, h, Image.INTERPOLATE_LANCZOS if k > 0.5 else Image.INTERPOLATE_TRILINEAR)
	var d := s.get_data()
	# background: what the rim of the picture shows, a little darker or lighter from side to side
	var rim := PackedInt32Array()
	for y in range(1, int(h * 0.5), 2):
		for x: int in [1, 3, w - 4, w - 2]:
			rim.append(y * w + x)
	for x in range(1, w, 3):
		rim.append(w + x)
	var tone := []
	for i in rim:
		tone.append(Vector3(d[i * 3], d[i * 3 + 1], d[i * 3 + 2]) / 255.0)
	var mid := Vector3.ZERO
	for c in 3:
		var a := tone.map(func(q: Vector3) -> float: return q[c])
		a.sort()
		mid[c] = a[a.size() / 2]
	var m := PackedFloat64Array()
	m.resize(9)
	var ys := [PackedFloat64Array([0, 0, 0]), PackedFloat64Array([0, 0, 0]), PackedFloat64Array([0, 0, 0])]
	var fit := 0
	for i in rim.size():
		if tone[i].distance_to(mid) > 0.13:
			continue
		fit += 1
		var b := [1.0, float(rim[i] % w) / w - 0.5, float(rim[i] / w) / h - 0.25]
		for r in 3:
			for q in 3:
				m[r * 3 + q] += b[r] * b[q]
			for c in 3:
				ys[c][r] += b[r] * tone[i][c]
	if fit < rim.size() * 0.6:
		return {why = "background"}
	for r in 3:
		m[r * 4] += 1e-3 * fit
	var plane := []
	for c in 3:
		plane.append(Fit.solve(m, ys[c], 3))
	var rough := 0.0
	for i in rim.size():
		if tone[i].distance_to(mid) <= 0.13:
			var x := float(rim[i] % w) / w - 0.5
			var y := float(rim[i] / w) / h - 0.25
			for c in 3:
				rough += pow(tone[i][c] - plane[c][0] - plane[c][1] * x - plane[c][2] * y, 2.0) / fit
	var limit := clampf(sqrt(rough) * 3.5, 0.055, 0.12)
	var fill_in := PackedByteArray()      # 255 = person
	fill_in.resize(w * h)
	fill_in.fill(255)
	var todo := PackedInt32Array()
	for i in rim:
		todo.append(i)
	var at := 0
	var l2 := limit * limit
	while at < todo.size():
		var i := todo[at]
		at += 1
		if fill_in[i] == 0:
			continue
		var x := i % w
		var y := i / w
		var fx := float(x) / w - 0.5
		var fy := minf(float(y) / h - 0.25, 0.45)
		var e := 0.0
		for c in 3:
			e += pow(d[i * 3 + c] / 255.0 - plane[c][0] - plane[c][1] * fx - plane[c][2] * fy, 2.0)
		if e > l2:
			continue
		fill_in[i] = 0
		if x > 0 and fill_in[i - 1] > 0:
			todo.append(i - 1)
		if x < w - 1 and fill_in[i + 1] > 0:
			todo.append(i + 1)
		if y > 0 and fill_in[i - w] > 0:
			todo.append(i - w)
		if y < h - 1 and fill_in[i + w] > 0:
			todo.append(i + w)
	var full := Image.create_from_data(w, h, false, Image.FORMAT_L8, fill_in)
	full.shrink_x2()
	full.shrink_x2()
	# depth of the bare head
	var dw := w / 4
	var dh := h / 4
	var depth := PackedFloat32Array()
	depth.resize(dw * dh)
	depth.fill(-INF)
	var pix := {}
	for i in tri:
		if not pix.has(i):
			var q := v.pixel(pts[i]) * kx / 4.0
			pix[i] = Vector3(q.x, q.y, (v.basis * pts[i]).z)
	for i in range(0, tri.size(), 3):
		var a: Vector3 = pix[tri[i]]
		var b: Vector3 = pix[tri[i + 1]]
		var c: Vector3 = pix[tri[i + 2]]
		var det := (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
		if absf(det) < 1e-6:
			continue
		for y in range(maxi(0, ceili(minf(a.y, minf(b.y, c.y)))), mini(dh - 1, floori(maxf(a.y, maxf(b.y, c.y)))) + 1):
			for x in range(maxi(0, ceili(minf(a.x, minf(b.x, c.x)))), mini(dw - 1, floori(maxf(a.x, maxf(b.x, c.x)))) + 1):
				var e := ((x - a.x) * (c.y - a.y) - (y - a.y) * (c.x - a.x)) / det
				var f := ((b.x - a.x) * (y - a.y) - (b.y - a.y) * (x - a.x)) / det
				if e >= 0.0 and f >= 0.0 and e + f <= 1.0:
					var z := a.z + (b.z - a.z) * e + (c.z - a.z) * f
					if z > depth[y * dw + x]:
						depth[y * dw + x] = z
	# colours: skin from the face, hair from what stands out above the bare head
	var half := s.duplicate() as Image
	half.shrink_x2()
	var hd := half.get_data()
	var hw := w / 2
	var hh := h / 2
	var skin := []
	var hair := []
	for i in ids.size():
		if g.see[i] > 0.3:
			if g.like[i] > 0.6 and i % 2 == 0:
				skin.append(_feature(g.col[i]))
	var eye := (v.pixel(Vector3(0, 0.055, 0.05)) * kx / 2.0).y
	for y in range(2, mini(int(eye), hh - 2), 2):
		for x in range(2, hw - 2, 2):
			var o := (y * 2 + 1) * w + x * 2 + 1
			if fill_in[o] == 0 or fill_in[o - 6] == 0 or fill_in[o + 6] == 0 or y < 5 or fill_in[o - 8 * w] == 0:
				continue
			if depth[mini(y / 2, dh - 1) * dw + mini(x / 2, dw - 1)] > -INF:
				continue
			hair.append(_feature(_lin8(hd, (y * hw + x) * 3)))
	if skin.size() < 60:
		return {why = "no skin"}
	var rise := hair.size() * pow(4.0 / (v.scale * kx.x), 2.0) / 0.28      # metres the outline lies above the bare head
	if hair.size() < 80 or rise < 0.0015:
		return {why = "no hair", rise = rise}
	var a := _spread_of(skin)
	var b := _spread_of(hair)
	var va: Vector3 = a[1].max(Vector3(0.07, 0.010, 0.010))
	var vb: Vector3 = b[1].max(Vector3(0.12, 0.010, 0.010))
	var gap := 0.0
	for c in 3:
		gap += pow(a[0][c] - b[0][c], 2.0) / (va[c] + vb[c])
	if gap < 1.6:
		return {why = "hair like skin", rise = rise}
	var q0 := Vector3(exp(b[0].x + b[0].y), exp(b[0].x), exp(b[0].x + b[0].z)).max(Vector3.ZERO)
	var against := Vector3(pow(q0.x, 0.4545), pow(q0.y, 0.4545), pow(q0.z, 0.4545))
	if against.distance_to(mid) < 0.16:
		return {why = "hair like background", rise = rise}
	# brightness and direction of the locks
	var lum := PackedFloat32Array()
	lum.resize(w * h)
	for i in w * h:
		lum[i] = log((d[i * 3] * 0.3 + d[i * 3 + 1] * 0.6 + d[i * 3 + 2] * 0.1) / 255.0 + 0.03)
	var ten := PackedFloat32Array()
	ten.resize(w * h * 3)
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var i := y * w + x
			if fill_in[i] == 0 or fill_in[i - 1] == 0 or fill_in[i + 1] == 0 or fill_in[i - w] == 0 or fill_in[i + w] == 0:
				continue
			var gx := (lum[i + 1] - lum[i - 1]) * 2.0 + lum[i + 1 - w] - lum[i - 1 - w] + lum[i + 1 + w] - lum[i - 1 + w]
			var gy := (lum[i + w] - lum[i - w]) * 2.0 + lum[i + w - 1] - lum[i - w - 1] + lum[i + w + 1] - lum[i - w + 1]
			var big := 1.0 / (0.15 + gx * gx + gy * gy)      # one bright hair does not outvote its surroundings
			ten[i * 3] = gx * gx * big
			ten[i * 3 + 1] = gx * gy * big
			ten[i * 3 + 2] = gy * gy * big
	var ti := Image.create_from_data(w, h, false, Image.FORMAT_RGBF, ten.to_byte_array())
	ti.shrink_x2()
	ti.shrink_x2()
	var o := {w = w, h = h, k = kx, full = full.get_data(), depth = depth, dw = dw, dh = dh, half = hd, hw = hw, hh = hh,
		skin = [a[0], va], hair = [b[0], vb], gap = gap, tensor = ti.get_data().to_float32_array()}
	# hair hanging down beside the cheeks, or even beside the neck: 0, 1, 2. Only a picture from the front tells.
	o.long = -1
	if v.outline.is_empty() and absf(v.yaw()) < 30.0:
		o.long = 0
		for low: float in [-0.055, -0.115]:
			var y := clampi(int((v.pixel(Vector3(0, low, 0)) * kx / 4.0).y), 0, dh - 1)
			var x0 := dw
			var x1 := -1
			for x in dw:
				if depth[y * dw + x] > -INF:
					x0 = mini(x0, x)
					x1 = maxi(x1, x)
			var beside := [0, 0]
			for x in dw:
				if (x < x0 or x > x1) and o.full[y * dw + x] > 128 and _chance(o, _lin8(hd, (y * 2 * hw + x * 2) * 3)) > 0.6:
					beside[0 if x < x0 else 1] += 1
			if mini(beside[0], beside[1]) * 4.0 / (v.scale * kx.x) < 0.007:
				break
			o.long += 1
	# brightness of a lock against its wider surroundings, hair only
	var li := PackedFloat32Array()
	li.resize(hw * hh * 3)
	for y in hh:
		for x in hw:
			var i := y * hw + x
			if fill_in[y * 2 * w + x * 2] > 0:
				var p := _chance(o, _lin8(hd, i * 3))
				var q := _feature(_lin8(hd, i * 3)).x
				li[i * 3] = q * p
				li[i * 3 + 1] = p
	var near := Image.create_from_data(hw, hh, false, Image.FORMAT_RGBF, li.to_byte_array())
	near.shrink_x2()
	var wide := near.duplicate() as Image
	wide.resize(maxi(dw / 10, 2), maxi(dh / 10, 2), Image.INTERPOLATE_TRILINEAR)
	wide.resize(dw, dh, Image.INTERPOLATE_CUBIC)
	var n1 := near.get_data().to_float32_array()
	var n2 := wide.get_data().to_float32_array()
	var rel := PackedFloat32Array()
	rel.resize(dw * dh)
	for i in dw * dh:
		if n1[i * 3 + 1] > 0.2 and n2[i * 3 + 1] > 0.05:
			rel[i] = clampf(n1[i * 3] / n1[i * 3 + 1] - n2[i * 3] / n2[i * 3 + 1], -1.4, 1.4)
	o.rel = rel
	return o


static func _chance(o: Dictionary, c: Vector3) -> float:
	var f := _feature(c)
	var a: Array = o.skin
	var b: Array = o.hair
	var s := 0.0
	for k in 3:
		s += pow(f[k] - a[0][k], 2.0) / a[1][k] - pow(f[k] - b[0][k], 2.0) / b[1][k] + log(a[1][k] / b[1][k])
	return 1.0 / (1.0 + exp(clampf(-0.5 * s, -20.0, 20.0)))


static func _four(d: Variant, w: int, h: int, q: Vector2, n: int, c: int) -> float:
	var x := clampf(q.x - 0.5, 0.0, w - 1.001)
	var y := clampf(q.y - 0.5, 0.0, h - 1.001)
	var i := (int(y) * w + int(x)) * n + c
	var fx := x - int(x)
	return lerpf(lerpf(d[i], d[i + n], fx), lerpf(d[i + w * n], d[i + w * n + n], fx), y - int(y))


static func _filled(o: Dictionary, q: Vector2) -> float:
	q *= o.k / 4.0
	if q.x < 0.0 or q.y < 0.0 or q.x >= o.dw or q.y >= o.dh:
		return 1.0      # beyond the picture nobody knows
	return _four(o.full, o.dw, o.dh, q, 1, 0) / 255.0


static func _hair_at(o: Dictionary, q: Vector2) -> float:
	q *= o.k / 2.0
	var x := clampi(int(q.x), 0, o.hw - 1)
	var y := clampi(int(q.y), 0, o.hh - 1)
	var f := clampi(int(q.y * 0.5), 0, o.dh - 1) * int(o.dw) + clampi(int(q.x * 0.5), 0, o.dw - 1)
	if o.full[f] < 60:
		return 0.0
	return _chance(o, _lin8(o.half, (y * int(o.hw) + x) * 3))


static func _depth_at(o: Dictionary, q: Vector2) -> float:
	q *= o.k / 4.0
	return o.depth[clampi(roundi(q.y), 0, o.dh - 1) * int(o.dw) + clampi(roundi(q.x), 0, o.dw - 1)]


static func _tensor_at(o: Dictionary, q: Vector2) -> Vector3:
	q *= o.k / 4.0
	return Vector3(_four(o.tensor, o.dw, o.dh, q, 3, 0), _four(o.tensor, o.dw, o.dh, q, 3, 1), _four(o.tensor, o.dw, o.dh, q, 3, 2))


static func _light_at(o: Dictionary, q: Vector2) -> float:
	return _four(o.rel, o.dw, o.dh, q * o.k / 4.0, 1, 0)


## ---- growing

const STRANDS := 34000
const LOCKS := 1900
const STEPS := 12
const CARDS := 1100
const CARD_STEPS := 10


## The kept map again as numbers.
static func open(m: Dictionary) -> Dictionary:
	var text: String = m.get("map", "")
	if text == "" or int(m.get("n", 0)) != N:
		return {}
	_lock.lock()
	var o: Dictionary = _grown.get(text.hash(), {})
	_lock.unlock()
	if not o.is_empty():
		return o
	var raw := Marshalls.base64_to_raw(text).decompress(N * N * 4, FileAccess.COMPRESSION_DEFLATE)
	if raw.size() != N * N * 4:
		return {}
	var t := table()
	var s := skin_of(t, BodyData.get_one().base)
	var thick := PackedFloat32Array()
	var cover := PackedFloat32Array()
	var light := PackedFloat32Array()
	var run := PackedVector3Array()      # places on the map per metre along the hair; z is not used
	for i in N * N:
		thick.append(raw[i] * THICK)
		cover.append(raw[N * N + i] / 255.0)
		light.append((raw[N * N * 3 + i] - 128.0) / 128.0)
		var th := raw[N * N * 2 + i] / 256.0 * TAU
		var a: Vector3 = s.e[i].normalized()
		var b: Vector3 = s.n[i].cross(a) * signf(s.n[i].cross(a).dot(s.f[i]))
		var d := a * cos(th) + b * sin(th)
		var ee: float = s.e[i].dot(s.e[i])
		var ef: float = s.e[i].dot(s.f[i])
		var ff: float = s.f[i].dot(s.f[i])
		var det := maxf(ee * ff - ef * ef, 1e-14)
		var x: float = d.dot(s.e[i])
		var y: float = d.dot(s.f[i])
		run.append(Vector3((x * ff - y * ef) / det, (y * ee - x * ef) / det, 0))
	o = {curl = float(m.get("curl", 0.0)), thick = thick, cover = cover, light = light, run = run, p = s.p, n = s.n, e = s.e, f = s.f, t = t}
	o.style = _grow(o)
	_lock.lock()
	if _grown.size() > 5:
		_grown.clear()
	_grown[text.hash()] = o
	_lock.unlock()
	return o


## Roots spread evenly over the skin where hair grows: places on the map.
static func _roots(o: Dictionary, n: int, rng: RandomNumberGenerator) -> PackedVector2Array:
	var sum := PackedFloat32Array()
	var all := 0.0
	for i in N * N:
		if o.cover[i] > 0.06:
			all += o.e[i].cross(o.f[i]).length() * smoothstep(0.06, 0.5, o.cover[i])
		sum.append(all)
	var r := PackedVector2Array()
	if all <= 0.0:
		return r
	for k in n:
		var i := mini(sum.bsearch((k + rng.randf()) / n * all), N * N - 1)
		r.append(Vector2(i % N + rng.randf(), i / N + rng.randf()))
	return r


## One hair from its root: rises to its layer, runs along the measured direction and ends before it would lie on bare skin.
static func _walk(o: Dictionary, q: Vector2, long: float, layer: float, wave: float, phase: float, steps: int) -> PackedVector3Array:
	var ds := 0.0022
	var bare := 0.0      # way over skin where nothing grows
	var line := PackedVector3Array([_pick3(o.p, q)])
	var high := 0.0
	var s := 0.0
	while s < long and line.size() < 90:
		var thick := _pick(o.thick, q)
		if s > 0.004 and _pick(o.cover, q) < 0.4:
			bare += ds
			if thick < 0.0022 or bare > (lerpf(0.002, 0.028, layer) if line[-1].z > 0.075 else 0.009) * (0.5 + 0.8 * fposmod(phase * 3.7, 1.0)):
				break
		var want := thick * layer
		var up := clampf((want - high) * 0.16, -0.0009, 0.00200)
		if s < 0.004:
			up = maxf(up, minf(0.0012, want * 0.3))
		high += up
		var v := _pick3(o.run, q)
		var d := Vector2(v.x, v.y)
		var side := cos(s / 0.026 * TAU + phase) * wave * smoothstep(0.004, 0.02, s)
		d = d + d.orthogonal() * side
		q += d * sqrt(maxf(ds * ds - up * up, 1e-8))
		q = q.clamp(Vector2(1, 1), Vector2(N - 2, N - 2))
		line.append(_pick3(o.p, q) + _pick3(o.n, q).normalized() * high)
		s += ds
	var r := PackedVector3Array()
	r.resize(steps)
	for j in steps:
		var x := j / (steps - 1.0) * (line.size() - 1)
		var i := mini(int(x), line.size() - 2)
		r[j] = line[i].lerp(line[i + 1], x - i) if line.size() > 1 else line[0]
	return r


static func _pack(b: PackedByteArray, at: int, p: Vector3) -> void:
	var q := ((p - Vector3(0, 0.66, 0.05)) / 2e-5).clamp(Vector3.ONE * -32767.0, Vector3.ONE * 32767.0)
	b.encode_s16(at, roundi(q.x))
	b.encode_s16(at + 2, roundi(q.y))
	b.encode_s16(at + 4, roundi(q.z))


## All hairs of the head in the form of the drawn styles (see hair.gd).
static func _grow(o: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var t: Dictionary = o.t
	# locks: neighbours lie at nearly the same height and swing together
	var lr := _roots(o, LOCKS, rng)
	if lr.size() < LOCKS:
		return {}
	var nl := lr.size()
	var way := []
	way.resize(nl)
	var rnd := PackedFloat32Array()
	for i in nl * 4:
		rnd.append(rng.randf())
	var long := PackedFloat32Array()
	long.resize(nl)
	var g := WorkerThreadPool.add_group_task(func(i: int) -> void:
		var q := lr[i]
		var thick := _pick(o.thick, q)
		# how light a lock is says how far out it lies
		var rel := clampf(_pick(o.light, q) * 0.8 + (rnd[i * 4] - 0.5) * 0.5, -0.5, 0.5)
		long[i] = clampf(0.005 + 2.0 * thick, 0.006, 0.075) * (0.8 + 0.35 * rnd[i * 4 + 1])
		var ph := sin(q.x * 0.11 + 1.7) * 2.6 + cos(q.y * 0.13) * 2.6 + rnd[i * 4 + 2] * 1.6
		var wave: float = lerpf(0.10, 0.42, smoothstep(0.004, 0.022, thick)) * (0.6 + 0.8 * rnd[i * 4 + 3]) * (1.0 + 2.0 * o.curl)
		way[i] = [_walk(o, q, long[i], 0.86 + 0.34 * rel, wave, ph, STEPS),
			_walk(o, q, long[i] * 0.8, 0.10 + 0.1 * rel, wave, ph + 0.6, STEPS)], nl, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(g)
	# locks near a place
	var cell := 6
	var m := N / cell + 1
	var box := []
	box.resize(m * m)
	for i in m * m:
		box[i] = PackedInt32Array()
	for i in nl:
		box[int(lr[i].y) / cell * m + int(lr[i].x) / cell].append(i)
	var n := STRANDS
	var roots := _roots(o, n, rng)
	# strands of one lock do not follow each other in the list: fewer hairs still cover the whole head
	for i in range(n - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var h := roots[i]
		roots[i] = roots[j]
		roots[j] = h
	var pos := PackedByteArray()
	var hei := PackedByteArray()
	var root := PackedByteArray()
	var lock := PackedByteArray()
	var bald := PackedByteArray()
	var tint := PackedByteArray()
	pos.resize(n * STEPS * 6)
	hei.resize(n * STEPS)
	root.resize(n * 2)
	lock.resize(n * 2)
	bald.resize(n)
	tint.resize(n * STEPS)
	var parts := 16
	var got := []
	got.resize(parts)
	g = WorkerThreadPool.add_group_task(func(part: int) -> void:
		var a := n * part / parts
		var z := n * (part + 1) / parts
		var b1 := PackedByteArray()
		var b2 := PackedByteArray()
		var b3 := PackedByteArray()
		var b4 := PackedByteArray()
		var b5 := PackedByteArray()
		var b6 := PackedByteArray()
		b1.resize((z - a) * STEPS * 6)
		b2.resize((z - a) * STEPS)
		b3.resize((z - a) * 2)
		b4.resize((z - a) * 2)
		b5.resize(z - a)
		b6.resize((z - a) * STEPS)
		var ran := RandomNumberGenerator.new()
		ran.seed = part + 100
		for i in range(a, z):
			var q := roots[i]
			var c := i - a
			var p0 := _pick3(o.p, q)
			var n0 := _pick3(o.n, q).normalized()
			# the nearest locks
			var best := PackedInt32Array([-1, -1, -1])
			var far := PackedFloat32Array([1e9, 1e9, 1e9])
			var cx := int(q.x) / cell
			var cy := int(q.y) / cell
			for y in range(maxi(cy - 1, 0), mini(cy + 1, m - 1) + 1):
				for x in range(maxi(cx - 1, 0), mini(cx + 1, m - 1) + 1):
					for l: int in box[y * m + x]:
						var d := lr[l].distance_squared_to(q)
						if d < far[0]:
							far[2] = far[1]
							best[2] = best[1]
							far[1] = far[0]
							best[1] = best[0]
							far[0] = d
							best[0] = l
						elif d < far[1]:
							far[2] = far[1]
							best[2] = best[1]
							far[1] = d
							best[1] = l
						elif d < far[2]:
							far[2] = d
							best[2] = l
			var l := best[0]
			var stray := ran.randf()
			if stray > 0.72 and best[1] >= 0:
				l = best[1]
			if stray > 0.92 and best[2] >= 0:
				l = best[2]
			var depth := pow(ran.randf(), 0.6)      # 1 = lies on top of its lock
			var pull := ran.randf_range(0.35, 0.88)
			var edge := 1.0 - smoothstep(0.3, 0.95, minf(minf(_pick(o.cover, q + Vector2(3, 0)), _pick(o.cover, q - Vector2(3, 0))), minf(_pick(o.cover, q + Vector2(0, 3)), _pick(o.cover, q - Vector2(0, 3)))))
			depth *= 1.0 - 0.45 * edge * ran.randf()      # the first row lies lower and is of all lengths
			var size := ran.randf_range(lerpf(0.78, 0.66, edge), 1.08)
			var loose := Vector3(ran.randf() - 0.5, ran.randf() - 0.5, ran.randf() - 0.5)
			var free := ran.randf() < 0.012      # a few hairs stand off
			var out := 0.0
			var wave := ran.randf() * TAU
			var up: PackedVector3Array = way[l][0] if l >= 0 else PackedVector3Array()
			var low: PackedVector3Array = way[l][1] if l >= 0 else PackedVector3Array()
			var at := int(q.y) * N + int(q.x)
			for j in STEPS:
				var s := j / (STEPS - 1.0)
				var p := p0
				if l >= 0:
					var x := minf(s * size, 1.0) * (STEPS - 1)
					var k := mini(int(x), STEPS - 2)
					var on := up[k].lerp(up[k + 1], x - k)
					var under := low[k].lerp(low[k + 1], x - k)
					var keep := 1.0 - pull * smoothstep(0.0, 0.8, s)
					p = under.lerp(on, depth) + (p0 - up[0]) * keep
					p += loose * (0.0050 * s + 0.0012 * sin(s * 7.0 + wave) * s)
					if free:
						p += (n0 * 0.35 + loose) * 0.011 * s * s
				_pack(b1, (c * STEPS + j) * 6, p)
				# how deep it lies in the hair, for the shade
				var u := place(p - CENTRE).clamp(Vector2(1, 1), Vector2(N - 2, N - 2))
				var h := (p - _pick3(o.p, u)).dot(_pick3(o.n, u).normalized())
				var thick := maxf(_pick(o.thick, u), 0.004)
				b2[c * STEPS + j] = clampi(roundi(clampf(h / thick, 0.0, 1.1) * 62.0), 0, 255)
				b6[c * STEPS + j] = clampi(roundi(128.0 + _pick(o.light, u) * 127.0), 0, 255)
			var share: Vector3 = t.share[at]
			var w := 0 if share.x >= share.y and share.x >= share.z else (1 if share.y >= share.z else 2)
			b3.encode_u16(c * 2, t.ids[at * 3 + w])
			b4.encode_u16(c * 2, maxi(l, 0))
			b5[c] = clampi(roundi(_pick(o.cover, q) * 255.0), 0, 255)
		got[part] = [b1, b2, b3, b4, b5, b6], parts, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(g)
	pos = PackedByteArray()
	hei = PackedByteArray()
	root = PackedByteArray()
	lock = PackedByteArray()
	bald = PackedByteArray()
	tint = PackedByteArray()
	for r: Array in got:
		pos.append_array(r[0])
		hei.append_array(r[1])
		root.append_array(r[2])
		lock.append_array(r[3])
		bald.append_array(r[4])
		tint.append_array(r[5])
	# broad cards for games: the outer hairs of some locks
	var cp := PackedByteArray()
	var cs := PackedByteArray()
	var cr := PackedByteArray()
	cp.resize(CARDS * CARD_STEPS * 6)
	cs.resize(CARDS * CARD_STEPS * 3)
	cr.resize(CARDS * 2)
	for i in CARDS:
		var l := i * 7 % nl if CARDS <= nl else i % nl
		var line: PackedVector3Array = way[l][0 if i % 4 != 3 else 1]
		var two := PackedVector3Array()
		for j in CARD_STEPS:
			var x := j / (CARD_STEPS - 1.0) * (STEPS - 1)
			var k := mini(int(x), STEPS - 2)
			two.append(line[k].lerp(line[k + 1], x - k))
		var at := int(lr[l].y) * N + int(lr[l].x)
		for j in CARD_STEPS:
			_pack(cp, (i * CARD_STEPS + j) * 6, two[j])
			var u := place(two[j] - CENTRE).clamp(Vector2(1, 1), Vector2(N - 2, N - 2))
			var d := two[mini(j + 1, CARD_STEPS - 1)] - two[maxi(j - 1, 0)]
			var side := d.cross(_pick3(o.n, u)).normalized()
			for x in 3:
				cs.encode_s8((i * CARD_STEPS + j) * 3 + x, roundi(side[x] * 127.0))
		cr.encode_u16(i * 2, t.ids[at * 3])
	return {n = n, k = STEPS, pos = pos, height = hei, root = root, lock = lock, bald = bald, tint = tint, cards = [CARDS, CARD_STEPS, cp, cs, cr]}


## Cover per skin point (0..1), for the dark ground below the hair. wide: with the seam around it, where single hairs hang over.
static func ground(m: Dictionary, n: int, wide := false) -> PackedFloat32Array:
	var o := open(m)
	var r := PackedFloat32Array()
	r.resize(n)
	if not o.is_empty():
		for i: int in o.t.at:
			var q: Vector2 = o.t.at[i]
			r[i] = _pick(o.cover, q)
			for k in 12:
				var c := _pick(o.cover, q + Vector2.from_angle(k * TAU / 12.0) * ((1.2 + k % 3) if wide else 1.3))
				r[i] = maxf(r[i], c) if wide else minf(r[i], c)      # the first hairs stand on light skin
			r[i] = smoothstep(0.02, 0.3, r[i]) if wide else smoothstep(0.4, 0.9, r[i])
	return r

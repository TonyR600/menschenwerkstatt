extends RefCounted
## Bends our head until its 478 marked places lie on the points found in one or more pictures.
## Unknown are the 100 shape weights of the head, and for every picture the direction, place, size, distance and a little expression.
## Solved together by least squares (Gauss-Newton); nothing may stray far from what is usual among people.

const BodyData := preload("body_data.gd")
const Shape := preload("shape.gd")
const TABLE := "res://data/face_points.json"
const LOCAL := ["jawOpen", "mouthSmile_L", "mouthSmile_R", "mouthFrown_L", "mouthFrown_R", "mouthPucker", "mouthRollLower", "mouthRollUpper",
	"eyeBlink_L", "eyeBlink_R", "eyeWide_L", "eyeWide_R", "browInnerUp_L", "browInnerUp_R", "browDown_L", "browDown_R", "browOuterUp_L", "browOuterUp_R",
	"cheekPuff_L", "cheekPuff_R"]
const CAM := 7      ## turn (3), place (2), size, one over distance

## One picture and how it was taken.
class View:
	var points: PackedVector3Array    ## 478, pixels
	var size: Vector2                 ## of the picture
	var focal := 0.0                  ## in pixels if the camera wrote it down, else 0
	var basis := Basis()              ## head -> camera (x right, y up, z towards the camera)
	var shift := Vector2.ZERO         ## metres
	var scale := 1000.0               ## pixels per metre at the middle of the head
	var near := 0.6                   ## 1 / distance in metres
	var face := PackedFloat32Array()  ## weights of LOCAL
	var weight := 1.0
	var error := 0.0                  ## millimetres, typical distance after fitting
	var outline := {}                 ## profile seen from the side: {left: looks to the left, from, xs: edge per row}; points are empty then

	func yaw() -> float:              ## + = we see the left side of the person
		return rad_to_deg(atan2(basis.x.z, basis.z.z))

	func to_camera(p: Vector3) -> Vector3:
		return basis * p

	func pixel(p: Vector3) -> Vector2:      # p relative to the middle of the head
		var c := basis * p
		var k := scale / (1.0 - near * c.z)
		return Vector2(size.x * 0.5 + (c.x + shift.x) * k, size.y * 0.5 - (c.y + shift.y) * k)


static var _table := {}


static func table() -> Dictionary:
	if _table.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
		var o := []
		for t: Array in d.points:
			var c := PackedInt32Array()
			var w := PackedFloat32Array()
			var s := PackedFloat32Array()
			for r: Array in t:
				for k in 3:
					c.append(int(r[k]))
					w.append(r[3 + k])
				s.append(r[6])
			o.append([c, w, s])
		_table = {yaw = d.yaw, points = o}
	return _table


## Places on the head for this direction: 478 x 6 corners with shares, and spread in millimetres.
static func places(yaw: float) -> Array:
	var t := table()
	var y := clampf(yaw, t.yaw[0], t.yaw[-1])
	var i := 0
	while i < t.yaw.size() - 2 and y > t.yaw[i + 1]:
		i += 1
	var f: float = (y - t.yaw[i]) / (t.yaw[i + 1] - t.yaw[i])
	var a: Array = t.points[i]
	var b: Array = t.points[i + 1]
	var c := PackedInt32Array()
	var w := PackedFloat32Array()
	var s := PackedFloat32Array()
	for k in 478:
		var g := f
		if a[2][k] > 50.0:
			g = 1.0
		elif b[2][k] > 50.0:
			g = 0.0
		for j in 3:
			c.append(a[0][k * 3 + j])
			w.append(a[1][k * 3 + j] * (1.0 - g))
		for j in 3:
			c.append(b[0][k * 3 + j])
			w.append(b[1][k * 3 + j] * g)
		s.append(lerpf(a[2][k], b[2][k], g))
	return [c, w, s]


static func surface(n: String) -> Dictionary:
	for s: Dictionary in BodyData.get_one().surfaces:
		if s.name == n:
			return s
	return {}


## Middle of the head: between the eyes and a little behind.
static func middle(p: PackedVector3Array) -> Vector3:
	var h: PackedInt32Array = surface("head").point
	var t: Array = table().points[3]
	var c := Vector3.ZERO
	for m: int in [33, 263]:
		for k in 3:
			c += p[h[t[0][m * 3 + k]]] * t[1][m * 3 + k] * 0.5
	return c + Vector3(0, -0.03, -0.05)


## Fits all pictures at once. recipe gives age, sex and build; its scan weights are replaced. Returns {recipe, error, ...}
static func fit(recipe: RefCounted, views: Array, note := Callable()) -> Dictionary:
	var b := BodyData.get_one()
	var r: RefCounted = recipe.copy()
	r.scan = PackedFloat32Array()
	r.features = {}
	r.details = {}
	r.expression = {}
	r.photo = {}
	var base := Shape.build(r)
	var mid := middle(base)
	var surf: PackedInt32Array = surface("head").point
	var full := PackedVector3Array()
	full.resize(surf.size())
	for i in surf.size():
		full[i] = base[surf[i]] - mid
	# how every shape moves the head surface
	var names := []
	for i in 100:
		names.append("scan/%02d" % i)
	for n: String in LOCAL:
		names.append("expr/" + n)
	var move := []
	move.resize(names.size())
	var g := WorkerThreadPool.add_group_task(func(k: int) -> void:
		var t: Array = b.target(names[k])
		var all := PackedVector3Array()
		all.resize(b.count)
		for i in t[0].size():
			all[t[0][i]] = t[1][i]
		var o := PackedVector3Array()
		o.resize(surf.size())
		for i in surf.size():
			o[i] = all[surf[i]]
		move[k] = o, names.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(g)
	var shape := PackedFloat64Array()
	shape.resize(100)
	for v: View in views:
		v.face.resize(LOCAL.size())
		v.face.fill(0.0)
		if v.outline.is_empty():
			_first(v, full)
	var steps := 11 if views.any(func(v: View) -> bool: return not v.outline.is_empty()) else 9
	var active := views
	views = active.filter(func(v: View) -> bool: return v.outline.is_empty())
	if views.is_empty():
		return {}
	for step in steps:
		if step == 5 and views.size() < active.size():      # the head is roughly right: now the pictures from the side
			var now := _now(full, move, shape)
			for v: View in active:
				if not v.outline.is_empty() and not _first_side(v, now):
					v.weight = 0.0
			views = active.filter(func(v: View) -> bool: return v.weight > 0.0)
		if note.is_valid():
			note.call(float(step) / steps)
		var local := CAM + LOCAL.size()
		var n := 100 + local * views.size()
		var parts := []
		parts.resize(views.size())
		var job := func(k: int) -> void:
			var v: View = views[k]
			parts[k] = _equations(v, full, move, shape, step) if v.outline.is_empty() else _side_equations(v, full, move, shape)
		var t := WorkerThreadPool.add_group_task(job, views.size(), -1, true)
		WorkerThreadPool.wait_for_group_task_completion(t)
		var m := PackedFloat64Array()
		m.resize(n * n)
		var y := PackedFloat64Array()
		y.resize(n)
		for i in 100:      # what is usual among people
			m[i * n + i] += 1.0
			y[i] -= shape[i]
		for k in views.size():
			var v: View = views[k]
			var p: Array = parts[k]
			var w := 100 + local
			var at := PackedInt32Array()
			for i in w:
				at.append(i if i < 100 else i + local * k)
			for i in w:
				var row := at[i] * n
				for j in w:
					m[row + at[j]] += p[0][i * w + j]
				y[at[i]] += p[1][i]
			var o := 100 + local * k
			for i in LOCAL.size():
				var s := 1.0 / pow(0.10, 2.0)
				m[(o + CAM + i) * (n + 1)] += s
				y[o + CAM + i] -= v.face[i] * s
			for i in 3:
				m[(o + i) * (n + 1)] += 1e-3
			m[(o + 3) * (n + 1)] += 1e-3
			m[(o + 4) * (n + 1)] += 1e-3
			m[(o + 5) * (n + 1)] += 1e-3
			# distance: somewhere between one and three metres, or as the camera says
			var want := 0.6
			var sure := 1.0 / pow(0.15, 2.0)
			if v.focal > 0.0:
				want = v.scale / v.focal
				sure = 1.0 / pow(0.03, 2.0)
			m[(o + 6) * (n + 1)] += sure
			y[o + 6] += (want - v.near) * sure
		var x := solve(m, y, n)
		if x.is_empty():
			break
		for i in 100:
			shape[i] = clampf(shape[i] + x[i], -4.0, 4.0)
		for k in views.size():
			var v: View = views[k]
			var o := 100 + local * k
			var d := Vector3(x[o], x[o + 1], x[o + 2])
			if d.length() > 1e-9:
				v.basis = (Basis(d.normalized(), minf(d.length(), 0.5)) * v.basis).orthonormalized()
			v.shift += Vector2(x[o + 3], x[o + 4])
			v.scale *= exp(clampf(x[o + 5], -0.5, 0.5))
			v.near = clampf(v.near + x[o + 6], 0.02, 1.8)
			for i in LOCAL.size():
				v.face[i] = clampf(v.face[i] + x[o + CAM + i], -0.15, 1.0)
	r.scan = PackedFloat32Array(Array(shape))
	return {recipe = r, middle = mid, move = move, full = full, views = views}


static func _now(full: PackedVector3Array, move: Array, shape: PackedFloat64Array) -> PackedVector3Array:
	var p := full.duplicate()
	for q in 100:
		var w := shape[q]
		var m: PackedVector3Array = move[q]
		for i in p.size():
			p[i] += m[i] * w
	return p


## Edge of the head against a plain background, row by row, on the side where the face looks. Empty if the background is not plain.
static func profile(im: Image, left: bool) -> Dictionary:
	var a := im.duplicate() as Image
	a.convert(Image.FORMAT_RGB8)
	var w := a.get_width()
	var h := a.get_height()
	var side := []      # colours along the edge of the picture on the side of the face
	for y in range(2, h - 2, maxi(1, h / 200)):
		side.append(a.get_pixel(2 if left else w - 3, y))
	var by := func(k: int) -> float:
		var l := side.map(func(c: Color) -> float: return c[k])
		l.sort()
		return l[l.size() / 2]
	var back := Color(by.call(0), by.call(1), by.call(2))
	var dist := func(c: Color) -> float: return maxf(absf(c.r - back.r), maxf(absf(c.g - back.g), absf(c.b - back.b)))
	var rough := side.map(dist)
	rough.sort()
	var limit := maxf(rough[int(rough.size() * 0.7)] * 2.5, 0.045)
	if limit > 0.2:
		return {}
	var xs := PackedFloat32Array()
	for y in h:
		var hit := NAN
		var run := 0
		for i in w:
			var x := i if left else w - 1 - i
			var d: float = dist.call(a.get_pixel(x, y))
			if d > limit:
				run += 1
				if run >= 5:
					hit = x - 4 if left else x + 5
					break
			else:
				run = 0
		xs.append(hit)
	# single rows that jump are noise
	var calm := xs.duplicate()
	for y in range(2, h - 2):
		var l := [xs[y - 2], xs[y - 1], xs[y], xs[y + 1], xs[y + 2]].filter(func(x: float) -> bool: return not is_nan(x))
		if l.size() < 3:
			calm[y] = NAN
			continue
		l.sort()
		calm[y] = l[l.size() / 2]
	return {left = left, xs = calm}


## The foremost points of the face from forehead to chin: numbers of head points, one for every two millimetres of height.
static func _front(p: PackedVector3Array, b: Basis, left: bool) -> PackedInt32Array:
	var rows := {}
	var s := -1.0 if left else 1.0
	for i in p.size():
		if absf(p[i].x) > 0.02 or p[i].z < 0.0 or p[i].y > 0.085 or p[i].y < -0.095:
			continue
		var c := b * p[i]
		var k := floori(c.y / 0.002)
		if not rows.has(k) or c.x * s > rows[k][1]:
			rows[k] = [i, c.x * s]
	var o := PackedInt32Array()
	var keys := rows.keys()
	keys.sort()
	for k: int in keys:
		o.append(rows[k][0])
	return o


## Size and place of a profile by trying; true if the line of the face was found.
static func _first_side(v: View, p: PackedVector3Array) -> bool:
	var left: bool = v.outline.left
	var xs: PackedFloat32Array = v.outline.xs
	var best := [INF]
	var turn := Basis(Vector3.UP, deg_to_rad(90.0 if left else -90.0))      # head -> camera
	turn = Basis(Vector3(0, 0, 1) if left else Vector3(0, 0, -1), Vector3.UP, Vector3(-1, 0, 0) if left else Vector3(1, 0, 0))
	for tilt: float in [-12.0, -6.0, 0.0, 6.0, 12.0]:
		var b := Basis(Vector3(0, 0, 1), deg_to_rad(tilt)) * turn
		var f := _front(p, b, left)
		var line := PackedVector2Array()
		for i in f:
			var c := b * p[i]
			line.append(Vector2(c.x, -c.y))
		if line.size() < 40:
			continue
		var s: float = v.scale * 0.6
		while s < v.scale * 1.7:
			var top := int(line[-1].y * s)
			for y0 in range(-top, int(v.size.y - line[0].y * s), maxi(2, int(s * 0.003))):
				var d := PackedFloat32Array()
				for q in range(0, line.size(), 2):
					var y := y0 + int(line[q].y * s)
					if y < 0 or y >= xs.size() or is_nan(xs[y]):
						d.append(1e6)
					else:
						d.append(xs[y] - line[q].x * s)
				var l := d.duplicate()
				l.sort()
				if l[int(l.size() * 0.85)] > 1e5:      # too much of the face would lie outside
					continue
				var m := l[l.size() / 2]
				var e := 0.0
				for x in d:
					e += minf(absf(x - m) / s, 0.012)
				e /= d.size()
				if e < best[0]:
					best = [e, b, s, m, y0]
			s *= 1.03
	if best[0] > 0.006:
		return false
	v.basis = best[1]
	v.scale = best[2]
	v.shift = Vector2(best[3] - v.size.x * 0.5, v.size.y * 0.5 - best[4]) / v.scale
	return true


## Like _equations, but the line of the face has to lie on the edge of the picture.
static func _side_equations(v: View, full: PackedVector3Array, move: Array, shape: PackedFloat64Array) -> Array:
	var w := 100 + CAM + LOCAL.size()
	var m := PackedFloat64Array()
	m.resize(w * w)
	var y := PackedFloat64Array()
	y.resize(w)
	var p := _now(full, move, shape)
	for q in range(100, move.size()):
		if absf(v.face[q - 100]) > 1e-4:
			for i in p.size():
				p[i] += move[q][i] * v.face[q - 100]
	var xs: PackedFloat32Array = v.outline.xs
	var sum := 0.0
	var count := 0
	for i in _front(p, v.basis, v.outline.left):
		var c := v.basis * p[i]
		var k := 1.0 / (1.0 - v.near * c.z)
		var at := v.pixel(p[i])
		var r := int(at.y)
		var step := maxi(2, int(v.scale * 0.0025))
		if r < step or r >= xs.size() - step or is_nan(xs[r]) or is_nan(xs[r - step]) or is_nan(xs[r + step]):
			continue
		# distance across the line, not along the row
		var nor := Vector2(2.0 * step, xs[r + step] - xs[r - step]).normalized()      # x to the right, y up
		var e := (xs[r] - at.x) / v.scale * nor.x
		var mm := absf(e) * 1000.0
		sum += minf(mm, 10.0)
		count += 1
		var f := sqrt(v.weight * 0.35 / (1.0 + mm * mm / 9.0)) * 1000.0 / 1.0
		var row := PackedFloat32Array()
		row.resize(w)
		var ux := c.x + v.shift.x
		var uy := c.y + v.shift.y
		var put := func(d: Vector3) -> float:
			return ((d.x * k + ux * k * k * v.near * d.z) * nor.x + (d.y * k + uy * k * k * v.near * d.z) * nor.y) * f
		for q in move.size():
			row[q if q < 100 else q + CAM] = put.call(v.basis * move[q][i])
		for ax in 3:
			var d := Vector3.ZERO
			d[ax] = 1.0
			row[100 + ax] = put.call(d.cross(c))
		row[103] = k * nor.x * f
		row[104] = k * nor.y * f
		row[105] = (ux * nor.x + uy * nor.y) * k * f
		row[106] = (ux * nor.x + uy * nor.y) * k * k * c.z * f
		for a in w:
			var q := row[a]
			if q == 0.0:
				continue
			y[a] += q * e * f
			for j in range(a, w):
				m[a * w + j] += q * row[j]
	# the turn to the side cannot be seen in the outline
	var off := wrapf(deg_to_rad(v.yaw()) - (PI if v.outline.left else -PI) * 0.5, -PI, PI)
	m[101 * w + 101] += 1.0 / pow(0.05, 2.0)
	y[101] += off / pow(0.05, 2.0)
	m[100 * w + 100] += 1.0 / pow(0.05, 2.0)
	v.error = sum / maxf(count, 1.0)
	for i in w:
		for j in i:
			m[i * w + j] = m[j * w + i]
	return [m, y]


## Direction and place from the points alone, as if seen from far away.
static func _first(v: View, full: PackedVector3Array) -> void:
	var yaw := 0.0
	for turn in 4:
		var t := places(yaw)
		# x and y of the picture as linear function of the place on the head
		var m := PackedFloat64Array()
		m.resize(16)
		var yx := PackedFloat64Array()
		yx.resize(4)
		var yy := yx.duplicate()
		for i in 468:
			var p := Vector3.ZERO
			for k in 6:
				p += full[t[0][i * 6 + k]] * t[1][i * 6 + k]
			var w: float = 1.0 / pow(t[2][i], 2.0)
			var a := [p.x, p.y, p.z, 1.0]
			for j in 4:
				for k in 4:
					m[j * 4 + k] += a[j] * a[k] * w
				yx[j] += a[j] * v.points[i].x * w
				yy[j] -= a[j] * v.points[i].y * w
		var x := solve(m, yx, 4)
		var y := solve(m, yy, 4)
		if x.is_empty() or y.is_empty():
			return
		var rx := Vector3(x[0], x[1], x[2])
		var ry := Vector3(y[0], y[1], y[2])
		v.scale = (rx.length() + ry.length()) * 0.5
		rx = rx.normalized()
		ry = (ry - rx * ry.dot(rx)).normalized()
		var rz := rx.cross(ry)
		v.basis = Basis(Vector3(rx.x, ry.x, rz.x), Vector3(rx.y, ry.y, rz.y), Vector3(rx.z, ry.z, rz.z))
		v.shift = Vector2(x[3] - v.size.x * 0.5, y[3] + v.size.y * 0.5) / v.scale
		yaw = v.yaw()


static func _equations(v: View, full: PackedVector3Array, move: Array, shape: PackedFloat64Array, step: int) -> Array:
	var t := places(v.yaw())
	var w := 100 + CAM + LOCAL.size()
	var a := PackedFloat32Array()
	a.resize(w)
	var m := PackedFloat64Array()
	m.resize(w * w)
	var y := PackedFloat64Array()
	y.resize(w)
	var sum := 0.0
	var count := 0
	var rows_x := []
	var res := PackedFloat32Array()
	for i in 468:
		var spread: float = t[2][i]
		if spread > 50.0:
			continue
		var p := Vector3.ZERO
		var ds := PackedVector3Array()
		for k in 6:
			p += full[t[0][i * 6 + k]] * t[1][i * 6 + k]
		for q in move.size():
			var d := Vector3.ZERO
			for k in 6:
				d += move[q][t[0][i * 6 + k]] * t[1][i * 6 + k]
			ds.append(d)
			p += d * (shape[q] if q < 100 else v.face[q - 100])
		var c := v.basis * p
		var k := 1.0 / (1.0 - v.near * c.z)
		var e := Vector2(v.points[i].x - v.size.x * 0.5, v.size.y * 0.5 - v.points[i].y) / v.scale - Vector2(c.x + v.shift.x, c.y + v.shift.y) * k
		sum += e.length()
		count += 1
		var mm := e.length() * 1000.0 / spread
		var robust := 1.0 if step < 2 else 1.0 / (1.0 + mm * mm / 9.0)
		# neighbouring points err together, so each counts only a little
		var f := sqrt(v.weight * robust * 0.12) * 1000.0 / spread
		for side in 2:
			var row := PackedFloat32Array()
			row.resize(w)
			var u := c.x + v.shift.x if side == 0 else c.y + v.shift.y
			for q in ds.size():
				var d := v.basis * ds[q]
				row[q if q < 100 else q + CAM] = ((d.x if side == 0 else d.y) * k + u * k * k * v.near * d.z) * f
			for ax in 3:
				var d := Vector3.ZERO
				d[ax] = 1.0
				d = d.cross(c)
				row[100 + ax] = ((d.x if side == 0 else d.y) * k + u * k * k * v.near * d.z) * f
			row[103 + side] = k * f
			row[105] = u * k * f
			row[106] = u * k * k * c.z * f
			rows_x.append(row)
			res.append((e.x if side == 0 else e.y) * f)
	v.error = sum / maxf(count, 1.0) * 1000.0
	for r in rows_x.size():
		var row: PackedFloat32Array = rows_x[r]
		var e := res[r]
		for i in w:
			var q := row[i]
			if q == 0.0:
				continue
			y[i] += q * e
			var at := i * w
			for j in range(i, w):
				m[at + j] += q * row[j]
	for i in w:
		for j in i:
			m[i * w + j] = m[j * w + i]
	return [m, y]


## Symmetric positive system by Cholesky; empty if it cannot be solved.
static func solve(m_in: PackedFloat64Array, y: PackedFloat64Array, n: int) -> PackedFloat64Array:
	var m := m_in.duplicate()
	for j in n:
		var rj := j * n
		var d := m[rj + j]
		for k in j:
			d -= m[rj + k] * m[rj + k]
		if d <= 1e-14:
			return PackedFloat64Array()
		d = sqrt(d)
		m[rj + j] = d
		for i in range(j + 1, n):
			var ri := i * n
			var s := m[ri + j]
			for k in j:
				s -= m[ri + k] * m[rj + k]
			m[ri + j] = s / d
	var x := y.duplicate()
	for i in n:
		var s := x[i]
		for k in i:
			s -= m[i * n + k] * x[k]
		x[i] = s / m[i * n + i]
	for i in range(n - 1, -1, -1):
		var s := x[i]
		for k in range(i + 1, n):
			s -= m[k * n + i] * x[k]
		x[i] = s / m[i * n + i]
	return x


## The head surface as it is in one picture (relative to the middle of the head), expression included.
static func posed(o: Dictionary, v: View, with_push := true) -> PackedVector3Array:
	var p: PackedVector3Array = o.full.duplicate()
	for q: int in o.move.size():
		var w: float = o.recipe.scan[q] if q < 100 else v.face[q - 100]
		if absf(w) > 1e-4:
			var m: PackedVector3Array = o.move[q]
			for i in p.size():
				p[i] += m[i] * w
	if with_push and not o.recipe.photo.get("push", []).is_empty():
		var surf: PackedInt32Array = surface("head").point
		var all := PackedVector3Array()
		all.resize(BodyData.get_one().count)
		add_push(all, o.recipe.photo.push)
		for i in p.size():
			p[i] += all[surf[i]]
	return p


## What the shape weights cannot say: small offsets of the 478 places, from the distances that are left over in the pictures.
static func rest(o: Dictionary, views: Array) -> Array:
	var want := PackedVector3Array()
	want.resize(478)
	var skins := []
	var tabs := []
	views = views.filter(func(v: View) -> bool: return v.outline.is_empty())
	for v: View in views:
		skins.append(posed(o, v, false))
		tabs.append(places(v.yaw()))
	for i in 468:
		var m := PackedFloat64Array()
		m.resize(9)
		var y := PackedFloat64Array()
		y.resize(3)
		for k in 3:
			m[k * 4] = 1.0 / pow(0.0035, 2.0)      # rarely more than a few millimetres
		for k in views.size():
			var v: View = views[k]
			var t: Array = tabs[k]
			if t[2][i] > 4.0:
				continue
			var p := Vector3.ZERO
			for j in 6:
				p += skins[k][t[0][i * 6 + j]] * t[1][i * 6 + j]
			var c := v.basis * p
			var s := 1.0 / (1.0 - v.near * c.z)
			var e := Vector2(v.points[i].x - v.size.x * 0.5, v.size.y * 0.5 - v.points[i].y) / v.scale / s - Vector2(c.x + v.shift.x, c.y + v.shift.y)
			var w := v.weight / pow(t[2][i] * 0.0009, 2.0)
			for side in 2:
				var d := Vector3(v.basis.x[side], v.basis.y[side], v.basis.z[side])
				for a in 3:
					y[a] += d[a] * e[side] * w
					for b in 3:
						m[a * 3 + b] += d[a] * d[b] * w
		var x := solve(m, y, 3)
		if not x.is_empty():
			var d := Vector3(x[0], x[1], x[2]).limit_length(0.008)
			want[i] = d * smoothstep(NOISE * 0.6, NOISE * 2.4, d.length())
	# weights that give these offsets again after spreading them over the surface
	var at := marks()
	var push := want.duplicate()
	for turn in 3:
		var got := PackedVector3Array()
		got.resize(478)
		for i in 468:
			var sum := 0.0
			var d := Vector3.ZERO
			for j in 468:
				var g := at[i].distance_squared_to(at[j])
				if g < 0.0007:
					g = exp(-g / (2.0 * REACH * REACH))
					sum += g
					d += push[j] * g
			got[i] = d / maxf(sum, FULL)
		for i in 468:
			push[i] += (want[i] - got[i]) * 0.7
	var out := []
	for i in 468:
		for k in 3:
			out.append(int(round(push[i][k] * 1e5)))      # hundredths of a millimetre
	return out


const REACH := 0.0065
const FULL := 1.2
const NOISE := 0.0018      ## how far the network misses a point; less than that says nothing about the head
static var _marks := PackedVector3Array()
static var _spread := []
static var _lock := Mutex.new()


## The 478 places on the unchanged head.
static func marks() -> PackedVector3Array:
	if _marks.is_empty():
		var b := BodyData.get_one()
		var surf: PackedInt32Array = surface("head").point
		var t: Array = table().points[3]
		var o := PackedVector3Array()
		for i in 478:
			var p := Vector3.ZERO
			for k in 3:
				p += b.base[surf[t[0][i * 3 + k]]] * t[1][i * 3 + k]
			o.append(p)
		_marks = o
	return _marks


## Adds the offsets of the marked places to all points of the head. Eyes, teeth and lashes go along.
static func add_push(p: PackedVector3Array, push: Array) -> void:
	_lock.lock()
	if _spread.is_empty():
		_spread = _make_spread()
	_lock.unlock()
	var off := PackedVector3Array()
	for i in push.size() / 3:
		off.append(Vector3(push[i * 3], push[i * 3 + 1], push[i * 3 + 2]) * 1e-5)
	off.resize(478)
	for s: Array in _spread:
		var ids: PackedInt32Array = s[0]
		var from: PackedInt32Array = s[1]
		var at: PackedInt32Array = s[2]
		var w: PackedFloat32Array = s[3]
		for i in ids.size():
			var d := Vector3.ZERO
			for k in range(from[i], from[i + 1]):
				d += off[at[k]] * w[k]
			p[ids[i]] += d


static func _make_spread() -> Array:
	var b := BodyData.get_one()
	var m := marks()
	var parts := 8
	var stiff := {}      # point -> marks it follows as one piece
	for s: Dictionary in b.surfaces:
		var follow := []
		if s.name in ["mouth", "teeth"]:
			follow = [[61, 291, 0, 17, 13, 14]]
		elif s.name in ["eye", "tear", "eyeshade"]:
			follow = [[362, 263, 386, 374], [33, 133, 159, 145]]      # left of the person, right
		if follow.is_empty() or s.name == "tear" or s.name == "eyeshade":
			continue
		for i: int in s.point:
			stiff[i] = follow[0] if follow.size() == 1 or b.base[i].x > 0.0 else follow[1]
	var out := []
	out.resize(parts)
	var job := func(k: int) -> void:
		var ids := PackedInt32Array()
		var from := PackedInt32Array([0])
		var at := PackedInt32Array()
		var w := PackedFloat32Array()
		for i in range(b.head_count * k / parts, b.head_count * (k + 1) / parts):
			var q: Vector3 = b.base[i]
			var sum := 0.0
			var n := at.size()
			if stiff.has(i):
				for j: int in stiff[i]:
					at.append(j)
					w.append(1.0 / stiff[i].size())
			else:
				for j in 468:
					var g := q.distance_squared_to(m[j])
					if g < 0.0007:
						g = exp(-g / (2.0 * REACH * REACH))
						sum += g
						at.append(j)
						w.append(g)
				for j in range(n, w.size()):
					w[j] /= maxf(sum, FULL)
			if at.size() > n:
				ids.append(i)
				from.append(at.size())
		out[k] = [ids, from, at, w]
	var g := WorkerThreadPool.add_group_task(job, parts, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(g)
	return out

extends RefCounted
## Finds the ear in a picture of a head from the side: a pattern of edge directions is laid on every place around the expected one.
## The pattern (data/ear.json) is an average of many ears and holds no picture. pipeline/ear_pattern.gd makes it.

const PATH := "res://data/ear.json"
const WIDE := 11       ## cells across, each a tenth of the length of the ear
const HIGH := 13
const CELL := 8        ## pixels
const STEP := 4        ## pixels from one place to the next
const EAR := CELL * 10
const LEAST := 0.44    ## score of the weakest ear; places without one stay below

static var _pattern := PackedVector4Array()
static var _lock := Mutex.new()


static func pattern() -> PackedVector4Array:
	_lock.lock()
	if _pattern.is_empty() and FileAccess.file_exists(PATH):
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		for i in range(0, d.cells.size(), 4):
			_pattern.append(Vector4(d.cells[i], d.cells[i + 1], d.cells[i + 2], d.cells[i + 3]) * 0.001)
	_lock.unlock()
	return _pattern


## The part of the picture around the ear in shades of grey, just as fine as needed: {v, w, h, at, scale}.
static func grey(im: Image, at: Vector2, side: float, long: float) -> Dictionary:
	var r := Rect2i(Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side)).intersection(Rect2i(Vector2i.ZERO, im.get_size()))
	if r.size.x < 8 or r.size.y < 8:
		return {}
	var a := im.get_region(r)
	a.convert(Image.FORMAT_L8)
	var k := minf(1.0, EAR * 1.1 / long)
	if k < 1.0:
		a.resize(maxi(4, int(a.get_width() * k)), maxi(4, int(a.get_height() * k)), Image.INTERPOLATE_TRILINEAR if k < 0.5 else Image.INTERPOLATE_BILINEAR)
	var raw := a.get_data()
	var v := PackedFloat32Array()
	v.resize(raw.size())
	for i in raw.size():
		v[i] = sqrt(raw[i] / 255.0)
	return {v = v, w = a.get_width(), h = a.get_height(), at = Vector2(r.position), scale = Vector2(a.get_size()) / Vector2(r.size)}


## Edge directions of a square part of the picture: {v: two Vector4 per place, n: places in a row}. at: middle, long: length of an ear in
## pixels, turn: angle of its axis, cells: size of the part, flip: ear of a head that looks to the right.
static func edges(im: Dictionary, at: Vector2, long: float, turn: float, cells: int, flip: bool) -> Dictionary:
	var n := cells * CELL
	var src: PackedFloat32Array = im.v
	var sw: int = im.w
	var sh: int = im.h
	var ax := Vector2(cos(turn), sin(turn)) * long / EAR
	var ay: Vector2 = Vector2(-ax.y, ax.x) * im.scale
	ax *= im.scale
	var from: Vector2 = (at - im.at) * im.scale - (ax + ay) * (n - 1) * 0.5 - Vector2(0.5, 0.5)
	if flip:
		from += ax * (n - 1)
		ax = -ax
	var g := PackedFloat32Array()
	g.resize(n * n)
	for y in n:
		for x in n:
			var q: Vector2 = from + ax * x + ay * y
			var fx := clampf(q.x, 0.0, sw - 1.001)
			var fy := clampf(q.y, 0.0, sh - 1.001)
			var i := int(fy) * sw + int(fx)
			fx -= int(fx)
			fy -= int(fy)
			g[y * n + x] = (src[i] * (1.0 - fx) + src[i + 1] * fx) * (1.0 - fy) + (src[i + sw] * (1.0 - fx) + src[i + sw + 1] * fx) * fy
	# eight directions without sign: dark hair behind the ear or fair skin make no difference
	var sums := []
	for k in 8:
		var s := PackedFloat32Array()
		s.resize((n + 1) * (n + 1))
		sums.append(s)
	for y in n:
		var row := PackedFloat32Array()
		row.resize(8)
		for x in n:
			if x > 0 and y > 0 and x < n - 1 and y < n - 1:
				var dx := g[y * n + x + 1] - g[y * n + x - 1]
				var dy := g[(y + 1) * n + x] - g[(y - 1) * n + x]
				var m := sqrt(dx * dx + dy * dy)
				if m > 1e-5:
					var a := fposmod(atan2(dy, dx), PI) / PI * 8.0
					var k := int(a) % 8
					var f := a - floorf(a)
					row[k] += m * (1.0 - f)
					row[(k + 1) % 8] += m * f
			for k in 8:
				sums[k][(y + 1) * (n + 1) + x + 1] = sums[k][y * (n + 1) + x + 1] + row[k]
	var w := (n - CELL) / STEP + 1
	var raw := PackedVector4Array()
	raw.resize(w * w * 2)
	var power := PackedFloat32Array()
	power.resize(w * w)
	for y in w:
		for x in w:
			var i := y * STEP * (n + 1) + x * STEP
			var j := i + CELL * (n + 1)
			var h := PackedFloat32Array()
			for k in 8:
				var s: PackedFloat32Array = sums[k]
				h.append(s[j + CELL] - s[j] - s[i + CELL] + s[i])
			raw[(y * w + x) * 2] = Vector4(h[0], h[1], h[2], h[3])
			raw[(y * w + x) * 2 + 1] = Vector4(h[4], h[5], h[6], h[7])
			power[y * w + x] = raw[(y * w + x) * 2].length_squared() + raw[(y * w + x) * 2 + 1].length_squared()
	# measured against the surroundings, so that light and contrast do not matter
	var o := PackedVector4Array()
	o.resize(raw.size())
	for y in w:
		for x in w:
			var s := 0.0
			for dy: int in [-4, -2, 0, 2, 4]:
				for dx: int in [-4, -2, 0, 2, 4]:
					s += power[clampi(y + dy, 0, w - 1) * w + clampi(x + dx, 0, w - 1)]
			var q := 1.0 / sqrt(s / 25.0 + 0.002)
			for k in 2:
				o[(y * w + x) * 2 + k] = (raw[(y * w + x) * 2 + k] * q).min(Vector4.ONE * 0.9)
	return {v = o, n = w}


## The cells of one place, for making the pattern.
static func cells(e: Dictionary, x: int, y: int) -> PackedVector4Array:
	var o := PackedVector4Array()
	for cy in HIGH:
		for cx in WIDE:
			var i: int = ((y + cy * CELL / STEP) * e.n + x + cx * CELL / STEP) * 2
			o.append(e.v[i])
			o.append(e.v[i + 1])
	return o


## top and lobe: expected ends of the ear in pixels; reach: how far it may be away, in lengths of the ear.
## Returns {top, lobe, score}: score 1 would be the pattern itself, below about LEAST it is no ear.
static func find(im: Image, top: Vector2, lobe: Vector2, flip: bool, reach := 0.8, p := pattern()) -> Dictionary:
	if p.is_empty():
		return {score = 0.0}
	var mid := (top + lobe) * 0.5
	var long := (top - lobe).length()
	var axis := (lobe - top).angle() - PI * 0.5
	var jobs := []
	for s: float in [0.8, 0.9, 1.0, 1.12, 1.25, 1.4]:
		for t: float in [-14.0, -7.0, 0.0, 7.0, 14.0]:
			jobs.append([s, deg_to_rad(t)])
	# only what differs from cell to cell counts, not that there are edges at all
	p = p.duplicate()
	var norm := 0.0
	for k in 2:
		var mean := Vector4.ZERO
		for i in range(k, p.size(), 2):
			mean += p[i] * 2.0 / p.size()
		for i in range(k, p.size(), 2):
			p[i] -= mean
			norm += p[i].length_squared()
	var part := grey(im, mid, long * (2.0 * reach + 2.2) * 1.4, long)
	if part.is_empty():
		return {score = 0.0}
	var got := []
	got.resize(jobs.size())
	var t := WorkerThreadPool.add_group_task(func(i: int) -> void:
		got[i] = _try(part, mid, long * jobs[i][0], axis + jobs[i][1], flip, reach / jobs[i][0], p, norm), jobs.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(t)
	var best: Array = got.reduce(func(a: Array, b: Array) -> Array: return a if a[0] > b[0] else b)
	var i := got.find(best)
	# between the sizes and angles that were tried
	var mix := func(a: int, b: int) -> float:
		var l: float = got[a][0]
		var r: float = got[b][0]
		return clampf((r - l) / maxf(2.0 * (2.0 * best[0] - l - r), 1e-6), -0.5, 0.5)
	var ds: float = mix.call(i - 5, i + 5) if i >= 5 and i < jobs.size() - 5 else 0.0
	var dt: float = mix.call(i - 1, i + 1) if i % 5 > 0 and i % 5 < 4 else 0.0
	var l: float = long * jobs[i][0] * (1.0 + 0.11 * ds)
	var a: float = axis + jobs[i][1] + deg_to_rad(7.0) * dt
	var half := Vector2(0, 0.5).rotated(a) * l
	return {top = best[1] - half, lobe = best[1] + half, score = best[0]}


static func _try(im: Dictionary, mid: Vector2, long: float, turn: float, flip: bool, reach: float, p: PackedVector4Array, norm: float) -> Array:
	var side := ceili(HIGH + 2.0 * reach * 10.0) + 1
	var e := edges(im, mid, long, turn, side, flip)
	var v: PackedVector4Array = e.v
	var w: int = e.n
	var nx := w - (WIDE - 1) * CELL / STEP
	var ny := w - (HIGH - 1) * CELL / STEP
	var hit := PackedFloat32Array()
	hit.resize(nx * ny)
	var gap := CELL / STEP
	for y in ny:
		for x in nx:
			var dot := 0.0
			var all := 0.0
			var m0 := Vector4.ZERO
			var m1 := Vector4.ZERO
			var k := 0
			for cy in HIGH:
				var i := ((y + cy * gap) * w + x) * 2
				for cx in WIDE:
					dot += v[i].dot(p[k]) + v[i + 1].dot(p[k + 1])
					all += v[i].length_squared() + v[i + 1].length_squared()
					m0 += v[i]
					m1 += v[i + 1]
					k += 2
					i += gap * 2
			hit[y * nx + x] = dot / sqrt(maxf((all - (m0.length_squared() + m1.length_squared()) / (WIDE * HIGH)) * norm, 1e-9))
	var b := 0
	for i in hit.size():
		if hit[i] > hit[b]:
			b = i
	var bx := b % nx
	var by := b / nx
	var fx := 0.0
	var fy := 0.0
	if bx > 0 and bx < nx - 1:
		fx = (hit[b + 1] - hit[b - 1]) / maxf(2.0 * (2.0 * hit[b] - hit[b - 1] - hit[b + 1]), 1e-6)
	if by > 0 and by < ny - 1:
		fy = (hit[b + nx] - hit[b - nx]) / maxf(2.0 * (2.0 * hit[b] - hit[b - nx] - hit[b + nx]), 1e-6)
	var at := Vector2((bx + clampf(fx, -0.5, 0.5)) * STEP + WIDE * CELL * 0.5, (by + clampf(fy, -0.5, 0.5)) * STEP + HIGH * CELL * 0.5) - Vector2.ONE * side * CELL * 0.5
	if flip:
		at.x = -at.x
	return [hit[b], mid + at.rotated(turn) * long / EAR]

extends RefCounted
## Finds faces and 478 points on each of them in a picture. Runs the two MediaPipe networks (Google, Apache License 2.0)
## from data/face_net.mwd on the processor, so it needs neither a graphics card nor another program.
## Channels lie in groups of four, a Vector4 each.

const PATH := "res://data/face_net.mwd"

static var _nets := {}
static var _lock := Mutex.new()


static func net(n: String) -> Dictionary:
	_lock.lock()
	if _nets.is_empty():
		_load()
	_lock.unlock()
	return _nets[n]


static func _load() -> void:
	var f := FileAccess.get_file_as_bytes(PATH)
	assert(f.size() > 8 and f.slice(0, 4).get_string_from_ascii() == "MWD1", "face_net.mwd is missing or damaged")
	var n := f.decode_u32(4)
	var head: Dictionary = JSON.parse_string(f.slice(8, 8 + n).get_string_from_utf8())
	for k: String in ["finder", "points"]:
		var d: Dictionary = head[k]
		var c := {}
		for i: String in d.const:
			var r: Array = d.const[i]
			var a := 8 + n + int(r[0])
			c[i] = {raw = f.slice(a, a + int(r[1])).decompress(int(r[2]), FileAccess.COMPRESSION_DEFLATE), type = r[3], shape = r[4]}
		var steps := []
		for s: Dictionary in d.steps:
			var q := s.duplicate()
			match s.op:
				"conv", "dwconv":
					var w: Dictionary = c[str(int(s.in[1]))]
					q.shape = w.shape
					q.weight = _pack(w, s.op == "dwconv")
					q.bias = _pack(c[str(int(s.in[2]))], true)
				"prelu":
					q.slope = _pack(c[str(int(s.in[1]))], true)
			steps.append(q)
		_nets[k] = {steps = steps, input = str(int(d.input)), size = int(d.size[1]), output = d.output, shape = d.shape}


## Half precision numbers to groups of four along the last axis, filled up with zeros.
static func _pack(c: Dictionary, _flat: bool) -> PackedVector4Array:
	var last := int(c.shape[-1])
	var n: int = c.raw.size() / 2
	var g := (last + 3) / 4
	var o := PackedVector4Array()
	o.resize(n / last * g)
	var raw: PackedByteArray = c.raw
	var i := 0
	for row in n / last:
		for k in g:
			var v := Vector4.ZERO
			for j in mini(4, last - k * 4):
				v[j] = raw.decode_half(i * 2)
				i += 1
			o[row * g + k] = v
	return o


## Splits rows among the threads; job(from, to) gives back its part of the result.
static func _rows(h: int, job: Callable) -> PackedVector4Array:
	var parts := clampi(OS.get_processor_count() - 1, 1, h)
	if parts == 1:
		return job.call(0, h)
	var got := []
	got.resize(parts)
	var g := WorkerThreadPool.add_group_task(func(k: int) -> void: got[k] = job.call(h * k / parts, h * (k + 1) / parts), parts, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(g)
	var o := PackedVector4Array()
	for a: PackedVector4Array in got:
		o.append_array(a)
	return o


## x: {v, h, w, c}. Gives the outputs back as plain numbers.
static func run(name: String, x: Dictionary) -> Array[PackedFloat32Array]:
	var n := net(name)
	var v := {n.input: x}
	for s: Dictionary in n.steps:
		var a: Dictionary = v[str(int(s.in[0]))]
		var r: Dictionary
		match s.op:
			"conv":
				r = _conv(a, s)
			"dwconv", "maxpool":
				r = _deep(a, s)
			"add":
				var b: PackedVector4Array = v[str(int(s.in[1]))].v
				var p := PackedVector4Array(a.v)
				for i in p.size():
					p[i] += b[i]
				r = {v = p, h = a.h, w = a.w, c = a.c}
			"relu":
				r = {v = _positive(a.v), h = a.h, w = a.w, c = a.c}
			"prelu":
				r = {v = _prelu(a.v, s.slope, (a.c + 3) / 4), h = a.h, w = a.w, c = a.c}
			"pad":      # only more channels, filled with zeros
				r = _wider(a, int(n.shape[str(int(s.out))][3]))
			"reshape", "sigmoid":
				r = a      # the caller knows what to do with the numbers
			"concat":
				r = {list = s.in.map(func(k: float) -> Dictionary: return v[str(int(k))])}
		if s.get("act", 0) == 1.0 and r.has("v"):
			r.v = _positive(r.v)
		v[str(int(s.out))] = r
	var o: Array[PackedFloat32Array] = []
	for k: float in n.output:
		var r: Dictionary = v[str(int(k))]
		var f := PackedFloat32Array()
		for q: Dictionary in r.get("list", [r]):
			f.append_array(_plain(q))
		o.append(f)
	return o


static func _plain(a: Dictionary) -> PackedFloat32Array:
	var o := PackedFloat32Array()
	var g: int = (a.c + 3) / 4
	for i in a.v.size() / g:
		for c: int in a.c:
			o.append(a.v[i * g + c / 4][c % 4])
	return o


static func _positive(a: PackedVector4Array) -> PackedVector4Array:
	var p := PackedVector4Array(a)
	for i in p.size():
		p[i] = p[i].max(Vector4.ZERO)
	return p


static func _prelu(a: PackedVector4Array, slope: PackedVector4Array, g: int) -> PackedVector4Array:
	var p := PackedVector4Array(a)
	for k in g:
		var s := slope[k]
		for i in range(k, p.size(), g):
			var q := p[i]
			p[i] = q.max(Vector4.ZERO) + q.min(Vector4.ZERO) * s
	return p


static func _wider(a: Dictionary, c: int) -> Dictionary:
	var g: int = (a.c + 3) / 4
	var h := (c + 3) / 4
	var p := PackedVector4Array()
	p.resize(a.h * a.w * h)
	for i: int in a.h * a.w:
		for k in g:
			p[i * h + k] = a.v[i * g + k]
	return {v = p, h = a.h, w = a.w, c = c}


static func _edge(n: int, k: int, s: int, valid: bool) -> Vector2i:
	if valid:
		return Vector2i(0, (n - k) / s + 1)
	var o := (n + s - 1) / s
	return Vector2i(maxi((o - 1) * s + k - n, 0) / 2, o)


static func _conv(a: Dictionary, s: Dictionary) -> Dictionary:
	var kh := int(s.shape[1])
	var kw := int(s.shape[2])
	var c := int(s.shape[0])
	var g: int = (a.c + 3) / 4
	var go := (c + 3) / 4
	var st := int(s.stride)
	var ey := _edge(a.h, kh, st, s.valid != 0)
	var ex := _edge(a.w, kw, st, s.valid != 0)
	var v: PackedVector4Array = a.v
	var w: PackedVector4Array = s.weight
	var bias: PackedVector4Array = s.bias
	var aw: int = a.w
	var ah: int = a.h
	var one := kh == 1 and kw == 1 and st == 1
	var per := kh * kw * g      # groups in one filter
	var job := func(from: int, to: int) -> PackedVector4Array:
		var o := PackedVector4Array()
		o.resize((to - from) * ex.y * go)
		var out := 0
		for y in range(from, to):
			for x in ex.y:
				# where the filter reads and which of its weights belong there
				var at := PackedInt32Array()
				var wi := PackedInt32Array()
				if one:
					var i := (y * aw + x) * g
					for k in g:
						at.append(i + k)
						wi.append(k)
				else:
					for dy in kh:
						var yy := y * st + dy - ey.x
						if yy < 0 or yy >= ah:
							continue
						for dx in kw:
							var xx := x * st + dx - ex.x
							if xx < 0 or xx >= aw:
								continue
							for k in g:
								at.append((yy * aw + xx) * g + k)
								wi.append((dy * kw + dx) * g + k)
				var pick := PackedVector4Array()
				for i in at:
					pick.append(v[i])
				var n := pick.size()
				var row := 0
				for q in go:
					var r0 := 0.0
					var r1 := 0.0
					var r2 := 0.0
					var r3 := 0.0
					var m := mini(4, c - q * 4)
					var f1 := row + per
					var f2 := f1 + per
					var f3 := f2 + per
					if m == 4:
						for i in n:
							var p := pick[i]
							var j := wi[i]
							r0 += p.dot(w[row + j])
							r1 += p.dot(w[f1 + j])
							r2 += p.dot(w[f2 + j])
							r3 += p.dot(w[f3 + j])
					else:
						for i in n:
							var p := pick[i]
							var j := wi[i]
							r0 += p.dot(w[row + j])
							if m > 1:
								r1 += p.dot(w[f1 + j])
							if m > 2:
								r2 += p.dot(w[f2 + j])
					row = f3 + per
					o[out] = Vector4(r0, r1, r2, r3) + bias[q]
					out += 1
		return o
	return {v = _rows(ey.y, job), h = ey.y, w = ex.y, c = c}


## One filter for every channel, or the largest value of a window.
static func _deep(a: Dictionary, s: Dictionary) -> Dictionary:
	var pool: bool = s.op == "maxpool"
	var kh := int(s.size if pool else s.shape[1])
	var kw := int(s.size if pool else s.shape[2])
	var g: int = (a.c + 3) / 4
	var st := int(s.stride)
	var ey := _edge(a.h, kh, st, s.valid != 0)
	var ex := _edge(a.w, kw, st, s.valid != 0)
	var v: PackedVector4Array = a.v
	var w: PackedVector4Array = s.get("weight", PackedVector4Array())
	var bias: PackedVector4Array = s.get("bias", PackedVector4Array())
	var aw: int = a.w
	var ah: int = a.h
	var job := func(from: int, to: int) -> PackedVector4Array:
		var o := PackedVector4Array()
		o.resize((to - from) * ex.y * g)
		for y in range(from, to):
			for x in ex.y:
				var out: int = ((y - from) * ex.y + x) * g
				for k in g:
					o[out + k] = Vector4.ONE * -1e9 if pool else bias[k]
				for dy in kh:
					var yy := y * st + dy - ey.x
					if yy < 0 or yy >= ah:
						continue
					for dx in kw:
						var xx := x * st + dx - ex.x
						if xx < 0 or xx >= aw:
							continue
						var i := (yy * aw + xx) * g
						if pool:
							for k in g:
								o[out + k] = o[out + k].max(v[i + k])
						else:
							var j := (dy * kw + dx) * g
							for k in g:
								o[out + k] += v[i + k] * w[j + k]
		return o
	return {v = _rows(ey.y, job), h = ey.y, w = ex.y, c = a.c}


## Cuts a turned square out of the picture. at: middle, side: length, turn: angle; values from lo to 1.
static func cut(im: Image, at: Vector2, side: float, turn: float, n: int, lo := 0.0) -> Dictionary:
	var src := im
	var k := 1.0
	while side * k / n > 2.0 and src.get_width() > 32 and src.get_height() > 32:      # smaller first, so nothing flickers
		src = src.duplicate()
		src.resize(maxi(1, src.get_width() / 2), maxi(1, src.get_height() / 2), Image.INTERPOLATE_BILINEAR)
		k *= 0.5
	if src.get_format() != Image.FORMAT_RGB8:
		src = src.duplicate()
		src.convert(Image.FORMAT_RGB8)
	var d := src.get_data()
	var w := src.get_width()
	var h := src.get_height()
	var ax := Vector2(cos(turn), sin(turn)) * side * k / n
	var ay := Vector2(-ax.y, ax.x)
	var p0 := at * k - (ax + ay) * n * 0.5 + (ax + ay) * 0.5 - Vector2(0.5, 0.5)
	var scale := (1.0 - lo) / 255.0
	var job := func(from: int, to: int) -> PackedVector4Array:
		var o := PackedVector4Array()
		o.resize((to - from) * n)
		var i := 0
		for y in range(from, to):
			var p := p0 + ay * y
			for x in n:
				var fx := floorf(p.x)
				var fy := floorf(p.y)
				var c := Vector3.ZERO
				for q in 4:
					var xx := int(fx) + (q & 1)
					var yy := int(fy) + (q >> 1)
					if xx < 0 or yy < 0 or xx >= w or yy >= h:
						continue
					var g := (p.x - fx if q & 1 else 1.0 - p.x + fx) * (p.y - fy if q >> 1 else 1.0 - p.y + fy)
					var j := (yy * w + xx) * 3
					c += Vector3(d[j], d[j + 1], d[j + 2]) * g
				o[i] = Vector4(c.x * scale + lo, c.y * scale + lo, c.z * scale + lo, 0.0)
				i += 1
				p += ax
		return o
	return {v = _rows(n, job), h = n, w = n, c = 3}


## Faces in one square window: [{box: Rect2, eyes: [Vector2, Vector2], score}] in pixels of the picture.
static func _look(im: Image, at: Vector2, side: float) -> Array:
	var o := run("finder", cut(im, at, side, 0.0, 128, -1.0))
	var found := []
	var i := 0
	for lay: Array in [[16, 2], [8, 6]]:
		for y: int in lay[0]:
			for x: int in lay[0]:
				for k: int in lay[1]:
					var s := 1.0 / (1.0 + exp(-clampf(o[1][i], -50.0, 50.0)))
					if s > 0.5:
						var c := Vector2((x + 0.5) / lay[0], (y + 0.5) / lay[0])
						var q := func(j: int) -> Vector2:
							return at + (c + Vector2(o[0][i * 16 + j], o[0][i * 16 + j + 1]) / 128.0 - Vector2(0.5, 0.5)) * side
						var size := Vector2(o[0][i * 16 + 2], o[0][i * 16 + 3]) / 128.0 * side
						found.append({box = Rect2(q.call(0) - size * 0.5, size), eyes = [q.call(4), q.call(6)], nose = q.call(8), score = s})
					i += 1
	return found


## All faces of a picture, the best first. Looks at the whole picture and at smaller parts of it (sheets with several heads).
static func find(im: Image) -> Array:
	var w := float(im.get_width())
	var h := float(im.get_height())
	var all := []
	var s := maxf(w, h)
	all.append_array(_look(im, Vector2(w, h) * 0.5, s))
	for f: Dictionary in all:      # large enough: smaller windows would only find the same
		if f.box.size.x > s * 0.13:
			return _best(all)
	var small := minf(w, h)
	for k: float in [1.0, 0.6]:
		var side := small * k
		if side >= s * 0.95:
			continue
		var nx := ceili((w - side) / (side * 0.5)) + 1
		var ny := ceili((h - side) / (side * 0.5)) + 1
		for y in ny:
			for x in nx:
				all.append_array(_look(im, Vector2(side * 0.5 + (w - side) * x / maxf(nx - 1, 1), side * 0.5 + (h - side) * y / maxf(ny - 1, 1)), side))
	return _best(all)


static func _best(all: Array) -> Array:
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score)
	var out := []
	for f: Dictionary in all:
		var fresh := true
		for q: Dictionary in out:
			var i: float = q.box.intersection(f.box).get_area()
			if i > 0.25 * minf(q.box.get_area(), f.box.get_area()):
				fresh = false
		if fresh:
			out.append(f)
	return out


## 478 points of a face: {points: PackedVector3Array in pixels (z towards the back, same scale), score}. face comes from find().
static func points(im: Image, face: Dictionary) -> Dictionary:
	var at: Vector2 = face.box.get_center()
	var side: float = maxf(face.box.size.x, face.box.size.y) * 1.5
	var turn: float = (face.eyes[1] - face.eyes[0]).angle()
	var p := PackedVector3Array()
	var score := 0.0
	for pass_ in 3:      # every pass cuts better around the face
		var o := run("points", cut(im, at, side, turn, 256))
		p.resize(478)
		score = 0.0
		for f in o:
			if f.size() == 1434:
				var ax := Vector2(cos(turn), sin(turn)) * side / 256.0
				var ay := Vector2(-ax.y, ax.x)
				for i in 478:
					var q := at + ax * (f[i * 3] - 128.0) + ay * (f[i * 3 + 1] - 128.0)
					p[i] = Vector3(q.x, q.y, f[i * 3 + 2] * side / 256.0)
		score = 1.0 / (1.0 + exp(-o[1][0]))
		var e := Vector2(p[263].x - p[33].x, p[263].y - p[33].y)
		if e.length() > side * 0.08:      # from the side both eyes lie behind each other
			turn = e.angle()
		var ux := Vector2(cos(turn), sin(turn))
		var uy := Vector2(-ux.y, ux.x)
		var lo := Vector2(INF, INF)
		var hi := -lo
		for i in 468:
			var q := Vector2(p[i].x, p[i].y)
			var r := Vector2(q.dot(ux), q.dot(uy))
			lo = lo.min(r)
			hi = hi.max(r)
		var m := (lo + hi) * 0.5
		at = ux * m.x + uy * m.y
		side = maxf(hi.x - lo.x, hi.y - lo.y) * 1.5
	return {points = p, score = score, turn = turn, at = at, side = side}

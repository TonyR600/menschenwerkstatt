extends RefCounted
## Hair of a person: strands for close views, cards for games, brows, beard. The strands were grown on the base head;
## here they are carried over to the shape of the person, thinned, shortened and coloured.

const BodyData := preload("body_data.gd")
const Look := preload("look.gd")
const HairMap := preload("hair_map.gd")
const PATH := "res://data/hair.mwd"

static var _head: Dictionary
static var _file: PackedByteArray
static var _start := 0
static var _cache := {}


static func open() -> Dictionary:
	if _head.is_empty():
		_file = FileAccess.get_file_as_bytes(PATH)
		var n := _file.decode_u32(4)
		_head = JSON.parse_string(_file.slice(8, 8 + n).get_string_from_utf8())
		_start = 8 + n
	return _head


static func styles() -> PackedStringArray:
	return PackedStringArray(open().styles.keys())


## The style of a person: drawn, or grown from the pictures of the person. Empty when the head is bald.
static func style_of(r: RefCounted) -> Dictionary:
	if r.hair.style == "photo":
		return HairMap.open(r.photo.get("hair", {})).get("style", {})
	return open().styles.get(r.hair.style, {})


static func _block(r: Variant) -> PackedByteArray:
	if r is PackedByteArray:
		return r
	if not _cache.has(r[0]):
		var a := _start + int(r[0])
		_cache[r[0]] = _file.slice(a, a + int(r[1])).decompress(int(r[2]), FileAccess.COMPRESSION_DEFLATE)
	return _cache[r[0]]


## Shape change of the person against the base head on a coarse lattice.
static func _lattice(points: PackedVector3Array) -> Dictionary:
	var l: Dictionary = open().lattice
	var b := BodyData.get_one()
	var ids := _block(l.ids)
	var w := _block(l.w)
	var n := ids.size() / 16
	var d := PackedVector3Array()
	d.resize(n)
	for i in n:
		var s := Vector3.ZERO
		for k in 8:
			var o := (i * 8 + k) * 2
			var j := ids.decode_u16(o)
			s += (points[j] - b.base[j]) * (w.decode_u16(o) / 65535.0)
		d[i] = s
	return {d = d, lo = Vector3(l.lo[0], l.lo[1], l.lo[2]), cell = float(l.cell), dim = Vector3i(int(l.dim[0]), int(l.dim[1]), int(l.dim[2]))}


static func _look_up(l: Dictionary, p: Vector3) -> Vector3:
	var q: Vector3 = (p - l.lo) / l.cell
	var dim: Vector3i = l.dim
	var i := Vector3i(clampi(int(q.x), 0, dim.x - 2), clampi(int(q.y), 0, dim.y - 2), clampi(int(q.z), 0, dim.z - 2))
	var f := (q - Vector3(i)).clampf(0.0, 1.0)
	var d: PackedVector3Array = l.d
	var a := (i.x * dim.y + i.y) * dim.z + i.z
	var yz := dim.z
	var xz := dim.y * dim.z
	return d[a].lerp(d[a + 1], f.z).lerp(d[a + yz].lerp(d[a + yz + 1], f.z), f.y).lerp(
		d[a + xz].lerp(d[a + xz + 1], f.z).lerp(d[a + xz + yz].lerp(d[a + xz + yz + 1], f.z), f.y), f.x)


## Fig = figure.gd node. Returns arrays for one surface, or [] when the head is bald.
static func strands(fig: Node3D, density := 1.0) -> Array:
	var h: Dictionary = fig.recipe.hair
	var st := style_of(fig.recipe)
	if st.is_empty():
		return []
	open()
	var k0 := int(st.k)
	# curls are drawn as round lines, not as kinks
	var fine_steps := 2 if h.style in ["curls", "afro", "short_afro"] and density > 0.5 else 1
	var k := (k0 - 1) * fine_steps + 1
	var n := int(st.n * clampf(h.density * density, 0.0, 1.0))
	var pos := _block(st.pos)
	var hei := _block(st.height)
	var root := _block(st.root)
	var lock := _block(st.lock)
	var bald := _block(st.bald)
	var tint: PackedByteArray = st.get("tint", PackedByteArray())
	var lat := _lattice(fig.points)
	var b := BodyData.get_one()
	var step: float = _head.step
	var org := Vector3(_head.origin[0], _head.origin[1], _head.origin[2])
	var recede: float = recession(fig.recipe)
	var stand := scalp()
	var cut: float = clampf(h.length, 0.15, 1.0)
	var width = 0.00016 * sqrt(28000.0 / maxf(n, 3000.0)) * h.get("thick", 1.0)
	if k <= 3:
		width *= 0.8
	# Close by every grown strand gets neighbours: finer hair, no gaps, loose ends instead of ropes.
	var copies := 1 if density < 0.9 else (6 if k0 <= 8 else (3 if k0 <= 9 else 2))
	width *= [1.0, 1.0, 0.74, 0.60, 0.52, 0.47, 0.42][copies]
	var apart := 0.0045 if k0 >= 14 and fine_steps == 1 else (0.0026 if k0 <= 8 else 0.0018)
	var fnor: PackedVector3Array = fig.normals
	var parts := 16
	var res := []
	res.resize(parts)
	var fpts: PackedVector3Array = fig.points
	var job := func(t: int) -> void:
		var a := n * t / parts
		var z := n * (t + 1) / parts
		var v := PackedVector3Array()
		var nn := PackedVector3Array()
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		var c := PackedColorArray()
		var ix := PackedInt32Array()
		var m := (z - a) * copies * k * 2
		v.resize(m)
		nn.resize(m)
		uv.resize(m)
		uv2.resize(m)
		c.resize(m)
		ix.resize((z - a) * copies * (k - 1) * 6)
		var o := 0
		var q := 0
		var line := PackedVector3Array()
		line.resize(k)
		for ic in range(a * copies, z * copies):
			var i := ic / copies
			var cp := ic % copies
			var rnd := fposmod(i * 0.6180339 + cp * 0.37, 1.0)
			var over := bald[i] / 255.0 - recede
			var rare := fposmod(ic * 0.7548777, 1.0)
			if over < (rare * rare - 0.25) * 0.42:      # thins out towards the edge
				continue
			var near_edge := clampf(over / 0.3 + 0.35, 0.0, 1.0)
			var own := cut * lerpf(0.45, 1.0, near_edge) * (1.0 - 0.22 * fposmod(ic * 0.3819661, 1.0) * (1.0 if cp > 0 else 0.3))
			var ri := root.decode_u16(i * 2)
			# single thin hairs along the hairline
			var fine := (lerpf(0.42, 1.0, minf(stand[ri] / 200.0, 1.0)) if tint.is_empty() else 1.0) * lerpf(0.45, 1.0, near_edge)
			var fix: Vector3 = fpts[ri] - b.base[ri]
			var e := i * k0 * 6
			var p0 := Vector3(pos.decode_s16(e), pos.decode_s16(e + 2), pos.decode_s16(e + 4)) * step + org
			fix -= _look_up(lat, p0)
			var aside := Vector3.ZERO
			if cp > 0:
				aside = Vector3(fposmod(ic * 0.7548777, 1.0) - 0.5, fposmod(ic * 0.5698403, 1.0) - 0.5, fposmod(ic * 0.4502, 1.0) - 0.5) * 2.0
				aside -= fnor[ri] * aside.dot(fnor[ri])
			for j in k:
				var s := j * own / fine_steps
				var j0 := mini(int(s), k0 - 1)
				var fr := s - j0
				var g := e + j0 * 6
				var p := Vector3(pos.decode_s16(g), pos.decode_s16(g + 2), pos.decode_s16(g + 4))
				if fr > 0.0 and j0 < k0 - 1:
					var p2 := Vector3(pos.decode_s16(g + 6), pos.decode_s16(g + 8), pos.decode_s16(g + 10))
					if fine_steps > 1:
						var b1 := e + maxi(j0 - 1, 0) * 6
						var b2 := e + mini(j0 + 2, k0 - 1) * 6
						p = p.cubic_interpolate(p2, Vector3(pos.decode_s16(b1), pos.decode_s16(b1 + 2), pos.decode_s16(b1 + 4)), Vector3(pos.decode_s16(b2), pos.decode_s16(b2 + 2), pos.decode_s16(b2 + 4)), fr)
					else:
						p = p.lerp(p2, fr)
				p = p * step + org
				line[j] = p + _look_up(lat, p) + fix * clampf(1.0 - p.distance_to(p0) / 0.04, 0.0, 1.0) + aside * ((0.0014 if copies > 3 else 0.0009) + apart * s / k0)
			var lr := fposmod(lock.decode_u16(i * 2) * 0.7548777, 1.0)
			for j in k:
				var dir := (line[mini(j + 1, k - 1)] - line[maxi(j - 1, 0)]).normalized()
				var s := j / float(k - 1)
				var jt := i * k0 + mini(int(j * own / fine_steps), k0 - 1)
				var co := Color(minf(hei[jt] / 72.0, 1.0), rnd, lr, 1.0 if tint.is_empty() else tint[jt] / 255.0)
				for side in 2:
					v[o] = line[j]
					nn[o] = dir
					uv[o] = Vector2(side, s)
					uv2[o] = Vector2(width * fine * (0.8 + 0.4 * rnd) * (1.0 - 0.7 * smoothstep(0.55, 1.0, s)), rnd)
					c[o] = co
					o += 1
				if j > 0:
					ix[q] = o - 4
					ix[q + 1] = o - 3
					ix[q + 2] = o - 2
					ix[q + 3] = o - 3
					ix[q + 4] = o - 1
					ix[q + 5] = o - 2
					q += 6
		if o < m:
			for arr: Variant in [v, nn, uv, uv2, c]:
				arr.resize(o)
			ix.resize(q)
		res[t] = [v, nn, uv, uv2, c, ix]
	var gt := WorkerThreadPool.add_group_task(job, parts, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(gt)
	return _join(res, fig, k0 > 12 and not (h.style in ["afro", "curls", "bun"]))


static func _join(res: Array, fig: Node3D, long: bool) -> Array:
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	for r: Array in res:
		var base := v.size()
		v.append_array(r[0])
		nn.append_array(r[1])
		uv.append_array(r[2])
		uv2.append_array(r[3])
		c.append_array(r[4])
		var p: PackedInt32Array = r[5]
		for i in p.size():
			p[i] += base
		ix.append_array(p)
	if v.is_empty():
		return []
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nn
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = ix
	var w := hang(fig, v, long)
	a[Mesh.ARRAY_BONES] = w[0]
	a[Mesh.ARRAY_WEIGHTS] = w[1]
	return a


## Hair hangs on the head; long hair passes over to neck and chest further down.
static func hang(fig: Node3D, v: PackedVector3Array, long: bool) -> Array:
	var names: PackedStringArray = BodyData.get_one().bones
	var bones := PackedInt32Array([names.find("Head"), names.find("Neck"), names.find("UpperChest"), 0])
	var we := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
	while bones.size() < v.size() * 4:
		bones.append_array(bones)
	bones.resize(v.size() * 4)
	while we.size() < v.size() * 4:
		we.append_array(we)
	we.resize(v.size() * 4)
	if long:
		var top: float = fig.joints.Head.y - 0.01
		var low: float = fig.joints.UpperArm.y if fig.joints.has("UpperArm") else fig.joints.LeftUpperArm.y
		var mid := lerpf(top, low, 0.45)
		for i in v.size():
			var y := v[i].y
			if y < top:
				var o := i * 4
				var s := clampf((top - y) / (top - mid), 0.0, 1.0)
				var t := clampf((mid - y) / (mid - low + 0.03), 0.0, 1.0)
				we[o] = 1.0 - s
				we[o + 1] = s * (1.0 - t)
				we[o + 2] = s * t
	return [bones, we]


## Brows and beard. Every strand point keeps its place on the skin; returns arrays plus the binding for expressions.
static func face_hair(fig: Node3D, part: String) -> Array:
	var h: Dictionary = fig.recipe.hair
	open()
	var keys := []
	var amount := 1.0
	if part == "brow":
		keys = brow_sets(fig.recipe)
		amount = clampf(h.brows, 0.0, 1.0)
	else:
		return _beard(fig)
	if amount <= 0.0:
		return []
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	var bid := PackedInt32Array()
	var bwt := PackedFloat32Array()
	var step: float = _head.step
	var pts: PackedVector3Array = fig.points
	var scale: float = (fig.joints.LeftEye - fig.joints.RightEye).length() / 0.0647
	for key: String in keys:
		var f: Dictionary = _head.face[key]
		var k := int(f.k)
		var n := int(f.n * lerpf(0.25, 1.0, amount))
		var ids := _block(f.ids)
		var wt := _block(f.w)
		var off := _block(f.off)
		var line := PackedVector3Array()
		line.resize(k)
		for i in n:
			var rnd := fposmod(i * 0.6180339, 1.0)
			var id := [0, 0, 0]
			var we := [0.0, 0.0, 0.0]
			var first := v.size()
			for j in k:
				var e := i * k + j
				var root := Vector3.ZERO
				for x in 3:
					id[x] = ids.decode_u16((e * 3 + x) * 2)
					we[x] = wt.decode_u16((e * 3 + x) * 2) / 65535.0
					root += pts[id[x]] * we[x]
				var oj = (i * k + j) * 6
				var p := Vector3(off.decode_s16(oj), off.decode_s16(oj + 2), off.decode_s16(oj + 4)) * step * scale
				line[j] = root + p
				for side in 2:
					for x in 3:
						bid.append(id[x])
						bwt.append(we[x])
			for j in k:
				var dir := (line[mini(j + 1, k - 1)] - line[maxi(j - 1, 0)]).normalized()
				for side in 2:
					v.append(line[j])
					nn.append(dir)
					uv.append(Vector2(side, j / float(k - 1)))
					uv2.append(Vector2(0.000048 * (0.8 + 0.5 * rnd) * (1.0 - 0.75 * j / float(k - 1)), rnd))
					c.append(Color(0.75, rnd, rnd, 1.0))
				if j > 0:
					var o := first + j * 2 - 2
					ix.append_array(PackedInt32Array([o, o + 1, o + 2, o + 1, o + 3, o + 2]))
	if v.is_empty():
		return []
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nn
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = ix
	var w := hang(fig, v, false)
	a[Mesh.ARRAY_BONES] = w[0]
	a[Mesh.ARRAY_WEIGHTS] = w[1]
	return [a, bid, bwt]


static var _skin_points := PackedInt32Array()
static var _skin_place := {}
static var _skin_moves := {}


## Skin points the beard grows on, in the order of the texture that moves it.
static func beard_points() -> PackedInt32Array:
	if _skin_points.is_empty():
		var ids := _block(open().face.beard.ids)
		var got := PackedInt32Array()
		for i in ids.size() / 2:
			var q := ids.decode_u16(i * 2)
			if not _skin_place.has(q):
				_skin_place[q] = got.size()
				got.append(q)
		_skin_points = got
	return _skin_points


## Where the skin below the beard goes under these expressions: points in a picture 128 wide.
static func beard_moves(e: Dictionary) -> Image:
	var n := beard_points().size()
	var o := PackedVector3Array()
	o.resize(128 * ceili(n / 128.0))
	for name: String in e:
		var f := clampf(e[name], -0.3, 1.2)
		if absf(f) < 0.002:
			continue
		if not _skin_moves.has(name):
			var at := PackedInt32Array()
			var by := PackedVector3Array()
			var t: Array = BodyData.get_one().target("expr/" + name)
			for i in t[0].size():
				if _skin_place.has(t[0][i]):
					at.append(_skin_place[t[0][i]])
					by.append(t[1][i])
			_skin_moves[name] = [at, by]
		var at: PackedInt32Array = _skin_moves[name][0]
		var by: PackedVector3Array = _skin_moves[name][1]
		for i in at.size():
			o[at[i]] += by[i] * f
	return Image.create_from_data(128, o.size() / 128, false, Image.FORMAT_RGBF, o.to_byte_array())


static func _beard(fig: Node3D) -> Array:
	var h: Dictionary = fig.recipe.hair
	var zones: int = {"": 0, "none": 0, "moustache": 1, "goatee": 3, "chin": 2, "full": 7, "stubble": 7, "sides": 4}.get(h.beard, 0)
	var length := clampf(h.beard_length, 0.05, 1.0)
	var amount := clampf(h.get("beard_density", 0.9), 0.0, 1.0)
	if zones == 0 or amount <= 0.0:
		return []
	var step: float = _head.step
	var pts: PackedVector3Array = fig.points
	var scale: float = (fig.joints.LeftEye - fig.joints.RightEye).length() / 0.0647
	var f: Dictionary = _head.face.beard
	var k := int(f.k)
	var ids := _block(f.ids)
	var wt := _block(f.w)
	var off := _block(f.off)
	var zone := _block(f.zone)
	beard_points()
	var use := PackedInt32Array()
	for i in int(f.n * amount):
		if zones & (1 << zone[i]):
			use.append(i)
	var m := use.size() * k * 2
	if m == 0:
		return []
	var parts := 12
	var res := []
	res.resize(parts)
	var job := func(part: int) -> void:
		var a0 := use.size() * part / parts
		var a1 := use.size() * (part + 1) / parts
		var c := (a1 - a0) * k * 2
		var v := PackedVector3Array()
		var nn := PackedVector3Array()
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		var co := PackedColorArray()
		var ix := PackedInt32Array()
		var cu := PackedFloat32Array()
		var bid := PackedInt32Array()
		var bwt := PackedFloat32Array()
		for q: Variant in [v, nn, uv, uv2, co]:
			q.resize(c)
		cu.resize(c * 4)
		bid.resize(c * 3)
		bwt.resize(c * 3)
		ix.resize((a1 - a0) * (k - 1) * 6)
		var o := 0
		var x := 0
		var line := PackedVector3Array()
		line.resize(k)
		for u in range(a0, a1):
			var i := use[u]
			var ra := fposmod(i * 0.6180339, 1.0)
			var rb := fposmod(i * 0.7548777, 1.0)
			var rc := fposmod(i * 0.5698403, 1.0)
			var tilt := Vector3(rb - 0.5, rc - 0.5, ra - 0.5) * 0.45
			var own := length * lerpf(0.5, 1.05, rc)
			var i0 := ids.decode_u16(i * 6)
			var i1 := ids.decode_u16(i * 6 + 2)
			var i2 := ids.decode_u16(i * 6 + 4)
			var w0 := wt.decode_u16(i * 6) / 65535.0
			var w1 := wt.decode_u16(i * 6 + 2) / 65535.0
			var w2 := 1.0 - w0 - w1
			var root := pts[i0] * w0 + pts[i1] * w1 + pts[i2] * w2
			var both := floorf(w0 * 1023.0) * 1024.0 + floorf(maxf(w1, 0.0) * 1023.0)
			var p0: float = _skin_place[i0]
			var p1: float = _skin_place[i1]
			var p2: float = _skin_place[i2]
			for j in k:       # shorter beard: walk only part of the strand
				var s := minf(j * own, k - 1.001)
				var j0 := mini(int(s), k - 2)
				var g := (i * k + j0) * 6
				var p := Vector3(off.decode_s16(g), off.decode_s16(g + 2), off.decode_s16(g + 4)).lerp(
					Vector3(off.decode_s16(g + 6), off.decode_s16(g + 8), off.decode_s16(g + 10)), s - j0) * step * scale
				line[j] = root + p + tilt * p.length()
			for j in k:
				var dir := (line[mini(j + 1, k - 1)] - line[maxi(j - 1, 0)]).normalized()
				var s := j / float(k - 1)
				for side in 2:
					v[o] = line[j]
					nn[o] = dir
					uv[o] = Vector2(side, s)
					uv2[o] = Vector2(0.000055 * (0.75 + 0.5 * ra) * (1.0 - 0.75 * s), ra)
					co[o] = Color(0.75, ra, ra, 1.0)
					cu[o * 4] = p0
					cu[o * 4 + 1] = p1
					cu[o * 4 + 2] = p2
					cu[o * 4 + 3] = both
					bid[o * 3] = i0
					bid[o * 3 + 1] = i1
					bid[o * 3 + 2] = i2
					bwt[o * 3] = w0
					bwt[o * 3 + 1] = w1
					bwt[o * 3 + 2] = w2
					o += 1
				if j > 0:
					ix[x] = o - 4
					ix[x + 1] = o - 3
					ix[x + 2] = o - 2
					ix[x + 3] = o - 3
					ix[x + 4] = o - 1
					ix[x + 5] = o - 2
					x += 6
		res[part] = [v, nn, uv, uv2, co, ix, cu, bid, bwt]
	var gt := WorkerThreadPool.add_group_task(job, parts, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(gt)
	var a := _join(res, fig, false)
	var cu := PackedFloat32Array()
	var bid := PackedInt32Array()
	var bwt := PackedFloat32Array()
	for r: Array in res:
		cu.append_array(r[6])
		bid.append_array(r[7])
		bwt.append_array(r[8])
	a[Mesh.ARRAY_CUSTOM0] = cu
	return [a, bid, bwt]


## Short hair for games: the skin below it several times over, a little higher each time, with a picture full of small dots.
## Colour alpha says how many hairs still reach that layer.
const FUZZ := {photo = 0.0045, buzz = 0.0042, crop = 0.0075, short_afro = 0.0095, side = 0.0045, back = 0.0045, messy = 0.006, curls = 0.007, afro = 0.008}

## Frizzy hair is all layers up to its real height, locks would look like splinters.
const FRIZZ := ["afro", "short_afro"]

static func fuzz(fig: Node3D, layers: int) -> Array:
	var h: Dictionary = fig.recipe.hair
	var tall: float = FUZZ.get(h.style, 0.0025) * clampf(h.length, 0.4, 1.3)
	var recede := recession(fig.recipe)
	var keep := hold()
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var bi := PackedInt32Array()
	var bw := PackedFloat32Array()
	var ix := PackedInt32Array()
	var deep := _depth(fig) if h.style in FRIZZ else {}
	for part: String in ["head", "body"]:
		var src: Dictionary = fig._surf[part]
		var a: Array = fig._arrays(part)
		var idx: PackedInt32Array = src.lods[mini(1, src.lods.size() - 1)] if part == "body" else src.lods[0]
		var t := PackedInt32Array()
		var tv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var tn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var tu: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var tc: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var space := 0.0
		var flat := 0.0
		for i in range(0, idx.size(), 3):
			var x := idx[i]
			var y := idx[i + 1]
			var z := idx[i + 2]
			if maxf(tc[x].g, maxf(tc[y].g, tc[z].g)) < 0.25:
				continue
			t.append_array(PackedInt32Array([x, y, z]))
			space += tv[x].distance_to(tv[y])
			flat += tu[x].distance_to(tu[y])
		if t.is_empty():
			continue
		var tile := space / flat / (0.034 if h.style in FRIZZ else 0.026)
		var high := {}
		if not deep.is_empty():
			for i in t:
				high[i] = deep.get(src.point[i], 0.0)
		var per: int = a[Mesh.ARRAY_BONES].size() / tv.size()
		for l in layers:
			var s := (l + 1.0) / layers
			var to := {}
			for i in t:
				if not to.has(i):
					to[i] = v.size()
					var g := smoothstep(0.15, 0.9, tc[i].g)
					if recede > 0.0:
						g *= smoothstep(recede - 0.12, recede + 0.12, keep[src.point[i]] / 255.0)
					v.append(tv[i] + tn[i] * (maxf(tall, high.get(i, 0.0)) * s * (0.35 + 0.65 * g)))
					nn.append(tn[i])
					uv.append(tu[i] * tile + (Vector2(0.37, 0.23) * l if high.size() > 0 else Vector2(0.02, 0.045) * s))
					var b := lerpf(0.35 if high.size() > 0 else 0.55, 1.0, s)
					c.append(Color(b, b, b, clampf((1.30 - 0.72 * s * s if high.size() > 0 else 1.12 - 0.72 * s) * smoothstep(0.05, 0.5 if high.size() > 0 else 0.75, g), 0.0, 1.0)))
					for q in per:
						bi.append(a[Mesh.ARRAY_BONES][i * per + q])
						bw.append(a[Mesh.ARRAY_WEIGHTS][i * per + q])
				ix.append(to[i])
	if v.is_empty():
		return []
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	o[Mesh.ARRAY_VERTEX] = v
	o[Mesh.ARRAY_NORMAL] = nn
	o[Mesh.ARRAY_TEX_UV] = uv
	o[Mesh.ARRAY_COLOR] = c
	o[Mesh.ARRAY_BONES] = bi
	o[Mesh.ARRAY_WEIGHTS] = bw
	o[Mesh.ARRAY_INDEX] = ix
	return o


## Broad cards for games.
static func cards(fig: Node3D, share := 1.0, width := 0.0085) -> Array:
	var h: Dictionary = fig.recipe.hair
	var st := style_of(fig.recipe)
	if not st.has("cards"):
		return []
	open()
	var cd: Array = st.cards
	var n := int(int(cd[0]) * clampf(share * minf(1.0, h.density * 1.15), 0.0, 1.0))
	var k := int(cd[1])
	var pos := _block(cd[2])
	var sid := _block(cd[3])
	var root := _block(cd[4])
	var lat := _lattice(fig.points)
	var b := BodyData.get_one()
	var step: float = _head.step
	var org := Vector3(_head.origin[0], _head.origin[1], _head.origin[2])
	var cut: float = clampf(h.length, 0.15, 1.0)
	var wide := width / sqrt(maxf(share, 0.05))
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	var recede: float = recession(fig.recipe)
	var hold := _block(open().hold)
	var grown := scalp()
	var edge: float = 0.62 if h.style == "crop" else 0.3
	for i in n:
		var ri := root.decode_u16(i * 2)
		if h.style != "photo" and (hold[ri] / 255.0 < recede or grown[ri] / 255.0 < edge):
			continue
		var e := i * k * 6
		var p0 := Vector3(pos.decode_s16(e), pos.decode_s16(e + 2), pos.decode_s16(e + 4)) * step + org
		var fix: Vector3 = fig.points[ri] - b.base[ri] - _look_up(lat, p0)
		var line := PackedVector3Array()
		var across := PackedVector3Array()
		for j in k:
			var s := j * cut
			var j0 := mini(int(s), k - 2)
			var g := e + j0 * 6
			var p := Vector3(pos.decode_s16(g), pos.decode_s16(g + 2), pos.decode_s16(g + 4)).lerp(
				Vector3(pos.decode_s16(g + 6), pos.decode_s16(g + 8), pos.decode_s16(g + 10)), s - j0) * step + org
			line.append(p + _look_up(lat, p) + fix * clampf(1.0 - p.distance_to(p0) / 0.04, 0.0, 1.0))
			var q := (i * k + j0) * 3
			across.append(Vector3(sid.decode_s8(q), sid.decode_s8(q + 1), sid.decode_s8(q + 2)) / 127.0)
		var long := 0.0
		for j in k - 1:
			long += line[j].distance_to(line[j + 1])
		# short hair takes only the ends of the picture and stands in narrower tufts
		var from := 1.0 - clampf(long / 0.075, 0.3, 1.0)
		var slim := clampf(long / 0.045, 0.4, 1.0)
		var lane := (i * 5 + i / 7) % 8
		if i % 5 != 0:
			lane = lane % 5
		var o := v.size()
		var rnd := fposmod(i * 0.6180339, 1.0)
		for j in k:
			var dir := (line[mini(j + 1, k - 1)] - line[maxi(j - 1, 0)]).normalized()
			var up := across[j].cross(dir).normalized()
			var s := j / float(k - 1)
			var w2 := wide * slim * 0.5 * (0.75 + 0.35 * sin(minf(s * 1.6, 1.0) * PI * 0.5))
			for side in 2:
				var f := side * 2.0 - 1.0
				v.append(line[j] + across[j] * f * w2 - up * (0.0022 if j == 0 else 0.0006))
				nn.append((up + across[j] * f * 0.45).normalized())
				uv.append(Vector2((lane + 0.02 + 0.96 * side) / 8.0, lerpf(from, 1.0, s)))
				c.append(Color(lerpf(0.55, 1.0, s) * (0.8 + 0.2 * rnd), rnd, 0, 1))
			if j > 0:
				var q := o + j * 2 - 2
				ix.append_array(PackedInt32Array([q, q + 2, q + 1, q + 1, q + 2, q + 3]))
	if v.is_empty():
		return []
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nn
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = ix
	var w := hang(fig, v, h.style in ["long", "bob", "tied"])
	a[Mesh.ARRAY_BONES] = w[0]
	a[Mesh.ARRAY_WEIGHTS] = w[1]
	return a


## From 0 to 1, how far the hairline has moved: grown men lose the corners first.
static func recession(r: RefCounted) -> float:
	if r.hair.style == "photo" and r.hair.get("thin", 0.0) <= 0.0:
		return 0.0      # the pictures say where the hair begins
	return maxf(r.hair.get("thin", 0.0) * 0.8 + 0.2 if r.hair.get("thin", 0.0) > 0.0 else 0.0, r.sex * clampf((r.age - 15.0) / 14.0, 0.0, 1.0) * r.hair.get("corners", 0.15))


## 0..1 per skin point: how long hair stays there (see recession).
static func hold() -> PackedByteArray:
	return _block(open().hold)


## 0..1 per skin point: how much open space it sees.
static func light() -> PackedByteArray:
	return _block(open().light)


## 0..1 per skin point: rim of the lids where the lashes stand.
static func rim() -> PackedByteArray:
	return _block(open().rim)


## Gums and teeth stay below the skin, whatever the face looks like.
static func guard(p: PackedVector3Array, n: PackedVector3Array) -> void:
	var g := _block(open().guard)
	for i in g.size() / 6:
		var a := g.decode_u16(i * 6)
		var b := g.decode_u16(i * 6 + 2)
		var want := g.decode_u16(i * 6 + 4) * 1e-6
		var d := (p[b] - p[a]).dot(n[b])
		if d < want:
			p[a] -= n[b] * (want - d)


## How much hair stands at each skin point (0..1), for the dark ground under it.
static func scalp() -> PackedByteArray:
	return _block(open().scalp)


static var _brow := {}


## Which drawn brows a person has: straight, soft or arched.
static func brow_sets(r: RefCounted) -> Array:
	var n: String = r.hair.get("brow_shape", "soft")
	if not open().face.has("brow_" + n + "_l"):
		n = "soft"
	return ["brow_" + n + "_l", "brow_" + n + "_r"]


## Where brows grow (0..1 per skin point): painted into the skin for distant views, where single hairs are too fine.
static func brow_ground(r: RefCounted) -> PackedFloat32Array:
	var sets := brow_sets(r)
	if not _brow.has(sets[0]):
		var b := BodyData.get_one()
		var g := PackedFloat32Array()
		g.resize(b.base.size())
		for key: String in sets:
			var f: Dictionary = open().face[key]
			var ids := _block(f.ids)
			var w := _block(f.w)
			for i in ids.size() / 2:
				g[ids.decode_u16(i * 2)] += w.decode_u16(i * 2) / 65535.0
		var top := 0.0
		for x in g:
			top = maxf(top, x)
		for i in g.size():
			g[i] = clampf(g[i] / top * 2.2, 0.0, 1.0)
		_brow[sets[0]] = g
	return _brow[sets[0]]


static var _uv_of := {}


## Texture place of head points, for drawing single hairs into the picture of the skin.
static func _head_uv() -> Dictionary:
	if _uv_of.is_empty():
		for s: Dictionary in BodyData.get_one().surfaces:
			if s.name == "head":
				for i in s.point.size():
					if not _uv_of.has(s.point[i]):
						_uv_of[s.point[i]] = s.uv[i]
	return _uv_of


## Brows or beard as thin strips lying in the texture: x, y = texture place, COLOR.r chance, COLOR.a cover.
static func strokes(fig: Node3D, part: String) -> Array:
	var f := face_hair(fig, part)
	if f.is_empty():
		return []
	var uvs := _head_uv()
	var p: PackedVector3Array = fig.points
	var src: PackedVector3Array = f[0][Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = f[1]
	var we: PackedFloat32Array = f[2]
	var col: PackedColorArray = f[0][Mesh.ARRAY_COLOR]
	var v := PackedVector3Array()
	var c := PackedColorArray()
	v.resize(src.size())
	c.resize(src.size())
	var flat := PackedVector2Array()
	flat.resize(src.size() / 2)
	for i in flat.size():
		var o := i * 6
		var u := Vector2.ZERO
		var root := Vector3.ZERO
		var a := ids[o]
		var b := ids[o + 1]
		var d := ids[o + 2]
		for k in 3:
			u += uvs.get(ids[o + k], Vector2.ZERO) * we[o + k]
			root += p[ids[o + k]] * we[o + k]
		# what sticks out along the skin moves the place in the texture
		var e1 := p[b] - p[a]
		var e2 := p[d] - p[a]
		var r := src[i * 2] - root
		var d11 := e1.dot(e1)
		var d12 := e1.dot(e2)
		var d22 := e2.dot(e2)
		var det := d11 * d22 - d12 * d12
		if absf(det) > 1e-16:
			var x := (r.dot(e1) * d22 - r.dot(e2) * d12) / det
			var y := (r.dot(e2) * d11 - r.dot(e1) * d12) / det
			var ua: Vector2 = uvs.get(a, Vector2.ZERO)
			u += (uvs.get(b, Vector2.ZERO) - ua) * x + (uvs.get(d, Vector2.ZERO) - ua) * y
		flat[i] = u
	var t: PackedVector2Array = f[0][Mesh.ARRAY_TEX_UV]
	for i in flat.size():
		var s := t[i * 2].y
		var a := flat[i - 1] if s > 0.0 else flat[i]
		var b := flat[i + 1] if s < 1.0 and i + 1 < flat.size() else flat[i]
		var side := (b - a).normalized().orthogonal() * 0.00032 * (1.0 - 0.5 * s)
		for k in 2:
			var q := flat[i] + side * (k * 2.0 - 1.0)
			v[i * 2 + k] = Vector3(q.x, q.y, 0)
			c[i * 2 + k] = Color(col[i * 2].g, 0, 0, 1.0 - 0.6 * s)
	var ix := PackedInt32Array()
	var it: PackedInt32Array = f[0][Mesh.ARRAY_INDEX]
	for i in range(0, it.size(), 3):      # nothing across the border of the layout
		if v[it[i]].distance_to(v[it[i + 1]]) < 0.05 and v[it[i]].distance_to(v[it[i + 2]]) < 0.05:
			ix.append(it[i])
			ix.append(it[i + 1])
			ix.append(it[i + 2])
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	o[Mesh.ARRAY_VERTEX] = v
	o[Mesh.ARRAY_COLOR] = c
	o[Mesh.ARRAY_INDEX] = ix
	return o


## Small cards that give a longer beard its outline.
static func beard_cards(fig: Node3D, share: float) -> Array:
	var f := face_hair(fig, "beard")
	if f.is_empty():
		return []
	var src: PackedVector3Array = f[0][Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = f[1]
	var t: PackedVector2Array = f[0][Mesh.ARRAY_TEX_UV]
	var k := 1
	while k * 2 < t.size() and t[k * 2].y > 0.0:
		k += 1
	var n := src.size() / (k * 2)
	var step := maxi(1, int(n / (900.0 * share)))
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	var wide := 0.0042 / sqrt(share + 0.2)
	for i in range(0, n, step):
		var o := v.size()
		var no: Vector3 = fig.normals[ids[i * k * 6]]
		var lane := (i * 7) % 5
		for j in k:
			var p := src[(i * k + j) * 2]
			var q := src[(i * k + mini(j + 1, k - 1)) * 2]
			var r := src[(i * k + maxi(j - 1, 0)) * 2]
			var side := (q - r).cross(no).normalized()
			for x in 2:
				v.append(p + side * (x - 0.5) * wide + no * 0.0004)
				nn.append((no + side * (x - 0.5) * 0.8).normalized())
				uv.append(Vector2((lane + 0.02 + 0.96 * x) / 8.0, 0.25 + 0.7 * j / (k - 1.0)))
			if j > 0:
				var e := o + j * 2 - 2
				ix.append_array(PackedInt32Array([e, e + 1, e + 2, e + 1, e + 3, e + 2]))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nn
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = ix
	# the beard goes with the jaw as far as the head bone does
	var w := hang(fig, v, false)
	a[Mesh.ARRAY_BONES] = w[0]
	a[Mesh.ARRAY_WEIGHTS] = w[1]
	return a


## Head seen from far away: the skin swells to the outline of the hair.
## Height of the hair over the skin points, evened out over the neighbours.
static func _depth(fig: Node3D) -> Dictionary:
	var h := {}
	var t := PackedInt32Array()
	for part: String in ["head", "body"]:
		var src: Dictionary = fig._surf[part]
		var a: Array = fig._arrays(part)
		var col: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var far := _shell_height(fig, a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], col)
		var idx: PackedInt32Array = src.lods[mini(1, src.lods.size() - 1)] if part == "body" else src.lods[0]
		for i in range(0, idx.size(), 3):
			if maxf(col[idx[i]].g, maxf(col[idx[i + 1]].g, col[idx[i + 2]].g)) < 0.25:
				continue
			for j in 3:
				var q := idx[i + j]
				t.append(src.point[q])
				h[src.point[q]] = maxf(h.get(src.point[q], 0.0), far[q])
	for _turn in 10:
		var sum := {}
		for i in range(0, t.size(), 3):
			for j in 3:
				var a := t[i + j]
				var b := t[i + (j + 1) % 3]
				var q: Vector2 = sum.get(a, Vector2.ZERO)
				sum[a] = q + Vector2(h[b], 1)
				q = sum.get(b, Vector2.ZERO)
				sum[b] = q + Vector2(h[a], 1)
		for a: int in sum:
			h[a] = lerpf(h[a], sum[a].x / sum[a].y, 0.6)
	return h


static func shell(fig: Node3D, v: PackedVector3Array, n: PackedVector3Array, much := 0.85, scalp := PackedColorArray()) -> PackedVector3Array:
	var far := _shell_height(fig, v, n, scalp)
	var o := v.duplicate()
	for i in v.size():
		o[i] = v[i] + n[i] * far[i] * much
	return o


static func _shell_height(fig: Node3D, v: PackedVector3Array, n: PackedVector3Array, scalp: PackedColorArray) -> PackedFloat32Array:
	var o := PackedFloat32Array()
	o.resize(v.size())
	var a := cards(fig, 0.25)
	if a.is_empty():
		return o
	var c: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var top: float = fig.joints.LeftEye.y
	for i in v.size():
		if v[i].y < top - 0.09 or (not scalp.is_empty() and scalp[i].g < 0.45):
			continue
		var far := 0.0
		for j in range(0, c.size(), 2):
			var d := c[j] - v[i]
			var h := d.dot(n[i])
			if h > far and h < 0.12 and (d - n[i] * h).length_squared() < 0.0004:
				far = h
		o[i] = far
	return o

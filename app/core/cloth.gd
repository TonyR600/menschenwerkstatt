extends RefCounted
## Clothes. A garment hangs on the skin points of the person and brings its own folds from the cloth simulation.
## An outfit entry is a name ("tshirt") or {item, color, color2, pattern, wear}.

const BodyData := preload("body_data.gd")
const Look := preload("look.gd")
const PATH := "res://data/cloth.mwd"

## name -> layer (inner first), fabric, default colours
const WARDROBE := {
	briefs = {layer = 0, fabric = "jersey", color = "3a3d42", color2 = "2b2d31"},
	bra = {layer = 0, fabric = "jersey", color = "3a3d42", color2 = "2b2d31"},
	tanktop = {layer = 2, fabric = "jersey", color = "d8d5cc", color2 = "c4c0b5"},
	tshirt = {layer = 2, fabric = "jersey", color = "5c6a73", color2 = "4b575f"},
	longsleeve = {layer = 2, fabric = "jersey", color = "6b6a5c", color2 = "57564b"},
	gloves = {layer = 1, fabric = "leather", color = "2a2724", color2 = "1c1a18"},
	shorts = {layer = 1, fabric = "twill", color = "7a705c", color2 = "655c4b"},
	jeans = {layer = 1, fabric = "denim", color = "33435a", color2 = "a8743a"},
	trousers = {layer = 1, fabric = "twill", color = "5d5a48", color2 = "4a4739"},
	sweater = {layer = 4, fabric = "wool", color = "4b4a44", color2 = "3c3b36"},
	jacket = {layer = 5, fabric = "twill", color = "4e5342", color2 = "2b2d28"},
	shirt = {layer = 3, fabric = "twill", color = "8a9aa8", color2 = "d8d5cc"},
	vest = {layer = 5, fabric = "nylon", color = "3a3f45", color2 = "17120e"},
	blouson = {layer = 5, fabric = "nylon", color = "3a3f45", color2 = "17120e"},
	chinos = {layer = 1, fabric = "twill", color = "7a705c", color2 = "655c4b"},
	shoes = {layer = 0, fabric = "leather", color = "ffffff", color2 = "2a1d14", own_color = true},
	shaft = {layer = -1, fabric = "leather", color = "3c2f25", color2 = "17120e"},
	boots = {layer = 0, fabric = "leather", color = "9c8874", color2 = "17120e", own_color = true, with = ["shaft"]},
}
const FABRIC := {jersey = 0, twill = 1, denim = 2, wool = 3, leather = 4, nylon = 5}
const PATTERN := {"": 0, "none": 0, "camo": 1, "stripes": 2, "check": 3, "digital": 4}

const FLAT := 0.0035             # thickness of cloth below another layer, metres

static var _head: Dictionary
static var _file: PackedByteArray
static var _start := 0
static var _items := {}


static func open() -> Dictionary:
	if _head.is_empty():
		_file = FileAccess.get_file_as_bytes(PATH)
		var n := _file.decode_u32(4)
		_head = JSON.parse_string(_file.slice(8, 8 + n).get_string_from_utf8())
		_start = 8 + n
	return _head


static func _block(r: Array) -> PackedByteArray:
	var a := _start + int(r[0])
	return _file.slice(a, a + int(r[1])).decompress(int(r[2]), FileAccess.COMPRESSION_DEFLATE)


static func item(name: String) -> Dictionary:
	if not _items.has(name):
		var h: Dictionary = open().items[name]
		var step: float = _head.step
		var n := int(h.n)
		var o := {n = n, uv = _block(h.uv).to_vector2_array(), tri = _block(h.tri).to_int32_array(), hide = _block(h.hide), cover = _block(h.cover), welded = int(h.welded), sole = h.get("sole", {}), metres = float(h.metres)}
		for i in range(0, o.tri.size(), 3):      # the outside faces out
			var q: int = o.tri[i + 1]
			o.tri[i + 1] = o.tri[i + 2]
			o.tri[i + 2] = q
		var ids := PackedInt32Array()
		var w := PackedFloat32Array()
		var weld := PackedInt32Array()
		ids.resize(n * 3)
		w.resize(n * 3)
		weld.resize(n)
		var a := _block(h.ids)
		var b := _block(h.w)
		var c := _block(h.weld)
		for i in n * 3:
			ids[i] = a.decode_u16(i * 2)
			w[i] = b.decode_u16(i * 2) / 65535.0
		for i in n:
			weld[i] = c.decode_u16(i * 2)
		o.ids = ids
		o.w = w
		o.weld = weld
		# place on the cloth, for weave and patterns
		var rq := _block(h.rest)
		var rest := PackedFloat32Array()
		rest.resize(n * 4)
		var limb := _limbs()
		for i in n:
			_place(rest, i, Vector3(rq.decode_s16(i * 6), rq.decode_s16(i * 6 + 2), rq.decode_s16(i * 6 + 4)) * 0.0001, limb)
		o.rest = rest
		o.laid = _lay(o, limb)
		o.rim = _block(h.rim)
		for s: String in ["male", "female"]:
			var q := _block(h[s])
			var v := PackedVector3Array()
			v.resize(n)
			for i in n:
				v[i] = Vector3(q.decode_s16(i * 6), q.decode_s16(i * 6 + 2), q.decode_s16(i * 6 + 4)) * step
			o[s] = v
		o.name = name
		o.top = name in TOPS
		_items[name] = o
	return _items[name]


## Outfit of a recipe as list of full entries, inner layers first. Underwear is always there.
static func outfit(r: RefCounted) -> Array:
	var o := []
	var have := {}
	var add := func(e: Dictionary) -> void:
		if have.has(e.item) or not WARDROBE.has(e.item) or not open().items.has(e.item):      # unknown pieces are left out, so underwear stays
			return
		have[e.item] = true
		var base: Dictionary = WARDROBE[e.item].duplicate()
		base.merge(e, true)
		if e.get("tucked", false):
			base.layer = 0.5
		o.append(base)
	for q: Variant in r.outfit:
		var e: Dictionary = {item = q} if q is String else q.duplicate()
		if e.get("item", "") == "underwear":
			continue
		add.call(e)
		for more: String in WARDROBE.get(e.get("item", ""), {}).get("with", []):
			add.call({item = more})
	var covered := func(l: Array) -> bool: return l.any(func(n: String) -> bool: return have.has(n))
	if not covered.call(LEGS):
		add.call({item = "briefs"})
	if r.sex < 0.6 and not covered.call(TOPS):
		add.call({item = "bra"})
	o.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.layer < b.layer)
	return o


## Shoes raise the person.
static func lift(r: RefCounted) -> float:
	var h := 0.0
	for e: Dictionary in outfit(r):
		var s: Dictionary = item(e.item).sole
		if not s.is_empty():
			h = maxf(h, lerpf(s.female, s.male, r.sex))
	return h


## How a garment hangs on the trunk: [steps it spans hollows, metres it may come closer per 3 cm further down].
const LEGS := ["trousers", "jeans", "chinos", "shorts"]
const TOPS := ["tanktop", "tshirt", "longsleeve", "shirt", "sweater", "blouson", "vest", "jacket"]
const LEG_SLACK := {jacket = 0.38, vest = 0.38, blouson = 0.38, shirt = 0.32, sweater = 0.35, tshirt = 0.3, longsleeve = 0.3}      # tops hang on the pelvis, a lifted leg only pushes them: this share turns half as far
const HANG := {tanktop = [14, 0.014], longsleeve = [22, 0.0095], tshirt = [30, 0.0065], sweater = [40, 0.0055], jacket = [50, 0.004], shirt = [32, 0.006], blouson = [44, 0.005], vest = [50, 0.004], chinos = [5, 1.0], trousers = [5, 1.0], jeans = [5, 1.0], shorts = [5, 1.0]}
const COLLARS := ["jacket", "blouson", "shirt"]      ## stand up round the neck, so that nobody looks below
const AROUND := 44
const ROWS := 30

static var _share := PackedFloat32Array()


## How much a skin point belongs to the trunk, 0..1.
static func _trunk() -> PackedFloat32Array:
	if _share.is_empty():
		var b := BodyData.get_one()
		var o := PackedFloat32Array()
		o.resize(b.base.size())
		var good := {}
		for n: String in ["Hips", "Spine", "Chest", "UpperChest", "LeftHipHalf", "RightHipHalf"]:
			good[b.bones.find(n)] = true
		for i in o.size():
			for k in 8:
				if good.has(b.part_ids[i * 8 + k]):
					o[i] += b.part_weights[i * 8 + k]
			o[i] = smoothstep(0.45, 0.9, o[i])
		for s: Dictionary in b.surfaces:
			if s.name != "body":
				for i: int in s.point:
					o[i] = 0.0
		_share = o
	return _share


## A place inside the trunk at every height: halfway between the deepest hollow of the back and that of the belly.
static func _middle(p: PackedVector3Array, share: PackedFloat32Array, low: float, top: float) -> float:
	const N := 24
	var back := PackedFloat32Array()
	var front := PackedFloat32Array()
	back.resize(N)
	front.resize(N)
	back.fill(9.0)
	front.fill(-9.0)
	for i in p.size():
		if share[i] > 0.9 and absf(p[i].x) < 0.06 and p[i].y > low + 0.13 and p[i].y < top - 0.06:
			var k := clampi(int((p[i].y - low - 0.13) / (top - low - 0.19) * N), 0, N - 1)
			back[k] = minf(back[k], p[i].z)
			front[k] = maxf(front[k], p[i].z)
	var a := -9.0
	var b := 9.0
	for k in N:
		if back[k] < 9.0 and front[k] - back[k] > 0.08:
			a = maxf(a, back[k])
			b = minf(b, front[k])
	return (a + b) * 0.5


## The trunk as cloth feels it, measured as distance from the spine all around: hollows are spanned, small details do
## not press through, and what hangs from the chest falls down. Garment -> points.
static func _hung(fig: Node3D, items: Array) -> Dictionary:
	var out := {}
	var share := _trunk()
	var p: PackedVector3Array = fig.points
	var j: Dictionary = fig.joints
	var low: float = j.LeftUpperLeg.y - 0.11
	var top: float = j.LeftUpperArm.y + 0.01
	var dy := (top - low) / (ROWS - 1)
	var z0 := _middle(p, share, low, top)
	var sum := PackedFloat32Array()
	var cnt := PackedFloat32Array()
	sum.resize(AROUND * ROWS)
	cnt.resize(AROUND * ROWS)
	var ids := PackedInt32Array()
	for i in p.size():
		if share[i] > 0.0 and p[i].y > low - dy and p[i].y < top + dy:
			ids.append(i)
			var q := p[i]
			var u := (atan2(q.x, q.z - z0) / TAU + 0.5) * AROUND
			var c := clampi(roundi((q.y - low) / dy), 0, ROWS - 1) * AROUND + posmod(roundi(u), AROUND)
			sum[c] += Vector2(q.x, q.z - z0).length() * share[i]
			cnt[c] += share[i]
	var r := PackedFloat32Array()
	r.resize(AROUND * ROWS)
	for turn in 6:                # empty cells from their neighbours, then a little smoother
		for y in ROWS:
			for x in AROUND:
				var c := y * AROUND + x
				var s := sum[c]
				var n := cnt[c]
				if n < 0.2 or turn >= 4:
					for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var e := clampi(y + d.y, 0, ROWS - 1) * AROUND + posmod(x + d.x, AROUND)
						if cnt[e] > 0.0:
							s += sum[e] / cnt[e] * 0.25
							n += 0.25
				r[c] = s / n if n > 0.0 else 0.0
		for c in r.size():
			if r[c] > 0.0:
				sum[c] = r[c]
				cnt[c] = 1.0
	var h := r.duplicate()
	var turn := 0
	var order := items.duplicate()
	order.sort_custom(func(a: String, b: String) -> bool: return HANG[a][0] < HANG[b][0])
	var cs := cos(TAU / AROUND)
	for it: String in order:
		while turn < HANG[it][0]:
			turn += 1
			for y in ROWS:
				for x in AROUND:
					var c := y * AROUND + x
					var a := h[y * AROUND + (x + 1) % AROUND]
					var b := h[y * AROUND + (x + AROUND - 1) % AROUND]
					var m := 2.0 * a * b * cs / maxf(a + b, 1e-5)      # straight line between both sides
					if y > 0 and y < ROWS - 1:
						m = maxf(m, (h[c + AROUND] + h[c - AROUND]) * 0.5)
					if m > h[c]:
						h[c] = m
		var g := h.duplicate()
		for y in range(ROWS - 2, -1, -1):
			for x in AROUND:
				var c := y * AROUND + x
				g[c] = maxf(g[c], g[c + AROUND] - HANG[it][1])
		var v := p.duplicate()
		for i in ids:
			var q := p[i]
			var u := (atan2(q.x, q.z - z0) / TAU + 0.5) * AROUND
			var w := clampf((q.y - low) / dy, 0.0, ROWS - 1.001)
			var x0 := floori(u)
			var y0 := int(w)
			var fx := u - x0
			var fy := w - y0
			var c0 := y0 * AROUND + posmod(x0, AROUND)
			var c1 := y0 * AROUND + posmod(x0 + 1, AROUND)
			var was := lerpf(lerpf(r[c0], r[c1], fx), lerpf(r[c0 + AROUND], r[c1 + AROUND], fx), fy)
			var now := lerpf(lerpf(g[c0], g[c1], fx), lerpf(g[c0 + AROUND], g[c1 + AROUND], fx), fy)
			var d := Vector2(q.x, q.z - z0)
			var l := d.length()
			var f := share[i] * smoothstep(top, top - 0.09, q.y)
			# the fine shape of the skin only shows a little
			var want := now + (l - was) * 0.25
			var e := d / maxf(l, 1e-4) * (want - l) * f
			v[i] = Vector3(q.x + e.x, q.y, q.z + e.y)
		out[it] = v
	return out


static var _tri := PackedInt32Array()


static func _normals(p: PackedVector3Array, old: PackedVector3Array) -> PackedVector3Array:
	var share := _trunk()
	if _tri.is_empty():
		for s: Dictionary in BodyData.get_one().surfaces:
			if s.name == "body":
				var t: PackedInt32Array = s.lods[0]
				for i in range(0, t.size(), 3):
					if share[s.point[t[i]]] > 0.0:
						_tri.append_array(PackedInt32Array([s.point[t[i]], s.point[t[i + 1]], s.point[t[i + 2]]]))
	var m := old.duplicate()
	for i in _tri.size():
		m[_tri[i]] = old[_tri[i]] * 1e-6
	for i in range(0, _tri.size(), 3):
		var c := (p[_tri[i + 2]] - p[_tri[i]]).cross(p[_tri[i + 1]] - p[_tri[i]])
		m[_tri[i]] += c
		m[_tri[i + 1]] += c
		m[_tri[i + 2]] += c
	for i in _tri:
		m[i] = m[i].normalized()
	return m


static func dress(fig: Node3D) -> Dictionary:
	var parts := []
	var list := outfit(fig.recipe)
	var n: int = fig.points.size()
	var hidden := PackedByteArray()
	hidden.resize(n)
	var under := PackedByteArray()   # below another layer: lies flat
	under.resize(n)
	# an outer layer lies on top of the inner ones: how far does the cloth below stand off the skin?
	var lifts := []
	var thick := PackedFloat32Array()
	thick.resize(n)
	for e: Dictionary in list:
		lifts.append(thick.duplicate())
		if e.layer >= 0:
			_thicken(thick, fig, item(e.item), e.get("own_color", false) or e.item == "shaft")
	var forms := _hung(fig, list.map(func(e: Dictionary) -> String: return e.item).filter(func(q: String) -> bool: return HANG.has(q)))
	# a shirt inside the trousers narrows towards the waistband
	var belt := {}
	var outer := 9.0                 # hem of the top worn over the others
	var over := ""                   # and which one that is
	for i in list.size():
		if not list[i].get("tucked", false) or not forms.has(list[i].item):
			continue
		for o: Dictionary in list.slice(i + 1):
			if o.item in LEGS:
				var c: PackedByteArray = item(o.item).cover
				var y := -9.0
				for k in n:
					if c[k >> 3] & (1 << (k & 7)):
						y = maxf(y, fig.points[k].y)
				belt[list[i].item] = y
				var f: PackedVector3Array = forms[list[i].item]
				var g: PackedVector3Array = forms[o.item]
				for k in n:
					f[k] = f[k].lerp(g[k], smoothstep(y + 0.07, y + 0.004, f[k].y))
				forms[list[i].item] = f
	_footwear(fig, list)
	var yoke := PackedByteArray()    # round a collar, where only skin and other tops lie below
	yoke.resize(n)
	# from the outside in: what is covered by an outer layer is left out
	for i in range(list.size() - 1, -1, -1):
		var e: Dictionary = list[i]
		var it := item(e.item)
		var a := _arrays(fig, it, _both(hidden, yoke) if it.top else hidden, under, lifts[i], e.get("own_color", false), forms.get(e.item, PackedVector3Array()), belt.get(e.item, -9.0), outer, over)
		parts.append({name = e.item, arrays = a, material = _material(e, fig.recipe)})
		if it.top and it.hem < 5.0:
			if it.hem < outer:
				over = e.item
			outer = minf(outer, it.hem)
		var h: PackedByteArray = it.hide
		var above: float = it.hem + 0.03 if it.top and belt.get(e.item, -9.0) < 0.0 and it.hem < 5.0 else -9.0
		for k in n:
			if h[k >> 3] & (1 << (k & 7)) and (fig.points[k].y > above or not _is_trunk(k)):
				hidden[k] = 1
		if it.top and belt.get(e.item, -9.0) < 0.0:      # all around above the hem, cleft and small of the back too
			var to: float = fig.joints.Chest.y
			for k in n:
				if fig.points[k].y > it.hem + 0.03 and fig.points[k].y < to and _is_trunk(k):
					hidden[k] = 1
		if it.name in COLLARS:
			_below_collar(fig, it, yoke)
		if e.layer >= 1:
			h = it.cover
			var from: float = it.hem + 0.012 if it.top and belt.get(e.item, -9.0) < 0.0 and it.hem < 5.0 else -9.0
			for k in n:
				if h[k >> 3] & (1 << (k & 7)) and (fig.points[k].y > from or not _is_trunk(k)):
					under[k] = 1
	return {parts = parts, hidden = _both(hidden, yoke)}


static func _both(a: PackedByteArray, b: PackedByteArray) -> PackedByteArray:
	var o := a.duplicate()
	for k in o.size():
		if b[k]:
			o[k] = 1
	return o


## The shoulders and the chest up to the edge of a collar: what is below would come through there when the shoulders go forward, and
## nobody can see it. Right at the edge it stays, there one looks into the collar.
static func _below_collar(fig: Node3D, it: Dictionary, out: PackedByteArray) -> void:
	var c: PackedByteArray = it.cover
	var low: float = fig.joints.Chest.y
	var wide: float = fig.joints.LeftUpperArm.x * 0.8
	var rim := {}
	var t: PackedInt32Array = fig.point_triangles("body")
	for i in range(0, t.size(), 3):
		if fig.points[t[i]].y < low:
			continue
		for j in 3:
			if not (c[t[i + j] >> 3] & (1 << (t[i + j] & 7))):
				for q in 3:
					rim[t[i + q]] = true
				break
	for k in out.size():
		if fig.points[k].y > low and absf(fig.points[k].x) < wide and c[k >> 3] & (1 << (k & 7)) and not rim.has(k):
			out[k] = 1


## Cloth is stiffer than skin: the front of tops is evened out so that nothing below shows through.
static func _even(v: PackedVector3Array, it: Dictionary, fig: Node3D) -> void:
	var weld: PackedInt32Array = it.weld
	_neighbours(it)
	var p := PackedVector3Array()
	p.resize(it.welded)
	for i in v.size():
		p[weld[i]] = v[i]
	var j: Dictionary = fig.joints
	var high: float = j.LeftUpperArm.y - 0.03
	var low: float = lerpf(j.Spine.y, j.Chest.y, 0.4)
	var on := {}
	for i in p.size():
		var q := p[i]
		var f := smoothstep(high, high - 0.05, q.y) * smoothstep(low, low + 0.06, q.y) * smoothstep(j.Chest.z + 0.01, j.Chest.z + 0.06, q.z) * smoothstep(0.19, 0.14, absf(q.x))
		if f > 0.02:
			on[i] = f * 0.8
	for turn in 45:
		var o := p.duplicate()
		for i: int in on:
			var s := Vector3.ZERO
			var nb: PackedInt32Array = it.next[i]
			for k in nb:
				s += o[k]
			p[i] = o[i].lerp(s / nb.size(), on[i])
	for i in v.size():
		if on.has(weld[i]):
			v[i].z = p[weld[i]].z + 0.004 * on[weld[i]]      # only outwards: sideways the pattern would tear


static func _neighbours(it: Dictionary) -> void:
	if it.has("next"):
		return
	var weld: PackedInt32Array = it.weld
	var next := []
	next.resize(it.welded)
	for i in next.size():
		next[i] = {}
	var t: PackedInt32Array = it.tri
	for i in range(0, t.size(), 3):
		for k in 3:
			next[weld[t[i + k]]][weld[t[i + (k + 1) % 3]]] = true
			next[weld[t[i + (k + 1) % 3]]][weld[t[i + k]]] = true
	it.next = next.map(func(d: Dictionary) -> PackedInt32Array: return PackedInt32Array(d.keys()))


## Trousers do not follow the skin into the groin and the cleft: the cloth is taut from thigh to thigh.
static func _taut(v: PackedVector3Array, it: Dictionary, fig: Node3D) -> void:
	_neighbours(it)
	var weld: PackedInt32Array = it.weld
	var rest: PackedFloat32Array = it.rest
	var p := PackedVector3Array()
	p.resize(it.welded)
	var low := 9.0
	for i in v.size():
		p[weld[i]] = v[i]
		if absf(rest[i * 4]) < 0.006:
			low = minf(low, rest[i * 4 + 1])
	var on := {}
	for i in v.size():
		var x := absf(rest[i * 4])
		var y := rest[i * 4 + 1] - low
		var f := smoothstep(0.105, 0.045, x) * smoothstep(-0.075, -0.015, y) * smoothstep(0.16, 0.08, y)
		if f > 0.02:
			on[weld[i]] = f
	for turn in 60:
		var o := p.duplicate()
		for i: int in on:
			var s := Vector3.ZERO
			var nb: PackedInt32Array = it.next[i]
			for k in nb:
				s += o[k]
			p[i] = o[i].lerp(s / nb.size(), on[i] * 0.8)
	for i in v.size():
		if on.has(weld[i]):
			v[i] = p[weld[i]]


## Where the shoes are, for the trouser legs that go around them.
static var _feet := PackedVector3Array()


static func _footwear(fig: Node3D, list: Array) -> void:
	_feet.clear()
	var p: PackedVector3Array = fig.points
	var size: float = clampf(fig.joints_height(p) / 1.72, 0.35, 1.2)
	for e: Dictionary in list:
		if not e.item in ["shoes", "boots", "shaft"]:
			continue
		var it := item(e.item)
		for i: int in it.n:
			_feet.append(p[it.ids[i * 3]] * it.w[i * 3] + p[it.ids[i * 3 + 1]] * it.w[i * 3 + 1] + p[it.ids[i * 3 + 2]] * it.w[i * 3 + 2] + it.female[i].lerp(it.male[i], fig.recipe.sex) * size)


## Trouser legs stay outside of the shoes, measured around the ankle.
static func _cuffs(v: PackedVector3Array, it: Dictionary, fig: Node3D) -> void:
	if _feet.is_empty():
		return
	const N := 40
	const STEP := 0.008
	const ROWS_ := 32
	var rim: PackedByteArray = it.rim
	var weld: PackedInt32Array = it.weld
	for side: String in ["Left", "Right"]:
		var c: Vector3 = fig.joints[side + "Foot"]
		var knee: Vector3 = fig.joints[side + "LowerLeg"]
		var low := c.y - 0.09
		var sg := signf(c.x)
		var at := func(y: float) -> Vector2:
			var t := clampf((y - c.y) / (knee.y - c.y), 0.0, 1.0)
			return Vector2(lerpf(c.x, knee.x, t), lerpf(c.z, knee.z, t))
		var r := PackedFloat32Array()
		r.resize(N * ROWS_)
		for q: Vector3 in _feet:
			if q.y < low or q.y > low + (ROWS_ - 1) * STEP or q.x * sg < 0.0:
				continue
			var m: Vector2 = at.call(q.y)
			var f := Vector2(q.x - m.x, q.z - m.y)
			var i := int((q.y - low) / STEP) * N + posmod(floori((atan2(f.x, f.y) / TAU + 0.5) * N), N)
			r[i] = maxf(r[i], f.length())
		for turn in 2:
			var o := r.duplicate()
			for y in ROWS_:
				for x in N:
					for d: int in [y * N + (x + 1) % N, y * N + (x + N - 1) % N, mini(y + 1, ROWS_ - 1) * N + x, maxi(y - 1, 0) * N + x]:
						r[y * N + x] = maxf(r[y * N + x], o[d] - 0.002)
		var push := PackedFloat32Array()
		push.resize(it.welded)
		var dirs := {}
		for i in v.size():
			var y := (v[i].y - low) / STEP
			if y < 0.0 or y >= ROWS_ - 1.0 or v[i].x * sg < 0.0:
				continue
			var m: Vector2 = at.call(v[i].y)
			var f := Vector2(v[i].x - m.x, v[i].z - m.y)
			var u := (atan2(f.x, f.y) / TAU + 0.5) * N - 0.5
			var a := int(y) * N + posmod(floori(u), N)
			var b := int(y) * N + posmod(floori(u) + 1, N)
			var l := f.length()
			dirs[i] = f / maxf(l, 1e-4)
			# far in front the shoe sticks out from under the trousers
			var reach := smoothstep(0.115, 0.085, l) * smoothstep(ROWS_ - 1.0, ROWS_ - 8.0, y)
			push[weld[i]] = maxf(push[weld[i]], minf(maxf(r[a], r[b]) + (0.002 if rim[i] else 0.005) - l, 0.03) * reach)
		_soften(push, it.tri, weld)
		for i: int in dirs:
			var u := push[weld[i]]
			if u > 0.0:
				v[i] += Vector3(dirs[i].x, 0.0, dirs[i].y) * u


static var _body_only := PackedByteArray()


static var _upper_arm := PackedByteArray()


static func _is_upper_arm(point: int) -> bool:
	if _upper_arm.is_empty():
		var b := BodyData.get_one()
		_upper_arm.resize(b.base.size())
		for i in _upper_arm.size():
			var n: String = b.bones[b.part_ids[i * 8]]
			_upper_arm[i] = 1 if "UpperArm" in n or "ShoulderHalf" in n else 0
	return _upper_arm[point] == 1


static func _is_trunk(point: int) -> bool:
	var b := BodyData.get_one()
	if _body_only.is_empty():
		var arm := {}
		for i in b.bones.size():
			for q: String in ["Shoulder", "Arm", "Elbow", "Wrist", "Hand", "Thumb", "Index", "Middle", "Ring", "Little"]:
				if q in b.bones[i]:
					arm[i] = true
		_body_only.resize(b.base.size())
		for i in _body_only.size():
			_body_only[i] = 0 if arm.has(b.part_ids[i * 8]) else 1
	return _body_only[point] == 1


## The lower part of a top is a ring around the hips: every point keeps the angle and the height it has in the
## pattern, the distance comes from the widest that is below. So no hem follows the skin into a cleft.
## Returns the height of the hem.
static func _drape(v: PackedVector3Array, it: Dictionary, fig: Node3D, lift_: PackedFloat32Array) -> float:
	const N := 72
	const ROWS_ := 32
	const BAND := 0.16               # so high above the hem the ring takes over
	const FADE := 0.05
	var rest: PackedFloat32Array = it.rest
	var rim: PackedByteArray = it.rim
	var ids: PackedInt32Array = it.ids
	var j: Dictionary = fig.joints
	var z0 := _middle(fig.points, _trunk(), j.LeftUpperLeg.y - 0.11, j.LeftUpperArm.y + 0.01)
	if not it.has("ring"):           # height and middle of the hem in the pattern
		var y := 9.0
		for i in v.size():
			y = minf(y, rest[i * 4 + 1])
		var za := 9.0
		var zb := -9.0
		var ring := PackedInt32Array()
		for i in v.size():
			if rest[i * 4 + 1] < y + 0.008:
				za = minf(za, rest[i * 4 + 2])
				zb = maxf(zb, rest[i * 4 + 2])
			if rest[i * 4 + 1] < y + BAND + FADE and _is_trunk(ids[i * 3]):
				ring.append(i)
		it.ring = {y = y, z = (za + zb) * 0.5, points = ring}
	var ring: PackedInt32Array = it.ring.points
	var ry: float = it.ring.y
	var rz: float = it.ring.z
	# where the garment is now: at the hem, and where the ring begins
	var bin := func(a: float) -> int: return posmod(floori((a / TAU + 0.5) * N), N)
	var low := 0.0
	var lows := 0
	var hy := PackedFloat32Array()
	var hr := PackedFloat32Array()
	var ha := PackedFloat32Array()
	var hn := PackedFloat32Array()
	for q: PackedFloat32Array in [hy, hr, ha, hn]:
		q.resize(N)
	for i in ring:
		if rim[i]:
			continue
		var u := rest[i * 4 + 1] - ry
		var a := atan2(rest[i * 4], rest[i * 4 + 2] - rz)
		if u < 0.02 and absf(sin(a)) > 0.45:      # at the hips, not between the legs
			low += v[i].y - u
			lows += 1
		elif u > BAND - 0.015 and u < BAND + FADE:
			var k: int = bin.call(a)
			var f := Vector2(v[i].x, v[i].z - z0)
			hy[k] += v[i].y - (u - BAND)
			hr[k] += f.length()
			ha[k] += angle_difference(a, atan2(f.x, f.y))
			hn[k] += 1.0
	if lows == 0:
		return 9.0
	low /= lows
	for k in N:
		if hn[k] > 0.0:
			hy[k] /= hn[k]
			hr[k] /= hn[k]
			ha[k] /= hn[k]
	for turn in N:
		for k in N:
			var o := (k + 1) % N if turn % 2 else (k + N - 1) % N
			if hn[k] == 0.0 and hn[o] > 0.0:
				hy[k] = hy[o]
				hr[k] = hr[o]
				ha[k] = ha[o]
				hn[k] = 1.0
	for q: PackedFloat32Array in [hy, hr, ha]:
		_round(q, 5)
	# how far out it reaches below, all around
	var top := 0.0
	for k in N:
		top += hy[k] / N
	top += 0.08
	var dy := (top - low) / (ROWS_ - 1)
	if dy < 0.0005 or top - low < 0.12:
		return 9.0
	var r := PackedFloat32Array()
	r.resize(N * ROWS_)
	for k in fig.points.size():
		var q: Vector3 = fig.points[k]
		if q.y < low - 0.02 or q.y > top + dy or not _is_trunk(k):
			continue
		var y := clampi(roundi((q.y - low) / dy), 0, ROWS_ - 1)
		var f := Vector2(q.x, q.z - z0)
		var c: int = y * N + bin.call(atan2(f.x, f.y))
		r[c] = maxf(r[c], f.length() + lift_[k])
	for turn in 2:                   # gaps between the points
		var o := r.duplicate()
		for y in ROWS_:
			for x in N:
				var c := y * N + x
				for d: int in [y * N + (x + 1) % N, y * N + (x + N - 1) % N, mini(y + 1, ROWS_ - 1) * N + x, maxi(y - 1, 0) * N + x]:
					r[c] = maxf(r[c], o[d] - 0.002)
	var skin := r.duplicate()        # below this nothing may go
	var cs := cos(TAU / N)
	for turn in 26:                  # taut around the body, over every hollow
		for y in ROWS_:
			for x in N:
				var c := y * N + x
				var p := r[y * N + (x + 1) % N]
				var q := r[y * N + (x + N - 1) % N]
				r[c] = maxf(r[c], 2.0 * p * q * cs / maxf(p + q, 1e-5))
	var fall: float = HANG[it.name][1] * 0.5
	for y in range(ROWS_ - 2, -1, -1):
		for x in N:
			r[y * N + x] = maxf(r[y * N + x], r[(y + 1) * N + x] - fall * dy / 0.02)
	for turn in 3:
		var o := r.duplicate()
		for y in ROWS_:
			for x in N:
				var c := y * N + x
				var m := (o[y * N + (x + 1) % N] + o[y * N + (x + N - 1) % N] + o[mini(y + 1, ROWS_ - 1) * N + x] + o[maxi(y - 1, 0) * N + x]) * 0.25
				r[c] = maxf(o[c] * 0.4 + m * 0.6, o[c] - 0.001)
	var air: float = {jacket = 0.013, blouson = 0.010, vest = 0.014, sweater = 0.010, shirt = 0.009}.get(it.name, 0.007)
	for i in ring:
		var u := rest[i * 4 + 1] - ry
		var a := atan2(rest[i * 4], rest[i * 4 + 2] - rz)
		var w := (a / TAU + 0.5) * N - 0.5
		var x0 := floori(w)
		var fx := w - x0
		var ka := posmod(x0, N)
		var kb := posmod(x0 + 1, N)
		var t := clampf(u / BAND, 0.0, 1.35)
		var high := lerpf(hy[ka], hy[kb], fx)
		var y := low + (high - low) * t
		var g := clampf((y - low) / dy, 0.0, ROWS_ - 1.001)
		var y0 := int(g)
		var fy := g - y0
		var out := lerpf(lerpf(r[y0 * N + ka], r[y0 * N + kb], fx), lerpf(r[y0 * N + N + ka], r[y0 * N + N + kb], fx), fy) + air
		out = lerpf(out, lerpf(hr[ka], hr[kb], fx), smoothstep(0.4, 1.0, t))
		if rim[i]:
			y += [0.0, -0.0006, 0.0014, 0.016][rim[i]]
			out -= [0.0, 0.0010, 0.0026, 0.0032][rim[i]]
		var b := a + lerpf(ha[ka], ha[kb], fx) * minf(t, 1.0)
		var to := Vector3(sin(b) * out, y, cos(b) * out + z0)
		to = to.lerp(v[i], smoothstep(BAND - 0.01, BAND + FADE, u))
		var f := Vector2(to.x, to.z - z0)
		var l := f.length()
		w = (atan2(f.x, f.y) / TAU + 0.5) * N - 0.5
		ka = posmod(floori(w), N)
		kb = posmod(ka + 1, N)
		fx = w - floorf(w)
		g = clampf((to.y - low) / dy, 0.0, ROWS_ - 1.001)
		y0 = int(g)
		fy = g - y0
		var least := lerpf(lerpf(skin[y0 * N + ka], skin[y0 * N + kb], fx), lerpf(skin[y0 * N + N + ka], skin[y0 * N + N + kb], fx), fy) + 0.005
		if rim[i] == 0 and l < least:
			to.x *= least / l
			to.z = z0 + f.y * least / l
		v[i] = to
	return low


static func _round(q: PackedFloat32Array, turns: int) -> void:
	var n := q.size()
	for turn in turns:
		var o := q.duplicate()
		for k in n:
			q[k] = o[k] * 0.5 + (o[(k + 1) % n] + o[(k + n - 1) % n]) * 0.25


## Where a layer is lifted off the one below, the cloth around rises with it.
static func _soften(push: PackedFloat32Array, t: PackedInt32Array, weld: PackedInt32Array) -> void:
	for turn in 5:
		var next := push.duplicate()
		for i in range(0, t.size(), 3):
			var a := weld[t[i]]
			var b := weld[t[i + 1]]
			var c := weld[t[i + 2]]
			var m := maxf(push[a], maxf(push[b], push[c])) * 0.86
			if m > 0.0002:
				if next[a] < m:
					next[a] = m
				if next[b] < m:
					next[b] = m
				if next[c] < m:
					next[c] = m
		for i in push.size():
			push[i] = next[i]


static func _thicken(thick: PackedFloat32Array, fig: Node3D, it: Dictionary, stiff: bool) -> void:
	var pn: PackedVector3Array = fig.normals
	var sex: float = fig.recipe.sex
	var size: float = clampf(fig.joints_height(fig.points) / 1.72, 0.35, 1.2)
	var ids: PackedInt32Array = it.ids
	var om: PackedVector3Array = it.male
	var of: PackedVector3Array = it.female
	var add := {}
	for i in it.n:
		var a := ids[i * 3]
		# covered cloth is pressed flat, see _arrays
		var d := of[i].lerp(om[i], sex).dot(pn[a]) * size
		d = clampf(d, 0.0022, 0.045) + 0.003 if stiff else clampf(d, 0.0022, FLAT) + 0.0012
		for k in 3:
			var q := ids[i * 3 + k]
			if d > add.get(q, 0.0):
				add[q] = d
	for q: int in add:
		thick[q] = maxf(thick[q], add[q])
	# skin points between those the garment hangs on
	for s: Dictionary in BodyData.get_one().surfaces:
		if s.name != "body":
			continue
		var t: PackedInt32Array = s.lods[0]
		var pt: PackedInt32Array = s.point
		for turn in 2:
			var more := {}
			for i in range(0, t.size(), 3):
				var a := pt[t[i]]
				var b := pt[t[i + 1]]
				var c := pt[t[i + 2]]
				if (thick[a] > 0.0) != (thick[b] > 0.0) or (thick[a] > 0.0) != (thick[c] > 0.0):
					var m := maxf(thick[a], maxf(thick[b], thick[c]))
					for q: int in [a, b, c]:
						if thick[q] == 0.0:
							more[q] = maxf(more.get(q, 0.0), m)
			for q: int in more:
				thick[q] = more[q]


static func _arrays(fig: Node3D, it: Dictionary, hidden: PackedByteArray, under: PackedByteArray, lift_: PackedFloat32Array, stiff: bool, form: PackedVector3Array, belt := -9.0, outer := 9.0, over := "") -> Array:
	var n: int = it.n
	var p: PackedVector3Array = fig.points if form.is_empty() else form
	var pn: PackedVector3Array = fig.normals if form.is_empty() else _normals(form, fig.normals)
	var data := BodyData.get_one()
	var v := PackedVector3Array()
	v.resize(n)
	var ids: PackedInt32Array = it.ids
	var w: PackedFloat32Array = it.w
	var om: PackedVector3Array = it.male
	var of: PackedVector3Array = it.female
	var sex: float = fig.recipe.sex
	# folds shrink with small people
	var size: float = clampf(fig.joints_height(p) / 1.72, 0.35, 1.2)
	var gone := PackedByteArray()
	gone.resize(n)
	var weld: PackedInt32Array = it.weld
	var push := PackedFloat32Array()
	push.resize(it.welded)
	var up := PackedVector3Array()
	up.resize(n)
	var any := false
	for i in n:
		var a := ids[i * 3]
		var b := ids[i * 3 + 1]
		var c := ids[i * 3 + 2]
		var x := w[i * 3]
		var y := w[i * 3 + 1]
		var z := w[i * 3 + 2]
		var s := p[a] * x + p[b] * y + p[c] * z
		var m := (pn[a] * x + pn[b] * y + pn[c] * z).normalized()
		var o := of[i].lerp(om[i], sex) * size
		var d := o.dot(m)
		if it.top and d > 0.005 and not stiff and _is_upper_arm(a):      # sleeves hang on the shoulder, they are not blown up
			o -= m * (d - 0.005) * 0.45
			d = o.dot(m)
		if not stiff and (under[a] | under[b] | under[c]):      # pressed flat by the layer above
			o = (o - m * d) * 0.3 + m * clampf(d, 0.0022, FLAT)
			d = o.dot(m)
		elif belt > 0.0 and s.y < belt + 0.05:
			var q := smoothstep(belt + 0.05, belt + 0.004, s.y)
			o = o.lerp((o - m * d) * 0.3 + m * clampf(d, 0.0022, FLAT), q)
			d = o.dot(m)
		var low := 0.0022 + maxf(lift_[a], maxf(lift_[b], lift_[c]))
		if d < low and not stiff:
			push[weld[i]] = maxf(push[weld[i]], low - maxf(d, -0.012))
			any = true
		up[i] = m
		v[i] = s + o
		gone[i] = 1 if (hidden[a] or x < 0.002) and (hidden[b] or y < 0.002) and (hidden[c] or z < 0.002) else 0
	var t: PackedInt32Array = it.tri
	if any:
		_soften(push, t, weld)
		for i in n:
			v[i] += up[i] * push[weld[i]]
	if it.name in LEGS:
		_taut(v, it, fig)
		_cuffs(v, it, fig)
	if it.top:
		if belt > 0.0:        # inside the trousers nobody sees it
			for i in n:
				if v[i].y < belt - 0.012 and _is_trunk(ids[i * 3]):
					gone[i] = 1
		_even(v, it, fig)
		if belt < 0.0:
			it.hem = _drape(v, it, fig, lift_)
		else:
			it.hem = 9.0
		if outer < 5.0:
			for i in n:
				if v[i].y > outer + 0.025 and v[i].y < fig.joints.Chest.y and _is_trunk(ids[i * 3]):
					gone[i] = 1
	var acc := PackedVector3Array()
	acc.resize(it.welded)
	var ix := PackedInt32Array()
	for i in range(0, t.size(), 3):
		var a := t[i]
		var b := t[i + 1]
		var c := t[i + 2]
		var q := (v[c] - v[a]).cross(v[b] - v[a])
		acc[weld[a]] += q
		acc[weld[b]] += q
		acc[weld[c]] += q
		if not (gone[a] and gone[b] and gone[c]):
			ix.append(a)
			ix.append(b)
			ix.append(c)
	var nn := PackedVector3Array()
	nn.resize(n)
	for i in n:
		nn[i] = acc[weld[i]].normalized()
	# bones: mix of the three skin points, the strongest eight
	var bo := PackedInt32Array()
	var bw := PackedFloat32Array()
	bo.resize(n * 8)
	bw.resize(n * 8)
	var bi: PackedByteArray = data.bone_ids
	var bwt: PackedFloat32Array = data.bone_weights
	var legs := PackedInt32Array()
	if it.top or outer < 5.0 and it.name in LEGS:
		for l in ["LeftUpperLeg", "RightUpperLeg", "LeftUpperLegRoll0", "RightUpperLegRoll0", "LeftHipHalf", "RightHipHalf"]:
			legs.append(data.bones.find(l))
	var slack: float = LEG_SLACK.get(it.name if over == "" else over, 0.0)
	var hip: float = fig.joints.LeftUpperLeg.y
	for i in n:
		var sum := {}
		for k in 3:
			var x := w[i * 3 + k]
			if x < 0.001:
				continue
			var o := ids[i * 3 + k] * 8
			for j in 8:
				var y := bwt[o + j] * x
				if y > 0.0:
					sum[bi[o + j]] = sum.get(bi[o + j], 0.0) + y
		# in the middle both legs pull alike, otherwise the hem tears apart between them
		# what trousers have below a top goes along with that top, or they come through it; under its hem they find back to themselves
		var along := 1.0
		if not it.top and not legs.is_empty():
			along = smoothstep(outer - 0.07, outer, v[i].y)
			if v[i].y < hip - 0.03:      # not between the legs, each one is on its own there
				along *= smoothstep(0.5, 0.1, -nn[i].x * signf(v[i].x))
		if not legs.is_empty() and along > 0.0 and v[i].y < hip + 0.10 and _is_trunk(ids[i * 3]):
			# The hem goes along evenly all around: same share of the legs at the same height, both legs alike in the middle.
			var own := sum.duplicate()
			var rest_ := 0.0
			for l: int in legs:
				sum.erase(l)
			for l: int in sum:
				rest_ += sum[l]
			if rest_ < 0.02:
				sum = {0: 1.0}
				rest_ = 1.0
			var t_ := 0.9 * smoothstep(hip + 0.10, hip - 0.03, v[i].y)
			for l: int in sum:
				sum[l] *= (1.0 - t_) / rest_
			var left := smoothstep(-0.10, 0.10, v[i].x)
			sum[legs[0]] = t_ * left * (1.0 - slack)
			sum[legs[1]] = t_ * (1.0 - left) * (1.0 - slack)
			sum[legs[4]] = t_ * left * slack
			sum[legs[5]] = t_ * (1.0 - left) * slack
			if along < 1.0:
				var all := 0.0
				for l: int in own:
					all += own[l]
				for l: int in sum:
					sum[l] *= along
				for l: int in own:
					sum[l] = sum.get(l, 0.0) + own[l] / all * (1.0 - along)
		var keys := sum.keys()
		if keys.size() > 8:
			keys.sort_custom(func(a: int, b: int) -> bool: return sum[a] > sum[b])
			keys.resize(8)
		var tot := 0.0
		for k: int in keys:
			tot += sum[k]
		for j in keys.size():
			bo[i * 8 + j] = keys[j]
			bw[i * 8 + j] = sum[keys[j]] / tot
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nn
	a[Mesh.ARRAY_TEX_UV] = it.uv
	a[Mesh.ARRAY_CUSTOM0] = it.rest
	a[Mesh.ARRAY_CUSTOM1] = it.laid
	a[Mesh.ARRAY_BONES] = bo
	a[Mesh.ARRAY_WEIGHTS] = bw
	a[Mesh.ARRAY_INDEX] = ix
	return a


static var _axes := []


## Axes of arms and legs of the base figure, [from, direction, length], and where the crotch is.
static func _limbs() -> Array:
	if _axes.is_empty():
		var j: Dictionary = load("res://core/rig.gd").joints(BodyData.get_one().base)
		for q: Array in [["LeftUpperArm", "LeftHand"], ["RightUpperArm", "RightHand"], ["LeftUpperLeg", "LeftFoot"], ["RightUpperLeg", "RightFoot"]]:
			var d: Vector3 = j[q[1]] - j[q[0]]
			_axes.append([j[q[0]], d.normalized(), d.length()])
	return _axes


## Place on the cloth in metres, free of the shape and the pose: around, along; z: which part, w: free for a value.
static func _place(o: PackedFloat32Array, i: int, p: Vector3, limb: Array) -> void:
	var part := 0
	for k in 4:
		var l: Array = limb[k]
		var q: Vector3 = p - l[0]
		var t: float = q.dot(l[1])
		if k < 2 and t > 0.015 and absf(p.x) > absf(l[0].x) - 0.005 and (q - l[1] * t).length() < 0.12 + maxf(t - 0.05, 0.0) * 0.6:
			part = k + 1
		elif k >= 2 and p.y < l[0].y - 0.05 and signf(p.x) == signf(l[0].x):
			part = k + 1
	o[i * 4] = p.x
	o[i * 4 + 1] = p.y
	o[i * 4 + 2] = p.z
	o[i * 4 + 3] = part


## How every piece of a garment lies: patterns run straight along its thread and still meet at the seams as well as real ones do.
## Per point: offset, angle, 1 or -1 for mirrored pieces, 0 for shoes.
static func _lay(o: Dictionary, limb: Array) -> PackedFloat32Array:
	var n: int = o.n
	var out := PackedFloat32Array()
	out.resize(n * 4)
	if not o.sole.is_empty():
		return out
	var up := PackedInt32Array(range(n))
	var root := func(i: int) -> int:
		while up[i] != i:
			up[i] = up[up[i]]
			i = up[i]
		return i
	var t: PackedInt32Array = o.tri
	for i in range(0, t.size(), 3):
		for j in 2:
			var a: int = root.call(t[i])
			var b: int = root.call(t[i + 1 + j])
			if a != b:
				up[a] = b
	var piece := {}
	for i in n:
		piece.get_or_add(root.call(i), PackedInt32Array()).append(i)
	var top: float = minf(limb[0][0].y, limb[1][0].y) - 0.05
	for r: int in piece:
		var ids: PackedInt32Array = piece[r]
		var from := PackedVector2Array()
		var to := PackedVector2Array()
		for i in ids:
			var p := Vector3(o.rest[i * 4], o.rest[i * 4 + 1], o.rest[i * 4 + 2])
			var part := int(o.rest[i * 4 + 3])
			var q: Vector2
			if part == 0:
				if p.y > top and ids.size() > 1500:
					continue
				q = Vector2(atan2(p.x, p.z - 0.01) * 0.15, p.y)
				if absf(q.x) > 0.42:       # the back starts again from its middle
					q.x -= signf(q.x) * PI * 0.15 * 2.0 if q.x < 0.0 else 0.0
			else:
				var l: Array = limb[part - 1]
				var d: Vector3 = l[1]
				var w: Vector3 = p - l[0]
				var s := w.dot(d)
				w -= d * s
				var a := d.cross(Vector3.BACK).normalized()
				var ang := atan2(w.dot(a), w.dot(d.cross(a)))
				if absf(ang) > 2.6:
					continue
				q = Vector2(ang * (0.055 if part < 3 else 0.085), -s)
			from.append(o.uv[i] * o.metres)
			to.append(q)
		if from.size() < 12:
			continue
		var cf := Vector2.ZERO
		var ct := Vector2.ZERO
		for i in from.size():
			cf += from[i]
			ct += to[i]
		cf /= from.size()
		ct /= to.size()
		var best := [INF, 0.0, 1.0]
		for m: float in [1.0, -1.0]:
			var c := 0.0
			var s := 0.0
			for i in from.size():
				var f := (from[i] - cf) * Vector2(m, 1)
				var g := to[i] - ct
				c += f.dot(g)
				s += f.cross(g)
			var err := -Vector2(c, s).length()
			if err < best[0]:
				best = [err, atan2(s, c), m]
		var off := ct - (cf * Vector2(best[2], 1)).rotated(best[1])
		for i in ids:
			out[i * 4] = off.x
			out[i * 4 + 1] = off.y
			out[i * 4 + 2] = best[1]
			out[i * 4 + 3] = best[2]
	return out


static func _material(e: Dictionary, r: RefCounted) -> ShaderMaterial:
	var m := Look.shader("cloth")
	m.set_shader_parameter("map", Look.tex("cloth_" + e.item))
	if e.get("own_color", false):
		m.set_shader_parameter("color_map", Look.tex("cloth_" + e.item + "_color"))
		m.set_shader_parameter("use_color_map", true)
	m.set_shader_parameter("color", Look.lin3(Look.col(e.color)))
	m.set_shader_parameter("color2", Look.lin3(Look.col(e.color2)))
	m.set_shader_parameter("color3", Look.lin3(Look.col(e.get("color3", "2e2a22"))))
	m.set_shader_parameter("fabric", FABRIC.get(e.fabric, 0))
	m.set_shader_parameter("pattern", PATTERN.get(e.get("pattern", ""), 0))
	var ax := []
	for l: Array in _limbs():
		ax.append(l[0])
		ax.append(l[1])
	m.set_shader_parameter("axes", PackedVector3Array(ax))
	m.set_shader_parameter("metres", item(e.item).metres)
	m.set_shader_parameter("wear", e.get("wear", 0.3))
	m.set_shader_parameter("dirt", maxf(e.get("dirt", 0.0), r.skin.dirt * 0.7))
	m.set_shader_parameter("wet", e.get("wet", 0.0))
	return m

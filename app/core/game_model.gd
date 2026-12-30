extends Node
## Makes a light model for games out of a figure: detail levels, four bones per point, baked pictures, hair as cards.
## LOD0 close, LOD1 some metres, LOD2 across the street (LOD3 far away (two draw calls each).

const Bake := preload("bake.gd")
const Hair := preload("hair.gd")
const Look := preload("look.gd")
const Cloth := preload("cloth.gd")
const BodyData := preload("body_data.gd")
const Motion := preload("motion.gd")

## share of the triangles, level of the stored skin meshes, hair cards, expressions
const LEVELS := [
	{skin = {head = 0, body = 1, mouth = 1, teeth = 1, eye = 1}, cloth = 0.5, cards = 0.9, lash = true, shapes = true, atlas = false},
	{skin = {head = 1, body = 2, mouth = 2, teeth = 2, eye = 2}, cloth = 0.17, cards = 0.35, lash = true, shapes = false, atlas = false},
	{skin = {head = 1, body = 3, eye = 3}, cloth = 0.05, cards = 0.12, lash = false, shapes = false, atlas = true},
	{skin = {head = 2, body = 3}, cloth = 0.02, cards = 0.05, lash = false, shapes = false, atlas = true},
]
const DEFAULTS := {texture = 1024, head_texture = 2048, atlas = 1024, levels = 4, expressions = true, bones = 4}

var _baker: Node
var log: Callable = func(_t: String) -> void: pass


func _ready() -> void:
	_baker = Bake.new()
	add_child(_baker)


## Node3D with Skeleton and meshes named Part_LODn; free it when done.
func make(fig: Node3D, options := {}) -> Node3D:
	var opt := DEFAULTS.duplicate()
	opt.merge(options, true)
	var sk: Skeleton3D = fig.skeleton
	var root := Node3D.new()
	root.name = fig.recipe.name.validate_node_name() if fig.recipe.name != "" else "Person"
	var s := Skeleton3D.new()
	s.name = "Skeleton"
	for i in sk.get_bone_count():
		s.add_bone(sk.get_bone_name(i))
	for i in sk.get_bone_count():
		s.set_bone_parent(i, sk.get_bone_parent(i))
		s.set_bone_rest(i, sk.get_bone_rest(i))
	s.motion_scale = sk.motion_scale
	s.reset_bone_poses()
	root.add_child(s)
	s.owner = root
	var tex := await _textures(fig, opt)
	var mats := _materials(fig, tex)
	var atlas := {}
	for l in int(opt.levels):
		var lv: Dictionary = LEVELS[l]
		var parts := _parts(fig, lv, l, opt)
		if lv.atlas:
			if atlas.is_empty():
				atlas = _atlas(fig, parts, tex, int(opt.atlas))
			var one := _merge(parts, atlas, fig, l == 3 and not fig.recipe.hair.style in Hair.FRIZZ)
			_mesh(root, s, fig, "Person_LOD%d" % l, [["person", one, []]], {person = atlas.material}, opt)
			for p: Dictionary in parts:
				if p.kind == "hair":
					_mesh(root, s, fig, "Hair_LOD%d" % l, [[p.name, p.arrays, [], p.get("colored", false)]], mats, opt)
		else:
			var groups := {}
			for p: Dictionary in parts:
				groups.get_or_add(p.node, []).append([p.name, p.arrays, p.get("shapes", []), p.get("colored", false)])
			for g: String in groups:
				_mesh(root, s, fig, "%s_LOD%d" % [g, l], groups[g], mats, opt)
	return root


static func triangles(root: Node, parts := false) -> Dictionary:
	var o := {}
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var l := String(n.name).get_slice("_LOD", 1).to_int()
		var c := 0
		for i in n.mesh.get_surface_count():
			c += n.mesh.surface_get_array_index_len(i) / 3
		o[l] = o.get(l, 0) + c
		if OS.is_stdout_verbose() or parts:
			print("  ", n.name, " ", c)
	return o


# --- parts --------------------------------------------------------------------------------------------------------

func _parts(fig: Node3D, lv: Dictionary, l: int, opt: Dictionary) -> Array:
	var out := []
	for part: String in ["head", "mouth", "teeth", "eye", "body"]:
		if not lv.skin.has(part):
			continue
		var src: Dictionary = fig._surf[part]
		var idx: PackedInt32Array = src.lods[lv.skin[part]]
		if part == "body" and not fig.hidden.is_empty():
			idx = fig._visible(idx, src.point)
		if idx.is_empty():
			continue
		var a: Array = fig._arrays(part)
		if part == "body" and l > 0:
			idx = _far_skin(fig, a, src, idx.size() / 3, l)
		var keep := _used(a, idx)
		if part == "head" and lv.cards > 0.0 and not fig.recipe.hair.style in Hair.FRIZZ:
			a = a.duplicate()
			a[Mesh.ARRAY_VERTEX] = Hair.shell(fig, a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], [0.45, 0.6, 0.75, 0.8][l], a[Mesh.ARRAY_COLOR])
		var p := {name = part, kind = "skin", node = {"body": "Body", "eye": "Eyes"}.get(part, "Face"), arrays = _compact(a, idx, keep)}
		if lv.shapes and opt.expressions and part in ["head", "mouth", "teeth"]:
			p.shapes = _shapes(fig, src.point, keep)
		out.append(p)
	var worn := {}
	for g: MeshInstance3D in fig.clothes:
		worn[String(g.name).trim_prefix("Cloth_")] = true
	for g: MeshInstance3D in fig.clothes:
		var gn := String(g.name).trim_prefix("Cloth_")
		if lv.atlas and ((gn in ["tshirt", "longsleeve", "tanktop", "sweater", "shirt", "bra"] and (worn.has("jacket") or worn.has("blouson"))) or gn in ["shaft", "briefs"] and (worn.has("trousers") or worn.has("jeans") or worn.has("chinos"))):
			continue
		var a: Array = g.mesh.surface_get_arrays(0)
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		if lv.cloth < 1.0:
			idx = simplify(a, maxi([1000, 900, 900, 900][l], int(idx.size() / 3 * lv.cloth)))
			if l > 0:       # big triangles cut across round limbs, so the cloth stands off a little more
				var out_: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var nm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
				for i in out_.size():
					out_[i] += nm[i] * [0.0, 0.0015, 0.0035, 0.007][l]
				a[Mesh.ARRAY_VERTEX] = out_
		if idx.is_empty():
			continue
		out.append({name = String(g.name).trim_prefix("Cloth_"), kind = "cloth", node = "Clothes", arrays = _compact(a, idx, _used(a, idx))})
	if lv.lash:
		var src: Dictionary = fig._surf["lash"]
		var idx: PackedInt32Array = src.lods[mini(l, 1)]
		var a: Array = fig._arrays("lash")
		var keep := _used(a, idx)
		var p := {name = "lash", kind = "lash", node = "Face", arrays = _compact(a, idx, keep)}
		if lv.shapes and opt.expressions:
			p.shapes = _shapes(fig, src.point, keep)
		out.append(p)
	if lv.cards > 0.0:
		var frizz: bool = fig.recipe.hair.style in Hair.FRIZZ
		var c := [] if frizz else Hair.cards(fig, lv.cards, [0.0095, 0.0125, 0.0125, 0.0105][l])
		if not c.is_empty():
			out.append({name = "hair", kind = "hair", node = "Hair", arrays = c})
		if (l < 2 or frizz) and fig.recipe.hair.style not in ["", "none", "bald"]:
			var z := Hair.fuzz(fig, [14, 7, 4, 2][l] if frizz else (7 if l == 0 else 3))
			if not z.is_empty():
				var all: PackedInt32Array = z[Mesh.ARRAY_INDEX]
				out.append({name = "fuzz", kind = "hair", node = "Hair", arrays = _compact(z, all, _used(z, all)), colored = true})
		if l < 2 and fig.recipe.hair.beard not in ["", "none"] and fig.recipe.hair.beard_length > 0.2:
			var b := Hair.beard_cards(fig, 0.6 if l == 0 else 0.25)
			if not b.is_empty():
				out.append({name = "beard", kind = "hair", node = "Hair", arrays = b})
	return out


## Far levels: cuts away covered skin while the mesh is still fine, tucks the rim below the cloth, then makes it coarse.
static func _far_skin(fig: Node3D, a: Array, src: Dictionary, want: int, l: int) -> PackedInt32Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var under := _covered(fig, v, n)
	for i in v.size():
		if (not fig.hidden.is_empty() and fig.hidden[src.point[i]]) or under[i]:
			v[i] -= n[i] * [0.0, 0.007, 0.010, 0.014][l]
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_INDEX] = fig._visible(src.lods[1], src.point)
	return simplify(a, want)


## Skin points with cloth right above them, the ones near a hem included.
static func _covered(fig: Node3D, v: PackedVector3Array, n: PackedVector3Array) -> PackedByteArray:
	const S := 0.02
	var grid := {}
	for g: MeshInstance3D in fig.clothes:
		if String(g.name).trim_prefix("Cloth_") in ["gloves", "shoes", "boots"]:
			continue
		for p: Vector3 in g.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			grid.get_or_add(Vector3i((p / S).floor()), PackedVector3Array()).append(p)
	var o := PackedByteArray()
	o.resize(v.size())
	for i in v.size():
		var c := Vector3i((v[i] / S).floor())
		for k in 27:
			var q: Variant = grid.get(c + Vector3i(k % 3 - 1, k / 3 % 3 - 1, k / 9 - 1))
			if q == null:
				continue
			for p: Vector3 in q:
				var d := p - v[i]
				var h := d.dot(n[i])
				if h > 0.0005 and (d - n[i] * h).length_squared() < 0.00005:
					o[i] = 1
					break
			if o[i]:
				break
	return o


static func _used(a: Array, idx: PackedInt32Array) -> PackedInt32Array:
	var seen := PackedByteArray()
	seen.resize(a[Mesh.ARRAY_VERTEX].size())
	for i in idx:
		seen[i] = 1
	var keep := PackedInt32Array()
	for i in seen.size():
		if seen[i]:
			keep.append(i)
	return keep


## Only the points in keep, four bones each.
static func _compact(a: Array, idx: PackedInt32Array, keep: PackedInt32Array) -> Array:
	var n: int = a[Mesh.ARRAY_VERTEX].size()
	var to := PackedInt32Array()
	to.resize(n)
	for i in keep.size():
		to[keep[i]] = i
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	var t := idx.duplicate()
	for i in t.size():
		t[i] = to[t[i]]
	o[Mesh.ARRAY_INDEX] = t
	if a[Mesh.ARRAY_COLOR] != null:
		var q := PackedColorArray()
		q.resize(keep.size())
		for i in keep.size():
			q[i] = a[Mesh.ARRAY_COLOR][keep[i]]
		o[Mesh.ARRAY_COLOR] = q
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
		var q := PackedVector3Array()
		q.resize(keep.size())
		for i in keep.size():
			q[i] = a[k][keep[i]]
		o[k] = q
	var uv := PackedVector2Array()
	uv.resize(keep.size())
	for i in keep.size():
		uv[i] = a[Mesh.ARRAY_TEX_UV][keep[i]]
	o[Mesh.ARRAY_TEX_UV] = uv
	var per: int = a[Mesh.ARRAY_BONES].size() / n
	var b := PackedInt32Array()
	var w := PackedFloat32Array()
	b.resize(keep.size() * 4)
	w.resize(keep.size() * 4)
	var sb: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var sw: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	for i in keep.size():
		var e := keep[i] * per
		if per == 4:
			for j in 4:
				b[i * 4 + j] = sb[e + j]
				w[i * 4 + j] = sw[e + j]
			continue
		# the four strongest
		var used := 0
		var sum := 0.0
		for j in 4:
			var best := -1
			for q in per:
				if not (used & (1 << q)) and (best < 0 or sw[e + q] > sw[e + best]):
					best = q
			used |= 1 << best
			b[i * 4 + j] = sb[e + best]
			w[i * 4 + j] = sw[e + best]
			sum += sw[e + best]
		for j in 4:
			w[i * 4 + j] /= maxf(sum, 1e-6)
	o[Mesh.ARRAY_BONES] = b
	o[Mesh.ARRAY_WEIGHTS] = w
	return o


## Expressions for the kept points: [[vertices, normals] …] in the order of data.expressions.
func _shapes(fig: Node3D, pts: PackedInt32Array, keep: PackedInt32Array) -> Array:
	if _shape_cache.get("fig") != fig.get_instance_id() or _shape_cache.get("points") != fig.points[100]:
		_shape_cache = {fig = fig.get_instance_id(), points = fig.points[100], list = fig._shape_points(["head", "mouth", "teeth", "lash"])}
	var out := []
	for e: Array in _shape_cache.list:
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		v.resize(keep.size())
		n.resize(keep.size())
		for i in keep.size():
			v[i] = e[0][pts[keep[i]]]
			n[i] = e[1][pts[keep[i]]]
		out.append([v, n, null])
	return out


var _shape_cache := {}


static func simplify(a: Array, want: int) -> PackedInt32Array:
	var im := ImporterMesh.new()
	var q := []
	q.resize(Mesh.ARRAY_MAX)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
		q[k] = a[k]
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, q)
	im.generate_lods(60.0, 60.0, [])
	var best: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in im.get_surface_lod_count(0):
		var l := im.get_surface_lod_indices(0, i)
		if l.size() < best.size() and l.size() / 3 > want * 0.85:
			best = l
	return best


func _mesh(root: Node3D, s: Skeleton3D, fig: Node3D, n: String, surfaces: Array, mats: Dictionary, _opt: Dictionary) -> void:
	var am := ArrayMesh.new()
	var with_shapes := surfaces.any(func(q: Array) -> bool: return not q[2].is_empty())
	if with_shapes:
		am.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
		for e: String in fig.data.expressions:
			am.add_blend_shape(e)
	for q: Array in surfaces:
		var arr: Array = q[1].duplicate()
		if q.size() < 4 or not q[3]:
			arr[Mesh.ARRAY_COLOR] = null      # only needed while building
		_tangents(arr)
		var bs: Array[Array] = []
		if with_shapes:
			for e: Array in q[2]:
				bs.append([e[0], e[1], arr[Mesh.ARRAY_TANGENT]])
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, bs)
		var i := am.get_surface_count() - 1
		am.surface_set_name(i, q[0])
		am.surface_set_material(i, mats[q[0]])
	var mi := MeshInstance3D.new()
	mi.name = n
	am.resource_name = n
	mi.mesh = am
	s.add_child(mi)
	mi.owner = root
	mi.skeleton = NodePath("..")
	mi.skin = _skin(fig, s)


## The root is part of the skin as well, otherwise readers drop it and with it the way a motion covers.
static func _skin(fig: Node3D, s: Skeleton3D) -> Skin:
	var k: Skin = fig.skin.duplicate()
	var r := s.find_bone("Root")
	for i in k.get_bind_count():
		if k.get_bind_bone(i) == r or k.get_bind_name(i) == "Root":
			return k
	k.add_named_bind("Root", s.get_bone_global_rest(r).affine_inverse()) if k.get_bind_name(0) != "" else k.add_bind(r, s.get_bone_global_rest(r).affine_inverse())
	return k


static func _tangents(a: Array) -> void:
	var st := SurfaceTool.new()
	var q := []
	q.resize(Mesh.ARRAY_MAX)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
		q[k] = a[k]
	st.create_from_arrays(q)
	st.generate_tangents()
	var r := st.commit_to_arrays()
	if r[Mesh.ARRAY_VERTEX].size() == a[Mesh.ARRAY_VERTEX].size():
		a[Mesh.ARRAY_TANGENT] = r[Mesh.ARRAY_TANGENT]


# --- pictures -----------------------------------------------------------------------------------------------------

func _textures(fig: Node3D, opt: Dictionary) -> Dictionary:
	var o := {}
	if not Bake.possible():
		return o
	var r: RefCounted = fig.recipe
	var g := Look.grey_share(r)
	var strokes := []
	var hc := Look.hair_color(r.hair, "brow_color")
	var bc := hc * 0.75 if hc.x > 0.1 and r.hair.brow_color == "" else hc
	strokes.append([Hair.strokes(fig, "brow"), bc, 0.62, g * 0.6])
	strokes.append([Hair.strokes(fig, "beard"), Look.hair_color(r.hair) * 0.8, 0.6, g])
	o.head = await _baker.surface(fig._arrays("head"), fig.mats.head, int(opt.head_texture), strokes, {brows = 0.0 if r.photo.has("skin") and r.hair.brows <= 0.0 else 0.5 * r.hair.brows + 0.1, brows_near = 1.0, ground_cover = 0.99, ground_skin = 0.012})
	o.body = await _baker.surface(fig._arrays("body"), fig.mats.body, int(opt.texture), [], {ground_cover = 0.99, ground_skin = 0.012})
	o.eye = await _baker.surface(fig._arrays("eye"), fig.mats.eye, 512)
	o.mouth = await _baker.surface(fig._arrays("mouth"), fig.mats.mouth, 256)
	o.teeth = await _baker.surface(fig._arrays("teeth"), fig.mats.teeth, 256)
	for m: MeshInstance3D in fig.clothes:
		o[String(m.name).trim_prefix("Cloth_")] = await _baker.surface(m.mesh.surface_get_arrays(0), m.mesh.surface_get_material(0), int(opt.texture))
	return o


static func _std(n: String, t: Dictionary, plain: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = n
	if t.is_empty():
		m.albedo_color = plain
		m.roughness = 0.6
		return m
	m.albedo_texture = _pic(t.albedo, n + "_color")
	m.normal_enabled = true
	m.normal_texture = _pic(t.normal, n + "_normal", true)
	var orm := _pic(t.orm, n + "_orm")
	m.roughness_texture = orm
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.ao_enabled = true
	m.ao_texture = orm
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.metallic = 0.0
	m.roughness = 1.0
	return m


static func _pic(im: Image, n: String, normal := false) -> ImageTexture:
	var i := im.duplicate() as Image
	i.generate_mipmaps(normal)
	var t := ImageTexture.create_from_image(i)
	t.resource_name = n
	return t


func _materials(fig: Node3D, tex: Dictionary) -> Dictionary:
	var o := {}
	var sc := Look.skin_color(fig.recipe.skin)
	var skin := Color(sc.x, sc.y, sc.z).linear_to_srgb()
	for n: String in ["head", "body"]:
		o[n] = _std("skin_" + n, tex.get(n, {}), skin)
		o[n].subsurf_scatter_enabled = true
		o[n].subsurf_scatter_strength = 0.35
		o[n].subsurf_scatter_skin_mode = true
		o[n].metallic_specular = 0.42
	o.eye = _std("eye", tex.get("eye", {}), Color(0.75, 0.72, 0.7))
	o.eye.normal_enabled = false
	o.eye.normal_texture = null
	o.eye.roughness_texture = null
	o.eye.roughness = 0.08
	o.mouth = _std("mouth", tex.get("mouth", {}), Color(0.45, 0.2, 0.18))
	o.teeth = _std("teeth", tex.get("teeth", {}), Color(0.8, 0.76, 0.68))
	for m: MeshInstance3D in fig.clothes:
		var n := String(m.name).trim_prefix("Cloth_")
		var c: Vector3 = m.mesh.surface_get_material(0).get_shader_parameter("color")
		o[n] = _std("cloth_" + n, tex.get(n, {}), Color(c.x, c.y, c.z).linear_to_srgb())
		o[n].cull_mode = BaseMaterial3D.CULL_DISABLED
		o[n].metallic_specular = 0.25
	o.hair = _hair_material(fig, "hair")
	o.beard = _hair_material(fig, "beard")
	o.fuzz = _fuzz_material(fig)
	var l := StandardMaterial3D.new()
	l.resource_name = "lash"
	var src := Look.tex("lash").get_image()
	if src.is_compressed():
		src.decompress()
	src.clear_mipmaps()
	src.convert(Image.FORMAT_RGBA8)
	src.resize(1024, 1024)
	var lc: Vector3 = fig.mats.lash.get_shader_parameter("color")
	l.albedo_texture = _pic(_mask(src, Color(lc.x, lc.y, lc.z).linear_to_srgb(), float(fig.mats.lash.get_shader_parameter("strength"))), "lash")
	l.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	l.cull_mode = BaseMaterial3D.CULL_DISABLED
	l.roughness = 0.6
	o.lash = l
	return o


static func _mask(im: Image, c: Color, k: float) -> Image:
	var d := im.get_data()
	var r := int(c.r * 255)
	var g := int(c.g * 255)
	var b := int(c.b * 255)
	for i in range(0, d.size(), 4):
		d[i + 3] = mini(255, int(d[i] * k))
		d[i] = r
		d[i + 1] = g
		d[i + 2] = b
	return Image.create_from_data(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8, d)


static var _dots: Image
static var _rings: Image


## Small curls seen from outside, for frizzy hair in layers.
static func _curls() -> Image:
	if _rings != null:
		return _rings
	var r := RandomNumberGenerator.new()
	r.seed = 9
	var n := 512
	var top := PackedFloat32Array()
	var tint := PackedFloat32Array()
	top.resize(n * n)
	tint.resize(n * n)
	tint.fill(0.35)
	for i in 1500:
		var c := Vector2(r.randf() * n, r.randf() * n)
		var rad := r.randf_range(7.0, 17.0)
		var up := r.randf_range(0.12, 1.0)
		var b := r.randf_range(0.45, 1.0)
		var a0 := r.randf() * TAU
		var turn := r.randf_range(3.0, 6.0)
		var m := int(turn * rad)
		for j in m:
			var q := a0 + turn * j / m
			var p := c + Vector2(cos(q), sin(q) * 0.8) * rad * (1.0 - 0.3 * j / m)
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					var d := Vector2(dx, dy).length() / 2.6
					if d < 1.0:
						var k := posmod(int(p.y) + dy, n) * n + posmod(int(p.x) + dx, n)
						var h := up * (1.0 - d * d * 0.4)
						if h > top[k]:
							top[k] = h
							tint[k] = b * (1.0 - 0.5 * d)
	var by := PackedByteArray()
	by.resize(n * n * 4)
	for i in n * n:
		for j in 3:
			by[i * 4 + j] = int(tint[i] * 255)
		by[i * 4 + 3] = int(top[i] * 255)
	_rings = Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, by)
	return _rings


## Dots of short hairs seen from the end. Alpha: how far up the hair reaches.
static func _fuzz_material(fig: Node3D) -> StandardMaterial3D:
	if _dots == null:
		var r := RandomNumberGenerator.new()
		r.seed = 5
		var n := 512
		var top := PackedFloat32Array()
		var tint := PackedFloat32Array()
		top.resize(n * n)
		tint.resize(n * n)
		tint.fill(0.7)
		for i in 5200:
			var x := r.randi_range(0, n - 1)
			var y := r.randi_range(0, n - 1)
			var up := r.randf_range(0.35, 1.0)
			var b := r.randf_range(0.45, 1.0)
			var len := r.randi_range(3, 7)
			for dy in range(-len, len + 1):
				for dx in range(-3, 4):
					var d := Vector2(dx / 2.6, dy / float(len)).length()
					if d < 1.0:
						var k := posmod(y + dy, n) * n + posmod(x + dx, n)
						var q := up * (1.0 - d * d * 0.55)
						if q > top[k]:
							top[k] = q
							tint[k] = b
		var by := PackedByteArray()
		by.resize(n * n * 4)
		for i in n * n:
			for j in 3:
				by[i * 4 + j] = int(tint[i] * 255)
			by[i * 4 + 3] = int(top[i] * 255)
		_dots = Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, by)
	var c := Look.hair_color(fig.recipe.hair)
	var grey := Look.grey_share(fig.recipe)
	c = c.lerp(Vector3(0.33, 0.325, 0.31), grey * 0.8) * 1.5
	var m := StandardMaterial3D.new()
	m.resource_name = "fuzz"
	m.albedo_texture = _pic(_curls() if fig.recipe.hair.style in Hair.FRIZZ else _dots, "fuzz")
	m.albedo_color = Color(minf(c.x, 1), minf(c.y, 1), minf(c.z, 1)).linear_to_srgb()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.33
	m.roughness = 0.75
	m.metallic_specular = 0.2
	return m


static func _plain(im: Image) -> Image:
	if im.is_compressed():
		im.decompress()
	im.clear_mipmaps()
	im.convert(Image.FORMAT_RGB8)
	return im


## Picture of the locks in the colour of this person. The atlas holds brightness, place along the lock, depth, cover.
static func _hair_material(fig: Node3D, n: String) -> StandardMaterial3D:
	var r: RefCounted = fig.recipe
	var c := Look.hair_color(r.hair)
	var grey := Look.grey_share(r)
	var im := Look.tex("hair_cards").get_image()
	if im.is_compressed():
		im.decompress()
	im.clear_mipmaps()
	im.convert(Image.FORMAT_RGBA8)
	var d := im.get_data()
	var table := PackedByteArray()
	table.resize(256 * 3)
	var table_g := PackedByteArray()
	table_g.resize(256 * 3)
	for i in 256:
		var k := lerpf(0.55, 1.75, i / 255.0)
		var q := Color(minf(c.x * k, 1), minf(c.y * k, 1), minf(c.z * k, 1)).linear_to_srgb()
		var w := Color(0.33 * k, 0.325 * k, 0.31 * k).linear_to_srgb()
		for j in 3:
			table[i * 3 + j] = int(clampf(q[j], 0, 1) * 255)
			table_g[i * 3 + j] = int(clampf(w[j], 0, 1) * 255)
	for i in range(0, d.size(), 4):
		var t := table_g if fposmod(d[i + 2] * 0.6180339, 1.0) < grey else table
		var b := d[i] * 3
		d[i] = t[b]
		d[i + 1] = t[b + 1]
		d[i + 2] = t[b + 2]
	var m := StandardMaterial3D.new()
	m.resource_name = n
	im = Image.create_from_data(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8, d)
	im.fix_alpha_edges()
	m.albedo_texture = _pic(im, n + "_color")
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.33
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.55
	m.metallic_specular = 0.3
	m.normal_enabled = true
	m.normal_texture = _pic(_plain(Look.tex("hair_cards_normal").get_image()), "hair_normal", true)
	m.normal_scale = 1.4
	return m


# --- one picture for far levels -----------------------------------------------------------------------------------

func _atlas(fig: Node3D, parts: Array, tex: Dictionary, size: int) -> Dictionary:
	# the head gets a quarter, the two garments that show most a quarter each, the rest share the last
	var big := []
	var small := []
	for p: Dictionary in parts:
		if p.kind == "cloth" and (p.name in Cloth.TOPS or p.name in Cloth.LEGS):
			big.append([_area(p.arrays), p.name])
		elif p.kind != "hair" and p.name != "head":
			small.append(p.name)
	big.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	while big.size() > 2:
		small.push_front(big.pop_back()[1])
	var cell := {head = Rect2(0, 0, 0.5, 0.5)}
	for i in big.size():
		cell[big[i][1]] = Rect2(0.5 if i == 0 else 0.0, 0.0 if i == 0 else 0.5, 0.5, 0.5)
	for i in small.size():
		var g := 2 if small.size() <= 4 else 3
		cell[small[i]] = Rect2(0.5 + (i % g) * 0.5 / g, 0.5 + (i / g) * 0.5 / g, 0.5 / g, 0.5 / g)
	var o := {cell = cell}
	if tex.is_empty():
		o.material = _std("person", {}, Color(0.5, 0.45, 0.4))
		return o
	var pics := {}
	for k: String in Bake.PASSES:
		var im := Image.create(size, size, false, Image.FORMAT_RGB8)
		im.fill(Color(0.5, 0.5, 1.0) if k == "normal" else Color(0.5, 0.5, 0.5))
		for n: String in cell:
			if not tex.has(n):
				continue
			var q := tex[n][k].duplicate() as Image
			var c: Rect2 = cell[n]
			q.resize(int(c.size.x * size), int(c.size.y * size), Image.INTERPOLATE_LANCZOS)
			im.blit_rect(q, Rect2i(Vector2i.ZERO, q.get_size()), Vector2i(c.position * size))
		pics[k] = im
	o.material = _std("person", pics, Color.WHITE)
	o.material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return o


static func _area(a: Array) -> float:
	var s := 0.0
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var t: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in range(0, t.size(), 3):
		s += (v[t[i + 1]] - v[t[i]]).cross(v[t[i + 2]] - v[t[i]]).length()
	return s


func _merge(parts: Array, atlas: Dictionary, fig: Node3D, shell: bool) -> Array:
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var b := PackedInt32Array()
	var w := PackedFloat32Array()
	var ix := PackedInt32Array()
	for p: Dictionary in parts:
		if p.kind == "hair" or not atlas.cell.has(p.name):
			continue
		var c: Rect2 = atlas.cell[p.name]
		var base := v.size()
		if p.name == "head" and shell:
			v.append_array(Hair.shell(fig, p.arrays[Mesh.ARRAY_VERTEX], p.arrays[Mesh.ARRAY_NORMAL], 0.85, p.arrays[Mesh.ARRAY_COLOR]))
		else:
			v.append_array(p.arrays[Mesh.ARRAY_VERTEX])
		n.append_array(p.arrays[Mesh.ARRAY_NORMAL])
		for q: Vector2 in p.arrays[Mesh.ARRAY_TEX_UV]:
			uv.append(c.position + Vector2(fposmod(q.x, 1.0) if absf(q.x - 0.5) > 0.5001 else q.x, clampf(q.y, 0, 1)) * c.size)
		b.append_array(p.arrays[Mesh.ARRAY_BONES])
		w.append_array(p.arrays[Mesh.ARRAY_WEIGHTS])
		for i: int in p.arrays[Mesh.ARRAY_INDEX]:
			ix.append(i + base)
	o[Mesh.ARRAY_VERTEX] = v
	o[Mesh.ARRAY_NORMAL] = n
	o[Mesh.ARRAY_TEX_UV] = uv
	o[Mesh.ARRAY_BONES] = b
	o[Mesh.ARRAY_WEIGHTS] = w
	o[Mesh.ARRAY_INDEX] = ix
	return o

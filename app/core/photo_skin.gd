extends Node
## Takes the skin out of the pictures: projects them onto the fitted head, takes the light out, blends them and stores one colour map.
## Needs a graphics card, like baking.

const Fit := preload("photo_fit.gd")
const Bake := preload("bake.gd")
const Hair := preload("hair.gd")
const HairMap := preload("hair_map.gd")
const SIZE := 2048
const INNER := [46, 276, 53, 283, 70, 63, 105, 66, 107, 336, 296, 334, 293, 300, 33, 133, 362, 263, 159, 145, 386, 374, 1, 2, 98, 327, 61, 291, 0, 17, 48, 278, 6]
const LIDS := [33, 246, 161, 160, 159, 158, 157, 173, 133, 155, 154, 153, 145, 144, 163, 7, 263, 466, 388, 387, 386, 385, 384, 398, 362, 382, 381, 380, 374, 373, 390, 249]
const COLOURED := [70, 63, 105, 66, 107, 336, 296, 334, 293, 300, 33, 133, 362, 263, 159, 145, 386, 374, 61, 291, 0, 17, 13, 40, 270, 91, 321]
const LIPS := [61, 291, 0, 17, 13, 14, 40, 270, 91, 321]
const CHEEKS := [50, 280, 205, 425, 117, 346, 9, 151, 5, 101, 330, 118, 347, 36, 266]

const SHADER := """shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, shadows_disabled;
uniform sampler2D photo[7] : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D data : filter_nearest, repeat_disable;
uniform vec3 gain[7];
uniform vec3 target = vec3(0.5);
uniform float low[7];
uniform int count = 1;
uniform int rows = 1;
uniform int show = 0;
varying vec4 v[7];
varying vec3 shine[7];
varying float edge;
void vertex() {
	edge = UV2.x;
	POSITION = vec4(UV.x * 2.0 - 1.0, UV.y * 2.0 - 1.0, 0.5, 1.0);
	for (int i = 0; i < 7; i++) {
		v[i] = i < count ? texelFetch(data, ivec2(VERTEX_ID % 1024, i * rows + VERTEX_ID / 1024), 0) : vec4(0.0);
		shine[i] = i < count ? texelFetch(data, ivec2(VERTEX_ID % 1024, (count + i) * rows + VERTEX_ID / 1024), 0).rgb : vec3(0.0);
	}
}
void fragment() {
	vec3 a = vec3(0.0), b = vec3(0.0);
	float wa = 1e-6, wb = 1e-9, top = 0.0;
	for (int i = 0; i < count; i++) {
		if (v[i].z <= 0.001) continue;
		vec3 lo = textureLod(photo[i], v[i].xy, low[i]).rgb + 0.002;
		vec3 hi = (texture(photo[i], v[i].xy).rgb + 0.002) / lo;
		float w = v[i].z;
		float s = pow(w, 6.0);
		vec3 q = max(lo - shine[i], lo * 0.2);
		vec3 least = target / dot(target, vec3(0.3, 0.6, 0.1)) * dot(q, vec3(0.3, 0.6, 0.1)) * 0.8;      // what is left below the shine is skin, never pure red
		q = mix(q, max(q, least), clamp(shine[i].g / lo.g * 8.0, 0.0, 1.0)) * gain[i] / max(v[i].w, 0.05);
		vec3 tint = q / max(target * dot(q, vec3(0.3, 0.6, 0.1)) / dot(target, vec3(0.3, 0.6, 0.1)), vec3(1e-4));
		q *= mix(pow(max(tint, vec3(0.05)), vec3(-0.6)), vec3(1.0), smoothstep(0.55, 1.0, v[i].w));      // light that bounced around in a fold is too red
		a += q * w * w; wa += w * w;
		b += log(hi) * s; wb += s;
		top = max(top, w);
	}
	vec3 c = a / wa * exp(b / wb);
	c = max(mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 1.08), vec3(0.0));      // pictures are developed, our own light develops once more
	if (show == 1) { c = pow(vec3(clamp(top, 0.0, 1.0)), vec3(2.2)); }
	if (show == 2) { c = pow(vec3(edge), vec3(2.2)); }
	ALBEDO = clamp(c, 0.0, 1.0);
}
"""


static func lin(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b)


## images: one per view, as given to the fit. Changes o.recipe: skin map, skin colour, eyes, brows.
func paint(o: Dictionary, views: Array, images: Array) -> void:
	var surf: Dictionary = Fit.surface("head")
	var n: int = surf.point.size()
	var rows := ceili(n / 1024.0)
	var data := PackedFloat32Array()
	data.resize(1024 * rows * views.size() * 2 * 4)      # first place, weight and light of all views, then their shine
	var base: PackedVector3Array = Fit.BodyData.get_one().base
	var on := places()
	var tri: PackedInt32Array = surf.lods[0]
	var got := []
	got.resize(views.size())
	var t := WorkerThreadPool.add_group_task(func(k: int) -> void: got[k] = _one(o, views[k], images[k], on), views.size(), -1, true)
	while not WorkerThreadPool.is_group_task_completed(t):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_group_task_completion(t)
	var th := Thread.new()
	var cut := {}
	th.start(func() -> Dictionary: return HairMap.read(o, views, images, got, cut))
	while th.is_alive():
		await get_tree().process_frame
	o.recipe.photo.hair = th.wait_to_finish()
	o.hair_read = cut
	o.recipe.photo.cut = cut.get("style", "")
	if o.recipe.photo.cut == "bald":
		got[0].bald = true
	if not o.recipe.photo.hair.is_empty():      # no hair painted on the skin: the hair grows there
		var under := HairMap.ground(o.recipe.photo.hair, base.size(), true)
		for g: Dictionary in got:
			for i in n:
				g.weight[i] *= 1.0 - under[surf.point[i]]
	var target: Vector3 = _usual(got[0].tone)
	var rim := _border()
	var open := PackedFloat32Array()      # deep places are darker in every picture, and our light darkens them again
	var free := Hair.light()
	for i in n:
		open.append(lerpf(1.0, smoothstep(-0.25, 0.85, free[surf.point[i]] / 255.0), 0.55))
	# where a picture disagrees with the front one, the front one is right
	for k in range(1, views.size()):
		for i in n:
			if got[0].weight[i] > 0.15 and got[k].weight[i] > 0.0:
				var a: Vector3 = got[0].body[i] / got[0].tone / got[0].shade[i] + Vector3.ONE * 0.02
				var b: Vector3 = got[k].body[i] / got[k].tone / got[k].shade[i] + Vector3.ONE * 0.02
				var d := maxf(absf(log(a.x / b.x)), absf(log(a.y / b.y)))
				got[k].weight[i] *= 1.0 - smoothstep(0.18, 0.5, d) * smoothstep(0.15, 0.4, got[0].weight[i])
	var gains := []
	var lows := []
	var tex := []
	for k in views.size():
		var g: Dictionary = got[k]
		gains.append(target / g.tone)
		var im: Image = images[k].duplicate()
		im.convert(Image.FORMAT_RGB8)
		im.generate_mipmaps()
		tex.append(ImageTexture.create_from_image(im))
		lows.append(maxf(log(views[k].scale * 0.006) / log(2.0), 0.5))      # about six millimetres
		for i in n:
			var at := ((k * rows) * 1024 + i) * 4
			data[at] = g.uv[i].x
			data[at + 1] = g.uv[i].y
			data[at + 2] = g.weight[i] * (1.0 if k == 0 else 0.72) * rim[i]
			data[at + 3] = g.shade[i] * open[i]
			at = ((views.size() + k) * rows * 1024 + i) * 4
			for c in 3:
				data[at + c] = g.shine[i][c]
	while tex.size() < 7:
		tex.append(tex[0])
		gains.append(Vector3.ONE)
		lows.append(3.0)
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.own_world_3d = true
	vp.use_debanding = false
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color.BLACK
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = e
	vp.add_child(we)
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = 4.0
	c.position = Vector3(0, 0, 5)
	vp.add_child(c)
	c.current = true
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var flat := PackedVector3Array()
	flat.resize(n)
	a[Mesh.ARRAY_VERTEX] = flat
	a[Mesh.ARRAY_TEX_UV] = surf.uv
	var side := PackedVector2Array()
	for i in n:
		side.append(Vector2(rim[i], 0.0))
	a[Mesh.ARRAY_TEX_UV2] = side
	a[Mesh.ARRAY_INDEX] = tri
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = SHADER
	m.set_shader_parameter("photo", tex)
	m.set_shader_parameter("data", ImageTexture.create_from_image(Image.create_from_data(1024, rows * views.size() * 2, false, Image.FORMAT_RGBAF, data.to_byte_array())))
	m.set_shader_parameter("gain", PackedVector3Array(gains))
	m.set_shader_parameter("target", target)
	m.set_shader_parameter("low", PackedFloat32Array(lows))
	m.set_shader_parameter("count", views.size())
	m.set_shader_parameter("rows", rows)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = m
	mi.extra_cull_margin = 100.0
	mi.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
	vp.add_child(mi)
	var pic: Array[Image] = []
	for p in 3:
		m.set_shader_parameter("show", p)
		for k in 2:
			vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
		pic.append(vp.get_texture().get_image())
	vp.queue_free()
	var grey := target.dot(Vector3(0.3, 0.6, 0.1))
	target = Vector3.ONE * grey + (target - Vector3.ONE * grey) * 1.08
	var out := _join(pic[0], pic[1], pic[2], target)
	_write(o, views, images, got, target, out, on.scalp)


## Colour and cover in one picture. Beyond the cover the colour runs on softly and ends in the plain skin colour,
## which it has to reach where the body begins.
static func _join(color: Image, cover: Image, edge: Image, target: Vector3) -> Image:
	color.convert(Image.FORMAT_RGBA8)
	cover.convert(Image.FORMAT_L8)
	edge.convert(Image.FORMAT_L8)
	var w := cover.get_data()
	var d := color.get_data()
	var e := edge.get_data()
	var plain := Color(target.x, target.y, target.z).linear_to_srgb()
	var t := [int(plain.r * 255.0), int(plain.g * 255.0), int(plain.b * 255.0)]
	var known := d.duplicate()
	for i in w.size():
		if w[i] > 40:
			known[i * 4 + 3] = 255
		elif e[i] < 30:
			known[i * 4] = t[0]
			known[i * 4 + 1] = t[1]
			known[i * 4 + 2] = t[2]
			known[i * 4 + 3] = 255
		else:
			known.encode_u32(i * 4, 0)
	var size := color.get_width()
	var small := Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, known)
	small.convert(Image.FORMAT_RGBAF)
	while small.get_width() > 256:
		small.shrink_x2()
	var wide := _spread(small.get_data().to_float32_array(), 256, Vector3(plain.r, plain.g, plain.b))
	var far := Image.create_from_data(256, 256, false, Image.FORMAT_RGBAF, wide.to_byte_array())
	far.resize(size, size, Image.INTERPOLATE_CUBIC)
	far.convert(Image.FORMAT_RGBA8)
	var q := far.get_data()
	for i in w.size():
		var a := smoothstep(24.0, 150.0, w[i])
		var b := smoothstep(20.0, 70.0, w[i])
		if b < 1.0:
			for k in 3:
				d[i * 4 + k] = int(lerpf(q[i * 4 + k], d[i * 4 + k], b))
		d[i * 4 + 3] = maxi(int(a * 255.0), 1)      # colour under no cover at all would be thrown away when saving
	return Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, d)


## Fills unknown places (weight in the fourth number, colour times weight in the others) from ever coarser pictures.
static func _spread(p: PackedFloat32Array, n: int, far: Vector3) -> PackedFloat32Array:
	var o := PackedFloat32Array()
	o.resize(n * n * 4)
	var up := PackedFloat32Array()
	var h := n / 2
	if n > 4:
		var c := PackedFloat32Array()
		c.resize(h * h * 4)
		for y in h:
			for x in h:
				var i := (y * h + x) * 4
				var j := (y * 2 * n + x * 2) * 4
				var a := p[j + 3] + p[j + 7] + p[j + n * 4 + 3] + p[j + n * 4 + 7]
				if a > 0.0:
					var k := minf(a, 1.0) / a
					for m in 4:
						c[i + m] = (p[j + m] + p[j + 4 + m] + p[j + n * 4 + m] + p[j + n * 4 + 4 + m]) * k
		up = _spread(c, h, far)
	for y in n:
		for x in n:
			var i := (y * n + x) * 4
			var a := minf(p[i + 3], 1.0)
			var b := [far.x, far.y, far.z]
			if n > 4 and a < 1.0:
				var fx := clampf(x * 0.5 - 0.25, 0.0, h - 1.0)
				var fy := clampf(y * 0.5 - 0.25, 0.0, h - 1.0)
				var x0 := int(fx)
				var y0 := int(fy)
				var x1 := mini(x0 + 1, h - 1)
				var y1 := mini(y0 + 1, h - 1)
				fx -= x0
				fy -= y0
				for m in 3:
					var s := lerpf(lerpf(up[(y0 * h + x0) * 4 + m], up[(y0 * h + x1) * 4 + m], fx), lerpf(up[(y1 * h + x0) * 4 + m], up[(y1 * h + x1) * 4 + m], fx), fy)
					b[m] = lerpf(s, b[m], 0.06)
			for m in 3:
				o[i + m] = p[i + m] + b[m] * (1.0 - a)
			o[i + 3] = 1.0
	return o


static var _rim := PackedFloat32Array()


## 0 where the head surface ends (neck, back of the head), 1 a few centimetres further in.
static func _border() -> PackedFloat32Array:
	if _rim.is_empty():
		var base: PackedVector3Array = Fit.BodyData.get_one().base
		var ids: PackedInt32Array = Fit.surface("head").point
		var body := {}
		for i: int in Fit.surface("body").point:
			body[i] = true
		var seam := PackedVector3Array()
		var chin: float = Fit.marks()[152].y
		for i in ids:
			if body.has(i):
				seam.append(base[i])
		var o := PackedFloat32Array()
		for i in ids:
			var d := INF
			for q in seam:
				d = minf(d, q.distance_squared_to(base[i]))
			# no neck below the chin: there the pictures show shade and collars
			o.append(smoothstep(0.003, 0.032, sqrt(d)) * (1.0 - smoothstep(0.012, 0.045, chin - base[i].y)))
		_rim = o
	return _rim


## 0..1: how close every point lies to some of the marked places.
static func _near(ids: PackedInt32Array, base: PackedVector3Array, marks: PackedVector3Array, which: Array, r: float) -> PackedFloat32Array:
	var o := PackedFloat32Array()
	for i in ids:
		var d := INF
		for j: int in which:
			d = minf(d, base[i].distance_squared_to(marks[j]))
		o.append(1.0 - smoothstep(r * 0.8, r * 1.5, sqrt(d)))
	return o


## Steps from every place of the depth picture to the nearest one beside the head.
static func _outline(depth: PackedFloat32Array, w: int, h: int) -> PackedFloat32Array:
	var o := PackedFloat32Array()
	o.resize(w * h)
	for i in o.size():
		o[i] = 0.0 if depth[i] == -INF else 1e6
	for y in range(1, h):
		for x in range(1, w - 1):
			var i := y * w + x
			o[i] = minf(o[i], minf(minf(o[i - 1], o[i - w]) + 1.0, minf(o[i - w - 1], o[i - w + 1]) + 1.414))
	for y in range(h - 2, -1, -1):
		for x in range(w - 2, 0, -1):
			var i := y * w + x
			o[i] = minf(o[i], minf(minf(o[i + 1], o[i + w]) + 1.0, minf(o[i + w - 1], o[i + w + 1]) + 1.414))
	return o


## Skin colour in a picture, from cheeks, forehead and nose.
static func _cheeks(col: PackedVector3Array, see: PackedFloat32Array) -> Vector3:
	var tab: Array = Fit.table().points[3]
	var some := []
	for k: int in CHEEKS:
		var i: int = tab[0][k * 3]
		if see[i] > 0.25:
			some.append(col[i])
	if some.is_empty():
		return Vector3(0.5, 0.3, 0.22)
	some.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y < b.y)
	return some[some.size() / 2]


static var _on := {}


## What every point of the head surface belongs to, 0..1: inner (marked places, surely face), plain (brows, eyes, lips: colours that say
## nothing about the light), lips, lids, scalp, burns (just below the hairline: what is dark there is hair, not stubble);
## area is its share of the surface.
static func places() -> Dictionary:
	if not _on.is_empty():
		return _on
	var surf: Dictionary = Fit.surface("head")
	var ids: PackedInt32Array = surf.point
	var base: PackedVector3Array = Fit.BodyData.get_one().base
	var marks := Fit.marks()
	var o := {inner = _near(ids, base, marks, INNER, 0.016), plain = _near(ids, base, marks, COLOURED, 0.012), lips = _near(ids, base, marks, LIPS, 0.007)}
	var lids := _near(ids, base, marks, LIDS, 0.006)
	var rim := Hair.rim()
	var all_scalp := Hair.scalp()
	var scalp := PackedFloat32Array()
	var hairy := PackedVector3Array()
	for i in ids.size():
		lids[i] = maxf(lids[i], rim[ids[i]] / 255.0)
		scalp.append(all_scalp[ids[i]] / 255.0)
		if scalp[i] > 0.4 and i % 3 == 0:
			hairy.append(base[ids[i]])
	var burns := PackedFloat32Array()
	for i in ids.size():
		var d := INF
		for q in hairy:
			d = minf(d, q.distance_squared_to(base[ids[i]]))
		burns.append(1.0 - smoothstep(0.018, 0.034, sqrt(d)))
	var area := PackedFloat32Array()
	area.resize(ids.size())
	var tri: PackedInt32Array = surf.lods[0]
	for i in range(0, tri.size(), 3):
		var a := base[ids[tri[i]]]
		var s := (base[ids[tri[i + 1]]] - a).cross(base[ids[tri[i + 2]]] - a).length() / 6.0
		for k in 3:
			area[tri[i + k]] += s
	o.merge({lids = lids, scalp = scalp, burns = burns, area = area})
	_on = o
	return _on


## How much white light every point mirrors, on top of the colour of the skin itself. Skin sends back mostly red, a mirrored lamp or
## window is white: the paler a bright place is, the more of it is shine. The same shine is a fifth of the light on fair skin and more
## than half of it on dark skin; left in the map, it would be painted on as light grey skin, and our own light would shine there again.
## Returns [shine, usual colour of the skin without it].
static func _shine(col: PackedVector3Array, sure: PackedFloat32Array, on: Dictionary, tri: PackedInt32Array, by: Dictionary, tone: Vector3) -> Array:
	var o := PackedVector3Array()
	o.resize(col.size())
	var some := []
	for i in col.size():
		if sure[i] > 0.4:
			some.append(col[i])
	if some.size() < 50:
		return [o, tone]
	some.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y < b.y)
	var usual: float = some[some.size() / 2].y
	some = some.filter(func(c: Vector3) -> bool: return c.y > usual * 0.6 and c.y < usual * 1.1)      # neither shadow nor highlight
	some.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z * b.x < b.z * a.x)
	var hue: Vector3 = some[some.size() / 4]      # the less pale ones: nearly everything shines a little
	hue /= hue.y
	if hue.x - hue.z < 0.2:      # a grey picture tells nothing
		return [o, tone]
	var usually := 0.12 * hue.x / (hue.x - hue.z)      # skin is a little paler here and there without any shine, and most so if it is fair
	for turn in 3:
		for i in col.size():
			var c := col[i]
			var skin := (c.x - c.z) / (hue.x - hue.z)      # c = skin * hue + something white
			var white := c - hue * skin
			var share: float = smoothstep(0.35, 0.6, skin / usual) * (1.0 - on.lips[i]) * (1.0 - smoothstep(0.5, 0.9, on.lids[i]))      # below grey hair, background and the white of the eye there is no skin; lips are pink
			share *= clampf(1.0 - skin * usually / maxf(white.x, 1e-5), 0.0, 1.0)
			share = minf(share, (c.y - usual * 0.8) / maxf(white.y, 1e-5))      # shine only ever adds light
			o[i] = white * share if white.x > 0.0 and white.y > 0.0 and share > 0.0 else Vector3.ZERO
		var dull := []      # what is usual without the shine
		for i in col.size():
			if sure[i] > 0.4:
				dull.append(col[i].y - o[i].y)
		dull.sort()
		usual = dull[dull.size() / 2]
	for turn in 2:      # a little smoother, also across the edges of the layout
		var sum := PackedVector3Array()
		var cnt := PackedFloat32Array()
		sum.resize(o.size())
		cnt.resize(o.size())
		for i in range(0, tri.size(), 3):
			var s := (o[tri[i]] + o[tri[i + 1]] + o[tri[i + 2]]) / 3.0
			for k in 3:
				sum[tri[i + k]] += s
				cnt[tri[i + k]] += 1.0
		for key: Vector3 in by:
			var s := Vector3.ZERO
			var c := 0.0
			for i: int in by[key]:
				s += sum[i]
				c += cnt[i]
			for i: int in by[key]:
				o[i] = s / maxf(c, 1.0)
	return [o, hue * usual]


## One picture: where every point of the head lies in it, how well it is seen there and how the light falls.
static func _one(o: Dictionary, v: Fit.View, im: Image, on: Dictionary) -> Dictionary:
	var tri: PackedInt32Array = Fit.surface("head").lods[0]
	var area: PackedFloat32Array = on.area
	var inner: PackedFloat32Array = on.inner
	var plain: PackedFloat32Array = on.plain
	var scalp: PackedFloat32Array = on.scalp
	var lids: PackedFloat32Array = on.lids
	var burns: PackedFloat32Array = on.burns
	var p := Fit.posed(o, v)
	var n := p.size()
	var pix := PackedVector2Array()
	var cam := PackedVector3Array()
	pix.resize(n)
	cam.resize(n)
	for i in n:
		cam[i] = v.basis * p[i]
		pix[i] = v.pixel(p[i])
	# normals, seen by the camera
	var nor := PackedVector3Array()
	nor.resize(n)
	for i in range(0, tri.size(), 3):
		var a := cam[tri[i]]
		var c := (cam[tri[i + 2]] - a).cross(cam[tri[i + 1]] - a)
		for k in 3:
			nor[tri[i + k]] += c
	var home := {}      # points doubled along the edges of the layout share their normal
	for i in n:
		var key := p[i].snappedf(1e-5)
		home[key] = home.get(key, Vector3.ZERO) + nor[i]
	for i in n:
		nor[i] = home[p[i].snappedf(1e-5)].normalized()
	# what covers what: a small depth picture
	var step := maxf(v.scale * 0.0022, 1.0)
	var w := ceili(v.size.x / step) + 1
	var h := ceili(v.size.y / step) + 1
	var depth := PackedFloat32Array()
	depth.resize(w * h)
	depth.fill(-INF)
	for i in range(0, tri.size(), 3):
		var a := pix[tri[i]] / step
		var b := pix[tri[i + 1]] / step
		var c := pix[tri[i + 2]] / step
		var det := (b - a).cross(c - a)
		if absf(det) < 1e-6:
			continue
		var za := cam[tri[i]].z
		var zb := cam[tri[i + 1]].z
		var zc := cam[tri[i + 2]].z
		for y in range(maxi(0, ceili(minf(a.y, minf(b.y, c.y)))), mini(h - 1, floori(maxf(a.y, maxf(b.y, c.y)))) + 1):
			for x in range(maxi(0, ceili(minf(a.x, minf(b.x, c.x)))), mini(w - 1, floori(maxf(a.x, maxf(b.x, c.x)))) + 1):
				var q := Vector2(x, y) - a
				var s := q.cross(c - a) / det
				var t := (b - a).cross(q) / det
				if s >= 0.0 and t >= 0.0 and s + t <= 1.0:
					var z := za + (zb - za) * s + (zc - za) * t
					if z > depth[y * w + x]:
						depth[y * w + x] = z
	var rim := _outline(depth, w, h)
	var small := im.duplicate() as Image
	small.convert(Image.FORMAT_RGB8)
	var ks := 1.0
	while v.scale * ks * 0.003 > 2.0:      # colours of about three millimetres
		small.resize(small.get_width() / 2, small.get_height() / 2, Image.INTERPOLATE_BILINEAR)
		ks *= 0.5
	var col := PackedVector3Array()
	col.resize(n)
	var see := PackedFloat32Array()
	see.resize(n)
	var edge := PackedFloat32Array()      # 1 at the outline of the head, 0 further in: only there can the background get onto the skin
	edge.resize(n)
	var back := 1.0 / maxf(v.near, 0.05)
	for i in n:
		var q := pix[i]
		if q.x < 2.0 or q.y < 2.0 or q.x > v.size.x - 3.0 or q.y > v.size.y - 3.0:
			continue
		col[i] = lin(small.get_pixel(clampi(int(q.x * ks), 0, small.get_width() - 1), clampi(int(q.y * ks), 0, small.get_height() - 1)))
		var to := (Vector3(-v.shift.x, -v.shift.y, back) - cam[i]).normalized()
		var f := nor[i].dot(to)
		var z := -INF
		var cx := clampi(roundi(q.x / step), 1, w - 2)
		var cy := clampi(roundi(q.y / step), 1, h - 2)
		edge[i] = 1.0 - smoothstep(0.005, 0.012, rim[cy * w + cx] * step / v.scale)
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				z = maxf(z, depth[(cy + dy) * w + cx + dx])
		see[i] = smoothstep(0.12, 0.75, f) * (1.0 - smoothstep(0.003, 0.009, z - cam[i].z - 0.004 * (1.0 - f)))
	var by := {}      # the points at every place: along the edges of the layout there are two
	for i in n:
		by.get_or_add(p[i].snappedf(1e-5), []).append(i)
	var tone := _cheeks(col, see)
	# hair, cloth and background are not skin
	var like := PackedFloat32Array()
	like.resize(n)
	var judge := func(body: PackedVector3Array, tone: Vector3, light: PackedFloat32Array) -> void:
		var grey := Vector2(log(tone.x / tone.y), log(tone.z / tone.y)).length()      # dark skin has deep colours: there is more room up to grey
		var deep := maxf(log(tone.x / tone.z), 0.7)
		for i in n:
			var c := (body[i] / (light[i] if not light.is_empty() else 1.0) + Vector3.ONE * 0.004) / (tone + Vector3.ONE * 0.004)
			var l := log(c.y)
			var e := Vector2(log(c.x) - l, log(c.z) - l).length()
			var s := (1.0 - smoothstep(maxf(0.30, grey * 0.35), maxf(0.65, grey * 0.7), e)) * smoothstep(lerpf(-1.5, -0.85, burns[i]), lerpf(-0.85, -0.5, burns[i]), l) * (1.0 - smoothstep(0.7, 1.2, l))
			var eye := (1.0 - smoothstep(deep * 0.33, deep * 0.65, log(c.z) - log(c.x))) * (1.0 - smoothstep(0.15, 0.4, l)) * smoothstep(-2.2, -1.3, l)      # no white of the eye
			var behind := smoothstep(0.35, 0.6, log(c.z) - log(c.x)) * smoothstep(-1.3, -0.9, l) * edge[i]      # background next to the nose
			like[i] = lerpf(maxf(s, inner[i]) * (1.0 - behind), eye, lids[i])
	judge.call(col, tone, PackedFloat32Array())
	var sure := PackedFloat32Array()
	for i in n:
		sure.append(see[i] * like[i] * (1.0 - plain[i]) * (1.0 - scalp[i]))
	var parts := _shine(col, sure, on, tri, by, tone)
	var shine: PackedVector3Array = parts[0]
	var body := col.duplicate()      # the skin alone
	for i in n:
		body[i] = (col[i] - shine[i]).max(col[i] * 0.1)
	tone = parts[1]
	judge.call(body, tone, PackedFloat32Array())      # a shining forehead is skin, too
	# light: which brightness belongs to which direction of the surface
	var shade := PackedFloat32Array()
	shade.resize(n)
	var x := [PackedFloat64Array(), PackedFloat64Array(), PackedFloat64Array()]
	for turn in 4:
		var m := PackedFloat64Array()
		m.resize(81)
		var y := [PackedFloat64Array(), PackedFloat64Array(), PackedFloat64Array()]
		for k in 3:
			y[k].resize(9)
		var sum := 0.0
		for i in range(0, n, 2):
			var g := see[i] * like[i] * (1.0 - plain[i]) * (1.0 - scalp[i])
			if g < 0.05:
				continue
			var b := _sh(nor[i])
			if turn > 0:
				var f := _at(x[1], b)
				var e: float = (body[i].y - f) / maxf(f, 0.02) / 0.12
				g /= 1.0 + e * e
			sum += g
			for r in 9:
				for q in 9:
					m[r * 9 + q] += b[r] * b[q] * g
				for k in 3:
					y[k][r] += b[r] * body[i][k] * g
		for r in 9:
			m[r * 10] += sum * (1e-4 if r == 0 else 0.012 if r < 4 else 0.03) + 1e-9
		for k in 3:
			x[k] = Fit.solve(m, y[k], 9)
			if x[k].is_empty():
				x[k].resize(9)
				x[k][0] = tone[k]
		if turn == 1:      # now that the light is roughly known: shaded skin is skin, too
			for i in n:
				shade[i] = clampf(_at(x[1], _sh(nor[i])) / maxf(tone.y, 0.01), 0.3, 2.0)
			judge.call(body, tone, shade)
	# the light is taken out, the brightness stays: on average over the skin that is seen, the map is as bright as the picture
	var lit := PackedFloat32Array()
	var whole := 0.0
	var level := 0.0
	for i in n:
		lit.append(maxf(_at(x[1], _sh(nor[i])), 0.0))
		sure[i] = area[i] * see[i] * like[i] * (1.0 - plain[i]) * (1.0 - scalp[i])
		whole += sure[i]
		level += body[i].y * sure[i]
	var mean := maxf(level / maxf(whole, 1e-9), 0.005)
	for turn in 6:
		var sum := 0.0
		for i in n:
			shade[i] = clampf(lit[i] / mean, 0.45, 1.7)
			sum += body[i].y / shade[i] * sure[i]
		if level > 0.0:
			mean *= level / sum
	if whole > 0.0:
		tone = Vector3.ZERO
		for i in n:
			tone += body[i] / shade[i] * (sure[i] / whole)
	# is there hair on the head, and of which colour
	var bare := 0.0
	var seen := 0.0
	var tufts := []
	for i in n:
		if scalp[i] > 0.9 and see[i] > 0.35:
			seen += 1.0
			bare += like[i]
			if like[i] < 0.3:
				tufts.append(col[i])
	var above := _above(small, depth, w, h, step * ks, v.scale * ks, tone)
	var many := tufts.size()
	if many < 40 and above.size() > 15 or many <= 15:      # a few places at the hairline may as well be skin
		tufts = above
	var bald := seen > 20.0 and bare / seen > 0.6 and above.is_empty()
	var tuft := Vector3.ZERO
	if tufts.size() > 15:
		tufts.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y < b.y)
		var middle: float = tufts[tufts.size() / 2].y
		tuft = tufts[int(tufts.size() * lerpf(0.2, 0.65, smoothstep(0.01, 0.06, middle)))]      # shine makes black hair look grey
		tuft = tuft.lerp(Vector3.ONE * tuft.y, 0.15)
	var weight := PackedFloat32Array()
	weight.resize(n)
	for i in n:
		weight[i] = see[i] * like[i] * (1.0 if bald else 1.0 - 0.9 * smoothstep(0.35, 0.9, scalp[i]))
	# soft borders: never more than the neighbours allow
	for turn in 3:
		var lo := weight.duplicate()
		var mid := PackedFloat32Array()
		var cnt := PackedFloat32Array()
		mid.resize(n)
		cnt.resize(n)
		for i in range(0, tri.size(), 3):
			var s := weight[tri[i]] + weight[tri[i + 1]] + weight[tri[i + 2]]
			for k in 3:
				mid[tri[i + k]] += s / 3.0
				cnt[tri[i + k]] += 1.0
		for i in n:
			lo[i] = minf(weight[i], mid[i] / maxf(cnt[i], 1.0) * 1.05)
		for key: Vector3 in by:
			var ids: Array = by[key]
			if ids.size() > 1:
				var s := INF
				for i: int in ids:
					s = minf(s, lo[i])
				for i: int in ids:
					lo[i] = s
		weight = lo
	var uv := PackedVector2Array()
	uv.resize(n)
	for i in n:
		uv[i] = pix[i] / v.size
	return {uv = uv, weight = weight, shade = shade, shine = shine, body = body, tone = tone, bald = bald, bare = bare / seen if seen > 20.0 else 1.0, hair = tuft, tufts = many, col = col, see = see, like = like}


## Colours just above the head that are neither skin nor background: hair standing up. Empty if there is hardly any.
static func _above(small: Image, depth: PackedFloat32Array, w: int, h: int, step: float, scale: float, tone: Vector3) -> Array:
	var iw := small.get_width()
	var ih := small.get_height()
	var tops := []      # highest point of the head in every column
	for x in w:
		for y in h:
			if depth[y * w + x] > -INF:
				tops.append(Vector2(x, y) * step)
				break
	if tops.size() < 10:
		return []
	var back := []
	for k in 12:      # both upper corners of the picture
		for x: int in [1, iw - 2]:
			back.append(lin(small.get_pixel(x, clampi(int(k * ih * 0.03) + 1, 0, ih - 1))))
	var out := []
	var all := 0
	for i in range(int(tops.size() * 0.3), int(tops.size() * 0.7)):
		for up: float in [0.006, 0.012, 0.018]:
			var q: Vector2 = tops[i] - Vector2(0, up * scale)
			if q.x < 0.0 or q.y < 0.0 or q.x >= iw or q.y >= ih:
				continue
			all += 1
			var c := lin(small.get_pixel(int(q.x), int(q.y)))
			var far := INF
			for b: Vector3 in back:
				far = minf(far, absf(log((c.y + 0.004) / (b.y + 0.004))) + Vector2(c.x / (c.y + 0.004) - b.x / (b.y + 0.004), c.z / (c.y + 0.004) - b.z / (b.y + 0.004)).length())
			var t := (c + Vector3.ONE * 0.004) / (tone + Vector3.ONE * 0.004)
			var l := log(t.y)
			if far > 0.35 and (l < -0.8 or absf(l) + Vector2(log(t.x) - l, log(t.z) - l).length() > 0.7):
				out.append(c)
	return out if all > 20 and out.size() > all * 0.5 else []


## How far the hairline has moved back at the temples: the limit that best parts skin from hair in the pictures.
static func _corners(ids: PackedInt32Array, got: Array, scalp: PackedFloat32Array) -> float:
	var hold := Hair.hold()
	var skin := PackedInt32Array()
	var hair := PackedInt32Array()
	skin.resize(64)
	hair.resize(64)
	var sum := 0
	for g: Dictionary in got:
		for i in ids.size():
			if scalp[i] < 0.5 or g.see[i] < 0.3:
				continue
			var k := hold[ids[i]] / 4
			if g.like[i] > 0.6:
				skin[k] += 1
			elif g.like[i] < 0.25:
				hair[k] += 1
				sum += 1
	if sum < 60:
		return -1.0
	var wrong := []
	for t in 33:
		var e := 0
		for k in 60:      # beyond that the hair never leaves
			e += skin[k] if k >= t else hair[k]
		wrong.append(e)
	var enough: float = wrong.min() + 0.08 * wrong.max()
	for t in 33:
		if wrong[t] <= enough:
			return t / 64.0
	return 0.0


static func _sh(d: Vector3) -> PackedFloat64Array:
	return PackedFloat64Array([1.0, d.x, d.y, d.z, d.x * d.y, d.y * d.z, d.x * d.z, d.x * d.x - d.y * d.y, 3.0 * d.z * d.z - 1.0])


static func _at(x: PackedFloat64Array, b: PackedFloat64Array) -> float:
	var s := 0.0
	for i in 9:
		s += x[i] * b[i]
	return s


## A picture that is exposed as usual is right as it is. One that is clearly too dark or too bright for skin of its tint is drawn
## half way to what such skin usually has.
static func _usual(c: Vector3) -> Vector3:
	var Look: GDScript = load("res://core/look.gd")
	var best := INF
	var hit := c
	for i in 101:
		var q: Vector3 = Look.skin_color({melanin = i / 100.0, yellow = 0.0})
		var e := absf(log(c.x / c.y) - log(q.x / q.y)) + 0.6 * absf(log(c.y / c.z) - log(q.y / q.z)) + 0.5 * absf(log(c.y / q.y))
		if e < best:
			best = e
			hit = q
	var off := log(hit.y / maxf(c.y, 0.005))
	return c * exp(0.5 * signf(off) * maxf(absf(off) - 0.35, 0.0))


## Colour of the iris in a picture, from both eyes; black if the eyes are closed or too small.
static func iris(v: Fit.View, im: Image) -> Vector3:
	var some := []
	for e: Array in [[468, 159, 145, 33, 133], [473, 386, 374, 263, 362]]:
		var p := func(i: int) -> Vector2: return Vector2(v.points[i].x, v.points[i].y)
		var c: Vector2 = p.call(e[0])
		var r := 0.0
		for k in 4:
			r += c.distance_to(p.call(e[0] + 1 + k)) / 4.0
		var open: float = p.call(e[1]).distance_to(p.call(e[2])) / maxf(p.call(e[3]).distance_to(p.call(e[4])), 1.0)
		if r < 5.0 or open < 0.16:
			continue
		var top: float = p.call(e[1]).y + r * 0.35
		var low: float = p.call(e[2]).y - r * 0.15
		for y in range(int(maxf(c.y - r, top)), int(minf(c.y + r, low)) + 1):
			for x in range(int(c.x - r), int(c.x + r) + 1):
				var d := Vector2(x, y).distance_to(c) / r
				if d > 0.48 and d < 0.82 and x >= 0 and y >= 0 and x < im.get_width() and y < im.get_height():
					some.append(lin(im.get_pixel(x, y)))
	if some.size() < 12:
		return Vector3.ZERO
	some.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y < b.y)
	var s := Vector3.ZERO
	var a := int(some.size() * 0.3)
	var b := int(some.size() * 0.7)
	for i in range(a, b):
		s += some[i] / (b - a)
	return s


static func _hex(c: Vector3) -> String:
	return Color(clampf(c.x, 0, 1), clampf(c.y, 0, 1), clampf(c.z, 0, 1)).linear_to_srgb().to_html(false)


func _write(o: Dictionary, views: Array, images: Array, got: Array, target: Vector3, out: Image, scalp: PackedFloat32Array) -> void:
	var r: RefCounted = o.recipe
	var Look: GDScript = load("res://core/look.gd")
	var best := INF
	for i in 101:
		var q: Vector3 = Look.skin_color({melanin = i / 100.0, yellow = 0.0})
		var e := absf(log(target.y / q.y)) + 0.3 * absf(log(target.x / q.x))
		if e < best:
			best = e
			r.skin.melanin = i / 100.0
	r.skin.yellow = 0.0
	r.skin.blood = 0.5
	var b: Vector3 = Look.skin_color(r.skin)
	r.skin.shift = [snappedf(target.x / b.x, 0.001), snappedf(target.y / b.y, 0.001), snappedf(target.z / b.z, 0.001)]
	for k: String in ["freckles", "spots", "stubble", "wrinkles", "lip_tint"]:
		r.skin[k] = 0.0
	r.hair.brows = 0.0
	r.skin.oil = 0.38
	var light: Vector3 = target / got[0].tone
	var eye := iris(views[0], images[0])
	if eye != Vector3.ZERO:
		r.eyes.color = _hex(((eye + (eye - Vector3.ONE * eye.y) * 0.25) * light * 1.5).clamp(Vector3.ONE * 0.01, Vector3.ONE * 0.5))
	r.hair.corners = minf(r.hair.corners, 0.12)
	var line := _corners(Fit.surface("head").point, got, scalp)
	if line >= 0.0 and r.sex > 0.3:
		r.hair.corners = clampf(line / maxf(r.sex * clampf((r.age - 15.0) / 14.0, 0.0, 1.0), 0.3), 0.0, 0.5)
	if got[0].bald:
		r.hair.style = "bald"
	else:
		if not r.photo.hair.is_empty():
			r.hair.style = "photo"
			r.hair.length = 1.0
			r.hair.density = 1.0
		elif r.photo.cut != "":
			r.hair.style = r.photo.cut
		elif r.hair.style == "bald":
			r.hair.style = "crop"
		var most: Dictionary = got[0]      # the picture that shows most of the hair
		for g: Dictionary in got:
			if g.hair != Vector3.ZERO and (most.hair == Vector3.ZERO or g.tufts > most.tufts * 1.5):
				most = g
		if most.hair != Vector3.ZERO:
			var c: Vector3 = most.hair * target / most.tone
			c *= 2.5 * pow(c.y, 0.117) * smoothstep(0.002, 0.008, c.y)      # hair shades itself: measured on six known colours
			if r.hair.style == "photo":
				c *= 1.12
			r.hair.color = _hex(c.clamp(Vector3(0.004, 0.0035, 0.003), Vector3.ONE * 0.6))
			r.hair.grey = 0.0
	r.photo.erase("cut")
	if r.photo.hair.is_empty():
		r.photo.erase("hair")
	r.hair.beard = ""
	r.hair.lashes = minf(r.hair.lashes, lerpf(0.8, 0.45, r.sex))
	r.hair.thin = 0.0
	r.photo.skin = Marshalls.raw_to_base64(out.save_webp_to_buffer(true, 0.93))
	r.photo.views = views.size()
	r.photo.tone = [snappedf(target.x, 0.0001), snappedf(target.y, 0.0001), snappedf(target.z, 0.0001)]

extends Node
## Turns the computed materials into ordinary pictures: colour, relief, and occlusion/roughness/metal.
## Every surface is drawn flat over its texture layout by the graphics card, with the same shader that shows it on screen.
## Needs a graphics card; without one (headless) plain colours are used.

const PASSES := ["albedo", "normal", "orm"]

var _vp: SubViewport
static var _shaders := {}


static func possible() -> bool:
	return DisplayServer.get_name() != "headless"


func _ready() -> void:
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.use_debanding = false
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	we.environment = e
	_vp.add_child(we)
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = 4.0
	c.position = Vector3(0, 1, 5)
	_vp.add_child(c)
	c.current = true


## The same shader, unrolled over the texture.
static func _flat(sh: Shader) -> Shader:
	if _shaders.has(sh):
		return _shaders[sh]
	var s := sh.code
	var re := RegEx.create_from_string("render_mode[^;]*;")
	var mode := "render_mode unshaded, cull_disabled, depth_test_disabled, shadows_disabled;"
	s = re.sub(s, mode) if re.search(s) else s.replace("shader_type spatial;", "shader_type spatial;\n" + mode)
	# without light()
	var l := s.find("void light()")
	if l > 0:
		s = s.substr(0, l)
	# what a shader does to the place on screen is of no use here
	s = RegEx.create_from_string("\t// @bake cut[^}]*}").sub(s, "}")
	re = RegEx.create_from_string("void vertex\\(\\)\\s*\\{")
	var put := " POSITION = vec4(UV.x * 2.0 - 1.0, UV.y * 2.0 - 1.0, 0.5, 1.0); "
	if re.search(s):
		s = re.sub(s, "void vertex() {" + put)
	else:
		s = s.replace("void fragment()", "void vertex() {" + put + "}\nvoid fragment()")
	s = s.replace("refract(-VIEW", "refract(-n0")
	var tail := """
	if (bake_pass == 1) { vec3 q = normalize(vec3(%s, 1.0)) * 0.5 + 0.5; ALBEDO = mix(q / 12.92, pow((q + 0.055) / 1.055, vec3(2.4)), step(0.04045, q)); }
	if (bake_pass == 2) { vec3 q = vec3(clamp(AO, 0.0, 1.0), clamp(ROUGHNESS, 0.0, 1.0), 0.0); ALBEDO = mix(q / 12.92, pow((q + 0.055) / 1.055, vec3(2.4)), step(0.04045, q)); }
"""
	s = s.replace("	// @bake slope", tail % "slope").replace("	// @bake flat", tail % "vec2(0.0)")
	s = s.replace("void fragment()", "uniform int bake_pass = 0;\nvoid fragment()")
	var o := Shader.new()
	o.code = s
	_shaders[sh] = o
	return o


## arrays: surface as shown; strokes: [arrays, colour] drawn over the colour picture (brows, beard).
func surface(arrays: Array, mat: ShaderMaterial, size: int, strokes := [], extra := {}) -> Dictionary:
	var am := ArrayMesh.new()
	var a := arrays.duplicate()
	a[Mesh.ARRAY_BONES] = null
	a[Mesh.ARRAY_WEIGHTS] = null
	var flags := 0
	if a[Mesh.ARRAY_CUSTOM0] != null:
		flags = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	if a[Mesh.ARRAY_CUSTOM1] != null:
		flags |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags)
	var m := ShaderMaterial.new()
	m.shader = _flat(mat.shader)
	for u: Dictionary in mat.shader.get_shader_uniform_list():
		var v: Variant = mat.get_shader_parameter(u.name)
		if v != null:
			m.set_shader_parameter(u.name, v)
	for k: String in extra:
		m.set_shader_parameter(k, extra[k])
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = m
	mi.extra_cull_margin = 100.0
	_vp.size = Vector2i(size, size)
	_vp.add_child(mi)
	var over := []
	for st: Array in strokes:
		if st[0].is_empty():
			continue
		var sm := ArrayMesh.new()
		sm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st[0])
		var q := MeshInstance3D.new()
		q.mesh = sm
		var qm := ShaderMaterial.new()
		qm.shader = Shader.new()
		qm.shader.code = "shader_type spatial; render_mode unshaded, cull_disabled, depth_test_disabled, blend_mix; uniform vec3 color; uniform float opacity; uniform float grey; void vertex() { POSITION = vec4(VERTEX.x * 2.0 - 1.0, VERTEX.y * 2.0 - 1.0, 0.4, 1.0); } void fragment() { vec3 c = color * exp((COLOR.r - 0.5) * 0.5); c = mix(c, vec3(0.32, 0.31, 0.30), step(1.0 - grey, fract(COLOR.r * 7.31))); ALBEDO = c; ALPHA = opacity * COLOR.a; }"
		qm.render_priority = 5
		qm.set_shader_parameter("color", st[1])
		qm.set_shader_parameter("opacity", st[2])
		qm.set_shader_parameter("grey", st[3])
		q.material_override = qm
		q.extra_cull_margin = 100.0
		_vp.add_child(q)
		over.append(q)
	var o := {}
	for p in 3:
		m.set_shader_parameter("bake_pass", p)
		for q: MeshInstance3D in over:
			q.visible = p == 0
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		if p == 0:      # shaders and textures arrive with the first picture
			_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
		var im := _vp.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		o[PASSES[p]] = fill(im)
	mi.free()
	for q: MeshInstance3D in over:
		q.free()
	return o


## Grows the colours into the empty space around the islands, so nothing bleeds in at a distance.
static func fill(im: Image) -> Image:
	var n := im.get_width()
	var levels: Array[Image] = [im]
	var a := im.duplicate() as Image
	a.premultiply_alpha()
	var s := n
	while s > 4:
		s /= 2
		a = a.duplicate()
		a.resize(s, s, Image.INTERPOLATE_BILINEAR)
		levels.append(a)
	# the coarse pictures: colour divided by cover
	var base := _solid(levels[-1])
	var mean := levels[-1].duplicate() as Image
	mean.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
	var m := _solid(mean).get_pixel(0, 0)
	for y in base.get_height():
		for x in base.get_width():
			if base.get_pixel(x, y).a < 0.5:
				base.set_pixel(x, y, m)
	for i in range(levels.size() - 2, -1, -1):
		var l := levels[i]
		base.resize(l.get_width(), l.get_height(), Image.INTERPOLATE_BILINEAR)
		var q := _solid(l) if i > 0 else l
		base.blend_rect(q, Rect2i(0, 0, l.get_width(), l.get_height()), Vector2i.ZERO)
	base.convert(Image.FORMAT_RGB8)
	return base


## Premultiplied picture -> full colours; covered where at least a little was there.
static func _solid(im: Image) -> Image:
	var d := im.get_data()
	var o := PackedByteArray()
	o.resize(d.size())
	for i in range(0, d.size(), 4):
		var a := d[i + 3]
		if a > 3:
			o[i] = mini(255, d[i] * 255 / a)
			o[i + 1] = mini(255, d[i + 1] * 255 / a)
			o[i + 2] = mini(255, d[i + 2] * 255 / a)
			o[i + 3] = 255
	return Image.create_from_data(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8, o)

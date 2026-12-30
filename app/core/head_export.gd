extends Node
## Gives only the head to a game that has bodies and clothes of its own: points after the fit, surfaces with their places in the
## picture, expressions as offsets, skin picture and relief. docs/kopf_ausgeben.md describes the files.
## Needs a graphics card, like baking.

const BodyData := preload("body_data.gd")
const Bake := preload("bake.gd")
const Look := preload("look.gd")
const Figure := preload("figure.gd")
const Recipe := preload("recipe.gd")
const VERSION := 1
const SHARED := "shared.bin"
const MOUTH := "mouth.png"


## One file: length of the description, the description (JSON), then plain blocks one after the other. blocks: [name, packed array].
static func write(path: String, info: Dictionary, blocks: Array) -> Error:
	var d := info.duplicate()
	d.format = "menschenwerkstatt-head"
	d.version = VERSION
	d.blocks = {}
	var at := 0
	for b: Array in blocks:
		var raw: PackedByteArray = b[1].to_byte_array()
		d.blocks[b[0]] = [at, raw.size(), "int32" if b[1] is PackedInt32Array else "float32"]
		at += raw.size()
	var text := JSON.stringify(d).to_utf8_buffer()
	while text.size() % 4 != 0:      # so that the numbers start at a multiple of four
		text.append(32)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_32(text.size())
	f.store_buffer(text)
	for b: Array in blocks:
		f.store_buffer(b[1].to_byte_array())
	return f.get_error()


## Reads such a file again: the description, with data = {name: numbers}.
static func read(path: String) -> Dictionary:
	var raw := FileAccess.get_file_as_bytes(path)
	if raw.size() < 8:
		return {}
	var n := raw.decode_u32(0)
	if n > raw.size() - 4:
		return {}
	var d: Variant = JSON.parse_string(raw.slice(4, 4 + n).get_string_from_utf8())
	if not d is Dictionary or d.get("format", "") != "menschenwerkstatt-head":
		return {}
	d.data = {}
	for k: String in d.blocks:
		var b: Array = d.blocks[k]
		var part := raw.slice(4 + n + int(b[0]), 4 + n + int(b[0]) + int(b[1]))
		d.data[k] = part.to_int32_array() if b[2] == "int32" else part.to_float32_array()
	return d


## What all heads have in common. The surface "head" is only the front: skull, back of the head and neck are part of the surface
## "body", there they are the triangles whose points all belong to the head. They are given once more on their own as "skull".
func shared(dir: String) -> Error:
	var b := BodyData.get_one()
	var fig: Node3D = _figure(Recipe.new())
	var list := []
	var blocks := [["base", b.base]]
	for s: Dictionary in b.surfaces:
		if s.point.is_empty():
			continue
		var tri: PackedInt32Array = s.lods[1] if s.name in ["mouth", "teeth", "lash"] and not s.lods[1].is_empty() else s.lods[0]
		_surface(list, blocks, s.name, s.point, s.uv, fig._color(s.name), tri)
		if s.name == "body":
			var new := {}
			var pt := PackedInt32Array()
			var uv := PackedVector2Array()
			var c := PackedColorArray()
			var t := PackedInt32Array()
			var all: PackedColorArray = fig._color("body")
			for i in range(0, tri.size(), 3):
				if s.point[tri[i]] >= b.head_count or s.point[tri[i + 1]] >= b.head_count or s.point[tri[i + 2]] >= b.head_count:
					continue
				for k in 3:
					var q := tri[i + k]
					if not new.has(q):
						new[q] = pt.size()
						pt.append(s.point[q])
						uv.append(s.uv[q])
						c.append(all[q])
					t.append(new[q])
			_surface(list, blocks, "skull", pt, uv, c, t)
	for e: String in b.expressions:
		var v := PackedVector3Array()
		v.resize(b.count)
		var t: Array = b.target("expr/" + e)
		for i in t[0].size():
			v[t[0][i]] = t[1][i]
		blocks.append(["expression/" + e, v])
	var bake := Bake.new()      # inside of the mouth on the left, teeth on the right
	add_child(bake)
	Look.apply(fig.mats, fig.recipe)
	var both := Image.create_empty(1024, 512, false, Image.FORMAT_RGB8)
	for i in 2:
		var n: String = ["mouth", "teeth"][i]
		var o: Dictionary = await bake.surface(fig._arrays(n), fig.mats[n], 512)
		o.albedo.convert(Image.FORMAT_RGB8)
		both.blit_rect(o.albedo, Rect2i(0, 0, 512, 512), Vector2i(i * 512, 0))
	bake.free()
	fig.free()
	var e := both.save_png(dir.path_join(MOUTH))
	return e if e != OK else write(dir.path_join(SHARED), {points = b.count, head_points = b.head_count, surfaces = list, expressions = b.expressions}, blocks)


static func _surface(list: Array, blocks: Array, n: String, pt: PackedInt32Array, uv: PackedVector2Array, c: PackedColorArray, t: PackedInt32Array) -> void:
	list.append({name = n, points = pt.size(), triangles = t.size() / 3})
	blocks.append([n + "/point", pt])
	blocks.append([n + "/uv", uv])
	blocks.append([n + "/color", c])
	blocks.append([n + "/triangle", t])


## One head: NAME.bin (points), NAME_color.png, NAME_normal.png, NAME_orm.png. Hair and beard are left to the game.
func person(from: RefCounted, dir: String, n: String, size := 1024) -> Error:
	var r: RefCounted = from.copy()
	r.hair.style = "bald"
	r.hair.beard = ""
	r.skin.stubble = 0.0
	var fig := _figure(r)
	var bake := Bake.new()
	add_child(bake)
	var o: Dictionary = await bake.surface(fig._arrays("head"), fig.mats.head, mini(size * 2, 4096), [], {brows_near = 1.0, ground_cover = 0.0})
	bake.free()
	var e := OK
	for k: Array in [["albedo", "color"], ["normal", "normal"], ["orm", "orm"]]:
		var im: Image = o[k[0]]
		im.resize(size, size, Image.INTERPOLATE_LANCZOS)
		im.convert(Image.FORMAT_RGB8)
		if e == OK:
			e = im.save_png(dir.path_join("%s_%s.png" % [n, k[1]]))
	var c: Vector3 = Look.skin_color(r.skin)
	if e == OK:
		e = write(dir.path_join(n + ".bin"), {name = r.name, expression = r.expression, skin = [c.x, c.y, c.z], eyes = r.eyes.color, hair = r.hair.color}, [["points", fig.points]])
	fig.free()
	return e


func _figure(r: RefCounted) -> Node3D:
	r.outfit = ["underwear"]      # shoes would lift the points
	var f := Figure.new()
	f.with_shapes = false
	add_child(f)
	f.build(r)
	return f

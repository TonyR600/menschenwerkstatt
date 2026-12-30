extends RefCounted
## A person from pictures: find the faces, bend the head, take over the skin. One picture from the front is enough, more make it better.
## A sheet with several views of the same person counts as several pictures.

const Net := preload("face_net.gd")
const Fit := preload("photo_fit.gd")
const SkinMap := preload("photo_skin.gd")
const MOST := 7


## Loads a picture the right way up. Returns {image, focal} (focal length in pixels, 0 if unknown) or {error}
static func load_picture(path: String) -> Dictionary:
	var raw := FileAccess.get_file_as_bytes(path)
	if raw.is_empty():
		return {error = "missing"}
	var im := Image.new()
	var e := ERR_FILE_UNRECOGNIZED
	if raw.size() > 12:
		if raw[0] == 0xFF and raw[1] == 0xD8:
			e = im.load_jpg_from_buffer(raw)
		elif raw[0] == 0x89 and raw[1] == 0x50:
			e = im.load_png_from_buffer(raw)
		elif raw.slice(8, 12).get_string_from_ascii() == "WEBP":
			e = im.load_webp_from_buffer(raw)
	if e != OK or im.is_empty():
		return {error = "format"}
	var x := _exif(raw) if raw[0] == 0xFF else {}
	match int(x.get("turn", 1)):
		3:
			im.rotate_180()
		6:
			im.rotate_90(CLOCKWISE)
		8:
			im.rotate_90(COUNTERCLOCKWISE)
	im.convert(Image.FORMAT_RGB8)
	var most := maxi(im.get_width(), im.get_height())
	if most > 4096:
		im.resize(im.get_width() * 4096 / most, im.get_height() * 4096 / most, Image.INTERPOLATE_LANCZOS)
	var f: float = x.get("focal35", 0.0)
	return {image = im, focal = f / 43.27 * Vector2(im.get_size()).length() if f > 0.0 else 0.0}


## Direction of the camera and focal length (35 mm film) from the head of a JPEG.
static func _exif(b: PackedByteArray) -> Dictionary:
	var o := {}
	var i := 2
	while i + 10 < b.size() and b[i] == 0xFF and b[i + 1] != 0xDA:
		var n := b[i + 2] * 256 + b[i + 3]
		if b[i + 1] == 0xE1 and b.slice(i + 4, i + 8).get_string_from_ascii() == "Exif":
			var t := i + 10
			var big := b[t] == 0x4D
			var u16 := func(a: int) -> int:
				if a + 2 > b.size():
					return 0
				return b[a] * 256 + b[a + 1] if big else b[a] + b[a + 1] * 256
			var u32 := func(a: int) -> int:
				return u16.call(a) * 65536 + u16.call(a + 2) if big else u16.call(a) + u16.call(a + 2) * 65536
			var todo := [t + u32.call(t + 4)]
			var seen := 0
			while not todo.is_empty() and seen < 3:
				seen += 1
				var d: int = todo.pop_back()
				for k: int in mini(u16.call(d), 200):
					var a := d + 2 + k * 12
					match u16.call(a):
						0x0112:
							o.turn = u16.call(a + 8)
						0x8769:
							todo.append(t + u32.call(a + 8))
						0xA405:
							o.focal35 = float(u16.call(a + 8))
			return o
		i += 2 + n
	return o


## All faces in a list of pictures: [{image, face, points, score, focal, from}], the one seen most from the front comes first.
static func look(paths: Array, note := Callable()) -> Dictionary:
	var all := []
	var bad := []
	for i in paths.size():
		if note.is_valid():
			note.call(float(i) / paths.size())
		var p := load_picture(paths[i])
		if p.has("error"):
			bad.append([paths[i], p.error])
			continue
		var n := 0
		var found := Net.find(p.image)
		var most := 0.0
		for f: Dictionary in found:
			most = maxf(most, f.box.size.x)
		var taken := []
		for f: Dictionary in found:
			if f.box.size.x < most * 0.45:      # somebody in the background
				continue
			if taken.any(func(b: Rect2) -> bool: return b.grow(b.size.x * 0.25).intersects(f.box)):      # the same head once more, or a face seen in the hair
				continue
			taken.append(f.box)
			var q := Net.points(p.image, f)
			if q.score < 0.5:      # from the side the points fail; the outline is enough
				q.at = f.box.get_center()
				q.side = f.box.size.x * 1.75
				var c := _cut_out(p, q, paths[i])
				var line := Fit.profile(c.image, f.nose.x < f.box.get_center().x)
				if not line.is_empty():
					c.outline = line
					c.guess = f.box.size.x * c.zoom / 0.155      # pixels per metre, roughly
					all.append(c)
					n += 1
				continue
			n += 1
			var c := _cut_out(p, q, paths[i])
			if _side({points = q.points}) > 0.35:      # turned: the edge of the face against the background helps
				c.line = Fit.profile(c.image, q.points[1].x < (q.points[234].x + q.points[454].x) * 0.5)
			all.append(c)
		if n == 0:
			bad.append([paths[i], "no face"])
	return {faces = all, bad = bad}


## Only the head with some space around it, so that large pictures and sheets stay cheap.
static func _cut_out(p: Dictionary, q: Dictionary, from: String) -> Dictionary:
	var im: Image = p.image
	var r := Rect2(q.at - Vector2.ONE * q.side * 0.95, Vector2.ONE * q.side * 1.9).intersection(Rect2(Vector2.ZERO, im.get_size()))
	var ri := Rect2i(r)
	var part := im.get_region(ri)
	var pts := PackedVector3Array()
	var k := 1.0
	var most := maxi(ri.size.x, ri.size.y)
	if most > 2048:
		k = 2048.0 / most
		part.resize(int(ri.size.x * k), int(ri.size.y * k), Image.INTERPOLATE_LANCZOS)
	for v: Vector3 in q.points:
		pts.append(Vector3((v.x - ri.position.x) * k, (v.y - ri.position.y) * k, v.z * k))
	return {image = part, points = pts, score = q.score, focal = p.focal * k, from = from, zoom = k}


static func views_of(faces: Array) -> Array:
	return faces.map(func(f: Dictionary) -> RefCounted:
		var v := Fit.View.new()
		v.points = f.points
		v.size = Vector2(f.image.get_size())
		v.focal = f.focal
		v.line = f.get("line", {})
		v.image = f.image
		if f.has("outline"):
			v.outline = f.outline
			v.line = f.outline
			v.scale = f.guess
		return v)


## Makes the person. recipe gives sex, age and body; note(0..1) reports progress. Needs a node in the tree for the graphics card.
static func make(node: Node, recipe: RefCounted, faces: Array, note := Callable()) -> Dictionary:
	if faces.is_empty():
		return {error = "no face"}
	var views := views_of(faces)
	# rough directions first: the most frontal picture leads
	var tab: Array = Fit.table().points[3]
	var order := range(faces.size())
	order.sort_custom(func(a: int, b: int) -> bool: return _side(faces[a]) < _side(faces[b]))
	order = order.slice(0, MOST)
	var vs := order.map(func(i: int) -> RefCounted: return views[i])
	var ims := order.map(func(i: int) -> Image: return faces[i].image)
	for i in range(1, vs.size()):
		vs[i].weight = 0.6
	var o := {}
	var th := Thread.new()
	th.start(func() -> Dictionary: return Fit.fit(recipe, vs))
	while th.is_alive():
		if note.is_valid():
			note.call(-1.0)
		await node.get_tree().process_frame
	o = th.wait_to_finish()
	if o.is_empty():
		return {error = "no front"}
	for i in range(vs.size() - 1, -1, -1):      # pictures that did not fit
		if vs[i] not in o.views:
			vs.remove_at(i)
			ims.remove_at(i)
			order.remove_at(i)
	o.recipe.photo = {push = Fit.rest(o, vs)}
	for k: String in ["eyeBlink_L", "eyeBlink_R", "eyeWide_L", "eyeWide_R"]:      # how far the lids open belongs to the person, a smile does not
		var w: float = vs[0].face[Fit.LOCAL.find(k)]
		if w > 0.04:
			o.recipe.expression[k] = snappedf(minf(w, 0.35), 0.01)
	var skin := SkinMap.new()
	node.add_child(skin)
	await skin.paint(o, vs, ims)
	skin.queue_free()
	var doubt := false      # do all pictures show the same head?
	for v: Fit.View in vs:
		doubt = doubt or v.error > 3.4
	return {recipe = o.recipe, views = vs, order = order, fit = o, doubt = doubt}


## Takes everything that came from pictures out of a person again.
static func clear(r: RefCounted) -> void:
	r.photo = {}
	if r.hair.style == "photo":
		r.hair.style = "crop"
	r.expression = {}
	r.skin.erase("shift")
	r.skin.oil = 0.5
	r.skin.spots = 0.3
	r.skin.wrinkles = -1.0
	r.hair.brows = 0.6
	if String(r.hair.color).is_valid_html_color():
		r.hair.color = "brown"
	if String(r.eyes.color).is_valid_html_color():
		r.eyes.color = "brown"


## How far the nose lies out of the middle between the outer corners of the eyes: 0 from the front.
static func _side(f: Dictionary) -> float:
	if f.has("outline"):
		return 100.0
	var p: PackedVector3Array = f.points
	var across := Vector2(p[263].x - p[33].x, p[263].y - p[33].y).normalized()      # flat, as in the picture: depth would hide the turn
	var a := absf(Vector2(p[1].x - p[33].x, p[1].y - p[33].y).dot(across))
	var b := absf(Vector2(p[263].x - p[1].x, p[263].y - p[1].y).dot(across))
	return absf(log(maxf(a, 1.0) / maxf(b, 1.0)))

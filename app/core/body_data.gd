extends RefCounted
## Reads body.mwd: base shape, sliders, expressions, skin weights and triangles.
## Sliders are unpacked when first used and then kept.

const PATH := "res://data/body.mwd"

static var _one: RefCounted

var head: Dictionary
var count := 0        ## points of the full set (scan head parts, then the body cage)
var head_count := 0   ## the first points belong to the scan head
var base: PackedVector3Array
var bones: PackedStringArray
var bone_ids: PackedByteArray      ## 8 per point
var bone_weights: PackedFloat32Array
var part_ids: PackedByteArray      ## the same as the garments were cut with: tells arm from trunk
var part_weights: PackedFloat32Array
var surfaces: Array[Dictionary] = []   ## name, point, uv, lods
var expressions: PackedStringArray
var _calm: PackedFloat32Array    ## 0 where head and body meet, 1 three centimetres away: expressions must not open the seam
var _start := 0
var _file: PackedByteArray
var _idx := {}
var _off := {}
var _lock := Mutex.new()


static func get_one() -> RefCounted:
	if _one == null:
		_one = new()
		_one.load_file(PATH)
	return _one


func load_file(path: String) -> void:
	_file = FileAccess.get_file_as_bytes(path)
	assert(_file.size() > 8 and _file.slice(0, 4).get_string_from_ascii() == "MWD1", "body.mwd is missing or damaged")
	var n := _file.decode_u32(4)
	head = JSON.parse_string(_file.slice(8, 8 + n).get_string_from_utf8())
	_start = 8 + n
	count = int(head.count[0])
	head_count = int(head.count[1])
	base = _block(head.base).to_vector3_array()
	bones = PackedStringArray(head.weight_bones)
	expressions = PackedStringArray(head.expressions)
	bone_ids = _block(head.weights[0])
	var w := _block(head.weights[1])
	bone_weights.resize(count * 8)
	for i in count * 8:
		bone_weights[i] = w.decode_u16(i * 2) / 65535.0
	part_ids = bone_ids
	part_weights = bone_weights
	if head.has("weights_mh"):
		part_ids = _block(head.weights_mh[0])
		w = _block(head.weights_mh[1])
		part_weights = PackedFloat32Array()
		part_weights.resize(count * 8)
		for i in count * 8:
			part_weights[i] = w.decode_u16(i * 2) / 65535.0
	for s: Dictionary in head.surfaces:
		var d := {name = s.name, point = _block(s.point).to_int32_array(), uv = _block(s.uv).to_vector2_array(), lods = []}
		for l: Array in s.lods:
			d.lods.append(_block(l.slice(1)).to_int32_array() if int(l[0]) > 0 else PackedInt32Array())
		surfaces.append(d)
	_find_seam()


func _find_seam() -> void:
	const FAR := 0.03
	_calm.resize(count)
	_calm.fill(1.0)
	var used := {}
	var points := {}
	for s in surfaces:
		if s.name in ["head", "body"]:
			points[s.name] = s.point
	for i: int in points.body:
		used[i] = true
	var cells := {}      # seam points in cubes of three centimetres
	for i: int in points.head:
		if used.has(i):
			cells.get_or_add(Vector3i((base[i] / FAR).floor()), []).append(base[i])
	for i: int in points.head:
		var c := Vector3i((base[i] / FAR).floor())
		var d := FAR * FAR
		for x in range(-1, 2):
			for y in range(-1, 2):
				for z in range(-1, 2):
					for q: Vector3 in cells.get(c + Vector3i(x, y, z), []):
						d = minf(d, q.distance_squared_to(base[i]))
		_calm[i] = smoothstep(0.0, FAR, sqrt(d))


func _block(r: Array) -> PackedByteArray:
	var a := _start + int(r[0])
	return _file.slice(a, a + int(r[1])).decompress(int(r[2]), FileAccess.COMPRESSION_DEFLATE)


func has_target(n: String) -> bool:
	return head.targets.has(n)


## Unpacks one slider: point numbers and offsets in metres. Safe to call from several threads.
func target(n: String) -> Array:
	_lock.lock()
	if _idx.has(n):
		var hit := [_idx[n], _off[n]]
		_lock.unlock()
		return hit
	_lock.unlock()
	if not head.targets.has(n):
		return [PackedInt32Array(), PackedVector3Array()]
	var r: Array = head.targets[n]
	var c := int(r[0])
	var s := float(r[1])
	var raw := _block(r.slice(2))
	var idx := PackedInt32Array()
	var off := PackedVector3Array()
	idx.resize(c)
	off.resize(c)
	var o := c * 2
	for i in c:
		idx[i] = raw.decode_u16(i * 2)
		off[i] = Vector3(raw.decode_s16(o), raw.decode_s16(o + 2), raw.decode_s16(o + 4)) * s
		o += 6
	if n.begins_with("expr/"):
		for i in c:
			off[i] *= _calm[idx[i]]
	_lock.lock()
	_idx[n] = idx
	_off[n] = off
	_lock.unlock()
	return [idx, off]


## Adds sliders to a copy of a shape. weights: name -> factor. Uses several threads.
func apply(points: PackedVector3Array, weights: Dictionary) -> PackedVector3Array:
	var names := []
	for n: String in weights:
		if absf(weights[n]) > 1e-5 and head.targets.has(n):
			names.append(n)
	if names.is_empty():
		return points
	var parts := mini(maxi(1, OS.get_processor_count() - 1), ceili(names.size() / 3.0))
	if parts == 1:
		var r := points.duplicate()
		for n: String in names:
			var t := target(n)
			_add(r, t[0], t[1], weights[n])
		return r
	var sums: Array[PackedVector3Array] = []
	sums.resize(parts)
	var job := func(k: int) -> void:
		var acc := PackedVector3Array()
		acc.resize(points.size())
		var i := k
		while i < names.size():
			var t := target(names[i])
			_add(acc, t[0], t[1], weights[names[i]])
			i += parts
		sums[k] = acc
	var g := WorkerThreadPool.add_group_task(job, parts, parts, true)
	WorkerThreadPool.wait_for_group_task_completion(g)
	var out := points.duplicate()
	for a in sums:
		for i in out.size():
			out[i] += a[i]
	return out


static func _add(p: PackedVector3Array, idx: PackedInt32Array, off: PackedVector3Array, w: float) -> void:
	for i in idx.size():
		p[idx[i]] += off[i] * w

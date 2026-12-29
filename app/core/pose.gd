extends RefCounted
## One moment of a motion: turning of every bone, place of hips and ankles. Lengths are in units of the hip height,
## so the same pose fits any body.

var rot: Array[Quaternion] = []     ## order of Motion.bones()
var hips := Vector3.ZERO
var ankle: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var contact := [0.0, 0.0]
var load := [0.0, 0.0]              ## how firmly each foot stands: grows within a tenth of a second after it touched down
var speed := Vector3.ZERO           ## of the ground
var touch := PackedFloat32Array([0, 0, 0, 0, 0])      ## how much a hand lies on: left hip, right hip, both hands on each other, left thigh, right thigh
var place := PackedVector2Array([Vector2.ZERO, Vector2.ZERO])      ## where on the hip: angle round the body from the side to the front, height from hip joint to shoulder
var rest := [null, null]            ## hands that lie somewhere whatever the trunk does: [place and turn seen from the hips (metres), 0..1]


func copy() -> RefCounted:
	var p: RefCounted = get_script().new()
	p.rot = rot.duplicate()
	p.hips = hips
	p.ankle = ankle.duplicate()
	p.contact = contact.duplicate()
	p.load = load.duplicate()
	p.speed = speed
	p.rest = rest.duplicate()
	p.touch = touch.duplicate()
	p.place = place.duplicate()
	return p


## Moves this pose towards another one. mask: weight per bone (or empty), feet: whether legs take part.
func blend(o: RefCounted, w: float, mask := PackedFloat32Array(), feet := true) -> void:
	if w <= 0.0:
		return
	for i in rot.size():
		var k := w if mask.is_empty() else w * mask[i]
		if k > 0.0:
			rot[i] = rot[i].slerp(o.rot[i], k)
	if feet:
		hips = hips.lerp(o.hips, w)
		for i in 2:
			ankle[i] = ankle[i].lerp(o.ankle[i], w)
			contact[i] = lerpf(contact[i], o.contact[i], w)
			load[i] = lerpf(load[i], o.load[i], w)
		speed = speed.lerp(o.speed, w)
	if mask.is_empty():
		lay(o, w, w, w)


## Takes over what the hands of another pose lie on. w: share of the left hand, the right one, both.
func lay(o: RefCounted, left: float, right: float, both: float) -> void:
	for i in 2:
		var k := left if i == 0 else right
		var a: float = touch[i] * (1.0 - k)
		var b: float = o.touch[i] * k
		if a + b > 0.0:
			place[i] = (place[i] * a + o.place[i] * b) / (a + b)
		touch[i] = a + b
		touch[3 + i] = lerpf(touch[3 + i], o.touch[3 + i], k)
		if rest[i] != null or o.rest[i] != null:
			var x: Array = rest[i] if rest[i] != null else [o.rest[i][0], 0.0]
			var y: Array = o.rest[i] if o.rest[i] != null else [x[0], 0.0]
			var all: float = x[1] * (1.0 - k) + y[1] * k
			rest[i] = [(x[0] as Transform3D).interpolate_with(y[0], y[1] * k / all), all] if all > 0.0 else null
	touch[2] = lerpf(touch[2], o.touch[2], both)


## Left and right swapped.
func mirrored(pairs: PackedInt32Array) -> RefCounted:
	var p: RefCounted = copy()
	for i in rot.size():
		var q := rot[pairs[i]]
		p.rot[i] = Quaternion(q.x, -q.y, -q.z, q.w)
	p.hips.x = -hips.x
	p.ankle = [ankle[1] * Vector3(-1, 1, 1), ankle[0] * Vector3(-1, 1, 1)] as Array[Vector3]
	p.contact = [contact[1], contact[0]]
	p.load = [load[1], load[0]]
	p.speed.x = -speed.x
	p.touch = PackedFloat32Array([touch[1], touch[0], touch[2], touch[4], touch[3]])
	p.place = PackedVector2Array([place[1], place[0]])
	for i in 2:
		if rest[1 - i] != null:
			var at: Transform3D = rest[1 - i][0]
			var q := at.basis.get_rotation_quaternion()
			p.rest[i] = [Transform3D(Basis(Quaternion(q.x, -q.y, -q.z, q.w)), at.origin * Vector3(-1, 1, 1)), rest[1 - i][1]]
		else:
			p.rest[i] = null
	return p

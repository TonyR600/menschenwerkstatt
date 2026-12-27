extends RefCounted
## One moment of a motion: turning of every bone, place of hips and ankles. Lengths are in units of the hip height,
## so the same pose fits any body.

var rot: Array[Quaternion] = []     ## order of Motion.bones()
var hips := Vector3.ZERO
var ankle: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var contact := [0.0, 0.0]
var speed := Vector3.ZERO           ## of the ground


func copy() -> RefCounted:
	var p: RefCounted = get_script().new()
	p.rot = rot.duplicate()
	p.hips = hips
	p.ankle = ankle.duplicate()
	p.contact = contact.duplicate()
	p.speed = speed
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
		speed = speed.lerp(o.speed, w)


## Left and right swapped.
func mirrored(pairs: PackedInt32Array) -> RefCounted:
	var p: RefCounted = copy()
	for i in rot.size():
		var q := rot[pairs[i]]
		p.rot[i] = Quaternion(q.x, -q.y, -q.z, q.w)
	p.hips.x = -hips.x
	p.ankle = [ankle[1] * Vector3(-1, 1, 1), ankle[0] * Vector3(-1, 1, 1)] as Array[Vector3]
	p.contact = [contact[1], contact[0]]
	p.speed.x = -speed.x
	return p

extends RefCounted
## Soft change between motions without mixing them: the old movement is not kept, only its difference to the new one,
## which dies away while its speed is respected (after Bollo 2018).

var _last: RefCounted
var _before: RefCounted
var _dt := 0.0
var _off := {}
var _t := 0.0
var _len := 0.0


## Call once when the source changes, before the next step().
func change(to: RefCounted, duration := 0.35) -> void:
	if _last == null:
		return
	_off.clear()
	_t = 0.0
	_len = duration
	var dt := maxf(_dt, 1e-4)
	for i in to.rot.size():
		var d := _vec(_last.rot[i] * to.rot[i].inverse())
		var v := Vector3.ZERO
		if _before != null:
			v = (d - _vec(_before.rot[i] * to.rot[i].inverse())) / dt
		_off[i] = [d, v]
	for k in 3:
		var a: Vector3 = [_last.hips, _last.ankle[0], _last.ankle[1]][k]
		var b: Vector3 = [to.hips, to.ankle[0], to.ankle[1]][k]
		var v := Vector3.ZERO
		if _before != null:
			v = (a - [_before.hips, _before.ankle[0], _before.ankle[1]][k]) / dt
		_off["p%d" % k] = [a - b, v]


func step(p: RefCounted, dt: float) -> RefCounted:
	_t += dt
	if _t < _len and not _off.is_empty():
		for i in p.rot.size():
			var v := _decay(_off[i][0], _off[i][1])
			if v.length() > 1e-5:
				p.rot[i] = (Quaternion(v.normalized(), v.length()) * p.rot[i]).normalized()
		p.hips += _decay(_off.p0[0], _off.p0[1])
		p.ankle[0] += _decay(_off.p1[0], _off.p1[1])
		p.ankle[1] += _decay(_off.p2[0], _off.p2[1])
	_before = _last
	_last = p.copy()
	_dt = dt
	return p


static func _vec(q: Quaternion) -> Vector3:
	if q.w < 0.0:
		q = -q
	var a := q.get_angle()
	return q.get_axis() * a if a > 1e-5 else Vector3.ZERO


func _decay(x0v: Vector3, v0v: Vector3) -> Vector3:
	var x0 := x0v.length()
	if x0 < 1e-6:
		return Vector3.ZERO
	var dir := x0v / x0
	var v0 := minf(v0v.dot(dir), 0.0)
	var t1 := _len
	if v0 < 0.0:
		t1 = minf(t1, -5.0 * x0 / v0)
	if _t >= t1:
		return Vector3.ZERO
	var a0 := maxf((-8.0 * v0 * t1 - 20.0 * x0) / (t1 * t1), 0.0)
	var t2 := t1 * t1
	var a := -(a0 * t2 + 6.0 * v0 * t1 + 12.0 * x0) / (2.0 * t2 * t2 * t1)
	var b := (3.0 * a0 * t2 + 16.0 * v0 * t1 + 30.0 * x0) / (2.0 * t2 * t2)
	var c := -(3.0 * a0 * t2 + 12.0 * v0 * t1 + 20.0 * x0) / (2.0 * t2 * t1)
	return dir * maxf(((((a * _t + b) * _t + c) * _t + a0 * 0.5) * _t + v0) * _t + x0, 0.0)

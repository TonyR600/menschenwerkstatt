extends Camera3D
## Camera that circles around the person.

var target := Vector3(0, 0.95, 0)
var angle := Vector2(0.35, 0.08)
var distance := 6.4
var _t := Vector3(0, 0.95, 0)
var _a := Vector2(0.35, 0.08)
var _d := 6.4


func _init() -> void:
	fov = 24.0
	near = 0.03
	far = 120.0


func view(to: Vector3, dist: float, a: Vector2, at_once := false) -> void:
	target = to
	distance = dist
	angle = a
	if at_once:
		_t = to
		_d = dist
		_a = a
		_place()


func mouse(e: InputEvent, height: float) -> void:
	if e is InputEventMouseMotion:
		if e.button_mask & MOUSE_BUTTON_MASK_LEFT and not e.shift_pressed:
			angle.x -= e.relative.x * 0.006
			angle.y = clampf(angle.y + e.relative.y * 0.005, -0.6, 1.4)
		elif e.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE | MOUSE_BUTTON_MASK_LEFT):
			var k := 2.0 * distance * tan(deg_to_rad(fov) * 0.5) / height
			target += (-basis.x * e.relative.x + basis.y * e.relative.y) * k
			target.y = clampf(target.y, 0.0, 2.4)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(distance * 0.9, 0.25)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(distance / 0.9, 40.0)
	elif e is InputEventMagnifyGesture:
		distance = clampf(distance / e.factor, 0.25, 40.0)


func step(dt: float, follow: Vector3) -> void:
	var k := 1.0 - exp(-dt * 12.0)
	_t = _t.lerp(target, k)
	_d = lerpf(_d, distance, k)
	_a = _a.lerp(angle, k)
	_place(follow)


func _place(follow := Vector3.ZERO) -> void:
	var d := Vector3(sin(_a.x) * cos(_a.y), sin(_a.y), cos(_a.x) * cos(_a.y))
	position = _t + follow + d * _d
	position.y = maxf(position.y, 0.03)
	look_at(_t + follow)

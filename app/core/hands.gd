extends RefCounted
## Hand shapes. Fingers: bend of the three joints and spreading in degrees (index +, little finger - is wider than at rest); thumb: base (x, y, z), middle, tip.

const FINGERS := ["Index", "Middle", "Ring", "Little"]
const SHAPES := {
	"relaxed": {f = [[24, 30, 14, -4], [31, 36, 17, 0], [35, 39, 18, 4], [36, 36, 17, 9]], t = [8, 0, 0, 14, 18]},
	"loose": {f = [[36, 52, 24, -3], [44, 60, 28, 0], [50, 64, 30, 3], [52, 58, 28, 6]], t = [20, 8, 2, 22, 30]},
	"open": {f = [[4, 6, 3, 2], [4, 6, 3, 0], [5, 7, 3, -1], [7, 8, 4, -3]], t = [0, 0, 0, 4, 4]},
	"flat": {f = [[2, 3, 1, 0], [2, 3, 1, 0], [2, 3, 1, 0], [3, 3, 1, 0]], t = [10, 0, 0, 8, 6]},
	"fist": {f = [[78, 98, 58, 0], [82, 100, 60, 0], [84, 100, 60, 0], [86, 96, 58, 0]], t = [30, 14, 6, 34, 46]},
	"point": {f = [[5, 8, 4, 0], [74, 94, 52, 0], [80, 96, 56, 0], [82, 92, 56, 0]], t = [28, 12, 6, 32, 36]},
	"pinch": {f = [[46, 44, 22, 0], [40, 36, 16, 0], [30, 30, 14, 3], [24, 26, 12, 7]], t = [26, 16, 0, 16, 18]},
	"trigger": {f = [[30, 38, 12, -4], [62, 74, 38, 0], [66, 76, 40, 0], [68, 74, 40, 0]], t = [24, 12, 4, 20, 26]},
	"thumb_up": {f = [[80, 98, 58, 0], [82, 100, 60, 0], [84, 100, 60, 0], [86, 96, 58, 0]], t = [-14, -10, 0, -6, -8]},
	"victory": {f = [[2, 4, 2, 9], [2, 4, 2, -5], [80, 96, 56, 0], [82, 92, 56, 0]], t = [34, 16, 6, 36, 44]},
	"count_one": {f = [[80, 98, 58, 0], [82, 100, 60, 0], [84, 100, 60, 0], [86, 96, 58, 0]], t = [-14, -10, 0, -6, -8]},
}


## A hand that closes around something round, radius in metres: every finger segment touches the surface.
static func around(radius: float, m: Dictionary, side: String) -> Dictionary:
	var Mo: GDScript = load("res://core/motion.gd")
	var r := maxf(radius, 0.004) + 0.0085       # half the thickness of a finger
	var o := {f = [], t = [22, 14, 4, 0.0, 0.0]}
	for f: String in FINGERS:
		var a: float = m.off[Mo.bone(side + f + "Intermediate")].length()
		var b: float = m.off[Mo.bone(side + f + "Distal")].length()
		var c := b * 0.95
		var ha := atan(a * 0.5 / r)
		var hb := atan(b * 0.5 / r)
		var hc := atan(c * 0.5 / r)
		o.f.append([clampf(rad_to_deg(ha) + 14.0, 4, 88), clampf(rad_to_deg(ha + hb), 4, 105), clampf(rad_to_deg(hb + hc) * 0.75, 2, 65), 0.0])
	var c := clampf(rad_to_deg(atan(0.014 / r)), 4, 50)
	o.t[3] = c * 0.9
	o.t[4] = c * 1.2
	return o


static func set_hand(p: RefCounted, side: String, shape: Dictionary, weight := 1.0) -> void:
	if shape.is_empty() or weight <= 0.0:
		return
	var Mo: GDScript = load("res://core/motion.gd")
	var pr: Dictionary = load("res://core/rig.gd").profile()
	var mir := 1.0 if side == "Left" else -1.0
	var put := func(bone: String, e: Vector3) -> void:
		var i: int = Mo.bone(side + bone)
		var q := Quaternion(pr[side + bone].local) * Quaternion.from_euler(Vector3(deg_to_rad(e.x), deg_to_rad(e.y * mir), deg_to_rad(e.z * mir)))
		p.rot[i] = p.rot[i].slerp(q, weight)
	for i in 4:
		var f: Array = shape.f[i]
		put.call(FINGERS[i] + "Proximal", Vector3(f[0], 0, f[3]))
		put.call(FINGERS[i] + "Intermediate", Vector3(f[1], 0, 0))
		put.call(FINGERS[i] + "Distal", Vector3(f[2], 0, 0))
	var t: Array = shape.t
	put.call("ThumbMetacarpal", Vector3(t[0], t[1], t[2]))
	put.call("ThumbProximal", Vector3(t[3], 0, 0))
	put.call("ThumbDistal", Vector3(t[4], 0, 0))

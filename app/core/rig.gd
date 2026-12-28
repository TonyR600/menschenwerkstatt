extends RefCounted
## Skeleton of a person. Bone names, order and resting pose are those of Godot's humanoid profile,
## so any animation retargeted in Godot plays directly. The skin is bound in the A pose of the body.

const BodyData := preload("body_data.gd")
const FINGERS := ["Thumb", "Index", "Middle", "Ring", "Little"]

## helper -> [parent bone, joint it sits on, kind, bone it watches, share]
## half: turns part of the way of the watched bone. roll: takes back or adds turning about the long axis.
static var HELPERS := _helpers()

static var _profile := {}   ## bone -> {parent, local: Basis, global: Basis}
static var _order := PackedStringArray()


static func _helpers() -> Dictionary:
	var h := {}
	h["NeckTwist"] = ["Neck", "NeckTwist", "half", "Head", 0.5]
	for s: String in ["Left", "Right"]:
		h[s + "ShoulderLow"] = [s + "Shoulder", s + "UpperArm", "swing", s + "UpperArm", 0.25]      # about as far as the shoulder blade
		h[s + "ShoulderHalf"] = [s + "Shoulder", s + "UpperArm", "swing", s + "UpperArm", 0.5]
		h[s + "ShoulderTop"] = [s + "Shoulder", s + "UpperArm", "swing", s + "UpperArm", 0.75]
		h[s + "ElbowHalf"] = [s + "UpperArm", s + "LowerArm", "half", s + "LowerArm", 0.5]
		h[s + "WristHalf"] = [s + "LowerArm", s + "Hand", "half", s + "Hand", 0.5]
		h[s + "HipHalf"] = ["Hips", s + "UpperLeg", "swing", s + "UpperLeg", 0.5]
		h[s + "KneeHalf"] = [s + "UpperLeg", s + "LowerLeg", "half", s + "LowerLeg", 0.5]
		h[s + "AnkleHalf"] = [s + "LowerLeg", s + "Foot", "half", s + "Foot", 0.5]
		h[s + "UpperArmRoll0"] = [s + "UpperArm", s + "UpperArm", "unroll", s + "UpperArm", 1.0]
		h[s + "UpperArmRoll1"] = [s + "UpperArm", s + "UpperArm", "unroll", s + "UpperArm", 0.5]
		h[s + "LowerArmRoll1"] = [s + "LowerArm", s + "LowerArm", "roll", s + "Hand", 0.5]
		h[s + "LowerArmRoll2"] = [s + "LowerArm", s + "LowerArm", "roll", s + "Hand", 1.0]
		h[s + "UpperLegRoll0"] = [s + "UpperLeg", s + "UpperLeg", "unroll", s + "UpperLeg", 1.0]
		h[s + "UpperLegRoll1"] = [s + "UpperLeg", s + "UpperLeg", "unroll", s + "UpperLeg", 0.5]
	return h


static func profile() -> Dictionary:
	if not _profile.is_empty():
		return _profile
	var p := SkeletonProfileHumanoid.new()
	for i in p.bone_size:
		var n := String(p.get_bone_name(i))
		if n == "Jaw":
			continue
		_profile[n] = {parent = String(p.get_bone_parent(i)), local = p.get_reference_pose(i).basis.orthonormalized()}
	for n: String in _profile:
		_order_add(n)
	for n in _order:
		var q: Dictionary = _profile[n]
		q.global = (_profile[q.parent].global if q.parent != "" else Basis.IDENTITY) * q.local
	return _profile


static func _order_add(n: String) -> void:
	if n in _order:
		return
	var up: String = _profile[n].parent
	if up != "":
		_order_add(up)
	_order.append(n)


static func bone_order() -> PackedStringArray:
	profile()
	return _order


## Joint positions from the points.
static func joints(p: PackedVector3Array) -> Dictionary:
	var b := BodyData.get_one()
	var o := {}
	for n: String in b.head.joints:
		var s := Vector3.ZERO
		var l: Array = b.head.joints[n]
		for i: float in l:
			s += p[int(i)]
		o[n] = s / l.size()
	for side: String in ["Left", "Right"]:
		var e: Dictionary = b.head.eyes[side]
		var c := Vector3.ZERO
		var a := int(e.points[0])
		var z := int(e.points[1])
		for i in range(a, z):
			c += p[i]
		c /= z - a
		var size := 0.0
		for i in range(a, z):
			size += p[i].distance_to(c)
		size /= z - a
		var off := Vector3(e.offset[0], e.offset[1], e.offset[2])
		o[side + "Eye"] = c + off * (size / float(e.size))
		o[side + "EyeRadius"] = float(e.radius) * size / float(e.size)
	return o


static func _frame(y: Vector3, x: Vector3) -> Basis:
	y = y.normalized()
	x = (x - y * x.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


## Global bind transforms of all bones for given joints.
static func bind(j: Dictionary) -> Dictionary:
	var pr := profile()
	var g := {}
	for n in _order:
		var at: Vector3 = j.get(n, Vector3.ZERO)
		g[n] = Transform3D(pr[n].global, at)
	g["Root"] = Transform3D.IDENTITY
	for s: String in ["Left", "Right"]:
		var ua: Vector3 = j[s + "LowerArm"] - j[s + "UpperArm"]
		var la: Vector3 = j[s + "Hand"] - j[s + "LowerArm"]
		var hinge := ua.cross(la)
		if hinge.length() < 0.0005:
			hinge = ua.cross(Vector3(0, 0, 1))
		# in the profile the lower arm bends about its X axis, that axis is the Z axis of the upper arm
		g[s + "LowerArm"].basis = _frame(la, _side(pr, s + "LowerArm", hinge))
		var zup := hinge.normalized() * signf(pr[s + "UpperArm"].global.z.dot(pr[s + "LowerArm"].global.x)) * signf(g[s + "LowerArm"].basis.x.dot(hinge))
		var yu := ua.normalized()
		var xu := yu.cross((zup - yu * zup.dot(yu)).normalized())
		g[s + "UpperArm"].basis = _frame(ua, xu)
		var hand: Vector3 = j[s + "MiddleProximal"] - j[s + "Hand"]
		var across: Vector3 = j[s + "IndexProximal"] - j[s + "LittleProximal"]
		g[s + "Hand"].basis = _frame(hand, _side(pr, s + "Hand", across))
		for f: String in FINGERS:
			var seg := ["Metacarpal", "Proximal", "Distal", "End"] if f == "Thumb" else ["Proximal", "Intermediate", "Distal", "End"]
			var pts: Array = seg.map(func(q: String) -> Vector3: return j[s + f + q])
			var bend: Vector3 = (pts[1] - pts[0]).cross(pts[3] - pts[1])
			var hx: Vector3 = g[s + "Hand"].basis.x
			for k in 3:
				var x: Vector3 = hx
				if f == "Thumb" or bend.length() > 0.00012:
					x = bend.normalized()
					if f != "Thumb":
						x = (hx * signf(1.0) + x * signf(x.dot(hx)) * 0.35).normalized()
				g[s + f + seg[k]].basis = _frame(pts[k + 1] - pts[k], _side(pr, s + f + seg[k], x) if f != "Thumb" else x)
		var foot: Vector3 = j[s + "ToeEnd"] - j[s + "Foot"]
		foot.y = 0.0
		var ul: Vector3 = j[s + "LowerLeg"] - j[s + "UpperLeg"]
		var ll: Vector3 = j[s + "Foot"] - j[s + "LowerLeg"]
		var sideways := foot.normalized().cross(Vector3.UP)
		g[s + "UpperLeg"].basis = _frame(ul, _side(pr, s + "UpperLeg", sideways))
		g[s + "LowerLeg"].basis = _frame(ll, _side(pr, s + "LowerLeg", sideways))
		var yaw := Basis(Vector3.UP, atan2(foot.x, foot.z))
		g[s + "Foot"].basis = yaw * pr[s + "Foot"].global
		g[s + "Toes"].basis = yaw * pr[s + "Toes"].global
	for n: String in HELPERS:
		var h: Array = HELPERS[n]
		g[n] = Transform3D(g[h[3]].basis if h[2] in ["half", "swing"] else g[h[0]].basis, j[h[1]])
	return g


## Gives v the sign of the profile's X axis of that bone.
static func _side(pr: Dictionary, bone: String, v: Vector3) -> Vector3:
	return v * (signf(v.dot(pr[bone].global.x)) if absf(v.normalized().dot(pr[bone].global.x)) > 0.05 else 1.0)


## Creates the bones. Rest = T pose of the profile with the lengths of this person.
static func make_skeleton(sk: Skeleton3D, g: Dictionary) -> void:
	var pr := profile()
	sk.clear_bones()
	for n in _order:
		sk.add_bone(n)
	for n in _order:
		var up: String = pr[n].parent
		if up != "":
			sk.set_bone_parent(sk.find_bone(n), sk.find_bone(up))
	for n: String in HELPERS:
		sk.add_bone(n)
		sk.set_bone_parent(sk.find_bone(n), sk.find_bone(HELPERS[n][0]))
	set_rests(sk, g)


static func set_rests(sk: Skeleton3D, g: Dictionary) -> void:
	var pr := profile()
	for n in _order:
		var up: String = pr[n].parent
		var t := Transform3D(pr[n].local, Vector3.ZERO)
		if up != "":
			t.origin = g[up].affine_inverse() * g[n].origin
		sk.set_bone_rest(sk.find_bone(n), t)
	for n: String in HELPERS:
		var h: Array = HELPERS[n]
		var t := Transform3D(Basis.IDENTITY, g[h[0]].affine_inverse() * g[h[1]].origin)
		if h[2] in ["half", "swing"]:
			t.basis = pr[h[3]].local if h[3] != "Head" else Basis.IDENTITY
		sk.set_bone_rest(sk.find_bone(n), t)
	# the T pose should stand on the ground as well
	sk.motion_scale = g["Hips"].origin.y
	sk.reset_bone_poses()


static func make_skin(sk: Skeleton3D, g: Dictionary) -> Skin:
	var s := Skin.new()
	for n: String in BodyData.get_one().bones:
		s.add_named_bind(n, g[n].affine_inverse())
	return s


## Pose rotations that show the bind pose (A pose) instead of the T pose.
static func a_pose(g: Dictionary) -> Dictionary:
	var pr := profile()
	var o := {}
	for n in _order:
		var up: String = pr[n].parent
		o[n] = ((g[up].basis if up != "" else Basis.IDENTITY).inverse() * g[n].basis).get_rotation_quaternion()
	return o


static func twist(q: Quaternion) -> Quaternion:
	var t := Quaternion(0, q.y, 0, q.w)
	return t.normalized() if t.length_squared() > 1e-8 else Quaternion.IDENTITY


## Moves the helper bones to fit the main bones. rel = pose relative to a neutral pose without twist.
static func solve_helpers(sk: Skeleton3D, cache: Dictionary) -> void:
	if cache.is_empty():
		for n: String in HELPERS:
			var h: Array = HELPERS[n]
			cache[n] = [sk.find_bone(n), sk.find_bone(h[3]), ["half", "swing", "unroll", "roll"].find(h[2]), h[4], neutral(h[3])]
	for n: String in cache:
		var c: Array = cache[n]
		if c[0] < 0 or c[1] < 0:
			continue
		sk.set_bone_pose_rotation(c[0], helper_pose(sk.get_bone_pose_rotation(c[1]), c[2], c[3], c[4]))


static func neutral(bone: String) -> Quaternion:
	if bone.ends_with("UpperArm"):
		# neutral for the upper arm: hanging down beside the body, elbow pit forward
		return arm_neutral(bone.begins_with("Left"))
	return Quaternion(profile()[bone].local)


static func arm_neutral(left: bool) -> Quaternion:
	return Quaternion(profile()["LeftUpperArm" if left else "RightUpperArm"].local)


static func helper_pose(pose: Quaternion, kind: int, share: float, zero: Quaternion) -> Quaternion:
	var rel := zero.inverse() * pose
	if rel.w < 0.0:
		rel = -rel
	match kind:
		0:
			return zero * Quaternion.IDENTITY.slerp(rel, share)
		1:
			var tw := twist(rel)
			var sw := (rel * tw.inverse()).normalized()
			return zero * Quaternion.IDENTITY.slerp(sw, share)
		2:
			var tw := twist(rel)
			return Quaternion.IDENTITY.slerp(tw.inverse(), share)
	return Quaternion.IDENTITY.slerp(twist(rel), share)

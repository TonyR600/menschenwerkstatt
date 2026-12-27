extends RefCounted
## People for games with the small rig: 54 bones by index, no turned rests, looking along -Z.
## Works without the rest of the program: copy this file, load a person written by
##   export IN.json --out person.res
## and call make(). Bones are posed with set_bone_pose_rotation(); a global rotation is the turn away from the rest pose.

const NAMES := ["hips", "spine1", "spine2", "chest", "neck", "head", "L_clav", "L_arm", "L_fore", "L_hand", "R_clav", "R_arm", "R_fore", "R_hand",
	"L_thigh", "L_shin", "L_foot", "L_toe", "R_thigh", "R_shin", "R_foot", "R_toe", "L_twist", "R_twist",
	"L_thumb1", "L_thumb2", "L_thumb3", "L_index1", "L_index2", "L_index3", "L_middle1", "L_middle2", "L_middle3", "L_ring1", "L_ring2", "L_ring3", "L_little1", "L_little2", "L_little3",
	"R_thumb1", "R_thumb2", "R_thumb3", "R_index1", "R_index2", "R_index3", "R_middle1", "R_middle2", "R_middle3", "R_ring1", "R_ring2", "R_ring3", "R_little1", "R_little2", "R_little3"]
const PARENTS := [-1, 0, 1, 2, 3, 4, 3, 6, 7, 8, 3, 10, 11, 12, 0, 14, 15, 16, 0, 18, 19, 20, 8, 12, 9, 24, 25, 9, 27, 28, 9, 30, 31, 9, 33, 34, 9, 36, 37, 13, 39, 40, 13, 42, 43, 13, 45, 46, 13, 48, 49, 13, 51, 52]
## from where on a level is shown, metres
const RANGES := [0.0, 9.0, 25.0, 60.0]


static func skeleton(rest: PackedVector3Array) -> Skeleton3D:
	var s := Skeleton3D.new()
	s.name = "Skeleton"
	for n: String in NAMES:
		s.add_bone(n)
	for i in NAMES.size():
		if PARENTS[i] >= 0:
			s.set_bone_parent(i, PARENTS[i])
		s.set_bone_rest(i, Transform3D(Basis.IDENTITY, rest[i] - (rest[PARENTS[i]] if PARENTS[i] >= 0 else Vector3.ZERO)))
	s.reset_bone_poses()
	return s


static func skin(rest: PackedVector3Array) -> Skin:
	var k := Skin.new()
	for i in rest.size():
		k.add_bind(i, Transform3D(Basis.IDENTITY, -rest[i]))
	return k


## Skeleton with all meshes of a person. person: resource with the metas "parts" {"Body_LOD0": mesh …}, "rest" and "info".
## With motions in the file ("motions" {name: Animation}) the child "Motions" plays them: get_node("Motions").play("walk_m").
static func make(person: Resource, ranges := RANGES) -> Skeleton3D:
	var rest: PackedVector3Array = person.get_meta("rest")
	var s := skeleton(rest)
	var k := skin(rest)
	var parts: Dictionary = person.get_meta("parts")
	var last := 0
	for n: String in parts:
		last = maxi(last, n.get_slice("_LOD", 1).to_int())
	for n: String in parts:
		var l := n.get_slice("_LOD", 1).to_int()
		var m := MeshInstance3D.new()
		m.name = n
		m.mesh = parts[n]
		m.skin = k
		m.visibility_range_begin = ranges[l]
		m.visibility_range_end = ranges[l + 1] if l < last else 0.0
		s.add_child(m)
		m.skeleton = NodePath("..")
	if person.has_meta("motions"):
		var p := AnimationPlayer.new()
		p.name = "Motions"
		s.add_child(p)
		p.root_node = NodePath("..")
		var l := AnimationLibrary.new()
		var all: Dictionary = person.get_meta("motions")
		for n: String in all:
			l.add_animation(n, all[n])
		p.add_animation_library("", l)
	return s

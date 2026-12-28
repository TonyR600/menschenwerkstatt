extends SceneTree
## Points of a man and a woman and the skinning matrices of their bones for a list of arm positions.
## Input of pipeline/s04b_shoulder.py, which computes the skin weights of the shoulder.
##
##   godot --headless --path app -s ../tools/arm_positions.gd      -> $MW_CACHE/work/shoulder_m.json, shoulder_w.json

const Motion := preload("res://core/motion.gd")
const Recipe := preload("res://core/recipe.gd")
const Figure := preload("res://core/figure.gd")

## how far the arm is lifted, and where to: 0 to the side, 90 to the front, -90 to the back, more than 90 across the chest
const ARMS := [[8, 0], [25, 0], [45, 0], [65, 0], [90, 0], [115, 0], [140, 0], [165, 0], [30, 90], [60, 90], [90, 90], [120, 90], [150, 90], [35, -90], [60, 45], [110, 45], [70, 125], [100, 125]]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var cache := OS.get_environment("MW_CACHE")
	var folder := (cache if cache != "" else OS.get_environment("USERPROFILE" if OS.has_environment("USERPROFILE") else "HOME").path_join(".cache/menschenwerkstatt")).path_join("work")
	for who: String in ["m", "w"]:
		var person := Recipe.new()
		person.sex = 1.0 if who == "m" else 0.0
		person.age = 30.0
		var fig := Figure.new()
		fig.with_shapes = false
		root.add_child(fig)
		fig.build(person)
		var poses := []
		for q: Array in ARMS:
			fig.set_pose(_pose(fig.skeleton, deg_to_rad(q[0]), deg_to_rad(q[1])))
			poses.append({name = "%d_%d" % q, elev = q[0], plane = q[1], mats = _matrices(fig)})
		var points := []
		for p: Vector3 in fig.points:
			points.append_array([snappedf(p.x, 1e-6), snappedf(p.y, 1e-6), snappedf(p.z, 1e-6)])
		var joints := {}
		for k: String in fig.joints:
			if fig.joints[k] is Vector3:
				joints[k] = [fig.joints[k].x, fig.joints[k].y, fig.joints[k].z]
		var f := FileAccess.open(folder.path_join("shoulder_%s.json" % who), FileAccess.WRITE)
		f.store_string(JSON.stringify({points = points, joints = joints, poses = poses, head = fig.data.head_count}))
		f.close()
		print(who, ": ", fig.points.size(), " points, ", poses.size(), " arm positions")
		fig.free()
	quit()


## Both arms lifted, the shoulder follows as in every motion of the program.
static func _pose(sk: Skeleton3D, up: float, plane: float) -> Dictionary:
	var dir := Vector3(sin(up) * cos(plane), -cos(up), sin(up) * sin(plane))
	var pose := {}
	for side: String in ["Left", "Right"]:
		var left := side == "Left"
		var shoulder := sk.find_bone(side + "Shoulder")
		var arm := sk.find_bone(side + "UpperArm")
		var chest := sk.get_bone_global_rest(sk.get_bone_parent(shoulder)).basis.get_rotation_quaternion()
		var flat := sk.get_bone_global_rest(arm).basis.get_rotation_quaternion()
		var d := (dir * Vector3(1.0 if left else -1.0, 1, 1)).normalized()
		var to := Quaternion((flat * Vector3.UP).normalized(), d) * flat
		pose[side + "Shoulder"] = (Motion.girdle(chest.inverse() * d, left) * sk.get_bone_rest(shoulder).basis.get_rotation_quaternion()).normalized()
		pose[side + "UpperArm"] = ((chest * pose[side + "Shoulder"]).inverse() * to).normalized()
	return pose


## bone -> 3 x 4 matrix from the resting body to the pose, also for helper bones the skin does not use yet
static func _matrices(fig: Figure) -> Dictionary:
	var sk: Skeleton3D = fig.skeleton
	var out := {}
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		if not fig.binds.has(n):
			continue
		var t: Transform3D = sk.get_bone_global_pose(i) * (fig.binds[n] as Transform3D).affine_inverse()
		out[n] = [t.basis.x.x, t.basis.y.x, t.basis.z.x, t.origin.x, t.basis.x.y, t.basis.y.y, t.basis.z.y, t.origin.y, t.basis.x.z, t.basis.y.z, t.basis.z.z, t.origin.z]
	return out

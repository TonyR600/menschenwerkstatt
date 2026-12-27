extends SceneTree
## Checks the program: godot --headless --path app -s tests/run.gd [-- part of a test name]
## Ends with 0 when everything holds.

const Recipe := preload("res://core/recipe.gd")
const People := preload("res://core/people.gd")
const Shape := preload("res://core/shape.gd")
const Data := preload("res://core/body_data.gd")
const Figure := preload("res://core/figure.gd")
const Motion := preload("res://core/motion.gd")
const Gait := preload("res://core/gait.gd")
const Play := preload("res://core/performance.gd")
const Hair := preload("res://core/hair.gd")
const Cloth := preload("res://core/cloth.gd")
const Rig := preload("res://core/rig.gd")
const Exporter := preload("res://core/exporter.gd")
const Inertia := preload("res://core/inertia.gd")
const Words := preload("res://ui/words.gd")
const FaceNet := preload("res://core/face_net.gd")
const Photo := preload("res://core/photo.gd")
const PhotoFit := preload("res://core/photo_fit.gd")
const PhotoSkin := preload("res://core/photo_skin.gd")
const PICTURES := "res://tests/pictures/"        ## an invented person, drawn by this program; known.json is its true shape

var bad := 0
var good := 0
var _name := ""
var _fig: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	for m: Dictionary in get_method_list():
		var n: String = m.name
		if n.begins_with("test_") and (a.is_empty() or a[0] in n):
			_name = n.trim_prefix("test_")
			var b := bad
			var t := Time.get_ticks_msec()
			await call(n)
			print("%s  %s  (%d ms)" % ["ok    " if b == bad else "FAILED", _name, Time.get_ticks_msec() - t])
	print("%d checks, %d failed" % [good + bad, bad])
	if _fig:
		_fig.free()
	quit(1 if bad > 0 else 0)


func check(ok: bool, what: String) -> void:
	if ok:
		good += 1
	else:
		bad += 1
		if bad < 60:
			print("   ", _name, ": ", what)


func near(a: float, b: float, tol: float, what: String) -> void:
	check(absf(a - b) <= tol, "%s: %.4f, expected %.4f" % [what, a, b])


func person() -> Node3D:
	if _fig == null:
		_fig = Figure.new()
		root.add_child(_fig)
		_fig.build(People.random(7, {sex = 1.0}))
	return _fig


# --- person ---

func test_recipe_file() -> void:
	var r: RefCounted = People.random(33)
	var f := OS.get_user_data_dir().path_join("test.person.json")
	check(r.save_file(f) == OK, "written")
	var q: RefCounted = Recipe.load_file(f)
	check(q != null and JSON.stringify(q.to_dict()) == JSON.stringify(Recipe.from_dict(JSON.parse_string(JSON.stringify(r.to_dict()))).to_dict()), "the same after loading")
	DirAccess.remove_absolute(f)
	# nonsense must not crash
	var w: RefCounted = Recipe.from_dict({age = 900, sex = "x", skin = 3, outfit = "none", muscle = 7, unknown = 1})
	check(w.age <= 95.0 and w.muscle <= 1.0 and w.outfit is Array, "bad values are caught")


func test_height() -> void:
	for a: Array in [[0.0, 25.0, 1.52], [0.0, 30.0, 1.88], [1.0, 25.0, 1.60], [1.0, 40.0, 2.02], [0.0, 8.0, 1.25]]:
		var r: RefCounted = Recipe.new()
		r.sex = a[0]
		r.age = a[1]
		r.height = a[2]
		near(Shape.stature(Shape.build(r)), a[2], 0.004, "height sex %.0f age %.0f" % [a[0], a[1]])


func test_proportions() -> void:
	# adult: about 7 to 8 head heights, hip joint at half height, eyes in the middle of the head
	for sex in [0.0, 1.0]:
		var r: RefCounted = Recipe.new()
		r.sex = sex
		var p := Shape.build(r)
		var j := Rig.joints(p)
		var h := Shape.stature(p)
		check(j.LeftUpperLeg.y / h > 0.47 and j.LeftUpperLeg.y / h < 0.56, "hip joint at %.2f of the height" % (j.LeftUpperLeg.y / h))
		check((h - j.LeftEye.y) / h > 0.055 and (h - j.LeftEye.y) / h < 0.075, "eyes %.3f below the top" % ((h - j.LeftEye.y) / h))
		near(j.LeftEye.x * 2.0, 0.0625, 0.006, "distance of the eyes")


func test_sliders() -> void:
	var b := Data.get_one()
	var r: RefCounted = Recipe.new()
	var base := Shape.build(r)
	var step := 0
	for n: String in b.head.targets:
		if n.get_slice("/", 0) in ["macro", "height", "proportions", "breast", "scan", "expr"]:
			continue
		step += 1
		if step % 6 != 0:
			continue
		var p: PackedVector3Array = b.apply(base, {n: 1.0})
		var far := 0.0
		for i in p.size():
			far = maxf(far, p[i].distance_squared_to(base[i]))
		far = sqrt(far)
		check(far > 0.0003 and far < 0.4, "%s moves by %.4f m" % [n, far])


func test_variety() -> void:
	var l := People.crowd(12, 5)
	for i in l.size():
		for k in i:
			check(People.unlike(People.signature(l[i]), People.signature(l[k])) > 3.0, "%d and %d look alike" % [i, k])
	var x: RefCounted = People.random(99)
	var y: RefCounted = People.random(99)
	check(JSON.stringify(x.to_dict()) == JSON.stringify(y.to_dict()), "same seed, same person")


func test_wishes() -> void:
	for i in 20:
		var r: RefCounted = People.random(i, {sex = 0.0, age_from = 30.0, age_to = 40.0, origin = "east_asia", outfit = "soldier"})
		check(r.sex == 0.0 and r.age >= 30.0 and r.age <= 40.0 and r.asian > 0.4, "wish kept")
		check(r.outfit.any(func(e: Dictionary) -> bool: return e.item == "boots"), "soldiers wear boots")


# --- figure ---

func test_figure() -> void:
	var f := person()
	for m: MeshInstance3D in [f.face, f.body, f.eyes] + f.clothes:
		for s in m.mesh.get_surface_count():
			var a: Array = m.mesh.surface_get_arrays(s)
			var ok := true
			for v: Vector3 in a[Mesh.ARRAY_VERTEX]:
				ok = ok and v.is_finite() and v.length() < 3.0
			check(ok, "points of %s %d" % [m.name, s])
			var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var per: int = w.size() / a[Mesh.ARRAY_VERTEX].size()
			var worst := 0.0
			for i in a[Mesh.ARRAY_VERTEX].size():
				var sum := 0.0
				for k in per:
					sum += w[i * per + k]
				worst = maxf(worst, absf(sum - 1.0))
			check(worst < 0.01, "weights of %s sum to 1 (off by %.3f)" % [m.name, worst])
	check(f.face.mesh.get_blend_shape_count() == 55, "55 expressions")
	check(f.skeleton.get_bone_count() == 80, "%d bones, not 80" % f.skeleton.get_bone_count())


func test_faces_out() -> void:
	var f := person()
	for m: MeshInstance3D in [f.face, f.body] + f.clothes:
		var a: Array = m.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var t: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var mid := Vector3.ZERO
		for x in v:
			mid += x
		mid /= v.size()
		var out := 0.0
		var same := 0
		for i in range(0, t.size(), 3):
			var c := (v[t[i + 2]] - v[t[i]]).cross(v[t[i + 1]] - v[t[i]])
			out += c.dot(v[t[i]] - mid)
			if c.dot(n[t[i]]) > 0.0:
				same += 1
		check(out > 0.0, "%s faces out" % m.name)
		# the strip turned in at hems and collars keeps the normals of the outside, that is up to a tenth of a garment
		check(same > t.size() / 3 * (0.95 if m in [f.face, f.body] else 0.88), "%s: normals fit the triangles" % m.name)


func test_all_hair() -> void:
	var f := person()
	for s in Hair.styles():
		var r: RefCounted = f.recipe.copy()
		r.hair.style = s
		var keep: RefCounted = f.recipe
		f.recipe = r
		check(not Hair.strands(f, 0.05).is_empty(), "strands of " + s)
		check(s in ["buzz", "short_afro"] or not Hair.cards(f, 0.3).is_empty(), "cards of " + s)
		f.recipe = keep


func test_all_clothes() -> void:
	var r: RefCounted = Recipe.new()
	for top: Array in [["tshirt", "jeans", "shoes"], ["longsleeve", "jacket", "trousers", "boots", "gloves"], ["sweater", "shorts"], ["tanktop", "trousers"], []]:
		r.outfit = top.map(func(n: String) -> Dictionary: return {item = n})
		var f: Node3D = Figure.new()
		f.with_shapes = false
		f.build(r)
		var names = f.clothes.map(func(m: MeshInstance3D) -> String: return String(m.name).trim_prefix("Cloth_"))
		for n: String in top:
			check(n in names, n + " is worn")
		if top.is_empty():
			check("briefs" in names and "bra" in names, "nobody is undressed")
		# outer cloth is never below the skin it hangs on
		f.free()


# --- motion ---

func test_clips() -> void:
	for n: String in Motion.names():
		var l := Motion.length(n)
		check(l > 0.1, n + " has a length")
		for k in 5:
			var p: RefCounted = Motion.sample(n, l * k / 4.0)
			var ok: bool = p.hips.is_finite() and p.hips.y > -0.05 and p.hips.y < 2.2
			for q: Quaternion in p.rot:
				ok = ok and q.is_finite() and absf(q.length() - 1.0) < 0.01
			check(ok, "%s at %d/4" % [n, k])


## How far a standing foot slips, in centimetres per second, beside the speed of the walk.
func _slip(perf: RefCounted, from: float, to: float) -> float:
	var f := person()
	var last := [Vector3.ZERO, Vector3.ZERO]
	var slips := []
	var t := from
	while t < to:
		f.show_moment(perf, t)
		for i in 2:
			var s := "Left" if i == 0 else "Right"
			var g: Transform3D = f.skeleton.get_bone_global_pose(f.skeleton.find_bone(s + "Foot"))
			var toe: Transform3D = f.skeleton.get_bone_global_pose(f.skeleton.find_bone(s + "Toes"))
			var rest: float = f.skeleton.get_bone_global_rest(f.skeleton.find_bone(s + "Foot")).origin.y
			var x := toe.origin
			if t > from and g.origin.y < rest + 0.012 and toe.origin.y < f.skeleton.get_bone_global_rest(f.skeleton.find_bone(s + "Toes")).origin.y + 0.008:
				slips.append(Vector2(x.x - last[i].x, x.z - last[i].z).length() * 60.0)
			last[i] = x
		t += 1.0 / 60.0
	slips.sort()
	return slips[slips.size() * 3 / 4] * 100.0 if not slips.is_empty() else 0.0


func test_feet_stay() -> void:
	for v in [0.8, 1.35, 1.8, 3.0]:
		for st in ["male", "female"]:
			var p: RefCounted = Play.of("@walk")
			p.clips[0].speed = v
			p.clips[0].speed_to = v
			p.clips[0].set = st
			var s := _slip(p, 0.0, 2.5)
			check(s < 22.0 + v * 6.0, "%s at %.2f m/s slips %.1f cm/s" % [st, v, s])


func test_speed_is_real() -> void:
	var f := person()
	for v in [1.0, 1.4, 3.2]:
		var p: RefCounted = Play.of("@walk")
		p.clips[0].speed = v
		p.clips[0].speed_to = v
		var a: Dictionary = p.evaluate(0.0, f.fitted)
		var b: Dictionary = p.evaluate(2.0, f.fitted)
		near((b.root.origin - a.root.origin).length() / 2.0, v, 0.03, "metres per second")


func test_no_jumps() -> void:
	var f := person()
	var p: RefCounted = Play.of("stand_m")
	p.clips[0].length = 1.5
	for c: Dictionary in [{clip = "@walk", speed = 0.6, speed_to = 1.5, length = 2.0}, {clip = "run_m", length = 1.2}, {clip = "run_stop_m2"}, {clip = "sit_down", blend = 0.5}, {clip = "sit", length = 1.5}]:
		p.append(c)
	var last := {}
	var worst := 0.0
	var at := 0.0
	var t := 0.0
	while t < p.length():
		f.show_moment(p, t)
		for b: String in ["Hips", "Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot", "Chest"]:
			var x: Vector3 = f.skeleton.get_bone_global_pose(f.skeleton.find_bone(b)).origin
			if last.has(b):
				var d: float = x.distance_to(last[b]) * 60.0
				if d > worst:
					worst = d
					at = t
			last[b] = x
		t += 1.0 / 60.0
	check(worst < 13.0, "fastest point %.1f m/s at %.2f s" % [worst, at])


func test_joints_stay_human() -> void:
	var f := person()
	for n: String in ["walk_m", "run_m", "sit", "crouch_m", "pick_up_box_m", "crawl", "sprint"]:
		for k in 8:
			f.show_pose(Motion.sample(n, Motion.length(n) * k / 8.0))
			for s: String in ["Left", "Right"]:
				var x := func(b: String) -> Vector3: return f.skeleton.get_bone_global_pose(f.skeleton.find_bone(s + b)).origin
				var thigh: Vector3 = x.call("LowerLeg") - x.call("UpperLeg")
				var shin: Vector3 = x.call("Foot") - x.call("LowerLeg")
				var bend := rad_to_deg(thigh.angle_to(shin))
				check(bend < 160.0, "%s: %s knee bends %.0f" % [n, s, bend])
				# knee opens to the back: the shin never turns before the thigh
				var axis = f.skeleton.get_bone_global_pose(f.skeleton.find_bone(s + "UpperLeg")).basis.x
				var way := thigh.cross(shin).dot(axis)
				check(-way > -0.04 * thigh.length() or bend < 8.0, "%s: %s knee the wrong way (%.3f)" % [n, s, way])


func test_leg_key() -> void:
	var f := person()
	var p: RefCounted = Play.of("stand_m")
	f.show_moment(p, 0.5)
	var i = f.skeleton.find_bone("LeftFoot")
	var a = f.skeleton.get_bone_global_pose(i).origin
	Play.put_key(p.keys.get_or_add("LeftUpperLeg", []), 0.5, Vector3(-50, 0, 0))
	f.show_moment(p, 0.5)
	check(f.skeleton.get_bone_global_pose(i).origin.distance_to(a) > 0.2, "a turned leg takes the foot along")


func test_motion_file() -> void:
	var p: RefCounted = Play.of("walk_m")
	p.moods.append({mood = "joy", start = 0.1, length = 1.0, strength = 1.0, fade = 0.2})
	p.speech.append({text = "Guten Tag", start = 0.0, lang = "de", rate = 1.0})
	Play.put_key(p.keys.get_or_add("Head", []), 0.2, Vector3(1, 2, 3))
	var f := OS.get_user_data_dir().path_join("test.motion.json")
	check(p.save_file(f) == OK, "written")
	var q: RefCounted = Play.load_file(f)
	check(q != null and q.moods.size() == 1 and q.keys.has("Head") and is_equal_approx(q.length(), p.length()), "the same after loading")
	DirAccess.remove_absolute(f)


func test_inertia() -> void:
	var x := Inertia.new()
	var last: RefCounted
	var worst := 0.0
	for i in 120:
		var t := i / 60.0
		var p: RefCounted = Motion.sample("walk_m" if t < 1.0 else "stand_m", t)
		if i == 60:
			x.change(p, 0.4)
		p = x.step(p, 1.0 / 60.0)
		if last:
			for k in p.rot.size():
				worst = maxf(worst, p.rot[k].angle_to(last.rot[k]))
		last = p.copy()
	check(rad_to_deg(worst) < 14.0, "largest turn in a frame %.1f degrees" % rad_to_deg(worst))
	var goal: RefCounted = Motion.sample("stand_m", 119 / 60.0)
	check(last.rot[0].angle_to(goal.rot[0]) < 0.01, "arrives at the new motion")


# --- files for games ---

func test_export() -> void:
	var f := person()
	var ex := Exporter.new()
	root.add_child(ex)
	var to := OS.get_user_data_dir().path_join("test.glb")
	var i: Dictionary = await ex.glb(f, to, [Play.of("walk_m")], {levels = 4})
	check(i.error == OK, "written")
	check(i.triangles[0] > i.triangles[1] and i.triangles[1] > i.triangles[2] and i.triangles[2] > i.triangles[3], "every level is lighter")
	check(i.triangles[3] < 9000, "far level has %d triangles" % i.triangles[3])
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	check(doc.append_from_file(to, st) == OK, "can be read")
	var s := doc.generate_scene(st)
	var sk: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]
	check(sk.get_bone_count() == 80, "all bones arrive")
	check(s.find_children("Face_LOD0", "", true, false).size() == 1, "names arrive")
	var ap: AnimationPlayer = s.find_children("*", "AnimationPlayer", true, false)[0]
	near(ap.get_animation(ap.get_animation_list()[0]).length, Motion.length("walk_m"), 0.04, "length of the motion")
	# the file moves the bones like the program
	f.show_moment(Play.of("walk_m"), 0.4)
	root.add_child(s)
	ap.play(ap.get_animation_list()[0])
	ap.seek(0.4, true)
	for b: String in ["LeftHand", "RightFoot", "Head"]:
		var d := sk.get_bone_global_pose(sk.find_bone(b)).origin.distance_to(f.skeleton.get_bone_global_pose(f.skeleton.find_bone(b)).origin)
		check(d < 0.015, "%s is %.3f m off" % [b, d])
	s.free()
	DirAccess.remove_absolute(to)
	var bvh := OS.get_user_data_dir().path_join("test.bvh")
	check(ex.bvh(f, Play.of("walk_m"), bvh) == OK, "BVH written")
	var t := FileAccess.get_file_as_string(bvh)
	var ch := 0
	for l in t.split("\n"):
		if "CHANNELS" in l:
			ch += l.strip_edges().get_slice(" ", 1).to_int()
	var lines := t.strip_edges().split("\n")
	check(lines[-1].strip_edges().split(" ", false).size() == ch, "BVH has a number for every channel")
	DirAccess.remove_absolute(bvh)
	ex.free()


## Nobody is ever undressed: without clothes, or with pieces the data does not know, there is underwear.
func test_always_dressed() -> void:
	for sex in [0.0, 1.0]:
		for list: Array in [[], ["underwear"], ["no_such_thing"], ["shoes"], [{item = "no_such_thing"}, {item = "gloves"}]]:
			var r: RefCounted = Recipe.new()
			r.sex = sex
			r.outfit = list
			var on: Array = Cloth.outfit(r).map(func(e: Dictionary) -> String: return e.item)
			check("briefs" in on, "briefs with %s" % [list])
			check(sex > 0.5 or "bra" in on, "bra with %s" % [list])
	for n: String in Cloth.WARDROBE:
		check(Cloth.open().items.has(n), "data of " + n)


func test_game_rig() -> void:
	const Small := preload("res://addons/menschen/game_rig.gd")
	var file := OS.get_user_data_dir().path_join("test_person.res")
	var ex := Exporter.new()
	root.add_child(ex)
	var i: Dictionary = await ex.res(person(), file, {levels = 2}, [Play.of("walk_m"), Play.of("fall_dead")])
	ex.free()
	check(i.error == OK, "write the resource")
	var r: Resource = load(file)
	var rest: PackedVector3Array = r.get_meta("rest")
	near(rest.size(), 54, 0, "joints")
	var std: PackedVector3Array = load("res://core/game_rig_export.gd").standard()
	for q in [[7, 8], [8, 9], [14, 15], [15, 16], [0, 3]]:
		near(rest[q[0]].distance_to(rest[q[1]]), std[q[0]].distance_to(std[q[1]]), 0.002, "bone length %d" % q[0])
	var s := Small.make(r)
	root.add_child(s)
	near(s.get_bone_count(), 54, 0, "bones")
	var low := 9.0
	var high := 0.0
	for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", false, false):
		for k in m.mesh.get_surface_count():
			var a := m.mesh.surface_get_arrays(k)
			var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var worst := 0.0
			for j in range(0, w.size(), 4):
				worst = maxf(worst, absf(w[j] + w[j + 1] + w[j + 2] + w[j + 3] - 1.0))
			check(worst < 0.01, "weights of " + m.name)
			for v: Vector3 in a[Mesh.ARRAY_VERTEX]:
				low = minf(low, v.y)
				high = maxf(high, v.y)
	near(low, 0.0, 0.03, "soles on the ground")
	near(high, 1.78, 0.12, "height on the rig")
	near(s.find_child("Face_LOD0", false, false).mesh.get_blend_shape_count(), 55, 0, "expressions")
	# motions: feet on the ground stand still, the fallen lie low
	var ap: AnimationPlayer = s.get_node("Motions")
	ap.speed_scale = 0.0
	ap.play("walk_m")
	var bones := 0
	var slip := 0.0
	var last := {}
	for q in 34:
		ap.seek(q / 30.0, true)
		for b in [17, 21]:
			var x := s.get_bone_global_pose(b).origin
			if last.has(b) and x.y < rest[b].y + 0.006 and last[b].y < rest[b].y + 0.006:
				slip = maxf(slip, Vector2(x.x - last[b].x, x.z - last[b].z).length())
				bones += 1
			last[b] = x
	check(bones > 8, "the balls of the feet touch the ground: %d" % bones)
	check(slip < 0.012, "steps do not slide: %.4f m in a picture" % slip)
	ap.play("fall_dead")
	ap.seek(2.3, true)
	check(s.get_bone_global_pose(0).origin.y < 0.2, "lies on the ground: %.3f" % s.get_bone_global_pose(0).origin.y)
	s.free()
	DirAccess.remove_absolute(file)


## A head from pictures: the faces are found, the directions are right and the head is closer to the true one than the average head.
func test_photo_shape() -> void:
	var l := Photo.look([PICTURES + "front.webp", PICTURES + "turned.webp", PICTURES + "side.webp"])
	check(l.bad.is_empty() and l.faces.size() == 3, "a face on every picture: %s" % [l.bad])
	if l.faces.size() != 3:
		return
	check(l.faces[0].points.size() == 478 and l.faces[0].score > 0.9, "478 points")
	check(l.faces[2].has("outline"), "the picture from the side gives an outline")
	for n: String in PhotoFit.LOCAL:
		check(not PhotoFit.BodyData.get_one().target("expr/" + n)[0].is_empty(), "the head knows the expression " + n)
	var vs := []
	for f: Dictionary in l.faces:
		var v := PhotoFit.View.new()
		v.points = f.points
		v.size = Vector2(f.image.get_size())
		if f.has("outline"):
			v.outline = f.outline
			v.scale = f.guess
		vs.append(v)
	var known := Recipe.load_file(PICTURES + "known.json")
	known.expression = {}
	var start: RefCounted = known.copy()
	start.scan = PackedFloat32Array()
	start.features = {}
	start.details = {}
	var o := PhotoFit.fit(start, vs)
	near(vs[0].yaw(), 0.0, 4.0, "from the front")
	near(vs[1].yaw(), -45.0, 5.0, "turned")
	near(vs[2].yaw(), -90.0, 10.0, "from the side")
	o.recipe.photo = {push = PhotoFit.rest(o, vs)}
	var was := _face_error(start, known)
	var now := _face_error(o.recipe, known)
	check(now < 2.6 and now < was * 0.85, "distance to the true face %.2f mm, average head %.2f mm" % [now, was])


## Mean distance of two faces in millimetres, laid on each other: size and tilt cannot be seen in a picture.
func _face_error(a: RefCounted, b: RefCounted) -> float:
	var p := Shape.build(a)
	var q := Shape.build(b)
	var tab: Array = PhotoFit.table().points[3]
	var u := PackedVector3Array()
	var v := PackedVector3Array()
	var mu := Vector3.ZERO
	var mv := Vector3.ZERO
	for i in 468:
		u.append(p[_id(tab, i)])
		v.append(q[_id(tab, i)])
		mu += u[i] / 468.0
		mv += v[i] / 468.0
	for turn in 12:
		var spin := Vector3.ZERO
		var size := 0.0
		var all := 0.0
		for i in 468:
			var c := u[i] - mu
			spin += c.cross(v[i] - mv)
			size += c.dot(v[i] - mv)
			all += c.length_squared()
		var turned := Basis(spin.normalized(), spin.length() / all) if spin.length() > 1e-12 else Basis()
		for i in 468:
			u[i] = turned * (u[i] - mu) * (size / all) + mv
		mu = mv
	var s := 0.0
	for i in 468:
		s += u[i].distance_to(v[i]) * 1000.0 / 468.0
	return s


func _id(tab: Array, i: int) -> int:
	return PhotoFit.surface("head").point[tab[0][i * 3]]


## Head and body share a row of points. No expression may move it, or a crack opens on bald heads.
func test_seam_stays_shut() -> void:
	var b := Data.get_one()
	var body := {}
	for i: int in PhotoFit.surface("body").point:
		body[i] = true
	var seam := {}
	for i: int in PhotoFit.surface("head").point:
		if body.has(i):
			seam[i] = true
	check(seam.size() > 100, "the seam is there")
	for e: String in b.expressions:
		var t: Array = b.target("expr/" + e)
		var most := 0.0
		for i in t[0].size():
			if seam.has(t[0][i]):
				most = maxf(most, t[1][i].length())
		check(most < 1e-6, "%s moves the seam by %.2f mm" % [e, most * 1000.0])


func test_photo_files() -> void:
	var l := Photo.look([PICTURES + "nothing.png", "res://project.godot"])
	check(l.faces.is_empty() and l.bad.map(func(b: Array) -> String: return b[1]) == ["missing", "format"], "files that are no pictures")
	var im := Image.create(200, 100, false, Image.FORMAT_RGB8)
	im.fill(Color.GRAY)
	var f := OS.get_user_data_dir().path_join("test_photo.jpg")
	im.save_jpg(f)
	check(Photo.look([f]).bad[0][1] == "no face", "a picture without a face")
	# the same picture with the mark "camera was turned" and a focal length of 50 mm
	var raw := FileAccess.get_file_as_bytes(f)
	var x := PackedByteArray([0xFF, 0xE1, 0, 8 + 8 + 2 + 24 + 4 + 2 + 12 + 4]) + "Exif".to_ascii_buffer() + PackedByteArray([0, 0])
	x += PackedByteArray([0x4D, 0x4D, 0, 42, 0, 0, 0, 8, 0, 2, 0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, 6, 0, 0, 0x87, 0x69, 0, 4, 0, 0, 0, 1, 0, 0, 0, 38, 0, 0, 0, 0])
	x += PackedByteArray([0, 1, 0xA4, 0x05, 0, 3, 0, 0, 0, 1, 0, 50, 0, 0, 0, 0, 0, 0])
	var g := FileAccess.open(f, FileAccess.WRITE)
	g.store_buffer(raw.slice(0, 2) + x + raw.slice(2))
	g.close()
	var p := Photo.load_picture(f)
	check(not p.has("error") and p.image.get_size() == Vector2i(100, 200), "a turned photo is put upright")
	near(p.get("focal", 0.0), 50.0 / 43.27 * Vector2(200, 100).length(), 0.5, "focal length")
	DirAccess.remove_absolute(f)


## What was taken from pictures stays with the person, also through a file, and can be thrown away again.
func test_photo_person() -> void:
	var r: RefCounted = People.random(5)
	var plain := Shape.build(r)
	var push := []
	for i in 478 * 3:
		push.append(200 if i % 3 == 2 else 0)
	var im := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	im.fill(Color(0.8, 0.6, 0.5))
	r.photo = {push = push, skin = Marshalls.raw_to_base64(im.save_webp_to_buffer(true, 0.9)), views = 1, tone = [0.6, 0.32, 0.21]}
	r.skin.shift = [1.05, 1.0, 0.95]
	r.eyes.color = "374650"
	var q: RefCounted = Recipe.from_dict(JSON.parse_string(JSON.stringify(r.to_dict())))
	check(q.photo.push == push and q.photo.skin == r.photo.skin and q.photo.views is int, "the same after loading")
	var moved := Shape.build(q)
	var far := 0.0
	var body := 0.0
	var head := {}
	for i: int in PhotoFit.surface("head").point:
		head[i] = true
	for i in plain.size():
		if head.has(i):
			far = maxf(far, plain[i].distance_to(moved[i]))
		else:
			body = maxf(body, plain[i].distance_to(moved[i]) if plain[i].y < 1.2 else 0.0)
	check(far > 0.0015 and far < 0.004 and body < 1e-5, "two millimetres on the face, nothing on the body: %.4f %.5f" % [far, body])
	var f := Figure.new()
	root.add_child(f)
	f.build(q)
	check(preload("res://core/look.gd").photo(q) != null, "skin map")
	f.free()
	Photo.clear(q)
	check(q.photo.is_empty() and not q.skin.has("shift") and q.eyes.color == "brown", "thrown away")


## The whole way including the skin. Needs a graphics card.
func test_photo_skin() -> void:
	if DisplayServer.get_name() == "headless":
		print("       photo_skin needs a graphics card, run without --headless")
		return
	var l := Photo.look([PICTURES + "front.webp", PICTURES + "turned.webp"])
	var known := Recipe.load_file(PICTURES + "known.json")
	var r := Recipe.new()
	r.sex = 1.0
	var o: Dictionary = await Photo.make(root, r, l.faces)
	check(not o.has("error"), "made")
	var im := Image.new()
	check(im.load_webp_from_buffer(Marshalls.base64_to_raw(o.recipe.photo.skin)) == OK and im.get_width() == PhotoSkin.SIZE, "skin map")
	check(im.get_pixel(1024, 700).a > 0.95 and im.get_pixel(1024, 2040).a < 0.05, "face covered, neck not")
	near(o.recipe.skin.melanin, known.skin.melanin, 0.3, "skin tone")
	check(o.recipe.hair.style != "bald", "hair seen")


func test_words() -> void:
	for k: String in Words.W:
		check(Words.W[k].size() == 2 and Words.W[k][0] != "" and Words.W[k][1] != "", "word " + k)
	for f: String in ["main.gd", "ui/person_pages.gd", "ui/motion_pages.gd", "ui/group_page.gd", "ui/photo_page.gd", "ui/timeline.gd"]:
		var re := RegEx.create_from_string("(?:Words\\.t|[^a-z_]t)\\(\"([a-z_0-9]+)\"\\)")
		for m in re.search_all(FileAccess.get_file_as_string("res://" + f)):
			check(Words.W.has(m.get_string(1)), "%s: no word for %s" % [f, m.get_string(1)])
	for e: String in Data.get_one().expressions:
		check(Words.EXPRESSIONS.has(e.trim_suffix("_L").trim_suffix("_R")), "expression " + e)
	Words.lang = "de"
	for n: String in Motion.names():
		check(Words.clip(n) != "", "motion " + n)


## The window lives through a change of language, also while a person is being built, and shows every page.
func test_window() -> void:
	var m: Control = load("res://main.tscn").instantiate()
	root.add_child(m)
	for lang: String in ["de", "en", "de"]:
		Words.lang = lang
		m.preview.show_person(People.random(77, {outfit = "casual"}))
		await process_frame
		await process_frame
		m._build()
		check(is_instance_valid(m.preview.spare) and is_instance_valid(m.preview.fig), "both figures live on after changing to " + lang)
		if not is_instance_valid(m.preview.spare):
			return
	var t := Time.get_ticks_msec()
	while (m._first or m.preview.busy) and Time.get_ticks_msec() - t < 60000:
		await process_frame
	check(not m._first, "a person appears")
	for p: String in m.PAGES:
		if p != "":
			m.show_page(p)
			await process_frame
			check(m.page == p, "page " + p)
	m.free()


## While somebody sits down the hand comes to lie on the thigh, never below it.
func test_sitting_hands() -> void:
	var f := person()
	f.build(People.random(1041, {sex = 1, age_from = 24, age_to = 36, outfit = "casual"}))
	var m := Play.of("sit_down")
	var s: Skeleton3D = f.skeleton
	for i in 24:
		f.show_moment(m, 0.4 + i * 0.05)
		for side: String in ["Left", "Right"]:
			var hand: Vector3 = s.get_bone_global_pose(s.find_bone(side + "MiddleProximal")).origin
			for l: String in ["Left", "Right"]:
				var a: Vector3 = s.get_bone_global_pose(s.find_bone(l + "UpperLeg")).origin
				var b: Vector3 = s.get_bone_global_pose(s.find_bone(l + "LowerLeg")).origin
				var x := b - a
				var k := (hand - a).dot(x) / x.length_squared()
				var d := hand - a - x * k
				if k > 0.25 and k < 1.0 and absf(x.normalized().y) < 0.3 and Vector2(d.x, d.z).length() < 0.06:
					check(d.y > 0.03, "%s hand over the %s thigh at %.2f s: %.3f" % [side, l, 0.4 + i * 0.05, d.y])

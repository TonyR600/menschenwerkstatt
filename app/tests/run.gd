extends SceneTree
## Checks the program: godot --headless --path app -s tests/run.gd [-- parts of test names]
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
const HeadExport := preload("res://core/head_export.gd")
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
		if n.begins_with("test_") and (a.is_empty() or Array(a).any(func(x: String) -> bool: return x in n)):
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
	check(f.skeleton.get_bone_count() == 84, "%d bones, not 84" % f.skeleton.get_bone_count())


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
	var kinds: Array = load("res://cli/run.gd").motion_kinds()
	check(kinds.reduce(func(s: int, t: String) -> int: return s + Motion.names(t).size(), 0) == Motion.names().size(), "the list of motions leaves nobody out")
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


## Old names still lead somewhere, every walker has walks from slow to fast, and a person keeps the own walk.
func test_walkers() -> void:
	for n: String in Motion.open().alias:
		check(not Motion.info(n).is_empty() and Motion.length(n) > 0.1, "old name " + n)
	for n: String in Gait.people():
		var p: Dictionary = Gait.people()[n]
		for l: Array in [p.walk, p.run]:
			for i in l.size() - 1:
				check(Motion.clip(l[i]).speed.length() < Motion.clip(l[i + 1]).speed.length(), "%s: %s is slower than %s" % [n, l[i], l[i + 1]])
	check(Gait.own(1.0, 30.0, "Ben") == Gait.own(1.0, 30.0, "Ben"), "the same person walks the same way")
	check(Gait.own(1.0, 30.0, "Ben").begins_with("m") and Gait.own(0.0, 30.0, "Ben").begins_with("w"), "a walk of the own sex")
	var seen := {}
	for i in 30:
		seen[Gait.own(1.0, 35.0, "person %d" % i)] = true
	check(seen.size() > 2, "people walk differently (%d ways)" % seen.size())


## Standing, walking and talking follow each other with recorded steps in between; a standing foot stays where it is.
func test_scene_flows() -> void:
	var f := person()
	var p: RefCounted = Play.new()
	p.clips = [{clip = "stand_m", start = 0.0, length = 1.2}, {clip = "@walk", start = 1.2, length = 5.5, speed = 1.35}, {clip = "@talk", start = 6.7, length = 8.0}]
	p.speech = [{text = "Guten Morgen, wir haben heute sehr viel vor. Die große Maschine läuft endlich wieder!", start = 7.4, lang = "de", rate = 1.0}]
	p.life.glance = 0.0
	p.evaluate(0.0, f.fitted)
	var used: Array = p._main.map(func(c: Dictionary) -> String: return c.clip)
	check(("start_walk_m" in used or "start_walk_w" in used) and "stop_walk_m" in used, "recorded first and last steps: %s" % str(used))
	var slides := []
	var from := [null, null]
	var toe: float = f.joints.LeftToes.z - f.joints.LeftFoot.z
	var rest := Quaternion(Rig.profile()["LeftFoot"].global).inverse()
	var last := {}
	var fast := 0.0
	var i := 0
	while i < 14.5 * 60:
		var e: Dictionary = p.evaluate(i / 60.0, f.fitted)
		var s := Motion.solve(e.pose, f.fitted)
		for k in 2:
			var foot := Motion.bone("LeftFoot" if k == 0 else "RightFoot")
			var x: Vector3 = e.root * (s.x[foot] + s.g[foot] * rest * Vector3(0, -f.fitted.ankle[k], toe))      # sole under the ball
			if e.pose.contact[k] > 0.99 and x.y < 0.009:      # higher up it is already being lifted
				if from[k] == null:
					from[k] = [x, 0.0]
				from[k][1] = maxf(from[k][1], Vector2(x.x - from[k][0].x, x.z - from[k][0].z).length())
			elif from[k] != null:
				slides.append(from[k][1])
				from[k] = null
		for b: String in ["Head", "LeftHand", "RightHand"]:
			var x: Vector3 = e.root * s.x[Motion.bone(b)]
			if last.has(b):
				fast = maxf(fast, x.distance_to(last[b]) * 60.0)
			last[b] = x
		i += 1
	slides.sort()
	check(slides.size() > 8 and slides[int(slides.size() * 0.8)] < 0.021, "a standing foot slides %.1f cm" % (slides[int(slides.size() * 0.8)] * 100.0))
	check(fast < 6.0, "nothing jumps: %.1f m/s" % fast)


## In a group nobody copies the gestures of the others: no stretch of a recording is used by more than two of five.
## (A stricter limit costs quality: independent reviewers marked the talks half a point lower when it was one of four.)
func test_own_gestures() -> void:
	var Talk: GDScript = load("res://core/talk.gd")
	for male: bool in [true, false]:
		var seen := {}
		for s in 40:
			var mine := {}
			for c: Dictionary in Talk.plan({clip = "@talk", start = 0.0, length = 10.0}, [{start = 0.5, length = 9.0, stress = [0.4, 1.5, 2.6, 3.9, 5.2, 6.4, 7.7]}], male, 1000 + s * 7919, {}):
				if c.has("warp"):
					mine["%s %d" % [c.clip, int(c.warp[0].y / 3.0)]] = true
			for k: String in mine:
				seen[k] = seen.get(k, 0) + 1
		check(seen.values().max() <= 16, "%d of 40 people with the same gestures" % seen.values().max())
		check(seen.size() >= 12, "only %d different stretches among 40 people" % seen.size())


## Hands arrive on stressed words, and no recording is stretched beyond what looks natural.
func test_talk() -> void:
	var Talk: GDScript = load("res://core/talk.gd")
	for text: String in ["Guten Morgen, wir haben heute sehr viel vor. Die große Maschine läuft endlich wieder!", "Well, I never thought that this old machine could possibly work again after such a long winter."]:
		for male: bool in [true, false]:
			var lang: String = load("res://core/face_motion.gd").language(text)
			check(lang == ("de" if text.begins_with("Guten") else "en"), "language of the text")
			var sp: Dictionary = load("res://core/face_motion.gd").speak(text, lang)
			var l: Array = Talk.plan({clip = "@talk", start = 0.0, length = 9.0}, [{start = 0.8, length = sp.length, stress = sp.stress}], male, 3, {})
			var t := 0.0
			for c: Dictionary in l:
				near(c.start, t, 0.01, "no gap in the plan")
				t = c.start + c.length
				if not c.has("warp"):
					continue
				check(String(c.clip).begins_with("speech_m" if male else "speech_w") or String(c.clip).ends_with("_m" if male else "_w"), "a speaker of the own sex")
				var before: float = Talk.at(c.warp, c.start)
				for i in range(1, int(c.length * 30.0)):
					var now: float = Talk.at(c.warp, c.start + i / 30.0)
					var rate := (now - before) * 30.0
					if rate < 0.7 or rate > 1.45:
						check(false, "stretched %.2f times at %.2f" % [rate, c.start + i / 30.0])
					before = now
				var near_ := 0
				var all := 0
				for s: Array in Motion.info(c.clip).strokes:
					for i in range(1, c.warp.size()):
						if absf(c.warp[i].y - s[0]) < 0.001 and c.warp[i].x < c.start + c.length:
							all += 1
							near_ += 1 if sp.stress.any(func(x: float) -> bool: return absf(x + 0.8 - c.warp[i].x) < 0.15) else 0
				check(all == 0 or near_ >= all * 0.6, "%d of %d strokes on a stress" % [near_, all])
			near(t, 9.0, 0.25, "the plan fills the entry")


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


## How far a joint is bent, turned about its bone and pushed aside, in degrees.
func _joint(s: Dictionary, bone: String) -> Vector3:
	var q: Quaternion = Quaternion(Rig.profile()[bone].local).inverse() * (s.rot[Motion.bone(bone)] as Quaternion)
	if q.w < 0.0:
		q = -q
	return q.get_axis() * rad_to_deg(q.get_angle()) if q.w < 0.99999 else Vector3.ZERO


## Elbows and knees are hinges, a knee never opens to the front, the trunk turns no further than trunks do.
func test_hinges() -> void:
	var f := person()
	for n: String in ["@walk", "@stand", "@wait", "@talk", "run_m", "wave_m", "speech_w4", "speech_m8"]:
		var p: RefCounted = Play.new()
		p.clips = [{clip = n, start = 0.0, length = 9.0}]
		var worst := {elbow = 0.0, knee = 0.0, open = 99.0}
		for i in 60:
			var s := Motion.solve(p.evaluate(0.2 + i * 0.13, f.fitted).pose, f.fitted)
			for side: String in ["Left", "Right"]:
				var elbow := _joint(s, side + "LowerArm")
				var knee := _joint(s, side + "LowerLeg")
				worst.elbow = maxf(worst.elbow, absf(elbow.z))
				worst.knee = maxf(worst.knee, maxf(absf(knee.z), absf(knee.y)))
				worst.open = minf(worst.open, knee.x)
		check(worst.elbow < 12.0 and worst.knee < 8.0 and worst.open > -2.0, "%s: elbow %.0f and knee %.0f degrees off their hinge, knee opens to %.0f" % [n, worst.elbow, worst.knee, worst.open])


## The shoulder goes along with the arm: a third of the way up it has hardly risen, overhead by a good 20 degrees.
func test_shoulder_rhythm() -> void:
	var up := func(deg: float) -> float:
		var arm := Vector3(sin(deg_to_rad(deg)), -cos(deg_to_rad(deg)), 0.0)
		var q := Motion.girdle(arm, true)
		return rad_to_deg(asin((q * Vector3(1, 0, 0)).y))
	check(absf(up.call(20.0)) < 5.0, "hanging arm: shoulder lifted %.1f degrees" % up.call(20.0))
	check(up.call(90.0) > 6.0 and up.call(90.0) < 14.0, "level arm: shoulder lifted %.1f degrees" % up.call(90.0))
	check(up.call(160.0) > 18.0 and up.call(160.0) < 30.0, "arm overhead: shoulder lifted %.1f degrees" % up.call(160.0))


## Someone who stands has the shoulders at the height people have them (0.82 of the body) and is in balance over the feet.
func test_standing_like_people() -> void:
	var f := person()
	var tall := 0.0
	for p: Vector3 in f.points:
		tall = maxf(tall, p.y)
	for n: String in ["stand_m", "wait_m", "talk_m", "speech_m5", "speech_m9", "stand_w", "wait_w", "talk_w", "speech_w5", "speech_w13"]:
		var ahead := []
		var right_leg := 0
		var clear := 0
		var knee := []
		var high := []
		for i in 40:
			var s := Motion.solve(Motion.sample(n, Motion.length(n) * i / 40.0), f.fitted)
			var x := func(b: String) -> Vector3: return s.x[Motion.bone(b)]
			var hip: Vector3 = (x.call("LeftUpperLeg") + x.call("RightUpperLeg")) / 2.0
			var top: Vector3 = (x.call("LeftUpperArm") + x.call("RightUpperArm")) / 2.0
			var feet: Vector3 = (x.call("LeftFoot") + x.call("RightFoot")) / 2.0
			var front: Vector3 = ((s.g[0] as Quaternion) * Vector3(0, 0, 1) * Vector3(1, 0, 1)).normalized()
			ahead.append((hip.lerp(top, 0.4) - feet).dot(front))      # about where the centre of gravity is
			knee.append(minf(_joint(s, "LeftLowerLeg").x, _joint(s, "RightLowerLeg").x))
			high.append(top.y / tall)
			# whoever has the weight on one leg stands on the straight one
			var across: Vector3 = (x.call("LeftFoot") - x.call("RightFoot")) * Vector3(1, 0, 1)
			var load := 0.5 + (hip.lerp(top, 0.4) - feet).dot(across) / across.length_squared()
			var bend := _joint(s, "LeftLowerLeg").x - _joint(s, "RightLowerLeg").x
			if absf(load - 0.5) > 0.12 and absf(bend) > 4.0:
				clear += 1
				right_leg += 1 if (load > 0.5) == (bend < 0.0) else 0
		for l: Array in [ahead, knee, high]:
			l.sort()
		check(ahead[20] > 0.0 and ahead[20] < 0.10, "%s: weight %.0f mm in front of the ankles" % [n, ahead[20] * 1000.0])
		check(knee[20] < 14.0, "%s: stands with knees bent %.0f degrees" % [n, knee[20]])
		check(right_leg >= clear * 0.75, "%s: stands on the bent leg in %d of %d moments" % [n, clear - right_leg, clear])
		if n.begins_with("stand"):      # the joint lies about 3 % of the height below the top of the shoulder
			check(high[20] > 0.770 and high[20] < 0.805, "%s: shoulders at %.3f of the height" % [n, high[20]])


## How far a bone leans to the front (x) and to the side (y) against somebody standing straight, degrees.
func _lean(s: Dictionary, bone: String) -> Vector2:
	var hips: Quaternion = s.g[0]
	var front := (hips * Vector3(0, 0, 1) * Vector3(1, 0, 1)).normalized()
	var up: Vector3 = (s.g[Motion.bone(bone)] as Quaternion) * Quaternion(Rig.profile()[bone].global).inverse() * Vector3.UP
	return Vector2(rad_to_deg(atan2(up.dot(front), up.y)), rad_to_deg(atan2(up.dot(Vector3.UP.cross(front)), up.y)))


## Somebody waving moves the forearm: chest, pelvis and head hold still (measured: 2 degrees while the forearm swings by 40).
func test_wave_body_still() -> void:
	var f := person()
	for n: String in ["wave_m", "wave_w"]:
		var most := {}
		var arm := []
		var t := 0.0
		while t < Motion.length(n) - 0.4:
			var lo := {}
			var hi := {}
			var swing := Vector2(INF, -INF)
			for i in 11:      # within one beat
				var s := Motion.solve(Motion.sample(n, t + i * 0.04), f.fitted)
				for b: String in ["Hips", "UpperChest", "Head"]:
					var a := _lean(s, b)
					lo[b] = (lo.get(b, a) as Vector2).min(a)
					hi[b] = (hi.get(b, a) as Vector2).max(a)
				var fore: Vector3 = s.x[Motion.bone("RightHand")] - s.x[Motion.bone("RightLowerArm")]
				var a := rad_to_deg(atan2(-fore.x, fore.y))
				swing = Vector2(minf(swing.x, a), maxf(swing.y, a))
				if fore.normalized().y < 0.7:
					swing = Vector2(-999, 999)
			if swing.y - swing.x < 200.0:      # the hand is up all the time
				arm.append(swing.y - swing.x)
				for b: String in lo:
					most[b] = maxf(most.get(b, 0.0), maxf(hi[b].x - lo[b].x, hi[b].y - lo[b].y))
			t += 0.1
		check(arm.size() > 5 and arm.max() > 24.0, "%s: the forearm swings by %.0f degrees" % [n, arm.max() if arm.size() else 0.0])
		for b: String in most:
			check(most[b] < 3.5, "%s: %s moves by %.1f degrees within a beat" % [n, b, most[b]])


## The waving hand is no paddle: the palm turns against the swing of the forearm, wrist and fingers give way, and on the way down
## the hand does not hang from a bent wrist. (Measured: wrist 7 to 27, fingers 2 to 18 degrees from end to end, docs/recherche/02_anatomie.md 3.6.)
func test_waving_hand() -> void:
	var f := person()
	for n: String in ["wave_m", "wave_w"]:
		var side := PackedFloat32Array()
		var palm := PackedFloat32Array()
		var give := {RightHand = [], RightIndexProximal = [], RightMiddleProximal = [], RightRingProximal = [], RightLittleProximal = []}
		var hang := -99.0
		var up := false
		for i in int(Motion.length(n) * 25.0):
			var s := Motion.solve(Motion.sample(n, i * 0.04), f.fitted)
			var fore: Vector3 = (s.x[Motion.bone("RightHand")] - s.x[Motion.bone("RightLowerArm")]).normalized()
			if fore.y > 0.8:
				up = true
				var q: Vector3 = (s.g[Motion.bone("RightHand")] as Quaternion) * Quaternion(Rig.profile()["RightHand"].global).inverse() * Vector3.DOWN
				side.append(rad_to_deg(atan2(-fore.x, fore.y)))
				palm.append(rad_to_deg(atan2(-q.x, q.z)))
				for b: String in give:
					give[b].append(_joint(s, b).x)
			elif up and fore.y > -0.4:
				hang = maxf(hang, _joint(s, "RightHand").x)
		var ms := 0.0
		var mp := 0.0
		for i in side.size():
			ms += side[i] / side.size()
			mp += palm[i] / side.size()
		var both := 0.0
		var own := 0.0
		for i in side.size():
			both += (side[i] - ms) * (palm[i] - mp)
			own += (side[i] - ms) ** 2
		check(side.size() > 30 and both / own < -0.3 and both / own > -2.0, "%s: the palm turns by %.1f degrees with every degree of the forearm" % [n, both / own])
		for b: String in give:
			var w := 0.0      # within one beat, on average
			for i in give[b].size() - 13:
				var l: Array = give[b].slice(i, i + 13)
				w += (l.max() - l.min()) / (give[b].size() - 13)
			check(w > 5.0 and w < 30.0, "%s: %s gives way by %.1f degrees with every beat" % [n, b, w])
		check(hang < 6.0, "%s: the hand hangs by %.0f degrees when the arm goes down" % [n, hang])


## Arms of someone walking: the elbow opens and closes and is never a stick, the fingers stay half closed also behind the body.
func test_walking_arms() -> void:
	var f := person()
	for sex: float in [1.0, 0.0]:
		var p: RefCounted = Play.of("@walk")
		p.clips[0].length = 12.0
		var elbow := {}
		var finger := {}
		for i in 80:
			var s := Motion.solve(p.evaluate(2.0 + i * 0.03, f.fitted).pose, f.fitted)
			for side: String in ["Left", "Right"]:
				var x := func(b: String) -> Vector3: return s.x[Motion.bone(side + b)]
				var a := rad_to_deg((x.call("LowerArm") - x.call("UpperArm")).angle_to(x.call("Hand") - x.call("LowerArm")))
				var c := _joint(s, side + "MiddleIntermediate").x
				elbow[side] = Vector2(minf((elbow.get(side, Vector2(a, a)) as Vector2).x, a), maxf((elbow.get(side, Vector2(a, a)) as Vector2).y, a))
				finger[side] = Vector2(minf((finger.get(side, Vector2(c, c)) as Vector2).x, c), maxf((finger.get(side, Vector2(c, c)) as Vector2).y, c))
		for side: String in elbow:
			var e: Vector2 = elbow[side]
			var g: Vector2 = finger[side]
			check(e.x > 9.0 and e.y - e.x > 11.0 and e.y < 60.0, "walking, %s elbow bends %.0f to %.0f degrees" % [side, e.x, e.y])
			check(g.x > 14.0 and g.y < 62.0 and g.y - g.x < 26.0, "walking, %s middle finger bent %.0f to %.0f degrees" % [side, g.x, g.y])


## Whoever runs leans with the whole back: no hollow in the loins under ribs held upright.
func test_running_back() -> void:
	var f := person()
	for n: String in ["jog_m", "jog_m2", "run_m", "run_m2", "run_fast_m", "sprint"]:
		var loins := 0.0
		var ribs := 0.0
		for i in 40:
			var s := Motion.solve(Motion.sample(n, Motion.length(n) * i / 40.0), f.fitted)
			loins += _lean(s, "Spine").x / 40.0
			ribs += _lean(s, "UpperChest").x / 40.0
		check(ribs > loins and ribs - loins < 9.0 and ribs > 5.0 and ribs < 18.0, "%s: loins lean %.0f, ribs %.0f degrees" % [n, loins, ribs])


## In no recording of somebody who stands a foot stands on its edge. (In three of them the sensor of a foot had slipped.)
func test_flat_soles() -> void:
	var up := Quaternion(Rig.profile()["LeftFoot"].global).inverse() * Vector3(1, 0, 0)
	for n: String in Motion.names("talk") + Motion.names("idle"):
		var bad := 0
		var all := 0
		for i in 30:
			var p: RefCounted = Motion.sample(n, Motion.length(n) * i / 30.0)
			if p.hips.y < 0.85:
				continue
			for k in 2:
				if p.contact[k] > 0.95:
					all += 1
					bad += 1 if absf(rad_to_deg(asin(clampf((Play._sole(p, k) * up).y, -1.0, 1.0)))) > 9.0 else 0
		check(bad <= all * 0.05, "%s: a sole stands on its edge in %d of %d moments" % [n, bad, all])


## Who comes to a stand and begins to talk, or talks and stops, does not drag a foot over the ground: it stays or is lifted.
func test_no_dragging() -> void:
	for n: int in [13, 49, 9]:
		var f: Node3D = Figure.new()
		f.with_shapes = false
		root.add_child(f)
		f.build(People.random(n, {sex = 1.0}))
		var toe: float = f.joints.LeftToes.z - f.joints.LeftFoot.z
		var rest := Quaternion(Rig.profile()["LeftFoot"].global).inverse()
		var p: RefCounted = Play.new()
		p.clips = [{clip = "@walk", start = 0.0, length = 2.6, speed = 1.35}, {clip = "@talk", start = 2.6, length = 4.0}, {clip = "@stand", start = 6.6, length = 3.0}]
		p.speech = [{text = "Guten Morgen, wir haben heute viel vor.", start = 3.0, lang = "de", rate = 1.0}]
		p.life.glance = 0.0
		var from := [null, null]
		var far := 0.0
		for i in range(int(2.0 * 15), int(9.0 * 15)):
			var e: Dictionary = p.evaluate(i / 15.0, f.fitted)
			var s := Motion.solve(e.pose, f.fitted)
			for k in 2:
				var foot := Motion.bone("LeftFoot" if k == 0 else "RightFoot")
				var x: Vector3 = e.root * (s.x[foot] + s.g[foot] * rest * Vector3(0, -f.fitted.ankle[k], toe))
				if e.pose.contact[k] < 0.95 or x.y > 0.007:
					from[k] = null
				elif from[k] == null:
					from[k] = x
				else:
					far = maxf(far, Vector2(x.x - from[k].x, x.z - from[k].z).length())
		check(far < 0.030, "person %d drags a foot %.1f cm" % [n, far * 100.0])
		f.free()


## Everybody stands in a way of their own, the same in every scene: feet closer or wider, now the left and now the right one in
## front, on this leg or on that one. And nobody stands in a way people do not.
func test_own_stance() -> void:
	var wide := []
	var ahead := []
	var load := []
	for k in 16:
		var f: Node3D = Figure.new()
		f.with_shapes = false
		root.add_child(f)
		f.build(People.random(900 + k, {sex = float(k % 2)}))
		var place := []
		for seed: int in [1, 4]:
			var p: RefCounted = Play.of("@stand")
			p.clips[0].length = 9.0
			p.seed = seed
			var sum := Vector3.ZERO
			for i in 12:
				var s := Motion.solve(p.evaluate(0.3 + i * 0.4, f.fitted).pose, f.fitted)
				var hips: Quaternion = (s.g[0] as Quaternion) * Quaternion(Rig.profile().Hips.global).inverse()
				var front := (hips * Vector3(0, 0, 1) * Vector3(1, 0, 1)).normalized()
				var left := Vector3.UP.cross(front)
				var d: Vector3 = s.x[Motion.bone("LeftFoot")] - s.x[Motion.bone("RightFoot")]
				var h: Vector3 = s.x[0] - s.x[Motion.bone("RightFoot")]
				sum += Vector3(d.dot(left), d.dot(front), h.dot(left) / d.dot(left)) / 12.0
			place.append(sum)
		wide.append(place[0].x * 1000.0)
		ahead.append(place[0].y * 1000.0)
		load.append(place[0].z)
		check(place[0].x > 0.07 and place[0].x < 0.36 and place[0].z > 0.08 and place[0].z < 0.92, "person %d: feet %.0f mm apart, %.0f %% on the left leg" % [k, place[0].x * 1000.0, place[0].z * 100.0])
		check((place[0] - place[1] as Vector3).length() < 0.2 and absf(place[0].y - place[1].y) < 0.07, "person %d stands the same way in another scene" % k)
		f.free()
	var spread := func(l: Array) -> float:
		var mean: float = l.reduce(func(a: float, b: float) -> float: return a + b) / l.size()
		return sqrt(l.reduce(func(a: float, b: float) -> float: return a + (b - mean) * (b - mean), 0.0) / l.size())
	check(spread.call(wide) > 22.0, "distance of the feet differs by %.0f mm between people" % spread.call(wide))
	check(spread.call(ahead) > 35.0 and ahead.min() < -25.0 and ahead.max() > 25.0, "one foot in front: %.0f to %.0f mm" % [ahead.min(), ahead.max()])
	check(load.min() < 0.38 and load.max() > 0.62, "carrying leg: %.0f to %.0f %% on the left one" % [load.min() * 100.0, load.max() * 100.0])


## Who waits is no post: the weight goes from leg to leg, the feet take steps and do not slide, hands and eyes find something to do.
## Two who wait side by side do not do the same.
func test_waiting() -> void:
	var rows := {}
	for n: int in [900, 903, 908, 909]:
		var f: Node3D = Figure.new()
		f.with_shapes = false
		root.add_child(f)
		f.build(People.random(n, {sex = float(n % 2)}))
		var p: RefCounted = Play.of("@wait")
		p.clips[0].length = 24.0
		var toe: float = f.joints.LeftToes.z - f.joints.LeftFoot.z
		var rest := Quaternion(Rig.profile()["LeftFoot"].global).inverse()
		var from := [null, null]
		var was := [true, true]
		var far := 0.0
		var steps := 0
		var over := 0
		var way := 0
		var mark := 0.5
		var away := 0.0
		var floats := 0.0
		for i in 23 * 12:
			var e: Dictionary = p.evaluate(0.3 + i / 12.0, f.fitted)
			var s := Motion.solve(e.pose, f.fitted)
			var low := INF
			for k in 2:
				var foot := Motion.bone("LeftFoot" if k == 0 else "RightFoot")
				for z: float in [toe, -0.04]:
					low = minf(low, (s.x[foot] + s.g[foot] * rest * Vector3(0, -f.fitted.ankle[k], z)).y)
				var x: Vector3 = e.root * (s.x[foot] + s.g[foot] * rest * Vector3(0, -f.fitted.ankle[k], toe * 0.5))      # the middle of the foot: it may turn a little under who steps
				if e.pose.contact[k] < 0.95 or x.y > 0.007:
					from[k] = null
				elif from[k] == null:
					from[k] = x
				else:
					far = maxf(far, Vector2(x.x - from[k].x, x.z - from[k].z).length())
				steps += int(was[k] and e.pose.contact[k] <= 0.5)
				was[k] = e.pose.contact[k] > 0.5
			var right: Vector3 = s.x[Motion.bone("RightFoot")]
			var side: Vector3 = (s.x[Motion.bone("LeftFoot")] - right) * Vector3(1, 0, 1)
			var load: float = (s.x[0] - right).dot(side) / maxf(side.length_squared(), 0.0025)
			if absf(load - mark) > 0.18 and int(signf(load - mark)) != way:      # over to the other leg
				way = int(signf(load - mark))
				over += 1
				mark = load
			elif way != 0:
				mark = maxf(mark, load) if way > 0 else minf(mark, load)
			away = maxf(away, Vector2((e.root * s.x[0]).x, (e.root * s.x[0]).z).length())
			floats = maxf(floats, low)
		rows[n] = p._main.map(func(c: Dictionary) -> String: return "%s %.1f %s" % [c.clip, c.get("from", 0.0), c.get("mirror", false)])
		check(over >= 4 and steps >= 2, "person %d waits: weight goes over %d times, %d steps" % [n, over, steps])
		check(far < 0.03, "person %d slides %.1f cm while waiting" % [n, far * 100.0])
		check(away < 1.0, "person %d goes %.2f m away while waiting" % [n, away])
		check(floats < 0.012, "person %d is %.1f cm above the ground while waiting" % [n, floats * 100.0])
		f.free()
	for a: int in rows:
		for b: int in rows:
			check(a >= b or rows[a] != rows[b], "persons %d and %d wait in the same way" % [a, b])
	var busy := func(energy: float) -> float:      # how far pelvis and hands go in a minute
		var p: RefCounted = Play.of("@wait")
		p.clips[0].merge({length = 60.0, energy = energy}, true)
		var old := []
		var way := 0.0
		for i in 240:
			var e: Dictionary = p.evaluate(i / 4.0, person().fitted)
			var s := Motion.solve(e.pose, person().fitted)
			var x := ["Hips", "LeftHand", "RightHand"].map(func(n: String) -> Vector3: return e.root * s.x[Motion.bone(n)])
			for k in old.size():
				way += (x[k] as Vector3).distance_to(old[k])
			old = x
		return way
	var most: float = busy.call(1.0)
	var least: float = busy.call(0.0)
	check(most > least * 1.3, "hands and pelvis of the restless one go %.1f m in a minute, of the patient one %.1f m" % [most, least])


## Hands folded in front stay together before a belly of any size and do not go into it.
func test_folded_hands() -> void:
	for heavy: float in [0.2, 0.9]:
		for sex: float in [0.0, 1.0]:
			var f: Node3D = Figure.new()
			f.with_shapes = false
			root.add_child(f)
			var r: RefCounted = People.random(77, {sex = sex})
			r.weight = heavy
			f.build(r)
			var p: RefCounted = Play.of("@stand")
			p.clips[0].length = 7.0
			p.evaluate(0.0, f.fitted)
			p._stand.hands = "clasp"
			p._plan_hands()
			var far := 0.0
			var deep := 0.0
			for i in 12:
				var pose: RefCounted = p.evaluate(0.5 + i * 0.3, f.fitted).pose
				var s := Motion.solve(pose, f.fitted)
				Motion.to_rest(s, pose, f.fitted)
				Motion.to_touch(s, pose, f.fitted)
				Motion.keep_out(s, f.fitted, pose)
				Motion.clasp(s, pose, f.fitted)
				far = maxf(far, Motion._palm(s, f.fitted, 0).distance_to(Motion._palm(s, f.fitted, 1)))
				for side in 2:
					deep = maxf(deep, Motion._out_of(s, f.fitted, Motion._palm(s, f.fitted, side), 0.02).length())
			check(far < 0.075 and deep < 0.02, "folded hands %.0f mm apart, %.0f mm in the belly (weight %.1f)" % [far * 1000.0, deep * 1000.0, heavy])
			f.free()


## Hands find each other and part calmly, one after the other, and the hand that waves goes up straight from where it lay.
func test_folding() -> void:
	for n in 4:
		var f := person_of(n)
		var p: RefCounted = Play.new()
		p.clips = [{clip = "@stand", start = 0.0, length = 24.0}]
		p.life.glance = 0.0
		p.evaluate(0.0, f.fitted)
		p._stand.hands = "clasp"
		p._plan_hands()
		var folds: Dictionary = p._main[0].habits[1]
		var most := 0.0
		var pull := 0.0
		var arrive := [INF, INF]
		var leave := [INF, INF]
		for part: Array in [[folds.on - 0.2, arrive], [p._main[0].habits[0].off[0] - 0.2, leave]]:
			var old := [Vector3.ZERO, Vector3.ZERO]
			var first := [Vector3.ZERO, Vector3.ZERO]
			for i in 50:
				var t: float = part[0] + i / 20.0
				var s := hands_at(p, t, f)
				for k in 2:
					var x: Vector3 = s.x[f.fitted.arms[k][2]] - s.x[0]
					if i == 0:
						first[k] = x
					else:
						most = maxf(most, x.distance_to(old[k]) * 20.0)
					if part[1][k] == INF and x.distance_to(first[k]) > 0.12:
						part[1][k] = t
					old[k] = x
				pull = maxf(pull, s.pull)
		check(most < 1.15 and pull < 0.015, "folding: %.2f m/s, at the end the hands are pulled %.0f mm" % [most, pull * 1000.0])
		check(absf(arrive[0] - arrive[1]) > 0.12 and absf(leave[0] - leave[1]) > 0.12, "folding: one hand %.2f s before the other, parting %.2f s" % [absf(arrive[0] - arrive[1]), absf(leave[0] - leave[1])])
		f.free()
	var f := person_of(1)
	var p: RefCounted = Play.new()
	p.clips = [{clip = "@stand", start = 0.0, length = 6.0}, {clip = "wave_m", start = 6.0, length = 4.0, blend = 0.5}]
	p.evaluate(0.0, f.fitted)
	p._stand.hands = "clasp"
	p._plan_hands()
	var up: Array = p._main[1].takes[0].quick if p._main[1].has("takes") else [false, false]
	check(up[0] != up[1], "one hand waves out of folded hands: %s" % [up])
	var k := 0 if up[0] else 1
	var low := INF
	var from := 0.0
	for i in 24:
		var s := hands_at(p, 5.0 + i * 0.1, f)
		var y: float = (s.x[f.fitted.arms[k][2]] - s.x[0]).y
		from = y if i == 0 else from
		low = minf(low, y)
	check(from - low < 0.10, "the hand that waves drops by %.0f mm first" % ((from - low) * 1000.0))
	f.free()


func person_of(n: int) -> Node3D:
	var f: Node3D = Figure.new()
	f.with_shapes = false
	root.add_child(f)
	f.build(People.random(300 + n, {sex = float(n % 2)}))
	return f


## The hands as the figure shows them, and how far the last step pulled them together.
func hands_at(p: RefCounted, t: float, f: Node3D) -> Dictionary:
	var e: Dictionary = p.evaluate(t, f.fitted)
	var s := Motion.solve(e.pose, f.fitted)
	Motion.to_rest(s, e.pose, f.fitted)
	Motion.to_touch(s, e.pose, f.fitted)
	Motion.keep_out(s, f.fitted, e.pose)
	var was := [Motion._palm(s, f.fitted, 0), Motion._palm(s, f.fitted, 1)]
	Motion.clasp(s, e.pose, f.fitted)
	s.pull = maxf(Motion._palm(s, f.fitted, 0).distance_to(was[0]), Motion._palm(s, f.fitted, 1).distance_to(was[1])) if e.pose.touch[2] > 0.99 else 0.0
	return s


## Somebody who stands is still for a while and stirs again: as in recordings, not wavering all the time.
func test_stillness() -> void:
	var still := 0
	var all := 0
	for n in 3:
		var f := person_of(20 + n)
		var p: RefCounted = Play.of("@stand")
		p.clips[0].length = 16.0
		p.life.glance = 0.4
		var old := Vector3.INF
		for i in 150:
			var x: Vector3 = Motion.solve(p.evaluate(i / 10.0, f.fitted).pose, f.fitted).x[Motion.bone("Head")]
			if old != Vector3.INF:
				all += 1
				still += int(x.distance_to(old) < 0.002)
			old = x
		f.free()
	check(still > all * 0.15 and still < all * 0.7, "the head is still %.0f %% of the time" % (still * 100.0 / all))


## While one hand talks the other one joins in or rests: it does not wait half raised for nothing.
func test_other_hand_rests() -> void:
	var f := person()
	var idle := 0
	var all := 0
	for n: String in ["speech_m5", "speech_m12", "moderate_m", "talk3_m", "talk4_m"]:
		var up := [[], []]
		var at := [[], []]
		var frames := int(minf(Motion.length(n), 40.0) * 10.0)
		for i in frames:
			var s := Motion.solve(Motion.sample(n, i * 0.1), f.fitted)
			var chest := (s.g[Motion.bone("UpperChest")] as Quaternion).inverse()
			for k in 2:
				var side: String = ["Left", "Right"][k]
				var hand: Vector3 = s.x[Motion.bone(side + "Hand")]
				up[k].append(rad_to_deg((hand - s.x[Motion.bone(side + "LowerArm")]).angle_to(Vector3.DOWN)))
				at[k].append(chest * (hand - s.x[Motion.bone("UpperChest")]))
		var speed := func(k: int, i: int) -> float:
			return (at[k][mini(i + 1, frames - 1)] as Vector3).distance_to(at[k][maxi(i - 1, 0)]) * 5.0 if up[k][i] > 50.0 else 0.0
		for k in 2:
			for i in frames:
				all += 1
				if up[k][i] < 28.0 or up[1 - k][i] < 45.0:
					continue
				var own := 0.0
				var other := 0.0
				for j in range(maxi(i - 7, 0), mini(i + 8, frames)):
					own = maxf(own, speed.call(k, j))
					other = maxf(other, speed.call(1 - k, j))
				idle += 1 if own < 0.45 and other > own * 1.3 else 0
	check(idle < all * 0.05, "a hand hovers for nothing in %.1f %% of the time" % (100.0 * idle / all))


## A hand bends at the wrist with a stroke. Held bent for longer it looks like a cramp.
func test_no_cramped_hand() -> void:
	var bent := 0
	var all := 0
	for n: String in ["speech_m12", "speech_w2", "speech_w10", "speech_w13", "talk3_m", "moderate_w"]:
		for side: String in ["Left", "Right"]:
			var way: Array[Vector3] = []
			for i in int(minf(Motion.length(n), 60.0) * 10.0):
				way.append(Motion.sample(n, i * 0.1).rot[Motion.bone(side + "Hand")] * Vector3.UP)
			for i in range(3, way.size() - 3):
				var mean := Vector3.ZERO
				for j in range(-3, 4):
					mean += way[i + j]
				all += 1
				bent += 1 if rad_to_deg(mean.angle_to(Vector3.UP)) > 25.0 else 0
	check(bent < all * 0.02, "a hand is held bent in %.1f %% of the time" % (100.0 * bent / all))


## Hands that let go of each other move apart, they do not jump: neither with palms that face away nor with crossed wrists.
func test_letting_go() -> void:
	var f := person()
	var p: RefCounted = Play.of("speech_m8")
	var hand := Motion.bone("LeftHand")
	var x := PackedVector3Array()
	for i in int(8.0 * 60.0):
		var e: Dictionary = p.evaluate(36.0 + i / 60.0, f.fitted)
		var s := Motion.solve(e.pose, f.fitted)
		Motion.to_rest(s, e.pose, f.fitted)
		Motion.to_touch(s, e.pose, f.fitted)
		Motion.keep_out(s, f.fitted, e.pose)
		Motion.clasp(s, e.pose, f.fitted)
		x.append(s.x[hand])
	var most := 0.0
	for i in range(1, x.size() - 1):
		most = maxf(most, (x[i + 1] - 2.0 * x[i] + x[i - 1]).length() * 60.0)
	check(most < 2.2, "a hand jumps by %.1f m/s from one picture to the next" % most)


## Whoever shifts a foot while talking, waiting or sitting down lifts it: no step slides over the ground.
func test_steps_are_lifted() -> void:
	var f := person()
	var toe: float = f.joints.LeftToes.z - f.joints.LeftFoot.z
	var rest := Quaternion(Rig.profile()["LeftFoot"].global).inverse()
	for n: String in ["speech_m2", "speech_m10", "speech_w14", "talk4_m", "stand3_w", "sit_down_m", "sit_down_w", "sit_down2_w", "stand_up_m"]:
		var steps := 0
		var most := 0.0
		for k in 2:
			var foot := Motion.bone("LeftFoot" if k == 0 else "RightFoot")
			var last := Vector3.INF
			var drag := 0.0
			for i in int(minf(Motion.length(n), 40.0) * 30.0):
				var p := Motion.sample(n, i / 30.0)
				if p.contact[k] > 0.9:
					steps += 1 if last != Vector3.INF else 0
					last = Vector3.INF
					drag = 0.0
					continue
				var s := Motion.solve(p, f.fitted)
				var x: Vector3 = s.x[foot] + s.g[foot] * rest * Vector3(0, -f.fitted.ankle[k], toe)
				if last != Vector3.INF and x.y < 0.007:
					drag += Vector2(x.x - last.x, x.z - last.z).length()
				last = x
				most = maxf(most, drag)
		check(steps > 0 and most < 0.035, "%s: a foot slides %.1f cm in one of %d steps" % [n, most * 100.0, steps])


## Whoever stands has the feet side by side or one before the other, never on one line, whatever came before; and a small step on
## the spot is no marching: the ankle rises by a few centimetres.
func test_feet_apart() -> void:
	for n: int in [30, 60, 66, 35]:
		var f: Node3D = Figure.new()
		f.with_shapes = false
		root.add_child(f)
		f.build(People.random(n, {sex = float(n % 2), age_from = 25, age_to = 45}))
		for kind: String in ["wave", "@wait"]:
			var p := Play.new()
			p.clips = [{clip = "@stand", start = 0.0, length = 6.0}, {clip = "wave_m" if n % 2 else "wave_w", start = 6.0}, {clip = "@stand", start = 10.0, length = 14.0}] if kind == "wave" else [{clip = "@wait", start = 0.0, length = 24.0}]
			var narrow := 0
			var all := 0
			var low := INF
			var high := 0.0
			for i in 160:
				var q: RefCounted = p.evaluate(i * 0.15, f.fitted).pose
				var y: float = (Play._heading(Play._sole(q, 0)) + Play._heading(Play._sole(q, 1))) * 0.5
				var apart: float = (Quaternion(Vector3.UP, -y) * ((q.ankle[0] as Vector3) - q.ankle[1])).x * f.fitted.hip
				var up: float = maxf(q.ankle[0].y, q.ankle[1].y) * f.fitted.hip
				low = minf(low, up)
				high = maxf(high, up)
				if up < 0.085 * f.fitted.hip:
					all += 1
					narrow += 1 if apart < 0.09 else 0
			check(all > 60 and narrow < 0.05 * all, "person %d, %s: feet nearly on a line in %d of %d pictures" % [n, kind, narrow, all])
			if kind == "wave":
				check(high - low < 0.052 and high - low > 0.015, "person %d: a small step lifts the ankle by %.1f cm" % [n, (high - low) * 100.0])
		f.free()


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
	check(sk.get_bone_count() == 84, "all bones arrive")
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


## Under a standing collar nothing is left that could come through the jacket. Without a collar the skin stays all around the neckline.
func test_collar() -> void:
	for n: String in ["jacket", "sweater"]:
		var r: RefCounted = Recipe.new()
		r.outfit = ["tshirt", n, "jeans"]
		var f: Node3D = Figure.new()
		f.with_shapes = false
		root.add_child(f)
		f.build(r)
		var it := Cloth.item(n)
		var hidden: PackedByteArray = Cloth.dress(f).hidden
		var left := 0      # covered by this top, but there
		for k in hidden.size():
			var p: Vector3 = f.points[k]
			if p.y > f.joints.Chest.y and absf(p.x) < 0.1 and it.cover[k >> 3] & (1 << (k & 7)) and not hidden[k]:
				left += 1
		check(left < 150 if n == "jacket" else left > 150, "%s: %d points of the skin left at the neck" % [n, left])
		f.free()


## Hands that go to the face stay on it: no fingertip lies behind the skin of mouth, cheeks and chin.
func test_hands_at_face() -> void:
	for n in 2:
		var f := person_of(n)
		var at: int = f.skeleton.find_bone("Head")
		var face := PackedVector3Array()
		for i: int in f._surf["head"].point:
			var p: Vector3 = f.points[i] - f.joints.Head
			if p.y < 0.03 and p.z > 0.02 and f._mostly(i) == Array(f.data.bones).find("Head"):
				face.append(p)
		for c: String in ["touch_face_m", "touch_face_w", "think_m", "think_w", "hit_stagger", "take_cover2"]:
			var deep := 0.0
			var play := Play.of(c)
			for k in int(Motion.length(c) * 5.0):
				f.show_moment(play, k / 5.0)
				var h: Transform3D = f.skeleton.get_bone_global_pose(at) * Transform3D(f.skeleton.get_bone_global_rest(at).basis.inverse(), Vector3.ZERO)
				for b: String in ["LeftIndex", "LeftMiddle", "LeftRing", "RightIndex", "RightMiddle", "RightRing"]:
					var p: Vector3 = h.affine_inverse() * f.skeleton.get_bone_global_pose(f.skeleton.find_bone(b + "Distal")).origin
					if p.z < 0.02 or p.y > 0.0 or p.y < -0.09:
						continue
					var skin := -1.0
					var side := 0.0
					for q in face:
						if absf(q.y - p.y) < 0.008:
							side = maxf(side, absf(q.x))
							if absf(q.x - p.x) < 0.008:
								skin = maxf(skin, q.z)
					if skin > 0.0:
						deep = maxf(deep, minf(skin - p.z, side - absf(p.x)))
			check(deep < 0.012, "%s: a finger is %.1f cm deep in the face of person %d" % [c, deep * 100.0, n])
		f.free()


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
	var vs := Photo.views_of(l.faces)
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


## A picture that is not quite from the side: the network is sure of its points there and still wrong, so the edge of the face and the ear decide.
func test_photo_almost_side() -> void:
	var l := Photo.look([PICTURES + "almost_front.webp", PICTURES + "almost_side.webp"])
	check(l.faces.size() == 2 and not l.faces[0].has("line") and not l.faces[1].get("line", {}).is_empty(), "only the turned picture gives an edge")
	if l.faces.size() != 2:
		return
	check(not l.faces[1].has("outline"), "the network believes in its points")
	var known := Recipe.load_file(PICTURES + "almost_known.json")
	known.expression = {}
	var start: RefCounted = known.copy()
	start.scan = PackedFloat32Array()
	start.features = {}
	start.details = {}
	var vs := Photo.views_of(l.faces)
	vs[1].weight = 0.6
	var o := PhotoFit.fit(start, vs)
	near(vs[1].yaw(), 75.0, 5.0, "direction")
	check(vs[1].error < 1.2, "edge of the head against the edge in the picture: %.2f mm" % vs[1].error)
	check(vs[1].ear.get("score", 0.0) > 0.44, "ear found: %s" % [vs[1].ear])
	o.recipe.photo = {push = PhotoFit.rest(o, vs)}
	check(o.recipe.photo.push.size() == (468 + 4) * 3, "offsets of the marks and of both ends of the ears")
	var now := _face_error(o.recipe, known)
	check(now < 2.0, "distance to the true face %.2f mm" % now)
	# the ear of the head lies on the ear of the picture
	var p := PhotoFit.posed(o, vs[1])
	var ids := PhotoFit.ear_ends()
	for n in 2:
		var d: float = vs[1].pixel(p[ids[n]]).distance_to(vs[1].ear.top if n == 0 else vs[1].ear.lobe) / vs[1].scale * 1000.0
		check(d < 3.0, "%s of the ear %.1f mm from its place in the picture" % [["top", "lobe"][n], d])


## The ends of the ears move the ears, not the face, and the skin of the skull slides along it instead of bulging.
func test_ears_move_alone() -> void:
	var b := Data.get_one()
	var push := []
	push.resize((468 + 4) * 3)
	push.fill(0)
	var same := PackedVector3Array()
	same.resize(b.count)
	PhotoFit.add_push(same, push.slice(0, 468 * 3))      # lists from before there were ears
	check(same.count(Vector3.ZERO) == b.count, "nothing moves by itself")
	for n in 2:
		push[(468 + n) * 3 + 1] = 1000      # left ear a centimetre up
	var d := PackedVector3Array()
	d.resize(b.count)
	PhotoFit.add_push(d, push)
	var surf: PackedInt32Array = PhotoFit.surface("head").point
	var ids := PhotoFit.ear_ends()
	for n in 4:
		near(d[surf[ids[n]]].y, 0.01 if n < 2 else 0.0, 0.0005, "end %d of the ears" % n)
	var face := 0.0
	for m: int in [1, 33, 61, 105, 152, 205, 263, 291, 334, 425]:
		face = maxf(face, d[_id(PhotoFit.table().points[3], m)].length())
	check(face < 0.0005, "the face stays: %.2f mm" % (face * 1000.0))
	var jump := 0.0      # neighbours move alike
	var tri: PackedInt32Array = PhotoFit.surface("head").lods[0]
	for i in range(0, tri.size(), 3):
		for k in 3:
			var u := surf[tri[i + k]]
			var v := surf[tri[i + (k + 1) % 3]]
			jump = maxf(jump, d[u].distance_to(d[v]) / maxf(b.base[u].distance_to(b.base[v]), 0.002))
	check(jump < 0.8, "no folds: neighbours differ by %.2f of their distance" % jump)


## An ear is told from a cheek, and heads that look to the other side work as well.
func test_ear_finder() -> void:
	var l := Photo.look([PICTURES + "almost_front.webp", PICTURES + "almost_side.webp"])
	var vs := Photo.views_of(l.faces)
	var o := PhotoFit.fit(Recipe.load_file(PICTURES + "almost_known.json"), vs)
	var e: Dictionary = vs[1].ear
	var long: float = e.top.distance_to(e.lobe)
	var im: Image = vs[1].image
	var off := Vector2(0.25, -0.2) * long      # looked for in the wrong place
	var again := PhotoFit.Ear.find(im, e.top + off, e.lobe + off, false, 0.75)
	check(again.top.distance_to(e.top) < long * 0.1 and again.lobe.distance_to(e.lobe) < long * 0.1, "found again from another start")
	var turned := im.duplicate() as Image
	turned.flip_x()
	var w := im.get_width()
	var top := Vector2(w - e.top.x, e.top.y)
	var lobe := Vector2(w - e.lobe.x, e.lobe.y)
	var other := PhotoFit.Ear.find(turned, top - off, lobe - off, true, 0.75)
	check(other.top.distance_to(top) < long * 0.1 and other.lobe.distance_to(lobe) < long * 0.1, "the same in a mirrored picture")
	var cheek := Vector2(-1.3, 0.3) * long * (1.0 if vs[1].yaw() > 0.0 else -1.0)
	var none := PhotoFit.Ear.find(im, e.top + cheek, e.lobe + cheek, false, 0.2)
	check(none.score < PhotoFit.Ear.LEAST and none.score < e.score, "a cheek is no ear: %.2f, ear %.2f" % [none.score, e.score])
	check(not o.is_empty(), "fits")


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
func test_photo_hair() -> void:
	var H: GDScript = load("res://core/hair_map.gd")
	var hair: GDScript = load("res://core/hair.gd")
	var n: int = H.N
	var t: Dictionary = H.table()
	var raw := PackedByteArray()
	raw.resize(n * n * 4)
	for i in n * n:
		raw[i] = 40      # 16 mm everywhere
		raw[n * n + i] = roundi(255.0 * t.grow[i])
		raw[n * n * 2 + i] = 64
		raw[n * n * 3 + i] = 128
	var r := Recipe.new()
	r.hair.style = "photo"
	check(hair.style_of(r).is_empty(), "no pictures, no hair")
	r.photo = {hair = {n = n, map = Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE))}}
	r = Recipe.from_dict(JSON.parse_string(JSON.stringify(r.to_dict())))
	var st: Dictionary = hair.style_of(r)
	check(int(st.get("n", 0)) > 20000 and st.pos.size() == int(st.n) * int(st.k) * 6, "hairs grow from the map")
	var fig: Node3D = Figure.new()
	root.add_child(fig)
	fig.build(r)
	var a: Array = hair.strands(fig)
	check(not a.is_empty() and fig.hair.mesh != null, "hair on the head")
	var mid: Vector3 = PhotoFit.middle(fig.points)
	var far := 0.0
	var low := INF
	for q: Vector3 in a[Mesh.ARRAY_VERTEX]:
		far = maxf(far, q.distance_to(mid))
		low = minf(low, q.y - mid.y)
	check(far < 0.21 and low > -0.16, "stays on the head: %.3f %.3f" % [far, low])
	check(hair.cards(fig).size() > 0, "cards for games")
	var g: PackedFloat32Array = H.ground(r.photo.hair, fig.points.size())
	check(g[t.at.keys()[0]] >= 0.0 and Array(g).max() > 0.9, "dark ground below")
	Photo.clear(r)
	check(r.hair.style == "crop" and r.photo.is_empty(), "a drawn style again")
	check(H.open({n = n, map = "AAAA"}).is_empty() and H.open({}).is_empty(), "broken map")
	fig.free()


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


## Median brightness of the skin of the face in the first picture and at the same places in the map.
func _skin_level(o: Dictionary, im: Image) -> Array:
	var on := PhotoSkin.places()
	var g := PhotoSkin._one(o.fit, o.views[0], im, on)
	var map := _photo_map(o.recipe)
	map.convert(Image.FORMAT_RGB8)
	map.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	var uv: PackedVector2Array = PhotoFit.surface("head").uv
	var all := [[], []]
	for i in uv.size():
		if g.see[i] > 0.4 and g.like[i] > 0.5 and on.plain[i] < 0.1 and on.scalp[i] < 0.05:
			all[0].append([g.col[i].y, on.area[i]])
			all[1].append([PhotoSkin.lin(map.get_pixelv(Vector2i(uv[i] * 511.0))).y, on.area[i]])
	return all.map(func(l: Array) -> float:
		l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var half: float = l.reduce(func(s: float, e: Array) -> float: return s + e[1], 0.0) * 0.5
		for e: Array in l:
			half -= e[1]
			if half <= 0.0:
				return e[0]
		return 0.0)


func _photo_map(r: RefCounted) -> Image:
	var im := Image.new()
	im.load_webp_from_buffer(Marshalls.base64_to_raw(r.photo.skin))
	return im


## Place of a marked point in the skin map.
func _on_map(mark: int) -> Vector2i:
	var t: Array = PhotoFit.table().points[3]
	var uv: PackedVector2Array = PhotoFit.surface("head").uv
	var u := Vector2.ZERO
	for k in 3:
		u += uv[t[0][mark * 3 + k]] * t[1][mark * 3 + k]
	return Vector2i(u * (PhotoSkin.SIZE - 1))


## The map is as bright as the skin in the picture, on fair skin and on dark skin that shines. Brows and forehead stay in it, also
## with a single picture, and the shine does not.
func test_photo_tone() -> void:
	if DisplayServer.get_name() == "headless":
		print("       photo_tone needs a graphics card, run without --headless")
		return
	var l := Photo.look([PICTURES + "front.webp"])
	var fair: Image = l.faces[0].image
	var dark: Image = fair.duplicate()
	var dull: Image = fair.duplicate()      # the same dark skin without shine: what the map should look like
	var p: PackedVector3Array = l.faces[0].points
	var wide := Vector2(p[33].x - p[263].x, p[33].y - p[263].y).length()
	for y in dark.get_height():
		for x in dark.get_width():
			var c := PhotoSkin.lin(dark.get_pixel(x, y))
			if c.x < c.z * 1.25 and c.y > 0.12:      # background and the white of the eye
				continue
			c *= Vector3(0.42, 0.27, 0.20)
			dull.set_pixel(x, y, Color(c.x, c.y, c.z).linear_to_srgb())
			for m: int in [151, 5, 50, 280]:      # white light on forehead, nose and cheeks
				c += Vector3.ONE * (0.13 if m == 151 else 0.06) * exp(-Vector2(x - p[m].x, y - p[m].y).length_squared() / pow(wide * (0.25 if m == 151 else 0.12), 2.0))
			dark.set_pixel(x, y, Color(c.x, c.y, c.z).linear_to_srgb())
	for q: Array in [["fair", fair, fair], ["dark", dark, dull]]:
		var f: Dictionary = l.faces[0].duplicate()
		f.image = q[1]
		var r := Recipe.new()
		r.sex = 1.0
		var o: Dictionary = await Photo.make(root, r, [f])
		check(not o.has("error"), "made, " + q[0])
		var y := _skin_level(o, q[2])
		near(y[1] / y[0], 1.0, 0.12, "map against picture, " + q[0])
		var map := _photo_map(o.recipe)
		for m: int in [151, 9, 105, 334, 66, 296, 6, 50, 280]:
			var a := map.get_pixelv(_on_map(m)).a
			check(a > 0.8, "%s: place %d is in the map: %.2f" % [q[0], m, a])
		var tone := Vector3(o.recipe.photo.tone[0], o.recipe.photo.tone[1], o.recipe.photo.tone[2])
		map.convert(Image.FORMAT_RGB8)
		map.resize(256, 256, Image.INTERPOLATE_LANCZOS)
		# with the shine left in, the dark forehead would be 3.2 and the cheek 2.3 times as bright as the skin; on the red of the
		# cheeks some of it stays, because red skin with a little white on it looks like any other skin
		for m: int in [151, 50, 280]:
			var c := PhotoSkin.lin(map.get_pixelv(_on_map(m) / 8))
			check(c.y / tone.y < (1.4 if m == 151 else 1.7) and c.z / c.x < tone.z / tone.x * 1.5, "%s: no pale shine at %d: %.2f of the skin, %.2f as red" % [q[0], m, c.y / tone.y, (c.z / c.x) / (tone.z / tone.x)])


## Only the heads, for games with bodies of their own: several persons at once, files that can be read again, everything in its place.
func test_heads() -> void:
	var dir := OS.get_user_data_dir().path_join("test_heads")
	for d: String in ["in/anna", "in/karl", "in/empty", "out"]:
		DirAccess.make_dir_recursive_absolute(dir.path_join(d))
	DirAccess.copy_absolute(ProjectSettings.globalize_path(PICTURES + "front.webp"), dir.path_join("in/karl/front.webp"))
	DirAccess.copy_absolute(ProjectSettings.globalize_path(PICTURES + "turned.webp"), dir.path_join("in/karl/turned.webp"))
	DirAccess.copy_absolute(ProjectSettings.globalize_path(PICTURES + "front.webp"), dir.path_join("in/anna/front.webp"))
	var cli: GDScript = load("res://cli/run.gd")
	var who: Array = cli.people_in({"in": [dir.path_join("in"), dir.path_join("x.json")]})
	check(who.map(func(q: Dictionary) -> String: return q.name) == ["anna", "karl", "x"], "a folder of folders is many people: %s" % [who])
	check(who[0].pictures.size() == 1 and who[1].pictures.size() == 2 and who[2].has("file"), "each with the own pictures")
	who = cli.people_in({"in": [dir.path_join("in/karl")], "name": "otto"})
	check(who.size() == 1 and who[0].name == "otto" and who[0].pictures.size() == 2, "a folder of pictures is one person")
	who = cli.people_in({"in": [dir.path_join("in/karl/front.webp"), dir.path_join("in/karl/turned.webp")]})
	check(who.size() == 1 and who[0].name == "front" and who[0].pictures.size() == 2, "loose pictures are one person")
	if DisplayServer.get_name() == "headless":
		print("       heads needs a graphics card, run without --headless")
		return
	var ex: Node = HeadExport.new()
	root.add_child(ex)
	check(await ex.shared(dir.path_join("out")) == OK, "shared written")
	var h := HeadExport.read(dir.path_join("out").path_join(HeadExport.SHARED))
	var b := Data.get_one()
	check(h.points == b.count and h.head_points == b.head_count and h.data.base == b.base.to_byte_array().to_float32_array(), "points")
	var held := {}      # points of the head by surface
	for s: Dictionary in h.surfaces:
		var n: String = s.name
		var pt: PackedInt32Array = h.data[n + "/point"]
		var t: PackedInt32Array = h.data[n + "/triangle"]
		check(pt.size() == s.points and h.data[n + "/uv"].size() == s.points * 2 and h.data[n + "/color"].size() == s.points * 4 and t.size() == s.triangles * 3, n + ": sizes")
		check(Array(t).max() < s.points and Array(pt).max() < h.points and Array(t).min() >= 0, n + ": triangles point at something")
		held[n] = {}
		for i in t:
			held[n][pt[i]] = true
	# the trap: "head" alone has no skull. Together with "skull" every point of the head that the body surface uses is there
	var top := func(d: Dictionary) -> float: return d.keys().reduce(func(m: float, i: int) -> float: return maxf(m, b.base[i].y), -INF)
	check(top.call(held.skull) > top.call(held.head) + 0.02, "the top of the head is in skull, not in head")
	check(held.body.keys().all(func(i: int) -> bool: return i >= h.head_points or held.skull.has(i)), "skull has all of the head that is in body")
	check(held.skull.keys().all(func(i: int) -> bool: return i < h.head_points), "skull has nothing else")
	check(held.head.keys().filter(func(i: int) -> bool: return held.skull.has(i)).size() > 100, "head and skull share the points of the seam")
	var both := Image.load_from_file(dir.path_join("out").path_join(HeadExport.MOUTH))
	for n: String in ["mouth", "teeth"]:      # the pictures are laid out like the surfaces, not black
		var uv: PackedFloat32Array = h.data[n + "/uv"]
		var bright := 0
		for i in uv.size() / 2:
			var c := both.get_pixelv(Vector2i(Vector2(uv[i * 2], uv[i * 2 + 1]) * 511.0) + Vector2i(0 if n == "mouth" else 512, 0))
			bright += int(c.r > 0.12)
		check(bright > uv.size() / 2 * 0.6, "%s: %d of %d points have a colour" % [n, bright, uv.size() / 2])
	check(h.expressions.size() == b.expressions.size(), "expressions")
	var e: Array = b.target("expr/" + h.expressions[0])
	var v: PackedFloat32Array = h.data["expression/" + h.expressions[0]]
	var at: int = e[0][0]
	check(v.size() == h.points * 3 and Vector3(v[at * 3], v[at * 3 + 1], v[at * 3 + 2]) == e[1][0], "expression as offsets")
	var r := People.random(11, {sex = 0.0})
	r.hair.style = "long"
	var kept: Dictionary = r.hair.duplicate()
	check(await ex.person(r, dir.path_join("out"), "eva", 256) == OK, "person written")
	check(r.hair == kept, "the person stays as it was")
	var q := HeadExport.read(dir.path_join("out/eva.bin"))
	var bare: RefCounted = r.copy()
	bare.outfit = ["underwear"]
	var fig := Figure.new()
	fig.with_shapes = false
	root.add_child(fig)
	fig.build(bare)
	check(q.data.points == fig.points.to_byte_array().to_float32_array(), "points of the person")
	fig.free()
	for k: String in ["color", "normal", "orm"]:
		var im := Image.load_from_file(dir.path_join("out/eva_%s.png" % k))
		check(im != null and im.get_size() == Vector2i(256, 256), k + " picture")
		if k == "color":
			var c := PhotoSkin.lin(im.get_pixelv(_on_map(50) / 8))
			near(c.y / float(q.skin[1]), 1.0, 0.35, "the cheek has the colour of the skin")
	ex.free()
	check(HeadExport.read(dir.path_join("in/karl/front.webp")).is_empty(), "something else is not read")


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

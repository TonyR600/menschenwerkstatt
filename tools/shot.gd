extends SceneTree
## Renders pictures off screen: godot --path app -s ../tools/shot.gd -- jobs.json
## jobs: {out, size:[w,h], sun, recipe:{}|file, pose, expression, cams:[[azimuth, elevation, distance, x, y, z, fov]], cols}
## of a person too: mood {smile: 0.6}, gaze true (the eyes look into the camera)

var jobs := {}
var fig: Node3D


func _initialize() -> void:
	_run.call_deferred()


## A plain block to sit on.
func _seat(vp: Node, h: Vector3) -> void:
	var b: MeshInstance3D = vp.get_node_or_null("Seat")
	if b == null:
		b = MeshInstance3D.new()
		b.name = "Seat"
		b.mesh = BoxMesh.new()
		b.mesh.size = Vector3(0.44, 0.045, 0.40)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.32, 0.27, 0.22)
		m.roughness = 0.8
		b.material_override = m
		vp.add_child(b)
		for i in 4:      # a stool: the feet find room below
			var leg := MeshInstance3D.new()
			leg.name = "Leg%d" % i
			leg.mesh = BoxMesh.new()
			leg.material_override = m
			b.add_child(leg)
	var top: float = fig.fitted.hip * 0.484 if fig.fitted.has("hip") else 0.4
	b.position = Vector3(h.x, top - 0.0225, h.z + 0.05)
	for i in 4:
		var leg: MeshInstance3D = b.get_node("Leg%d" % i)
		leg.mesh.size = Vector3(0.035, top - 0.045, 0.035)
		leg.position = Vector3(0.195 if i % 2 else -0.195, -top / 2.0, 0.17 if i < 2 else -0.17)


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	jobs = JSON.parse_string(FileAccess.get_file_as_string(a[0]))
	var Fig: GDScript = load("res://core/figure.gd")
	var Rec: GDScript = load("res://core/recipe.gd")
	var stage: Node = load("res://core/stage.gd").new()
	var size := Vector2i(int(jobs.size[0]), int(jobs.size[1]))
	var vp := SubViewport.new()
	var ss := int(jobs.get("ss", 2))
	vp.size = size * ss
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	stage.sharp_shadows(vp, 8192)
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if "SCREEN_SPACE_AA_SMAA" in Viewport else Viewport.SCREEN_SPACE_AA_FXAA
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	vp.add_child(stage)
	stage.set_mood(jobs.get("mood", "studio"))
	var cam := Camera3D.new()
	cam.near = 0.02
	vp.add_child(cam)
	cam.current = true
	var tiles: Array[Image] = []
	if jobs.has("crowd"):
		for r: RefCounted in load("res://core/people.gd").crowd(int(jobs.crowd), int(jobs.get("seed", 1)), jobs.get("wish", {})):
			jobs.get_or_add("people", []).append({recipe = r.to_dict()})
	for q: Dictionary in jobs.people:
		var t := Time.get_ticks_msec()
		var r: RefCounted = Rec.load_file(q.file) if q.has("file") else Rec.from_dict(q.get("recipe", {}))
		if q.has("person"):
			r = load("res://core/people.gd").random(int(q.person), q.get("wish", {}))
		if q.has("wear"):
			r.outfit = q.wear.map(func(n: Variant) -> Dictionary: return n if n is Dictionary else {item = n, color = load("res://core/cloth.gd").WARDROBE[n].color, wear = 0.3})
		for k: String in q.get("hair", {}):
			r.hair[k] = q.hair[k]
		if q.has("random"):
			r.scan.resize(100)
			var rng := RandomNumberGenerator.new()
			rng.seed = int(q.random)
			for i in 100:
				r.scan[i] = rng.randfn(0, 0.8)
		if fig:
			fig.free()
		fig = Fig.new()
		vp.add_child(fig)
		fig.build(r)
		if q.get("pose", "a") == "a":
			fig.a_pose()
		if q.has("clip"):
			fig.show_pose(load("res://core/motion.gd").sample(q.clip, float(q.get("t", 0.0))))
		if q.has("expression"):
			fig.set_expression(q.expression)
		var mood := {}
		for k: String in q.get("mood", {}):
			load("res://core/face_motion.gd").add(mood, load("res://core/face_motion.gd").MOODS[k], q.mood[k])
		if not mood.is_empty():
			fig.set_expression(mood)
		print("person ", Time.get_ticks_msec() - t, " ms, height ", snappedf(fig.joints.HeadTop.y, 0.001))
		var shots := []
		for c: Array in q.get("cams", jobs.get("cams", [])):
			for m: Variant in q.get("clips", [null]):
				shots.append([c, m])
		for cm: Array in shots:
			var c: Array = cm[0]
			if cm[1] is Dictionary:      # a whole performance at one moment
				fig.show_moment(load("res://core/performance.gd").from_dict(cm[1]), float(cm[1].t))
			elif cm[1] != null:
				fig.show_pose(load("res://core/motion.gd").sample(cm[1][0], float(cm[1][1])))
			if jobs.get("seat", false) and cm[1] is Dictionary:      # the block stands where the person ends up
				fig.show_moment(load("res://core/performance.gd").from_dict(cm[1]), 3.0)
				_seat(vp, fig.skeleton.get_bone_global_pose(fig.skeleton.find_bone("Hips")).origin)
				fig.show_moment(load("res://core/performance.gd").from_dict(cm[1]), float(cm[1].t))
			var at := Vector3(c[3], c[4], c[5])
			if cm[1] != null and jobs.get("follow", true):
				var h: Vector3 = fig.skeleton.get_bone_global_pose(fig.skeleton.find_bone("Hips")).origin
				at.x += h.x
				at.z += h.z
				stage.follow(h)
			if jobs.get("follow_head", true) and c[4] < 0.5:
				at.y += fig.joints.LeftEye.y
				at.z += fig.joints.Head.z + 0.03
			var az := deg_to_rad(c[0])
			var el := deg_to_rad(c[1])
			cam.fov = c[6] if c.size() > 6 else 22.0
			cam.position = at + Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * float(c[2])
			cam.look_at(at)
			if q.get("gaze", false):
				var e := Vector2(clampf(c[0], -28.0, 28.0), clampf(c[1], -15.0, 15.0))
				fig.look(e, e)
				fig.set_expression(mood.merged({eyeLookOut_L = maxf(e.x, 0.0) / 34.0, eyeLookIn_R = maxf(e.x, 0.0) / 34.0, eyeLookIn_L = maxf(-e.x, 0.0) / 34.0, eyeLookOut_R = maxf(-e.x, 0.0) / 34.0}))
			for i in 6:
				await process_frame
			await RenderingServer.frame_post_draw
			var im := vp.get_texture().get_image()
			if ss > 1:
				im.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
			tiles.append(im)
	var cols := int(jobs.get("cols", 3))
	var rows := ceili(tiles.size() / float(cols))
	var sheet := Image.create(size.x * mini(cols, tiles.size()), size.y * rows, false, Image.FORMAT_RGB8)
	for i in tiles.size():
		tiles[i].convert(Image.FORMAT_RGB8)
		sheet.blit_rect(tiles[i], Rect2i(Vector2i.ZERO, size), Vector2i(i % cols * size.x, i / cols * size.y))
	sheet.save_png(jobs.out)
	print("saved ", jobs.out)
	quit()

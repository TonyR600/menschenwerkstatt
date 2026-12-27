extends SceneTree
## Pictures of random people from seven sides with the 478 points the network finds on them; s11_face_points.py turns this into a table.
## usage: godot --path app -s ../pipeline/face_points.gd -- folder first last


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var Net: GDScript = load("res://core/face_net.gd")
	var People: GDScript = load("res://core/people.gd")
	var vp := SubViewport.new()
	vp.size = Vector2i(768, 768)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var stage: Node = load("res://core/stage.gd").new()
	vp.add_child(stage)
	stage.set_mood("overcast")
	var cam := Camera3D.new()
	cam.near = 0.05
	cam.fov = 13.0
	vp.add_child(cam)
	for i in range(int(a[1]), int(a[2])):
		var r: RefCounted = People.random(9000 + i, {sex = i % 2, age_from = 18, age_to = 62, outfit = "casual"})
		r.expression = {}
		r.hair.style = ["crop", "back", "buzz", "side"][i % 4]
		if i % 3:
			r.hair.beard = ""
		var fig: Node3D = load("res://core/figure.gd").new()
		fig.with_shapes = false
		vp.add_child(fig)
		fig.build(r)
		fig.a_pose()
		var s: Dictionary = fig._surf.head
		var pts := PackedVector3Array()
		for k: int in s.point:
			pts.append(fig.points[k])
		var views := []
		for y: float in [-70, -45, -22, 0, 22, 45, 70]:
			var el := deg_to_rad(float((i * 37 + int(y)) % 17) - 8.0)
			var az := deg_to_rad(y)
			var at: Vector3 = (fig.joints.LeftEye + fig.joints.RightEye) * 0.5 + Vector3(0, -0.03, -0.04)
			cam.position = at + Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * 1.6
			cam.look_at(at)
			for k in 5:
				await process_frame
			await RenderingServer.frame_post_draw
			var im := vp.get_texture().get_image()
			var c := Vector2(384, 384)
			var f: Dictionary = {box = Rect2(c - Vector2(190, 160), Vector2(380, 380)), eyes = [c - Vector2(50, 0), c + Vector2(50, 0)]}
			var q: Dictionary = Net.points(im, f)
			if i < 2:
				im.save_jpg("%s/%d_%d.jpg" % [a[0], i, int(y)], 0.9)
			var p2 := []
			for v: Vector3 in q.points:
				p2.append_array([snappedf(v.x, 0.01), snappedf(v.y, 0.01)])
			var t := cam.get_camera_transform()
			views.append({yaw = y, score = q.score, points = p2, at = [t.origin.x, t.origin.y, t.origin.z], x = [t.basis.x.x, t.basis.x.y, t.basis.x.z], y = [t.basis.y.x, t.basis.y.y, t.basis.y.z], focal = 384.0 / tan(deg_to_rad(cam.fov * 0.5))})
		var f := FileAccess.open("%s/%d.json" % [a[0], i], FileAccess.WRITE)
		f.store_string(JSON.stringify({views = views}))
		f = FileAccess.open("%s/%d.bin" % [a[0], i], FileAccess.WRITE)
		f.store_buffer(pts.to_byte_array())
		if i == 0:
			f = FileAccess.open("%s/tri.bin" % a[0], FileAccess.WRITE)
			f.store_buffer(s.lods[0].to_byte_array())
			f = FileAccess.open("%s/uv.bin" % a[0], FileAccess.WRITE)
			f.store_buffer(s.uv.to_byte_array())
		fig.free()
	print("done ", a[1], " ", a[2])
	quit()

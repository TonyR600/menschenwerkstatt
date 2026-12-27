extends SceneTree
## Proves that an exported file works in an untouched Godot project: imports it, counts, plays it and takes pictures.
## godot --path import_test -s check.gd -- model.glb picture.png [animation]

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var ps: PackedScene = load("res://" + a[0])
	if ps == null:
		print("FAILED: not imported")
		quit(1)
		return
	var stage := Node3D.new()
	root.add_child(stage)
	var vp := SubViewport.new()
	vp.size = Vector2i(2000, 900)
	vp.msaa_3d = Viewport.MSAA_4X
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.32, 0.34, 0.37)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 0.9)
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	sun.light_energy = 2.2
	sun.shadow_enabled = true
	vp.add_child(sun)
	var floor_ := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	floor_.mesh = pm
	vp.add_child(floor_)
	var cam := Camera3D.new()
	cam.fov = 24
	vp.add_child(cam)
	var first: Node = ps.instantiate()
	var sk: Skeleton3D = first.find_children("*", "Skeleton3D", true, false)[0]
	print("bones ", sk.get_bone_count())
	var tris := {}
	var mats := {}
	for m: MeshInstance3D in first.find_children("*", "MeshInstance3D", true, false):
		var l := String(m.name).get_slice("_LOD", 1).to_int() if "_LOD" in m.name else 0
		for i in m.mesh.get_surface_count():
			tris[l] = tris.get(l, 0) + m.mesh.surface_get_array_index_len(i) / 3
			mats[l] = mats.get(l, 0) + 1
		if m.mesh.get_blend_shape_count() > 0:
			print("expressions ", m.name, " ", m.mesh.get_blend_shape_count(), " first ", m.mesh.get_blend_shape_name(0))
	print("triangles per level ", tris, " surfaces ", mats)
	var ap: AnimationPlayer = first.find_children("*", "AnimationPlayer", true, false).pop_front()
	print("animations ", ap.get_animation_list() if ap else [])
	first.free()
	var anim: String = a[2] if a.size() > 2 else ""
	var n := maxi(tris.size(), 1)
	for l in n:
		var p: Node3D = ps.instantiate()
		vp.add_child(p)
		p.position.x = (l - (n - 1) * 0.5) * 1.15
		p.rotation.y = 0.35
		for m: MeshInstance3D in p.find_children("*", "MeshInstance3D", true, false):
			m.visible = String(m.name).ends_with("_LOD%d" % l)
		var q: AnimationPlayer = p.find_children("*", "AnimationPlayer", true, false).pop_front()
		if q and anim != "" and q.has_animation(anim):
			q.play(anim)
			q.seek(q.get_animation(anim).length * 0.3, true)
			q.pause()
			var s: Skeleton3D = p.find_children("*", "Skeleton3D", true, false)[0]
			var h := s.get_bone_global_pose(s.find_bone("Hips")).origin
			p.position -= p.basis * Vector3(h.x, 0, h.z)
	cam.position = Vector3(0, 1.0, 5.6)
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image()
	var all := Image.create(2000, 1800, false, Image.FORMAT_RGB8)
	im.convert(Image.FORMAT_RGB8)
	all.blit_rect(im, Rect2i(0, 0, 2000, 900), Vector2i.ZERO)
	cam.fov = 11
	cam.position = Vector3(-1.15 * (n - 1) * 0.5 + 0.55, 1.62, 5)
	if n == 1:
		cam.position = Vector3(0, 1.62, 5)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	im = vp.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	all.blit_rect(im, Rect2i(0, 0, 2000, 900), Vector2i(0, 900))
	all.save_png(a[1])
	print("OK")
	quit()

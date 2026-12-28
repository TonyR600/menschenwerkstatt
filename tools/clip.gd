extends SceneTree
## Renders a motion as single pictures for a video: godot --path app -s ../tools/clip.gd -- job.json
## job: {out: folder, size: [w, h], fps, from, seconds, person: seed, wish: {}, file: "x.person.json", motion: {performance},
##       cam: [azimuth, elevation, distance, height, fov], turn: degrees while the clip runs, face: true follows the head, stool: true}
## stool_at: second of the motion in which the person sits on it (else the end)
## Afterwards: ffmpeg -framerate 30 -i folder/%04d.jpg -c:v libx264 -pix_fmt yuv420p clip.mp4


func _initialize() -> void:
	_run.call_deferred()


func _stool(world: Node, h: Vector3, top: float) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.32, 0.27, 0.22)
	m.roughness = 0.8
	for i in 5:
		var b := MeshInstance3D.new()
		b.mesh = BoxMesh.new()
		b.material_override = m
		b.mesh.size = Vector3(0.44, 0.045, 0.40) if i == 4 else Vector3(0.035, top - 0.045, 0.035)
		b.position = Vector3(h.x, top - 0.0225, h.z + 0.05)
		if i < 4:
			b.position += Vector3(0.195 if i % 2 else -0.195, -top / 2.0, 0.17 if i < 2 else -0.17)
		world.add_child(b)


func _run() -> void:
	var job: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var size := Vector2i(int(job.size[0]), int(job.size[1]))
	var vp := SubViewport.new()
	vp.size = size * 2
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var stage: Node = load("res://core/stage.gd").new()
	stage.sharp_shadows(vp, 8192)
	root.add_child(vp)
	vp.add_child(stage)
	stage.set_mood(job.get("mood", "studio"))
	var cam := Camera3D.new()
	cam.near = 0.02
	vp.add_child(cam)
	cam.current = true
	var recipe: RefCounted
	if job.has("file"):
		recipe = load("res://core/recipe.gd").load_file(job.file)
	else:
		recipe = load("res://core/people.gd").random(int(job.person), job.get("wish", {}))
	var fig: Node3D = load("res://core/figure.gd").new()
	vp.add_child(fig)
	fig.build(recipe)
	var perf: RefCounted = load("res://core/performance.gd").from_dict(job.motion)
	var sk: Skeleton3D = fig.skeleton
	var hips := sk.find_bone("Hips")
	var head := sk.find_bone("Head")
	var from: float = job.get("from", 0.0)
	var fps: float = job.get("fps", 30.0)
	var n := int(float(job.seconds) * fps)
	if job.get("stool", false):
		fig.show_moment(perf, job.get("stool_at", from + float(job.seconds)))
		_stool(vp, sk.get_bone_global_pose(hips).origin, fig.fitted.hip * 0.484)
	# the way of the camera: the person's way, smoothed forwards and backwards
	var way := PackedVector3Array()
	for i in n:
		fig.show_moment(perf, from + i / fps)
		way.append(sk.get_bone_global_pose(head if job.get("face", false) else hips).origin)
	var raw := way.duplicate()
	var half := maxi(int(fps * 0.6), 1)
	for i in n:      # before the start and after the end the way goes straight on
		var sum := Vector3.ZERO
		for k in range(i - half, i + half + 1):
			var j := clampi(k, 0, n - 1)
			var off := k - j
			var step := (raw[mini(half, n - 1)] - raw[0]) if off < 0 else (raw[n - 1] - raw[maxi(n - 1 - half, 0)])
			sum += raw[j] + step / half * off
		way[i] = sum / (2 * half + 1)
	DirAccess.make_dir_recursive_absolute(job.out)
	var c: Array = job.cam
	for i in n:
		fig.show_moment(perf, from + i / fps)
		stage.follow(sk.get_bone_global_pose(hips).origin)
		var at := Vector3(way[i].x, way[i].y + 0.06 if job.get("face", false) else float(c[3]), way[i].z)
		var az := deg_to_rad(float(c[0]) + float(job.get("turn", 0.0)) * i / n)
		var el := deg_to_rad(float(c[1]))
		cam.fov = c[4]
		cam.position = at + Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * float(c[2])
		cam.look_at(at)
		for k in (8 if i == 0 else 2):
			await process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		im.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
		im.convert(Image.FORMAT_RGB8)
		im.save_jpg("%s/%04d.jpg" % [job.out, i], 0.95)
	print("%d pictures in %s" % [n, job.out])
	quit()

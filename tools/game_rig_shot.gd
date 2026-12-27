extends SceneTree
## Shows people exported with --format res on the small game rig, in several poses:
##   godot --path app -s ../tools/game_rig_shot.gd -- OUT.png LEVEL a.res b.res …
const Small := preload("res://addons/menschen/game_rig.gd")


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var vp := SubViewport.new()
	vp.size = Vector2i(1800, 900)
	vp.msaa_3d = Viewport.MSAA_4X
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.2, 0.23, 0.27)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.8, 0.9)
	env.environment.ambient_light_energy = 0.5
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	vp.add_child(sun)
	sun.look_at_from_position(Vector3(-2, 3, -3), Vector3.ZERO)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.fov = 24
	cam.look_at_from_position(Vector3(0, 1.15, -8.2), Vector3(0, 0.92, 0))
	var level := int(a[1])
	var x := 2.9
	for f in a.slice(2):
		var res: Resource = load(f)
		print(f, " ", res.get_meta("info"))
		for pose in 3:
			var s := Small.make(res, [0.0, 0.0, 0.0, 0.0])
			for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
				m.visible = m.name.ends_with("LOD%d" % level)
				m.visibility_range_begin = 0.0
				m.visibility_range_end = 0.0
			vp.add_child(s)
			s.position.x = x
			s.rotation.y = [0.35, 0.35, 0.9][pose]
			x -= 5.8 / (3 * (a.size() - 2) - 1)
			_pose(s, pose)
	for i in 6:
		await process_frame
	vp.get_texture().get_image().save_png(a[0])
	quit()


func _pose(s: Skeleton3D, n: int) -> void:
	var set_to := func(b: String, v: Vector3) -> void:
		s.set_bone_pose_rotation(s.find_bone(b), Quaternion.from_euler(v))
	if n == 1:        # rifle ready
		for q in [["chest", Vector3(-0.1, -0.3, 0)], ["head", Vector3(0.05, 0.25, 0)], ["L_arm", Vector3(1.1, -0.3, -0.25)], ["L_fore", Vector3(0.7, -0.8, 0)], ["R_arm", Vector3(0.35, 0.2, 0.3)], ["R_fore", Vector3(1.3, 0.9, 0)]]:
			set_to.call(q[0], q[1])
		for side in ["L", "R"]:
			for f in ["index", "middle", "ring", "little"]:
				for k in 3:
					var d: float = 1.0 if side == "L" else -1.0
					set_to.call("%s_%s%d" % [side, f, k + 1], Vector3(0.0, 0.0, 0.6 * d))
	elif n == 2:      # running
		for q in [["hips", Vector3(-0.25, 0, 0)], ["L_thigh", Vector3(1.2, 0, 0)], ["L_shin", Vector3(-1.5, 0, 0)], ["R_thigh", Vector3(-0.3, 0, 0)], ["R_shin", Vector3(-0.5, 0, 0)], ["L_arm", Vector3(-0.8, 0, 0.5)], ["L_fore", Vector3(1.4, 0, 0)], ["R_arm", Vector3(0.7, 0, -0.5)], ["R_fore", Vector3(1.4, 0, 0)]]:
			set_to.call(q[0], q[1])

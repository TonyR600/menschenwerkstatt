extends SceneTree
## Pictures of every page of the window: godot --path app -s ../tools/ui_shots.gd -- folder [pages] [language] [people]
## people: files with commas between them. The first is the person in the window, all of them are the group.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	seed(5)
	var m: Control = load("res://main.tscn").instantiate()
	root.add_child(m)
	if a.size() > 2:
		load("res://ui/words.gd").lang = a[2]
		m._build()
	while m._first:
		await process_frame
	var folks: Array = Array(a[3].split(",")).map(func(f: String) -> RefCounted: return load("res://core/recipe.gd").load_file(f)) if a.size() > 3 else []
	if not folks.is_empty():
		m.take(folks[0])
		for i in 300:      # the new build runs beside the window
			await process_frame
		m.preview.view("full", true)
	var pages: PackedStringArray = a[1].split(",") if a.size() > 1 and a[1] != "" else PackedStringArray(["person", "body", "face", "skin", "eyes", "hair", "clothes", "motion", "pose", "mimic", "crowd", "export"])
	for p in pages:
		m.show_page(p)
		if p == "face":
			m.preview.view("face", true)
		if p == "motion":
			m.preview.view("full", true)
			m.motion_pages.gait.speed = 1.4
			m.add_piece({clip = "@walk", set = "male", speed = 1.4, speed_to = 1.4, length = 3.0})
			m.add_piece({clip = "gestures_w", blend = 0.3, part = "upper", weight = 1.0})
			m.motion.moods.append({mood = "joy", start = 1.0, length = 2.0, strength = 1.0, fade = 0.4})
			m.motion.speech.append({text = "Hallo, wie geht es dir?", start = 2.0, lang = "de", rate = 1.0})
			m.timeline.fit()
		if p == "pose":
			m.set_joint("LeftUpperArm")
			m.time = 1.5
			m.motion_pages.set_key(Vector3(0, 0, -50))
			m.show_page()
		if p == "crowd":
			await m.group_page.make(folks)
			m.show_page()
		for i in 40:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(a[0].path_join("ui_%s.png" % p))
		if p == "crowd":
			m.group_page.close()
	print("ok")
	quit()

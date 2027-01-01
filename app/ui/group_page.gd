extends RefCounted
## Page for a group of different people, and the page for export.

const Words := preload("words.gd")
const Kit := preload("kit.gd")
const People := preload("res://core/people.gd")
const Figure := preload("res://core/figure.gd")
const Exporter := preload("res://core/exporter.gd")
const Convert := preload("res://core/convert.gd")

var desk: Node
var count := 8
var number := 1
var folks: Array = []
var figs: Array[Node3D] = []
var opt := {levels = 4, texture = 1024, head_texture = 2048, expressions = true, motions = true, format = "glb"}


func _init(d: Node) -> void:
	desk = d


func t(k: String) -> String:
	return Words.t(k)


func group(p: Control) -> void:
	p.add_child(Kit.label(t("crowd_hint"), true, true))
	p.add_child(Kit.slider(t("count"), 2, 24, 8, func() -> float: return count, func(v: float) -> void: count = int(v), Callable(), 1.0))
	p.add_child(Kit.slider(t("seed"), 1, 999, 1, func() -> float: return number, func(v: float) -> void: number = int(v), Callable(), 1.0))
	var go := Kit.button(t("crowd_make"), func() -> void:
		await make()
		desk.show_page())
	go.custom_minimum_size.y = 38
	p.add_child(go)
	if folks.is_empty():
		return
	var l := ItemList.new()
	l.custom_minimum_size.y = 26 * mini(folks.size(), 14) + 12
	for r: RefCounted in folks:
		l.add_item("%s, %d" % [r.name, int(r.age)])
	l.item_selected.connect(func(i: int) -> void:
		var r: RefCounted = folks[i].copy()
		close()
		desk.take(r)
		desk.show_page("person"))
	p.add_child(l)
	p.add_child(Kit.button(t("crowd_save"), func() -> void: desk.ask_folder(func(dir: String) -> void:
		for i in folks.size():
			folks[i].save_file(dir.path_join("%02d_%s.person.json" % [i + 1, folks[i].name]))
		desk.say(t("done_file") % dir))))
	p.add_child(Kit.button(t("crowd_export"), func() -> void: desk.ask_folder(export_all)))
	p.add_child(Kit.button(t("crowd_close"), func() -> void:
		close()
		desk.show_page()))


func close() -> void:
	folks.clear()
	figs = []
	desk.preview.set_group([] as Array[Node3D])


## of: these people instead of new ones
func make(of: Array = []) -> void:
	folks = of if not of.is_empty() else People.crowd(count, number, desk.wish)
	figs = []
	var row := ceili(folks.size() / 2.0) if folks.size() > 6 else folks.size()
	for i in folks.size():
		desk.wait(t("building") + "  " + t("busy_of") % [i + 1, folks.size()])
		var f: Node3D = Figure.new()
		f.with_shapes = false
		var r: RefCounted = folks[i]
		var job := WorkerThreadPool.add_task(func() -> void: f.build(r), true)
		while not WorkerThreadPool.is_task_completed(job):
			await desk.get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(job)
		var k := i % row
		var z := -1.0 * (i / row)
		f.position = Vector3((k - (row - 1) * 0.5) * 0.85 + (0.42 if z < 0.0 else 0.0), 0, z)
		figs.append(f)
	desk.preview.set_group(figs)
	desk.preview.cam.view(Vector3(0, 0.95, -0.4), maxf(row * 2.3, 6.0), Vector2(0.15, 0.1))
	desk.wait("")


func export_all(dir: String) -> void:
	for i in folks.size():
		desk.wait(t("working") + "  " + t("busy_of") % [i + 1, folks.size()])
		await desk.get_tree().process_frame
		var f: Node3D = Figure.new()
		desk.add_child(f)
		f.visible = false
		f.build(folks[i])
		await desk.exporter.glb(f, dir.path_join("%02d_%s.glb" % [i + 1, folks[i].name]), [], opt)
		f.free()
	desk.wait("")
	desk.say(t("done_file") % dir)


func export(p: Control) -> void:
	p.add_child(Kit.fold(t("export_model"), func(b: Control) -> void:
		var g := func(k: String) -> Callable: return func() -> Variant: return opt[k]
		var s := func(k: String) -> Callable: return func(v: Variant) -> void: opt[k] = v
		b.add_child(Kit.choice(t("format"), [["glb", "GLB / glTF"], ["fbx", "FBX"], ["res", t("small_rig")]], g.call("format"), func(v: Variant) -> void:
			opt.format = v
			desk.show_page()))
		if opt.format == "fbx":
			b.add_child(Kit.label(t("fbx_need"), true, true))
			var e := LineEdit.new()
			e.text = Convert.blender()
			e.placeholder_text = "C:/…/blender.exe"
			e.text_changed.connect(func(x: String) -> void: Convert.set_blender(x))
			b.add_child(e)
		b.add_child(Kit.choice(t("levels"), [[1, "1"], [2, "2"], [3, "3"], [4, "4"]], g.call("levels"), s.call("levels")))
		b.add_child(Kit.choice(t("tex_head"), [[1024, "1024"], [2048, "2048"], [4096, "4096"]], g.call("head_texture"), s.call("head_texture")))
		b.add_child(Kit.choice(t("tex_size"), [[512, "512"], [1024, "1024"], [2048, "2048"]], g.call("texture"), s.call("texture")))
		b.add_child(Kit.tick(t("with_face"), g.call("expressions"), s.call("expressions")))
		b.add_child(Kit.tick(t("with_motions"), g.call("motions"), s.call("motions")))
		var go := Kit.button(t("export_go"), func() -> void: desk.ask_save(_file() + "." + opt.format, ["*.%s" % opt.format], model))
		go.custom_minimum_size.y = 38
		b.add_child(go), true))
	p.add_child(Kit.fold(t("export_motion"), func(b: Control) -> void:
		b.add_child(Kit.row([
			Kit.button(t("export_bvh"), func() -> void: desk.ask_save(desk.motion.name.validate_filename() + ".bvh", ["*.bvh"], func(f: String) -> void:
				_told(desk.exporter.bvh(desk.preview.fig, desk.motion, f), f))),
			Kit.button(t("export_glb_motion"), func() -> void: desk.ask_save(desk.motion.name.validate_filename() + ".glb", ["*.glb"], func(f: String) -> void:
				var i: Dictionary = desk.exporter.motions_glb(desk.preview.fig, f, [desk.motion])
				_told(i.error, f)))])), true))
	p.add_child(Kit.fold(t("picture"), func(b: Control) -> void:
		b.add_child(Kit.button(t("export_picture"), func() -> void: desk.ask_save(_file() + ".png", ["*.png"], func(f: String) -> void:
			await RenderingServer.frame_post_draw
			_told(desk.preview.vp.get_texture().get_image().save_png(f), f)))), true))


func _file() -> String:
	return String(desk.recipe.name).validate_filename()


func _told(e: int, f: String) -> void:
	desk.say(t("done_file") % f if e == OK else t("failed") % error_string(e))


func model(f: String) -> void:
	desk.wait(t("working"))
	await desk.get_tree().process_frame
	await desk.get_tree().process_frame
	var fbx: bool = f.get_extension().to_lower() == "fbx"
	var glb := f if not fbx else OS.get_cache_dir().path_join("menschenwerkstatt_%d.glb" % OS.get_process_id())
	var what: Array = [desk.motion] if opt.motions else []
	var small: bool = f.get_extension().to_lower() == "res"
	var i: Dictionary = await desk.exporter.res(desk.preview.fig, f, opt, what) if small else await desk.exporter.glb(desk.preview.fig, glb, what, opt)
	if fbx and i.error == OK:
		i.error = await Convert.fbx(desk, glb, f)
		i.bytes = FileAccess.get_file_as_bytes(f).size()
		DirAccess.remove_absolute(glb)
	desk.wait("")
	var tri := 0
	for v: Variant in i.triangles.values():
		if v is int:
			tri = maxi(tri, v)
	desk.say(t("done_export") % [f, tri, i.get("bytes", 0) / 1048576.0] if i.error == OK else t("failed") % error_string(i.error))

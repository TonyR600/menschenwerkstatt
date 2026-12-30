extends SceneTree
## Batch mode without a window to look at.
##   godot --path app -s cli/run.gd -- <command> [options]
## Paths are taken from the folder the command was started in.

const HELP := """Menschenwerkstatt, batch mode

  person   --out FILE [--seed N] [wishes]              one random person as JSON
  crowd    --out DIR --count N [--seed N] [wishes] [--format json|glb|fbx|res]
                                                       people who are all told apart
  photo    PICTURE... --out FILE.json --sex 0..1 [--age N] [--hair NAME] [--person BASE.json]
                                                       head from one or more pictures of the same person (PNG, JPG, WebP);
                                                       one from the front is needed, only invented or consenting people please;
                                                       the hair is read from the pictures unless --hair names a style
  head     FOLDER|PERSON.json|PICTURE... --out DIR [--people LIST.json] [--sex 0..1] [--age N] [--weight 0..1]
           [--african 0..1] [--asian 0..1] [--name NAME] [--size 1024] [--again]
                                                       only the heads, for games with bodies of their own: points, expressions,
                                                       skin and relief. A folder is one person with its pictures, a folder of such
                                                       folders is many. LIST.json: {"anna": {"sex": 0, "age": 34, "size": 2048}, ...}
                                                       Files are described in docs/kopf_ausgeben.md
  export   IN.json... --out FILE|DIR [--format glb|fbx|res] [--levels 1-4] [--texture 1024]
           [--head-texture 2048] [--no-expressions] [--motions walk_m,run_m,my.motion.json]
                                                       res: person on the small game rig (54 bones)
  motion   NAME|FILE... --out FILE|DIR [--person IN.json] [--format glb|bvh]
                                                       motions only; NAME may be @walk:1.4 (metres per second)
                                                       or "@talk:Good morning, how are you?" (hands on the stressed words),
                                                       @stand and @sit: the own way of the person
  picture  IN.json --out FILE.png [--view full|half|face|side|back] [--size 800x1000]
           [--motion NAME|FILE] [--time SECONDS] [--mood studio|sun|overcast|evening]
  list     motions|clothes|hair|origins|moods|sliders
  run      JOBS.json                                   [{"command": "export", "in": [...], "out": ...}, ...]

  Wishes: --sex 0..1 (0 woman)  --age 20-60  --origin NAME  --outfit NAME  --variety 0..1.5
          --build slim|average|athletic|strong|soft|heavy
"""

var _code := 0


func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	var a := Array(OS.get_cmdline_user_args())
	if a.is_empty() or a[0] in ["help", "--help", "-h"]:
		print(HELP)
		quit(0 if not a.is_empty() else 2)
		return
	var o := parse(a)
	await one(o)
	quit(_code)


static func parse(a: Array) -> Dictionary:
	var o := {command = a[0], "in" = []}
	var i := 1
	while i < a.size():
		var w: String = a[i]
		if w.begins_with("--"):
			var k := w.substr(2).replace("-", "_")
			if k.begins_with("no_"):
				o[k.substr(3)] = false
			elif k == "again":
				o[k] = true
			elif i + 1 < a.size():
				i += 1
				o[k] = a[i]
		else:
			o["in"].append(w)
		i += 1
	return o


## Every kind of motion there is, the everyday ones first.
static func motion_kinds() -> Array:
	var o := ["idle", "talk", "walk", "run", "sit", "ground", "fall", "grasp", "fight"]
	var M: GDScript = load("res://core/motion.gd")
	for c: Dictionary in M.open().clips.values():
		var t: String = c.tag
		if t not in o and t != "other":
			o.append(t)
	return o + ["other"]


func fail(s: String) -> void:
	printerr("error: ", s)
	_code = 1


static func path(p: String) -> String:
	if p.is_absolute_path():
		return p
	var from := OS.get_environment("MENSCHEN_FROM")
	if from == "":
		from = OS.get_environment("PWD") if OS.get_environment("PWD") != "" else "."
	if OS.get_name() == "Windows" and from.length() > 2 and from[0] == "/" and from[2] == "/":    # /c/folder of a Unix shell
		from = from[1].to_upper() + ":" + from.substr(2)
	return from.path_join(p).simplify_path()


static func wishes(o: Dictionary) -> Dictionary:
	var w := {outfit = o.get("outfit", "casual"), origin = o.get("origin", ""), sex = float(o.get("sex", -1.0)), variety = float(o.get("variety", 1.0))}
	if o.has("build"):
		w.build = str(o.build)
	if o.has("age"):
		var q := str(o.age).split("-")
		w.age_from = q[0].to_float()
		w.age_to = q[-1].to_float()
	return w


## A motion by name of the library, "@walk:1.4", "@talk:words" or file.
static func motion(n: String) -> RefCounted:
	var Play: GDScript = load("res://core/performance.gd")
	if n.ends_with(".json"):
		return Play.load_file(path(n))
	if n.begins_with("@talk"):
		var p: RefCounted = Play.of("@talk")
		var said := n.substr(6)
		p.name = "talk"
		if said != "":
			p.speech = [{text = said, start = 0.6, lang = load("res://core/face_motion.gd").language(said), rate = 1.0}]
			p.clips[0].length = p.length() + 1.4
		return p
	if n.begins_with("@"):
		var p: RefCounted = Play.of("@walk")
		p.name = n.trim_prefix("@").replace(":", "_").replace(".", "_")
		p.clips[0].speed = n.get_slice(":", 1).to_float() if ":" in n else 1.35
		return p
	return Play.of(n) if not load("res://core/motion.gd").info(n).is_empty() else null


func one(o: Dictionary) -> void:
	var t := Time.get_ticks_msec()
	match o.get("command", ""):
		"person": person(o)
		"crowd": await crowd(o)
		"photo": await photo(o)
		"head": await heads(o)
		"export": await export(o)
		"motion": await motions(o)
		"picture": await picture(o)
		"list": list(o)
		"run":
			var l: Variant = JSON.parse_string(FileAccess.get_file_as_string(path(o["in"][0]))) if not o["in"].is_empty() else null
			if not l is Array:
				fail("no list of jobs in the file")
				return
			for j: Dictionary in l:
				if j.get("in") is String:
					j["in"] = [j["in"]]
				j.get_or_add("in", [])
				await one(j)
		_:
			fail("unknown command %s; see help" % o.get("command", ""))
	if o.command not in ["list", "run"]:
		print("%s: %.1f s" % [o.command, (Time.get_ticks_msec() - t) / 1000.0])


func _load(p: String) -> RefCounted:
	var r: RefCounted = load("res://core/recipe.gd").load_file(path(p))
	if r == null:
		fail("not a person: " + p)
	return r


func _figure(r: RefCounted) -> Node3D:
	var f: Node3D = load("res://core/figure.gd").new()
	root.add_child(f)
	f.build(r)
	return f


func person(o: Dictionary) -> void:
	if not o.has("out"):
		return fail("--out is missing")
	var r: RefCounted = load("res://core/people.gd").random(int(o.get("seed", 1)), wishes(o))
	DirAccess.make_dir_recursive_absolute(path(o.out).get_base_dir())
	if r.save_file(path(o.out)) != OK:
		fail("cannot write " + o.out)
	else:
		print(r.name, ", ", r.age, " -> ", o.out)


func photo(o: Dictionary) -> void:
	if o["in"].is_empty() or not o.has("out"):
		return fail("photo needs pictures and --out")
	if not o.has("sex") and not o.has("person"):
		return fail("--sex is missing (0 woman, 1 man)")
	if DisplayServer.get_name() == "headless":
		return fail("the skin needs a graphics card; start without --headless")
	var r: RefCounted = _load(o.person) if o.has("person") else load("res://core/recipe.gd").new()
	if r == null:
		return
	if not o.has("person"):
		r.name = path(o.out).get_file().get_slice(".", 0)
		r.age = 32.0
		r.outfit = ["tshirt", "jeans", "shoes"]
	r.sex = clampf(float(o.get("sex", r.sex)), 0.0, 1.0)
	r.age = float(o.get("age", r.age))
	if o.has("hair"):
		if o.hair != "bald" and not o.hair in load("res://core/hair.gd").styles():
			return fail("unknown hair %s; see list hair" % o.hair)
		r.hair.style = o.hair
	var i := await _from_pictures(r, o["in"].map(func(p: String) -> String: return path(p)))
	if i.has("error"):
		return fail(i.error)
	if o.has("hair"):      # asked for by name: not the hair of the pictures
		i.recipe.hair.style = o.hair
	DirAccess.make_dir_recursive_absolute(path(o.out).get_base_dir())
	if i.recipe.save_file(path(o.out)) != OK:
		fail("cannot write " + o.out)
	else:
		print("%d views -> %s" % [i.views.size(), o.out])


func _from_pictures(r: RefCounted, files: Array) -> Dictionary:
	var P: GDScript = load("res://core/photo.gd")
	var l: Dictionary = P.look(files)
	for b: Array in l.bad:
		printerr("%s: %s" % [b[0], b[1]])
	var i: Dictionary = await P.make(root, r, l.faces)
	if i.get("doubt", false):
		printerr("%s: the pictures do not match well; do all show the same person?" % r.name)
	return i


static func _pictures(dir: String) -> Array:
	return Array(DirAccess.get_files_at(dir)).filter(func(f: String) -> bool: return f.get_extension().to_lower() in ["png", "jpg", "jpeg", "webp"]).map(func(f: String) -> String: return dir.path_join(f))


## Who is meant by the files and folders of the command: [{name, pictures}] or [{name, file}].
static func people_in(o: Dictionary) -> Array:
	var out := []
	var loose := []
	for p: String in o["in"]:
		var at := path(p).trim_suffix("/")
		if DirAccess.dir_exists_absolute(at):
			var own := _pictures(at)
			if not own.is_empty():
				out.append({name = at.get_file(), pictures = own})
				continue
			for d: String in DirAccess.get_directories_at(at):
				own = _pictures(at.path_join(d))
				if not own.is_empty():
					out.append({name = d, pictures = own})
		elif at.get_extension().to_lower() == "json":
			out.append({name = at.get_file().get_slice(".", 0), file = at})
		else:
			loose.append(at)
	if not loose.is_empty():
		out.append({name = str(o.get("name", loose[0].get_file().get_basename())), pictures = loose})
	elif out.size() == 1 and o.has("name"):
		out[0].name = str(o.name)
	return out


func heads(o: Dictionary) -> void:
	if o["in"].is_empty() or not o.has("out"):
		return fail("head needs pictures, folders or persons, and --out")
	if DisplayServer.get_name() == "headless":
		return fail("the skin needs a graphics card; start without --headless")
	var about := {}
	if o.has("people"):
		var l: Variant = JSON.parse_string(FileAccess.get_file_as_string(path(o.people)))
		if not l is Dictionary:
			return fail("no list of people in " + str(o.people))
		about = l
	var all := people_in(o)
	if all.is_empty():
		return fail("no pictures there")
	var names := {}
	for q: Dictionary in all:
		if names.has(q.name) or q.name in ["shared", "mouth"]:
			return fail("the name %s cannot be used twice or is taken" % q.name)
		names[q.name] = true
	var dir := path(o.out)
	DirAccess.make_dir_recursive_absolute(dir)
	var ex: Node = load("res://core/head_export.gd").new()
	root.add_child(ex)
	var e: Error = await ex.shared(dir)
	if e != OK:
		fail("%s: %s" % [dir, error_string(e)])
		all = []
	for q: Dictionary in all:
		var t := Time.get_ticks_msec()
		var a: Dictionary = o.merged(about.get(q.name, {}), true)
		var r: RefCounted
		var kept := dir.path_join(q.name + ".person.json")
		if q.has("file"):
			r = _load(q.file)
		elif FileAccess.file_exists(kept) and not o.get("again", false):      # the fit takes longest and is kept
			r = _load(kept)
		else:
			if not a.has("sex"):
				fail(q.name + ": sex is missing (0 woman, 1 man)")
				continue
			r = load("res://core/recipe.gd").new()
			r.name = q.name
			for k: String in ["sex", "age", "weight", "muscle", "african", "asian"]:
				if a.has(k):
					r.set(k, float(a[k]))
			r = r.copy()      # keeps the values within their limits
			var i := await _from_pictures(r, q.pictures)
			if i.has("error"):
				fail("%s: %s" % [q.name, i.error])
				continue
			r = i.recipe
			if r.save_file(kept) != OK:
				fail("cannot write " + kept)
				continue
		if r == null:
			continue
		e = await ex.person(r, dir, q.name, clampi(int(a.get("size", 1024)), 256, 4096))
		if e != OK:
			fail("%s: %s" % [q.name, error_string(e)])
		else:
			print("%s  %.1f s" % [q.name, (Time.get_ticks_msec() - t) / 1000.0])
	ex.free()


func crowd(o: Dictionary) -> void:
	if not o.has("out"):
		return fail("--out is missing")
	var dir := path(o.out)
	DirAccess.make_dir_recursive_absolute(dir)
	var i := 0
	for r: RefCounted in load("res://core/people.gd").crowd(int(o.get("count", 8)), int(o.get("seed", 1)), wishes(o)):
		i += 1
		var f := dir.path_join("%03d_%s" % [i, r.name])
		if o.get("format", "json") == "json":
			if r.save_file(f + ".person.json") != OK:
				fail("cannot write " + f)
			print(f, ".person.json")
		else:
			await _export(r, f + "." + o.format, o)


func export(o: Dictionary) -> void:
	if o["in"].is_empty() or not o.has("out"):
		return fail("export needs a person and --out")
	for p: String in o["in"]:
		var r := _load(p)
		if r == null:
			continue
		var to := path(o.out)
		if o["in"].size() > 1 or to.get_extension() == "":
			to = to.path_join(p.get_file().get_slice(".", 0) + "." + o.get("format", "glb"))
		await _export(r, to, o)


func _export(r: RefCounted, to: String, o: Dictionary) -> void:
	var ex: Node = load("res://core/exporter.gd").new()
	root.add_child(ex)
	var f := _figure(r)
	var l := []
	for n: String in (o.motions if o.get("motions") is Array else str(o.get("motions", "")).split(",", false)):
		var m := motion(n)
		if m == null:
			fail("unknown motion " + n)
		else:
			l.append(m)
	var opt := {levels = int(o.get("levels", 4)), texture = int(o.get("texture", 1024)), head_texture = int(o.get("head_texture", 2048)), expressions = o.get("expressions", true)}
	var fbx := to.get_extension().to_lower() == "fbx"
	var glb := to if not fbx else to.get_basename() + ".tmp.glb"
	var i: Dictionary = await ex.res(f, to, opt, l) if to.get_extension().to_lower() == "res" else await ex.glb(f, glb, l, opt)
	if fbx and i.error == OK:
		i.error = await load("res://core/convert.gd").fbx(f, glb, to)
		DirAccess.remove_absolute(glb)
	f.free()
	ex.free()
	if i.error != OK:
		fail("%s: %s" % [to, error_string(i.error)])
	else:
		print(to, "  ", i.triangles, "  ", snappedf(i.get("bytes", 0) / 1048576.0, 0.1), " MB")


func motions(o: Dictionary) -> void:
	if o["in"].is_empty() or not o.has("out"):
		return fail("motion needs a name and --out")
	var r: RefCounted = _load(o.person) if o.has("person") else load("res://core/people.gd").random(1, {})
	if r == null:
		return
	var f := _figure(r)
	var ex: Node = load("res://core/exporter.gd").new()
	root.add_child(ex)
	var l := []
	for n: String in o["in"]:
		var m := motion(n)
		if m == null:
			fail("unknown motion " + n)
		else:
			l.append(m)
	var to := path(o.out)
	var kind: String = o.get("format", to.get_extension() if to.get_extension() != "" else "glb")
	if kind == "bvh":
		for m: RefCounted in l:
			var file := to if to.get_extension() == "bvh" and l.size() == 1 else (to.get_base_dir() if to.get_extension() == "bvh" else to).path_join(m.name + ".bvh")
			DirAccess.make_dir_recursive_absolute(file.get_base_dir())
			var e: Error = ex.bvh(f, m, file)
			if e != OK:
				fail("%s: %s" % [file, error_string(e)])
			else:
				print(file)
	else:
		var i: Dictionary = ex.motions_glb(f, to if to.get_extension() != "" else to.path_join("motions.glb"), l)
		if i.error != OK:
			fail(error_string(i.error))
		else:
			print(i.path, "  ", l.size(), " motions")
	f.free()
	ex.free()


func picture(o: Dictionary) -> void:
	if o["in"].is_empty() or not o.has("out"):
		return fail("picture needs a person and --out")
	if DisplayServer.get_name() == "headless":
		return fail("a picture needs a graphics card; start without --headless")
	var r := _load(o["in"][0])
	if r == null:
		return
	var q := str(o.get("size", "800x1000")).split("x")
	var size := Vector2i(int(q[0]), int(q[-1]))
	var pv: SubViewportContainer = load("res://ui/preview.gd").new()
	root.add_child(pv)
	pv.stretch = false
	pv.vp.size = size * 2
	pv.vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	pv.set_quality(1.0)
	pv.stage.set_mood(o.get("mood", "studio"))
	pv.show_person(r)
	await pv.built
	var m := motion(o.motion) if o.has("motion") else motion("stand_w" if r.sex < 0.5 else "stand_m")
	if m == null:
		return fail("unknown motion " + str(o.motion))
	pv.fig.show_moment(m, float(o.get("time", 0.6)))
	pv.view(o.get("view", "full"), true)
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var im: Image = pv.vp.get_texture().get_image()
	im.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	DirAccess.make_dir_recursive_absolute(path(o.out).get_base_dir())
	if im.save_png(path(o.out)) != OK:
		fail("cannot write " + o.out)
	pv.free()


func list(o: Dictionary) -> void:
	match o["in"][0] if not o["in"].is_empty() else "":
		"motions":
			var M: GDScript = load("res://core/motion.gd")
			for t: String in motion_kinds():
				for n: String in M.names(t):
					print("%-8s %-22s %5.1f s" % [t, n, M.length(n)])
		"clothes": print("\n".join(load("res://core/cloth.gd").WARDROBE.keys()))
		"hair": print("bald\n", "\n".join(load("res://core/hair.gd").styles()))
		"origins": print("\n".join(load("res://core/people.gd").ORIGINS.keys()))
		"moods": print("\n".join(load("res://core/face_motion.gd").MOODS.keys()))
		"sliders": print("\n".join(load("res://core/body_data.gd").get_one().head.targets.keys().filter(func(n: String) -> bool: return not n.get_slice("/", 0) in ["macro", "height", "proportions", "scan", "expr"])))
		_: fail("list what? motions, clothes, hair, origins, moods or sliders")

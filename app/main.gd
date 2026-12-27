extends Control
## The window: pages on the left, the person in the middle, time at the bottom. Holds what is being worked on.

const Words := preload("ui/words.gd")
const Kit := preload("ui/kit.gd")
const Preview := preload("ui/preview.gd")
const PersonPages := preload("ui/person_pages.gd")
const MotionPages := preload("ui/motion_pages.gd")
const PhotoPage := preload("ui/photo_page.gd")
const GroupPage := preload("ui/group_page.gd")
const Timeline := preload("ui/timeline.gd")
const Joints := preload("ui/joints.gd")
const Recipe := preload("core/recipe.gd")
const People := preload("core/people.gd")
const Play := preload("core/performance.gd")
const Exporter := preload("core/exporter.gd")
const PAGES := ["person", "photo", "body", "face", "skin", "eyes", "hair", "clothes", "", "motion", "pose", "mimic", "", "crowd", "export"]
const SETTING := "user://settings.cfg"

var recipe: RefCounted
var motion: RefCounted
var wish := {outfit = "casual"}
var time := 0.0
var playing := true
var looping := true
var selected := []                ## [field of the motion, number]
var page := "person"
var preview: Preview
var timeline: Timeline
var joints: Joints
var exporter := Exporter.new()
var person_pages := PersonPages.new(self)
var motion_pages := MotionPages.new(self)
var photo_page := PhotoPage.new(self)
var group_page := GroupPage.new(self)
var _past: Array[Dictionary] = []
var _future: Array[Dictionary] = []
var _now := {}
var _rail := {}
var _side: VBoxContainer
var _scroll: ScrollContainer
var _status: Label
var _veil: Control
var _veil_text: Label
var _clock: Label
var _play: Button
var _dialog: FileDialog
var _scrolls := {}
var _first := true


func _ready() -> void:
	var set_ := ConfigFile.new()
	set_.load(SETTING)
	Words.lang = set_.get_value("ui", "language", "de" if OS.get_locale_language() == "de" else "en")
	theme = Kit.theme()
	DisplayServer.window_set_min_size(Vector2i(1100, 640))
	add_child(exporter)
	recipe = People.random(randi() % 9000 + 1, wish)
	motion = _quiet_motion()
	_now = _snapshot()
	preview = Preview.new()
	preview.built.connect(func(_f: Node3D) -> void:
		if _first:
			_first = false
			preview.view("full", true)
			_veil.hide())
	timeline = Timeline.new(self)
	joints = Joints.new(self, preview)
	_build()
	wait(Words.t("building"))
	preview.show_person(recipe)
	get_window().files_dropped.connect(func(l: PackedStringArray) -> void:
		var pics := Array(l).filter(func(f: String) -> bool: return f.get_extension().to_lower() in PhotoPage.KINDS)
		if not pics.is_empty():
			photo_page.add(pics)
		elif l[0].get_extension().to_lower() == "json":
			load_any(l[0]))


func _quiet_motion() -> RefCounted:
	var m: RefCounted = Play.of("stand_w" if recipe.sex < 0.5 else "stand_m")
	m.name = Words.t("idle")
	return m


func _build() -> void:
	for c in get_children():
		if c != exporter:
			c.queue_free()
	if preview.get_parent():
		preview.get_parent().remove_child(preview)
	if timeline.get_parent():
		timeline.get_parent().remove_child(timeline)
	if joints.get_parent():
		joints.get_parent().remove_child(joints)
	var bg := ColorRect.new()
	bg.color = Kit.BG
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)
	var all := VBoxContainer.new()
	all.set_anchors_preset(PRESET_FULL_RECT)
	all.add_theme_constant_override("separation", 0)
	add_child(all)
	# top
	var top := PanelContainer.new()
	var h := HBoxContainer.new()
	var name_ := Kit.heading(Words.t("app"))
	name_.add_theme_color_override("font_color", Kit.ACCENT)
	h.add_child(name_)
	h.add_child(_gap(18))
	h.add_child(Kit.button(Words.t("new"), start_new))
	h.add_child(Kit.button(Words.t("open"), open_file))
	h.add_child(Kit.button(Words.t("save"), save_person))
	h.add_child(_gap(10))
	h.add_child(Kit.button("↶", undo, Words.t("undo") + "  Ctrl+Z"))
	h.add_child(Kit.button("↷", redo, Words.t("redo") + "  Ctrl+Y"))
	_status = Kit.label("", true)
	_status.size_flags_horizontal = SIZE_EXPAND_FILL
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status.clip_text = true
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(_status)
	h.add_child(Kit.button("English" if Words.lang == "de" else "Deutsch", _switch_language))
	top.add_child(h)
	all.add_child(top)
	var mid := HBoxContainer.new()
	mid.size_flags_vertical = SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 0)
	all.add_child(mid)
	# rail
	var rail := PanelContainer.new()
	rail.add_theme_stylebox_override("panel", Kit.box(Kit.BG, 0, 6))
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 3)
	_rail.clear()
	for p: String in PAGES:
		if p == "":
			rv.add_child(_gap(0, 10))
			continue
		var b := Kit.button(Words.t(p), func() -> void: show_page(p))
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(96, 34)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		for st: String in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(st, Kit.box({normal = Color.TRANSPARENT, hover = Kit.FIELD}.get(st, Kit.PANEL), 5, 10))
		_rail[p] = b
		rv.add_child(b)
	rail.add_child(rv)
	mid.add_child(rail)
	# page
	var side := PanelContainer.new()
	side.custom_minimum_size.x = 372
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_side = VBoxContainer.new()
	_side.size_flags_horizontal = SIZE_EXPAND_FILL
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_child(_side)
	_scroll.add_child(pad)
	side.add_child(_scroll)
	mid.add_child(side)
	# picture
	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 0)
	mid.add_child(right)
	var frame := Control.new()
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	frame.clip_contents = true
	preview.set_anchors_preset(PRESET_FULL_RECT)
	frame.add_child(preview)
	preview.add_child(joints)
	var views := HFlowContainer.new()
	views.position = Vector2(12, 10)
	views.set_anchors_preset(PRESET_TOP_WIDE)
	views.offset_left = 12
	views.offset_right = -12
	views.offset_top = 10
	views.mouse_filter = MOUSE_FILTER_IGNORE
	for v: String in ["full", "half", "face", "side", "back", "hands", "feet"]:
		var b := Kit.button(Words.t("view_" + v), func() -> void: preview.view(v))
		b.focus_mode = FOCUS_NONE
		views.add_child(b)
	var sky := Kit.choice("", [["studio", Words.t("studio")], ["sun", Words.t("sun")], ["overcast", Words.t("overcast")], ["evening", Words.t("evening")]], func() -> Variant: return preview.get_meta("mood", "studio"), func(v: Variant) -> void:
		preview.set_meta("mood", v)
		preview.stage.set_mood(v))
	sky.custom_minimum_size.x = 110
	views.add_child(sky)
	var fine := Kit.choice("", [[1.0, Words.t("quick_view")], [1.5, Words.t("good_view")], [2.0, Words.t("best_view")]], func() -> Variant: return preview.vp.scaling_3d_scale, func(v: Variant) -> void: preview.set_quality(v))
	fine.custom_minimum_size.x = 110
	views.add_child(fine)
	var fol := Kit.tick(Words.t("follow"), func() -> bool: return preview.follow, func(on: bool) -> void: preview.follow = on)
	views.add_child(fol)
	frame.add_child(views)
	_veil = PanelContainer.new()
	_veil.add_theme_stylebox_override("panel", Kit.box(Color(Kit.BG, 0.72), 0, 10))
	_veil.set_anchors_preset(PRESET_FULL_RECT)
	_veil_text = Kit.heading("")
	_veil_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_veil_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_veil.add_child(_veil_text)
	_veil.hide()
	frame.add_child(_veil)
	right.add_child(frame)
	# time
	var tb := PanelContainer.new()
	var tv := VBoxContainer.new()
	var th := HBoxContainer.new()
	th.add_child(Kit.button("|◀", func() -> void:
		time = 0.0
		sought(), Words.t("to_start")))
	_play = Kit.button("❚❚", toggle_play, Words.t("play") + "  Space")
	_play.custom_minimum_size.x = 46
	th.add_child(_play)
	_clock = Kit.label("", true)
	_clock.custom_minimum_size.x = 120
	th.add_child(_clock)
	th.add_child(Kit.tick(Words.t("loop"), func() -> bool: return looping, func(on: bool) -> void: looping = on))
	var sp := _gap(1)
	sp.size_flags_horizontal = SIZE_EXPAND_FILL
	th.add_child(sp)
	th.add_child(Kit.button(Words.t("motion_new"), func() -> void:
		motion = _quiet_motion()
		motion.name = "Motion"
		selected = []
		time = 0.0
		changed("motion")
		commit()
		show_page()
		timeline.fit()))
	th.add_child(Kit.button(Words.t("motion_open"), open_file))
	th.add_child(Kit.button(Words.t("motion_save"), save_motion))
	tv.add_child(th)
	tv.add_child(timeline)
	tb.add_child(tv)
	right.add_child(tb)
	show_page(page)


func _gap(w: float, h := 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	return c


func _switch_language() -> void:
	Words.lang = "en" if Words.lang == "de" else "de"
	var c := ConfigFile.new()
	c.load(SETTING)
	c.set_value("ui", "language", Words.lang)
	c.save(SETTING)
	_build()


func show_page(p := "") -> void:
	if p == "":
		p = page
	_scrolls[page] = _scroll.scroll_vertical
	page = p
	for k: String in _rail:
		_rail[k].set_pressed_no_signal(k == page)
	Kit.clear(_side)
	_side.add_child(Kit.heading(Words.t(page)))
	match page:
		"person", "body", "face", "skin", "eyes", "hair", "clothes": person_pages.call(page, _side)
		"photo": photo_page.photo(_side)
		"motion", "pose", "mimic": motion_pages.call(page, _side)
		"crowd": group_page.group(_side)
		"export": group_page.export(_side)
	joints.visible = page == "pose"
	timeline.visible = page in ["motion", "pose", "mimic", "export"]
	await get_tree().process_frame
	_scroll.scroll_vertical = _scrolls.get(page, 0)


# --- what is being worked on ---

## kind: shape (new build), look (colours), face, motion
func changed(kind: String) -> void:
	match kind:
		"shape": preview.show_person(recipe)
		"look": preview.show_look(recipe)
		"face":
			if preview.fig.is_inside_tree():
				preview.fig.recipe.expression = recipe.expression.duplicate()
	timeline.queue_redraw()


func _snapshot() -> Dictionary:
	return {person = recipe.to_dict(), motion = motion.to_dict()}


func commit() -> void:
	var s := _snapshot()
	if JSON.stringify(s) == JSON.stringify(_now):
		return
	_past.append(_now)
	if _past.size() > 120:
		_past.pop_front()
	_now = s
	_future.clear()


func undo() -> void:
	_go(_past, _future)


func redo() -> void:
	_go(_future, _past)


func _go(a: Array[Dictionary], b: Array[Dictionary]) -> void:
	if a.is_empty():
		return
	b.append(_now)
	_now = a.pop_back()
	recipe = Recipe.from_dict(_now.person)
	motion = Play.from_dict(_now.motion)
	selected = []
	changed("shape")
	show_page()


func take(r: RefCounted) -> void:
	recipe = r
	changed("shape")
	commit()


func start_new() -> void:
	recipe = Recipe.new()
	recipe.outfit = [{item = "tshirt"}, {item = "jeans"}, {item = "shoes"}]
	recipe.sex = 0.5
	recipe.height = 1.72
	changed("shape")
	commit()
	show_page("person")


## Chance for the whole person or one part.
func roll(what: String) -> void:
	var w := wish.duplicate(true)
	if what != "all":
		w.sex = recipe.sex
	var r: RefCounted = People.random(randi() % 1000000 + 1, w)
	match what:
		"all":
			recipe = r
			motion = _quiet_motion() if motion.clips.size() == 1 and String(motion.clips[0].clip).begins_with("stand_") else motion
		"face":
			recipe.scan = r.scan
			recipe.features = r.features
			if not recipe.photo.is_empty():
				PhotoPage.Photo.clear(recipe)
			for n: String in recipe.details.keys():
				if n.get_slice("/", 0) in ["head", "forehead", "eyebrows", "eyes", "nose", "mouth", "chin", "cheek", "ears", "asym"]:
					recipe.details.erase(n)
		"body":
			for k: String in ["height", "weight", "muscle", "proportions", "bust", "firmness"]:
				recipe.set(k, r.get(k))
			for n: String in r.details:
				recipe.details[n] = r.details[n]
		"hair":
			recipe.hair = r.hair
			recipe.skin.stubble = r.skin.stubble
		"clothes": recipe.outfit = r.outfit
	changed("shape")
	commit()
	show_page()


func try_clip(c: Dictionary) -> void:
	if motion.clips.size() > 1 or not (motion.moods.is_empty() and motion.speech.is_empty() and motion.keys.is_empty()):
		var m: RefCounted = Play.new()       # do not lose work: only show it
		m.clips = [c.duplicate(true)]
		_trial = m
	else:
		_trial = null
		motion.clips = [c.duplicate(true)]
		motion.name = Words.clip(c.clip)
		selected = []
		commit()
	time = 0.0
	playing = true
	timeline.fit()


var _trial: RefCounted


func add_piece(c: Dictionary) -> void:
	_trial = null
	if c.get("part", "all") != "all":
		c.start = snappedf(time, 0.01)
		c.length = snappedf(clampf(motion.length() - time, 1.5, Play.clip_length(c)), 0.01)
		motion.clips.append(c)
		selected = ["clips", motion.clips.size() - 1]
	else:
		selected = ["clips", motion.append(c)]
	changed("motion")
	commit()
	show_page()
	timeline.fit()


func drop_piece() -> void:
	if selected.is_empty() or selected[0] == "keys":
		return
	var l: Array = motion.get(selected[0])
	if selected[0] == "clips" and l.size() <= 1:
		return
	if selected[1] < l.size():
		l.remove_at(selected[1])
	selected = []
	changed("motion")
	commit()
	show_page()


func joint() -> String:
	return motion_pages.bone


func set_joint(b: String) -> void:
	motion_pages.bone = b
	playing = false
	Kit.refresh(_side)
	timeline.queue_redraw()


func sought() -> void:
	_trial = null
	timeline.queue_redraw()
	if page == "pose":
		Kit.refresh(_side)


func toggle_play() -> void:
	playing = not playing
	if playing and time >= motion.length() - 0.01:
		time = 0.0


# --- files ---

func _ask(mode: FileDialog.FileMode, filters: Array, file: String, then: Callable) -> void:
	if _dialog:
		_dialog.queue_free()
	_dialog = FileDialog.new()
	_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_dialog.use_native_dialog = true
	_dialog.file_mode = mode
	_dialog.filters = PackedStringArray(filters)
	var c := ConfigFile.new()
	c.load(SETTING)
	_dialog.current_dir = c.get_value("paths", "last", OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS))
	_dialog.current_file = file
	var got := func(f: String) -> void:
		c.set_value("paths", "last", f if mode == FileDialog.FILE_MODE_OPEN_DIR else f.get_base_dir())
		c.save(SETTING)
		then.call(f)
	_dialog.file_selected.connect(got)
	_dialog.dir_selected.connect(got)
	_dialog.files_selected.connect(func(l: PackedStringArray) -> void:
		c.set_value("paths", "last", l[0].get_base_dir())
		c.save(SETTING)
		then.call(Array(l)))
	add_child(_dialog)
	_dialog.popup_centered(Vector2i(900, 600))


func ask_save(file: String, filters: Array, then: Callable) -> void:
	_ask(FileDialog.FILE_MODE_SAVE_FILE, filters, file, then)


func ask_folder(then: Callable) -> void:
	_ask(FileDialog.FILE_MODE_OPEN_DIR, [], "", then)


func ask_files(filters: Array, then: Callable) -> void:
	_ask(FileDialog.FILE_MODE_OPEN_FILES, filters, "", then)


func save_person() -> void:
	ask_save(String(recipe.name).validate_filename() + ".person.json", ["*.json"], func(f: String) -> void:
		var e: Error = recipe.save_file(f)
		say(Words.t("saved") % f if e == OK else Words.t("not_saved") % error_string(e)))


func save_motion() -> void:
	ask_save(String(motion.name).validate_filename() + ".motion.json", ["*.json"], func(f: String) -> void:
		motion.name = f.get_file().get_slice(".", 0)
		var e: Error = motion.save_file(f)
		say(Words.t("saved") % f if e == OK else Words.t("not_saved") % error_string(e)))


func open_file() -> void:
	_ask(FileDialog.FILE_MODE_OPEN_FILE, ["*.json"], "", load_any)


## Person or motion, whichever the file holds.
func load_any(f: String) -> void:
	var r: RefCounted = Recipe.load_file(f)
	if r != null:
		take(r)
		show_page("person")
		return
	var m: RefCounted = Play.load_file(f)
	if m != null:
		motion = m
		selected = []
		time = 0.0
		changed("motion")
		commit()
		show_page("motion")
		timeline.fit()
		return
	say(Words.t("not_read") % f)


func say(s: String) -> void:
	_status.text = s
	_status.tooltip_text = s


func wait(s: String) -> void:
	_veil.visible = s != ""
	_veil_text.text = s


# --- each frame ---

func _process(dt: float) -> void:
	var m: RefCounted = _trial if _trial else motion
	var len: float = m.length()
	if playing:
		time += minf(dt, 0.1)
		if time > len:
			time = fposmod(time, len) if looping else len
			playing = looping
	time = clampf(time, 0.0, len)
	_play.text = "❚❚" if playing else "▶"
	_clock.text = "%s / %s s" % [String.num(time, 2).pad_decimals(2), String.num(len, 1)]
	if _veil.visible and not _first:
		return
	if preview.fig.is_inside_tree() and preview.others.is_empty():
		preview.fig.show_moment(m, time)
	for i in preview.others.size():
		var f: Node3D = preview.others[i]
		f.show_moment(m, fposmod(time + i * 0.37, len))
	if playing and timeline.visible:
		timeline.queue_redraw()


func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo:
		return
	if e.is_command_or_control_pressed():
		match e.keycode:
			KEY_Z: (redo if e.shift_pressed else undo).call()
			KEY_Y: redo()
			KEY_S: save_person()
			KEY_O: open_file()
			KEY_N: start_new()
	elif e.keycode == KEY_SPACE:
		toggle_play()

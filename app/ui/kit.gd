extends RefCounted
## Building blocks of the user interface: look, sliders, choices, colour fields, foldable groups.

const Words := preload("words.gd")
const BG := Color("17191c")
const PANEL := Color("1f2226")
const FIELD := Color("2a2e33")
const HOVER := Color("353a41")
const LINE := Color("33383e")
const TEXT := Color("e4e6e8")
const DIM := Color("9aa1a9")
const ACCENT := Color("e0a458")


static func box(c: Color, r := 5, pad := 8, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.5
	s.content_margin_bottom = pad * 0.5
	if border.a > 0.0:
		s.border_color = border
		s.set_border_width_all(1)
	return s


static func theme() -> Theme:
	var t := Theme.new()
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Segoe UI", "SF Pro Text", "Noto Sans", "DejaVu Sans", "sans-serif"])
	t.default_font = f
	t.default_font_size = 14
	for c: String in ["Button", "OptionButton", "MenuButton"]:
		t.set_stylebox("normal", c, box(FIELD, 5, 10))
		t.set_stylebox("hover", c, box(HOVER, 5, 10))
		t.set_stylebox("pressed", c, box(ACCENT.darkened(0.55), 5, 10, ACCENT))
		t.set_stylebox("hover_pressed", c, box(ACCENT.darkened(0.5), 5, 10, ACCENT))
		t.set_stylebox("disabled", c, box(FIELD.darkened(0.25), 5, 10))
		t.set_stylebox("focus", c, box(Color.TRANSPARENT, 5, 10, ACCENT.darkened(0.2)))
		t.set_color("font_color", c, TEXT)
		t.set_color("font_hover_color", c, Color.WHITE)
		t.set_color("font_pressed_color", c, ACCENT.lightened(0.3))
		t.set_color("font_disabled_color", c, DIM.darkened(0.35))
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_color", "CheckBox", TEXT)
	for st: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(st, "CheckBox", box(Color.TRANSPARENT, 5, 4))
	t.set_color("font_pressed_color", "CheckBox", TEXT)
	t.set_color("font_hover_color", "CheckBox", Color.WHITE)
	t.set_color("font_hover_pressed_color", "CheckBox", Color.WHITE)
	t.set_icon("unchecked", "CheckBox", square(16, false))
	t.set_icon("checked", "CheckBox", square(16, true))
	t.set_stylebox("focus", "CheckBox", box(Color.TRANSPARENT, 5, 2, ACCENT.darkened(0.2)))
	for c: String in ["LineEdit", "TextEdit"]:
		t.set_stylebox("normal", c, box(BG, 4, 7, LINE))
		t.set_stylebox("focus", c, box(BG, 4, 7, ACCENT.darkened(0.2)))
		t.set_color("font_color", c, TEXT)
		t.set_color("font_placeholder_color", c, DIM.darkened(0.2))
	t.set_stylebox("panel", "PanelContainer", box(PANEL, 0, 10))
	t.set_stylebox("panel", "PopupMenu", box(PANEL, 5, 8, LINE))
	t.set_stylebox("panel", "TooltipPanel", box(BG, 4, 8, LINE))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_stylebox("panel", "ItemList", box(BG, 4, 4, LINE))
	t.set_stylebox("selected", "ItemList", box(ACCENT.darkened(0.55), 3, 4))
	t.set_stylebox("selected_focus", "ItemList", box(ACCENT.darkened(0.55), 3, 4))
	t.set_stylebox("hovered", "ItemList", box(HOVER, 3, 4))
	t.set_stylebox("focus", "ItemList", box(Color.TRANSPARENT, 4, 4, ACCENT.darkened(0.3)))
	t.set_color("font_color", "ItemList", TEXT)
	t.set_color("font_selected_color", "ItemList", Color.WHITE)
	var track := box(FIELD, 2, 0)
	track.content_margin_top = 2
	track.content_margin_bottom = 2
	t.set_stylebox("slider", "HSlider", track)
	var fill := track.duplicate()
	fill.bg_color = ACCENT.darkened(0.3)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_icon("grabber", "HSlider", dot(12, TEXT.darkened(0.12)))
	t.set_icon("grabber_highlight", "HSlider", dot(14, Color.WHITE))
	t.set_constant("separation", "VBoxContainer", 6)
	t.set_constant("separation", "HBoxContainer", 6)
	for c: String in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", c, box(Color(0, 0, 0, 0.0), 4, 3))
		t.set_stylebox("grabber", c, box(HOVER, 4, 3))
		t.set_stylebox("grabber_highlight", c, box(DIM.darkened(0.4), 4, 3))
		t.set_stylebox("grabber_pressed", c, box(DIM.darkened(0.2), 4, 3))
	return t


static func square(size: int, on: bool) -> ImageTexture:
	var im := Image.create(size, size, false, Image.FORMAT_RGBA8)
	im.fill(DIM.darkened(0.2) if not on else ACCENT)
	im.fill_rect(Rect2i(1, 1, size - 2, size - 2), BG if not on else ACCENT)
	if on:
		for i in 9:       # tick
			var x := 3 + i
			var y := 8 + (i if i < 3 else 5 - i) - 0
			im.fill_rect(Rect2i(x, y - 1, 2, 3), BG)
	return ImageTexture.create_from_image(im)


static func dot(size: int, c: Color) -> ImageTexture:
	var im := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(size, size) * 0.5)
			im.set_pixel(x, y, Color(c, clampf(size * 0.5 - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(im)


static func label(s: String, dim := false, wrap := false) -> Label:
	var l := Label.new()
	l.text = s
	if dim:
		l.add_theme_color_override("font_color", DIM)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 60
	return l


static func heading(s: String) -> Label:
	var l := label(s)
	l.add_theme_font_size_override("font_size", 19)
	return l


static func button(s: String, f: Callable, hint := "") -> Button:
	var b := Button.new()
	b.text = s
	b.tooltip_text = hint
	b.pressed.connect(f)
	return b


static func row(items: Array, stretch := true) -> HBoxContainer:
	var h := HBoxContainer.new()
	for c: Control in items:
		if stretch:
			c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(c)
	return h


## A labelled slider. get_v reads, set_v(value) writes, done() is called when the hand lets go.
class Bar:
	extends HBoxContainer
	var get_v: Callable
	var set_v: Callable
	var done: Callable
	var plain := 0.0
	var bar := HSlider.new()
	var field := LineEdit.new()
	var tag := Label.new()
	var digits := 2
	var _busy := false
	var _dirty := false

	func setup(text: String, lo: float, hi: float, step: float, start: float) -> void:
		plain = start
		digits = 0 if step >= 1.0 else (1 if step >= 0.1 else 2)
		tag.text = text
		tag.clip_text = true
		tag.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tag.tooltip_text = text
		tag.custom_minimum_size.x = 138
		tag.mouse_filter = Control.MOUSE_FILTER_STOP
		tag.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.double_click:
				_give(plain)
				_end())
		bar.min_value = lo
		bar.max_value = hi
		bar.step = step
		bar.allow_greater = true
		bar.allow_lesser = true
		bar.scrollable = false
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.value_changed.connect(func(v: float) -> void:
			if not _busy:
				_give(v)
				_dirty = true
				if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
					_end())
		bar.drag_ended.connect(func(_c: bool) -> void: _end())
		field.custom_minimum_size.x = 56
		field.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		field.select_all_on_focus = true
		field.text_submitted.connect(func(s: String) -> void:
			if s.replace(",", ".").is_valid_float():
				_give(s.replace(",", ".").to_float())
				_dirty = true
				_end()
			field.release_focus())
		field.focus_exited.connect(refresh)
		add_child(tag)
		add_child(bar)
		add_child(field)

	func _give(v: float) -> void:
		set_v.call(v)
		_dirty = true
		refresh()

	func _end() -> void:
		if _dirty and done.is_valid():
			_dirty = false
			done.call()

	func refresh() -> void:
		var v: float = get_v.call()
		_busy = true
		bar.value = v
		_busy = false
		if not field.has_focus():
			field.text = String.num(v, digits).replace(".", "," if Words.lang == "de" else ".")
		tag.add_theme_color_override("font_color", TEXT if absf(v - plain) > 0.0005 else DIM)


static func slider(text: String, lo: float, hi: float, start: float, get_v: Callable, set_v: Callable, done := Callable(), step := 0.01) -> Bar:
	var s := Bar.new()
	s.get_v = get_v
	s.set_v = set_v
	s.done = done
	s.setup(text, lo, hi, step, start)
	s.add_to_group("fresh")
	s.refresh()
	return s


class Choice:
	extends HBoxContainer
	var get_v: Callable
	var set_v: Callable
	var list := OptionButton.new()
	var values := []

	func refresh() -> void:
		var i := values.find(get_v.call())
		list.select(i)


## options: [[value, text]]
static func choice(text: String, options: Array, get_v: Callable, set_v: Callable) -> Choice:
	var c := Choice.new()
	c.get_v = get_v
	c.set_v = set_v
	if text != "":
		var l := label(text, true)
		l.custom_minimum_size.x = 138
		l.clip_text = true
		c.add_child(l)
	for o: Array in options:
		c.values.append(o[0])
		c.list.add_item(o[1])
	c.list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.list.fit_to_longest_item = false
	c.list.clip_text = true
	c.list.item_selected.connect(func(i: int) -> void: set_v.call(c.values[i]))
	c.add_child(c.list)
	c.add_to_group("fresh")
	c.refresh()
	return c


class Tick:
	extends CheckBox
	var get_v: Callable
	func refresh() -> void:
		set_pressed_no_signal(get_v.call())


static func tick(text: String, get_v: Callable, set_v: Callable) -> Tick:
	var c := Tick.new()
	c.text = text
	c.get_v = get_v
	c.toggled.connect(set_v)
	c.add_to_group("fresh")
	c.refresh()
	return c


class Tint:
	extends HBoxContainer
	var get_v: Callable
	var pick := ColorPickerButton.new()
	func refresh() -> void:
		pick.color = Color(get_v.call())


## get_v and set_v use hex text.
static func tint(text: String, get_v: Callable, set_v: Callable, done: Callable, quick := []) -> Tint:
	var c := Tint.new()
	c.get_v = get_v
	var l := label(text, true)
	l.custom_minimum_size.x = 138
	c.add_child(l)
	c.pick.custom_minimum_size = Vector2(46, 26)
	c.pick.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	c.pick.edit_alpha = false
	c.pick.color_changed.connect(func(k: Color) -> void: set_v.call(k.to_html(false)))
	c.pick.popup_closed.connect(done)
	c.add_child(c.pick)
	var g := HFlowContainer.new()
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for q: String in quick:
		var b := Button.new()
		b.custom_minimum_size = Vector2(20, 22)
		for st: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, box(Color(q), 3, 0, Color.WHITE if st == "hover" else LINE))
		b.pressed.connect(func() -> void:
			set_v.call(q)
			c.refresh()
			done.call())
		g.add_child(b)
	c.add_child(g)
	c.add_to_group("fresh")
	c.refresh()
	return c


## A group that opens and closes; its content is made the first time it opens.
class Fold:
	extends VBoxContainer
	var head := Button.new()
	var inside := VBoxContainer.new()
	var make: Callable
	var made := false
	var text := ""
	static var states := {}

	func open(on: bool) -> void:
		states[text] = on
		if on and not made:
			made = true
			make.call(inside)
		inside.visible = on
		head.text = ("▾  " if on else "▸  ") + text


static func fold(text: String, make: Callable, open := false) -> Fold:
	var f := Fold.new()
	f.text = text
	f.make = make
	f.head.alignment = HORIZONTAL_ALIGNMENT_LEFT
	f.head.toggle_mode = false
	f.head.pressed.connect(func() -> void: f.open(not f.inside.visible))
	f.add_child(f.head)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 6)
	m.add_theme_constant_override("margin_bottom", 6)
	m.add_child(f.inside)
	f.add_child(m)
	f.open(Fold.states.get(text, open))
	return f


## Reads all shown values again.
static func refresh(root: Node) -> void:
	for c in root.find_children("*", "", true, false):
		if c.is_in_group("fresh"):
			c.refresh()


static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

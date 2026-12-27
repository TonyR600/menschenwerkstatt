extends Control
## The strip at the bottom: time, pieces of the motion to move, stretch and select.

const Words := preload("words.gd")
const Kit := preload("kit.gd")
const Play := preload("res://core/performance.gd")
const ROWS := [["clips", "row_clips"], ["layers", "row_layers"], ["moods", "row_mood"], ["speech", "row_speech"], ["reach", "row_reach"], ["keys", "row_keys"]]
const COLORS := {clips = Color("5b8fb9"), layers = Color("6fa287"), moods = Color("c98b5a"), speech = Color("a77fb5"), reach = Color("b5a45a"), keys = Color("e0a458")}
const LEFT := 84.0
const RULER := 22.0
const ROW := 23.0

var desk: Node
var zoom := 90.0
var from := 0.0
var _drag := {}


func _init(d: Node) -> void:
	desk = d
	custom_minimum_size.y = RULER + ROW * ROWS.size() + 4
	clip_contents = true
	focus_mode = Control.FOCUS_CLICK


func x_of(t: float) -> float:
	return LEFT + (t - from) * zoom


func t_of(x: float) -> float:
	return (x - LEFT) / zoom + from


## [row, rectangle, field of the motion, number, text]
func pieces() -> Array:
	var o := []
	var m: RefCounted = desk.motion
	var y := func(r: int) -> float: return RULER + r * ROW + 2
	for i in m.clips.size():
		var c: Dictionary = m.clips[i]
		var layer: bool = c.get("part", "all") != "all"
		o.append(["layers" if layer else "clips", Rect2(x_of(c.get("start", 0.0)), y.call(1 if layer else 0), Play.clip_length(c) * zoom, ROW - 4), "clips", i, Words.clip(c.clip) if not String(c.clip).begins_with("@") else "%s %s m/s" % [Words.clip(c.clip), String.num(c.get("speed", 1.35), 1)]])
	for i in m.moods.size():
		o.append(["moods", Rect2(x_of(m.moods[i].start), y.call(2), m.moods[i].get("length", 3.0) * zoom, ROW - 4), "moods", i, Words.t(m.moods[i].get("mood", ""))])
	for i in m.speech.size():
		o.append(["speech", Rect2(x_of(m.speech[i].start), y.call(3), m._said(m.speech[i]).length * zoom, ROW - 4), "speech", i, m.speech[i].text])
	for i in m.reach.size():
		o.append(["reach", Rect2(x_of(m.reach[i].start), y.call(4), m.reach[i].get("length", 1.0) * zoom, ROW - 4), "reach", i, Words.t("hand_" + m.reach[i].get("side", "right"))])
	return o


func _draw() -> void:
	var f := get_theme_default_font()
	draw_rect(Rect2(Vector2.ZERO, size), Kit.BG)
	var len: float = desk.motion.length()
	draw_rect(Rect2(x_of(0), RULER, len * zoom, size.y - RULER), Kit.PANEL)
	var step := 1.0 if zoom > 45 else (2.0 if zoom > 22 else 5.0)
	var s := maxf(0.0, ceilf(from / step) * step)
	while x_of(s) < size.x:
		draw_line(Vector2(x_of(s), RULER - 6), Vector2(x_of(s), size.y), Kit.LINE)
		draw_string(f, Vector2(x_of(s) + 3, 14), "%d s" % int(s), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Kit.DIM)
		s += step
	for p: Array in pieces():
		var on: bool = desk.selected == [p[2], p[3]]
		var c: Color = COLORS[p[0]]
		var r: Rect2 = p[1]
		if r.end.x < LEFT:
			continue
		draw_style_box(Kit.box(c.darkened(0.25 if on else 0.5), 4, 0, c.lightened(0.4) if on else c), r)
		draw_string(f, Vector2(maxf(r.position.x, LEFT) + 6, r.position.y + 14), p[4], HORIZONTAL_ALIGNMENT_LEFT, maxf(r.end.x - maxf(r.position.x, LEFT) - 10, 1), 12, Color.WHITE if on else Kit.TEXT)
	var ky := RULER + 5 * ROW + ROW * 0.5
	var all := [["", desk.motion.hips_keys]]
	for b: String in desk.motion.keys:
		all.append([b, desk.motion.keys[b]])
	for k: Array in all:
		for q: Array in k[1]:
			var strong: bool = k[0] == desk.joint()
			var at := Vector2(x_of(q[0]), ky)
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -6), at + Vector2(6, 0), at + Vector2(0, 6), at + Vector2(-6, 0)]), Kit.ACCENT if strong else Kit.DIM.darkened(0.2))
	draw_rect(Rect2(0, 0, LEFT, size.y), Kit.PANEL)
	for i in ROWS.size():
		draw_string(f, Vector2(8, RULER + i * ROW + 16), Words.t(ROWS[i][1]), HORIZONTAL_ALIGNMENT_LEFT, LEFT - 10, 12, Kit.DIM)
	var x := x_of(desk.time)
	if x >= LEFT:
		draw_line(Vector2(x, 0), Vector2(x, size.y), Kit.ACCENT, 1.5)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 6, 0), Vector2(x + 6, 0), Vector2(x, 9)]), Kit.ACCENT)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
			grab_focus()
			_press(e.position)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if _drag.has("moved"):
				desk.changed("motion")
				desk.commit()
				desk.show_page()
			_drag = {}
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var up: bool = e.button_index == MOUSE_BUTTON_WHEEL_UP
			if e.shift_pressed:
				from = maxf(0.0, from + (-60.0 if up else 60.0) / zoom)
			else:
				var t := t_of(e.position.x)
				zoom = clampf(zoom * (1.18 if up else 0.85), 8, 600)
				from = maxf(0.0, t - (e.position.x - LEFT) / zoom)
			queue_redraw()
			accept_event()
	elif e is InputEventMouseMotion:
		if _drag.is_empty():
			mouse_default_cursor_shape = Control.CURSOR_ARROW
			for p: Array in pieces():
				if p[1].has_point(e.position):
					mouse_default_cursor_shape = Control.CURSOR_HSIZE if e.position.x > p[1].end.x - 7 and p[2] != "speech" else Control.CURSOR_MOVE
		elif _drag.has("ruler"):
			desk.time = clampf(t_of(e.position.x), 0.0, desk.motion.length())
			desk.sought()
		else:
			var d: float = (e.position.x - _drag.x) / zoom
			if absf(e.position.x - _drag.x) > 3 or _drag.has("moved"):
				_drag.moved = true
				var it: Dictionary = desk.motion.get(_drag.field)[_drag.number]
				if _drag.stretch:
					it.length = snappedf(maxf(0.1, _drag.length + d), 0.01)
				else:
					it.start = snappedf(maxf(0.0, _drag.start + d), 0.01)
				queue_redraw()
	elif e is InputEventKey and e.pressed and e.keycode in [KEY_DELETE, KEY_BACKSPACE]:
		desk.drop_piece()
		accept_event()


func _press(at: Vector2) -> void:
	if at.y > RULER:
		var l := pieces()
		l.reverse()
		for p: Array in l:
			if p[1].has_point(at):
				var it: Dictionary = desk.motion.get(p[2])[p[3]]
				desk.selected = [p[2], p[3]]
				_drag = {field = p[2], number = p[3], x = at.x, start = it.get("start", 0.0), stretch = at.x > p[1].end.x - 7 and p[2] != "speech"}
				_drag.length = p[1].size.x / zoom
				desk.show_page()
				queue_redraw()
				return
	if at.x > LEFT:
		_drag = {ruler = true}
		desk.playing = false
		desk.time = clampf(t_of(at.x), 0.0, desk.motion.length())
		desk.sought()


## Shows everything.
func fit() -> void:
	from = 0.0
	zoom = clampf((size.x - LEFT - 40) / maxf(desk.motion.length(), 1.0), 8, 200)
	queue_redraw()

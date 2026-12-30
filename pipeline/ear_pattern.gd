extends SceneTree
## The pattern by which ear_finder.gd knows an ear: the average edge directions of ears whose ends were marked by hand.
## usage: godot --headless --path app -s ../pipeline/ear_pattern.gd -- marks.json app/data/ear.json
## marks.json: {"picture.png": [top x, top y, lobe x, lobe y]}, heads from the side that look to the left; paths relative to the file


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var E: GDScript = load("res://core/ear_finder.gd")
	var marks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[0]))
	var sum := PackedVector4Array()
	sum.resize(E.WIDE * E.HIGH * 2)
	for f: String in marks:
		var im := Image.load_from_file(f if f.is_absolute_path() else a[0].get_base_dir().path_join(f))
		im.convert(Image.FORMAT_RGB8)
		var m: Array = marks[f]
		var top := Vector2(m[0], m[1])
		var lobe := Vector2(m[2], m[3])
		var c: PackedVector4Array = E.cells(E.edges(E.grey(im, (top + lobe) * 0.5, (lobe - top).length() * 2.4, (lobe - top).length()), (top + lobe) * 0.5, (lobe - top).length(), (lobe - top).angle() - PI * 0.5, 15, false), 4, 2)
		for i in sum.size():
			sum[i] += c[i] / marks.size()
	var cells := []
	for v in sum:
		for k in 4:
			cells.append(int(round(v[k] * 1000.0)))
	var o := FileAccess.open(a[1], FileAccess.WRITE)
	o.store_string(JSON.stringify({about = "edge directions of an ear seen from the left, average of %d: %d x %d cells of a tenth of its length, eight directions" % [marks.size(), E.WIDE, E.HIGH], cells = cells}))
	print("%d ears" % marks.size())
	quit()

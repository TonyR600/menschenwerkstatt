extends RefCounted
## Pages of the left side for motion, joints and expression.

const Words := preload("words.gd")
const Kit := preload("kit.gd")
const Motion := preload("res://core/motion.gd")
const Gait := preload("res://core/gait.gd")
const Hands := preload("res://core/hands.gd")
const Face := preload("res://core/face_motion.gd")
const Play := preload("res://core/performance.gd")
const BodyData := preload("res://core/body_data.gd")

var desk: Node
var gait := {clip = "@walk", set = "own", speed = 1.35, speed_to = 1.35, turn = 0.0, length = 4.0, style = {}}
var tag := "walk"
var bone := "Head"
var reach_side := "right"


func _init(d: Node) -> void:
	desk = d


func t(k: String) -> String:
	return Words.t(k)


func _touch() -> void:
	desk.changed("motion")


func motion(p: Control) -> void:
	p.add_child(Kit.fold(t("library"), _library, true))
	p.add_child(Kit.fold(t("walker"), _walker))
	p.add_child(Kit.fold(t("piece"), piece, true))
	p.add_child(Kit.fold(t("hands"), _hands))
	p.add_child(Kit.fold(t("life"), _life))


func _library(b: Control) -> void:
	var o := []
	for k: String in ["idle", "talk", "walk", "run", "sit", "ground", "fall", "grasp", "fight", "other"]:
		o.append([k, t(k)])
	var list := ItemList.new()
	list.custom_minimum_size.y = 230
	var names := []
	var fill := func(find := "") -> void:
		list.clear()
		names.clear()
		if find == "":
			for own: String in {talk = ["@talk"], idle = ["@stand", "@wait"], sit = ["@sit"]}.get(tag, []):
				names.append(own)
				list.add_item(Words.clip(own))
		for n: String in Motion.names("" if find != "" else tag):
			var w := Words.clip(n)
			if find == "" or w.containsn(find) or n.containsn(find):
				names.append(n)
				list.add_item("%s   %s s" % [w, String.num(Motion.length(n), 1)])
	var pick := Kit.choice("", o, func() -> Variant: return tag, func(v: Variant) -> void:
		tag = v
		fill.call())
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var find := LineEdit.new()
	find.placeholder_text = t("search")
	find.text_changed.connect(func(s: String) -> void: fill.call(s))
	b.add_child(Kit.row([pick, find]))
	b.add_child(list)
	fill.call()
	var chosen := func() -> String:
		var s := list.get_selected_items()
		return names[s[0]] if not s.is_empty() else ""
	list.item_selected.connect(func(i: int) -> void: desk.try_clip({clip = names[i], start = 0.0, length = Play.clip_length({clip = names[i]})}))
	b.add_child(Kit.row([
		Kit.button(t("append"), func() -> void:
			if chosen.call() != "":
				desk.add_piece({clip = chosen.call(), blend = 0.3})),
		Kit.button(t("as_layer"), func() -> void:
			if chosen.call() != "":
				desk.add_piece({clip = chosen.call(), blend = 0.3, part = "upper", weight = 1.0}))]))


func _walker(b: Control) -> void:
	var tryit := func() -> void: desk.try_clip(gait)
	var o := []
	o.append(["own", t("own_gait")])
	for k: String in Gait.people():
		o.append([k, Words.clip("walk_" + k)])
	for k: String in Gait.SETS:
		if Gait.SETS[k] is Dictionary:
			o.append([k, t(k)])
	b.add_child(Kit.choice(t("gait_set"), o, func() -> Variant: return gait.set, func(v: Variant) -> void:
		gait.set = v
		tryit.call()))
	for a: Array in [["speed", 0.0, 7.0, 1.35, 0.05], ["speed_to", 0.0, 7.0, 1.35, 0.05], ["turn", -90.0, 90.0, 0.0, 1.0], ["piece_length", 0.5, 20.0, 4.0, 0.1]]:
		var k: String = "length" if a[0] == "piece_length" else a[0]
		b.add_child(Kit.slider(t(a[0]), a[1], a[2], a[3], func() -> float: return gait[k], func(v: float) -> void:
			var same: bool = gait.speed == gait.speed_to
			gait[k] = v
			if k == "speed" and same:
				gait.speed_to = v
				Kit.refresh(b)
			tryit.call(), Callable(), a[4]))
	gait_style(b, gait, tryit)
	b.add_child(Kit.button(t("append"), func() -> void: desk.add_piece(gait.duplicate(true))))


func gait_style(b: Control, c: Dictionary, then: Callable) -> void:
	for a: Array in [["arms", 0, 2.2, "arms_swing"], ["stride", 0.6, 1.4, "stride"], ["width", -0.03, 0.12, "width"], ["lean", -10, 20, "lean"], ["stoop", -0.5, 1.5, "stoop"], ["sway", 0, 2.5, "sway"], ["bounce", 0, 2.5, "bounce"], ["heavy", 0, 1, "heavy"], ["limp", 0, 1, "limp"], ["head", -20, 35, "head_down"]]:
		b.add_child(Kit.slider(t(a[3]), a[1], a[2], Gait.STYLE[a[0]], func() -> float: return c.get("style", {}).get(a[0], Gait.STYLE[a[0]]), func(v: float) -> void:
			c.get_or_add("style", {})[a[0]] = v
			then.call()))


## Settings of the piece that is selected in the timeline.
func piece(b: Control) -> void:
	var sel: Array = desk.selected
	var perf: RefCounted = desk.motion
	if sel.is_empty() or sel[0] == "keys" or sel[1] >= perf.get(sel[0]).size():
		b.add_child(Kit.label(t("nothing_selected"), true, true))
		return
	var e: Dictionary = perf.get(sel[0])[sel[1]]
	var num := func(k: String, label: String, lo: float, hi: float, d: float) -> Control:
		return Kit.slider(t(label), lo, hi, d, func() -> float: return e.get(k, d), func(v: float) -> void:
			e[k] = v
			_touch(), desk.commit)
	match sel[0]:
		"clips":
			b.add_child(Kit.heading(Words.clip(e.clip)))
			b.add_child(num.call("start", "start", 0, 30, 0))
			b.add_child(num.call("length", "piece_length", 0.1, 30, Play.clip_length(e)))
			b.add_child(num.call("blend", "blend", 0, 1.5, 0.3))
			var parts := []
			for k: String in ["all", "upper", "arms", "left_arm", "right_arm", "head"]:
				parts.append([k, t({arms = "arms_part", head = "head_part"}.get(k, k))])
			b.add_child(Kit.choice(t("part"), parts, func() -> Variant: return e.get("part", "all"), func(v: Variant) -> void:
				e.part = v
				_touch()
				desk.commit()
				desk.show_page()))
			if e.get("part", "all") != "all":
				b.add_child(num.call("weight", "weight_layer", 0, 1, 1))
			b.add_child(Kit.tick(t("mirror"), func() -> bool: return e.get("mirror", false), func(on: bool) -> void:
				e.mirror = on
				_touch()
				desk.commit()))
			if e.clip == "@talk":
				var takes := [["", t("any_take")]]
				for n in Motion.names("talk"):
					if n.begins_with("speech_"):
						takes.append([n, Words.clip(n)])
				b.add_child(num.call("energy", "energy", 0, 1, 0.5))
				b.add_child(Kit.choice(t("take"), takes, func() -> Variant: return e.get("take", ""), func(v: Variant) -> void:
					e.take = v
					_touch()
					desk.commit()))
			elif String(e.clip).begins_with("@"):
				b.add_child(num.call("speed", "speed", 0, 7, 1.35))
				b.add_child(num.call("speed_to", "speed_to", 0, 7, e.get("speed", 1.35)))
				b.add_child(num.call("turn", "turn", -90, 90, 0))
				gait_style(b, e, func() -> void:
					_touch()
					desk.commit())
			else:
				b.add_child(num.call("rate", "rate", 0.3, 2.0, 1))
				b.add_child(num.call("from", "from", 0, Motion.length(e.clip), 0))
		"moods":
			b.add_child(Kit.choice(t("mood"), moods(), func() -> Variant: return e.mood, func(v: Variant) -> void:
				e.mood = v
				_touch()
				desk.commit()))
			b.add_child(num.call("start", "start", 0, 30, 0))
			b.add_child(num.call("length", "piece_length", 0.1, 30, 3))
			b.add_child(num.call("strength", "strength", 0, 1.3, 1))
			b.add_child(num.call("fade", "fade", 0.02, 2, 0.5))
		"speech":
			b.add_child(num.call("start", "start", 0, 30, 0))
			b.add_child(num.call("rate", "rate", 0.5, 1.8, 1))
		"reach":
			b.add_child(num.call("start", "start", 0, 30, 0))
			b.add_child(num.call("length", "piece_length", 0.2, 30, 1.5))
			b.add_child(num.call("fade", "fade", 0.05, 1.5, 0.4))
			for i in 3:
				b.add_child(Kit.slider(t(["place_x", "place_y", "place_z"][i]), [-90, 0, -60][i], [90, 220, 100][i], 0, func() -> float: return e.at[i] * 100.0, func(v: float) -> void:
					e.at[i] = v * 0.01
					_touch(), desk.commit, 0.5))
	b.add_child(Kit.button(t("delete"), desk.drop_piece))


func _hands(b: Control) -> void:
	var o := [["", t("from_motion")], ["grip", t("grip")]]
	for k: String in Hands.SHAPES:
		o.append([k, t("open_hand" if k == "open" else k)])
	for s: String in ["left", "right"]:
		b.add_child(Kit.choice(t("hand_" + s), o, func() -> Variant:
			var h: String = desk.motion.hands[s]
			return "grip" if h.begins_with("grip:") else h, func(v: Variant) -> void:
				desk.motion.hands[s] = "grip:0.02" if v == "grip" else v
				_touch()
				desk.commit()
				desk.show_page()))
		if String(desk.motion.hands[s]).begins_with("grip:"):
			b.add_child(Kit.slider(t("grip_radius"), 0.4, 6, 2, func() -> float: return String(desk.motion.hands[s]).substr(5).to_float() * 100.0, func(v: float) -> void:
				desk.motion.hands[s] = "grip:%.4f" % (v * 0.01)
				_touch(), desk.commit, 0.1))


func _life(b: Control) -> void:
	var l: Dictionary = desk.motion.life
	b.add_child(Kit.tick(t("blink"), func() -> bool: return l.blink, func(on: bool) -> void:
		l.blink = on
		_touch()))
	for a: Array in [["glance", 1.5, 0.6], ["breath", 1.5, 0.5], ["exertion", 1.0, 0.0]]:
		b.add_child(Kit.slider(t(a[0]), 0, a[1], a[2], func() -> float: return l[a[0]], func(v: float) -> void:
			l[a[0]] = v
			_touch(), desk.commit))
	b.add_child(Kit.tick(t("look_at"), func() -> bool: return l.look_at != null, func(on: bool) -> void:
		l.look_at = [0.0, 0.0] if on else null
		_touch()
		desk.show_page()))
	if l.look_at != null:
		for i in 2:
			b.add_child(Kit.slider(t(["look_x", "look_y"][i]), [-90, -50][i], [90, 50][i], 0, func() -> float: return l.look_at[i], func(v: float) -> void:
				l.look_at[i] = v
				_touch(), desk.commit, 0.5))
	for a: Array in [["lean", -10, 25, "lean"], ["stoop", -0.5, 1.5, "stoop"]]:
		b.add_child(Kit.slider(t(a[3]), a[1], a[2], 0, func() -> float: return desk.motion.style.get(a[0], 0.0), func(v: float) -> void:
			desk.motion.style[a[0]] = v
			_touch(), desk.commit))
	b.add_child(Kit.tick(t("in_place"), func() -> bool: return desk.motion.in_place, func(on: bool) -> void:
		desk.motion.in_place = on
		_touch()))


# --- joints ---

func pose(p: Control) -> void:
	p.add_child(Kit.label(t("keys_hint"), true, true))
	var o := []
	for n: String in Motion.bones():
		if not n.ends_with("Eye") and n != "Jaw":
			o.append([n, Words.bone(n)])
	p.add_child(Kit.choice(t("joint"), o, func() -> Variant: return bone, func(v: Variant) -> void:
		bone = v
		Kit.refresh(p)))
	for i in 3:
		p.add_child(Kit.slider(t(["bend_x", "bend_y", "bend_z"][i]), -120, 120, 0, func() -> float: return key_now()[i], func(v: float) -> void:
			var k := key_now()
			k[i] = v
			set_key(k), desk.commit, 0.5))
	p.add_child(Kit.row([Kit.button(t("drop_key"), func() -> void:
		if desk.motion.keys.has(bone):
			desk.motion.keys[bone] = desk.motion.keys[bone].filter(func(k: Array) -> bool: return absf(k[0] - desk.time) > 0.034)
			if desk.motion.keys[bone].is_empty():
				desk.motion.keys.erase(bone)
		_done(p)), Kit.button(t("drop_keys"), func() -> void:
			desk.motion.keys.erase(bone)
			_done(p))]))
	p.add_child(Kit.button(t("drop_all"), func() -> void:
		desk.motion.keys.clear()
		desk.motion.hips_keys.clear()
		_done(p)))
	p.add_child(Kit.fold(t("hips_place"), func(b: Control) -> void:
		for i in 3:
			b.add_child(Kit.slider(t(["hips_x", "hips_y", "hips_z"][i]), [-50, -80, -50][i], 50, 0, func() -> float: return Play._key(desk.motion.hips_keys, desk.time)[i] * 100.0, func(v: float) -> void:
				var k := Play._key(desk.motion.hips_keys, desk.time)
				k[i] = v * 0.01
				Play.put_key(desk.motion.hips_keys, desk.time, k)
				_touch(), desk.commit, 0.5)), true))
	p.add_child(Kit.fold(t("reach"), func(b: Control) -> void:
		b.add_child(Kit.choice(t("side_hand"), [["left", t("left_hand")], ["right", t("right_hand")]], func() -> Variant: return reach_side, func(v: Variant) -> void: reach_side = v))
		b.add_child(Kit.button(t("reach_add"), func() -> void:
			desk.motion.reach.append({side = reach_side, start = snappedf(desk.time, 0.01), length = 1.5, fade = 0.4, at = [0.22 if reach_side == "left" else -0.22, 1.15, 0.45]})
			desk.selected = ["reach", desk.motion.reach.size() - 1]
			_touch()
			desk.commit()
			desk.show_page()))
		piece(b), true))


func _done(p: Control) -> void:
	_touch()
	desk.commit()
	Kit.refresh(p)


func key_now() -> Vector3:
	return Play._key(desk.motion.keys.get(bone, []), desk.time)


func set_key(v: Vector3) -> void:
	Play.put_key(desk.motion.keys.get_or_add(bone, []), desk.time, v)
	desk.playing = false
	_touch()


# --- expression ---

func moods() -> Array:
	var o := []
	for k: String in Face.MOODS:
		o.append([k, t(k)])
	return o


func mimic(p: Control) -> void:
	p.add_child(Kit.fold(t("moods"), func(b: Control) -> void:
		var g := GridContainer.new()
		g.columns = 3
		for m: Array in moods():
			var q := Kit.button(m[1], func() -> void:
				desk.motion.moods.append({mood = m[0], start = snappedf(desk.time, 0.01), length = 2.5, strength = 1.0, fade = 0.4})
				desk.selected = ["moods", desk.motion.moods.size() - 1]
				_touch()
				desk.commit()
				desk.show_page())
			q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			q.clip_text = true
			q.tooltip_text = t("mood_add")
			g.add_child(q)
		b.add_child(g), true))
	p.add_child(Kit.fold(t("speech"), func(b: Control) -> void:
		var e := TextEdit.new()
		e.custom_minimum_size.y = 70
		e.placeholder_text = t("speech_text")
		e.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		b.add_child(e)
		var st := {lang = Words.lang}
		b.add_child(Kit.choice(t("language"), [["de", t("german")], ["en", t("english")]], func() -> Variant: return st.lang, func(v: Variant) -> void: st.lang = v))
		b.add_child(Kit.button(t("speech_add"), func() -> void:
			if e.text.strip_edges() == "":
				return
			desk.motion.speech.append({text = e.text.strip_edges(), start = snappedf(desk.time, 0.01), lang = st.lang, rate = 1.0})
			desk.selected = ["speech", desk.motion.speech.size() - 1]
			_touch()
			desk.commit()
			desk.show_page())), true))
	p.add_child(Kit.fold(t("piece"), piece, true))
	p.add_child(Kit.fold(t("single"), func(b: Control) -> void:
		var st := {both = true}
		b.add_child(Kit.tick(t("both"), func() -> bool: return st.both, func(on: bool) -> void: st.both = on))
		b.add_child(Kit.button(t("reset"), func() -> void:
			desk.recipe.expression.clear()
			desk.changed("face")
			desk.commit()
			Kit.refresh(b)))
		for n: String in BodyData.get_one().expressions:
			b.add_child(Kit.slider(Words.expression(n), 0, 1, 0, func() -> float: return desk.recipe.expression.get(n, 0.0), func(v: float) -> void:
				var l := [n]
				if st.both and n.right(2) in ["_L", "_R"]:
					l.append(n.left(-2) + ("_R" if n.ends_with("_L") else "_L"))
				for q: String in l:
					if v <= 0.0:
						desk.recipe.expression.erase(q)
					else:
						desk.recipe.expression[q] = v
				desk.changed("face")
				if l.size() > 1:
					Kit.refresh(b), desk.commit))))

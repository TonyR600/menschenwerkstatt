extends RefCounted
## Pages of the left side that shape the person.

const Words := preload("words.gd")
const Kit := preload("kit.gd")
const People := preload("res://core/people.gd")
const Look := preload("res://core/look.gd")
const Cloth := preload("res://core/cloth.gd")
const Hair := preload("res://core/hair.gd")
const BodyData := preload("res://core/body_data.gd")
const Shape := preload("res://core/shape.gd")

const FEATURE_GROUPS := {
	head = ["face_width", "face_length", "head_width", "head_depth", "forehead_height", "forehead_slope", "asymmetry"],
	eyes_shape = ["eye_spacing", "eye_width", "eye_opening", "eye_tilt", "eye_depth", "brow_ridge", "brow_height"],
	nose = ["nose_length", "nose_width", "nose_bridge", "nose_bridge_width", "nose_tip", "nose_upturn", "nose_hump"],
	mouth = ["mouth_width", "upper_lip", "lower_lip", "lip_forward", "philtrum", "mouth_corners"],
	chin = ["jaw_width", "chin_width", "chin_height", "chin_forward"],
	cheek = ["cheekbones", "cheek_fullness"],
	ears = ["ear_size", "ear_out"],
}

var desk: Node        ## main.gd: recipe, wish, changed(kind), commit()
var _pairs := {}


func _init(d: Node) -> void:
	desk = d


func t(k: String) -> String:
	return Words.t(k)


## Slider on a field of the recipe or of one of its parts ("skin.oil").
func field(text: String, path: String, lo: float, hi: float, start: float, kind := "shape", step := 0.01, scale := 1.0) -> Control:
	var g := func() -> float:
		var o: Variant = desk.recipe
		for k in path.split("."):
			o = o.get(k) if o is Object else o.get(k, start / scale)
		return float(o) * scale
	var s := func(v: float) -> void:
		var ks := path.split(".")
		if ks.size() == 1:
			desk.recipe.set(ks[0], v / scale)
		else:
			desk.recipe.get(ks[0])[ks[1]] = v / scale
		desk.changed(kind)
	return Kit.slider(text, lo, hi, start, g, s, desk.commit, step)


func table(text: String, dict: String, key: String, lo: float, hi: float) -> Control:
	return Kit.slider(text, lo, hi, 0.0,
		func() -> float: return desk.recipe.get(dict).get(key, 0.0),
		func(v: float) -> void:
			if absf(v) < 0.0005:
				desk.recipe.get(dict).erase(key)
			else:
				desk.recipe.get(dict)[key] = v
			desk.changed("shape"), desk.commit)


## Names of the detail sliders of a group, both directions as one.
func details(group: String) -> PackedStringArray:
	if _pairs.is_empty():
		for n: String in BodyData.get_one().head.targets:
			var g := n.get_slice("/", 0)
			if g in ["macro", "height", "proportions", "scan", "feature", "expr"] or (g == "breast" and not n.begins_with("breast/breast-")):
				continue
			var b := n
			for p: Array in Shape.PAIRS:
				for e: String in p:
					if n.ends_with(e) and BodyData.get_one().has_target(n.trim_suffix(e) + p[0]) and BodyData.get_one().has_target(n.trim_suffix(e) + p[1]):
						b = n.trim_suffix(e)
			if not _pairs.has(g):
				_pairs[g] = PackedStringArray()
			if not b in _pairs[g]:
				_pairs[g].append(b)
	return _pairs.get(group, PackedStringArray())


func detail_rows(box: Control, names: Array) -> void:
	for n: String in names:
		var one: bool = Shape.pair_of(n).size() == 1
		box.add_child(table(Words.detail(n), "details", n, 0.0 if one else -1.0, 1.0))
	box.add_child(Kit.button(t("reset_group"), func() -> void:
		for n: String in names:
			desk.recipe.details.erase(n)
		desk.changed("shape")
		desk.commit()
		Kit.refresh(box)))


func detail_group(page: Control, group: String, names := [], title := "") -> void:
	var l := Array(details(group)) if names.is_empty() else names
	page.add_child(Kit.fold(t(title if title != "" else group), func(b: Control) -> void: detail_rows(b, l)))


# --- pages ---

func person(p: Control) -> void:
	var n := LineEdit.new()
	n.text = desk.recipe.name
	n.placeholder_text = t("name")
	n.text_changed.connect(func(s: String) -> void: desk.recipe.name = s)
	n.focus_exited.connect(desk.commit)
	p.add_child(n)
	var go := Kit.button(t("random_person"), func() -> void: desk.roll("all"))
	go.custom_minimum_size.y = 40
	p.add_child(go)
	p.add_child(Kit.row([Kit.button(t("only_face"), func() -> void: desk.roll("face")), Kit.button(t("only_body"), func() -> void: desk.roll("body"))]))
	p.add_child(Kit.row([Kit.button(t("only_hair"), func() -> void: desk.roll("hair")), Kit.button(t("only_clothes"), func() -> void: desk.roll("clothes"))]))
	p.add_child(Kit.fold(t("wishes"), func(b: Control) -> void:
		var w: Dictionary = desk.wish
		b.add_child(Kit.choice(t("sex"), [[-1.0, t("any")], [0.0, t("woman")], [1.0, t("man")]], func() -> Variant: return w.get("sex", -1.0), func(v: Variant) -> void: w.sex = v))
		b.add_child(Kit.slider(t("age_from"), 6, 90, 19, func() -> float: return w.get("age_from", 19.0), func(v: float) -> void:
			w.age_from = v
			w.age_to = maxf(w.get("age_to", 68.0), v), Callable(), 1.0))
		b.add_child(Kit.slider(t("age_to"), 6, 90, 68, func() -> float: return w.get("age_to", 68.0), func(v: float) -> void:
			w.age_to = v
			w.age_from = minf(w.get("age_from", 19.0), v), Callable(), 1.0))
		var o := [["", t("any")]]
		for k: String in People.ORIGINS:
			o.append([k, People.ORIGINS[k][Words.lang]])
		b.add_child(Kit.choice(t("origin"), o, func() -> Variant: return w.get("origin", ""), func(v: Variant) -> void: w.origin = v))
		var f := []
		for k: String in People.OUTFITS:
			f.append([k, t(k)])
		b.add_child(Kit.choice(t("outfit"), f, func() -> Variant: return w.get("outfit", "casual"), func(v: Variant) -> void: w.outfit = v))
		b.add_child(Kit.slider(t("variety"), 0, 1.6, 1, func() -> float: return w.get("variety", 1.0), func(v: float) -> void: w.variety = v)), true))
	p.add_child(Kit.fold(t("basics"), basics, true))


func basics(b: Control) -> void:
	var sx := field(t("sex"), "sex", 0, 1, 0)
	sx.tooltip_text = t("sex_hint")
	b.add_child(sx)
	b.add_child(field(t("age"), "age", 5, 90, 28, "shape", 1.0))
	b.add_child(field(t("height"), "height", 110, 215, 0, "shape", 0.5, 100.0))
	b.add_child(field(t("weight"), "weight", 0, 1, 0.5))
	b.add_child(field(t("muscle"), "muscle", 0, 1, 0.5))
	b.add_child(field(t("proportions"), "proportions", 0, 1, 0.5))
	b.add_child(field(t("african"), "african", 0, 1, 0))
	b.add_child(field(t("asian"), "asian", 0, 1, 0))


func body(p: Control) -> void:
	p.add_child(Kit.fold(t("basics"), func(b: Control) -> void:
		basics(b)
		b.add_child(field(t("bust"), "bust", 0, 1, 0.5))
		b.add_child(field(t("firmness"), "firmness", 0, 1, 0.5)), true))
	detail_group(p, "bodyshapes")
	detail_group(p, "measure")
	detail_group(p, "torso")
	detail_group(p, "hip", Array(details("hip")) + Array(details("pelvis")))
	detail_group(p, "stomach")
	detail_group(p, "buttocks")
	detail_group(p, "breast")
	detail_group(p, "neck")
	var a := {arms = [], hands = [], legs = [], feet = []}
	for n in details("armslegs"):
		a["hands" if "/hand" in n else ("feet" if "/foot" in n else ("arms" if "arm" in n.get_slice("/", 1) else "legs"))].append(n)
	for g: String in a:
		detail_group(p, g, a[g])


func face(p: Control) -> void:
	p.add_child(Kit.row([Kit.button(t("only_face"), func() -> void: desk.roll("face")), Kit.button(t("reset"), func() -> void:
		desk.recipe.features.clear()
		desk.recipe.scan.clear()
		for n: String in desk.recipe.details.keys():
			if n.get_slice("/", 0) in ["head", "forehead", "eyebrows", "eyes", "nose", "mouth", "chin", "cheek", "ears", "asym"]:
				desk.recipe.details.erase(n)
		desk.changed("shape")
		desk.commit()
		Kit.refresh(p))]))
	var fine := {head = ["head", "forehead"], eyes_shape = ["eyes", "eyebrows"], nose = ["nose"], mouth = ["mouth"], chin = ["chin"], cheek = ["cheek"], ears = ["ears"]}
	for g: String in FEATURE_GROUPS:
		p.add_child(Kit.fold(t(g), func(b: Control) -> void:
			for n: String in FEATURE_GROUPS[g]:
				b.add_child(table(Words.feature(n), "features", n, -3, 3))
			var l := []
			for q: String in fine[g]:
				l.append_array(Array(details(q)))
			b.add_child(Kit.fold(("Feinheiten: " if Words.lang == "de" else "Details: ") + t(g), func(c: Control) -> void: detail_rows(c, l))), g == "head"))
	detail_group(p, "asym")
	p.add_child(Kit.fold(t("scan"), func(b: Control) -> void:
		b.add_child(Kit.label(t("scan_hint"), true, true))
		b.add_child(Kit.button(t("new_scan"), func() -> void:
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			desk.recipe.scan.resize(100)
			for i in 100:
				desk.recipe.scan[i] = snappedf(clampf(rng.randfn(0, 0.65), -2, 2), 0.001)
			desk.changed("shape")
			desk.commit()
			Kit.refresh(b)))
		_scan(b, 0, 16)
		var more := Kit.button(t("more_scan"), func() -> void: pass)
		more.pressed.connect(func() -> void:
			more.queue_free()
			_scan(b, 16, 100))
		b.add_child(more)))


func _scan(b: Control, from: int, to: int) -> void:
	for i in range(from, to):
		b.add_child(Kit.slider(("Form %d" if Words.lang == "de" else "Shape %d") % (i + 1), -3, 3, 0,
			func() -> float: return desk.recipe.scan[i] if i < desk.recipe.scan.size() else 0.0,
			func(v: float) -> void:
				if desk.recipe.scan.size() < 100:
					desk.recipe.scan.resize(100)
				desk.recipe.scan[i] = v
				desk.changed("shape"), desk.commit))


func skin(p: Control) -> void:
	for a: Array in [["melanin", 0, 1, 0.25], ["blood", 0, 1, 0.5], ["yellow", -1, 1, 0.0], ["oil", 0, 1, 0.5], ["pores", 0, 1, 0.6], ["freckles", 0, 1, 0.0], ["spots", 0, 1, 0.3], ["stubble", 0, 1, 0.0], ["lips", 0, 1, 0.5], ["lip_tint", 0, 1, 0.0]]:
		p.add_child(field(t(a[0]), "skin." + a[0], a[1], a[2], a[3], "look"))
	p.add_child(Kit.tick(t("wrinkles") + " " + t("by_age"), func() -> bool: return desk.recipe.skin.wrinkles < 0.0, func(on: bool) -> void:
		desk.recipe.skin.wrinkles = -1.0 if on else clampf((desk.recipe.age - 24.0) / 50.0, 0.0, 1.0)
		desk.changed("look")
		desk.commit()
		Kit.refresh(p)))
	p.add_child(Kit.slider(t("wrinkles"), 0, 1.3, 0, func() -> float:
		var w: float = desk.recipe.skin.wrinkles
		return w if w >= 0.0 else clampf((desk.recipe.age - 24.0) / 50.0, 0.0, 1.0),
		func(v: float) -> void:
			desk.recipe.skin.wrinkles = v
			desk.changed("look"), desk.commit))
	p.add_child(field(t("dirt"), "skin.dirt", 0, 1, 0, "look"))
	p.add_child(field(t("sweat"), "skin.sweat", 0, 1, 0, "look"))


func eyes(p: Control) -> void:
	var o := []
	for k: String in Look.EYES:
		o.append([k, t(k)])
	if String(desk.recipe.eyes.color).is_valid_html_color():
		o.append([desk.recipe.eyes.color, t("from_picture")])
	p.add_child(Kit.choice(t("color"), o, func() -> Variant: return desk.recipe.eyes.color, func(v: Variant) -> void:
		desk.recipe.eyes.color = v
		desk.changed("look")
		desk.commit()))
	p.add_child(field(t("eye_size"), "eyes.size", 0.94, 1.06, 1.0, "shape", 0.002))
	p.add_child(field(t("red"), "eyes.red", 0, 1, 0.15, "look"))
	p.add_child(field(t("wet"), "eyes.wet", 0, 1.5, 1.0, "look"))
	for i in 3:
		p.add_child(Kit.slider(t("iris") % (i + 1), -1.5, 1.5, 0, func() -> float: return desk.recipe.eyes.iris[i], func(v: float) -> void:
			desk.recipe.eyes.iris[i] = v
			desk.changed("shape"), desk.commit))
	p.add_child(field(t("lashes"), "hair.lashes", 0, 1, 0.6, "look"))


func hair(p: Control) -> void:
	var o := [["bald", t("bald")]]
	for s in Hair.styles():
		o.append([s, t(s)])
	if desk.recipe.photo.has("hair"):
		o.push_front(["photo", t("from_picture")])
	p.add_child(Kit.choice(t("style"), o, func() -> Variant: return desk.recipe.hair.style, func(v: Variant) -> void:
		desk.recipe.hair.style = v
		desk.changed("shape")
		desk.commit()))
	var c := []
	for k: String in Look.HAIR:
		c.append([k, t("red_hair" if k == "red" else k)])
	if String(desk.recipe.hair.color).is_valid_html_color():
		c.append([desk.recipe.hair.color, t("from_picture")])
	p.add_child(Kit.choice(t("color"), c, func() -> Variant: return desk.recipe.hair.color, func(v: Variant) -> void:
		desk.recipe.hair.color = v
		desk.changed("look")
		desk.commit()))
	p.add_child(field(t("length"), "hair.length", 0.2, 1, 1.0))
	p.add_child(field(t("density"), "hair.density", 0.3, 1, 1.0))
	p.add_child(field(t("corners"), "hair.corners", 0, 0.25, 0.15))
	p.add_child(field(t("thin"), "hair.thin", 0, 1, 0.0))
	p.add_child(Kit.slider(t("grey_share"), 0, 1, 0, func() -> float: return Look.grey_share(desk.recipe), func(v: float) -> void:
		desk.recipe.hair.grey = v
		desk.changed("look"), desk.commit))
	p.add_child(field(t("brows"), "hair.brows", 0, 1, 0.6))
	p.add_child(Kit.choice(t("brow_shape"), [["straight", t("straight")], ["soft", t("soft")], ["arched", t("arched")]], func() -> Variant: return desk.recipe.hair.brow_shape, func(v: Variant) -> void:
		desk.recipe.hair.brow_shape = v
		desk.changed("shape")
		desk.commit()))
	p.add_child(Kit.choice(t("beard"), [["", t("none")], ["moustache", t("moustache")], ["goatee", t("goatee")], ["chin", t("chin")], ["sides", t("sides")], ["full", t("full")]], func() -> Variant: return desk.recipe.hair.beard, func(v: Variant) -> void:
		desk.recipe.hair.beard = v
		desk.changed("shape")
		desk.commit()))
	p.add_child(field(t("beard_length"), "hair.beard_length", 0.05, 1, 0.3))
	p.add_child(field(t("stubble"), "skin.stubble", 0, 1, 0.0, "look"))


func _worn(n: String) -> Dictionary:
	for i in desk.recipe.outfit.size():
		var e: Variant = desk.recipe.outfit[i]
		if e is String and e == n:
			e = {item = n}
			desk.recipe.outfit[i] = e
		if e is Dictionary and e.item == n:
			return e
	return {}


func clothes(p: Control) -> void:
	p.add_child(Kit.button(t("only_clothes"), func() -> void: desk.roll("clothes")))
	for n: String in ["tanktop", "tshirt", "longsleeve", "shirt", "sweater", "vest", "blouson", "jacket", "shorts", "jeans", "chinos", "trousers", "gloves", "shoes", "boots"]:
		var box := VBoxContainer.new()
		var more := MarginContainer.new()
		more.add_theme_constant_override("margin_left", 22)
		var show := func() -> void:
			Kit.clear(more)
			var on := not _worn(n).is_empty()
			more.visible = on
			if on:
				var v := VBoxContainer.new()
				_garment(v, n)
				more.add_child(v)
		box.add_child(Kit.tick(t(n), func() -> bool: return not _worn(n).is_empty(), func(on: bool) -> void:
			if on:
				for q: String in {shorts = Cloth.LEGS, jeans = Cloth.LEGS, trousers = Cloth.LEGS, chinos = Cloth.LEGS, jacket = ["blouson", "vest"], blouson = ["jacket", "vest"], vest = ["jacket", "blouson"], shoes = ["boots"], boots = ["shoes"], tshirt = ["tanktop", "longsleeve"], longsleeve = ["tshirt", "tanktop"], tanktop = ["tshirt", "longsleeve"]}.get(n, []):
					_take_off(q)
				desk.recipe.outfit.append({item = n, color = Cloth.WARDROBE[n].color, wear = 0.3})
			else:
				_take_off(n)
			desk.changed("shape")
			desk.commit()
			desk.show_page("clothes")))
		box.add_child(more)
		show.call()
		p.add_child(box)


func _take_off(n: String) -> void:
	desk.recipe.outfit = desk.recipe.outfit.filter(func(e: Variant) -> bool: return (e if e is String else e.item) != n)


func _garment(b: Control, n: String) -> void:
	var base: Dictionary = Cloth.WARDROBE[n]
	var g := func(k: String, d: Variant) -> Callable: return func() -> Variant: return _worn(n).get(k, base.get(k, d))
	var s := func(k: String) -> Callable: return func(v: Variant) -> void:
		_worn(n)[k] = v
		desk.changed("shape")
	var quick: Array = People.COLORS[{shorts = "bottoms", trousers = "bottoms", chinos = "bottoms", jeans = "denim", jacket = "jackets", blouson = "jackets", vest = "jackets", shirt = "shirts", shoes = "leather", boots = "leather", gloves = "leather"}.get(n, "tops")]
	b.add_child(Kit.tint(t("color"), g.call("color", "ffffff"), s.call("color"), desk.commit, quick))
	if not base.get("own_color", false):
		if n != "gloves":
			var o := []
			for k: String in ["", "stripes", "check", "camo", "digital"]:
				o.append([k, t("plain" if k == "" else k)])
			b.add_child(Kit.choice(t("pattern"), o, g.call("pattern", ""), func(v: Variant) -> void:
				_worn(n).pattern = v
				desk.changed("shape")
				desk.commit()))
		b.add_child(Kit.tint(t("color2"), g.call("color2", "ffffff"), s.call("color2"), desk.commit, quick.slice(0, 6)))
		if _worn(n).get("pattern", "") in ["camo", "digital"]:
			b.add_child(Kit.tint(t("color3"), g.call("color3", "2e2a22"), s.call("color3"), desk.commit, quick.slice(0, 6)))
	b.add_child(Kit.slider(t("wear"), 0, 1, 0.3, g.call("wear", 0.3), s.call("wear"), desk.commit))
	b.add_child(Kit.slider(t("dirt"), 0, 1, 0.0, g.call("dirt", 0.0), s.call("dirt"), desk.commit))
	b.add_child(Kit.slider(t("wetness"), 0, 1, 0.0, g.call("wet", 0.0), s.call("wet"), desk.commit))
	if n in ["tshirt", "longsleeve", "tanktop"]:
		b.add_child(Kit.tick(t("tucked"), g.call("tucked", false), func(on: bool) -> void:
			_worn(n).tucked = on
			desk.changed("shape")
			desk.commit()))

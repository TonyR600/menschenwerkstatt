extends RefCounted
## Page "From pictures": choose pictures, look at the faces found, make the head.

const Words := preload("words.gd")
const Kit := preload("kit.gd")
const Photo := preload("res://core/photo.gd")
const Hair := preload("res://core/hair.gd")
const KINDS := ["png", "jpg", "jpeg", "webp"]
const PROMPT := {
	de = "Erstelle ein fotorealistisches Porträtfoto einer frei erfundenen Person, die keiner echten Person ähnelt: [Mann, 35 Jahre, mitteleuropäisch, kurze braune Haare, Dreitagebart]. Genau von vorn, Kamera auf Augenhöhe, Blick in die Kamera. Neutraler Gesichtsausdruck, Mund geschlossen, Augen normal offen. Ganzer Kopf mit Hals im Bild, etwas Rand über dem Kopf. Stirn und beide Ohren frei, keine Brille, kein Schmuck, kein Make-up. Aufnahme wie mit 100-mm-Objektiv aus 2 Metern, keine Verzerrung, alles scharf von der Nase bis zu den Ohren. Sehr weiches, gleichmäßiges Licht von allen Seiten, keine Schatten, keine Glanzstellen. Einfarbiger mittelgrauer Hintergrund. Echte, unbearbeitete Haut: Poren, feine Fältchen, kleine Unregelmäßigkeiten, leicht ungleiche Gesichtshälften. Hochformat, höchste Auflösung.",
	en = "Create a photorealistic portrait photo of an entirely invented person who resembles no real person: [man, 35 years old, Central European, short brown hair, three-day stubble]. Exactly from the front, camera at eye level, looking into the camera. Neutral expression, mouth closed, eyes normally open. Whole head and neck in the picture, some space above the head. Forehead and both ears uncovered, no glasses, no jewellery, no make-up. Taken as with a 100 mm lens from 2 metres, no distortion, everything sharp from the nose to the ears. Very soft, even light from all sides, no shadows, no shiny spots. Plain medium grey background. Real, unretouched skin: pores, fine lines, small irregularities, slightly uneven halves of the face. Portrait format, highest resolution.",
}
const TURNS := {
	de = ["Dieselbe Person, gleiches Licht, gleicher Ausdruck, gleiche Größe im Bild: ", ["Kopf 45 Grad nach links gedreht, Blick in Blickrichtung des Kopfes.", "Kopf 45 Grad nach rechts gedreht, Blick in Blickrichtung des Kopfes.", "genaues Profil nach links, 90 Grad.", "genaues Profil nach rechts, 90 Grad."]],
	en = ["The same person, same light, same expression, same size in the picture: ", ["head turned 45 degrees to the left, eyes looking where the head points.", "head turned 45 degrees to the right, eyes looking where the head points.", "exact profile to the left, 90 degrees.", "exact profile to the right, 90 degrees."]],
}

var desk: Node        ## main.gd
var faces := []       ## what photo.gd found: {image, points, from, ...}
var bad := []         ## [file, reason]
var busy := false


func _init(d: Node) -> void:
	desk = d


func t(k: String) -> String:
	return Words.t(k)


func photo(p: Control) -> void:
	p.add_child(Kit.label(t("photo_hint"), true, true))
	var pick := Kit.button(t("photo_pick"), func() -> void: desk.ask_files(KINDS.map(func(k: String) -> String: return "*." + k), add))
	pick.custom_minimum_size.y = 38
	p.add_child(pick)
	if not faces.is_empty():
		var g := HFlowContainer.new()
		g.add_theme_constant_override("h_separation", 6)
		for f: Dictionary in faces:
			g.add_child(_tile(f))
		p.add_child(g)
		p.add_child(Kit.label(t("photo_drop"), true, true))
	for b: Array in bad:
		p.add_child(Kit.label("%s: %s" % [String(b[0]).get_file(), t("photo_" + String(b[1]).replace(" ", "_"))], false, true))
	var r: RefCounted = desk.recipe
	p.add_child(Kit.choice(t("sex"), [[0.0, t("woman")], [1.0, t("man")]], func() -> Variant: return roundf(r.sex), func(v: Variant) -> void:
		r.sex = v
		desk.changed("shape")
		desk.commit()))
	p.add_child(desk.person_pages.field(t("age"), "age", 5, 90, 28, "shape", 1.0))
	var o := [["bald", t("bald")]]
	for s in Hair.styles():
		o.append([s, t(s)])
	if r.photo.has("hair"):
		o.push_front(["photo", t("from_picture")])
	p.add_child(Kit.choice(t("style"), o, func() -> Variant: return r.hair.style, func(v: Variant) -> void:
		r.hair.style = v
		desk.changed("shape")
		desk.commit()))
	var go := Kit.button(t("photo_make"), make)
	go.custom_minimum_size.y = 40
	go.disabled = faces.is_empty()
	p.add_child(go)
	if r.photo.has("skin"):
		p.add_child(Kit.button(t("photo_off"), func() -> void:
			Photo.clear(r)
			desk.changed("shape")
			desk.commit()
			desk.show_page()))
	p.add_child(Kit.fold(t("photo_chat"), func(b: Control) -> void:
		b.add_child(Kit.label(t("photo_chat_hint"), true, true))
		b.add_child(Kit.button(t("photo_copy_1"), func() -> void: _copy(PROMPT[Words.lang])))
		var turns: Array = TURNS[Words.lang]
		for i in 4:
			b.add_child(Kit.button(t("photo_copy_%d" % (i + 2)), func() -> void: _copy(turns[0] + turns[1][i]))), true))
	p.add_child(Kit.label(t("photo_who"), true, true))


func _copy(s: String) -> void:
	DisplayServer.clipboard_set(s)
	desk.say(t("copied"))


## One face found; a click takes it out.
func _tile(f: Dictionary) -> Control:
	if not f.has("small"):
		var im: Image = f.image.duplicate()
		var s := mini(im.get_width(), im.get_height())
		im = im.get_region(Rect2i((im.get_width() - s) / 2, (im.get_height() - s) / 2, s, s))
		im.resize(104, 104, Image.INTERPOLATE_LANCZOS)
		f.small = ImageTexture.create_from_image(im)
	var b := TextureButton.new()
	b.texture_normal = f.small
	b.tooltip_text = "%s\n%s" % [String(f.from).get_file(), t("photo_remove")]
	b.pressed.connect(func() -> void:
		faces.erase(f)
		desk.show_page())
	return b


func add(files: Array) -> void:
	if busy or files.is_empty():
		return
	busy = true
	var th := Thread.new()
	th.start(Photo.look.bind(files))
	while th.is_alive():
		desk.wait(t("photo_looking"))
		await desk.get_tree().process_frame
	var o: Dictionary = th.wait_to_finish()
	faces.append_array(o.faces)
	bad = o.bad
	busy = false
	desk.wait("")
	desk.show_page("photo")


func make() -> void:
	if busy or faces.is_empty():
		return
	busy = true
	desk.wait(t("photo_working"))
	await desk.get_tree().process_frame
	await desk.get_tree().process_frame
	var o: Dictionary = await Photo.make(desk, desk.recipe, faces)
	busy = false
	desk.wait("")
	if o.has("error"):
		desk.say(t("photo_" + String(o.error).replace(" ", "_")))
		return
	desk.take(o.recipe)
	desk.preview.view("face")
	desk.show_page("photo")
	desk.say(t("photo_doubt") if o.doubt else t("photo_done") % o.views.size())

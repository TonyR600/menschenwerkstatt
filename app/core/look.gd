extends RefCounted
## Colours and materials of a person.

const TEX := "res://addons/menschen/tex/"
const SH := "res://addons/menschen/shaders/"

## Measured skin tones from very pale to very dark (sRGB).
const SKIN := ["edc7b4", "deb196", "cb9a7a", "ab7a58", "7d5239", "553626", "38241b"]
const HAIR := {black = "0d0b0a", darkbrown = "241810", brown = "3b271a", lightbrown = "5f432c", darkblond = "7d5f3f", blond = "b08c5c", lightblond = "cfb283", red = "73301a", auburn = "4a2015", grey = "8a8783", white = "cfccc7"}
## iris: outer colour, inner colour
const EYES := {brown = ["6a4024", "7a4c26"], darkbrown = ["472a1a", "553420"], hazel = ["5d5330", "7a4f22"], green = ["4a5538", "6a5530"], blue = ["455f73", "6b7469"], lightblue = ["5c7788", "7f877e"], grey = ["586269", "6c6e66"], amber = ["8a5a22", "9c6a28"]}

static var _tex := {}


static func tex(n: String) -> Texture2D:
	if not _tex.has(n):
		_tex[n] = load(TEX + n + ".png")
	return _tex[n]


static func col(h: String) -> Color:
	return Color.html(h)


static func lin3(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b)


static func skin_color(s: Dictionary) -> Vector3:
	var x := clampf(s.melanin, 0.0, 1.0) * (SKIN.size() - 1)
	var i := mini(int(x), SKIN.size() - 2)
	var c := lin3(col(SKIN[i])).lerp(lin3(col(SKIN[i + 1])), x - i)
	var y: float = s.yellow
	c *= Vector3(0.93, 0.79, 0.72).lerp(Vector3.ONE, smoothstep(0.0, 0.42, s.melanin))      # light skin is warm, not white
	var m: Array = s.get("shift", [1.0, 1.0, 1.0])      # taken from a picture
	return c * Vector3(1.0 + 0.015 * y, 1.0, 1.0 - 0.10 * y) * Vector3(m[0], m[1], m[2])


static func hair_color(h: Dictionary, key := "color") -> Vector3:
	var c: String = h.get(key, "")
	if c == "":
		c = h.color
	return lin3(col(HAIR.get(c, c if c.is_valid_html_color() else "3b271a")))


static func grey_share(r: RefCounted) -> float:
	return r.hair.grey if r.hair.grey >= 0.0 else pow(clampf((r.age - 34.0) / 46.0, 0.0, 1.0), 1.5) * 0.92


static func shader(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SH + n + ".gdshader")
	return m


static func materials() -> Dictionary:
	var o := {}
	for n: String in ["head", "body"]:
		var m := shader("skin")
		m.set_shader_parameter("tone", tex(n + "_tone"))
		m.set_shader_parameter("detail", tex(n + "_detail"))
		m.set_shader_parameter("region", tex(n + "_region"))
		m.set_shader_parameter("wrinkle_a", tex("head_wrinkle_a"))
		m.set_shader_parameter("wrinkle_b", tex("head_wrinkle_b"))
		m.set_shader_parameter("is_head", n == "head")
		o[n] = m
	o.eye = shader("eye")
	o.eye.set_shader_parameter("iris_map", tex("eye_iris"))
	o.eye.set_shader_parameter("white_map", tex("eye_white"))
	o.mouth = shader("mouth")
	o.teeth = shader("mouth")
	o.teeth.set_shader_parameter("teeth", true)
	o.tear = shader("tear")
	o.eyeshade = shader("eyeshade")
	o.lash = shader("lash")
	o.lash.set_shader_parameter("map", tex("lash"))
	o.hair = shader("hair_strand")
	o.brow = shader("hair_strand")
	o.brow.set_shader_parameter("fades", true)
	o.beard = shader("hair_strand")
	return o


## Wrinkles that come with age: forehead, frown, eyes, mouth.
static func age_wrinkles(r: RefCounted) -> Vector4:
	var a: float = r.skin.wrinkles
	if a < 0.0:
		a = clampf((r.age - 24.0) / 50.0, 0.0, 1.0)
	return Vector4(0.9, 0.75, 1.0, 1.0) * a


static var _photo := {}      ## the last skin maps that were unpacked


## Skin map of a head made from pictures, or nothing.
static func photo(r: RefCounted) -> Texture2D:
	var t: String = r.photo.get("skin", "")
	if t == "":
		return null
	var k := t.hash()
	if not _photo.has(k):
		var im := Image.new()
		if im.load_webp_from_buffer(Marshalls.base64_to_raw(t)) != OK:
			return null
		im.generate_mipmaps()
		if _photo.size() > 5:
			_photo.erase(_photo.keys()[0])
		_photo[k] = ImageTexture.create_from_image(im)
	return _photo[k]


static func apply(m: Dictionary, r: RefCounted) -> void:
	var s: Dictionary = r.skin
	var c := skin_color(s)
	var dark := clampf(s.melanin * 1.25 - 0.2, 0.0, 1.0)
	var lip := Vector3(c.x * 0.86, c.y * 0.52, c.z * 0.58).lerp(Vector3(c.x * 0.80, c.y * 0.66, c.z * 0.78), dark)
	lip = lip.lerp(Vector3(lip.x, lip.y * 0.55, lip.z * 0.6), s.lips - 0.5) if s.lips >= 0.5 else lip.lerp(c * 0.92, 0.5 - s.lips)
	lip = lip.lerp(c, 0.22)      # no hard border to the skin
	if s.lip_tint > 0.0:
		lip = lip.lerp(Vector3(0.36, 0.035, 0.045), s.lip_tint)
	for n: String in ["head", "body"]:
		var q: ShaderMaterial = m[n]
		q.set_shader_parameter("skin_color", c)
		q.set_shader_parameter("lip_color", lip)
		q.set_shader_parameter("hair_color", hair_color(r.hair).lerp(Vector3(0.35, 0.34, 0.33), grey_share(r)))
		q.set_shader_parameter("dark_skin", dark)
		q.set_shader_parameter("brows", r.hair.brows)
		var bc := hair_color(r.hair, "brow_color")
		q.set_shader_parameter("brow_color", (bc * 0.8 if r.hair.brow_color == "" and bc.x > 0.1 else bc).lerp(Vector3(0.3, 0.29, 0.28), grey_share(r) * 0.6))
		q.set_shader_parameter("blood", (s.blood - 0.5) * 0.7 * (1.0 - dark * 0.6))
		q.set_shader_parameter("pores", s.pores * lerpf(1.25, 2.0, clampf((r.age - 20.0) / 50.0, 0.0, 1.0)) * lerpf(0.85, 1.1, r.sex) * (0.45 if r.age < 14.0 else 1.0))
		q.set_shader_parameter("oil", s.oil)
		q.set_shader_parameter("freckles", s.freckles)
		q.set_shader_parameter("tone_strength", (0.45 if n == "head" else 0.7) if r.photo.has("skin") else 1.0)
		q.set_shader_parameter("spots", s.spots * clampf(r.age / 45.0, 0.3, 1.6))
		q.set_shader_parameter("stubble", maxf(s.stubble, {"full": 0.85, "goatee": 0.25, "moustache": 0.12, "chin": 0.2, "sides": 0.2}.get(r.hair.beard, 0.0)))
		q.set_shader_parameter("scalp_hair", {"bald": 0.0, "buzz": 0.9, "shaved": 0.75}.get(r.hair.style, 0.97) * lerpf(0.88, 1.0, r.hair.density))
		q.set_shader_parameter("dirt", s.dirt)
		q.set_shader_parameter("sweat", s.sweat)
		q.set_shader_parameter("age_wrinkle", age_wrinkles(r))
		q.set_shader_parameter("lash_line", clampf(r.hair.lashes * lerpf(0.95, 0.6, r.sex), 0.0, 1.0))
		q.set_shader_parameter("sss", lerpf(0.42, 0.22, dark))
	var ph := photo(r)
	m.head.set_shader_parameter("photo", ph)
	m.head.set_shader_parameter("photo_on", 1.0 if ph else 0.0)
	if ph:      # the sliders for skin colour keep working
		var was: Array = r.photo.get("tone", [c.x, c.y, c.z])
		m.head.set_shader_parameter("photo_gain", Vector3(c.x / was[0], c.y / was[1], c.z / was[2]))
	var e: Array = EYES.get(r.eyes.color, [r.eyes.color, r.eyes.color] if r.eyes.color.is_valid_html_color() else EYES.brown)
	m.eye.set_shader_parameter("iris_color", lin3(col(e[0])))
	m.eye.set_shader_parameter("inner_color", lin3(col(e[1])))
	m.eye.set_shader_parameter("red", r.eyes.red)
	m.eye.set_shader_parameter("wet", r.eyes.wet)
	m.eye.set_shader_parameter("yellow", clampf((r.age - 20.0) / 70.0, 0.0, 1.0) * 0.5 + dark * 0.35)
	var hc := hair_color(r.hair)
	var g := grey_share(r)
	for n: String in ["hair", "brow", "beard"]:
		var q: ShaderMaterial = m[n]
		var c0 := hair_color(r.hair, "color" if n == "hair" else "brow_color")
		if n != "hair" and r.hair.brow_color == "":
			c0 = c0 * 0.75 if hc.x > 0.1 else c0
		if n == "brow":      # fine hairs let the skin shine through
			c0 = c0.lerp(c * 0.45, 0.22)
		q.set_shader_parameter("color", c0 * 0.85)
		q.set_shader_parameter("tip_color", c0 * 1.2)
		q.set_shader_parameter("grey", g if n != "brow" else g * 0.6)
		q.set_shader_parameter("dirt", s.dirt)
		q.set_shader_parameter("shine", (0.55 if r.hair.style in ["buzz", "crop", "side", "back", "ponytail", "photo"] else 0.85) if n == "hair" else 0.5)
		q.set_shader_parameter("own_light", 1.0 if n == "hair" and r.hair.style == "photo" else 0.0)
		q.set_shader_parameter("rough", 0.42 if r.hair.style in ["afro", "short_afro", "curls"] else 0.3)
		q.set_shader_parameter("ao_floor", 0.25 if n == "hair" else 0.8)
	m.lash.set_shader_parameter("strength", clampf(r.hair.lashes * 1.6, 0.0, 1.6))
	m.lash.set_shader_parameter("color", Vector3(0.012, 0.009, 0.008).lerp(hc * 0.4, 0.4 * (1.0 - r.sex * 0.3)))
	var gum := Vector3(0.40, 0.125, 0.11).lerp(Vector3(0.20, 0.075, 0.07), dark)
	m.mouth.set_shader_parameter("tint", gum)
	m.teeth.set_shader_parameter("tooth_color", Vector3(0.66, 0.60, 0.485).lerp(Vector3(0.56, 0.455, 0.30), clampf((r.age - 20.0) / 60.0, 0.0, 1.0)))

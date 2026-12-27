extends RefCounted
## Draws believable people by chance. The same seed always gives the same person.
## Shape: scan statistics for the overall face, shifts by origin measured in face surveys, one or two features that stand
## out, a small asymmetry that everybody has. A new face that looks too much like an earlier one is drawn again.

const Recipe := preload("recipe.gd")
const Data := preload("body_data.gd")

## mean stature men, women (m); body mix; skin (melanin mean, spread, yellow); hair and eye colours; shifts of features in SD.
const ORIGINS := {
	"north_europe": {tall = [1.805, 1.67], mix = [0.0, 0.0], skin = [0.15, 0.05, 0.0], hair = {blond = 3, darkblond = 4, lightbrown = 4, brown = 3, red = 0.7, darkbrown = 1, lightblond = 1}, eyes = {blue = 5, grey = 2, green = 2, lightblue = 2, hazel = 1, brown = 1.5}, shift = {}, curl = 0.05, de = "Nordeuropa", en = "Northern Europe"},
	"south_europe": {tall = [1.765, 1.63], mix = [0.0, 0.0], skin = [0.25, 0.07, 0.2], hair = {brown = 3, darkbrown = 6, black = 3, lightbrown = 1}, eyes = {brown = 6, darkbrown = 3, hazel = 2, green = 1}, shift = {nose_length = 0.3, nose_hump = 0.35, brow_ridge = 0.1}, curl = 0.15, de = "Südeuropa", en = "Southern Europe"},
	"middle_east": {tall = [1.745, 1.60], mix = [0.05, 0.05], skin = [0.36, 0.08, 0.35], hair = {black = 5, darkbrown = 5}, eyes = {brown = 5, darkbrown = 5, hazel = 1}, shift = {nose_length = 0.5, nose_hump = 0.6, nose_width = 0.2, eye_depth = -0.2}, curl = 0.25, de = "Naher Osten", en = "Middle East"},
	"south_asia": {tall = [1.68, 1.545], mix = [0.1, 0.25], skin = [0.55, 0.1, 0.4], hair = {black = 8, darkbrown = 2}, eyes = {darkbrown = 7, brown = 3}, shift = {nose_width = 0.4, lower_lip = 0.4, eye_opening = 0.3}, curl = 0.1, de = "Südasien", en = "South Asia"},
	"east_asia": {tall = [1.73, 1.605], mix = [0.0, 1.0], skin = [0.24, 0.07, 0.5], hair = {black = 9, darkbrown = 1.5}, eyes = {darkbrown = 8, brown = 2}, shift = {face_width = 0.7, nose_bridge = -1.1, nose_length = -0.2, eye_depth = 0.8, eye_opening = -0.7, eye_tilt = 0.5, brow_ridge = -0.8, cheekbones = 0.5}, curl = 0.0, de = "Ostasien", en = "East Asia"},
	"west_africa": {tall = [1.735, 1.62], mix = [1.0, 0.0], skin = [0.84, 0.08, 0.1], hair = {black = 1}, eyes = {darkbrown = 8, brown = 1}, shift = {nose_width = 0.9, nose_bridge = -0.5, nose_length = -0.2, upper_lip = 0.3, lower_lip = 0.3, lip_forward = 0.3, chin_forward = 0.0}, curl = 1.0, de = "Westafrika", en = "West Africa"},
	"east_africa": {tall = [1.71, 1.59], mix = [0.8, 0.0], skin = [0.76, 0.1, 0.2], hair = {black = 1}, eyes = {darkbrown = 8, brown = 2}, shift = {nose_width = 0.6, upper_lip = 0.6, lower_lip = 0.7, face_length = 0.4, face_width = -0.3}, curl = 1.0, de = "Ostafrika", en = "East Africa"},
	"latin_america": {tall = [1.715, 1.585], mix = [0.15, 0.3], skin = [0.38, 0.13, 0.4], hair = {black = 5, darkbrown = 5, brown = 1}, eyes = {brown = 5, darkbrown = 5, hazel = 0.7}, shift = {nose_width = 0.5, face_width = 0.4, upper_lip = 0.3, lower_lip = 0.3, cheekbones = 0.3}, curl = 0.2, de = "Lateinamerika", en = "Latin America"},
}
const STYLES := {
	male = {"crop": 5, "side": 4, "back": 2.5, "messy": 2.5, "buzz": 3, "curls": 0.8, "long": 0.35, "tied": 0.3},
	female = {"long": 3.5, "bob": 2.5, "tied": 4, "bun": 2.5, "messy": 0.8, "curls": 1.2, "crop": 0.5, "back": 0.5},
	male_curly = {"short_afro": 4, "buzz": 5, "afro": 1.2, "curls": 1.5},
	female_curly = {"afro": 2.5, "short_afro": 2.5, "curls": 3, "tied": 2, "bun": 2.5},
}
const SIGNATURE := ["face_width", "jaw_width", "chin_width", "face_length", "chin_height", "chin_forward", "forehead_height", "brow_ridge", "brow_height", "eye_spacing", "eye_opening", "eye_tilt", "eye_depth", "nose_length", "nose_width", "nose_bridge", "nose_tip", "nose_upturn", "nose_hump", "mouth_width", "upper_lip", "lower_lip", "cheekbones", "cheek_fullness", "ear_size", "ear_out"]
const OUTFITS := {
	"casual": [["tshirt", "jeans", "shoes"], ["longsleeve", "jeans", "shoes"], ["sweater", "trousers", "shoes"], ["tshirt", "jacket", "jeans", "boots"], ["tanktop", "shorts", "shoes"], ["longsleeve", "trousers", "boots"], ["sweater", "jeans", "boots"], ["tshirt", "trousers", "shoes"], ["shirt", "chinos", "shoes"], ["shirt", "jeans", "boots"], ["tshirt", "blouson", "jeans", "shoes"], ["longsleeve", "blouson", "chinos", "boots"], ["shirt", "vest", "jeans", "boots"], ["sweater", "chinos", "shoes"], ["tshirt", "shirt", "chinos", "boots"], ["longsleeve", "vest", "chinos", "shoes"]],
	"work": [["tshirt", "trousers", "boots"], ["longsleeve", "jacket", "trousers", "boots", "gloves"], ["sweater", "trousers", "boots", "gloves"], ["shirt", "trousers", "boots"], ["shirt", "vest", "trousers", "boots"], ["tshirt", "blouson", "trousers", "boots"]],
	"soldier": [["tshirt", "jacket", "trousers", "boots", "gloves"], ["longsleeve", "jacket", "trousers", "boots"], ["tshirt", "trousers", "boots", "gloves"]],
	"survivor": [["tshirt", "jacket", "jeans", "boots"], ["longsleeve", "trousers", "boots", "gloves"], ["sweater", "jacket", "trousers", "boots"], ["tanktop", "trousers", "boots"], ["sweater", "jeans", "shoes"], ["shirt", "vest", "trousers", "boots", "gloves"], ["tshirt", "blouson", "jeans", "boots"], ["shirt", "jeans", "boots"]],
	"underwear": [["underwear"]],
}
## Builds: how often (more with age, more when fit), weight and muscle, changes of single measures.
const BUILDS := {
	"slim": {often = 2.2, older = -1.0, fit = -0.3, weight = 0.16, muscle = 0.38, shoulder = -0.1, waist = -0.1},
	"average": {often = 3.0, older = 0.3, fit = -0.8, weight = 0.50, muscle = 0.50},
	"athletic": {often = 2.0, older = -1.3, fit = 2.5, weight = 0.46, muscle = 0.88, shoulder = 0.25, vshape = 0.25, waist = -0.12},
	"strong": {often = 0.9, older = -0.3, fit = 1.2, weight = 0.74, muscle = 0.95, shoulder = 0.35, vshape = 0.15},
	"soft": {often = 1.2, older = 0.8, fit = -1.0, weight = 0.76, muscle = 0.30, waist = 0.15},
	"heavy": {often = 0.8, older = 0.8, fit = -0.7, weight = 1.0, muscle = 0.46, waist = 0.25, shoulder = 0.1},
}
const COLORS := {
	tops = ["d9d6cd", "2b2d31", "5c6a73", "6b2f2c", "39503f", "7a6a4f", "33435a", "8a8d8f", "a08a63", "4b3a4f", "b7a58a", "7f8c79"],
	bottoms = ["5d5a48", "3b3d40", "6d6252", "2d3440", "7a705c", "46402f"],
	denim = ["33435a", "26324a", "4d6075", "1e2229", "5b6b7c"],
	jackets = ["4e5342", "3a3f45", "5b4a36", "2c3036", "6a6350", "49342b"],
	shirts = ["c9d2d8", "d9d6cd", "7f93a6", "5b6f86", "8a5a4c", "6b7a62", "b9a98c", "3b4450"],
	leather = ["9c8874", "6b5a4a", "ffffff", "4a4038"],
}
const NAMES := {female = ["Mara", "Ines", "Lena", "Amira", "Sofie", "Noor", "Jana", "Keiko", "Abena", "Rosa", "Tilda", "Priya", "Eva", "Zola", "Mei", "Carla", "Freya", "Dalia"], male = ["Jonas", "Emil", "Karim", "Luca", "Tariq", "Henrik", "Kofi", "Ravi", "Jun", "Mateo", "Anton", "Idris", "Pavel", "Bruno", "Samir", "Oskar", "Diego", "Nils"]}

## what sets the faces of men and women apart, on top of the base shape
const MAN := {jaw_width = 0.4, brow_ridge = 0.5, chin_width = 0.3, nose_width = 0.2, brow_height = -0.3, ear_size = -0.3}
const WOMAN := {jaw_width = -1.2, chin_width = -1.0, brow_ridge = -1.5, nose_width = -0.9, nose_length = -0.6, nose_bridge_width = -0.7, nose_tip = -0.3, face_width = -0.4, nose_upturn = 0.4, upper_lip = 0.6, lower_lip = 0.6, eye_opening = 0.6, eye_width = 0.4, brow_height = 0.1, cheekbones = 0.5, chin_height = -0.5, face_length = -0.4, ear_size = -0.9}


static func pick(rng: RandomNumberGenerator, t: Dictionary) -> String:
	var sum := 0.0
	for k: String in t:
		sum += t[k]
	var x := rng.randf() * sum
	for k: String in t:
		x -= t[k]
		if x <= 0.0:
			return k
	return t.keys()[-1]


static func gauss(rng: RandomNumberGenerator, mean := 0.0, sd := 1.0, lim := 2.5) -> float:
	return mean + sd * clampf(rng.randfn(0.0, 1.0), -lim, lim)


## wish: {sex 0..1 or -1, age_from, age_to, origin ("" any), outfit (theme), colors: {tops=[..]}, variety 0..1.5, fit -1..1}
static func random(seed: int, wish := {}) -> RefCounted:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 2654435761 + 97
	for i in 3:
		rng.randf()
	var r: RefCounted = Recipe.new()
	r.seed = seed
	var sx: float = wish.get("sex", -1.0)
	r.sex = sx if sx >= 0.0 else float(rng.randi() % 2)
	var man: bool = r.sex > 0.5
	var origin: String = wish.get("origin", "")
	if not ORIGINS.has(origin):
		origin = ORIGINS.keys()[rng.randi() % ORIGINS.size()]
	var o: Dictionary = ORIGINS[origin]
	var a0: float = wish.get("age_from", 19.0)
	var a1: float = wish.get("age_to", 68.0)
	r.age = snappedf(a0 + (a1 - a0) * pow(rng.randf(), 1.25), 0.5)
	r.african = clampf(o.mix[0] + (gauss(rng, 0, 0.12) if o.mix[0] > 0.0 else 0.0), 0, 1)
	r.asian = clampf(o.mix[1] + (gauss(rng, 0, 0.12) if o.mix[1] > 0.0 else 0.0), 0, 1)
	var tall: float = lerpf(o.tall[1], o.tall[0], r.sex)
	var old := maxf(0.0, r.age - 45.0) * 0.0007
	r.height = snappedf(gauss(rng, tall - old, lerpf(0.062, 0.068, r.sex)), 0.005)
	if r.age < 18.0:
		r.height = snappedf(r.height * lerpf(0.62, 1.0, clampf((r.age - 5.0) / 13.0, 0, 1)), 0.005)
	var fit: float = wish.get("fit", 0.0)
	# a build first, the average of all is a body nobody has
	var older := clampf((r.age - 25.0) / 40.0, 0, 1)
	var build: String = wish.get("build", "")
	if not BUILDS.has(build):
		var t := {}
		for n: String in BUILDS:
			t[n] = maxf(0.02, BUILDS[n].often + older * BUILDS[n].older + fit * BUILDS[n].fit)
		build = pick(rng, t)
	var bd: Dictionary = BUILDS[build]
	r.weight = clampf(gauss(rng, bd.weight + older * 0.06, 0.06), 0.05, 1.0)
	r.muscle = clampf(gauss(rng, bd.muscle - maxf(0.0, r.age - 50.0) * 0.005, 0.07), 0.12, 0.98)
	r.proportions = clampf(gauss(rng, 0.55, 0.17), 0.1, 0.95)
	r.bust = clampf(gauss(rng, 0.42 + (r.weight - 0.5) * 0.5, 0.15), 0.08, 0.9)
	r.firmness = clampf(gauss(rng, 0.62 - maxf(0.0, r.age - 25.0) * 0.007, 0.1), 0.15, 0.9)
	# body parts vary on their own as well
	for d: Array in [["torso/torso-scale-horiz", 0.22], ["torso/torso-scale-depth", 0.2], ["hip/hip-scale-horiz", 0.2], ["armslegs/upperlegs-height", 0.0], ["neck/neck-scale-horiz", 0.22], ["neck/neck-scale-vert", 0.25], ["neck/neck-scale-depth", 0.2], ["eyebrows/eyebrows-angle", 0.45], ["eyebrows/eyebrows-trans", 0.35], ["ears/ear-wing", 0.35], ["ears/ear-lobe", 0.4], ["ears/ear-rot", 0.3], ["ears/ear-scale-vert", 0.3], ["stomach/stomach-tone", 0.3], ["buttocks/buttocks-volume", 0.25]]:
		if d[1] > 0.0:
			r.details[d[0]] = snappedf(gauss(rng, 0, d[1], 2.0), 0.01)
	# grown necks are shorter and stronger than those of the base figure
	r.details["neck/neck-scale-vert"] = snappedf(clampf(r.details["neck/neck-scale-vert"] - 0.55, -1, 1), 0.01)
	r.details["neck/neck-scale-horiz"] = snappedf(clampf(r.details["neck/neck-scale-horiz"] + (0.35 if man else 0.12) + (r.muscle - 0.5) * 0.6, -1, 1), 0.01)
	r.details["neck/neck-scale-depth"] = snappedf(clampf(r.details["neck/neck-scale-depth"] + (0.3 if man else 0.1), -1, 1), 0.01)
	r.details["breast/breast-point"] = -0.85      # cloth and underwear smooth it
	# what clothes show of men and women: shoulders, waist, hips
	for d: Array in [["measure/measure-shoulder-dist", 0.35, -0.25], ["torso/torso-vshape", 0.30, -0.05], ["measure/measure-waist-circ", 0.0, -0.2], ["measure/measure-hips-circ", -0.1, 0.22], ["armslegs/leg-valgus", 0.15, 0.25]]:
		r.details[d[0]] = snappedf(clampf(gauss(rng, d[1] if man else d[2], 0.13, 2.0) + bd.get(d[0].get_slice("-", 1), 0.0), -1, 1), 0.01)
	if man and r.weight > 0.62 and r.age > 35.0:
		r.details["stomach/stomach-tone"] = snappedf(-rng.randf_range(0.2, 0.7), 0.01)
	_face(r, rng, o, wish.get("variety", 1.0), man)
	# a resting face is never entirely blank
	var up := rng.randf_range(0.05, 0.24)
	var brow := rng.randf_range(0.0, 0.22 if man else 0.1)
	for e: Array in [["mouthSmile_L", up], ["mouthSmile_R", up * rng.randf_range(0.75, 1.0)], ["browDown_L", brow], ["browDown_R", brow], ["eyeSquint_L", up * 0.5], ["eyeSquint_R", up * 0.5]]:
		r.expression[e[0]] = snappedf(e[1], 0.01)
	# skin
	var s: Dictionary = r.skin
	s.melanin = snappedf(clampf(gauss(rng, o.skin[0], o.skin[1]), 0.02, 0.98), 0.01)
	s.yellow = snappedf(clampf(gauss(rng, o.skin[2], 0.22), -1, 1), 0.01)
	s.blood = snappedf(clampf(gauss(rng, 0.5, 0.13), 0.15, 0.9), 0.01)
	s.oil = snappedf(rng.randf_range(0.3, 0.7), 0.01)
	s.pores = snappedf(rng.randf_range(0.4, 0.85), 0.01)
	s.spots = snappedf(rng.randf_range(0.1, 0.6), 0.01)
	s.lips = snappedf(gauss(rng, 0.5, 0.1), 0.01)
	r.hair.color = pick(rng, o.hair)
	s.freckles = snappedf(rng.randf_range(0.35, 0.9), 0.01) if s.melanin < 0.22 and rng.randf() < (0.8 if r.hair.color == "red" else 0.14) else 0.0
	r.eyes.color = pick(rng, o.eyes)
	r.eyes.size = snappedf(gauss(rng, 1.0, 0.012), 0.001)
	r.eyes.red = snappedf(rng.randf_range(0.05, 0.3), 0.01)
	r.eyes.iris = [snappedf(gauss(rng, 0, 0.4), 0.01), snappedf(gauss(rng, 0, 0.4), 0.01), snappedf(gauss(rng, 0, 0.4), 0.01)]
	# hair
	var curly: bool = rng.randf() < o.curl
	var table: Dictionary = STYLES[("male" if man else "female") + ("_curly" if curly else "")]
	r.hair.style = pick(rng, table)
	r.hair.length = snappedf(rng.randf_range(0.72, 1.0), 0.01)
	r.hair.density = snappedf(rng.randf_range(0.85, 1.0), 0.01)
	if man:
		r.hair.corners = snappedf(rng.randf_range(0.02, 0.2), 0.01)
		var bald := rng.randf() < clampf((r.age - 26.0) / 90.0, 0.0, 0.4)
		if bald:
			if r.age > 40.0 and rng.randf() < 0.45:
				r.hair.style = "buzz" if rng.randf() < 0.5 else "bald"
			r.hair.thin = snappedf(rng.randf_range(0.25, 0.8), 0.01)
		var b := rng.randf()
		if r.age > 20.0:
			if b < 0.24:
				s.stubble = snappedf(rng.randf_range(0.3, 0.75), 0.01)
			elif b < 0.38:
				r.hair.beard = "full"
				r.hair.beard_length = snappedf(rng.randf_range(0.15, 0.7), 0.01)
			elif b < 0.45:
				r.hair.beard = "goatee"
				r.hair.beard_length = snappedf(rng.randf_range(0.12, 0.4), 0.01)
			elif b < 0.50:
				r.hair.beard = "moustache"
				r.hair.beard_length = snappedf(rng.randf_range(0.15, 0.4), 0.01)
			else:
				s.stubble = snappedf(rng.randf_range(0.0, 0.22), 0.01)
	elif rng.randf() < 0.45 and r.age > 18.0:
		s.lip_tint = snappedf(rng.randf_range(0.1, 0.35), 0.01)
	r.hair.brows = snappedf(clampf(gauss(rng, 0.68 if man else 0.44, 0.13), 0.15, 1.0), 0.01)
	r.hair.brow_shape = pick(rng, {"straight": 6, "soft": 4} if man else {"straight": 1, "soft": 5, "arched": 4})
	r.hair.lashes = snappedf(rng.randf_range(0.35, 0.5) if man else rng.randf_range(0.55, 0.85), 0.01)
	r.outfit = outfit(rng, wish.get("outfit", "casual"), wish.get("colors", {}))
	r.name = NAMES["male" if man else "female"][rng.randi() % 18]
	return r


static func _face(r: RefCounted, rng: RandomNumberGenerator, o: Dictionary, variety: float, man: bool) -> void:
	r.scan.resize(100)
	for i in 100:
		r.scan[i] = snappedf(gauss(rng, 0.0, (0.68 if i < 30 else 0.5) * variety, 2.2), 0.001)
	var f := {}
	for n: String in o.shift:
		f[n] = o.shift[n] * rng.randf_range(0.6, 1.25)
	# one feature stands out clearly, a second a little
	var a: String = SIGNATURE[rng.randi() % SIGNATURE.size()]
	var b: String = SIGNATURE[rng.randi() % SIGNATURE.size()]
	f[a] = f.get(a, 0.0) + (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(1.0, 1.6) * minf(variety, 1.2)
	f[b] = f.get(b, 0.0) + (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(0.5, 1.0) * variety
	var by_sex: Dictionary = MAN if man else WOMAN
	for n: String in by_sex:
		f[n] = f.get(n, 0.0) + by_sex[n] * rng.randf_range(0.6, 1.3)
	# a feature that stands out does not turn a woman's face into a man's
	for n: String in [a, b]:
		if not man and by_sex.has(n) and f[n] * by_sex[n] < 0.0:
			f[n] *= 0.35
	f.cheek_fullness = f.get("cheek_fullness", 0.0) + (r.weight - 0.5) * 2.0 - 0.55
	f.cheekbones = f.get("cheekbones", 0.0) + 0.45      # the average of many heads is softer than any one of them
	f.jaw_width = f.get("jaw_width", 0.0) + (0.35 if man else 0.0)
	f.ear_out = f.get("ear_out", 0.0) - 0.5
	f.ear_size = f.get("ear_size", 0.0) - 0.4
	# nose and ears keep growing, lips get thinner
	var old := clampf((r.age - 35.0) / 40.0, 0.0, 1.0)
	f.ear_size = f.get("ear_size", 0.0) + old * 0.9
	f.nose_length = f.get("nose_length", 0.0) + old * 0.4
	f.upper_lip = f.get("upper_lip", 0.0) - old * 0.8
	f.mouth_corners = f.get("mouth_corners", 0.0) - old * 0.5
	f.asymmetry = rng.randf_range(0.15, 0.7) * (1.0 if rng.randf() < 0.5 else -1.0)
	for n: String in f:
		r.features[n] = snappedf(clampf(f[n], -2.6, 2.6), 0.01)


static func outfit(rng: RandomNumberGenerator, theme: String, colors := {}) -> Array:
	var t: Array = OUTFITS.get(theme, OUTFITS.casual)
	var set_: Array = t[rng.randi() % t.size()]
	var out := []
	var uniform: String = "" if theme != "soldier" else ["4e5342", "6d6249", "3f4650", "565a4a"][rng.randi() % 4]
	for n: String in set_:
		var c: Array = COLORS.tops if theme != "soldier" else ["39503f", "4e5342", "2b2d31", "6d6249", "7a6a4f"]
		match n:
			"trousers", "shorts", "chinos": c = COLORS.bottoms
			"shirt": c = COLORS.shirts
			"jeans": c = COLORS.denim
			"jacket", "blouson", "vest": c = COLORS.jackets
			"boots", "shoes": c = COLORS.leather
			"gloves": c = ["2a2724", "4a3c2c", "3a3d35"]
			"underwear":
				return ["underwear"]
		var key: String = {"trousers": "bottoms", "shorts": "bottoms", "chinos": "bottoms", "shirt": "shirts", "blouson": "jackets", "vest": "jackets", "jeans": "denim", "jacket": "jackets", "boots": "leather", "shoes": "leather", "gloves": "gloves"}.get(n, "tops")
		if colors.has(key):
			c = colors[key]
		var e := {item = n, color = c[rng.randi() % c.size()], wear = snappedf(rng.randf_range(0.1, 0.5), 0.01)}
		if uniform != "" and n in ["jacket", "trousers"] and not colors.has(key):
			e.color = uniform
			if rng.randf() < 0.0:
				e.pattern = "camo"
		if n in ["tshirt", "longsleeve"] and theme == "casual" and rng.randf() < 0.16:
			e.pattern = "stripes"
			e.color2 = COLORS.tops[rng.randi() % COLORS.tops.size()]
		if n == "shirt" and rng.randf() < 0.4:
			e.pattern = "check"
			e.color2 = COLORS.shirts[rng.randi() % COLORS.shirts.size()]
		if n == "blouson" and rng.randf() < 0.4:
			e.fabric = "leather"
			e.color = ["2a2320", "3b2a20", "1f2022", "4a3526"][rng.randi() % 4]
		if theme == "survivor":
			e.wear = snappedf(rng.randf_range(0.5, 0.95), 0.01)
			e.dirt = snappedf(rng.randf_range(0.15, 0.55), 0.01)
		if n in ["tshirt", "shirt"] and rng.randf() < 0.35 and not ["jacket", "blouson", "vest", "shirt"].any(func(q: String) -> bool: return q != n and q in set_):
			e.tucked = true
		if n in ["tshirt", "longsleeve", "tanktop", "shirt"] and "blouson" in set_:      # no hem hangs out below the short jacket
			e.tucked = true
		out.append(e)
	return out


## What makes a face recognisable, as one vector.
static func signature(r: RefCounted) -> PackedFloat32Array:
	var v := PackedFloat32Array()
	for i in 24:
		v.append(r.scan[i] * 0.6 if i < r.scan.size() else 0.0)
	for n: String in SIGNATURE:
		v.append(r.features.get(n, 0.0) * 1.1)
	v.append(r.skin.melanin * 5.0)
	v.append(r.sex * 3.0)
	v.append(r.age / 14.0)
	v.append(r.weight * 4.0)
	v.append((hash(r.hair.style) % 7) * 0.25)
	v.append(1.2 if r.hair.beard != "" else 0.0)
	return v


static func unlike(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	var s := 0.0
	for i in a.size():
		s += (a[i] - b[i]) * (a[i] - b[i])
	return sqrt(s)


## A group in which everybody is told apart. wishes: one for all or one per person.
static func crowd(n: int, seed: int, wish: Variant = {}, apart := 5.0) -> Array:
	var out := []
	var sig := []
	for i in n:
		var w: Dictionary = wish[i % wish.size()] if wish is Array else wish
		var best: RefCounted = null
		var far := -1.0
		for tries in 12:
			var r := random(seed * 1000 + i * 37 + tries * 7919, w)
			var v := signature(r)
			var d := INF
			for q: PackedFloat32Array in sig:
				d = minf(d, unlike(v, q))
			if d > far:
				far = d
				best = r
			if d >= apart:
				break
		out.append(best)
		sig.append(signature(best))
	return out

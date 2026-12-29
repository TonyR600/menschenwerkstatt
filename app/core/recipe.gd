extends RefCounted
## Everything that describes one person, as plain values. This is what is saved to disk (JSON).

const VERSION := 1

var name := "Person"
var sex := 0.0            ## 0 female, 1 male
var age := 28.0           ## years, 5 to 90
var height := 0.0         ## metres; 0 = whatever the shape gives
var muscle := 0.5         ## 0 weak, 1 strong
var weight := 0.5         ## 0 thin, 1 heavy
var proportions := 0.5    ## 0 unusual, 1 ideal
var african := 0.0        ## origin mix, the rest is european
var asian := 0.0
var bust := 0.5
var firmness := 0.5
var scan := PackedFloat32Array()  ## up to 100 weights of the scan statistics, unit = one standard deviation
var features := {}        ## name -> steps (standard deviations)
var details := {}         ## "nose/nose-hump" -> -1..1 (second half of the pair with + , first with -)
var expression := {}      ## name -> 0..1
var skin := {
	melanin = 0.25,       ## 0 very pale .. 1 very dark
	blood = 0.5,          ## redness
	yellow = 0.0,         ## -1 pinkish .. 1 yellowish
	oil = 0.5, pores = 0.6, freckles = 0.0, wrinkles = -1.0,  ## wrinkles: -1 = by age
	lips = 0.5, lip_tint = 0.0, stubble = 0.0, dirt = 0.0, sweat = 0.0, spots = 0.3,
}
var eyes := {color = "brown", iris = [0.0, 0.0, 0.0], size = 1.0, red = 0.15, wet = 1.0}
var hair := {style = "crop", color = "brown", grey = -1.0, length = 1.0, density = 1.0, thin = 0.0, corners = 0.15, curl = 0.0, brows = 0.6, brow_shape = "soft", brow_color = "", beard = "", beard_length = 0.3, lashes = 0.6}
var outfit: Array = ["underwear"]  ## names from the wardrobe, or {item=, colors=[...]}
var photo := {}             ## head made from pictures: {skin: picture as text, push: offsets of the 478 points, ...}
var seed := 1


## What the habits of a person hang on: two people with the same name still walk and stand each in their own way, and a new
## name does not change anybody who was made by chance.
func self_() -> String:
	return "#%d" % seed if seed != 1 else name


func to_dict() -> Dictionary:
	var d := {format = "menschenwerkstatt-person", version = VERSION}
	for k: String in ["name", "sex", "age", "height", "muscle", "weight", "proportions", "african", "asian", "bust", "firmness", "features", "details", "expression", "skin", "eyes", "hair", "outfit", "photo", "seed"]:
		d[k] = get(k)
	d.scan = Array(scan).map(func(x: float) -> float: return snappedf(x, 0.0001))
	return d.duplicate(true)


static func from_dict(d: Dictionary) -> RefCounted:
	var r: RefCounted = new()
	for k: String in d:
		if k in ["format", "version"]:
			continue
		var cur: Variant = r.get(k)
		if cur == null:
			continue
		if k == "scan":
			r.scan = PackedFloat32Array(d[k])
		elif k in ["skin", "eyes", "hair"] and d[k] is Dictionary:
			for q: String in d[k]:
				r.get(k)[q] = d[k][q]
		elif cur is Dictionary and d[k] is Dictionary:
			r.set(k, d[k].duplicate(true))
		elif cur is float or cur is int:
			if d[k] is float or d[k] is int:
				r.set(k, d[k])
		elif typeof(cur) == typeof(d[k]):
			r.set(k, d[k])
	if r.photo.get("push") is Array:      # whole numbers come back from a file with a point
		r.photo.push = r.photo.push.map(func(x: Variant) -> int: return int(x) if x is float or x is int else 0)
		r.photo.views = int(r.photo.get("views", 1))
	r.age = clampf(r.age, 5.0, 95.0)
	for k: String in ["sex", "muscle", "weight", "proportions", "african", "asian", "bust", "firmness"]:
		r.set(k, clampf(r.get(k), 0.0, 1.0))
	return r


func copy() -> RefCounted:
	return get_script().from_dict(to_dict())


func save_file(path: String) -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(to_dict(), "  ", false))
	return OK


static func load_file(path: String) -> RefCounted:
	var t := FileAccess.get_file_as_string(path)
	var d: Variant = JSON.parse_string(t)
	if not d is Dictionary or d.get("format", "") != "menschenwerkstatt-person":
		return null
	return from_dict(d)

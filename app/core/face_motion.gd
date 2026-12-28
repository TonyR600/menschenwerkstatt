extends RefCounted
## What moves a face: moods, speech from text, blinking, glances. Everything returns weights by name of the expression.

## Names without side act on both.
const MOODS := {
	"neutral": {},
	"joy": {mouthSmile = 0.72, cheekSquint = 1.1, eyeSquint = 0.75, mouthUpperUp = 0.14, jawOpen = 0.07, mouthDimple = 0.2, browOuterUp = 0.12},
	"laugh": {mouthSmile = 0.9, cheekSquint = 1.35, eyeSquint = 1.15, eyeBlink = 0.05, jawOpen = 0.42, mouthUpperUp = 0.18, mouthLowerDown = 0.2, browInnerUp = 0.15, browOuterUp = 0.15},
	"smile": {mouthSmile = 0.38, cheekSquint = 0.35, eyeSquint = 0.28, mouthDimple = 0.12},
	"smirk": {mouthSmile_L = 0.5, mouthDimple_L = 0.35, cheekSquint_L = 0.4, eyeSquint_L = 0.25, browOuterUp_L = 0.3},
	"sadness": {browInnerUp = 1.6, browOuterUp = -0.25, browDown = 0.3, mouthFrown = 0.8, mouthShrugLower = 0.45, eyeSquint = 0.45, eyeBlink = 0.08, eyeLookDown = 0.22, cheekSquint = 0.3},
	"anger": {browDown = 1.4, browInnerUp = -0.15, eyeSquint = 0.55, eyeWide = 0.15, noseSneer = 0.4, mouthPress = 0.55, mouthFrown = 0.25, jawForward = 0.15},
	"rage": {browDown = 1.9, browInnerUp = -0.35, browOuterUp = 0.2, noseSneer = 0.75, mouthFrown = 1.1, mouthUpperUp = 0.05, mouthLowerDown = 0.95, mouthStretch = 0.75, mouthFunnel = 0.25, jawOpen = 0.27, jawForward = 0.25, eyeWide = 0.75, eyeSquint = 0.45, cheekSquint = 0.15},
	"fear": {browInnerUp = 1.0, browOuterUp = 0.5, browDown = 0.35, eyeWide = 1.0, mouthStretch = 0.6, jawOpen = 0.18, mouthLowerDown = 0.15},
	"surprise": {browInnerUp = 1.0, browOuterUp = 1.0, eyeWide = 0.95, jawOpen = 0.38, mouthFunnel = 0.08},
	"disgust": {noseSneer = 0.85, mouthPress = 0.35, browDown = 1.2, browInnerUp = -0.15, eyeSquint = 0.7, eyeBlink = 0.14, cheekSquint = 0.25, mouthFrown = 1.0, mouthShrugLower = 0.7, mouthShrugUpper = 0.35},
	"contempt": {mouthDimple_R = 0.7, mouthSmile_R = 0.3, eyeSquint = 0.3, browDown = 0.15, browOuterUp_R = 0.25},
	"pain": {browDown = 0.8, browInnerUp = 0.4, eyeSquint = 0.9, cheekSquint = 0.7, eyeBlink = 0.5, noseSneer = 0.45, mouthStretch = 0.55, mouthLowerDown = 0.3, jawOpen = 0.12},
	"effort": {browDown = 0.7, eyeSquint = 0.6, cheekSquint = 0.45, mouthPress = 0.55, mouthStretch = 0.25, noseSneer = 0.25},
	"tired": {eyeBlink = 0.38, browInnerUp = 0.2, mouthFrown = 0.15, eyeLookDown = 0.15},
	"think": {eyeLookUp = 0.6, eyeLookOut_L = 0.55, eyeLookIn_R = 0.55, browDown_L = 0.8, browOuterUp_R = 0.95, browInnerUp = 0.25, mouthPress = 0.6, mouthLeft = 0.5, mouthPucker = 0.18, eyeSquint = 0.4},
	"kiss": {mouthPucker = 0.85, mouthFunnel = 0.15, eyeSquint = 0.15},
}
const VISEMES := {
	sil = {}, PP = {mouthPress = 0.42, mouthRollLower = 0.25, mouthRollUpper = 0.18}, FF = {jawOpen = 0.08, mouthRollLower = 0.45, mouthUpperUp = 0.2, mouthShrugLower = 0.1},
	TH = {jawOpen = 0.15, mouthLowerDown = 0.2, mouthUpperUp = 0.1}, DD = {jawOpen = 0.13, mouthLowerDown = 0.25, mouthUpperUp = 0.1, mouthStretch = 0.08},
	kk = {jawOpen = 0.18, mouthLowerDown = 0.18, mouthUpperUp = 0.08, mouthStretch = 0.05}, CH = {jawOpen = 0.09, mouthFunnel = 0.55, mouthPucker = 0.2, mouthLowerDown = 0.15},
	SS = {jawOpen = 0.045, mouthStretch = 0.2, mouthSmile = 0.1, mouthLowerDown = 0.3, mouthUpperUp = 0.12}, nn = {jawOpen = 0.12, mouthLowerDown = 0.18, mouthUpperUp = 0.06},
	RR = {jawOpen = 0.13, mouthFunnel = 0.3, mouthPucker = 0.2}, aa = {jawOpen = 0.5, mouthLowerDown = 0.2, mouthUpperUp = 0.12},
	E = {jawOpen = 0.27, mouthStretch = 0.15, mouthSmile = 0.12, mouthLowerDown = 0.2, mouthUpperUp = 0.1}, ih = {jawOpen = 0.15, mouthSmile = 0.2, mouthStretch = 0.2, mouthLowerDown = 0.15, mouthUpperUp = 0.08},
	oh = {jawOpen = 0.33, mouthFunnel = 0.45, mouthPucker = 0.25}, ou = {jawOpen = 0.13, mouthPucker = 0.7, mouthFunnel = 0.3},
}
const LETTERS_DE := [["tsch", "DD CH"], ["sch", "CH"], ["chs", "kk SS"], ["ch", "kk"], ["ck", "kk"], ["ng", "kk"], ["pf", "PP FF"], ["ph", "FF"], ["qu", "kk FF"], ["tz", "DD SS"], ["th", "DD"], ["ss", "SS"], ["ß", "SS"], ["äu", "oh ih"], ["eu", "oh ih"], ["ei", "aa ih"], ["ai", "aa ih"], ["au", "aa ou"], ["ie", "ih"], ["ee", "ih"], ["ah", "aa"], ["eh", "ih"], ["oh", "oh"], ["uh", "ou"], ["a", "aa"], ["ä", "E"], ["b", "PP"], ["c", "kk"], ["d", "DD"], ["e", "E"], ["f", "FF"], ["g", "kk"], ["h", ""], ["i", "ih"], ["j", "ih"], ["k", "kk"], ["l", "nn"], ["m", "PP"], ["n", "nn"], ["o", "oh"], ["ö", "oh"], ["p", "PP"], ["q", "kk"], ["r", "kk"], ["s", "SS"], ["t", "DD"], ["u", "ou"], ["ü", "ou"], ["v", "FF"], ["w", "FF"], ["x", "kk SS"], ["y", "ou"], ["z", "DD SS"]]
const LETTERS_EN := [["tch", "CH"], ["sh", "CH"], ["ch", "CH"], ["th", "TH"], ["ph", "FF"], ["ng", "kk"], ["ck", "kk"], ["qu", "kk ou"], ["wh", "ou"], ["oo", "ou"], ["ee", "ih"], ["ea", "ih"], ["ai", "E ih"], ["ay", "E ih"], ["ow", "aa ou"], ["ou", "aa ou"], ["oi", "oh ih"], ["oy", "oh ih"], ["igh", "aa ih"], ["a", "aa"], ["b", "PP"], ["c", "kk"], ["d", "DD"], ["e", "E"], ["f", "FF"], ["g", "kk"], ["h", ""], ["i", "ih"], ["j", "CH"], ["k", "kk"], ["l", "nn"], ["m", "PP"], ["n", "nn"], ["o", "oh"], ["p", "PP"], ["q", "kk"], ["r", "RR"], ["s", "SS"], ["t", "DD"], ["u", "aa"], ["v", "FF"], ["w", "ou"], ["x", "kk SS"], ["y", "ih"], ["z", "SS"]]
const VOWELS := ["aa", "E", "ih", "oh", "ou"]


static var _one_sided := ["jawForward", "jawLeft", "jawOpen", "jawRight", "mouthClose", "mouthFunnel", "mouthLeft", "mouthPucker", "mouthRight", "mouthRollLower", "mouthRollUpper", "mouthShrugLower", "mouthShrugUpper"]


## Adds a table of weights to a set with full names.
static func add(o: Dictionary, t: Dictionary, w: float) -> void:
	for n: String in t:
		var v: float = t[n] * w
		if n.ends_with("_L") or n.ends_with("_R") or n in _one_sided:
			o[n] = o.get(n, 0.0) + v
		else:
			o[n + "_L"] = o.get(n + "_L", 0.0) + v
			o[n + "_R"] = o.get(n + "_R", 0.0) + v


## Text -> list of [time, viseme, length, strength], and the whole length.
## Little words that carry no stress.
const SMALL := {
	de = "der die das den dem des ein eine einen einem einer eines und oder aber ich du er sie es wir ihr mich dich sich uns euch ihn ihm ihnen mir dir mein dein sein seine ihre unser unsere ist sind bin bist war waren wird werden wurde hat haben habe hatte in im an am auf aus bei mit nach von vom zu zum zur für um dass wenn als wie da so auch nur noch schon ja mal man kann können",
	en = "the a an and or but i you he she it we they me him her us them my your his its our their is are am was were be been has have had do does did in on at of to for from with by as that this if so than then there can will would could should not just",
}


## "de" or "en": whose little words are more frequent.
static func language(text: String) -> String:
	var n := {de = 0, en = 0}
	for w in text.to_lower().split(" ", false):
		for l: String in n:
			if w.trim_suffix(".").trim_suffix(",").trim_suffix("!").trim_suffix("?") in String(SMALL[l]).split(" "):
				n[l] += 1
	return "en" if n.en > n.de else "de"


static func speak(text: String, lang := "de", rate := 1.0) -> Dictionary:
	var out := []
	var t := 0.0
	var table: Array = LETTERS_DE if lang == "de" else LETTERS_EN
	var words := text.to_lower().split(" ", false)
	var stress := []
	var small := String(SMALL.get(lang, "")).split(" ")
	for wi in words.size():
		var w := words[wi]
		var i := 0
		var first := true
		while i < w.length():
			var hit := false
			var rest := w.substr(i)
			if i == 0 and lang == "de" and (rest.begins_with("st") or rest.begins_with("sp")):
				out.append([t, "CH", 0.075 / rate, 0.8])
				t += 0.075 / rate
				i += 1
				continue
			for r: Array in table:
				if rest.begins_with(r[0]):
					for v: String in String(r[1]).split(" ", false):
						var vow := v in VOWELS
						var weak: bool = lang == "de" and rest in ["e", "en", "er", "el", "em"] and i > 0
						var l := ((0.115 if vow else 0.07) * (0.6 if weak else 1.0) + (0.035 if vow and first else 0.0)) / rate
						out.append([t, v, l, (0.45 if weak else (1.0 if first or not vow else 0.75))])
						if vow and first:
							if not w.trim_suffix(".").trim_suffix(",").trim_suffix("!").trim_suffix("?") in small:
								stress.append(t)
							first = false
						t += l
					i += r[0].length()
					hit = true
					break
			if not hit:
				if w[i] in [",", ";", ":"]:
					t += 0.22 / rate
				elif w[i] in [".", "!", "?"]:
					t += 0.42 / rate
				i += 1
		t += 0.03 / rate
	return {sounds = out, length = t + 0.12, stress = stress}


## Mouth at time t: neighbours overlap, closed lips always win.
static func mouth(sp: Dictionary, t: float) -> Dictionary:
	var o := {}
	var close := 0.0
	for s: Array in sp.sounds:
		var mid: float = s[0] + s[2] * 0.5 - 0.04          # the mouth is ahead of the sound
		var wide: float = s[2] * 0.75 + 0.02
		var d := absf(t - mid)
		if d > wide * 2.4:
			continue
		var w := exp(-d * d / (wide * wide * 0.9)) * float(s[3])
		if s[1] == "PP":
			close = maxf(close, exp(-pow(d / (s[2] * 0.6 + 0.01), 2)))
		add(o, VISEMES[s[1]], w)
	if o.has("jawOpen"):
		o.jawOpen = minf(o.jawOpen, 0.55) * (1.0 - close * 0.93)
		for n: String in ["mouthLowerDown_L", "mouthLowerDown_R", "mouthUpperUp_L", "mouthUpperUp_R", "mouthFunnel"]:
			if o.has(n):
				o[n] *= 1.0 - close * 0.95
	return o


## Closing 0..1 at time t. Same seed, same blinks. per_minute: 17 at rest, 26 in conversation.
static func blink(t: float, seed: int, per_minute := 17.0) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + 13
	var at := rng.randf_range(0.3, 60.0 / per_minute)
	var v := 0.0
	while at < t + 0.05:
		var deep := 1.0 if rng.randf() < 0.65 else rng.randf_range(0.6, 0.95)
		var a := t - at
		if a >= 0.0 and a < 0.34:
			if a < 0.09:
				v = maxf(v, smoothstep(0.0, 0.09, a) * deep)
			elif a < 0.12:
				v = maxf(v, deep)
			else:
				v = maxf(v, (1.0 - smoothstep(0.12, 0.34, a)) * deep)
		var gap := exp(rng.randfn(log(60.0 / per_minute) - 0.18, 0.6))
		at += 0.3 if rng.randf() < 0.1 else clampf(gap, 0.8, 14.0)
	return v


## Wandering glance: degrees left and up. Holds a point, then jumps with the real length of a saccade.
static func glance(t: float, seed: int, wide := 1.0) -> Vector2:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 104729 + 7
	var at := 0.0
	var from := Vector2.ZERO
	var to := Vector2.ZERO
	while true:
		var hold := clampf(exp(rng.randfn(0.1, 0.6)), 0.25, 4.5)
		if t < at + hold:
			var amp := from.distance_to(to)
			var dur := 0.023 + 0.0027 * amp
			var micro := Vector2(sin(t * 7.1 + seed), cos(t * 5.3 + seed * 2.0)) * 0.12
			return from.lerp(to, smoothstep(0.0, dur, t - at)) + micro
		at += hold
		from = to
		if rng.randf() < 0.14:      # now and then a look around
			to = Vector2(rng.randfn(0, 22.0), rng.randfn(-2.0, 5.0)) * wide
			continue
		to = Vector2(rng.randfn(0, 7.0), rng.randfn(-1.0, 3.5)) * wide if rng.randf() < 0.6 else Vector2(rng.randfn(0, 1.2), rng.randfn(0, 0.8))
	return Vector2.ZERO

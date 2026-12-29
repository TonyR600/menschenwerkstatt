extends RefCounted
## Somebody waits: stands for a while, looks out, at the watch, puts the hands on the hips, takes a step or two and stands again.
## Pieces of recordings of people who wait, between them quiet standing in the person's own way. Every person has an own row of
## them, now this way round and now that, so no two who wait side by side do the same.

const Motion := preload("motion.gd")

## recording: how restless it is 0..1, for whom, the arm with the watch if the person looks at it (nobody wears it on the left arm
## now and on the right one a minute later; the other pieces may be the other way round each time)
const PIECES := {
	wait2_m = [0.3, "", -1], wait3_m = [0.6, "m", -1], wait4_m = [0.4, "m", -1], wait5_m = [0.5, "", 0], wait6_m = [0.65, "m", 0],
	wait7_m = [0.55, "", 0], wait8_m = [0.4, "", 1], wait9_m = [0.35, "", -1], wait10_m = [0.3, "", -1],
	wait2_w = [0.2, "w", -1], wait3_w = [0.3, "w", -1], wait4_w = [0.0, "", -1]}
const TAIL := 0.9      ## so much of every recording is left for the way over into what comes next


static func _luck(own: int, k: int) -> float:
	return fposmod(sin((own % 10007) * 0.6173 + k * 57.317) * 43758.5453, 1.0)


## wait: the entry {clip = "@wait", start, length, energy (0 = patient, 1 = restless)}; quiet: how this person stands.
static func plan(wait: Dictionary, male: bool, age: float, own: int, quiet: Dictionary) -> Array:
	var from: float = wait.get("start", 0.0)
	var to: float = from + float(wait.get("length", 12.0))
	var old := smoothstep(50.0, 75.0, age)
	var lively := clampf(float(wait.get("energy", 0.5)) + 0.5 * (_luck(own, 1) - 0.5) - 0.3 * old, 0.0, 1.0)
	var l := PIECES.keys().filter(func(n: String) -> bool:
		return PIECES[n][1] in ["", "m" if male else "w"] and PIECES[n][0] <= lively + 0.25 and not Motion.info(n).is_empty())
	var used := {}
	var out := []
	var now := from
	var rest := _luck(own, 2) < 0.6      # more than half of them stand at first
	var n := 0
	var away := Vector2.ZERO
	var arm := 0 if _luck(own, 3) < 0.8 else 1
	var stops := true      # whether the last piece ends on both feet
	while now < to - 0.2:
		var e: Dictionary
		var len: float
		if rest or l.is_empty():
			e = quiet.duplicate()
			len = lerpf(8.0, 3.2, lively) * (0.7 + 0.6 * _luck(own, 20 + n))
			e.from = fposmod(float(e.get("from", 0.0)) + n * 2.3, Motion.length(e.clip))
		else:
			var best := ""
			var worth := INF
			var turned := false
			for i in l.size():      # what was not seen yet first, and what suits the temper
				var c: Array = PIECES[l[i]]
				var x: float = float(used.get(l[i], 0)) * 2.0 + absf(float(c[0]) - lively) * 1.2 + 1.6 * _luck(own, 50 + i + 31 * n)
				for k in 2:      # and nobody wanders off: what leads back is better than what leads further away
					if c[2] >= 0 and (k == 1) != (c[2] != arm):
						continue
					var y := x + maxf((away + _way(l[i], k == 1)).length() - 0.4, 0.0) * 3.0 + 0.1 * _luck(own, 400 + 2 * i + k)
					if y < worth:
						worth = y
						best = l[i]
						turned = k == 1
			used[best] = int(used.get(best, 0)) + 1
			away += _way(best, turned)
			# they were asked to act it: most people do it more slowly
			var rate := lerpf(0.86, 1.0, lively) - 0.08 * old
			e = {clip = best, from = 0.0, rate = rate, mirror = turned, waits = true}
			var till := _end(best)
			len = till / rate
			var end := Motion.sample(best, till)
			stops = minf(end.contact[0], end.contact[1]) > 0.5
		if to - now - len < 2.4 and (rest or to - now < len):      # no short piece at the end
			len = to - now
		e.merge({start = now, length = len, blend = float(wait.get("blend", 0.4)) if out.is_empty() else 0.9, follows = not out.is_empty()}, true)
		out.append(e)
		now += len
		rest = not rest and (_luck(own, 80 + n) > lively * 0.6 or not stops)      # out of a step nobody goes over into the next thing
		n += 1
	return out


## When a piece is left: not while a foot is just coming up, that step would begin and be begun anew.
static func _end(clip: String) -> float:
	var end := Motion.length(clip) - TAIL
	var low := [INF, INF]
	for i in 40:
		var p := Motion.sample(clip, end * i / 39.0)
		for k in 2:
			low[k] = minf(low[k], p.ankle[k].y)
	for i in 14:
		var p := Motion.sample(clip, end - i * 0.06)
		if p.ankle[0].y < low[0] + 0.006 and p.ankle[1].y < low[1] + 0.006:
			return end - i * 0.06
	return end


## How far a piece leads away from where it began, in hip heights.
static func _way(clip: String, turned: bool) -> Vector2:
	var d: Vector3 = Motion.sample(clip, Motion.length(clip) - TAIL).hips - Motion.sample(clip, 0.0).hips
	return Vector2(-d.x if turned else d.x, d.z)

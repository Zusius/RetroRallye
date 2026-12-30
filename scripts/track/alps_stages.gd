extends RefCounted
## Erzeugt die Etappen des Gebirges aus festen Startwerten, mit den Bausteinen der Küste
## (coast_stages.gd) und eigenen Zonen (alps.gd). Das Tal liegt die ganze Etappe auf derselben Seite,
## deshalb läuft auch hier die Strecke höchstens MAX_HEADING quer zur Grundrichtung.
##
## Von Hand festgelegt ist die Folge der Abschnitte: joch, koenigspass und talsperre haben Kehren, die
## wie bei der Passstraße übereinander liegen (serpentines).

const Daily := preload("res://scripts/track/daily.gd")
const CoastStages := preload("res://scripts/track/coast_stages.gd")

const KINDS := ["alm", "joch", "abfahrt", "klamm", "stausee", "steinbruch", "koenigspass", "talsperre"]
const LENGTH := [4650.0, 5450.0]
const RUN_OUT := 270.0
const LAKE_DEEP := 3.2               ## so tief liegt der Stausee unter der Straße
const FLOOR := 26.0                  ## so tief liegt der Talboden unter der tiefsten Stelle der Straße


static func make(kind: String, start: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash("alpen_" + kind) + start
	var g := _Alp.new(r)
	g.sea_side = 1.0 if r.randf() < 0.5 else -1.0
	g.call(kind)
	var tr := Daily._trace(g)
	if check(g, tr) != "":
		return {}
	var def := _dress(r, g, tr)
	def["seed"] = absi(hash(kind) + start) % 1000000 + 17
	return def


## Leer = in Ordnung, sonst der Grund
static func check(g: _Alp, tr: Dictionary) -> String:
	var p: PackedVector2Array = tr.p
	var n := p.size()
	if n - 1 < LENGTH[0]:
		return "zu kurz"
	if n - 1 > LENGTH[1]:
		return "zu lang"
	var prev := g.start_height
	for e: Array in g.segs:
		if absf(e[3] - prev) / float(e[0]) > 0.105:
			return "zu steil"
		if absf(deg_to_rad(e[1])) * 2.0 / float(e[0]) > 0.112:
			return "zu eng"
		prev = e[3]
	var inside := func(i: int) -> bool:
		for c: Dictionary in g.climbs:
			if i >= tr.st[c.from] - 140.0 and i <= tr.st[c.to] + 140.0:
				return true
		return false
	for i in range(0, n, 8):
		var hill: bool = inside.call(i)
		var k := i + 160
		while k < n:
			var d := p[i].distance_to(p[k])
			if d > 130.0:
				k += maxi(8, int(d - 130.0))
				continue
			var both: bool = hill and inside.call(k)
			if d < ((43.0 if k - i < 330 else 64.0) if both else (44.0 if k - i < 330 else 90.0)):
				return "zu nah"
			if absf(tr.h[i] - tr.h[k]) > d * (0.42 if both else 0.26):
				return "Absturz"
			k += 8
	return "" if Daily._ray_free(p, p[n - 1], tr.f[n - 1], RUN_OUT, n - 1, 65.0) else "Auslauf"


class _Alp extends CoastStages._Shore:
	const GRADE := 0.085
	var climbs: Array = []           ## Serpentinen: {ramps, turns, up, from, to}
	var pass_at := -1                ## Segment mit dem Tor auf der Passhöhe
	var lake_h := INF                ## Straßenhöhe am Stausee

	func at_height(start: float) -> void:
		start_height = start
		h = start
		zone("dorf")
		put(rnd(115.0, 135.0), 0.0, "snow")

	## Kurven und Geraden in einer Zone; grade = Steigung im Mittel
	func roam(z: String, to_m: float, surf: String, grade := 0.0, leaps := 0.0) -> void:
		zone(z)
		var goal := length() + to_m
		var wild := surf == "mud"
		while length() < goal:
			var l := rnd(48.0, 64.0) if wild else rnd(75.0, 120.0)
			var a := rnd(55.0, 88.0) if wild else rnd(40.0, 78.0)
			bend(l, l + 2.0, a, a, surf, l * (grade + rnd(-0.012, 0.012)))
			if r.randf() < leaps:
				leap(surf)
			elif r.randf() < 0.55:
				l = rnd(45.0, 75.0) if wild else rnd(50.0, 120.0)
				put(l, 0.0, surf, l * grade)

	## Kehren übereinander, wie an der Passstraße
	func serpentines(n: int, up_: bool, surf := "snow") -> void:
		zone("kehren")
		var s := signf(heading) if absf(heading) > 8.0 else (1.0 if r.randf() < 0.5 else -1.0)
		var sg := 1.0 if up_ else -1.0
		var c := {"ramps": [], "turns": [], "up": up_, "from": segs.size()}
		put(90.0, 80.0 * s - heading, surf, 4.0 * sg)
		for k in n + 1:
			var l := rnd(112.0, 150.0)
			c.ramps.append(put(l, 0.0, surf, l * GRADE * sg))
			if k < n:
				c.turns.append(put(rnd(66.0, 70.0), -160.0 * s, surf, 3.0 * sg))
				s = -s
		c["to"] = segs.size()
		climbs.append(c)
		put(95.0, -heading * 0.85, surf, 3.0 * sg)

	func gorge_bridge(surf: String) -> void:
		if absf(heading) > 55.0:
			put(80.0, -heading * 0.4, surf)
		zone("bruecke")
		put(rnd(100.0, 125.0), 0.0, surf)

	func tunnel(surf := "snow", grade := 0.0) -> void:
		zone("tunnel")
		var l := rnd(85.0, 110.0)
		put(l, 0.0, surf, l * grade)
		bend(l, l + 10.0, 28.0, 45.0, surf, l * grade)
		put(60.0, 0.0, surf, 60.0 * grade)

	func lake(to_m: float, surf: String) -> void:
		zone("see")
		lake_h = snappedf(h, 0.5)
		var goal := length() + to_m
		while length() < goal:
			bend(85.0, 130.0, 35.0, 65.0, surf)
			if r.randf() < 0.6:
				flat_out(60.0, 140.0, surf)

	func dam() -> void:
		if absf(heading) > 20.0:
			put(80.0, -heading * 0.8, "snow")
		zone("mauer")
		put(rnd(200.0, 240.0), 0.0, "snow")

	func summit(surf := "snow") -> void:
		zone("alm")
		pass_at = segs.size()
		jumps.append(put(50.0, 0.0, surf, 3.6))
		put(95.0, 0.0, surf, -4.6)

	func finish_line(surf: String) -> void:
		zone("alm")
		bend(85.0, 100.0, 30.0, 50.0, surf)
		if absf(heading) > 30.0:
			put(95.0, -heading * 0.7, surf)
		put(rnd(190.0, 215.0), 0.0, surf)

	# --- Etappen ---

	## Zum Anfangen: Dorf, Wiesen, etwas Wald, kurz am Hang
	func alm() -> void:
		at_height(30.0)
		roam("dorf", 160.0, "snow")
		roam("alm", 850.0, "gravel", 0.025, 0.25)
		roam("wald", 550.0, "gravel", 0.02)
		roam("hang", 650.0, "snow", 0.03)
		roam("alm", 850.0, "gravel", -0.02, 0.3)
		roam("wald", 450.0, "mud", -0.02)
		roam("alm", 250.0, "gravel", -0.02, 0.2)
		finish_line("gravel")

	func joch() -> void:
		at_height(10.0)
		roam("wald", 380.0, "snow", 0.05)
		serpentines(3, true)
		roam("hang", 900.0, "snow", 0.04)
		summit()
		roam("hang", 850.0, "gravel", -0.05)
		roam("wald", 1050.0, "gravel", -0.045, 0.12)
		finish_line("gravel")

	func abfahrt() -> void:
		at_height(130.0)
		roam("alm", 280.0, "snow", -0.03)
		roam("hang", 950.0, "gravel", -0.04)
		serpentines(3, false)
		roam("wald", 680.0, "mud", -0.03)
		roam("hang", 650.0, "gravel", -0.03)
		roam("dorf", 180.0, "snow")
		roam("alm", 430.0, "gravel", -0.01, 0.4)
		finish_line("gravel")

	func klamm() -> void:
		at_height(20.0)
		roam("wald", 520.0, "gravel", 0.03)
		roam("klamm", 700.0, "gravel", 0.02)
		gorge_bridge("gravel")
		tunnel("gravel", 0.02)
		roam("hang", 550.0, "gravel", 0.03)
		roam("klamm", 500.0, "mud", 0.015)
		gorge_bridge("gravel")
		roam("wald", 750.0, "gravel", -0.03, 0.25)
		roam("alm", 200.0, "gravel", -0.02)
		finish_line("gravel")

	func stausee() -> void:
		at_height(30.0)
		roam("wald", 550.0, "snow", 0.055)
		tunnel("snow", 0.03)
		lake(950.0, "snow")
		dam()
		roam("hang", 750.0, "gravel", -0.045)
		roam("wald", 900.0, "gravel", -0.045, 0.15)
		roam("alm", 150.0, "gravel", -0.02, 0.3)
		finish_line("gravel")

	func steinbruch() -> void:
		at_height(25.0)
		roam("wald", 350.0, "gravel", 0.03)
		roam("bruch", 1400.0, "gravel", 0.0, 0.3)
		gorge_bridge("gravel")
		roam("wald", 700.0, "mud", 0.0)
		roam("bruch", 1000.0, "gravel", 0.0, 0.35)
		roam("alm", 250.0, "gravel", -0.02, 0.2)
		finish_line("gravel")

	## Finale, tagsüber über den Pass: fünf Kehren hinauf, Scheiteltunnel, Sprung am Tor, zwei Kehren hinunter
	func koenigspass() -> void:
		at_height(10.0)
		roam("wald", 150.0, "snow", 0.04)
		serpentines(5, true)
		roam("hang", 650.0, "snow", 0.03)
		tunnel("snow", 0.02)
		summit()
		roam("hang", 550.0, "gravel", -0.04)
		serpentines(2, false, "gravel")
		roam("wald", 650.0, "gravel", -0.045)
		finish_line("gravel")

	## Finale, letzte Etappe: durch Klamm und Stollen zur Staumauer, dann unter ihr die Kehren hinab ins Dorf
	func talsperre() -> void:
		at_height(75.0)
		roam("klamm", 650.0, "gravel", 0.03)
		gorge_bridge("gravel")
		tunnel("snow", 0.02)
		lake(700.0, "snow")
		dam()
		roam("hang", 450.0, "snow", -0.03)
		serpentines(3, false)
		roam("bruch", 650.0, "gravel", -0.02, 0.3)
		roam("dorf", 260.0, "snow")
		finish_line("snow")


static func _dress(r: RandomNumberGenerator, g: _Alp, tr: Dictionary) -> Dictionary:
	var p: PackedVector2Array = tr.p
	var total := float(p.size() - 1)
	var st: Array = tr.st
	var zones := []
	for k in g.marks.size():
		var from: float = st[g.marks[k][0]] if g.marks[k][0] < st.size() else total
		var to: float = st[g.marks[k + 1][0]] if k < g.marks.size() - 1 and g.marks[k + 1][0] < st.size() else total
		if to - from > 1.0:
			zones.append([from, to, g.marks[k][1]])
	zones.back()[1] = 1e6
	zones[0][0] = 0.0
	var low := INF
	for h: float in tr.h:
		low = minf(low, h)
	var alps := {"side": g.sea_side, "floor": low - FLOOR}
	if g.lake_h < INF:
		alps["lake"] = g.lake_h - LAKE_DEEP
	var def := {"length_km": "%.1f" % (total / 1000.0), "terrain": "open", "junction": -1, "layout": g.segs, "birch": 0.0,
		"meadows": zones.filter(func(z: Array) -> bool: return z[2] in ["alm", "dorf", "bruch"]).map(func(z: Array) -> Array: return [z[0], minf(z[1], total)]),
		"fences": [], "spectators": [], "hay": [], "houses": [], "props": [], "peaks": [], "rails": [], "walls": [], "valleys": [], "bare": [0.0, 0.0],
		"slope": true, "tree_line": 175.0, "start_height": g.start_height, "masts_to": 0.0, "zones": zones, "alps": alps, "arches": []}
	var at := func(d: float) -> String:
		for z: Array in zones:
			if d < float(z[1]):
				return z[2]
		return "alm"
	# Leitplanken auf der Talseite der Kehren, Böschung gegenüber (wie Daily._dress_hill)
	for c: Dictionary in g.climbs:
		for k in c.ramps.size():
			var ramp: int = c.ramps[k]
			var next: int = c.turns[k] if k < c.turns.size() else -1
			var before: int = c.turns[k - 1] if k > 0 else -1
			var valley := 0.0
			if c.up:
				valley = signf(g.segs[next][1]) if next >= 0 else -signf(g.segs[before][1])
				def.rails.append([ramp, 10.0, (next + 1) if next >= 0 else ramp + 1, 0.0, valley])
			else:
				valley = -signf(g.segs[next][1]) if next >= 0 else signf(g.segs[before][1])
				def.rails.append([before if before >= 0 else ramp, 10.0, ramp + 1, 0.0, valley])
			def.walls.append([ramp, 0.0, ramp + 1, 0.0, -valley])
		for k: int in c.turns:
			def.spectators.append([k, float(g.segs[k][0]) * 0.5, 18.0, 1 if float(g.segs[k][1]) > 0.0 else -1])
	for k in g.segs.size():
		var length := float(g.segs[k][0])
		var turn := float(g.segs[k][1])
		var z: String = at.call(float(st[k]) + length * 0.5)
		var out := 1.0 if turn > 0.0 else -1.0
		if z == "hang":   # am Abgrund: außen in Kurven meistens, auf Geraden manchmal
			if absf(turn) > 25.0 and out == g.sea_side and r.randf() < 0.88:
				def.rails.append([k, -8.0, k, length + 14.0, out])
			elif turn == 0.0 and r.randf() < 0.45:
				def.rails.append([k, 4.0, k, length - 4.0, g.sea_side])
		elif z in ["bruch", "klamm"] and absf(turn) > 62.0:
			def.hay.append([k, length * 0.55, 16.0, out])
		if k in g.jumps and z != "hang":
			def.spectators.append([k, 0.0, 24.0, -int(g.sea_side)])
	if g.pass_at >= 0:
		def.arches.append([float(st[g.pass_at]) + 34.0, "PASSHÖHE"])
	def["cones"] = g.sharp[0] if not g.sharp.is_empty() else 2
	# Startdorf
	tr["extra"] = [] as Array[Vector2]
	for s in range(0, 260, 6):
		tr.extra.append(p[-1] + tr.f[-1] * s)
	if r.randf() < 0.75:
		Daily._house(def, tr, r.randf_range(50.0, 90.0), 1.0 if r.randf() < 0.5 else -1.0, 47.0, "church")
	# Hohe Gipfel, vor allem gegenüber dem Tal, und ein paar jenseits davon
	for k in 6:
		def.peaks.append([total * (k + r.randf_range(0.0, 0.6)) / 6.0, -g.sea_side * r.randf_range(-20.0, 70.0), r.randf_range(1050.0, 1500.0), r.randf_range(520.0, 820.0)])
	# Kulisse fürs Menü und Platz für das Podest: Gerade mit Aussicht
	var best := 0.0
	for k in range(1, g.segs.size() - 1):
		var z: String = at.call(float(st[k]) + 20.0)
		var rank: float = {"alm": 40.0, "hang": 60.0, "dorf": 50.0, "see": 70.0, "wald": 0.0, "kehren": 10.0, "klamm": 20.0, "bruch": 40.0}.get(z, -500.0)
		if g.segs[k][1] == 0.0 and float(g.segs[k][0]) + rank > best and not k in g.jumps and not k - 1 in g.jumps:
			best = float(g.segs[k][0]) + rank
			def["menu_dist"] = float(st[k]) + float(g.segs[k][0]) * 0.5
	if not def.has("menu_dist"):
		def["menu_dist"] = total - 120.0
	return def

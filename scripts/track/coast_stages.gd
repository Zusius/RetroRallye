extends RefCounted
## Erzeugt die Etappen der Küste aus festen Startwerten. Grundlage sind die Bausteine der Tagesstrecke;
## dazu kommen Zonen (coast.gd) und eigene Untergründe (fünfter Wert im layout: sand, cobble, planks).
##
## Die Strecke läuft immer grob in eine Richtung (höchstens MAX_HEADING quer), damit das Meer auf einer
## Seite bleibt. Kehren gibt es trotzdem: von einem Anschlag zum anderen.

const Daily := preload("res://scripts/track/daily.gd")

const KINDS := ["klippe", "kehren", "hafen", "sumpf", "strand", "duenen", "bucht", "damm", "runde"]
const LAPS := 2
const MAX_HEADING := 78.0
const LENGTH := [4650.0, 5450.0]
const RUN_OUT := 270.0


static func make(kind: String, start: int) -> Dictionary:
	if kind == "runde":
		return _harbour_lap()
	var r := RandomNumberGenerator.new()
	r.seed = hash("kueste_" + kind) + start
	var g := _Shore.new(r)
	g.sea_side = 1.0 if r.randf() < 0.5 else -1.0
	g.call(kind)
	var tr := Daily._trace(g)
	if check(g, tr) != "":
		return {}
	var def := _dress(r, g, tr)
	def["seed"] = absi(hash(kind) + start) % 1000000 + 17
	return def


## Leer = in Ordnung, sonst der Grund
static func check(g: _Shore, tr: Dictionary) -> String:
	var p: PackedVector2Array = tr.p
	var n := p.size()
	if n - 1 < LENGTH[0] or n - 1 > LENGTH[1]:
		return "Länge"
	var prev := g.start_height
	for e: Array in g.segs:
		if absf(e[3] - prev) / float(e[0]) > 0.105:
			return "zu steil"
		if absf(deg_to_rad(e[1])) * 2.0 / float(e[0]) > 0.112:
			return "zu eng"
		prev = e[3]
	for i in range(0, n, 8):
		var k := i + 160
		while k < n:
			var d := p[i].distance_to(p[k])
			if d > 130.0:
				k += maxi(8, int(d - 130.0))
				continue
			if d < (44.0 if k - i < 330 else 85.0):
				return "zu nah"
			if absf(tr.h[i] - tr.h[k]) > d * 0.2:
				return "Absturz"
			k += 8
	return "" if Daily._ray_free(p, p[n - 1], tr.f[n - 1], RUN_OUT, n - 1, 65.0) else "Auslauf"


class _Shore extends Daily._Layout:
	var sea_side := 1.0
	var marks: Array = []            ## [Nummer des Segments, Zone]

	func zone(z: String) -> void:
		marks.append([segs.size(), z])

	func put(length: float, turn: float, surf: String, dh := 0.0, special := "") -> int:
		var k := add(length, turn, surf, dh)
		if special != "":
			segs[k].append(special)
		return k

	## Richtung, mit der die Strecke in der Spur bleibt
	func side(angle: float) -> float:
		var s := 1.0 if r.randf() < 0.5 else -1.0
		if absf(heading) > 25.0 and r.randf() < 0.75:
			s = -signf(heading)
		return s if absf(heading + s * angle) <= MAX_HEADING else -signf(heading)

	func bend(len_a: float, len_b: float, ang_a: float, ang_b: float, surf: String, dh := 0.0, special := "") -> int:
		var a := rnd(ang_a, ang_b)
		var s := side(a)
		if absf(heading + s * a) > MAX_HEADING:
			a = MAX_HEADING + absf(heading) - 1.0 if s != signf(heading) else 20.0
		var k := put(rnd(len_a, len_b), a * s, surf, dh, special)
		if absf(segs[k][1]) > 95.0:
			hairpins.append(k)
		elif absf(segs[k][1]) > 68.0:
			sharp.append(k)
		return k

	func flat_out(a: float, b: float, surf: String, dh := 0.0, special := "") -> int:
		return put(rnd(a, b), 0.0, surf, dh, special)

	func leap(surf: String, special := "", big := 1.0) -> void:
		var up_h := rnd(3.0, 4.0) * big
		jumps.append(put(rnd(45.0, 50.0), 0.0, surf, up_h, special))
		put(rnd(80.0, 100.0), 0.0, surf, -up_h, special)

	## Von Anschlag zu Anschlag: fast eine Kehre
	func swing(surf: String, dh := 0.0, special := "") -> void:
		if absf(heading) < 45.0:
			var s := 1.0 if r.randf() < 0.5 else -1.0
			put(rnd(75.0, 95.0), s * (70.0 - heading * s), surf, dh, special)
			flat_out(50.0, 80.0, surf, dh, special)
		hairpins.append(put(rnd(66.0, 74.0), -signf(heading) * rnd(136.0, 148.0), surf, dh * 0.5, special))
		flat_out(60.0, 100.0, surf, dh, special)

	## Auf eine Höhe fahren, höchstens 7,5 Prozent
	func climb(to: float, surf: String, special := "") -> void:
		while absf(to - h) > 1.0:
			var l := rnd(80.0, 120.0)
			var dh := clampf(to - h, -l * 0.075, l * 0.075)
			if r.randf() < 0.65:
				bend(l, l + 5.0, 35.0, 65.0, surf, dh, special)
			else:
				put(l, 0.0, surf, dh, special)

	func begin() -> void:
		start_height = 5.0
		h = 5.0
		zone("wiese")
		put(rnd(115.0, 135.0), 0.0, "snow")

	func finish_line(surf: String) -> void:
		zone("wiese")
		climb(5.0, surf)
		bend(85.0, 100.0, 30.0, 50.0, surf)
		if absf(heading) > 30.0:
			put(95.0, -heading * 0.7, surf)
		put(rnd(190.0, 215.0), 0.0, surf)

	func length() -> float:
		return segs.reduce(func(sum: float, e: Array) -> float: return sum + float(e[0]), 0.0)

	# --- Bausteine ---

	func cliff(to_m: float, surf: String, hard := false) -> void:
		zone("klippe")
		var goal := length() + to_m
		while length() < goal:
			var dh := clampf(rnd(22.0, 36.0) - h, -4.0, 4.0)
			if hard and r.randf() < 0.45:
				swing(surf, dh * 0.6)
			else:
				bend(75.0, 125.0, 45.0, 90.0, surf, dh)
				if r.randf() < 0.45:
					flat_out(50.0, 110.0, surf, dh * 0.5)
				elif r.randf() < 0.25 and not hard:
					leap(surf)

	func town(to_m: float) -> void:
		zone("dorf")
		var goal := length() + to_m
		while length() < goal:
			bend(65.0, 95.0, 25.0, 55.0, "snow", 0.0, "cobble")
			flat_out(45.0, 95.0, "snow", 0.0, "cobble")

	func harbour(to_m: float) -> void:
		zone("hafen")
		var goal := length() + to_m
		while length() < goal:
			flat_out(70.0, 170.0, "snow", 0.0, "cobble")
			var a := rnd(65.0, 88.0)
			if absf(heading) < 20.0:
				bend(55.0, 70.0, a - 10.0, a - 5.0, "snow", 0.0, "cobble")
			else:
				bend(55.0, 72.0, a, a + 5.0, "snow", 0.0, "cobble")

	func bog(to_m: float) -> void:
		zone("moor")
		var goal := length() + to_m
		var planks := true
		while length() < goal:
			var part := length() + rnd(260.0, 420.0)
			while length() < part:
				if planks:
					bend(60.0, 90.0, 40.0, 80.0, "gravel", 0.0, "planks")
					flat_out(45.0, 100.0, "gravel", 0.0, "planks")
				else:
					bend(50.0, 70.0, 55.0, 90.0, "mud")
					flat_out(45.0, 85.0, "mud")
			planks = not planks

	func sands(to_m: float) -> void:
		zone("strand")
		var goal := length() + to_m
		while length() < goal:
			bend(95.0, 150.0, 30.0, 65.0, "gravel", 0.0, "sand")
			if r.randf() < 0.6:
				flat_out(70.0, 170.0, "gravel", 0.0, "sand")

	func dunes(to_m: float) -> void:
		zone("duenen")
		var goal := length() + to_m
		while length() < goal:
			var dh := clampf(rnd(4.0, 11.0) - h, -4.0, 4.0)
			bend(70.0, 105.0, 45.0, 80.0, "gravel", dh, "sand")
			if r.randf() < 0.42:
				leap("gravel", "sand")
			elif r.randf() < 0.5:
				flat_out(45.0, 90.0, "gravel", 0.0, "sand")

	func causeway(to_m: float) -> void:
		var goal := length() + to_m
		if absf(heading) > 25.0:   # der Damm läuft grob die Küste entlang
			put(80.0, -heading * 0.8, "snow")
		zone("damm")
		while length() < goal:
			flat_out(90.0, 170.0, "snow")
			put(rnd(80.0, 110.0), rnd(16.0, 30.0) * (-signf(heading) if absf(heading) > 8.0 else 1.0), "snow")
		put(60.0, 0.0, "snow")

	func meadow(to_m: float, surf: String) -> void:
		zone("wiese")
		var goal := length() + to_m
		while length() < goal:
			bend(75.0, 120.0, 40.0, 75.0, surf, clampf(rnd(4.0, 9.0) - h, -3.0, 3.0))
			if r.randf() < 0.5:
				flat_out(50.0, 110.0, surf)
			elif r.randf() < 0.3:
				leap(surf)

	# --- Etappen ---

	func klippe() -> void:
		begin()
		climb(rnd(22.0, 26.0), "snow")
		cliff(1500.0, "snow")
		zone("wiese")
		bend(90.0, 110.0, 40.0, 60.0, "snow")
		cliff(1200.0, "gravel")
		zone("wiese")
		climb(6.0, "gravel")
		meadow(300.0, "gravel")
		finish_line("gravel")

	func kehren() -> void:
		begin()
		meadow(200.0, "gravel")
		climb(rnd(20.0, 24.0), "gravel")
		cliff(1500.0, "gravel", true)
		meadow(250.0, "gravel")
		zone("wiese")
		climb(24.0, "gravel")
		cliff(850.0, "gravel", true)
		zone("wiese")
		climb(6.0, "gravel")
		finish_line("gravel")

	func hafen() -> void:
		begin()
		bend(85.0, 105.0, 35.0, 50.0, "snow")
		climb(4.0, "snow")
		town(650.0)
		harbour(1150.0)
		town(350.0)
		zone("wiese")
		climb(14.0, "snow")
		bend(90.0, 110.0, 40.0, 60.0, "snow")
		climb(4.0, "snow")
		harbour(900.0)
		finish_line("snow")

	func sumpf() -> void:
		begin()
		meadow(550.0, "gravel")
		climb(4.0, "gravel")
		bog(1700.0)
		meadow(450.0, "gravel")
		climb(4.0, "gravel")
		bog(1000.0)
		meadow(200.0, "gravel")
		finish_line("gravel")

	func strand() -> void:
		begin()
		climb(4.0, "snow")
		town(300.0)
		sands(1250.0)
		zone("wiese")
		bend(85.0, 105.0, 35.0, 55.0, "snow")
		causeway(620.0)
		sands(1100.0)
		meadow(300.0, "gravel")
		finish_line("gravel")

	func duenen() -> void:
		begin()
		meadow(250.0, "gravel")
		dunes(1450.0)
		climb(4.0, "gravel", "sand")
		sands(600.0)
		dunes(1300.0)
		finish_line("gravel")

	func bucht() -> void:
		begin()
		climb(4.0, "snow")
		town(400.0)
		zone("wiese")
		climb(24.0, "snow")
		cliff(800.0, "gravel")
		zone("wiese")
		climb(4.0, "gravel")
		sands(650.0)
		zone("wiese")
		bend(85.0, 105.0, 35.0, 55.0, "snow")
		causeway(420.0)
		harbour(450.0)
		finish_line("snow")

	## Finale: von der Insel über den Damm ins Dorf, durchs Moor und im Matsch zum Ziel
	func damm() -> void:
		begin()
		meadow(520.0, "gravel")
		climb(4.0, "gravel")
		town(260.0)
		zone("wiese")
		put(70.0, -heading * 0.6, "snow")
		causeway(1050.0)
		town(420.0)
		zone("wiese")
		leap("gravel")
		climb(4.0, "gravel")
		bog(1150.0)
		zone("wiese")
		for k in 3:
			bend(52.0, 66.0, 65.0, 88.0, "mud")
			flat_out(45.0, 80.0, "mud")
		finish_line("mud")


# --- Hafenrunde -----------------------------------------------------------------

## Rundkurs durch den Hafen, von Hand entworfen: [Länge, Winkel, Untergrund, Höhe, Belag, Zone]. Nach LAPS
## Runden geht es an der ersten Kurve geradeaus ins Ziel. Länge null: wird so gewählt, dass sich der Kreis schließt.
const LAP := [
	[190.0, 0.0, "snow", 3.0, "cobble", "hafen"], [58.0, 88.0, "snow", 3.0, "cobble", "hafen"], [0.0, 0.0, "snow", 3.0, "cobble", "hafen"],
	[56.0, -75.0, "snow", 3.0, "cobble", "dorf"], [190.0, 0.0, "snow", 3.0, "cobble", "dorf"], [58.0, 70.0, "snow", 3.0, "cobble", "dorf"],
	[70.0, 0.0, "snow", 3.0, "cobble", "dorf"], [62.0, 62.0, "snow", 3.0, "cobble", "dorf"], [48.0, 0.0, "snow", 6.5, "", "wiese"],
	[90.0, 0.0, "snow", 3.0, "", "wiese"], [100.0, 40.0, "snow", 3.0, "", "wiese"], [0.0, 0.0, "snow", 3.0, "", "wiese"],
	[60.0, -65.0, "gravel", 3.0, "", "platz"], [58.0, 92.0, "gravel", 3.0, "", "platz"], [40.0, 0.0, "gravel", 3.0, "", "platz"],
	[60.0, 75.0, "gravel", 3.0, "", "platz"], [60.0, 0.0, "gravel", 3.0, "", "platz"], [54.0, -80.0, "snow", 3.0, "cobble", "hafen"],
	[54.0, 88.0, "snow", 3.0, "cobble", "hafen"], [54.0, -80.0, "snow", 3.0, "cobble", "hafen"], [54.0, 85.0, "snow", 3.0, "cobble", "hafen"],
	[70.0, 0.0, "snow", 3.0, "cobble", "hafen"], [68.0, -120.0, "snow", 3.0, "cobble", "hafen"], [90.0, 0.0, "snow", 3.0, "cobble", "hafen"],
	[100.0, 180.0, "snow", 3.0, "cobble", "hafen"], [130.0, 0.0, "snow", 3.0, "cobble", "hafen"],
]
const LAP_SEA := [0, 25]             ## nur diese Teile liegen am Wasser, alles andere landeinwärts


static func _harbour_lap() -> Dictionary:
	var lap := LAP.map(func(e: Array) -> Array: return e.slice(0, 5) if e[4] != "" else e.slice(0, 4))
	# Der Fehler am Ende hängt linear von den beiden offenen Geraden ab
	var a := 2
	var b := 11
	var base := _end_of(lap)
	lap[a][0] = 100.0
	var da := (_end_of(lap) - base) / 100.0
	lap[a][0] = 0.0
	lap[b][0] = 100.0
	var db := (_end_of(lap) - base) / 100.0
	var det := da.x * db.y - da.y * db.x
	lap[a][0] = (-base.x * db.y + base.y * db.x) / det
	lap[b][0] = (-da.x * base.y + da.y * base.x) / det
	var length := 0.0
	var zones := []
	for k in lap.size():
		var z := [length, length + lap[k][0], LAP[k][5]]
		if k < LAP_SEA[1] - 1 and k > LAP_SEA[0]:
			z.append(true)   # landeinwärts
		length += lap[k][0]
		if not zones.is_empty() and zones.back()[2] == z[2] and zones.back().size() == z.size():
			zones.back()[1] = length
		else:
			zones.append(z)
	var one := zones.duplicate(true)
	var layout := lap.duplicate(true)
	for n in range(1, LAPS):
		layout.append_array(lap.duplicate(true))
		for z: Array in one:
			var again := z.duplicate()
			again[0] += length * n
			again[1] += length * n
			zones.append(again)
	layout.append(lap[0].duplicate())   # noch einmal die Startgerade, dann geradeaus
	var fork := length * LAPS + float(lap[0][0])
	zones.append([length * LAPS, fork, "hafen"])
	layout.append([70.0, 0.0, "snow", 3.0, "cobble"])
	layout.append([200.0, 0.0, "snow", 3.0])
	zones.append([fork, 1e6, "platz"])
	return {"length_km": "%.1f" % ((fork + 270.0) / 1000.0), "terrain": "open", "junction": -1, "layout": layout, "birch": 0.1, "seed": 90210,
		"meadows": [[0.0, 1e5]], "fences": [], "spectators": [[9, 0.0, 24.0, 0], [24, 30.0, 26.0, -1], [4, 40.0, 1.0, 1]], "hay": [[24, 40.0, 34.0, 1.0], [22, 36.0, 22.0, -1.0]],
		"houses": [], "props": [], "peaks": [[200.0, 60.0, 1500.0, 420.0], [900.0, 20.0, 1500.0, 480.0]], "rails": [], "start_height": 3.0, "masts_to": 0.0,
		"zones": zones, "sea": {"side": 1.0, "level": 0.0, "axis": 0.0}, "lights": [[length * LAPS + 420.0, 120.0, true]], "cones": 22,
		"lap": length, "laps": LAPS, "lap_end": fork, "menu_dist": 75.0}


## Endpunkt eines Kurses ab Null, gerechnet wie in TrackBuilder._compute_centerline()
static func _end_of(segs: Array) -> Vector2:
	var p := Vector2.ZERO
	var a := 0.0
	for e: Array in segs:
		var n := maxi(1, roundi(e[0]))
		var ds: float = e[0] / n
		for k in n:
			a += deg_to_rad(e[1]) / maxf(e[0], 0.001) * (1.0 - cos(TAU * (k + 0.5) / n)) * ds
			p += Vector2(-sin(a), -cos(a)) * ds
	return p


static func _dress(r: RandomNumberGenerator, g: _Shore, tr: Dictionary) -> Dictionary:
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
	var def := {"length_km": "%.1f" % (total / 1000.0), "terrain": "open", "junction": -1, "layout": g.segs, "birch": 0.1,
		"meadows": zones.filter(func(z: Array) -> bool: return z[2] != "moor").map(func(z: Array) -> Array: return [z[0], minf(z[1], total)]), "fences": [], "spectators": [], "hay": [], "houses": [], "props": [], "peaks": [], "rails": [],
		"start_height": g.start_height, "masts_to": 0.0, "zones": zones, "sea": {"side": g.sea_side, "level": 0.0}, "lights": []}
	var at := func(d: float) -> String:
		for z: Array in zones:
			if d < float(z[1]):
				return z[2]
		return "wiese"
	# Zuschauer auf der Landseite; an der Klippe Leitplanken, wo es zum Meer hinausträgt
	for k in g.segs.size():
		var mid := float(st[k]) + float(g.segs[k][0]) * 0.5
		var z: String = at.call(mid)
		var out := 1.0 if float(g.segs[k][1]) > 0.0 else -1.0
		var tight := absf(g.segs[k][1]) > 60.0
		if z == "klippe" and absf(g.segs[k][1]) > 30.0 and out == g.sea_side and r.randf() < 0.85:
			def.rails.append([k, -8.0, k, float(g.segs[k][0]) + 14.0, out])
		elif z == "hafen" and tight:
			def.hay.append([k, float(g.segs[k][0]) * 0.55, 20.0, out])
		if k in g.jumps and z in ["wiese", "duenen", "klippe"]:
			def.spectators.append([k, 0.0, 24.0, -int(g.sea_side)])
		elif k in g.hairpins and z in ["wiese", "klippe"]:
			def.spectators.append([k, float(g.segs[k][0]) * 0.5, 22.0, -int(g.sea_side)])
	def["cones"] = g.hairpins[0] if not g.hairpins.is_empty() else (g.sharp[0] if not g.sharp.is_empty() else 2)
	# Start- und Zieldorf auf der Landseite
	tr["extra"] = [] as Array[Vector2]
	for s in range(0, 260, 6):
		tr.extra.append(p[-1] + tr.f[-1] * s)
	var kinds := ["house", "barn", "house"]
	for side: float in [1.0, -1.0]:
		var d := r.randf_range(30.0, 42.0)
		while d < float(g.segs[0][0]) - 5.0:
			Daily._house(def, tr, d, side, r.randf_range(21.0, 25.0), kinds[r.randi_range(0, 2)])
			d += r.randf_range(30.0, 40.0)
	for k in 5:
		def.peaks.append([total * (k + r.randf_range(0.0, 0.6)) / 5.0, -g.sea_side * r.randf_range(10.0, 60.0), r.randf_range(1300.0, 1600.0), r.randf_range(380.0, 560.0)])
	# Leuchtturm an der ersten Klippe oder am Strand, sonst auf einer Insel draußen
	var lit := false
	for z: Array in zones:
		if z[2] in ["klippe", "strand"] and float(z[1]) < 1e5 and float(z[1]) - float(z[0]) > 300.0 and not lit:
			def.lights.append([lerpf(z[0], z[1], r.randf_range(0.45, 0.7)), r.randf_range(36.0, 46.0), z[2] == "klippe"])
			lit = true
		elif z[2] == "damm":
			def.lights.append([float(z[1]) - 20.0, 62.0, true])
			lit = true
	# Kulisse fürs Menü und Platz für das Podest: längste Gerade mit Aussicht
	var best := 0.0
	for k in range(1, g.segs.size() - 1):
		var z: String = at.call(float(st[k]) + 20.0)
		var rank: float = {"strand": 60.0, "hafen": 50.0, "dorf": 40.0, "klippe": 30.0, "moor": 40.0, "wiese": 0.0, "duenen": 45.0, "damm": -200.0}[z]
		if g.segs[k][1] == 0.0 and float(g.segs[k][0]) + rank > best and not k in g.jumps and not k - 1 in g.jumps:
			best = float(g.segs[k][0]) + rank
			def["menu_dist"] = float(st[k]) + float(g.segs[k][0]) * 0.5
	if not def.has("menu_dist"):
		def["menu_dist"] = total - 120.0
	return def

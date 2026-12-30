extends RefCounted
## Erzeugt die Etappen der Wüste aus festen Startwerten, mit den Bausteinen von Küste, Gebirge und Norden
## und den Zonen aus desert.gd. Piste, Fels und Salz sind eigene Untergründe (fünfter Wert im layout).
##
## durchquerung ist die freie Fahrt des Marathons (free, waypoints): Zwischen zwei Wegpunkten macht die feste
## Talsohle einen Bogen, siehe detour().

const Daily := preload("res://scripts/track/daily.gd")
const AlpsStages := preload("res://scripts/track/alps_stages.gd")
const NorthStages := preload("res://scripts/track/north_stages.gd")

const KINDS := ["duenenmeer", "felsschlucht", "salzfahrt", "palmenhain", "ruinenfeld", "karawane", "durchquerung", "wuestennacht"]
const FREE_LENGTH := [8000.0, 9800.0]


static func make(kind: String, start: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash("wueste_" + kind) + start
	var g := _Dry.new(r)
	g.sea_side = 1.0 if r.randf() < 0.5 else -1.0
	g.call(kind)
	var tr := Daily._trace(g)
	if check(g, tr) != "":
		return {}
	var def := _dress(r, g, tr)
	def["seed"] = absi(hash(kind) + start) % 1000000 + 17
	return def


static func check(g: _Dry, tr: Dictionary) -> String:
	if g.waypoints.is_empty():
		return AlpsStages.check(g, tr)
	var p: PackedVector2Array = tr.p
	var n := p.size()
	if n - 1 < FREE_LENGTH[0] or n - 1 > FREE_LENGTH[1]:
		return "Länge"
	for i in range(0, n, 20):   # sonst wüsste man nicht, zu welchem Stück ein Platz dazwischen gehört
		for k in range(i + 1400, n, 20):
			if p[i].distance_to(p[k]) < 620.0:
				return "zu nah"
	return ""


class _Dry extends NorthStages._Far:
	var waypoints: Array[int] = []       ## Segmente, an deren Anfang ein Wegpunkt steht

	func set_out(z: String, special: String) -> void:
		start_height = 14.0
		h = 14.0
		zone(z)
		put(rnd(115.0, 135.0), 0.0, "gravel", 0.0, special)

	## Kurven und Geraden; lens und angs = [von, bis] einer Kurve, leaps und runs = wie oft ein Sprung oder eine Gerade folgt
	func trail(z: String, to_m: float, special: String, lens: Array, angs: Array, leaps := 0.0, runs := 0.55, run: Array = [50.0, 120.0]) -> void:
		zone(z)
		var goal := length() + to_m
		while length() < goal:
			var l := rnd(lens[0], lens[1])
			bend(l, l + 2.0, angs[0], angs[1], "gravel", clampf(rnd(8.0, 20.0) - h, -l * 0.045, l * 0.045), special)
			var roll := r.randf()
			if roll < leaps:
				leap("gravel", special, rnd(0.9, 1.15))
			elif roll < leaps + runs:
				flat_out(run[0], run[1], "gravel", 0.0, special)

	## Über die Kämme: rauf, Luft, runter, dazwischen Bögen durch die Mulden
	func crests(to_m: float) -> void:
		zone("sandmeer")
		var goal := length() + to_m
		while length() < goal:
			var soft := "sand" if r.randf() < 0.45 else "piste"
			for k in r.randi_range(2, 3):
				var l := rnd(80.0, 120.0)
				bend(l, l + 2.0, 45.0, 82.0, "gravel", clampf((22.0 if h < 14.0 else 8.0) - h, -l * 0.06, l * 0.06), soft)
			if r.randf() < 0.6:
				leap("gravel", soft, rnd(1.0, 1.25))
			else:
				flat_out(50.0, 110.0, "gravel", 0.0, soft)

	## Eng zwischen den Wänden, manchmal fast eine Kehre
	func gulch(to_m: float) -> void:
		zone("canyon")
		var goal := length() + to_m
		while length() < goal:
			var l := rnd(64.0, 105.0)
			if r.randf() < 0.18:
				swing("gravel", rnd(-2.0, 2.0), "fels")
			else:
				bend(l, l + 2.0, 48.0, 88.0, "gravel", clampf(rnd(8.0, 24.0) - h, -l * 0.05, l * 0.05), "fels")
			if r.randf() < 0.5:
				flat_out(45.0, 105.0, "gravel", 0.0, "fels")

	## Vollgas: das Salz ist ganz eben, ab und zu biegt die Spur scharf ab
	func salt(to_m: float) -> void:
		zone("salz")
		var goal := length() + to_m
		while length() < goal:
			if r.randf() < 0.3:
				bend(75.0, 95.0, 70.0, 90.0, "gravel", 0.0, "salz")
			else:
				bend(130.0, 190.0, 30.0, 60.0, "gravel", 0.0, "salz")
			flat_out(120.0, 260.0, "gravel", 0.0, "salz")

	func finish_at(z: String, special: String) -> void:
		zone(z)
		bend(90.0, 105.0, 30.0, 50.0, "gravel", 0.0, special)
		if absf(heading) > 30.0:
			put(95.0, -heading * 0.7, "gravel", 0.0, special)
		put(rnd(190.0, 215.0), 0.0, "gravel", 0.0, special)

	# --- Etappen ---

	func duenenmeer() -> void:
		set_out("biwak", "piste")
		trail("steinfeld", 250.0, "piste", [80.0, 110.0], [40.0, 65.0])
		crests(1900.0)
		trail("oase", 260.0, "sand", [75.0, 100.0], [40.0, 65.0])
		crests(1750.0)
		finish_at("biwak", "piste")

	func felsschlucht() -> void:
		set_out("lehmdorf", "piste")
		trail("steinfeld", 300.0, "piste", [80.0, 110.0], [40.0, 70.0], 0.2)
		gulch(1300.0)
		trail("steinfeld", 650.0, "piste", [75.0, 115.0], [45.0, 80.0], 0.35)
		gulch(1350.0)
		trail("steinfeld", 330.0, "piste", [80.0, 110.0], [40.0, 70.0], 0.3)
		finish_at("biwak", "piste")

	func salzfahrt() -> void:
		set_out("biwak", "piste")
		trail("steinfeld", 420.0, "piste", [80.0, 115.0], [45.0, 75.0], 0.25)
		salt(1700.0)
		crests(650.0)
		salt(1150.0)
		trail("steinfeld", 250.0, "piste", [80.0, 110.0], [40.0, 70.0])
		finish_at("biwak", "piste")

	## Zum Anfangen: Palmen, zwei Lehmdörfer, dazwischen flache Dünen
	func palmenhain() -> void:
		set_out("lehmdorf", "sand")
		trail("lehmdorf", 140.0, "sand", [70.0, 95.0], [35.0, 55.0])
		trail("oase", 750.0, "piste", [80.0, 115.0], [40.0, 72.0], 0.12)
		crests(900.0)
		trail("oase", 480.0, "sand", [80.0, 110.0], [40.0, 70.0])
		trail("lehmdorf", 260.0, "sand", [65.0, 90.0], [40.0, 62.0])
		trail("steinfeld", 900.0, "piste", [75.0, 115.0], [45.0, 78.0], 0.3)
		trail("oase", 330.0, "sand", [80.0, 110.0], [40.0, 65.0])
		finish_at("lehmdorf", "sand")

	func ruinenfeld() -> void:
		set_out("biwak", "piste")
		trail("steinfeld", 520.0, "piste", [75.0, 110.0], [45.0, 80.0], 0.3)
		trail("ruinen", 650.0, "sand", [70.0, 100.0], [45.0, 78.0], 0.0, 0.6)
		crests(900.0)
		trail("ruinen", 700.0, "piste", [70.0, 100.0], [45.0, 80.0], 0.0, 0.6)
		trail("steinfeld", 950.0, "piste", [75.0, 115.0], [45.0, 82.0], 0.35)
		finish_at("ruinen", "sand")

	## Von allem etwas, auf den Spuren der Kamele
	func karawane() -> void:
		set_out("lehmdorf", "sand")
		trail("steinfeld", 480.0, "piste", [80.0, 115.0], [45.0, 75.0], 0.25)
		crests(850.0)
		gulch(650.0)
		trail("oase", 330.0, "sand", [80.0, 110.0], [40.0, 65.0])
		salt(650.0)
		trail("steinfeld", 600.0, "piste", [75.0, 115.0], [45.0, 80.0], 0.35)
		finish_at("biwak", "piste")

	## Finale, letzte Etappe: im Dunkeln aus dem Biwak, Oase, Schlucht; am Ende geht im Sandsturm die Sonne auf
	func wuestennacht() -> void:
		set_out("biwak", "piste")
		crests(700.0)
		trail("oase", 350.0, "sand", [80.0, 110.0], [40.0, 68.0])
		trail("steinfeld", 500.0, "piste", [80.0, 115.0], [45.0, 78.0], 0.3)
		gulch(850.0)
		trail("ruinen", 650.0, "sand", [70.0, 100.0], [45.0, 78.0], 0.0, 0.6)
		crests(750.0)
		finish_at("lehmdorf", "sand")

	# --- Freie Fahrt ---

	func way(length_m: float, turn: float, up_ := 0.0) -> void:
		put(length_m, turn, "gravel", up_, "piste")

	func waypoint() -> void:
		way(40.0, 0.0)
		waypoints.append(segs.size())
		way(60.0, 0.0)

	## Bogen um eine Düne: rund ein Fünftel länger als der gerade Weg obendrüber
	func detour(s: float, a := 64.0, l := 290.0) -> void:
		way(135.0, a * s, rnd(-2.0, 2.0))
		way(l, -2.0 * a * s, rnd(-3.0, 3.0))
		way(135.0, a * s, rnd(-2.0, 2.0))

	## 8 Wegpunkte, etwa 9 km. Umweg auf festem Sand oder kurz durch die Dünen, einmal über den höchsten Kamm,
	## Vollgas über das Salz, Ziel am Biwak.
	func durchquerung() -> void:
		var s := sea_side
		set_out("biwak", "piste")
		zone("steinfeld")
		way(210.0, 38.0 * s, 2.0)
		way(280.0, -62.0 * s, -3.0)
		way(180.0, 24.0 * s, 2.0)
		waypoint()
		zone("sandmeer")
		detour(s)
		waypoint()
		way(170.0, -24.0 * s, 9.0)          # hinauf auf den höchsten Kamm
		way(270.0, 46.0 * s, 20.0)
		way(120.0, -22.0 * s, 9.0)
		waypoint()
		way(150.0, 14.0 * s, -11.0)
		way(300.0, -30.0 * s, -21.0)
		way(120.0, 16.0 * s, -6.0)
		detour(-s, 64.0, 280.0)
		waypoint()
		zone("oase")
		way(200.0, 28.0 * s, 14.0 - h if absf(14.0 - h) < 12.0 else 0.0)
		way(230.0, -30.0 * s)
		waypoint()
		zone("steinfeld")
		way(160.0, 12.0 * s, 14.0 - h)
		zone("salz")
		for e: Array in [[420.0, 0.0], [380.0, -16.0], [480.0, 0.0], [380.0, 14.0], [420.0, 0.0]]:
			put(e[0], e[1] * s, "gravel", 0.0, "salz")
		waypoints.append(segs.size())
		put(80.0, 0.0, "gravel", 0.0, "salz")
		zone("steinfeld")
		way(230.0, -34.0 * s, 3.0)
		way(290.0, 58.0 * s, 4.0)
		way(190.0, -26.0 * s, -3.0)
		waypoint()
		zone("sandmeer")
		detour(-s, 64.0, 300.0)
		way(110.0, 0.0)
		detour(s, 60.0, 260.0)
		waypoint()
		zone("biwak")
		way(200.0, -22.0 * s)
		way(180.0, 20.0 * s)
		put(210.0, 0.0, "gravel", 0.0, "piste")


static func _dress(r: RandomNumberGenerator, g: _Dry, tr: Dictionary) -> Dictionary:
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
	var def := {"length_km": "%.1f" % (total / 1000.0), "terrain": "open", "junction": -1, "layout": g.segs, "birch": 0.0, "meadows": [],
		"fences": [], "spectators": [], "hay": [], "houses": [], "props": [], "peaks": [], "rails": [], "walls": [], "valleys": [], "bare": [0.0, 0.0],
		"slope": true, "tree_line": 900.0, "start_height": g.start_height, "masts_to": 0.0, "zones": zones, "desert": true, "alps": {"side": g.sea_side, "floor": low - 26.0}, "arches": []}
	if not g.waypoints.is_empty():
		def["free"] = true
		def["waypoints"] = g.waypoints.map(func(k: int) -> float: return float(st[k]))
	var at := func(d: float) -> String:
		for z: Array in zones:
			if d < float(z[1]):
				return z[2]
		return "steinfeld"
	for k in g.segs.size() if g.waypoints.is_empty() else 0:
		var length := float(g.segs[k][0])
		var turn := float(g.segs[k][1])
		var z: String = at.call(float(st[k]) + length * 0.5)
		var out := 1 if turn > 0.0 else -1
		if z == "canyon":
			continue
		if absf(turn) > 95.0 or absf(turn) > 72.0 and r.randf() < 0.3:
			def.spectators.append([k, length * 0.5, 20.0, out])
		if k in g.jumps:
			def.spectators.append([k, 0.0, 24.0, int(g.sea_side)])
	def["cones"] = g.sharp[0] if not g.sharp.is_empty() else 2
	for k in 6:
		def.peaks.append([total * (k + r.randf_range(0.0, 0.6)) / 6.0, (1.0 if k % 2 else -1.0) * r.randf_range(10.0, 80.0), r.randf_range(1150.0, 1600.0), r.randf_range(280.0, 520.0)])
	# Kulisse fürs Menü und Platz für das Podest: Gerade mit Aussicht
	var best := -INF
	def["menu_dist"] = total - 120.0
	for k in range(1, g.segs.size() - 1):
		var z: String = at.call(float(st[k]) + 20.0)
		var rank: float = {"biwak": 50.0, "lehmdorf": 60.0, "oase": 50.0, "sandmeer": 40.0, "ruinen": 60.0, "salz": 20.0, "steinfeld": 10.0}.get(z, -500.0)
		if g.segs[k][1] == 0.0 and minf(g.segs[k][0], 140.0) + rank > best and float(g.segs[k][0]) > 45.0 and not k in g.jumps and not k - 1 in g.jumps:
			best = minf(g.segs[k][0], 140.0) + rank
			def["menu_dist"] = float(st[k]) + minf(float(g.segs[k][0]) * 0.5, 100.0)
	return def

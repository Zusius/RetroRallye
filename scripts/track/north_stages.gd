extends RefCounted
## Erzeugt die Etappen des Nordens aus festen Startwerten, mit den Bausteinen von Küste und Gebirge
## und den Zonen aus north.gd. Eis und Lava-Asche sind eigene Untergründe (fünfter Wert im layout).
## Die Eisrunde ist wie die Hafenrunde ein Rundkurs von Hand, siehe LAP.

const Daily := preload("res://scripts/track/daily.gd")
const CoastStages := preload("res://scripts/track/coast_stages.gd")
const AlpsStages := preload("res://scripts/track/alps_stages.gd")

const KINDS := ["nordwald", "seenkette", "gletscherweg", "sturmfeld", "feuerland", "feuereis", "eisrunde"]
const LAPS := 2


static func make(kind: String, start: int) -> Dictionary:
	if kind == "eisrunde":
		return _ice_lap()
	var r := RandomNumberGenerator.new()
	r.seed = hash("norden_" + kind) + start
	var g := _Far.new(r)
	g.sea_side = 1.0 if r.randf() < 0.5 else -1.0
	g.call(kind)
	var tr := Daily._trace(g)
	if AlpsStages.check(g, tr) != "":
		return {}
	var def := _dress(r, g, tr)
	def["seed"] = absi(hash(kind) + start) % 1000000 + 17
	return def


class _Far extends AlpsStages._Alp:

	func depart(z: String, special := "") -> void:
		start_height = 14.0
		h = 14.0
		zone(z)
		put(rnd(115.0, 135.0), 0.0, "snow", 0.0, special)

	## Über den See: weite Bögen, lange Geraden, manchmal eine Kehre. Das Eis ist ganz eben.
	func lake_run(to_m: float) -> void:
		zone("eis")
		var goal := length() + to_m
		while length() < goal:
			if r.randf() < 0.24:
				swing("snow", 0.0, "ice")
			else:
				bend(95.0, 150.0, 50.0, 100.0, "snow", 0.0, "ice")
				if r.randf() < 0.55:
					flat_out(70.0, 170.0, "snow", 0.0, "ice")

	## Gletscher mit einer Eishöhle in der Mitte
	func glacier(to_m: float, grade := 0.0) -> void:
		var half := to_m * 0.5 - 40.0
		for part in 2:
			zone("gletscher")
			var goal := length() + half
			while length() < goal:
				var l := rnd(80.0, 120.0)
				bend(l, l + 2.0, 40.0, 72.0, "snow", l * grade, "ice")
				if r.randf() < 0.5:
					flat_out(45.0, 90.0, "snow", 0.0, "ice")
			if part == 0:
				zone("eistor")
				put(30.0, 0.0, "snow", 0.0, "ice")
				put(rnd(60.0, 75.0), side(24.0) * rnd(16.0, 24.0), "snow", 0.0, "ice")
				put(25.0, 0.0, "snow", 0.0, "ice")

	func walls(to_m: float) -> void:
		zone("wehe")
		var goal := length() + to_m
		while length() < goal:
			bend(85.0, 125.0, 45.0, 80.0, "snow", rnd(-1.5, 1.5))
			if r.randf() < 0.55:
				flat_out(50.0, 110.0, "snow")

	func fire(to_m: float) -> void:
		zone("lava")
		var goal := length() + to_m
		while length() < goal:
			bend(75.0, 115.0, 42.0, 82.0, "gravel", rnd(-1.0, 1.0), "ash")
			var roll := r.randf()
			if roll < 0.24:
				leap("gravel", "ash", 0.9)
			elif roll < 0.65:
				flat_out(50.0, 120.0, "gravel", 0.0, "ash")

	func arrive(z: String, surf := "snow", special := "") -> void:
		zone(z)
		bend(90.0, 105.0, 30.0, 50.0, surf, 0.0, special)
		if absf(heading) > 30.0:
			put(95.0, -heading * 0.7, surf, 0.0, special)
		put(rnd(190.0, 215.0), 0.0, surf, 0.0, special)

	# --- Etappen ---

	## Zum Anfangen: Dorf, viel Wald, ein kurzes Stück See
	func nordwald() -> void:
		depart("norddorf")
		roam("norddorf", 120.0, "snow")
		roam("taiga", 1150.0, "snow", 0.012, 0.12)
		lake_run(450.0)
		roam("taiga", 850.0, "gravel", 0.01, 0.22)
		roam("fjell", 700.0, "snow", 0.0, 0.3)
		roam("taiga", 650.0, "gravel", -0.012, 0.1)
		arrive("norddorf")

	## Von See zu See
	func seenkette() -> void:
		depart("norddorf")
		roam("taiga", 260.0, "snow")
		lake_run(1250.0)
		roam("taiga", 280.0, "snow", 0.0, 0.3)
		lake_run(1050.0)
		roam("fjell", 300.0, "snow", 0.0, 0.4)
		lake_run(750.0)
		arrive("eis", "snow", "ice")

	func gletscherweg() -> void:
		depart("norddorf")
		roam("fjell", 480.0, "snow", 0.05)
		glacier(820.0, 0.03)
		roam("fjell", 380.0, "snow", 0.02, 0.3)
		glacier(900.0, -0.02)
		roam("fjell", 350.0, "snow", -0.03)
		roam("taiga", 850.0, "snow", -0.025, 0.12)
		arrive("taiga")

	func sturmfeld() -> void:
		depart("norddorf")
		roam("fjell", 420.0, "snow", 0.03)
		walls(950.0)
		roam("fjell", 480.0, "snow", 0.0, 0.4)
		walls(1000.0)
		roam("fjell", 250.0, "snow", -0.02, 0.3)
		roam("taiga", 650.0, "gravel", -0.015, 0.15)
		arrive("taiga")

	func feuerland() -> void:
		depart("fjell")
		roam("fjell", 330.0, "snow", 0.02)
		fire(1350.0)
		roam("taiga", 260.0, "snow", 0.0, 0.2)
		lake_run(420.0)
		roam("fjell", 200.0, "snow", 0.0)
		fire(1150.0)
		arrive("fjell")

	## Finale, letzte Etappe: Start auf dem Eis, zwischen Schneewänden hinauf, durchs Lavafeld ins Dorf
	func feuereis() -> void:
		depart("eis", "ice")
		lake_run(900.0)
		roam("fjell", 300.0, "snow", 0.03, 0.4)
		walls(900.0)
		roam("fjell", 130.0, "snow", 0.0)
		fire(1500.0)
		roam("taiga", 180.0, "snow", -0.01)
		roam("norddorf", 200.0, "snow", 0.0)
		arrive("norddorf")


# --- Eisrunde -------------------------------------------------------------------

## Zwei Runden auf dem See, Start und Ziel im Dorf am Ufer: [Länge, Winkel, Zone]. Auf dem See ist die Straße
## blankes Eis. Länge null: wird so gewählt, dass sich der Kreis schließt.
const LAP := [
	[143.0, 0.0, "norddorf"], [80.0, 48.0, "norddorf"], [0.0, 0.0, "eis"], [97.0, -72.0, "eis"], [101.0, 78.0, "eis"], [59.0, 0.0, "eis"],
	[92.0, -50.0, "eis"], [109.0, 86.0, "taiga"], [76.0, 0.0, "taiga"], [92.0, 90.0, "eis"], [0.0, 0.0, "eis"], [88.0, 58.0, "eis"], [42.0, 0.0, "eis"], [92.0, -58.0, "eis"], [92.0, 62.0, "eis"], [50.0, 0.0, "eis"],
	[77.0, -140.0, "eis"], [67.0, 0.0, "eis"], [91.0, 158.0, "eis"], [118.0, 0.0, "eis"], [101.0, -60.0, "eis"], [97.0, 80.0, "eis"], [50.0, 0.0, "eis"],
	[80.0, 80.0, "norddorf"], [59.0, 0.0, "norddorf"],
]
const HIGH := 12.0


static func _ice_lap(table := LAP) -> Dictionary:
	var lap := table.map(func(e: Array) -> Array: return [e[0], e[1], "snow", HIGH, "ice"] if e[2] == "eis" else [e[0], e[1], "snow", HIGH])
	# Der Fehler am Ende hängt linear von den beiden offenen Geraden ab
	var open := range(lap.size()).filter(func(k: int) -> bool: return float(lap[k][0]) == 0.0)
	var a: int = open[0]
	var b: int = open[1]
	var base := CoastStages._end_of(lap)
	lap[a][0] = 100.0
	var da := (CoastStages._end_of(lap) - base) / 100.0
	lap[a][0] = 0.0
	lap[b][0] = 100.0
	var db := (CoastStages._end_of(lap) - base) / 100.0
	var det := da.x * db.y - da.y * db.x
	lap[a][0] = (-base.x * db.y + base.y * db.x) / det
	lap[b][0] = (-da.x * base.y + da.y * base.x) / det
	var length := 0.0
	var zones := []
	for k in lap.size():
		length += lap[k][0]
		if not zones.is_empty() and zones.back()[2] == table[k][2]:
			zones.back()[1] = length
		else:
			zones.append([length - float(lap[k][0]), length, table[k][2]])
	var one := zones.duplicate(true)
	var layout := lap.duplicate(true)
	for n in range(1, LAPS):
		layout.append_array(lap.duplicate(true))
		for z: Array in one:
			zones.append([z[0] + length * n, z[1] + length * n, z[2]])
	layout.append(lap[0].duplicate())   # noch einmal die Startgerade, dann geradeaus
	var fork := length * LAPS + float(lap[0][0])
	layout.append([70.0, 0.0, "snow", HIGH])
	layout.append([200.0, 0.0, "snow", HIGH])
	zones.append([length * LAPS, 1e6, "norddorf"])
	return {"length_km": "%.1f" % ((fork + 270.0) / 1000.0), "terrain": "open", "junction": -1, "layout": layout, "birch": 0.0, "seed": 70410,
		"meadows": [], "fences": [], "spectators": [[13, 46.0, 30.0, 1], [15, 54.0, 30.0, -1], [6, 20.0, 20.0, 0]], "hay": [],
		"houses": [], "props": [], "peaks": [[200.0, 60.0, 1500.0, 480.0], [900.0, 20.0, 1500.0, 560.0], [1500.0, 120.0, 1500.0, 420.0]], "rails": [], "walls": [], "valleys": [], "bare": [0.0, 0.0],
		"slope": true, "tree_line": 175.0, "start_height": HIGH, "masts_to": 0.0, "arches": [],
		"zones": zones, "north": true, "alps": {"side": 1.0, "floor": HIGH - 40.0}, "cones": 13,
		"lap": length, "laps": LAPS, "lap_end": fork, "menu_dist": 80.0}


static func _dress(r: RandomNumberGenerator, g: _Far, tr: Dictionary) -> Dictionary:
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
		"slope": true, "tree_line": 175.0, "start_height": g.start_height, "masts_to": 0.0, "zones": zones, "north": true, "alps": {"side": g.sea_side, "floor": low - 26.0}, "arches": []}
	var at := func(d: float) -> String:
		for z: Array in zones:
			if d < float(z[1]):
				return z[2]
		return "taiga"
	for k in g.segs.size():
		var length := float(g.segs[k][0])
		var turn := float(g.segs[k][1])
		var z: String = at.call(float(st[k]) + length * 0.5)
		var out := 1 if turn > 0.0 else -1
		if z in ["wehe", "eistor"]:
			continue
		if absf(turn) > 95.0 or absf(turn) > 70.0 and r.randf() < 0.3:
			def.spectators.append([k, length * 0.5, 20.0, out])
		if k in g.jumps:
			def.spectators.append([k, 0.0, 24.0, int(g.sea_side)])
		if z == "lava" and absf(turn) > 66.0:
			def.hay.append([k, length * 0.55, 14.0, float(out)])
	def["cones"] = g.sharp[0] if not g.sharp.is_empty() else 2
	tr["extra"] = [] as Array[Vector2]
	for s in range(0, 260, 6):
		tr.extra.append(p[-1] + tr.f[-1] * s)
	if at.call(60.0) == "norddorf" and r.randf() < 0.8:
		Daily._house(def, tr, r.randf_range(50.0, 90.0), 1.0 if r.randf() < 0.5 else -1.0, 47.0, "church")
	for k in 6:
		def.peaks.append([total * (k + r.randf_range(0.0, 0.6)) / 6.0, (1.0 if k % 2 else -1.0) * r.randf_range(10.0, 80.0), r.randf_range(1150.0, 1600.0), r.randf_range(380.0, 700.0)])
	# Kulisse fürs Menü und Platz für das Podest: Gerade mit Aussicht
	var best := 0.0
	for k in range(1, g.segs.size() - 1):
		var z: String = at.call(float(st[k]) + 20.0)
		var rank: float = {"norddorf": 60.0, "eis": 40.0, "taiga": 30.0, "fjell": 40.0, "lava": 50.0}.get(z, -500.0)
		if g.segs[k][1] == 0.0 and float(g.segs[k][0]) + rank > best and not k in g.jumps and not k - 1 in g.jumps:
			best = float(g.segs[k][0]) + rank
			def["menu_dist"] = float(st[k]) + float(g.segs[k][0]) * 0.5
	if not def.has("menu_dist"):
		def["menu_dist"] = total - 120.0
	return def

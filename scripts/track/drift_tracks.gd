extends RefCounted
## Rennstrecken des Drift-Modus: geschlossene Runden ohne lange Gerade, damit man eine ganze Runde quer
## durchfahren kann. Gebaut werden sie vom TrackBuilder, Kulisse und Fahrbahn kommen aus circuit.gd.
##
## layout: [Länge m, Winkel Grad (+ = links), Höhe am Ende m]. Die beiden Geraden mit Länge null werden so gewählt,
## dass sich der Kreis schließt; ein kleiner Rest im Winkel verteilt sich auf alle Kurven.

const CoastStages := preload("res://scripts/track/coast_stages.gd")
const LAPS := 2
const ZONE_MIN := 60.0               ## Kurven ab diesem Winkel haben eine Driftzone (Grad)

const LIST := {
	"d_ring": {
		"title": "KLASSISCHER RUNDKURS", "weather": "sommer", "kind": "rundkurs", "seed": 5207, "width": 13.0, "level": "LEICHT", "apron": 9.0,
		"text": ["BREIT UND SCHNELL, VERZEIHT VIEL", "KIESBETTEN VOR DEN REIFEN"],
		"layout": [
			[24.0, 0.0, 6.00], [71.6, -74.7, 6.13], [8.1, 0.0, 6.19], [82.9, 57.1, 7.36], [5.0, 0.0, 7.45], [105.2, 77.0, 9.52],
			[5.0, 0.0, 9.62], [82.9, 92.9, 10.79], [7.0, 0.0, 10.85], [107.9, -101.1, 10.13], [7.6, 0.0, 9.95], [53.4, -58.1, 8.45],
			[5.0, 0.0, 8.29], [145.4, 105.8, 5.02], [6.6, 0.0, 5.00], [52.8, 65.8, 5.30], [0.0, 0.0, 5.45], [67.1, 91.9, 6.62],
			[8.2, 0.0, 6.79], [54.5, -77.1, 7.93], [7.9, 0.0, 8.09], [72.2, -40.8, 9.24], [5.0, 0.0, 9.29], [95.8, 113.9, 9.19],
			[12.0, 0.0, 9.04], [72.9, -73.3, 7.87], [9.7, 0.0, 7.69], [62.0, 75.2, 6.65], [0.0, 0.0, 6.45], [69.7, 66.9, 6.00],
			[9.6, 0.0, 6.00], [52.8, 38.6, 6.00]],
		"peaks": [[100.0, 30.0, 1500.0, 220.0]], "menu": 1240.0, "stands": [],
	},
	"d_hafen": {
		"title": "HAFENRING BEI NACHT", "weather": "hafennacht", "kind": "hafen", "seed": 7741, "width": 14.0, "level": "MITTEL", "apron": 9.0,
		"text": ["RECHTWINKLIGE KURVEN WIE IN DER STADT", "BETONMAUERN AUF BEIDEN SEITEN"],
		"layout": [
			[24.0, 0.0, 3.00], [40.0, -33.6, 3.00], [16.1, 0.0, 3.00], [92.6, 110.3, 3.00], [14.6, 0.0, 3.00], [69.4, -88.8, 3.00],
			[6.5, 0.0, 3.00], [40.0, -62.2, 3.00], [9.7, 0.0, 3.00], [80.8, 100.5, 3.00], [7.6, 0.0, 3.00], [98.7, 86.0, 3.00],
			[8.6, 0.0, 3.00], [71.2, 82.9, 3.00], [7.3, 0.0, 3.00], [74.2, -88.2, 3.00], [0.0, 0.0, 3.00], [63.1, 87.4, 3.00],
			[0.0, 0.0, 3.00], [61.3, 92.7, 3.00], [5.0, 0.0, 3.00], [46.2, -79.7, 3.00], [5.6, 0.0, 3.00], [51.0, -78.0, 3.00],
			[6.1, 0.0, 3.00], [82.1, 96.0, 3.00], [14.7, 0.0, 3.00], [76.2, 78.8, 3.00], [6.1, 0.0, 3.00], [40.0, 55.8, 3.00]],
		"peaks": [], "menu": 1000.0, "stands": [],
	},
	"d_kirsch": {
		"title": "KIRSCHBLÜTENPASS", "weather": "kirschabend", "kind": "kirsche", "seed": 3611, "width": 10.5, "level": "SCHWER",
		"text": ["SCHMAL UND BERGIG, STÄNDIGER RICHTUNGSWECHSEL", "REIFENSTAPEL DIREKT AM RAND"],
		"layout": [
			[26.0, 0.0, 24.00], [43.9, -69.2, 24.09], [98.6, 62.3, 26.57], [5.7, 0.0, 26.80], [55.8, 126.0, 29.28], [13.7, 0.0, 29.95],
			[88.8, -120.0, 34.31], [5.0, 0.0, 34.54], [59.1, -93.7, 36.99], [7.2, 0.0, 37.24], [40.0, 53.1, 38.36], [0.0, 0.0, 38.52],
			[40.0, 89.3, 38.98], [9.7, 0.0, 39.00], [99.5, 82.7, 38.60], [6.8, 0.0, 38.58], [56.6, -37.4, 37.58], [8.8, 0.0, 37.31],
			[84.8, 87.7, 33.39], [13.7, 0.0, 32.61], [42.8, 84.2, 30.02], [16.2, 0.0, 29.01], [66.2, -55.3, 25.01], [7.0, 0.0, 24.61],
			[40.1, -35.8, 22.54], [12.2, 0.0, 21.98], [78.3, -97.5, 19.67], [0.0, 0.0, 19.61], [60.0, 93.9, 19.50], [7.8, 0.0, 19.50],
			[40.0, 70.5, 19.82], [10.4, 0.0, 20.07], [92.3, 57.2, 23.38], [8.0, 0.0, 23.59], [41.4, 61.8, 24.00]],
		"peaks": [[60.0, 20.0, 1500.0, 260.0], [700.0, -30.0, 1500.0, 300.0]], "menu": 1236.0,
		"torii": [237.0, 1037.0], "stands": [[18.0, -1.0, 32.0], [1192.0, 1.0, 30.0]], "pagoda": [600.0, 1.0, 58.0],
	},
}

static var _cache := {}


static func has(id: String) -> bool:
	return LIST.has(id)


static func data(id: String) -> Dictionary:
	if not _cache.has(id):
		_cache[id] = _make(LIST[id])
	return _cache[id]


static func _make(e: Dictionary) -> Dictionary:
	var lap: Array = e.layout.map(func(s: Array) -> Array: return [s[0], s[1], "snow", s[2]])
	var turns := lap.filter(func(s: Array) -> bool: return s[1] != 0.0)
	var sum := 0.0
	for s: Array in turns:
		sum += s[1]
	for s: Array in turns:
		s[1] += (360.0 * signf(sum) - sum) / turns.size()
	_close(lap)
	var length := 0.0
	var corners := []                # Scheitel innen in der Mitte, Driftzone außen am Ausgang, dahinter die Reifenstapel
	for s: Array in lap:
		if absf(s[1]) >= ZONE_MIN:
			corners.append({"apex": length + s[0] * 0.48, "from": length + s[0] * 0.60, "to": length + s[0] + 5.0,
				"wall": Vector2(length + s[0] * 0.24, length + s[0] + 10.0), "side": signf(s[1]), "angle": absf(s[1])})
		length += s[0]
	var layout := []
	for n in LAPS:
		layout.append_array(lap.duplicate(true))
	layout.append_array(lap.slice(0, 5).duplicate(true))   # dort rollt das Auto nach dem Ziel aus
	return {"title": e.title, "circuit": e, "corners": corners, "width": e.width, "length_km": "%.1f" % (length / 1000.0),
		"terrain": "open", "junction": -1, "layout": layout, "birch": 0.0, "seed": e.seed, "meadows": [[0.0, 1e6]], "fences": [],
		"spectators": [], "hay": [], "houses": [], "props": [], "peaks": e.peaks, "rails": [], "walls": [], "valleys": [], "bare": [0.0, 0.0],
		"slope": true, "tree_line": 210.0, "start_height": lap.back()[3], "masts_to": 0.0, "cones": 0, "apron": e.get("apron", 3.75), "lap": length, "laps": LAPS, "lap_end": INF,
		"finish_at": length * LAPS + 20.0, "menu_dist": e.menu}


## Verlauf einer Runde von oben, für die kleine Karte im Menü; gerechnet wie in TrackBuilder._compute_centerline()
static func outline(id: String) -> PackedVector2Array:
	var out := PackedVector2Array()
	var p := Vector2.ZERO
	var a := 0.0
	var gone := 0.0
	var def := data(id)
	for e: Array in def.layout:
		if gone > float(def.lap) - 0.5:
			break
		gone += float(e[0])
		var n := maxi(1, roundi(float(e[0]) / 6.0))
		for k in n:
			var ds := float(e[0]) / n
			a += deg_to_rad(e[1]) / float(e[0]) * (1.0 - cos(TAU * (k + 0.5) / n)) * ds
			p += Vector2(-sin(a), -cos(a)) * ds
			out.append(p)
	return out


## Der Fehler am Ende hängt linear von den beiden offenen Geraden ab
static func _close(lap: Array) -> void:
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

extends RefCounted
## Alle Etappen als Daten. Gebaut werden sie von track_builder.gd, die Landschaft
## drumherum von landscape.gd.
##
## layout: [Länge m, Richtungsänderung Grad (+ = links), Untergrund, Höhe am Ende m];
##   die Krümmung steigt in jedem Eintrag sinusförmig an und fällt wieder ab.
## junction: Index der Abzweig-Kurve (davor muss die Straße eben sein).
## hang: [Segment, + m, Segment, + m] Bereich mit Hang und Leitplanke links.
## spectators / hay: [Segment, Versatz m, Länge m, Seite (+1 rechts, -1 links, 0 beide)].
## cones: Hütchen vor diesem Segment.
## terrain: "valley" = Teststrecke (Form nicht ändern, sonst passen alte Ghosts nicht),
##   "open" = offenes, hügeliges Gelände.
## Freiwillig: merge = Index der Kurve, die zurück auf die Straße führt (danach eben, Schnee);
##   loop = Rundkurs mit flachem Talboden; birch = mehr Laubbäume;
##   lake = See {at Lauflänge, lat Abstand (+ rechts), rx längs, ry quer, level Höhe};
##   stream = Bach quer über die Strecke {at Lauflänge}.
## Bergstrecke (slope = true): das Gelände folgt allen Straßenteilen ringsum, statt hang gelten
##   rails = Leitplanke mit Abhang dahinter, walls = Böschung bzw. Schneewand,
##     beide [Segment, + m, Segment, + m, Seite (+1 rechts, -1 links)];
##   tilt = Quergefälle [Segment, + m, Segment, + m, m je m (+ = links hoch, rechts runter)];
##   valleys = Täler [neben Lauflänge, Abstand (+ rechts), Radius, Tiefe]; bare = [von m, bis m] fast ohne Wald;
##   start_height = Höhe am Start (sonst 0); tree_line = Höhe der Baumgrenze; masts_to = Telegrafenmasten nur bis zu dieser Lauflänge.
## houses / props: [Lauflänge m, Seite, Abstand zur Mitte m, Art].
## peaks: große Gipfel [von Lauflänge m aus, Grad zur Fahrtrichtung (+ = rechts), Abstand m, Höhe m].
## meadows: [von m, bis m] offene Wiesen statt Wald. fences: [von, bis, Seite].

## with_service = true (Rallye, Etappe vor einem Service): hinter dem Ziel geht die Straße
##   gerade weiter bis ins Teamzelt (service_at = Mitte der Box, finish_at = Ziellinie, Lauflänge m).
const ORDER := ["forstweg", "talrunde", "moorpfad", "seestrasse", "passstrasse", "talfahrt", "test_track"]

## Zustände: Winter wie gebaut, Sommer = trockener Asphalt statt Schnee, Regen = alles nass.
## Der Verlauf ist immer gleich; jeder Zustand hat eigene Bestenliste und Ghosts.
## Schwer: Nebel = kaum Sicht, Straße feucht; Sturm = Winter mit Böen, Verwehungen und wenig Sicht.
## Mit Wechsel unterwegs (CHANGE): "gewitter" = erst trocken, dann Regen; "einbruch" = erst trocken, dann Schneetreiben.
const CONDITIONS := ["winter", "sommer", "regen", "nebel", "sturm", "gewitter", "einbruch"]
const HARD := ["nebel", "sturm", "einbruch"]
## Wetterwechsel: Himmel vorher und nachher, und was aus jedem Untergrund wird. Wo er kommt, steht in track_builder.gd
## (change_at); es ist immer dieselbe Stelle, sonst wären die Zeiten nicht vergleichbar.
const CHANGE := {
	"gewitter": {"from": "sommer", "to": "regen", "ground": {"asphalt": "asphalt_wet", "gravel": "gravel_wet", "mud": "mud_wet"}},
	"einbruch": {"from": "wind", "to": "wehen", "ground": {"asphalt": "snow", "gravel": "gravel_snow", "mud": "mud_snow"}},
}
## Nur in der Karriere: "wind" = trocken mit Seitenböen, "nacht" = Regen im Dunkeln
const WET := ["regen", "nebel", "nacht"]
## Im Norden: "klar" = Sonne auf Schnee, "abend" = tiefe Sonne, "polar" = Nacht mit Polarlicht, "wehen" = Schneetreiben mit Böen
const NORTH := ["klar", "abend", "polar", "wehen"]
## In der Wüste: "hitze" = Mittagssonne, "abendrot" = tiefe Sonne, "sternnacht" = trockene Nacht, "sandsturm" = kaum Sicht und Böen,
## "nachtsturm" = beginnt in der Nacht, dann geht im Sandsturm die Sonne auf (nur Finale)
const DESERT := ["hitze", "abendrot", "sternnacht", "sandsturm", "nachtsturm"]

## So heißt das Wetter in den Menüs, wenn die Kennung nicht reicht
const WORDS := {"polar": "POLARLICHT", "wehen": "SCHNEETREIBEN", "abendrot": "ABENDSONNE", "abend": "ABENDSONNE", "klar": "SONNE",
	"sternnacht": "STERNENNACHT", "nachtsturm": "NACHT UND STURM", "einbruch": "SCHNEEFRONT"}

const Daily := preload("res://scripts/track/daily.gd")
const CareerStages := preload("res://scripts/track/career_stages.gd")
const DriftTracks := preload("res://scripts/track/drift_tracks.gd")

const RANDOM := "zufall_"            ## Kennung der gewürfelten Strecken, siehe random_rally.gd

static var current := "forstweg"
static var condition := "winter"
static var with_service := false
static var autostart := false     ## nach dem Szenenwechsel direkt losfahren


## Kennung für Bestenliste und Ghosts; Winter behält die alten Kennungen.
static func run_id(id: String, cond: String) -> String:
	if Daily.is_daily(id):
		return id   # das Wetter gehört fest zum Tag
	return id if cond == "winter" else id + "_" + cond


static func weather_word(cond: String) -> String:
	return WORDS.get(cond, cond.to_upper())


## "forstweg_regen" -> ["forstweg", "regen"]
static func split_run(run: String) -> Array:
	var at := run.rfind("_")
	var id := run.left(maxi(at, 0))
	var cond := run.substr(at + 1)
	if (DATA.has(id) or CareerStages.has(id)) and cond in CONDITIONS + WET + NORTH + DESERT + ["wind"]:
		return [id, cond]
	return [run, "winter"]


## "forstweg_regen" -> "FORSTWEG REGEN"
static func run_title(run: String) -> String:
	if Daily.is_daily(run):
		return Daily.date_text(run) + (" " + title(run) if run.begins_with(Daily.PREFIX) else "")
	var part := split_run(run)
	return title(part[0]) + " " + weather_word(part[1]) if DATA.has(part[0]) or CareerStages.has(part[0]) else title(run)


## Etappendaten, auch für die Tagesstrecke
static func get_def(id: String) -> Dictionary:
	if Daily.is_daily(id):
		return Daily.data(id)
	if id.begins_with(RANDOM):
		return _add_service(Daily.data(id)) if with_service else Daily.data(id)
	if DriftTracks.has(id):
		return DriftTracks.data(id)
	var def: Dictionary = CareerStages.data(id) if CareerStages.has(id) else DATA[id]
	return _add_service(def) if with_service else def


const SERVICE_ROAD := 210.0        ## so weit geht die Straße hinter dem alten Ende weiter
const SERVICE_AT := 140.0          ## davon bis zur Box, der Rest ist Auslauf

static func _add_service(base: Dictionary) -> Dictionary:
	var def := base.duplicate(true)
	var length := 0.0
	for seg: Array in def.layout:
		length += float(seg[0])
	var last: Array = def.layout.back()
	def.layout.append([SERVICE_ROAD, 0.0, last[2], last[3]])
	def["finish_at"] = length - 20.0
	def["service_at"] = length + SERVICE_AT
	def.meadows.append([length - 10.0, length + SERVICE_ROAD])
	return def


static func title(id: String) -> String:
	if Daily.is_daily(id) or id.begins_with(RANDOM):
		return Daily.data(id).title
	if CareerStages.has(id):
		return CareerStages.LIST[id].title
	if DriftTracks.has(id):
		return DriftTracks.LIST[id].title
	return DATA[id].title if DATA.has(id) else id.replace("_", " ").to_upper()


const DATA := {
	"forstweg": {
		"title": "FORSTWEG", "length_km": "3.0", "seed": 2024, "terrain": "open", "menu_dist": 2560.0,
		"junction": 8, "hang": [1, 10.0, 4, 20.0], "cones": 25,
		"spectators": [[2, 45.0, 24.0, 1], [6, 0.0, 26.0, 0], [17, 0.0, 24.0, 0], [18, 40.0, 24.0, 1],
			[25, 27.5, 30.0, 1], [33, 45.0, 22.0, 1]],
		"hay": [[25, 27.5, 22.0, 1.0], [21, 30.0, 14.0, 1.0], [23, 30.0, 14.0, -1.0], [27, 28.0, 14.0, -1.0]],
		"houses": [[34.0, 1.0, 21.0, "house"], [62.0, 1.0, 25.0, "barn"], [92.0, 1.0, 20.0, "house"],
			[48.0, -1.0, 21.0, "house"], [104.0, -1.0, 24.0, "house"], [76.0, -1.0, 44.0, "church"],
			[1010.0, 1.0, 15.0, "hut"], [1890.0, -1.0, 16.0, "hut"],
			[2470.0, 1.0, 30.0, "barn"], [2800.0, -1.0, 24.0, "barn"], [2850.0, 1.0, 23.0, "house"],
			[2905.0, 1.0, 26.0, "house"], [2880.0, -1.0, 27.0, "house"], [2930.0, -1.0, 58.0, "church"]],
		"props": [[760.0, 1.0, 7.5, "logs"], [905.0, -1.0, 7.5, "logs"], [980.0, 1.0, 8.0, "logs"],
			[1330.0, 1.0, 12.0, "stand"], [1560.0, 1.0, 7.5, "logs"], [2150.0, -1.0, 8.0, "logs"],
			[2420.0, -1.0, 13.0, "stand"], [2700.0, 1.0, 14.0, "stand"]],
		"peaks": [[0.0, 6.0, 1350.0, 560.0], [2560.0, 200.0, 1300.0, 620.0], [2380.0, -12.0, 1450.0, 600.0],
			[2900.0, 8.0, 1200.0, 560.0]],
		"meadows": [[2380.0, 2700.0], [2740.0, 3100.0]],
		"fences": [[2400.0, 2620.0, -1.0], [2500.0, 2680.0, 1.0], [2745.0, 2835.0, 1.0]],
		"layout": [
			# --- Dorf, verschneite Straße mit Wechselkurven und Kuppe ---
			[150.0, 0.0, "snow", 0.0],
			[90.0, -40.0, "snow", 1.0],
			[90.0, 45.0, "snow", 2.0],
			[70.0, 0.0, "snow", 3.0],
			[80.0, -35.0, "snow", 4.0],
			[50.0, 0.0, "snow", 8.0],       # Kuppe hinauf
			[50.0, 0.0, "snow", 4.0],
			[50.0, 0.0, "snow", 4.0],       # Anfahrt Abzweig (eben)
			# --- Abzweig rechts auf den Feldweg, Schotter im Wald ---
			[35.0, -80.0, "gravel", 4.0],
			[80.0, 0.0, "gravel", 5.0],
			[90.0, 50.0, "gravel", 6.0],
			[60.0, 0.0, "gravel", 7.0],
			[80.0, -60.0, "gravel", 8.0],
			[120.0, 0.0, "gravel", 10.0],
			[90.0, -45.0, "gravel", 9.0],
			[70.0, 40.0, "gravel", 8.0],
			[50.0, 0.0, "gravel", 11.0],    # Sprung
			[70.0, 0.0, "gravel", 7.0],
			[80.0, 60.0, "gravel", 6.0],
			[60.0, -40.0, "gravel", 5.0],
			# --- Matschkehren mit Haarnadel ---
			[50.0, 0.0, "mud", 4.0],
			[45.0, 100.0, "mud", 3.0],
			[70.0, 0.0, "mud", 2.0],
			[50.0, -110.0, "mud", 1.0],
			[80.0, 0.0, "mud", 0.0],
			[55.0, 170.0, "mud", -1.0],     # Haarnadel links
			[90.0, -20.0, "mud", -1.0],
			[45.0, -90.0, "mud", -1.0],
			[60.0, 0.0, "mud", 0.0],
			[50.0, 70.0, "mud", 1.0],
			[70.0, 0.0, "mud", 1.0],
			# --- Vollgas über Wiesen ins Zieldorf ---
			[100.0, -35.0, "gravel", 2.0],
			[140.0, 0.0, "gravel", 3.0],
			[90.0, 50.0, "gravel", 3.0],
			[120.0, 0.0, "gravel", 4.0],
			[80.0, -60.0, "gravel", 3.0],
			[60.0, 30.0, "gravel", 2.0],
			[200.0, 0.0, "gravel", 2.0],
		],
	},
	"talrunde": {
		"title": "TALRUNDE", "length_km": "3.2", "seed": 4711, "terrain": "open", "menu_dist": 2075.0,
		"junction": 8, "merge": 27, "hang": [1, 10.0, 4, 20.0], "cones": 18, "loop": true, "birch": 0.2,
		"lake": {"at": 2010.0, "lat": 112.0, "rx": 135.0, "ry": 70.0, "level": -4.2},
		"stream": {"at": 1600.0},
		"spectators": [[2, 60.0, 24.0, 1], [6, 0.0, 26.0, 0], [12, 45.0, 22.0, 1], [17, 63.0, 22.0, 0],
			[23, 0.0, 26.0, 0], [30, 55.0, 24.0, -1]],
		"hay": [[16, 38.0, 16.0, -1.0], [18, 32.0, 14.0, 1.0], [11, 45.0, 12.0, -1.0]],
		"houses": [[36.0, 1.0, 22.0, "house"], [70.0, 1.0, 26.0, "barn"], [118.0, 1.0, 22.0, "house"],
			[52.0, -1.0, 22.0, "house"], [100.0, -1.0, 23.0, "house"], [84.0, -1.0, 46.0, "church"],
			[1480.0, 1.0, 17.0, "hut"], [2128.0, 1.0, 30.0, "hut"], [1905.0, -1.0, 27.0, "barn"], [2620.0, 1.0, 30.0, "barn"],
			[2985.0, 1.0, 24.0, "house"], [3030.0, -1.0, 23.0, "house"], [3068.0, 1.0, 27.0, "barn"],
			[3100.0, -1.0, 26.0, "house"], [3128.0, 1.0, 24.0, "house"]],
		"props": [[930.0, 1.0, 7.5, "logs"], [1120.0, -1.0, 7.5, "logs"], [1345.0, 1.0, 13.0, "stand"],
			[1720.0, 1.0, 7.5, "logs"], [1960.0, -1.0, 14.0, "stand"], [2310.0, -1.0, 7.5, "logs"], [2420.0, 1.0, 8.0, "logs"]],
		"peaks": [[0.0, -8.0, 1350.0, 560.0], [900.0, 12.0, 1400.0, 520.0], [1880.0, 8.0, 1450.0, 600.0],
			[2700.0, -6.0, 1300.0, 580.0]],
		"meadows": [[1885.0, 2215.0]],
		"fences": [[1925.0, 2150.0, -1.0], [1890.0, 1990.0, 1.0]],
		"layout": [
			# --- Dorf, schnelle lange Bögen auf der verschneiten Straße, Kuppe ---
			[180.0, 0.0, "snow", 0.0],
			[140.0, -50.0, "snow", 2.0],
			[120.0, 55.0, "snow", 4.0],
			[100.0, 0.0, "snow", 5.0],
			[130.0, -60.0, "snow", 6.0],
			[50.0, 0.0, "snow", 10.0],      # Kuppe
			[50.0, 0.0, "snow", 6.0],
			[40.0, 0.0, "snow", 6.0],       # Anfahrt Abzweig (eben)
			# --- Abzweig rechts ins Tal, Waldslalom ---
			[40.0, -70.0, "gravel", 6.0],
			[120.0, 0.0, "gravel", 3.0],
			[110.0, 45.0, "gravel", 0.0],
			[90.0, -50.0, "gravel", -2.0],
			[90.0, 45.0, "gravel", -4.0],
			[90.0, -50.0, "gravel", -5.0],
			[80.0, 0.0, "gravel", -6.0],
			# --- Matsch am Bach ---
			[60.0, 0.0, "mud", -7.0],
			[70.0, -75.0, "mud", -7.0],
			[80.0, 0.0, "mud", -7.0],       # Bachfurt
			[60.0, 60.0, "mud", -6.0],
			[60.0, 0.0, "mud", -5.0],
			# --- Wiesen am See mit Sprung, wieder Wald ---
			[120.0, -55.0, "gravel", -3.0],
			[140.0, 0.0, "gravel", 0.0],
			[45.0, 0.0, "gravel", 4.0],     # Sprung
			[100.0, 0.0, "gravel", 0.0],
			[100.0, -50.0, "gravel", 0.0],
			[90.0, 45.0, "gravel", 0.0],
			[120.0, 0.0, "gravel", 1.0],
			# --- Einmündung rechts zurück auf die Straße ins Dorf ---
			[40.0, -75.0, "gravel", 1.0],
			[150.0, 0.0, "snow", 1.0],
			[130.0, 40.0, "snow", 1.0],
			[110.0, -45.0, "snow", 1.0],
			[260.0, 0.0, "snow", 0.0],
		],
	},
	"passstrasse": {
		"title": "PASSSTRASSE", "length_km": "3.3", "seed": 3377, "terrain": "open", "menu_dist": 1330.0,
		"slope": true, "junction": 24, "cones": 32, "tree_line": 100.0, "masts_to": 330.0,
		"rails": [[4, 28.0, 7, 0.0, -1.0], [7, 10.0, 9, 0.0, 1.0], [9, 10.0, 11, 0.0, -1.0], [11, 10.0, 13, 0.0, 1.0],
			[13, 10.0, 15, 10.0, -1.0], [17, 40.0, 22, 0.0, 1.0]],
		"walls": [[5, 0.0, 6, 0.0, 1.0], [7, 0.0, 8, 0.0, -1.0], [9, 0.0, 10, 0.0, 1.0], [11, 0.0, 12, 0.0, -1.0],
			[13, 0.0, 14, 0.0, 1.0], [17, 30.0, 21, 90.0, -1.0]],
		"tilt": [[17, 20.0, 22, 0.0, 0.55]],
		"valleys": [[1640.0, 230.0, 330.0, 95.0], [60.0, -260.0, 260.0, 25.0]], "bare": [330.0, 1500.0],
		"spectators": [[2, 40.0, 24.0, 1], [6, 32.0, 18.0, 1], [8, 32.0, 18.0, -1], [10, 32.0, 18.0, 1], [12, 32.0, 18.0, -1],
			[16, 45.0, 30.0, 0], [28, 35.0, 22.0, -1], [35, 25.0, 24.0, 1]],
		"hay": [[32, 22.0, 14.0, -1.0], [34, 25.0, 14.0, 1.0], [26, 40.0, 14.0, -1.0]],
		"houses": [[36.0, 1.0, 22.0, "house"], [66.0, -1.0, 23.0, "house"], [40.0, -1.0, 24.0, "barn"], [92.0, 1.0, 22.0, "house"],
			[100.0, -1.0, 44.0, "church"], [1322.0, -1.0, 24.0, "hut"],
			[2300.0, -1.0, 17.0, "hut"], [2990.0, 1.0, 27.0, "barn"],
			[3170.0, 1.0, 24.0, "house"], [3205.0, -1.0, 23.0, "house"], [3240.0, 1.0, 26.0, "house"], [3262.0, -1.0, 27.0, "barn"]],
		"props": [[2110.0, -1.0, 7.5, "logs"], [2275.0, 1.0, 7.5, "logs"], [2520.0, -1.0, 7.5, "logs"], [3020.0, -1.0, 14.0, "stand"]],
		"peaks": [[1345.0, 78.0, 820.0, 560.0], [1345.0, -82.0, 900.0, 640.0], [130.0, 14.0, 1750.0, 640.0], [1900.0, -4.0, 1500.0, 560.0],
			[2900.0, 10.0, 1350.0, 580.0]],
		"meadows": [[2925.0, 3305.0]],
		"fences": [[2945.0, 3035.0, -1.0], [3060.0, 3140.0, 1.0]],
		"layout": [
			# --- Bergdorf, Anlauf zum Hang ---
			[130.0, 0.0, "snow", 0.0],
			[80.0, -40.0, "snow", 3.0],
			[80.0, 40.0, "snow", 6.0],
			[60.0, 0.0, "snow", 9.0],
			# --- Serpentinen: fünf Rampen, vier Kehren ---
			[45.0, 80.0, "snow", 12.0],
			[110.0, 0.0, "snow", 22.0],
			[65.0, -165.0, "snow", 25.0],
			[120.0, 0.0, "snow", 36.0],
			[65.0, 165.0, "snow", 39.0],
			[120.0, 0.0, "snow", 50.0],
			[65.0, -165.0, "snow", 53.0],
			[120.0, 0.0, "snow", 64.0],
			[65.0, 165.0, "snow", 67.0],
			[100.0, 0.0, "snow", 76.0],
			[50.0, -80.0, "snow", 80.0],
			# --- Passhöhe mit Sprung ---
			[70.0, 0.0, "snow", 84.0],
			[50.0, 0.0, "snow", 89.0],
			[80.0, 0.0, "snow", 83.0],
			# --- Am Abgrund entlang bergab ---
			[110.0, -50.0, "snow", 75.0],
			[100.0, 45.0, "snow", 67.0],
			[130.0, 0.0, "snow", 57.0],
			[110.0, -60.0, "snow", 49.0],
			[60.0, 0.0, "snow", 47.0],
			[50.0, 0.0, "snow", 47.0],      # Anfahrt Abzweig (eben)
			# --- Abzweig links in den Bergwald ---
			[35.0, 80.0, "gravel", 47.0],
			[90.0, 0.0, "gravel", 43.0],
			[80.0, -60.0, "gravel", 38.0],
			[90.0, 0.0, "gravel", 32.0],
			[70.0, 55.0, "gravel", 27.0],
			[90.0, -45.0, "gravel", 22.0],
			[80.0, 0.0, "gravel", 18.0],
			# --- Enge Matschkehren ---
			[40.0, 0.0, "mud", 16.0],
			[45.0, -95.0, "mud", 14.0],
			[70.0, 0.0, "mud", 11.0],
			[50.0, 100.0, "mud", 9.0],
			[70.0, 0.0, "mud", 7.0],
			# --- Auslauf über Almwiesen ins Ziel ---
			[90.0, -40.0, "gravel", 5.0],
			[110.0, 0.0, "gravel", 3.0],
			[80.0, 45.0, "gravel", 2.0],
			[180.0, 0.0, "gravel", 1.0],
		],
	},
	"moorpfad": {
		"title": "MOORPFAD", "length_km": "2.9", "seed": 5150, "terrain": "open", "menu_dist": 1395.0,
		"junction": 4, "cones": 22, "birch": 0.35,
		"lake": {"at": 1350.0, "lat": 100.0, "rx": 110.0, "ry": 65.0, "level": -6.0},
		"stream": {"at": 1110.0},
		"spectators": [[1, 35.0, 22.0, 1], [9, 0.0, 26.0, 0], [15, 25.0, 22.0, 1], [22, 27.5, 28.0, 1], [28, 0.0, 26.0, 0],
			[36, 25.0, 22.0, 1], [39, 40.0, 24.0, -1]],
		"hay": [[17, 25.0, 14.0, 1.0], [24, 22.0, 14.0, -1.0], [34, 25.0, 14.0, -1.0], [20, 28.0, 12.0, 1.0]],
		"houses": [[30.0, 1.0, 21.0, "house"], [64.0, 1.0, 24.0, "barn"], [44.0, -1.0, 22.0, "house"], [84.0, -1.0, 24.0, "house"],
			[590.0, 1.0, 17.0, "hut"], [1440.0, -1.0, 17.0, "hut"], [2010.0, 1.0, 18.0, "hut"],
			[2520.0, 1.0, 28.0, "barn"], [2800.0, -1.0, 23.0, "house"], [2835.0, 1.0, 24.0, "barn"], [2875.0, -1.0, 26.0, "house"]],
		"props": [[395.0, -1.0, 7.5, "logs"], [530.0, 1.0, 7.5, "logs"], [900.0, -1.0, 7.5, "logs"], [1230.0, 1.0, 7.5, "logs"],
			[1590.0, 1.0, 13.0, "stand"], [1870.0, -1.0, 7.5, "logs"], [2210.0, 1.0, 7.5, "logs"], [2610.0, -1.0, 13.0, "stand"]],
		"peaks": [[0.0, 10.0, 1450.0, 480.0], [1400.0, -14.0, 1500.0, 540.0], [2700.0, 6.0, 1300.0, 560.0]],
		"meadows": [[1325.0, 1470.0], [2480.0, 2940.0]],
		"fences": [[2570.0, 2660.0, 1.0], [2680.0, 2740.0, -1.0]],
		"layout": [
			# --- Weiler, kurze Landstraße ---
			[110.0, 0.0, "snow", 0.0],
			[70.0, 35.0, "snow", 1.0],
			[80.0, -45.0, "snow", 2.0],
			[60.0, 0.0, "snow", 2.0],
			# --- Früher Abzweig links, Waldslalom mit Sprung ---
			[35.0, 85.0, "gravel", 2.0],
			[70.0, 0.0, "gravel", 1.0],
			[80.0, -55.0, "gravel", 0.0],
			[60.0, 0.0, "gravel", -1.0],
			[90.0, -70.0, "gravel", -2.0],
			[45.0, 0.0, "gravel", 1.5],
			[80.0, 0.0, "gravel", -2.5],
			[70.0, 60.0, "gravel", -3.0],
			[70.0, -55.0, "gravel", -3.5],
			[50.0, 0.0, "gravel", -4.0],
			# --- Tiefer Matsch, Bachfurt, am Moorsee entlang in die Haarnadel ---
			[50.0, 0.0, "mud", -4.5],
			[50.0, -90.0, "mud", -5.0],
			[80.0, 0.0, "mud", -5.0],
			[50.0, 85.0, "mud", -4.5],
			[60.0, 0.0, "mud", -4.0],
			[55.0, -60.0, "mud", -4.0],
			[55.0, 60.0, "mud", -4.0],
			[100.0, 0.0, "mud", -4.0],
			[55.0, 165.0, "mud", -3.5],
			[110.0, 0.0, "mud", -3.0],
			[45.0, -90.0, "mud", -2.0],
			[50.0, 0.0, "mud", -1.0],
			# --- Trockener Rücken mit Sprung ---
			[90.0, -45.0, "gravel", 1.0],
			[100.0, 0.0, "gravel", 3.0],
			[45.0, 0.0, "gravel", 6.5],
			[80.0, 0.0, "gravel", 3.0],
			[70.0, 70.0, "gravel", 2.0],
			[60.0, -50.0, "gravel", 1.0],
			[80.0, 0.0, "gravel", 1.0],
			# --- Zweiter Matsch, dann Wiesen ins Ziel ---
			[50.0, 0.0, "mud", 1.0],
			[50.0, -80.0, "mud", 1.0],
			[60.0, 0.0, "mud", 0.0],
			[50.0, 75.0, "mud", 0.0],
			[90.0, -35.0, "gravel", 0.0],
			[110.0, 0.0, "gravel", 0.0],
			[80.0, 40.0, "gravel", 0.0],
			[190.0, 0.0, "gravel", 0.0],
		],
	},
	"talfahrt": {
		"title": "TALFAHRT", "length_km": "2.9", "seed": 8080, "terrain": "open", "menu_dist": 385.0,
		"slope": true, "start_height": 96.0, "junction": 13, "cones": 25, "tree_line": 100.0, "masts_to": 130.0,
		"rails": [[1, 20.0, 4, 0.0, -1.0], [4, 10.0, 6, 0.0, 1.0], [6, 10.0, 8, 0.0, -1.0], [8, 10.0, 11, 0.0, 1.0]],
		"walls": [[1, 30.0, 4, 0.0, 1.0], [5, 0.0, 6, 0.0, -1.0], [7, 0.0, 8, 0.0, 1.0], [9, 0.0, 11, 0.0, -1.0]],
		"valleys": [[475.0, 260.0, 300.0, 70.0], [1130.0, 250.0, 300.0, 45.0]], "bare": [0.0, 1000.0],
		"spectators": [[2, 60.0, 24.0, 1], [5, 30.0, 18.0, -1], [7, 30.0, 18.0, 1], [9, 30.0, 18.0, -1], [16, 0.0, 26.0, 0],
			[24, 25.0, 22.0, 1], [30, 40.0, 24.0, -1]],
		"hay": [[24, 25.0, 14.0, -1.0], [26, 28.0, 14.0, 1.0], [17, 40.0, 14.0, -1.0]],
		"houses": [[34.0, 1.0, 22.0, "house"], [72.0, 1.0, 23.0, "hut"], [50.0, -1.0, 24.0, "house"],
			[1370.0, 1.0, 17.0, "hut"], [2060.0, -1.0, 17.0, "hut"], [2560.0, 1.0, 27.0, "barn"],
			[2790.0, 1.0, 24.0, "house"], [2820.0, -1.0, 23.0, "house"], [2860.0, 1.0, 26.0, "barn"], [2800.0, -1.0, 48.0, "church"]],
		"props": [[1345.0, -1.0, 7.5, "logs"], [1590.0, 1.0, 7.5, "logs"], [1830.0, -1.0, 7.5, "logs"], [2590.0, -1.0, 14.0, "stand"]],
		"peaks": [[100.0, 100.0, 1000.0, 620.0], [100.0, 175.0, 850.0, 600.0], [600.0, 0.0, 1500.0, 560.0], [2700.0, 8.0, 1300.0, 580.0]],
		"meadows": [[2480.0, 2910.0]],
		"fences": [[2530.0, 2610.0, -1.0], [2620.0, 2700.0, 1.0]],
		"layout": [
			# --- Bergdorf oben am Hang ---
			[140.0, 0.0, "snow", 92.0],
			[90.0, 45.0, "snow", 89.0],
			[120.0, -50.0, "snow", 82.0],
			[90.0, 0.0, "snow", 75.0],
			# --- Drei Kehren hinunter, dazwischen lange schnelle Rampen ---
			[70.0, 160.0, "snow", 72.0],
			[150.0, 0.0, "snow", 59.0],
			[70.0, -165.0, "snow", 56.0],
			[160.0, 0.0, "snow", 43.0],
			[70.0, 165.0, "snow", 40.0],
			[120.0, 0.0, "snow", 31.0],
			[90.0, -45.0, "snow", 26.0],
			[60.0, 0.0, "snow", 24.0],
			[50.0, 0.0, "snow", 24.0],
			# --- Abzweig rechts in den Bergwald, Sprung ---
			[40.0, -75.0, "gravel", 24.0],
			[80.0, 0.0, "gravel", 21.0],
			[90.0, 60.0, "gravel", 17.0],
			[50.0, 0.0, "gravel", 19.5],
			[80.0, 0.0, "gravel", 13.0],
			[90.0, -55.0, "gravel", 10.0],
			[80.0, 50.0, "gravel", 7.0],
			[90.0, 0.0, "gravel", 6.5],
			[80.0, -50.0, "gravel", 6.0],
			[70.0, 0.0, "gravel", 6.0],
			# --- Matschkehren am Hangfuß ---
			[50.0, 0.0, "mud", 6.0],
			[50.0, -100.0, "mud", 4.0],
			[80.0, 0.0, "mud", 3.0],
			[55.0, 110.0, "mud", 2.0],
			[70.0, 0.0, "mud", 1.0],
			[60.0, -50.0, "mud", 1.0],
			# --- Wiesen ins Zieldorf ---
			[100.0, 40.0, "gravel", 1.0],
			[130.0, 0.0, "gravel", 1.0],
			[90.0, -45.0, "gravel", 0.0],
			[190.0, 0.0, "gravel", 0.0],
		],
	},
	"seestrasse": {
		"title": "SEESTRASSE", "length_km": "3.0", "seed": 6262, "terrain": "open", "menu_dist": 510.0,
		"junction": 9, "merge": 22, "cones": 16, "birch": 0.15,
		"lake": {"at": 530.0, "lat": 118.0, "rx": 170.0, "ry": 80.0, "level": -0.6},
		"stream": {"at": 1760.0},
		"rails": [[3, 20.0, 4, 40.0, 1.0]],
		"spectators": [[2, 70.0, 24.0, -1], [6, 0.0, 26.0, 0], [12, 0.0, 26.0, 0], [16, 30.0, 22.0, -1], [24, 70.0, 24.0, 1], [27, 65.0, 24.0, 1]],
		"hay": [[16, 32.0, 14.0, -1.0], [18, 30.0, 14.0, 1.0], [11, 45.0, 12.0, -1.0]],
		"houses": [[32.0, 1.0, 22.0, "house"], [64.0, 1.0, 25.0, "house"], [98.0, 1.0, 23.0, "barn"], [46.0, -1.0, 22.0, "house"],
			[82.0, -1.0, 24.0, "house"], [66.0, -1.0, 46.0, "church"], [460.0, -1.0, 24.0, "house"], [545.0, -1.0, 23.0, "hut"],
			[1140.0, 1.0, 17.0, "hut"], [2100.0, -1.0, 28.0, "barn"], [2390.0, 1.0, 24.0, "house"],
			[2810.0, 1.0, 23.0, "house"], [2850.0, -1.0, 24.0, "house"], [2890.0, 1.0, 26.0, "barn"], [2930.0, -1.0, 23.0, "house"], [2960.0, 1.0, 25.0, "house"]],
		"props": [[1120.0, -1.0, 7.5, "logs"], [1370.0, 1.0, 13.0, "stand"], [1690.0, 1.0, 7.5, "logs"], [1910.0, -1.0, 7.5, "logs"]],
		"peaks": [[0.0, -10.0, 1400.0, 560.0], [510.0, 70.0, 1250.0, 620.0], [2000.0, -8.0, 1500.0, 540.0], [2800.0, 12.0, 1300.0, 600.0]],
		"meadows": [[420.0, 640.0], [2030.0, 2500.0]],
		"fences": [[2060.0, 2170.0, 1.0], [2330.0, 2370.0, -1.0]],
		"layout": [
			# --- Dorf, lange schnelle Bögen am See entlang, Kuppe ---
			[150.0, 0.0, "snow", 0.0],
			[130.0, 40.0, "snow", 1.0],
			[140.0, -55.0, "snow", 2.0],
			[180.0, 0.0, "snow", 2.0],
			[150.0, -40.0, "snow", 2.0],
			[140.0, 50.0, "snow", 3.0],
			[50.0, 0.0, "snow", 7.0],
			[60.0, 0.0, "snow", 3.0],
			[50.0, 0.0, "snow", 3.0],
			# --- Abzweig links über den Hügel, Sprung ---
			[40.0, 75.0, "gravel", 3.0],
			[90.0, 0.0, "gravel", 6.0],
			[90.0, -50.0, "gravel", 9.0],
			[50.0, 0.0, "gravel", 13.0],
			[90.0, 0.0, "gravel", 8.0],
			[80.0, 45.0, "gravel", 6.0],
			# --- Matschsenke mit Bachfurt ---
			[50.0, 0.0, "mud", 5.0],
			[60.0, -70.0, "mud", 4.0],
			[70.0, 0.0, "mud", 3.0],
			[60.0, 65.0, "mud", 2.0],
			[60.0, 0.0, "mud", 2.0],
			[90.0, -45.0, "gravel", 2.0],
			[90.0, 0.0, "gravel", 2.0],
			# --- Einmündung rechts, Vollgas auf der Landstraße ins Dorf ---
			[40.0, -75.0, "gravel", 2.0],
			[170.0, 0.0, "snow", 2.0],
			[140.0, 45.0, "snow", 2.0],
			[180.0, 0.0, "snow", 1.0],
			[150.0, -60.0, "snow", 1.0],
			[130.0, 40.0, "snow", 1.0],
			[240.0, 0.0, "snow", 0.0],
		],
	},
	"test_track": {
		"title": "TESTSTRECKE", "length_km": "1.7", "seed": 1986, "terrain": "valley", "menu_dist": 700.0,
		"junction": 11, "hang": [1, 10.0, 4, 20.0], "cones": 26,
		"spectators": [[15, 45.0, 24.0, 1], [26, 27.5, 30.0, 1], [7, 0.0, 26.0, 0], [2, 30.0, 20.0, 1]],
		"hay": [[26, 27.5, 22.0, 1.0], [22, 30.0, 14.0, 1.0], [24, 28.0, 14.0, -1.0]],
		"houses": [], "props": [], "peaks": [[0.0, 0.0, 1350.0, 430.0], [1700.0, 0.0, 1250.0, 480.0]], "meadows": [], "fences": [],
		"layout": [
			# --- Start: verschneite Landstraße mit Wechselkurven und Kuppe ---
			[80.0, 0.0, "snow", 0.0],
			[60.0, -35.0, "snow", 1.0],
			[60.0, 45.0, "snow", 1.5],
			[60.0, -45.0, "snow", 2.0],
			[55.0, 40.0, "snow", 2.5],
			[30.0, 0.0, "snow", 3.0],
			[40.0, 0.0, "snow", 7.5],       # Kuppe hinauf
			[35.0, 0.0, "snow", 4.0],       # Kuppe hinab
			[60.0, -30.0, "snow", 3.5],
			[50.0, 30.0, "snow", 3.0],
			[50.0, 0.0, "snow", 3.0],       # Anfahrt Abzweig (eben)
			# --- Abzweig: enge Linkskurve von der Straße auf den Feldweg ---
			[35.0, 80.0, "gravel", 3.0],
			# --- Feldweg Schotter im Wald, mittlere Kurven ---
			[50.0, 0.0, "gravel", 3.0],
			[80.0, -40.0, "gravel", 4.5],
			[50.0, 0.0, "gravel", 5.5],
			[90.0, 60.0, "gravel", 6.5],
			[40.0, 0.0, "gravel", 6.5],
			[35.0, -8.0, "gravel", 6.25],   # Rechts, zieht zu (sanft ...
			[35.0, -27.0, "gravel", 6.0],   # ... dann enger)
			[60.0, 45.0, "gravel", 5.5],
			[40.0, 0.0, "gravel", 5.0],
			# --- Matsch: Kehren und eine Haarnadel ---
			[30.0, 0.0, "mud", 4.5],
			[45.0, 90.0, "mud", 3.0],       # Linkskehre
			[40.0, 0.0, "mud", 2.0],
			[45.0, -100.0, "mud", 1.0],     # Rechtskehre
			[45.0, 0.0, "mud", 0.5],
			[55.0, 180.0, "mud", 0.0],      # Haarnadel links
			[60.0, -20.0, "mud", -1.0],     # Ausfahrt leicht öffnend
			[22.0, -38.0, "mud", -1.3],     # Rechts, öffnet (eng ...
			[23.0, -17.0, "mud", -1.5],     # ... dann weiter)
			[40.0, 0.0, "mud", -1.0],
			[45.0, 60.0, "mud", 0.0],
			[35.0, 0.0, "mud", 0.5],
			# --- Ziel im Wald ---
			[40.0, -20.0, "gravel", 0.5],
			[90.0, 0.0, "gravel", 0.5],
		],
	},
}

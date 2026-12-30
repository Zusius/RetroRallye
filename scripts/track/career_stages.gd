extends RefCounted
## Etappen der Karriere, rund 5 km lang. Gebaut mit den Bausteinen der Tagesstrecke, aber mit
## festen Startwerten: Jede Etappe sieht immer gleich aus, man kann sie lernen.
##
## seed, kind oder die Bausteine unten ändern heißt: andere Strecke, dann auch PAR neu messen
## (career.gd). Dasselbe gilt für Änderungen am Generator in daily.gd.

const Daily := preload("res://scripts/track/daily.gd")
const CoastStages := preload("res://scripts/track/coast_stages.gd")
const AlpsStages := preload("res://scripts/track/alps_stages.gd")
const NorthStages := preload("res://scripts/track/north_stages.gd")
const DesertStages := preload("res://scripts/track/desert_stages.gd")

const MIN_LENGTH := 4700.0
const MAX_LENGTH := 5400.0
const PROBE_LENGTH := [1150.0, 1500.0]
const RUN_OUT := 270.0               ## Platz hinter dem Ziel, dort steht vielleicht das Teamzelt

## kind: "wald" Schotter, "moor" viel Matsch, "strasse" Landstraße, "berg" Kehren hinauf, "tal" Kehren hinunter,
## "probe" kurze Teststrecke mit jedem Untergrund, "ring" und "schloss" = eigens entworfene Strecken des Heimatpokals
const LIST := {
	"k_hirschwald": {"title": "HIRSCHWALD", "kind": "wald", "seed": 25},
	"k_kaltenmoor": {"title": "KALTENMOOR", "kind": "moor", "seed": 155},
	"k_adlerstieg": {"title": "ADLERSTIEG", "kind": "berg", "seed": 19},
	"k_uferstrasse": {"title": "UFERSTRASSE", "kind": "strasse", "seed": 155},
	"k_weihergrund": {"title": "WEIHERGRUND", "kind": "moor", "seed": 4},
	"k_talblick": {"title": "TALBLICK", "kind": "tal", "seed": 367},
	"k_kornfeld": {"title": "KORNFELD", "kind": "strasse", "seed": 226},
	"k_muehlgrund": {"title": "MÜHLGRUND", "kind": "wald", "seed": 7},
	"k_lerchenhang": {"title": "LERCHENHANG", "kind": "wald", "seed": 20},
	"k_fuchsbau": {"title": "FUCHSBAU", "kind": "wald", "seed": 423},
	"k_dachsgraben": {"title": "DACHSGRABEN", "kind": "moor", "seed": 501},
	"k_eichenhain": {"title": "EICHENHAIN", "kind": "wald", "seed": 451},
	"k_muehlbach": {"title": "AM MÜHLBACH", "kind": "strasse", "seed": 550},
	"k_wehrbruecke": {"title": "WEHRBRÜCKE", "kind": "wald", "seed": 441},
	"k_steinmuehle": {"title": "STEINMÜHLE", "kind": "tal", "seed": 1757},
	"k_hochwald": {"title": "HOCHWALD", "kind": "wald", "seed": 468},
	"k_hirschkehren": {"title": "HIRSCHKEHREN", "kind": "berg", "seed": 407},
	"k_gratweg": {"title": "GRATWEG", "kind": "tal", "seed": 1303},
	"k_teufelsgraben": {"title": "TEUFELSGRABEN", "kind": "moor", "seed": 527},
	"k_heimatring": {"title": "HEIMATRING", "kind": "ring", "seed": 100006},
	"k_schlossberg": {"title": "SCHLOSSBERG", "kind": "schloss", "seed": 47},
	# Küste, siehe coast_stages.gd
	"k_kapstrasse": {"title": "KAPSTRASSE", "kind": "klippe", "seed": 4},
	"k_windgrat": {"title": "WINDGRAT", "kind": "kehren", "seed": 26},
	"k_moewenfels": {"title": "MÖWENFELS", "kind": "klippe", "seed": 14},
	"k_steilufer": {"title": "STEILUFER", "kind": "kehren", "seed": 37},
	"k_abbruchkante": {"title": "ABBRUCHKANTE", "kind": "kehren", "seed": 64},
	"k_schafweide": {"title": "SCHAFWEIDE", "kind": "klippe", "seed": 24},
	"k_fischmarkt": {"title": "FISCHMARKT", "kind": "hafen", "seed": 45},
	"k_containerkai": {"title": "CONTAINERKAI", "kind": "hafen", "seed": 57},
	"k_werftstrasse": {"title": "WERFTSTRASSE", "kind": "hafen", "seed": 92},
	"k_nebelpfad": {"title": "NEBELPFAD", "kind": "sumpf", "seed": 3},
	"k_irrlicht": {"title": "IRRLICHT", "kind": "sumpf", "seed": 6},
	"k_torfstich": {"title": "TORFSTICH", "kind": "sumpf", "seed": 12},
	"k_badestrand": {"title": "BADESTRAND", "kind": "strand", "seed": 2},
	"k_wellenweg": {"title": "WELLENWEG", "kind": "strand", "seed": 6},
	"k_promenade": {"title": "PROMENADE", "kind": "bucht", "seed": 28},
	"k_wanderduene": {"title": "WANDERDÜNE", "kind": "duenen", "seed": 5},
	"k_sandkuhle": {"title": "SANDKUHLE", "kind": "duenen", "seed": 9},
	"k_strandhafer": {"title": "STRANDHAFER", "kind": "duenen", "seed": 14},
	"k_kuestenweg": {"title": "KÜSTENWEG", "kind": "bucht", "seed": 45},
	"k_dammflut": {"title": "DAMM BEI FLUT", "kind": "damm", "seed": 1},
	"k_hafenrunde": {"title": "HAFENRUNDE", "kind": "runde", "seed": 1},
	# Gebirge, siehe alps_stages.gd
	"k_sonnenalm": {"title": "SONNENALM", "kind": "alm", "seed": 1},
	"k_kuhglocke": {"title": "KUHGLOCKE", "kind": "alm", "seed": 11},
	"k_heuweg": {"title": "HEUWEG", "kind": "alm", "seed": 18},
	"k_talabtrieb": {"title": "TALABTRIEB", "kind": "abfahrt", "seed": 9},
	"k_staumauer": {"title": "STAUMAUER", "kind": "stausee", "seed": 8},
	"k_uferpfad": {"title": "UFERPFAD", "kind": "stausee", "seed": 17},
	"k_druckstollen": {"title": "DRUCKSTOLLEN", "kind": "stausee", "seed": 23},
	"k_wildbach": {"title": "WILDBACH", "kind": "klamm", "seed": 8},
	"k_schotterwerk": {"title": "SCHOTTERWERK", "kind": "steinbruch", "seed": 2},
	"k_sprengplatz": {"title": "SPRENGPLATZ", "kind": "steinbruch", "seed": 10},
	"k_geroellhalde": {"title": "GERÖLLHALDE", "kind": "steinbruch", "seed": 21},
	"k_adlerhorst": {"title": "ADLERHORST", "kind": "joch", "seed": 3},
	"k_wolfsklamm": {"title": "WOLFSKLAMM", "kind": "klamm", "seed": 26},
	"k_teufelsbruecke": {"title": "TEUFELSBRÜCKE", "kind": "klamm", "seed": 15},
	"k_tropfstein": {"title": "TROPFSTEIN", "kind": "klamm", "seed": 41},
	"k_felsentor": {"title": "FELSENTOR", "kind": "abfahrt", "seed": 2},
	"k_sonnenjoch": {"title": "SONNENJOCH", "kind": "joch", "seed": 8},
	"k_wetterjoch": {"title": "WETTERJOCH", "kind": "joch", "seed": 6},
	"k_eisjoch": {"title": "EISJOCH", "kind": "joch", "seed": 16},
	"k_lawinenhang": {"title": "LAWINENHANG", "kind": "abfahrt", "seed": 12},
	"k_talwaerts": {"title": "TALWÄRTS", "kind": "abfahrt", "seed": 20},
	"k_almrausch": {"title": "ALMRAUSCH", "kind": "alm", "seed": 22},
	"k_hoellental": {"title": "HÖLLENTAL", "kind": "klamm", "seed": 51},
	"k_steinschlag": {"title": "STEINSCHLAG", "kind": "steinbruch", "seed": 17},
	"k_koenigspass": {"title": "KÖNIGSPASS", "kind": "koenigspass", "seed": 8},
	"k_talsperre": {"title": "TALSPERRE", "kind": "talsperre", "seed": 4},
	# Norden, siehe north_stages.gd
	"k_anglerpfad": {"title": "ANGLERPFAD", "kind": "seenkette", "seed": 1},
	"k_dorfstrasse": {"title": "DORFSTRASSE", "kind": "nordwald", "seed": 1},
	"k_fichtenweg": {"title": "FICHTENWEG", "kind": "nordwald", "seed": 4},
	"k_rentierpfad": {"title": "RENTIERPFAD", "kind": "nordwald", "seed": 9},
	"k_eisloch": {"title": "EISLOCH", "kind": "seenkette", "seed": 5},
	"k_polarnacht": {"title": "POLARNACHT", "kind": "nordwald", "seed": 13},
	"k_sternsee": {"title": "STERNSEE", "kind": "seenkette", "seed": 8},
	"k_mondeis": {"title": "MONDEIS", "kind": "gletscherweg", "seed": 2},
	"k_feuernacht": {"title": "FEUERNACHT", "kind": "feuerland", "seed": 4},
	"k_nordlicht": {"title": "NORDLICHT", "kind": "nordwald", "seed": 16},
	"k_blankeis": {"title": "BLANKEIS", "kind": "seenkette", "seed": 11},
	"k_spiegelsee": {"title": "SPIEGELSEE", "kind": "seenkette", "seed": 14},
	"k_gletschertor": {"title": "GLETSCHERTOR", "kind": "gletscherweg", "seed": 5},
	"k_eiskante": {"title": "EISKANTE", "kind": "gletscherweg", "seed": 9},
	"k_tausendseen": {"title": "TAUSEND SEEN", "kind": "seenkette", "seed": 16},
	"k_schneewand": {"title": "SCHNEEWAND", "kind": "sturmfeld", "seed": 1},
	"k_weissewand": {"title": "WEISSE WAND", "kind": "sturmfeld", "seed": 8},
	"k_feuerberg": {"title": "FEUERBERG", "kind": "feuerland", "seed": 3},
	"k_aschepfad": {"title": "ASCHEPFAD", "kind": "feuerland", "seed": 9},
	"k_sturmgrat": {"title": "STURMGRAT", "kind": "gletscherweg", "seed": 12},
	"k_polarkreis": {"title": "POLARKREIS", "kind": "nordwald", "seed": 7},
	"k_packeis": {"title": "PACKEIS", "kind": "seenkette", "seed": 3},
	"k_eishoehle": {"title": "EISHÖHLE", "kind": "gletscherweg", "seed": 15},
	"k_dampfquelle": {"title": "DAMPFQUELLE", "kind": "feuerland", "seed": 14},
	"k_eisrunde": {"title": "EISRUNDE", "kind": "eisrunde", "seed": 1},
	"k_feuereis": {"title": "FEUER UND EIS", "kind": "feuereis", "seed": 4},
	# Wüste, siehe desert_stages.gd
	"k_rotstein": {"title": "ROTSTEIN", "kind": "felsschlucht", "seed": 2},
	"k_geierschlucht": {"title": "GEIERSCHLUCHT", "kind": "felsschlucht", "seed": 5},
	"k_steinmeer": {"title": "STEINMEER", "kind": "karawane", "seed": 2},
	"k_felsnadel": {"title": "FELSNADEL", "kind": "felsschlucht", "seed": 11},
	"k_schlangenpass": {"title": "SCHLANGENPASS", "kind": "felsschlucht", "seed": 16},
	"k_rotestor": {"title": "ROTES TOR", "kind": "felsschlucht", "seed": 19},
	"k_palmengarten": {"title": "PALMENGARTEN", "kind": "palmenhain", "seed": 1},
	"k_lehmgassen": {"title": "LEHMGASSEN", "kind": "palmenhain", "seed": 6},
	"k_kamelpfad": {"title": "KAMELPFAD", "kind": "karawane", "seed": 9},
	"k_brunnenweg": {"title": "BRUNNENWEG", "kind": "palmenhain", "seed": 12},
	"k_nachtbasar": {"title": "NACHTBASAR", "kind": "palmenhain", "seed": 15},
	"k_datteltal": {"title": "DATTELTAL", "kind": "karawane", "seed": 17},
	"k_salzkruste": {"title": "SALZKRUSTE", "kind": "salzfahrt", "seed": 3},
	"k_weissesmeer": {"title": "WEISSES MEER", "kind": "salzfahrt", "seed": 7},
	"k_luftspiegel": {"title": "LUFTSPIEGEL", "kind": "salzfahrt", "seed": 12},
	"k_horizont": {"title": "HORIZONT", "kind": "salzfahrt", "seed": 17},
	"k_salzstrasse": {"title": "SALZSTRASSE", "kind": "karawane", "seed": 21},
	"k_flirrgrund": {"title": "FLIRRGRUND", "kind": "salzfahrt", "seed": 21},
	"k_gelbewand": {"title": "GELBE WAND", "kind": "duenenmeer", "seed": 3},
	"k_sphinx": {"title": "SPHINX", "kind": "ruinenfeld", "seed": 3},
	"k_sandteufel": {"title": "SANDTEUFEL", "kind": "duenenmeer", "seed": 8},
	"k_saeulengang": {"title": "SÄULENGANG", "kind": "ruinenfeld", "seed": 10},
	"k_duenenkamm": {"title": "DÜNENKAMM", "kind": "duenenmeer", "seed": 15},
	"k_stadtimsand": {"title": "STADT IM SAND", "kind": "ruinenfeld", "seed": 20},
	"k_aufbruch": {"title": "AUFBRUCH", "kind": "karawane", "seed": 11},
	"k_rotewand": {"title": "ROTE WAND", "kind": "felsschlucht", "seed": 7},
	"k_weisseebene": {"title": "WEISSE EBENE", "kind": "salzfahrt", "seed": 9},
	"k_duenental": {"title": "DÜNENTAL", "kind": "duenenmeer", "seed": 18},
	"k_oasennacht": {"title": "OASENNACHT", "kind": "palmenhain", "seed": 9},
	"k_koenigsgrab": {"title": "KÖNIGSGRAB", "kind": "ruinenfeld", "seed": 5},
	"k_durchquerung": {"title": "DURCHQUERUNG", "kind": "durchquerung", "seed": 1},
	"k_wuestennacht": {"title": "NACHT UND STURM", "kind": "wuestennacht", "seed": 2},
	"k_probe": {"title": "PROBEFAHRT", "kind": "probe", "seed": 8},
}

static var _cache := {}


static func has(id: String) -> bool:
	return LIST.has(id)


static func data(id: String) -> Dictionary:
	if not _cache.has(id):
		var def := make(LIST[id].kind, LIST[id].seed)
		if def.is_empty():
			push_error("Karriere: %s lässt sich mit diesem Startwert nicht bauen" % id)
			def = make("wald", 1)
		def["title"] = LIST[id].title
		_cache[id] = def
	return _cache[id]


## Ein Versuch; leer, wenn der Verlauf nicht passt. Die Startwerte in LIST passen beim ersten Mal.
static func make(kind: String, start: int) -> Dictionary:
	if kind in CoastStages.KINDS:
		return CoastStages.make(kind, start)
	if kind in AlpsStages.KINDS:
		return AlpsStages.make(kind, start)
	if kind in NorthStages.KINDS:
		return NorthStages.make(kind, start)
	if kind in DesertStages.KINDS:
		return DesertStages.make(kind, start)
	var r := RandomNumberGenerator.new()
	r.seed = hash(kind) + start
	var g := _Long.new(r)
	match kind:
		"strasse": g.road()
		"moor": g.moor()
		"berg", "tal": g.hill(kind == "berg")
		"ring": g.ring()
		"schloss": g.castle()
		"probe": g.probe()
		_: g.forest()
	var tr := Daily._trace(g)
	var span: Array = PROBE_LENGTH if kind == "probe" else [MIN_LENGTH, MAX_LENGTH]
	if Daily._check(g, tr, span[0], span[1], RUN_OUT) != "":
		return {}
	var def := Daily._dress(r, g, tr)
	def["seed"] = absi(hash(kind) + start) % 1000000 + 17
	return def


class _Long extends Daily._Layout:
	## Vor dem Ziel noch ein Stück, damit es 5 km werden
	var more := true

	func finish() -> void:
		if more:
			gravel(r.randi_range(4, 6), 0.02, r.randf() < 0.8)
			if r.randf() < 0.6:
				mud(r.randi_range(2, 3), ford < 0 and r.randf() < 0.5, hairpins.size() < 2)
			gravel(r.randi_range(2, 5), 0.02, r.randf() < 0.5)
		super()

	func moor() -> void:
		more = false
		add(rnd(110.0, 150.0), 0.0, "snow")
		for k in r.randi_range(1, 3):
			curve(85.0, 130.0, 35.0, 60.0, "snow", 0.015)
		turn_off(side(80.0))
		gravel(r.randi_range(2, 4), 0.02, r.randf() < 0.6)
		mud(r.randi_range(6, 8), true, true)
		gravel(r.randi_range(4, 6), 0.02, true)
		mud(r.randi_range(6, 8), false, true)
		gravel(r.randi_range(2, 4), 0.02, r.randf() < 0.5)
		finish()

	func road() -> void:
		add(rnd(120.0, 160.0), 0.0, "snow")
		_road_part(r.randi_range(6, 8))
		turn_off(side(80.0))
		gravel(r.randi_range(4, 6), 0.02, true)
		# Einmündung (immer rechts) zurück auf die Landstraße
		add(60.0, 0.0, "gravel", 0.0)
		merge = add(40.0, -75.0, "gravel", 0.0)
		add(rnd(140.0, 170.0), 0.0, "snow", 0.0)
		_road_part(r.randi_range(7, 10))
		add(rnd(210.0, 250.0), 0.0, "snow", 0.0)

	## Eine knappe Minute: Straße, Schotter mit Sprung, Matsch mit Kehre
	func probe() -> void:
		add(120.0, 0.0, "snow")
		for k in 2:
			curve(90.0, 115.0, 45.0, 60.0, "snow", 0.01)
		turn_off(side(80.0))
		add(rnd(60.0, 80.0), 0.0, "gravel", -1.0)
		curve(85.0, 105.0, 45.0, 60.0, "gravel", 0.01)
		jump("gravel")
		curve(80.0, 100.0, 45.0, 65.0, "gravel", 0.01)
		mud(2, false, true)
		curve(80.0, 100.0, 40.0, 60.0, "gravel", 0.01)
		add(rnd(185.0, 200.0), 0.0, "gravel")

	## Von allem etwas in fester Folge: Landstraße mit Kuppe, Waldslalom, Doppelsprung,
	## Matschkessel mit Furt und Kehre, Schotterkehre, Schlussspurt durchs Dorf.
	func ring() -> void:
		var s := -1.0 if r.randf() < 0.5 else 1.0
		add(140.0, 0.0, "snow")
		for a: float in [45.0, -60.0, 50.0]:
			add(rnd(95.0, 135.0), a * s, "snow", rnd(-1.0, 1.0))
		add(rnd(90.0, 140.0), 0.0, "snow")
		jumps.append(add(50.0, 0.0, "snow", 4.0))
		add(65.0, 0.0, "snow", -4.0)
		add(rnd(110.0, 140.0), -55.0 * s, "snow")
		turn_off(s)
		add(rnd(60.0, 90.0), 0.0, "gravel", -1.0)
		for a: float in [-65.0, 60.0, -60.0, 65.0, -70.0]:   # Slalom
			add(rnd(70.0, 85.0), a * s, "gravel", rnd(-1.0, 1.0))
		jump("gravel")
		jump("gravel")
		add(rnd(90.0, 110.0), -60.0 * s, "gravel")
		straight(120.0, 170.0, "gravel", 0.01)
		add(rnd(75.0, 95.0), 70.0 * s, "gravel")
		add(50.0, 0.0, "mud", -0.5)
		for a: float in [80.0, -85.0]:
			sharp.append(add(rnd(50.0, 60.0), a * s, "mud"))
		ford = add(80.0, 0.0, "mud")
		hairpins.append(add(60.0, 165.0 * s, "mud"))   # vom Hinweg weg
		straight(80.0, 130.0, "mud", 0.01)
		sharp.append(add(rnd(50.0, 60.0), -75.0 * s, "mud"))
		straight(60.0, 110.0, "mud", 0.01)
		for k in 3:
			curve(85.0, 115.0, 45.0, 70.0, "gravel", 0.01)
			straight(60.0, 120.0, "gravel", 0.01)
		hairpins.append(add(rnd(60.0, 66.0), 155.0 * (1.0 if r.randf() < 0.5 else -1.0), "gravel"))
		straight(100.0, 160.0, "gravel", 0.01)
		jump("gravel")
		for k in r.randi_range(2, 4):
			curve(80.0, 115.0, 45.0, 70.0, "gravel", 0.015)
			straight(50.0, 110.0, "gravel", 0.01)
		add(60.0, 0.0, "gravel")
		merge = add(40.0, -75.0, "gravel")
		add(150.0, 0.0, "snow")
		for k in 3:
			curve(110.0, 150.0, 35.0, 60.0, "snow", 0.01)
		add(240.0, 0.0, "snow")

	## Fünf Kehren zum Schloss hinauf, Sprung am Tor, dann auf Schotter mit zwei Kehren hinunter.
	func castle() -> void:
		slope = true
		up = true
		add(135.0, 0.0, "snow")
		var s := 1.0 if r.randf() < 0.5 else -1.0
		add(85.0, -40.0 * s, "snow", 3.0)
		for k in 6:
			var l := rnd(112.0, 150.0)
			ramps.append(add(l, 0.0, "snow", l * 0.09))
			if k < 5:
				turns.append(add(rnd(65.0, 70.0), rnd(158.0, 166.0) * s, "snow", 3.0))
				s = -s
		jumps.append(add(50.0, 0.0, "snow", 4.0))
		add(85.0, 0.0, "snow", -5.0)
		top = segs.size() - 1
		curve(95.0, 115.0, 40.0, 50.0, "snow", 0.0)
		add(75.0, 0.0, "snow", -4.0)
		turn_off(side(80.0))
		for k in 2:
			for i in r.randi_range(3, 4):
				var l := rnd(80.0, 105.0)
				var a := rnd(45.0, 65.0)
				add(l, a * side(a), "gravel", -l * 0.055)
				l = rnd(60.0, 110.0)
				add(l, 0.0, "gravel", -l * 0.055)
			var l2 := rnd(64.0, 70.0)
			hairpins.append(add(l2, rnd(150.0, 162.0) * side(155.0), "gravel", -2.0))
			add(rnd(90.0, 130.0), 0.0, "gravel", -4.0)
		jump("gravel")
		for i in r.randi_range(3, 6):
			curve(80.0, 110.0, 40.0, 65.0, "gravel", 0.0)
			straight(60.0, 100.0, "gravel", 0.0)
		more = false
		finish()

	func _road_part(n: int) -> void:
		var crest := r.randi_range(2, n - 1)
		for k in n:
			if r.randf() < 0.25:
				curve(60.0, 80.0, 55.0, 85.0, "snow", 0.01)
			else:
				curve(85.0, 145.0, 35.0, 65.0, "snow", 0.02)
			if k == crest:
				var up_h := rnd(3.5, 4.2)
				jumps.append(add(50.0, 0.0, "snow", up_h))
				add(65.0, 0.0, "snow", -up_h)
			elif r.randf() < 0.45:
				straight(60.0, 160.0, "snow", 0.015)

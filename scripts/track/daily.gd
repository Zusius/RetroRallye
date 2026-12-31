extends RefCounted
## Tagesstrecke: baut aus einem Datum eine vollständige Etappe im Format von stages.gd.
## Dasselbe Datum ergibt überall dieselbe Strecke, dasselbe Wetter und denselben Namen.
##
## Ablauf: Verlauf würfeln (Dorfstraße -> Abzweig -> Schotter -> Matsch -> Schotter -> Ziel,
## an manchen Tagen Serpentinen), prüfen (_check) und bei einem Fehler neu würfeln. Danach
## Häuser, Zuschauer, Ballen, See und Bach dorthin setzen, wo Platz ist.
##
## VERSION hochzählen, sobald sich an den Strecken etwas ändert: Die Kennung und damit
## Bestenliste und Ghosts gehören dann zu den neuen Strecken.

const VERSION := 1
const PREFIX := "daily1_"            ## daily<VERSION>_JJJJMMTT
const MIN_LENGTH := 2500.0
const MAX_LENGTH := 3300.0
const STUB := 90.0                   ## gesperrte Straße hinter Abzweig und Einmündung
const MAX_TRIES := 400

const WEATHER := [["winter", 28], ["sommer", 28], ["regen", 27], ["nebel", 9], ["sturm", 8]]
const NAMES := ["EICHEN", "HIRSCH", "STEIN", "FUCHS", "WOLFS", "BIRKEN", "ROTEN", "KALTEN", "ADLER", "MÜHL",
	"HASEL", "RABEN", "TANNEN", "SILBER", "MOOS", "DACHS", "BUCHEN", "SCHWARZ", "FALKEN", "LERCHEN", "ERLEN", "KREUZ"]
const ENDS_FOREST := ["WALD", "GRUND", "TAL", "BACH", "FELD", "BRUCH", "WINKEL", "RIED"]
const ENDS_LAKE := ["SEE", "WEIHER", "MOOR"]
const ENDS_HILL := ["PASS", "HÖHE", "BERG", "STIEG", "JOCH"]

static var _cache := {}              ## Kennung -> fertige Etappe
static var path := "user://daily.json"
static var _firsts: Variant = null   ## Kennung -> Zeit des ersten Versuchs in ms, -1 = nicht ins Ziel gekommen


static func today_id() -> String:
	var d := Time.get_date_dict_from_system()
	return PREFIX + "%04d%02d%02d" % [d.year, d.month, d.day]


static func is_daily(id: String) -> bool:
	return id.begins_with("daily")


## "28.12.2026"
static func date_text(id: String) -> String:
	var s := id.get_slice("_", 1)
	return "%s.%s.%s" % [s.substr(6, 2), s.substr(4, 2), s.substr(0, 4)]


static func condition(id: String) -> String:
	var r := _rng(id, 1)
	var roll := r.randi_range(0, 99)
	for w: Array in WEATHER:
		roll -= int(w[1])
		if roll < 0:
			return w[0]
	return "winter"


static func data(id: String) -> Dictionary:
	if not _cache.has(id):
		_cache[id] = _make(id)
	return _cache[id]


# --- Erster Versuch -----------------------------------------------------------------

static func firsts() -> Dictionary:
	if _firsts == null:
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		_firsts = v if typeof(v) == TYPE_DICTIONARY else {}
	return _firsts


static func set_first(id: String, ms: int) -> void:
	firsts()[id] = ms
	Leaderboard.write_json_atomic(path, _firsts)


## "02:14.80", "NICHT IM ZIEL" oder "--:--.--", solange noch niemand gestartet ist
static func first_text(id: String) -> String:
	if not firsts().has(id):
		return Leaderboard.format_ms(-1)
	var ms := int(_firsts[id])
	return Leaderboard.format_ms(ms) if ms >= 0 else "NICHT IM ZIEL"


static func _rng(id: String, salt: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = int(id.get_slice("_", 1)) * 1000 + salt * 7 + VERSION
	return r


# --- Etappe ---------------------------------------------------------------------

static func _make(id: String) -> Dictionary:
	var r := _rng(id, 2)
	var hill := r.randf() < 0.25
	for t in MAX_TRIES:
		var g := _Layout.new(r)
		if hill:
			g.hill(r.randf() < 0.5)
		else:
			g.forest()
		var tr := _trace(g)
		if (_check(g, tr) if is_daily(id) else _check(g, tr, MIN_LENGTH, MAX_LENGTH, 270.0)) != "":   # Zufalls-Rallye: hinter dem Ziel ist Platz fürs Teamzelt
			continue
		var def := _dress(r, g, tr)
		def["seed"] = int(id.get_slice("_", 1)) % 1000000 + 17
		def["tries"] = t + 1
		return def
	push_error("Daily: keine Strecke für %s gefunden" % id)
	return {}


## Würfelt den Verlauf und merkt sich, was wo liegt.
class _Layout:
	var r: RandomNumberGenerator
	var segs: Array = []             ## wie layout in stages.gd
	var h := 0.0
	var heading := 0.0               ## Grad, + = links
	var start_height := 0.0
	var junction := -1
	var merge := -1
	var jumps: Array[int] = []
	var hairpins: Array[int] = []
	var sharp: Array[int] = []       ## enge Kurven im Matsch
	var ford := -1
	var ramps: Array[int] = []       ## Rampen zwischen den Kehren
	var turns: Array[int] = []       ## die Kehren selbst
	var up := false
	var slope := false
	var top := -1                    ## letztes Segment am Berg

	func _init(rng: RandomNumberGenerator) -> void:
		r = rng

	func add(length: float, turn: float, surf: String, dh := 0.0) -> int:
		h += dh
		heading += turn
		segs.append([snappedf(length, 5.0), snappedf(turn, 5.0), surf, snappedf(h, 0.5)])
		return segs.size() - 1

	func rnd(a: float, b: float) -> float:
		return r.randf_range(a, b)

	## Richtung der nächsten Kurve: meist zurück zur Grundrichtung, damit nichts im Kreis läuft
	func side(angle: float) -> float:
		if absf(heading) > 60.0:
			return -signf(heading) if r.randf() < 0.92 or absf(heading + signf(heading) * angle) > 170.0 else signf(heading)
		return 1.0 if r.randf() < 0.5 else -1.0

	func curve(len_a: float, len_b: float, ang_a: float, ang_b: float, surf: String, grade: float) -> int:
		var a := rnd(ang_a, ang_b)
		var l := rnd(len_a, len_b)
		return add(l, a * side(a), surf, l * rnd(-grade, grade))

	func straight(a: float, b: float, surf: String, grade: float) -> int:
		var l := rnd(a, b)
		return add(l, 0.0, surf, l * rnd(-grade, grade))

	func jump(surf: String) -> void:
		var up_h := rnd(3.0, 4.2)
		jumps.append(add(rnd(45.0, 50.0), 0.0, surf, up_h))
		add(rnd(75.0, 100.0), 0.0, surf, -up_h - rnd(0.0, 1.5))

	func turn_off(sign: float) -> void:
		add(50.0, 0.0, "snow")          # Anfahrt eben
		junction = add(rnd(35.0, 40.0), rnd(70.0, 85.0) * sign, "gravel")

	func gravel(n: int, grade: float, with_jump: bool) -> void:
		var at := r.randi_range(1, maxi(1, n - 1)) if with_jump else -1
		for k in n:
			if k == at:
				jump("gravel")
			curve(75.0, 115.0, 40.0, 70.0, "gravel", grade)
			if r.randf() < 0.55:
				straight(50.0, 120.0, "gravel", grade)

	func mud(n: int, with_ford: bool, with_hairpin: bool) -> void:
		add(rnd(40.0, 60.0), 0.0, "mud", -0.5)
		var ford_at := r.randi_range(0, n - 1) if with_ford else -1
		var hair_at := r.randi_range(0, n - 1) if with_hairpin else -1
		for k in n:
			if k == hair_at:
				var s := side(165.0)
				hairpins.append(add(rnd(55.0, 60.0), rnd(155.0, 175.0) * s, "mud", 0.0))
			else:
				sharp.append(curve(45.0, 65.0, 60.0, 95.0, "mud", 0.01))
			if k == ford_at:
				ford = add(80.0, 0.0, "mud", 0.0)
			else:
				straight(50.0, 95.0, "mud", 0.015)

	func finish() -> void:
		if r.randf() < 0.35:
			# Einmündung (immer rechts) zurück auf die Landstraße
			add(60.0, 0.0, "gravel", 0.0)
			merge = add(40.0, -75.0, "gravel", 0.0)
			add(rnd(140.0, 170.0), 0.0, "snow", 0.0)
			for k in r.randi_range(1, 3):
				curve(120.0, 150.0, 35.0, 60.0, "snow", 0.01)
			add(rnd(210.0, 250.0), 0.0, "snow", 0.0)
		else:
			curve(80.0, 100.0, 30.0, 50.0, "gravel", 0.01)
			straight(90.0, 140.0, "gravel", 0.01)
			curve(75.0, 95.0, 35.0, 60.0, "gravel", 0.01)
			add(rnd(180.0, 200.0), 0.0, "gravel", 0.0)

	func forest() -> void:
		add(rnd(110.0, 170.0), 0.0, "snow")
		for k in r.randi_range(2, 5):
			curve(80.0, 145.0, 35.0, 60.0, "snow", 0.02)
			if r.randf() < 0.35:
				straight(60.0, 170.0, "snow", 0.015)
		if r.randf() < 0.6:
			var up_h := rnd(3.5, 4.2)
			jumps.append(add(50.0, 0.0, "snow", up_h))
			add(55.0, 0.0, "snow", -up_h)
		turn_off(side(80.0))
		add(rnd(60.0, 90.0), 0.0, "gravel", -1.0)
		gravel(r.randi_range(3, 6), 0.025, r.randf() < 0.8)
		mud(r.randi_range(3, 6), r.randf() < 0.55, r.randf() < 0.65)
		gravel(r.randi_range(1, 3), 0.025, r.randf() < 0.5)
		if r.randf() < 0.3:
			mud(2, false, false)
		finish()

	## Serpentinen auf der Landstraße, hinauf oder hinunter, danach Bergwald
	func hill(going_up: bool) -> void:
		slope = true
		up = going_up
		var n := r.randi_range(2, 4)
		var grade := (0.09 if up else -0.085)
		if not up:
			start_height = 100.0
			h = start_height
		add(rnd(125.0, 145.0), 0.0, "snow", 0.0 if up else -3.0)
		curve(80.0, 90.0, 35.0, 45.0, "snow", 0.0)
		segs[-1][3] = snappedf(h + (3.0 if up else -3.0), 0.5)
		h = segs[-1][3]
		var s := -signf(segs[-1][1])     # erste Kehre von der Anfahrt weg
		for k in n + 1:
			var l := rnd(110.0, 155.0)
			ramps.append(add(l, 0.0, "snow", l * grade))
			if k < n:
				turns.append(add(rnd(65.0, 70.0), rnd(158.0, 166.0) * s, "snow", 3.0 * signf(grade)))
				s = -s
		top = ramps[-1]
		if up:
			jumps.append(add(50.0, 0.0, "snow", 4.0))
			add(85.0, 0.0, "snow", -5.0)
			top = segs.size() - 1
		curve(90.0, 110.0, 40.0, 50.0, "snow", 0.0)
		var l2 := rnd(60.0, 80.0)
		add(l2, 0.0, "snow", -l2 * 0.05)
		turn_off(side(80.0))
		for k in r.randi_range(3, 5):
			var l := rnd(80.0, 100.0)
			var a := rnd(45.0, 65.0)
			add(l, a * side(a), "gravel", -l * (0.05 if h > 12.0 else 0.015))
			if r.randf() < 0.6:
				l = rnd(60.0, 100.0)
				add(l, 0.0, "gravel", -l * (0.05 if h > 12.0 else 0.0))
		if r.randf() < 0.6:
			jump("gravel")
		mud(r.randi_range(2, 4), false, r.randf() < 0.4)
		finish()


# --- Prüfen -----------------------------------------------------------------------

## {p: Punkte je Meter (x, z), f: Richtungen, st: Anfang jedes Segments, h: Höhe je Punkt (linear)}
static func _trace(g: _Layout) -> Dictionary:
	var p := PackedVector2Array([Vector2.ZERO])
	var f := PackedVector2Array([Vector2(0, -1)])
	var hs := PackedFloat32Array([g.start_height])
	var st: Array[float] = []
	var a := 0.0
	var x := 0.0
	var z := 0.0
	var h := g.start_height
	for e: Array in g.segs:
		st.append(float(p.size() - 1))
		var n := int(e[0])
		var turn := deg_to_rad(e[1])
		for k in n:
			a += turn / n * (1.0 - cos(TAU * (k + 0.5) / n))
			x -= sin(a)
			z -= cos(a)
			p.append(Vector2(x, z))
			f.append(Vector2(-sin(a), -cos(a)))
			hs.append(lerpf(h, e[3], (k + 1.0) / n))
		h = e[3]
	return {"p": p, "f": f, "st": st, "h": hs}


## Leer = in Ordnung, sonst der Grund, warum der Verlauf verworfen wird.
static func _check(g: _Layout, tr: Dictionary, shortest := MIN_LENGTH, longest := MAX_LENGTH, run_out := 60.0) -> String:
	var p: PackedVector2Array = tr.p
	var hs: PackedFloat32Array = tr.h
	var n := p.size()
	if n - 1 < shortest:
		return "zu kurz"
	if n - 1 > longest:
		return "zu lang"
	var prev := g.start_height
	for e: Array in g.segs:
		if absf(e[3] - prev) / float(e[0]) > 0.105:
			return "zu steil"
		if absf(deg_to_rad(e[1])) * 2.0 / float(e[0]) > 0.112:
			return "zu eng"
		prev = e[3]
	var hill_end := int(tr.st[g.top + 1]) if g.slope else 0
	# Abstand der Streckenteile untereinander: nie zu nah, und kein Absturz dazwischen
	for i in range(0, n, 8):
		var k := i + 160
		while k < n:
			var d := p[i].distance_to(p[k])
			if d > 130.0:
				k += maxi(8, int(d - 130.0))   # näher kommen kann die Strecke so schnell nicht
				continue
			var near := 40.0 if k - i < 330 else 85.0
			if k < hill_end:
				near = 43.0 if k - i < 330 else 64.0   # Kehren, wie bei Passstraße und Talfahrt
			if d < near:
				return "zu nah"
			if absf(hs[i] - hs[k]) > d * (0.42 if g.slope else 0.12):
				return "Absturz"
			k += 8
	# Gesperrte Straßenenden und Auslauf hinter dem Ziel
	var j := int(tr.st[g.junction])
	if not _ray_free(p, p[j], tr.f[j], STUB, j, 65.0):
		return "Abzweig"
	if g.merge >= 0:
		var m := int(tr.st[g.merge + 1])
		if not _ray_free(p, p[m], -tr.f[m], STUB, m, 65.0):
			return "Einmündung"
	return "" if _ray_free(p, p[n - 1], tr.f[n - 1], run_out, n - 1, 65.0) else "Auslauf"


static func _ray_free(p: PackedVector2Array, from: Vector2, dir: Vector2, length: float, at: int, room: float) -> bool:
	for s in range(0, int(length) + 1, 10):
		var q := from + dir * s
		for i in range(0, p.size(), 6):
			if absi(i - at) > 130 and p[i].distance_to(q) < room:
				return false
	return true


## Abstand eines Orts neben der Strecke zum nächsten anderen Teil der Straße samt Straßenenden
static func _room(tr: Dictionary, q: Vector2) -> float:
	var best := INF
	var p: PackedVector2Array = tr.p
	for i in range(0, p.size(), 4):
		best = minf(best, p[i].distance_to(q))
	for e: Vector2 in tr.extra:
		best = minf(best, e.distance_to(q))
	return best


static func _beside(tr: Dictionary, at: float, lat: float) -> Vector2:
	var i := clampi(int(at), 0, tr.p.size() - 1)
	var f: Vector2 = tr.f[i]
	return tr.p[i] + Vector2(-f.y, f.x) * lat


# --- Ausstatten ---------------------------------------------------------------------

static func _dress(r: RandomNumberGenerator, g: _Layout, tr: Dictionary) -> Dictionary:
	var p: PackedVector2Array = tr.p
	var total := float(p.size() - 1)
	var st: Array = tr.st
	var last := g.segs.size() - 1
	# Punkte auf den gesperrten Straßen und im Auslauf, die frei bleiben müssen
	var extra: Array[Vector2] = []
	for s in range(0, 91, 6):
		extra.append(p[int(st[g.junction])] + tr.f[int(st[g.junction])] * s)
		if g.merge >= 0:
			extra.append(p[int(st[g.merge + 1])] - tr.f[int(st[g.merge + 1])] * s)
		if s < 45:
			extra.append(p[-1] + tr.f[-1] * s)
	tr["extra"] = extra

	var def := {"length_km": "%.1f" % (total / 1000.0), "terrain": "open", "junction": g.junction,
		"layout": g.segs, "birch": snappedf(r.randf_range(0.0, 0.4), 0.05), "meadows": [], "fences": [],
		"spectators": [], "hay": [], "houses": [], "props": [], "peaks": []}
	if g.merge >= 0:
		def["merge"] = g.merge
	var lake := _find_lake(r, g, tr) if not g.slope and r.randf() < 0.6 else {}
	if not lake.is_empty():
		def["lake"] = lake
		def.meadows.append([maxf(0.0, lake.at - 80.0), lake.at + 80.0])
	if g.ford >= 0:
		var at := float(st[g.ford]) + 40.0
		if _stream_free(tr, at) and (lake.is_empty() or _beside(tr, lake.at, lake.lat).distance_to(p[int(at)]) > float(lake.rx) + 110.0):
			def["stream"] = {"at": at}
	if g.slope:
		_dress_hill(g, tr, def)

	# Zuschauer an Sprüngen, Kehren und am ersten Bogen; Ballen außen an engen Kurven
	def.spectators.append([1, float(g.segs[1][0]) * 0.5, 22.0, _outside(g, 1)])
	for k in g.jumps:
		def.spectators.append([k, 0.0, 26.0, 0])
	for k in g.hairpins + g.turns:
		def.spectators.append([k, float(g.segs[k][0]) * 0.5, 20.0 if k in g.turns else 28.0, _outside(g, k)])
	for k in g.hairpins + g.sharp:
		if r.randf() < 0.6 or k in g.hairpins:
			def.hay.append([k, float(g.segs[k][0]) * 0.5, 14.0, float(_outside(g, k))])
	def["cones"] = g.hairpins[0] if not g.hairpins.is_empty() else (g.sharp[0] if not g.sharp.is_empty() else g.junction + 2)

	# Startdorf, Zieldorf, einzelne Hütten
	var kinds := ["house", "house", "barn", "house"]
	for side: float in [1.0, -1.0]:
		var d := r.randf_range(30.0, 42.0)
		while d < float(g.segs[0][0]) - 5.0:
			_house(def, tr, d, side, r.randf_range(21.0, 25.0), kinds[r.randi_range(0, 3)])
			d += r.randf_range(30.0, 40.0)
	if r.randf() < 0.6:
		_house(def, tr, r.randf_range(50.0, 90.0), 1.0 if r.randf() < 0.5 else -1.0, 47.0, "church")
	var fin: float = st[last]
	for side: float in [1.0, -1.0]:
		var d := fin + r.randf_range(35.0, 60.0)
		while d < total - 28.0:
			_house(def, tr, d, side, r.randf_range(23.0, 27.0), kinds[r.randi_range(0, 3)])
			d += r.randf_range(32.0, 50.0)
	def.meadows.append([maxf(0.0, fin - 150.0), total])
	for k in range(g.junction + 1, last):
		var e: Array = g.segs[k]
		if e[1] != 0.0 or float(e[0]) < 55.0 or e[2] == "snow" or k in g.jumps or k == g.ford:
			continue
		var side := 1.0 if r.randf() < 0.5 else -1.0
		var at := float(st[k]) + float(e[0]) * 0.5
		var roll := r.randf()
		if roll < 0.45:
			if _room(tr, _beside(tr, at, side * 7.5)) > 7.0:
				def.props.append([at, side, 7.5, "logs"])
		elif roll < 0.6:
			if _room(tr, _beside(tr, at, side * 13.0)) > 12.0:
				def.props.append([at, side, 13.0, "stand"])
		elif roll < 0.8:
			_house(def, tr, at, side, 17.0, "hut")
	# Gipfel in Blickrichtung an ein paar Stellen
	for k in 4:
		def.peaks.append([total * (k + r.randf_range(0.0, 0.6)) / 4.0, r.randf_range(-16.0, 16.0), r.randf_range(1280.0, 1500.0), r.randf_range(480.0, 620.0)])
	# Stellplatz im Hauptmenü: Mitte der längsten Schottergeraden
	var best := 0.0
	for k in range(g.junction + 1, last):
		if g.segs[k][1] == 0.0 and g.segs[k][2] == "gravel" and float(g.segs[k][0]) > best and not k in g.jumps:
			best = g.segs[k][0]
			def["menu_dist"] = float(st[k]) + best * 0.5
	if not def.has("menu_dist"):
		def["menu_dist"] = fin + 60.0
	var ends := ENDS_HILL if g.slope else (ENDS_LAKE if not lake.is_empty() else ENDS_FOREST)
	def["title"] = NAMES[r.randi_range(0, NAMES.size() - 1)] + ends[r.randi_range(0, ends.size() - 1)]
	return def


## Außenseite einer Kurve: +1 rechts, -1 links
static func _outside(g: _Layout, k: int) -> int:
	return 1 if float(g.segs[k][1]) > 0.0 else -1


static func _house(def: Dictionary, tr: Dictionary, d: float, side: float, lat: float, kind: String) -> void:
	var q := _beside(tr, d, side * lat)
	if _room(tr, q) < minf(lat - 1.0, 30.0):
		return
	if def.has("lake") and _beside(tr, def.lake.at, def.lake.lat).distance_to(q) < float(def.lake.rx) + 15.0:
		return
	if def.has("stream") and tr.p[int(def.stream.at)].distance_to(q) < 90.0:
		return
	for e: Array in def.houses:
		if _beside(tr, e[0], e[1] * e[2]).distance_to(q) < 20.0:
			return
	def.houses.append([d, side, lat, kind])


## Der Bach läuft 70 m weit nach beiden Seiten; dort darf kein anderer Straßenteil liegen.
static func _stream_free(tr: Dictionary, at: float) -> bool:
	var p: PackedVector2Array = tr.p
	var c := p[int(at)]
	var f: Vector2 = tr.f[int(at)]
	var others: Array[Vector2] = []
	others.assign(tr.extra)
	for i in range(0, p.size(), 6):
		if absf(i - at) > 60.0:
			others.append(p[i])
	for q in others:
		var rel := q - c
		if absf(rel.dot(f)) < 35.0 and absf(rel.dot(Vector2(-f.y, f.x))) < 90.0:
			return false
	return true


## Sucht einen Platz neben der Strecke, an dem ein See keine Straße berührt.
static func _find_lake(r: RandomNumberGenerator, g: _Layout, tr: Dictionary) -> Dictionary:
	var p: PackedVector2Array = tr.p
	for t in 24:
		var rx := r.randf_range(85.0, 160.0)
		var ry := rx * r.randf_range(0.5, 0.65)
		var lat := (ry + r.randf_range(32.0, 40.0)) * (1.0 if r.randf() < 0.5 else -1.0)
		var at := r.randf_range(250.0, p.size() - 350.0)
		var f: Vector2 = tr.f[int(at)]
		var side := Vector2(-f.y, f.x)
		var c := _beside(tr, at, lat)
		var edge := (absf(lat) - 9.0) / ry
		var ok := true
		var low := INF
		var high := -INF
		for i in range(0, p.size(), 4):
			var rel := p[i] - c
			var e := Vector2(rel.dot(f) / rx, rel.dot(side) / ry).length()
			if e < edge * 0.99:
				ok = false
				break
			if e < edge * 1.5:
				low = minf(low, tr.h[i])
				high = maxf(high, tr.h[i])
		for q: Vector2 in tr.extra:
			var rel := q - c
			if Vector2(rel.dot(f) / rx, rel.dot(side) / ry).length() < edge * 1.05:
				ok = false
		if ok and high - low < 4.0:
			return {"at": snappedf(at, 1.0), "lat": snappedf(lat, 1.0), "rx": snappedf(rx, 1.0), "ry": snappedf(ry, 1.0),
				"level": snappedf(low - 2.3, 0.1)}
	return {}


## Leitplanken immer auf der Talseite, Böschung gegenüber.
static func _dress_hill(g: _Layout, tr: Dictionary, def: Dictionary) -> void:
	var rails := []
	var walls := []
	for k in g.ramps.size():
		var ramp := g.ramps[k]
		var next := g.turns[k] if k < g.turns.size() else -1
		var before := g.turns[k - 1] if k > 0 else -1
		var valley := 0.0
		if g.up:
			# Hinauf liegt das Tal dort, wohin die nächste Kehre nicht dreht
			valley = signf(g.segs[next][1]) if next >= 0 else -signf(g.segs[before][1])
			rails.append([ramp, 10.0, (next + 1) if next >= 0 else ramp + 1, 0.0, valley])
		else:
			valley = -signf(g.segs[next][1]) if next >= 0 else signf(g.segs[before][1])
			if before >= 0:
				rails.append([before, 10.0, ramp + 1, 0.0, valley])
			else:
				rails.append([ramp, 20.0, ramp + 1, 0.0, valley])
		walls.append([ramp, 0.0, ramp + 1, 0.0, -valley])
	var from: float = tr.st[g.ramps[0]]
	var to: float = tr.st[g.top] + float(g.segs[g.top][0])
	def.merge({"slope": true, "start_height": g.start_height, "rails": rails, "walls": walls, "valleys": [],
		"bare": [from, to], "tree_line": 100.0, "masts_to": from - 20.0})
	# Täler außerhalb der Kehren, wenn dort sonst nichts liegt
	for k in g.turns:
		var at := float(tr.st[k]) + float(g.segs[k][0]) * 0.5
		var q := _beside(tr, at, -signf(-g.segs[k][1]) * 250.0)
		if _room(tr, q) > 190.0 and def.valleys.size() < 2:
			def.valleys.append([at, signf(g.segs[k][1]) * 250.0, 300.0, 45.0 if g.up else 60.0])

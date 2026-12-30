extends "res://scripts/track/coast_props.gd"
## Kulissen des Gebirges, je Zone (alps.gd): Tunnel, Viadukt, Staumauer, Klamm, Steinbruch, Alm, Bergdorf.
## Ort wie an der Küste: x = quer (+ = zum Tal, - = zum Berg).

const AlpsLife := preload("res://scripts/track/alps_life.gd")
const STONE := Color(0.50, 0.49, 0.47)
const CONCRETE := Color(0.60, 0.61, 0.60)
const TIMBER := Color(0.40, 0.25, 0.15)
const YELLOW := Color(0.92, 0.66, 0.10)
const SNOW := Color(0.92, 0.95, 1.0)
const TUBE := 5.9                    ## halbe Breite im Tunnel
const PORTAL := 14.0                 ## so weit hinter dem Anfang der Zone beginnt die Röhre

var white := false


func build() -> void:
	white = coast.white
	night = tb.condition in ["nacht", "nebel"]
	_b = Batch.new(tb)
	life = AlpsLife.new()
	life.name = "AlpsLife"
	life.track = tb
	life.bird = Color(0.13, 0.12, 0.13)
	coast.life = life
	tb._gen.add_child(life)
	var cable := false
	for z: Array in coast.zones:
		var a := maxf(float(z[0]), 14.0)
		var b := minf(float(z[1]), tb.finish_dist + 20.0)
		if b - a < 30.0:
			continue
		match z[2]:
			"dorf": _hamlet(a, b)
			"alm": _pasture(a, b)
			"wald": _wood(a, b)
			"hang": _edge(a, b)
			"kehren": _bends(a, b)
			"klamm": _ravine(a, b)
			"tunnel": _tunnel(a, b)
			"bruecke": _viaduct(a, b)
			"see": _lakeside(a, b)
			"mauer": _dam(a, b)
			"bruch": _quarry(a, b)
		if not cable and z[2] in ["alm", "hang"] and b - a > 250.0 and a > 300.0:
			cable = _cable_car(lerpf(a, b, 0.5))
	for e: Array in tb.def.get("arches", []):
		tb._gate(e[0], e[1], false)
	_b.flush()


# --- Hilfen -------------------------------------------------------------------

## Viereck im Raum der Strecke, Vorderseite zeigt nach look
func _quad(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, look: Vector3, c: Color) -> void:
	var pts := [p0, p1, p2, p3]
	if (p2 - p0).cross(p1 - p0).dot(look) < 0.0:
		pts = [p3, p2, p1, p0]
	var t := Transform3D(Basis(), p0)
	_b._face(_b._bucket(t, false), Transform3D(), pts, c)


## Punkt neben der Straße, y über der Fahrbahn
func _p(d: float, lat: float, y: float) -> Vector3:
	return tb._point_at(d) + tb._right_at(tb._index_at(d)) * lat * _s + Vector3.UP * y


## Höhe des Geländes samt fernen Bergen
func _ground(p: Vector3) -> float:
	return tb._land._height(p.x, p.z, tb.nearest_any(p.x, p.z))


func _roof(c: Color) -> Color:
	return SNOW if white else c


## Durchgehende feste Brüstung von a bis b
func _parapet(a: float, b: float, lat: float, high: float, thick: float, c: Color) -> void:
	var d := a
	while d < b - 0.5:
		var e := minf(d + 4.0, b)
		var p0 := _p(d, lat, 0.0)
		var p1 := _p(e, lat, 0.0)
		var t := Transform3D(Basis.looking_at(p1 - p0, Vector3.UP), (p0 + p1) * 0.5)
		var l := p0.distance_to(p1)
		_b.box(t, Vector3(0, high * 0.5 - 0.3, 0), Vector3(thick, high + 0.6, l + 0.05), c)
		_b.box(t, Vector3(0, high + 0.07, 0), Vector3(thick + 0.16, 0.14, l + 0.05), SNOW if white else c.lightened(0.18))
		_solid(t, Vector3(0, high * 0.5, 0), Vector3(thick, high + 1.2, l + 0.3), "Fence")
		d = e


func _boulder(t: Transform3D, s: float) -> void:
	var c := Color(0.45, 0.44, 0.43).darkened(rng.randf() * 0.18)
	_b.tube(t, Vector3(0, s * 0.25, 0), s * 0.95, s * 0.62, s * 0.9, c, 6, false, Vector3(rng.randf_range(-14, 14), rng.randf() * 90.0, rng.randf_range(-14, 14)))
	_b.tube(t, Vector3(0, s * 0.72, 0), s * 0.62, s * 0.25, s * 0.35, SNOW if white else c.lightened(0.10), 6, false, Vector3(0, rng.randf() * 90.0, 0))


## Bauernhaus: gemauertes Erdgeschoss, oben Holz mit Balkon, flaches weites Dach
func _chalet(t: Transform3D, w: float, l: float, high: bool, lit: bool) -> void:
	var wood := TIMBER.lightened(rng.randf() * 0.14)
	var pane := LAMP if lit else Color(0.22, 0.30, 0.40)
	var top := 5.4 if high else 2.9
	_b.box(t, Vector3(0, 0.9, 0), Vector3(w, 4.0, l), Color(0.93, 0.91, 0.86) if high else wood)
	if high:
		_b.box(t, Vector3(0, 4.15, 0), Vector3(w + 0.3, 2.5, l + 0.3), wood)
	_b.prism(t, Vector3(0, top + w * 0.16, 0), Vector3(w + 2.6, w * 0.32, l + 2.2), _roof(Color(0.33, 0.25, 0.21)))
	_b.box(t, Vector3(w * 0.2, top + w * 0.36, l * 0.22), Vector3(0.8, 1.3, 0.8), STONE)
	for s: float in [-1.0, 1.0]:
		var fx := s * (w * 0.5 + 0.05)
		_b.box(t, Vector3(fx, 1.05, 0), Vector3(0.12, 2.1, 1.1), TIMBER)
		for z: float in [-l * 0.3, l * 0.3]:
			_b.box(t, Vector3(fx, 1.7, z), Vector3(0.12, 1.0, 1.1), pane, lit)
			for q: float in [-0.75, 0.75]:
				_b.box(t, Vector3(fx + s * 0.03, 1.7, z + q), Vector3(0.1, 1.15, 0.34), Color(0.20, 0.42, 0.25))
			if high:
				_b.box(t, Vector3(fx + s * 0.16, 4.3, z), Vector3(0.1, 1.0, 1.0), pane, lit)
		if high:
			_b.box(t, Vector3(fx + s * 0.6, 3.1, 0), Vector3(1.2, 0.14, l), TIMBER)
			_b.box(t, Vector3(fx + s * 1.16, 3.6, 0), Vector3(0.1, 0.9, l), wood.lightened(0.08))
			if not white:
				for q in int(l / 1.5):
					_b.box(t, Vector3(fx + s * 1.26, 4.0, -l * 0.5 + 0.9 + q * 1.5), Vector3(0.3, 0.34, 1.0), [RED, Color(0.95, 0.45, 0.6), WHITE][q % 3])
	_solid(t, Vector3(0, top * 0.5, 0), Vector3(w + 0.4, top + 1.0, l + 0.4), "Building")


func _cow(t: Transform3D) -> void:
	var c: Color = _pick([Color(0.55, 0.33, 0.19), Color(0.88, 0.85, 0.80), Color(0.30, 0.22, 0.18)])
	_b.box(t, Vector3(0, 1.05, 0), Vector3(0.75, 0.8, 1.7), c)
	_b.box(t, Vector3(0.1, 1.2, 0.3), Vector3(0.6, 0.55, 0.5), WHITE)
	var graze := rng.randf() < 0.55
	_b.box(t, Vector3(0, 0.55 if graze else 1.5, -1.1), Vector3(0.42, 0.45, 0.6), c)
	_b.box(t, Vector3(0, 0.45 if graze else 1.4, -1.42), Vector3(0.34, 0.26, 0.1), Color(0.85, 0.66, 0.60))
	for x: float in [-0.25, 0.25]:
		for z: float in [-0.65, 0.65]:
			_b.box(t, Vector3(x, 0.32, z), Vector3(0.17, 0.75, 0.17), c.darkened(0.2))


func _plank_fence(a: float, b: float, lat: float) -> void:
	var d := a
	var prev := Vector3.INF
	while d < b:
		var t := _at(d, lat)
		if not _free(t, Vector2(0.1, 0.1), 0.8) or rng.randf() < 0.05:
			prev = Vector3.INF
			d += 5.0
			continue
		_b.box(t, Vector3(0, 0.45, 0), Vector3(0.16, 1.3, 0.16), TIMBER)
		if prev != Vector3.INF:
			var m := Transform3D(Basis.looking_at(t.origin - prev, Vector3.UP), (t.origin + prev) * 0.5)
			for y: float in [0.45, 0.9]:
				_b.box(m, Vector3(0, y, 0), Vector3(0.07, 0.14, t.origin.distance_to(prev)), Color(0.52, 0.40, 0.28))
		prev = t.origin
		d += 5.0


## Gelbes Warndreieck am rechten Rand
func _warn(d: float) -> void:
	var t := _at(d, 6.0 * _s)
	if not _free(t, Vector2(0.2, 0.2), 0.6):
		return
	# Schild schaut dem Fahrer entgegen
	t.basis = tb.transform_at(d).basis
	_b.box(t, Vector3(0, 0.8, 0), Vector3(0.12, 2.0, 0.12), CONCRETE)
	_b.prism(t, Vector3(0, 2.2, 0.06), Vector3(1.5, 1.35, 0.08), RED)
	_b.prism(t, Vector3(0, 2.16, 0.11), Vector3(1.05, 0.95, 0.06), WHITE)
	for q: Vector2 in [Vector2(0.12, 2.12), Vector2(-0.12, 1.96), Vector2(0.18, 1.88)]:
		_b.box(t, Vector3(q.x, q.y, 0.16), Vector3(0.14, 0.14, 0.04), DARK)
	_keep(t)


## Steinschlag: Brocken am Fahrbahnrand, immer an denselben Stellen und nur auf einer Seite. Die Mitte bleibt frei.
func _rockfall(a: float, b: float) -> void:
	var d := a + rng.randf_range(60.0, 110.0)
	while d < b - 40.0:
		var i := tb._index_at(d)
		if absf(tb.curvature[i]) < 0.012 and absf(tb.curvature[tb._index_at(d - 25.0)]) < 0.022:
			_warn(d - 48.0)
			for k in 4:
				var lat := -rng.randf_range(2.9, 3.3) if k == 0 else -rng.randf_range(3.9, 7.0)
				var t := _at(d + rng.randf_range(-3.0, 3.0) * float(k > 0), lat, k > 0)
				var s := rng.randf_range(0.55, 0.7) if k == 0 else rng.randf_range(0.3, 0.9)
				_boulder(t, s)
				if s > 0.5:
					_solid(t, Vector3(0, s * 0.4, 0), Vector3(s * 1.5, s * 1.3, s * 1.5), "Rocks")
			d += rng.randf_range(150.0, 240.0)
		else:
			d += 12.0


# --- Zonen --------------------------------------------------------------------

func _hamlet(a: float, b: float) -> void:
	var d := a + 8.0
	var k := rng.randi_range(0, 3)
	while d < b - 8.0:
		for side: float in [-1.0, 1.0]:
			var l := rng.randf_range(9.0, 12.0)
			var t := _at(d + rng.randf_range(-2.0, 2.0) + side * 4.0, side * rng.randf_range(12.5, 14.5))
			if (k + int(side > 0.0)) % 4 != 3 and _free(t, Vector2(5.6, l * 0.5 + 1.0), 1.2):
				_chalet(t, 8.4, l, (k + int(side > 0.0)) % 3 != 2, night or k % 4 == 0)
			elif _free(t, Vector2(1.6, 1.6), 1.6):   # Brunnen
				_b.box(t, Vector3(0, 0.35, 0), Vector3(1.6, 0.9, 3.0), STONE)
				_b.box(t, Vector3(0, 0.82, 0), Vector3(1.2, 0.08, 2.6), Color(0.25, 0.50, 0.58))
				_b.box(t, Vector3(0, 1.1, 1.3), Vector3(0.4, 1.8, 0.4), STONE.darkened(0.2))
				_solid(t, Vector3(0, 0.6, 0), Vector3(1.6, 1.4, 3.0), "Crates")
		var lamp := _at(d + 8.0, 6.6 if k % 2 else -6.6)
		if _free(lamp, Vector2(0.2, 0.2), 0.8) and k % 2 == 0 or night:
			_lamp(lamp if k % 2 else lamp.rotated_local(Vector3.UP, PI), tb.condition in ["nacht", "nebel", "regen"])
		k += 1
		d += rng.randf_range(16.0, 20.0)


func _pasture(a: float, b: float) -> void:
	var d := a + 20.0
	while d < b - 40.0:
		var l := rng.randf_range(50.0, 110.0)
		_plank_fence(d, minf(d + l, b - 10.0), -7.6 if rng.randf() < 0.5 else 7.6)
		d += l + rng.randf_range(20.0, 70.0)
	d = a + 30.0
	while d < b - 20.0 and not white:   # Kühe, nie näher als 12 m
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var lat := side * rng.randf_range(14.0, 30.0)
		for k in rng.randi_range(2, 5):
			var t := _at(d + rng.randf_range(-9, 9), lat + rng.randf_range(-5, 5))
			if _free(t, Vector2(1, 1), 6.0):
				_cow(t.rotated_local(Vector3.UP, rng.randf() * TAU))
				_keep(t)
		d += rng.randf_range(45.0, 90.0)
	d = a + rng.randf_range(60.0, 110.0)
	while d < b - 40.0:   # Almhütten
		var t := _at(d, (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(18.0, 26.0))
		if _free(t, Vector2(5.5, 6.5), 5.0):
			_chalet(t, 7.4, 9.0, rng.randf() < 0.4, night)
		d += rng.randf_range(130.0, 220.0)
	if not white:   # Blumen
		for k in int((b - a) / 2.2):
			var t := _at(rng.randf_range(a, b), (1.0 if k % 2 else -1.0) * rng.randf_range(6.0, 22.0))
			if _free(t, Vector2.ZERO, 0.6):
				_b.box(t, Vector3(0, 0.24, 0), Vector3(0.2, 0.2, 0.2), [YELLOW, WHITE, Color(0.35, 0.35, 0.85), Color(0.9, 0.4, 0.6)][k % 4])


func _wood(a: float, b: float) -> void:
	var d := a + rng.randf_range(30.0, 70.0)
	while d < b - 20.0:   # Holzstapel
		var t := _at(d, 7.8 if rng.randf() < 0.5 else -7.8)
		if absf(tb.curvature[tb._index_at(d)]) < 0.01 and _free(t, Vector2(1.6, 3.2), 1.0):
			for row in 3:
				for k in 3 - row:
					_b.tube(t, Vector3((k - (2 - row) * 0.5) * 0.85, 0.4 + row * 0.74, 0), 0.42, 0.42, 6.0, Color(0.50, 0.35, 0.22).lightened(rng.randf() * 0.12), 7, false, Vector3(90, 0, 0))
			_solid(t, Vector3(0, 1.0, 0), Vector3(2.7, 2.4, 6.0), "Logs")
		d += rng.randf_range(90.0, 180.0)


## Am Abgrund: Bildstock, Brocken, Dohlen im Aufwind
func _edge(a: float, b: float) -> void:
	_rockfall(a, b)
	var d := a + rng.randf_range(40.0, 90.0)
	while d < b - 20.0:
		var t := _at(d, 7.2)
		if _free(t, Vector2(0.4, 0.4), 1.2):
			_shrine(t)
		d += rng.randf_range(220.0, 340.0)
	life.add_gulls((a + b) * 0.5, 22.0, 4.0, 7)


func _shrine(t: Transform3D) -> void:
	_b.box(t, Vector3(0, 0.6, 0), Vector3(0.6, 1.8, 0.6), Color(0.92, 0.90, 0.86))
	_b.box(t, Vector3(0, 1.9, 0), Vector3(0.9, 1.0, 0.9), Color(0.92, 0.90, 0.86))
	_b.box(t, Vector3(-0.42, 1.9, 0), Vector3(0.1, 0.65, 0.5), LAMP, true)
	_b.prism(t, Vector3(0, 2.75, 0), Vector3(1.4, 0.75, 1.3), _roof(Color(0.45, 0.20, 0.15)))
	_solid(t, Vector3(0, 1.0, 0), Vector3(0.9, 2.4, 0.9), "Fence")


func _bends(a: float, b: float) -> void:
	life.add_gulls((a + b) * 0.5, 10.0, 16.0, 5)
	var d := a + 60.0
	while d < b:
		var t := _at(d, (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(9.0, 12.0))
		if _free(t, Vector2(1, 1), 2.5):
			_boulder(t, rng.randf_range(0.8, 1.6))
			_solid(t, Vector3(0, 0.5, 0), Vector3(1.8, 1.8, 1.8), "Rocks")
		d += rng.randf_range(35.0, 80.0)


func _ravine(a: float, b: float) -> void:
	_rockfall(a, b)
	var d := a + rng.randf_range(35.0, 60.0)
	var k := 0
	while d < b - 25.0:   # Wasserfälle an der Wand, darunter ein Becken
		var side := -1.0 if k % 2 == 0 else 1.0
		if absf(tb.curvature[tb._index_at(d)]) < 0.02:
			var w := rng.randf_range(1.0, 1.9)
			var top := _wall_top(d, side)
			life.add_fall(top[0] - top[2] * w, top[0] + top[2] * w, top[1] + top[2] * w * 1.25, top[1] - top[2] * w * 1.25)
			var pool := _at(d, side * 8.3, false)
			_b.tube(pool, Vector3(0, 0.02, 0), 1.7, 1.7, 0.16, Color(0.40, 0.62, 0.66), 9)
			for q in 6:
				_boulder(pool.translated_local(Vector3(sin(q * 1.05) * 2.0, 0, cos(q * 1.05) * 2.2)), rng.randf_range(0.3, 0.5))
			_keep(pool)
		k += 1
		d += rng.randf_range(110.0, 190.0)
	d = a + 10.0
	while d < b - 6.0:   # Geröll am Fuß der Wand
		var t := _at(d, (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(8.6, 9.8))
		if _free(t, Vector2(0.8, 0.8), 1.4):
			_boulder(t, rng.randf_range(0.4, 1.3))
		d += rng.randf_range(4.0, 11.0)


## Wasserfall auf der Felswand: [oben, unten, Richtung längs]; liegt knapp vor dem Gelände
func _wall_top(d: float, side: float) -> Array:
	var i := tb._index_at(d)
	var f := Vector3(tb.forwards[i].x, 0, tb.forwards[i].z).normalized()
	var foot := _p(d, side * 9.0, 0.1)
	# steilste Linie, die überall vor dem Fels bleibt
	var steep := 0.0
	for q in 7:
		var lat := 10.0 + q
		var g := _p(d, side * lat, 0.0)
		steep = maxf(steep, (tb.terrain_height_at(g.x, g.z) - foot.y) / (lat - 9.0))
	var reach := 13.0 / maxf(steep, 1.0)
	return [_p(d, side * (9.0 + reach), 13.4), foot, f]


## Röhre aus Vierecken, die der Straße folgen; außen ein Deckel aus Fels, an den Enden Portale
func _tunnel(a: float, b: float) -> void:
	var from := a + PORTAL
	var to := b - PORTAL
	var ring := [Vector2(-TUBE, -0.4), Vector2(-TUBE, 1.3), Vector2(-TUBE, 3.7), Vector2(-3.7, 6.2), Vector2(3.7, 6.2), Vector2(TUBE, 3.7), Vector2(TUBE, 1.3), Vector2(TUBE, -0.4)]
	var cap := [Vector2(-17.0, 9.0), Vector2(-10.0, 12.6), Vector2(0.0, 14.2), Vector2(10.0, 12.6), Vector2(17.0, 9.0)]
	var inner := Color(0.42, 0.41, 0.40)
	var d := from
	var k := 0
	while d < to - 0.5:
		var e := minf(d + 4.0, to)
		var mid := _p((d + e) * 0.5, 0.0, 3.0)
		for q in ring.size() - 1:
			var u: Vector2 = ring[q]
			var v: Vector2 = ring[q + 1]
			var c := Color(0.72, 0.71, 0.67) if q in [0, 6] else inner.darkened(0.06 * float(k % 2))
			var p0 := _p(d, u.x, u.y)
			_quad(p0, _p(d, v.x, v.y), _p(e, v.x, v.y), _p(e, u.x, u.y), mid - p0, c)
		for q in cap.size() - 1:
			var u: Vector2 = cap[q]
			var v: Vector2 = cap[q + 1]
			_quad(_p(d, u.x, u.y), _p(d, v.x, v.y), _p(e, v.x, v.y), _p(e, u.x, u.y), Vector3.UP, SNOW if white else coast.ROCK.lightened(0.04 * float((k + q) % 3)))
		for side: float in [-1.0, 1.0]:
			var p0 := _p(d, side * (TUBE + 0.5), 0.0)
			var p1 := _p(e, side * (TUBE + 0.5), 0.0)
			_solid(Transform3D(Basis.looking_at(p1 - p0, Vector3.UP), (p0 + p1) * 0.5), Vector3(0, 2.0, 0), Vector3(1.0, 6.0, p0.distance_to(p1) + 0.4), "Tunnel")
		if k % 3 == 1:   # Lampen unter der Decke
			var t := _at((d + e) * 0.5, 0.0, false)
			for x: float in [-3.0, 3.0]:
				_b.box(t, Vector3(x, 6.0, 0), Vector3(0.5, 0.16, 2.2), Color(1.0, 0.86, 0.55), true)
			if k % 6 == 1:
				_light(t * Vector3(0, 5.2, 0), Color(1.0, 0.80, 0.50), 3.2, 19.0)
		if k % 4 == 2:
			for side: float in [-1.0, 1.0]:   # Pfeile zum Ausgang, zugleich Leitlinie
				_b.box(_at(d, side * (TUBE - 0.05), false), Vector3(0, 1.0, 0), Vector3(0.08, 0.28, 0.7), YELLOW, true)
		d = e
		k += 1
	for q: Array in [[from, -1.0], [to, 1.0]]:
		_portal(q[0], q[1])


func _portal(d: float, out: float) -> void:
	var t := tb.transform_at(d)   # -z = Fahrtrichtung
	var c := Color(0.55, 0.53, 0.49)
	for side: float in [-1.0, 1.0]:
		_b.box(t, Vector3(side * 11.5, 5.5, 0), Vector3(11.4, 18.0, 1.4), c)
		_b.box(t, Vector3(side * (TUBE + 0.35), 2.0, out * -0.85), Vector3(0.7, 5.0, 0.5), c.lightened(0.18))
		_b.box(t, Vector3(side * 4.85, 5.35, 0), Vector3(3.2, 1.3, 1.3), c, false, Vector3(0, 0, side * -49.0))
		_solid(t, Vector3(side * (TUBE + 3.0), 3.0, 0), Vector3(6.0, 8.0, 1.4), "Tunnel")
		_b.box(t, Vector3(side * 6.6, 1.2, out * -0.95), Vector3(0.6, 1.8, 0.3), YELLOW)
		_b.box(t, Vector3(side * 6.6, 1.2, out * -1.0), Vector3(0.62, 0.5, 0.3), DARK)
	_b.box(t, Vector3(0, 10.4, 0), Vector3(13.0, 8.2, 1.4), c)
	_b.box(t, Vector3(0, 14.7, 0), Vector3(24.0, 0.7, 2.0), SNOW if white else c.lightened(0.15))
	_b.box(t, Vector3(0, 7.0, out * -0.85), Vector3(1.2, 1.6, 0.5), c.lightened(0.22))
	_b.box(t, Vector3(0, 8.8, out * -0.8), Vector3(6.4, 1.3, 0.2), Color(0.12, 0.30, 0.52))
	_b.box(t, Vector3(0, 8.8, out * -0.92), Vector3(5.6, 0.14, 0.1), WHITE)


## Steinviadukt über die Schlucht, unten ein Bach
func _viaduct(a: float, b: float) -> void:
	var c := Color(0.58, 0.54, 0.47)
	for side: float in [-1.0, 1.0]:
		_parapet(a - 3.0, b + 3.0, side * 5.5, 0.95, 0.5, c)
	var d := a - 2.0
	while d < b + 1.5:   # Platte unter der Fahrbahn, fest: auch neben der Straße trägt sie
		var p0 := _p(d, 0.0, 0.0)
		var p1 := _p(d + 4.0, 0.0, 0.0)
		var t := Transform3D(Basis.looking_at(p1 - p0, Vector3.UP), (p0 + p1) * 0.5)
		_b.box(t, Vector3(0, -0.68, 0), Vector3(11.6, 1.1, 4.1), c.darkened(0.1))
		_solid(t, Vector3(0, -0.68, 0), Vector3(11.6, 1.1, 4.4), "Bridge")
		d += 4.0
	var n := maxi(3, roundi((b - a) / 19.0))
	var span := (b - a) / n
	for k in n + 1:
		var t := _at(a + k * span, 0.0, false)
		if k > 0 and k < n:
			_b.box(t, Vector3(0, -coast.GORGE * 0.5 - 2.0, 0), Vector3(8.4, coast.GORGE + 2.0, 3.0), c)
			_b.box(t, Vector3(0, -coast.GORGE * 0.75 - 2.0, 0), Vector3(10.0, coast.GORGE * 0.5, 4.2), c.darkened(0.08))
		if k == n:
			break
		for q in 8:   # Bogen aus acht Stücken
			var f0 := q / 8.0
			var f1 := (q + 1) / 8.0
			var d0 := a + (k + f0) * span
			var d1 := a + (k + f1) * span
			var y0 := -10.5 + 8.4 * sqrt(maxf(1.0 - pow(f0 * 2.0 - 1.0, 2.0), 0.0))
			var y1 := -10.5 + 8.4 * sqrt(maxf(1.0 - pow(f1 * 2.0 - 1.0, 2.0), 0.0))
			for side: float in [-1.0, 1.0]:
				var out := tb._right_at(tb._index_at(d0)) * side * _s
				_quad(_p(d0, side * 4.2, -1.0), _p(d1, side * 4.2, -1.0), _p(d1, side * 4.2, y1), _p(d0, side * 4.2, y0), out, c)
			_quad(_p(d0, -4.2, y0), _p(d1, -4.2, y1), _p(d1, 4.2, y1), _p(d0, 4.2, y0), Vector3.DOWN, c.darkened(0.25))
	var mid := _at((a + b) * 0.5, 0.0, false)
	for k in 26:   # Wildbach quer unter der Brücke
		var lat := -125.0 + k * 10.0
		_b.box(mid, Vector3(lat, -coast.GORGE + 0.35, sin(k * 0.9) * 2.5), Vector3(10.6, 0.5, 9.0 + (k * 7) % 4), Color(0.36, 0.60, 0.63).lightened(0.03 * float(k % 3)))
		if k % 2 == 0:
			_boulder(mid.translated_local(Vector3(lat, -coast.GORGE + 0.3, sin(k * 0.9) * 2.5 + (5.0 if k % 4 else -5.0))), rng.randf_range(1.0, 2.4))
	life.add_gulls((a + b) * 0.5, 20.0, 5.0, 6)


## Stausee auf der Bergseite: Steg, Boote, Holzgeländer
func _lakeside(a: float, b: float) -> void:
	_plank_fence(a + 24.0, b - 12.0, -6.6)
	var d := a + rng.randf_range(60.0, 100.0)
	while d < b - 40.0:
		var t := _float(_at(d, -16.0))
		if coast.is_wet(Vector2(t.origin.x, t.origin.z)):
			_b.box(t, Vector3(1.0, 0.55, 0), Vector3(13.0, 0.16, 1.8), WOOD)
			for q in 5:
				_b.box(t, Vector3(-5.0 + q * 2.6, -0.4, 0.8), Vector3(0.2, 2.4, 0.2), TIMBER)
			var boat := t.translated_local(Vector3(-2.5, 0, 2.6))
			_b.box(boat, Vector3(0, 0.25, 0), Vector3(3.6, 0.6, 1.4), _pick(DOORS))
			_b.box(boat, Vector3(0, 0.5, 0), Vector3(3.0, 0.16, 1.0), WOOD)
		d += rng.randf_range(170.0, 280.0)
	life.add_gulls((a + b) * 0.5, -45.0, 14.0, 6)


## Staumauer: Krone mit Brüstung, talseits die Betonwand mit Pfeilern und Überlauf, seeseits zwei Türme
func _dam(a: float, b: float) -> void:
	var from := a - 6.0
	var to := b + 6.0
	for side: float in [-1.0, 1.0]:
		_parapet(from, to, side * 5.7, 0.95, 0.45, CONCRETE)
	var low: float = coast.bottom + 1.0
	var d := from
	var k := 0
	while d < to:
		var e := minf(d + 6.0, to)
		var out := tb._right_at(tb._index_at(d)) * _s
		var h0 := tb._point_at(d).y - low
		var h1 := tb._point_at(e).y - low
		# leicht geneigt, unten breiter
		_quad(_p(d, 6.0, 0.02), _p(e, 6.0, 0.02), _p(e, 9.2, 0.02), _p(d, 9.2, 0.02), Vector3.UP, CONCRETE.darkened(0.08))
		for q in 4:
			var f0 := q / 4.0
			var f1 := (q + 1) / 4.0
			_quad(_p(d, 9.2 + 9.0 * f0 * f0, -h0 * f0), _p(e, 9.2 + 9.0 * f0 * f0, -h1 * f0), _p(e, 9.2 + 9.0 * f1 * f1, -h1 * f1), _p(d, 9.2 + 9.0 * f1 * f1, -h0 * f1),
				out + Vector3.UP * 0.2, CONCRETE.darkened(0.05 * float((k + q) % 2) + 0.05 * q))
		_quad(_p(d, -6.0, 0.02), _p(e, -6.0, 0.02), _p(e, -9.0, 0.02), _p(d, -9.0, 0.02), Vector3.UP, CONCRETE.darkened(0.08))
		_quad(_p(d, -9.0, 0.02), _p(e, -9.0, 0.02), _p(e, -9.3, -8.0), _p(d, -9.3, -8.0), -out, CONCRETE.darkened(0.12))
		if k % 4 == 2:
			var t := _at(d, 9.0, false)
			_b.box(t, Vector3(0.3, -3.0, 0), Vector3(1.2, 6.0, 1.4), CONCRETE.lightened(0.10))
		if k % 5 == 1:
			_lamp(_at(d, -6.5, false).rotated_local(Vector3.UP, PI), tb.condition != "sommer" and tb.condition != "wind")
		d = e
		k += 1
	for f: float in [0.33, 0.67]:   # Entnahmetürme im See
		var t := _at(lerpf(a, b, f), -13.0, false)
		_b.tube(t, Vector3(0, -2.0, 0), 3.0, 3.0, 12.0, CONCRETE.lightened(0.05), 9)
		_b.tube(t, Vector3(0, 5.0, 0), 3.5, 3.5, 2.0, Color(0.25, 0.30, 0.36), 9)
		_b.tube(t, Vector3(0, 7.0, 0), 3.9, 0.0, 2.2, _roof(Color(0.45, 0.20, 0.15)), 9)
		_b.box(t, Vector3(3.6, 0.1, 0), Vector3(3.2, 0.3, 1.8), CONCRETE)
		for q in 6:
			_b.box(t, Vector3(sin(q * 1.05) * 3.45, 5.0, cos(q * 1.05) * 3.45), Vector3(0.5, 0.9, 0.5), LAMP, true)
	var at := (a + b) * 0.5
	var high := tb._point_at(at).y - low
	for x: float in [-14.0, 0.0, 14.0]:   # Überlauf
		var i := tb._index_at(at + x)
		var f := Vector3(tb.forwards[i].x, 0, tb.forwards[i].z).normalized()
		var prev := _p(at + x, 9.5, -1.5)
		for q in range(1, 5):
			var g := q / 4.0
			var next := _p(at + x, 9.7 + 9.0 * g * g, -high * g)
			life.add_fall(prev - f * 2.4, prev + f * 2.4, next + f * 2.6, next - f * 2.6)
			prev = next
	# Krafthaus am Fuß
	var foot := _at(at + 45.0, 46.0, false)
	foot.origin.y = low
	_house(foot, 14.0, 8.0, 26.0, CONCRETE.lightened(0.15), DARK, _roof(Color(0.30, 0.33, 0.38)), true)


func _quarry(a: float, b: float) -> void:
	_rockfall(a, b)
	var d := a + 26.0
	var k := rng.randi_range(0, 4)
	while d < b - 16.0:
		var side := 1.0 if k % 2 else -1.0
		var t := _at(d, side * rng.randf_range(12.0, 13.5))
		match k % 5:
			0, 3:
				if _free(t, Vector2(3.2, 3.2), 1.5):   # Schotterhaufen
					var r := rng.randf_range(2.6, 3.6)
					var c: Color = _pick([Color(0.60, 0.58, 0.54), Color(0.50, 0.49, 0.48), Color(0.66, 0.58, 0.46)])
					_b.tube(t, Vector3(0, r * 0.38, 0), r, 0.25, r * 0.86, SNOW if white else c, 9)
					_solid(t, Vector3(0, r * 0.25, 0), Vector3(r * 1.2, r * 0.8, r * 1.2), "Rocks")
			1:
				if _free(t, Vector2(2.2, 4.0), 1.5):
					_digger(t.rotated_local(Vector3.UP, rng.randf_range(-0.5, 0.5)))
			2:
				if _free(t, Vector2(2.0, 4.2), 1.5):
					_truck(t.rotated_local(Vector3.UP, rng.randf_range(-0.3, 0.3)))
			4:
				if _free(t, Vector2(2.0, 7.0), 1.5):
					_belt(t)
		k += 1
		d += rng.randf_range(24.0, 38.0)
	d = a + 12.0
	while d < b - 6.0:
		var t := _at(d, (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(8.6, 11.0))
		if _free(t, Vector2(0.6, 0.6), 1.6) and tb._no_neighbor(t.origin, 4.0):
			_boulder(t, rng.randf_range(0.4, 1.1))
		d += rng.randf_range(6.0, 15.0)


func _digger(t: Transform3D) -> void:
	for x: float in [-1.2, 1.2]:
		_b.box(t, Vector3(x, 0.45, 0), Vector3(0.7, 0.9, 4.2), DARK)
	_b.box(t, Vector3(0, 1.7, 0.4), Vector3(2.8, 1.5, 3.2), YELLOW)
	_b.box(t, Vector3(-0.8, 2.8, -0.5), Vector3(1.1, 1.5, 1.5), Color(0.20, 0.27, 0.34))
	_b.box(t, Vector3(-0.8, 3.6, -0.5), Vector3(1.3, 0.14, 1.7), YELLOW)
	_b.box(t, Vector3(0.6, 3.5, -2.6), Vector3(0.45, 0.6, 4.4), YELLOW, false, Vector3(38, 0, 0))
	_b.box(t, Vector3(0.6, 3.2, -5.2), Vector3(0.38, 0.5, 3.6), YELLOW.darkened(0.1), false, Vector3(-62, 0, 0))
	_b.box(t, Vector3(0.6, 1.4, -5.8), Vector3(1.3, 1.0, 1.0), DARK)
	_solid(t, Vector3(0, 1.4, 0), Vector3(3.0, 3.0, 4.2), "Crates")


func _truck(t: Transform3D) -> void:
	for z: float in [-2.2, 1.0, 2.4]:
		for x: float in [-1.25, 1.25]:
			_b.tube(t, Vector3(x, 0.75, z), 0.75, 0.75, 0.6, DARK, 9, false, Vector3(0, 0, 90))
	_b.box(t, Vector3(0, 1.3, 0.2), Vector3(2.0, 0.5, 6.6), Color(0.25, 0.26, 0.28))
	_b.box(t, Vector3(0, 2.3, -2.4), Vector3(2.5, 1.9, 1.8), _pick([YELLOW, RED, Color(0.18, 0.36, 0.58)]))
	_b.box(t, Vector3(0, 2.7, -3.33), Vector3(2.1, 0.8, 0.08), Color(0.20, 0.27, 0.34))
	_b.box(t, Vector3(0, 2.4, 1.2), Vector3(2.7, 1.5, 4.4), YELLOW.darkened(0.12))
	_b.tube(t, Vector3(0, 3.4, 1.2), 1.3, 0.4, 0.8, STONE, 8)
	_solid(t, Vector3(0, 1.8, 0), Vector3(2.8, 3.4, 7.0), "Crates")


## Förderband mit Schüttkegel
func _belt(t: Transform3D) -> void:
	_b.box(t, Vector3(0, 3.0, 0), Vector3(1.2, 0.4, 12.0), Color(0.25, 0.26, 0.28), false, Vector3(24, 0, 0))
	for x: float in [-0.65, 0.65]:
		_b.box(t, Vector3(x, 3.2, 0), Vector3(0.12, 0.5, 12.0), YELLOW, false, Vector3(24, 0, 0))
		_b.box(t, Vector3(x, 1.4, -1.2), Vector3(0.2, 4.2, 0.2), DARK)
		_b.box(t, Vector3(x, 2.2, -4.0), Vector3(0.2, 5.4, 0.2), DARK)
	_b.tube(t, Vector3(0, 1.1, -6.0), 2.4, 0.3, 2.4, STONE, 9)
	_solid(t, Vector3(0, 1.4, -1.5), Vector3(2.4, 3.2, 9.0), "Crates")


## Seilbahn quer über die Strecke; false, wenn die Stützen keinen Platz haben
func _cable_car(d: float) -> bool:
	var pts := PackedVector3Array()
	for lat: float in [-190.0, -95.0, -26.0, 30.0, 120.0]:
		var p := _p(d, lat, 0.0)
		var q := tb.nearest_any(p.x, p.z)
		if absf(float(q.dist) - absf(lat)) > 25.0 or float(q.dist) < 14.0:
			return false
		p.y = _ground(p)
		pts.append(p)
	for i in pts.size():
		var foot := pts[i]
		var tall := 17.0 if i in [2, 3] else 13.0
		var top := maxf(foot.y + tall, tb._point_at(d).y + 17.0) if i in [2, 3] else foot.y + tall
		var t := Transform3D(Basis.looking_at(pts[-1] * Vector3(1, 0, 1) - pts[0] * Vector3(1, 0, 1), Vector3.UP), foot)
		var h := top - foot.y
		_b.box(t, Vector3(0, h * 0.5 - 1.0, 0), Vector3(1.0, h + 2.0, 1.0), Color(0.52, 0.55, 0.58))
		_b.box(t, Vector3(0, h, 0), Vector3(6.4, 0.5, 0.7), Color(0.52, 0.55, 0.58))
		if i in [0, 4]:
			_chalet(t, 9.0, 12.0, true, night)
		else:
			_solid(t, Vector3(0, 2.0, 0), Vector3(1.0, 6.0, 1.0), "Mast")
		pts[i].y = top
	var across := (pts[-1] - pts[0]).cross(Vector3.UP).normalized() * 2.9
	for side: float in [-1.0, 1.0]:
		var line := PackedVector3Array()
		for i in pts.size() - 1:
			for q in 6:   # Seil hängt leicht durch
				var f := q / 6.0
				line.append(pts[i].lerp(pts[i + 1], f) + across * side + Vector3.DOWN * 5.0 * f * (1.0 - f))
		line.append(pts[-1] + across * side)
		for i in line.size() - 1:
			var m := Transform3D(Basis.looking_at(line[i + 1] - line[i], Vector3.UP), (line[i] + line[i + 1]) * 0.5)
			_b.box(m, Vector3.ZERO, Vector3(0.1, 0.1, line[i].distance_to(line[i + 1])), DARK)
		(life as AlpsLife).add_cabin(line, 60.0 if side > 0.0 else 210.0, RED if side > 0.0 else YELLOW)
	return true

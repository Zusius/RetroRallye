extends "res://scripts/track/alps_props.gd"
## Kulissen des Nordens, je Zone (north.gd): See, Taiga, Dorf, Gletscher mit Eishöhle, Schneewände, Lavafeld.
## Ort wie im Gebirge: x = quer zur Straße, y über der Fahrbahn.

const NorthLife := preload("res://scripts/track/north_life.gd")
const ICE := [Color(0.55, 0.80, 0.92), Color(0.42, 0.70, 0.87), Color(0.70, 0.88, 0.96), Color(0.34, 0.62, 0.82)]
const PLANK := Color(0.32, 0.20, 0.12)
const FALU := Color(0.62, 0.13, 0.10)            ## Schwedenrot
const HOUSES := [FALU, FALU, Color(0.80, 0.56, 0.16), Color(0.20, 0.36, 0.50), FALU, Color(0.86, 0.86, 0.82)]
const COATS := [Color(0.80, 0.15, 0.10), Color(0.95, 0.70, 0.10), Color(0.15, 0.40, 0.70), Color(0.30, 0.60, 0.30)]
const WALL := 6.5                    ## so weit neben der Mitte beginnen die Schneewände

var dark := false


func build() -> void:
	white = true
	dark = tb.condition == "polar"
	night = dark or tb.condition in ["abend", "wehen"]
	_b = Batch.new(tb)
	life = NorthLife.new()
	life.name = "NorthLife"
	life.track = tb
	life.bird = Color(0.13, 0.12, 0.13)
	coast.life = life
	tb._gen.add_child(life)
	if dark:
		life.add_aurora()
	var volcano := false
	for z: Array in coast.zones:
		var a := maxf(float(z[0]), 14.0)
		var b := minf(float(z[1]), tb.finish_dist + 20.0)
		if b - a < 20.0 or tb.passed_twice(a + 1.0):
			continue
		if tb.lap > 0.0 and a < tb.lap:
			b = minf(b, tb.lap)
		match z[2]:
			"eis": _ice(a, b)
			"taiga": _taiga(a, b)
			"fjell": _fell(a, b)
			"norddorf": _village(a, b)
			"gletscher": _glacier(a, b)
			"eistor": _cave(a, b)
			"wehe": _snow_walls(a, b)
			"lava":
				_lava(a, b)
				if not volcano:
					volcano = _volcano((a + b) * 0.5)
	_b.flush()


# --- Kleinteile ---------------------------------------------------------------

func _poles(a: float, b: float, step: float, lat := 5.6) -> void:
	var d := a
	while d < b:
		for side: float in [-1.0, 1.0]:
			var t := _at(d, side * lat)
			if _free(t, Vector2(0.1, 0.1), 0.5):
				_b.box(t, Vector3(0, 1.1, 0), Vector3(0.13, 2.4, 0.13), Color(0.85, 0.16, 0.10))
				_b.box(t, Vector3(0, 1.9, 0), Vector3(0.15, 0.35, 0.15), WHITE)
		d += step


func _person(t: Transform3D) -> void:
	var c: Color = _pick(COATS)
	_b.box(t, Vector3(0, 0.45, 0), Vector3(0.4, 0.9, 0.3), Color(0.15, 0.17, 0.25))
	_b.box(t, Vector3(0, 1.2, 0), Vector3(0.62, 0.75, 0.4), c)
	_b.box(t, Vector3(0, 1.75, 0), Vector3(0.36, 0.36, 0.36), Color(0.85, 0.65, 0.50))
	_b.box(t, Vector3(0, 1.98, 0), Vector3(0.40, 0.16, 0.40), c.darkened(0.3))


func _deer(t: Transform3D) -> void:
	var c := Color(0.52, 0.42, 0.34).lightened(rng.randf() * 0.12)
	var horn := Color(0.75, 0.66, 0.52)
	_b.box(t, Vector3(0, 1.25, 0), Vector3(0.6, 0.7, 1.6), c)
	_b.box(t, Vector3(0, 1.5, -0.95), Vector3(0.45, 0.7, 0.5), Color(0.88, 0.86, 0.82))
	_b.box(t, Vector3(0, 1.95, -1.2), Vector3(0.34, 0.36, 0.66), c)
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.6, 0.6]:
			_b.box(t, Vector3(s * 0.2, 0.45, z), Vector3(0.14, 0.95, 0.14), c.darkened(0.2))
		_b.box(t, Vector3(s * 0.3, 2.5, -1.0), Vector3(0.08, 0.9, 0.08), horn, false, Vector3(0, 0, -s * 25.0))
		_b.box(t, Vector3(s * 0.55, 2.75, -1.15), Vector3(0.08, 0.08, 0.6), horn)
		_b.box(t, Vector3(s * 0.62, 3.0, -0.8), Vector3(0.08, 0.6, 0.08), horn, false, Vector3(20, 0, -s * 10.0))


func _herd(d: float, lat: float, n: int) -> void:
	for k in n:
		var t := _at(d + rng.randf_range(-7, 7), lat + rng.randf_range(-3, 3))
		if _free(t, Vector2(1, 1), 5.0) and tb._no_neighbor(t.origin, 1.8):
			_deer(t.rotated_local(Vector3.UP, rng.randf() * TAU))
			_keep(t)


## Schneehaufen: flache helle Kuppe
func _drift(t: Transform3D, s: float) -> void:
	_b.tube(t, Vector3(0, s * 0.10, 0), s, s * 0.55, s * 0.28, Color(0.93, 0.95, 0.99), 8)


# --- Zonen --------------------------------------------------------------------

## Zugefrorener See: Stangen am Rand, Anglerhütten, Risse im Eis
func _ice(a: float, b: float) -> void:
	_poles(a, b, 14.0)
	var d := a + rng.randf_range(20.0, 40.0)
	while d < b - 20.0:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		for k in rng.randi_range(1, 3):
			var t := _at(d + k * 11.0, side * rng.randf_range(12.5, 30.0)).rotated_local(Vector3.UP, rng.randf_range(-0.6, 0.6) + (PI if side < 0.0 else 0.0))
			if _free(t, Vector2(2.6, 3.0), 4.5) and tb._no_neighbor(t.origin, 5.0):
				_hut(t)
				_angler(t.translated_local(Vector3(-4.2, 0, rng.randf_range(-2.0, 2.0))))
		d += rng.randf_range(70.0, 150.0)
	for k in int((b - a) / 9.0):   # Risse: helle und dunkle Streifen
		var p := _p(rng.randf_range(a, b), rng.randf_range(-70.0, 70.0), 0.0)
		var turn := rng.randf() * TAU
		var w := rng.randf_range(0.10, 0.28)
		for q in rng.randi_range(4, 9):
			var e := p + Vector3(cos(turn), 0, sin(turn)) * rng.randf_range(2.0, 5.0)
			var near := tb.nearest_any(e.x, e.z)
			if float(near.dist) > 5.4 and coast.icy_at(Vector2(e.x, e.z), near) > 0.8:
				var o := Vector3(-sin(turn), 0, cos(turn)) * w
				p.y = float(near.height) + 0.03
				e.y = p.y
				_quad(p - o, p + o, e + o * 0.8, e - o * 0.8, Vector3.UP, Color(0.90, 0.97, 1.0) if k % 3 else Color(0.20, 0.42, 0.58))
			p = e
			turn += rng.randf_range(-0.7, 0.7)
	for k in int((b - a) / 26.0):
		var t := _at(rng.randf_range(a, b), (1.0 if k % 2 else -1.0) * rng.randf_range(10.0, 80.0))
		if _free(t, Vector2(4, 4), 2.0):
			_drift(t, rng.randf_range(1.6, 4.0))


func _hut(t: Transform3D) -> void:
	var c: Color = _pick([Color(0.75, 0.14, 0.10), Color(0.92, 0.70, 0.12), Color(0.16, 0.38, 0.62), Color(0.20, 0.48, 0.30)])
	_b.box(t, Vector3(0, 1.3, 0), Vector3(2.8, 2.4, 3.6), c)
	_b.prism(t, Vector3(0, 3.0, 0), Vector3(3.4, 1.1, 4.2), SNOW)
	_b.box(t, Vector3(-1.43, 1.1, 0), Vector3(0.08, 1.9, 0.9), WHITE)
	_b.box(t, Vector3(-1.43, 1.6, 1.2), Vector3(0.08, 0.6, 0.6), LAMP, true)
	_b.box(t, Vector3(0.6, 3.7, 0.6), Vector3(0.25, 1.3, 0.25), DARK)
	for s: float in [-1.0, 1.0]:
		_b.box(t, Vector3(s * 1.1, 0.08, 0), Vector3(0.2, 0.2, 4.8), PLANK)
	_solid(t, Vector3(0, 1.5, 0), Vector3(3.0, 3.6, 3.8), "IceHut")
	life.add_steam(t * Vector3(0.6, 4.4, 0.6), Color(0.86, 0.88, 0.92), 0.28, 8.0, 6, Vector3(0.6, 1.0, 0.1), 170.0)
	if dark:
		_light(t * Vector3(-3.0, 1.8, 0.8), Color(1.0, 0.75, 0.42), 2.2, 11.0)


## Sitzt neben dem Loch im Eis
func _angler(t: Transform3D) -> void:
	if not _free(t, Vector2(1.2, 1.2), 2.5):
		return
	_b.tube(t, Vector3(0, 0.05, 0), 0.55, 0.55, 0.06, Color(0.05, 0.16, 0.26), 9)
	for k in 8:
		_b.box(t, Vector3(sin(k * 0.8) * 0.75, 0.10, cos(k * 0.8) * 0.75), Vector3(0.35, 0.22, 0.35), SNOW, false, Vector3(0, k * 40.0, 0))
	_person(t.translated_local(Vector3(1.2, 0, 0.3)))
	_b.box(t, Vector3(0.55, 0.9, 0.15), Vector3(1.4, 0.05, 0.05), PLANK, false, Vector3(0, 0, -25))
	_keep(t)


## Wald: Blockhütten mit Licht, Rentiere, Holzstapel
func _taiga(a: float, b: float) -> void:
	_wood(a, b)
	_poles(a, b, 24.0, 5.9)
	var d := a + rng.randf_range(40.0, 90.0)
	while d < b - 30.0:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var t := _at(d, side * rng.randf_range(17.0, 24.0)).rotated_local(Vector3.UP, rng.randf_range(-0.5, 0.5))
		if _free(t, Vector2(4.5, 5.0), 6.0) and tb._no_neighbor(t.origin, 7.0):
			_cabin(t)
		d += rng.randf_range(130.0, 230.0)
	d = a + rng.randf_range(60.0, 140.0)
	while d < b - 20.0:
		_herd(d, (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(12.0, 18.0), rng.randi_range(2, 5))
		d += rng.randf_range(160.0, 300.0)


func _cabin(t: Transform3D) -> void:
	_b.box(t, Vector3(0, 1.2, 0), Vector3(5.8, 4.0, 7.2), Color(0.25, 0.16, 0.10))
	for k in 6:
		var c := Color(0.32, 0.20, 0.12).lightened(rng.randf() * 0.06)
		for s: float in [-1.0, 1.0]:
			_b.tube(t, Vector3(s * 3.0, 0.4 + k * 0.5, 0), 0.28, 0.28, 8.0, c, 6, false, Vector3(90, 0, 0))
			_b.tube(t, Vector3(0, 0.4 + k * 0.5, s * 3.7), 0.28, 0.28, 6.6, c, 6, false, Vector3(0, 0, 90))
	_b.prism(t, Vector3(0, 4.3, 0), Vector3(8.0, 2.6, 9.0), SNOW)
	_b.box(t, Vector3(1.6, 5.2, 1.5), Vector3(0.8, 2.0, 0.8), STONE)
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.8, 1.6]:
			_b.box(t, Vector3(s * 3.32, 1.8, z), Vector3(0.12, 1.1, 1.3), LAMP if night else Color(0.22, 0.30, 0.40), night)
		if dark:
			_light(t * Vector3(s * 5.0, 2.0, 0), Color(1.0, 0.70, 0.36), 2.8, 13.0)
	life.add_steam(t * Vector3(1.6, 6.4, 1.5), Color(0.62, 0.66, 0.74) if dark else Color(0.80, 0.82, 0.86), 0.40, 12.0, 7, Vector3(0.4, 1.0, 0.1), 220.0)
	_solid(t, Vector3(0, 2.0, 0), Vector3(6.6, 5.0, 8.0), "Building")


## Offenes, hügeliges Land: Stangen, Rentiere, Steinmännchen
func _fell(a: float, b: float) -> void:
	_poles(a, b, 20.0, 5.8)
	var d := a + rng.randf_range(30.0, 80.0)
	while d < b - 20.0:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		if rng.randf() < 0.5:
			_herd(d, side * rng.randf_range(12.0, 20.0), rng.randi_range(3, 6))
		else:
			var t := _at(d, side * rng.randf_range(8.5, 12.0))
			if _free(t, Vector2(1, 1), 2.5):
				for k in 5:
					_b.box(t, Vector3(rng.randf_range(-0.1, 0.1), 0.25 + k * 0.42, 0), Vector3(1.2 - k * 0.2, 0.44, 1.1 - k * 0.18), Color(0.44, 0.44, 0.47).darkened(rng.randf() * 0.2), false, Vector3(0, k * 33.0, 0))
				_b.box(t, Vector3(0, 2.4, 0), Vector3(0.5, 0.16, 0.5), SNOW)
				_solid(t, Vector3(0, 1.0, 0), Vector3(1.2, 2.2, 1.2), "Rocks")
		d += rng.randf_range(70.0, 150.0)


## Dorf: bunte Holzhäuser, Lichterketten über der Straße, Leute
func _village(a: float, b: float) -> void:
	var d := a + 6.0
	var k := rng.randi_range(0, 5)
	while d < b - 6.0:
		for side: float in [-1.0, 1.0]:
			var l := rng.randf_range(8.0, 11.0)
			var t := _at(d + side * 4.0, side * rng.randf_range(12.8, 15.0))
			if _free(t, Vector2(5.0, l * 0.5 + 1.0), 1.6) and tb._no_neighbor(t.origin, 6.0):
				_lodge(t, l, k)
			k += 1
		d += rng.randf_range(16.5, 20.0)
	d = a + 14.0
	while d < b - 10.0:   # Lichterketten
		var i := tb._index_at(d)
		if absf(tb.curvature[i]) < 0.02:
			var p0 := _p(d, -8.4, 5.7)
			var p1 := _p(d, 8.4, 5.7)
			for q in 15:
				var f := q / 14.0
				_b.box(Transform3D(Basis(), p0.lerp(p1, f) - Vector3.UP * 1.3 * sin(PI * f)), Vector3.ZERO, Vector3.ONE * 0.26, [LAMP, Color(1.0, 0.35, 0.25), Color(0.4, 0.8, 1.0), Color(0.5, 1.0, 0.5)][(q + int(d)) % 4], true)
			for e: Vector3 in [p0, p1]:
				_b.box(Transform3D(Basis(), e), Vector3(0, -3.0, 0), Vector3(0.2, 6.2, 0.2), PLANK)
				_solid(Transform3D(Basis(), e), Vector3(0, -3.0, 0), Vector3(0.3, 6.0, 0.3), "Masts")
			if dark:
				_light(p0.lerp(p1, 0.5) - Vector3.UP * 0.6, Color(1.0, 0.78, 0.50), 2.4, 14.0)
		d += rng.randf_range(34.0, 46.0)
	for q in int((b - a) / 14.0):
		var t := _at(rng.randf_range(a, b), (1.0 if q % 2 else -1.0) * rng.randf_range(7.2, 8.4))
		if _free(t, Vector2(0.3, 0.3), 1.6) and tb._no_neighbor(t.origin, 0.9):
			_person(t)


func _lodge(t: Transform3D, l: float, k: int) -> void:
	var w := 8.0
	var h := 3.2 + (k % 3) * 1.1
	var c: Color = HOUSES[(k * 5) % 6]
	_b.box(t, Vector3(0, h * 0.5 - 0.5, 0), Vector3(w, h + 1.0, l), c)
	_b.prism(t, Vector3(0, h + 1.7, 0), Vector3(w + 1.4, 3.4, l + 1.2), SNOW)
	_b.box(t, Vector3(1.4, h + 3.0, l * 0.2), Vector3(0.9, 2.2, 0.9), Color(0.45, 0.28, 0.24))
	var pane: Color = LAMP if night or k % 3 == 0 else Color(0.22, 0.30, 0.40)
	for s: float in [-1.0, 1.0]:
		var fx := s * (w * 0.5 + 0.05)
		for z: float in [-l * 0.5, l * 0.5]:
			_b.box(t, Vector3(fx, h * 0.5, z), Vector3(0.25, h, 0.3), WHITE)
		_b.box(t, Vector3(fx, 1.0, 0), Vector3(0.14, 2.1, 1.1), WHITE)
		for z: float in [-l * 0.3, l * 0.3]:
			_b.box(t, Vector3(fx, 1.7, z), Vector3(0.12, 1.5, 1.6), WHITE)
			_b.box(t, Vector3(fx + s * 0.05, 1.7, z), Vector3(0.12, 1.1, 1.2), pane, night or k % 3 == 0)
	_drift(t.translated_local(Vector3(-5.2, 0, l * 0.55)), 2.0)
	if k % 3 == 0:
		life.add_steam(t * Vector3(1.4, h + 4.4, l * 0.2), Color(0.78, 0.74, 0.80), 0.40, 11.0, 7, Vector3(0.45, 1.0, 0.1), 220.0)
	_solid(t, Vector3(0, h * 0.5, 0), Vector3(w + 0.3, h + 2.0, l + 0.3), "Building")


## Gletscher: Eistürme auf den Wänden, Brocken am Fuß
func _glacier(a: float, b: float) -> void:
	_poles(a, b, 16.0, 5.7)
	for k in int((b - a) / 6.0):
		var t := _at(rng.randf_range(a, b), (1.0 if k % 2 else -1.0) * rng.randf_range(13.5, 38.0))
		if _free(t, Vector2(2, 2), 7.0) and tb._no_neighbor(t.origin, 3.0):
			_serac(t, rng.randf_range(2.5, 9.0), k)
	for k in int((b - a) / 7.0):
		var t := _at(rng.randf_range(a, b), (1.0 if k % 2 else -1.0) * rng.randf_range(7.6, 9.2))
		if _free(t, Vector2(0.6, 0.6), 1.6):
			_b.box(t.rotated_local(Vector3.UP, rng.randf() * 3.0), Vector3(0, 0.2, 0), Vector3.ONE * rng.randf_range(0.4, 1.1), _pick(ICE), false, Vector3(20, 30, 10))


func _serac(t: Transform3D, h: float, k: int) -> void:
	t = t.rotated_local(Vector3.UP, rng.randf() * TAU)
	_b.box(t, Vector3(0, h * 0.5 - 0.6, 0), Vector3(rng.randf_range(1.6, 4.0), h, rng.randf_range(1.6, 4.0)), ICE[k % 4], false, Vector3(rng.randf_range(-12, 12), 0, rng.randf_range(-12, 12)))
	_b.box(t, Vector3(0.6, h * 0.32 - 0.6, 1.2), Vector3(2.2, h * 0.6, 2.0), ICE[(k + 1) % 4], false, Vector3(rng.randf_range(-16, 16), 30, 8))


## Eishöhle: unregelmäßiger Bogen, der der Straße folgt, vorn mit Eiszapfen
func _cave(a: float, b: float) -> void:
	_poles(a - 20.0, a - 2.0, 16.0, 5.7)
	var ns := 12
	var nz := maxi(3, roundi((b - a) / 4.0))
	var step := (b - a) / nz
	var ring := func(iz: int, k: int, out: bool) -> Vector3:
		var turn := PI * k / ns
		var j := sin(k * 2.3 + iz * 1.7) * 0.5 + sin(k * 5.1 + iz * 0.9) * 0.35
		var rx := 7.5 + j + (5.5 if out else 0.0)
		var ry := 7.4 + j * 0.8 + (4.5 + sin(iz * 1.3) if out else 0.0)
		return _p(a + iz * step, -cos(turn) * rx, sin(turn) * ry - 0.6)
	for iz in nz + 1:
		var mid := _p(a + iz * step, 0.0, 2.0)
		for k in ns:
			var c: Color = ICE[(k * 3 + iz * 5) % 4]
			if iz < nz:
				var p0: Vector3 = ring.call(iz, k, false)
				_quad(p0, ring.call(iz, k + 1, false), ring.call(iz + 1, k + 1, false), ring.call(iz + 1, k, false), mid - p0, c.darkened(0.06 + 0.02 * float(mini(iz, nz - iz))))
				var o0: Vector3 = ring.call(iz, k, true)
				_quad(o0, ring.call(iz, k + 1, true), ring.call(iz + 1, k + 1, true), ring.call(iz + 1, k, true), o0 - mid, SNOW)
			if iz == 0 or iz == nz:   # Stirnseite
				var i := tb._index_at(a + iz * step)
				_quad(ring.call(iz, k, false), ring.call(iz, k + 1, false), ring.call(iz, k + 1, true), ring.call(iz, k, true), tb.forwards[i] * (-1.0 if iz == 0 else 1.0), c.lightened(0.15))
		if iz < nz:
			for side: float in [-1.0, 1.0]:
				var q0 := _p(a + iz * step, side * 8.0, 0.0)
				var q1 := _p(a + (iz + 1) * step, side * 8.0, 0.0)
				_solid(Transform3D(Basis.looking_at(q1 - q0, Vector3.UP), (q0 + q1) * 0.5), Vector3(0, 2.0, 0), Vector3(1.4, 6.0, q0.distance_to(q1) + 0.4), "IceWall")
	for end: Array in [[a - 0.3, 1.0], [b + 0.3, -1.0]]:
		for k in 22:
			var turn := rng.randf_range(0.5, 2.6)
			var h := rng.randf_range(0.6, 2.3)
			var p := _p(float(end[0]) + float(end[1]) * (k % 3) * 1.3, cos(turn) * 7.2, sin(turn) * 7.1 - 0.6 - h * 0.5)
			_b.tube(Transform3D(Basis(), p), Vector3.ZERO, 0.03, 0.22, h, Color(0.85, 0.95, 1.0), 5)
	var d := a + 8.0
	while d < b - 4.0:   # blaues Licht durchs Eis
		_light(_p(d, 0.0, 5.0), Color(0.45, 0.80, 1.0), 2.2 if not dark else 3.0, 16.0)
		d += 18.0


## Schneewände: von der Fräse senkrecht geschnitten, oben stecken lange Stangen
func _snow_walls(a: float, b: float) -> void:
	var high := func(q: float, s: float) -> float:
		return (3.9 + 0.9 * sin(q * 0.045 + s) + 0.4 * sin(q * 0.21)) * smoothstep(a - 1.0, a + 26.0, q) * (1.0 - smoothstep(b - 26.0, b + 1.0, q)) + 0.12
	var d := a
	while d < b - 0.5:
		var e := minf(d + 4.0, b)
		for s: float in [-1.0, 1.0]:
			var h0: float = high.call(d, s)
			var h1: float = high.call(e, s)
			for k in 6:
				var l0 := WALL + k * 0.11
				var l1 := WALL + (k + 1) * 0.11
				var p0 := _p(d, s * l0, h0 * k / 6.0 - 0.1)
				_quad(p0, _p(d, s * l1, h0 * (k + 1) / 6.0 - 0.1), _p(e, s * l1, h1 * (k + 1) / 6.0 - 0.1), _p(e, s * l0, h1 * k / 6.0 - 0.1),
					_p(d, 0.0, 1.0) - p0, Color(0.80, 0.87, 0.95).lerp(SNOW, fposmod(k * 0.37 + int(d / 4.0) * 0.11, 1.0)).darkened(0.05 * float(k % 2)))
			_quad(_p(d, s * (WALL + 0.66), h0 - 0.1), _p(d, s * 16.0, h0 * 0.8), _p(e, s * 16.0, h1 * 0.8), _p(e, s * (WALL + 0.66), h1 - 0.1), Vector3.UP, SNOW)
			_quad(_p(d, s * 16.0, h0 * 0.8), _p(d, s * 32.0, -1.2), _p(e, s * 32.0, -1.2), _p(e, s * 16.0, h1 * 0.8), Vector3.UP, Color(0.93, 0.95, 0.99))
			if minf(h0, h1) > 0.8:
				var q0 := _p(d, s * (WALL + 0.9), 0.0)
				var q1 := _p(e, s * (WALL + 0.9), 0.0)
				_solid(Transform3D(Basis.looking_at(q1 - q0, Vector3.UP), (q0 + q1) * 0.5), Vector3(0, h0 * 0.5, 0), Vector3(1.4, h0, q0.distance_to(q1) + 0.5), "SnowWall")
		d = e
	d = a + 12.0
	while d < b - 8.0:
		for s: float in [-1.0, 1.0]:
			var h: float = high.call(d, s)
			var t := Transform3D(Basis(), _p(d, s * 7.7, h - 0.4))
			_b.box(t, Vector3(0, 1.4, 0), Vector3(0.16, 3.6, 0.16), Color(0.92, 0.45, 0.08))
			_b.box(t, Vector3(0, 2.6, 0), Vector3(0.18, 0.4, 0.18), DARK)
		d += 24.0


## Lavafeld: Brocken, glimmende Spalten, heiße Quellen mit Dampf
func _lava(a: float, b: float) -> void:
	_poles(a, b, 20.0, 5.8)
	var d := a + rng.randf_range(25.0, 50.0)
	while d < b - 25.0:
		var r := rng.randf_range(4.5, 8.0)
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var t := _at(d, side * (r * 1.25 + rng.randf_range(8.5, 15.0)))
		if _free(t, Vector2(r * 1.25, r * 1.25), 3.0) and tb._no_neighbor(t.origin, r * 1.3):
			_spring(t, r)
		d += rng.randf_range(34.0, 70.0)
	for k in int((b - a) / 3.6):
		var t := _at(rng.randf_range(a, b), (1.0 if k % 2 else -1.0) * rng.randf_range(7.8, 60.0))
		var h := rng.randf_range(0.5, 2.8)
		if not _free(t, Vector2(h * 0.8, h * 0.8), 2.0) or not tb._no_neighbor(t.origin, 1.0 + h):
			continue
		t = t.rotated_local(Vector3.UP, rng.randf() * TAU)
		_b.tube(t, Vector3(0, h * 0.42, 0), h * 0.8, h * 0.35, h, Color(0.11, 0.11, 0.13).lightened(rng.randf() * 0.06), 6, false, Vector3(rng.randf_range(-15, 15), 0, rng.randf_range(-15, 15)))
		if k % 3 == 0:
			_b.tube(t, Vector3(0, h * 0.95, 0), h * 0.38, h * 0.20, h * 0.16, SNOW, 6)
		if float(tb.nearest_any(t.origin.x, t.origin.z).dist) < 22.0:
			_solid(t, Vector3(0, h * 0.4, 0), Vector3(h * 1.2, h * 1.1, h * 1.2), "Rocks")
	for k in int((b - a) / 16.0):
		var p := _p(rng.randf_range(a, b), (1.0 if k % 2 else -1.0) * rng.randf_range(9.0, 46.0), 0.0)
		var turn := rng.randf() * TAU
		var w := rng.randf_range(0.12, 0.34)
		for q in rng.randi_range(3, 7):
			var e := p + Vector3(cos(turn), 0, sin(turn)) * rng.randf_range(1.5, 3.5)
			var near := tb.nearest_any(e.x, e.z)
			if float(near.dist) > 6.6 and coast.black_at(Vector2(e.x, e.z), near) > 0.6:
				var mid := (p + e) * 0.5
				mid.y = tb._terrain_height(mid.x, mid.z, near) + 0.03
				_b.box(Transform3D(Basis(Vector3.UP, -turn), mid), Vector3.ZERO, Vector3(p.distance_to(e) + 0.1, 0.12, w), Color(1.0, 0.45, 0.10) if q % 2 else Color(1.0, 0.70, 0.20), true)
			p = e
			turn += rng.randf_range(-0.8, 0.8)


func _spring(t: Transform3D, r: float) -> void:
	_b.tube(t, Vector3(0, 0.0, 0), r * 1.22, r * 1.12, 0.5, Color(0.80, 0.74, 0.58), 13)
	_b.tube(t, Vector3(0, 0.10, 0), r * 1.08, r * 1.02, 0.4, Color(0.90, 0.62, 0.25), 13)
	_b.tube(t, Vector3(0, 0.15, 0), r, r, 0.4, Color(0.20, 0.74, 0.74), 13)
	_b.tube(t, Vector3(0, 0.17, 0), r * 0.55, r * 0.55, 0.4, Color(0.08, 0.46, 0.60), 11)
	for k in 2:
		life.add_steam(t * Vector3(rng.randf_range(-0.5, 0.5) * r, 0.5, rng.randf_range(-0.5, 0.5) * r), Color(0.90, 0.88, 0.92), 0.9, 13.0, 9, Vector3(0.45, 1.0, 0.15), 300.0)
	if dark:
		_light(t * Vector3(0, 1.4, 0), Color(0.30, 0.95, 0.90), 1.6, r * 2.2)
	_keep(t)


## Vulkan in der Ferne, dort, wo am meisten Platz zur Strecke ist
func _volcano(d: float) -> bool:
	var i := tb._index_at(d)
	var best := Vector3.ZERO
	var room := 0.0
	for k in 16:
		var turn := TAU * k / 16.0
		var c := tb._point_at(d) + Vector3(cos(turn), 0, sin(turn)) * 900.0
		var gap := INF
		for q in range(0, tb.points.size(), 40):
			gap = minf(gap, Vector2(tb.points[q].x - c.x, tb.points[q].z - c.z).length())
		# am liebsten vor dem Fahrer
		gap *= 0.7 + 0.3 * (0.5 + 0.5 * Vector3(cos(turn), 0, sin(turn)).dot(tb.forwards[i]))
		if gap > room:
			room = gap
			best = c
	if room < 440.0:
		return false
	best.y = tb._point_at(d).y - 12.0
	var t := Transform3D(Basis().scaled(Vector3.ONE * 1.5), best)
	_b.tube(t, Vector3(0, 85, 0), 300.0, 46.0, 190.0, Color(0.17, 0.15, 0.19), 14)
	_b.tube(t, Vector3(0, 151, 0), 106.0, 46.5, 60.0, Color(0.80, 0.78, 0.86), 14)
	_b.tube(t, Vector3(0, 180, 0), 43.0, 43.0, 4.0, Color(1.0, 0.50, 0.12), 14, true)
	for k in 6:
		var turn := k * 1.05 + 0.3
		for q in 10:
			var r := 47.0 + q * 14.5
			_b.box(t, Vector3(cos(turn + sin(q * 1.0) * 0.05) * r, 180.0 - q * 10.8, sin(turn + sin(q * 1.0) * 0.05) * r), Vector3(7, 9, 7), Color(1.0, 0.42, 0.08).lerp(Color(0.75, 0.16, 0.05), q / 10.0), true)
	life.add_steam(best + Vector3.UP * 283.0, Color(0.36, 0.30, 0.36), 44.0, 330.0, 14, Vector3(0.8, 1.0, 0.2), 0.0)
	return true

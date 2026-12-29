extends RefCounted
## Kulissen der Küste, je Zone (coast.gd): Hafen, Fischerdorf, Moor, Damm, Strand, Dünen, Klippe.
## Gebaut wird aus Klötzen (coast_batch.gd). Was man erreichen kann, ist fest. Eigener Zufall je Etappe.
## Ort: Rahmen auf der Strecke, x = quer (+ = zum Meer), -z = Fahrtrichtung.

const Batch := preload("res://scripts/track/coast_batch.gd")
const Life := preload("res://scripts/track/coast_life.gd")
const WHITE := Color(0.93, 0.93, 0.90)
const RED := Color(0.80, 0.14, 0.11)
const DARK := Color(0.14, 0.15, 0.17)
const WOOD := Color(0.52, 0.38, 0.24)
const LAMP := Color(1.0, 0.82, 0.45)
const PAINTS := [Color(0.75, 0.20, 0.15), Color(0.18, 0.36, 0.58), Color(0.85, 0.62, 0.15), Color(0.25, 0.45, 0.32), Color(0.55, 0.56, 0.58)]
const WALLS := [Color(0.95, 0.95, 0.92), Color(0.95, 0.88, 0.72), Color(0.80, 0.88, 0.93), Color(0.93, 0.76, 0.70)]
const DOORS := [Color(0.16, 0.36, 0.62), Color(0.78, 0.18, 0.14), Color(0.14, 0.45, 0.35), Color(0.90, 0.62, 0.14)]
const ROOFS := [Color(0.55, 0.23, 0.16), Color(0.30, 0.33, 0.38)]

var tb: TrackBuilder
var coast: RefCounted
var rng := RandomNumberGenerator.new()
var life: Life
var night := false
var _b: Batch
var _meshes: Dictionary
var _s := 1.0                        ## Seeseite


func _init(builder: TrackBuilder, c: RefCounted, meshes: Dictionary) -> void:
	tb = builder
	coast = c
	_meshes = meshes
	_s = coast.side
	rng.seed = int(tb.def.seed) + 4711
	night = tb.condition in ["nacht", "nebel"]


func build() -> void:
	_b = Batch.new(tb)
	life = Life.new()
	life.name = "CoastLife"
	life.track = tb
	coast.life = life
	tb._gen.add_child(life)
	for z: Array in coast.zones:
		var a := maxf(float(z[0]), 12.0)
		var b := minf(float(z[1]), tb.finish_dist + 30.0)
		if tb.passed_twice(a + 1.0) or b - a < 30.0:
			continue
		if tb.lap > 0.0 and a < tb.lap:
			b = minf(b, tb.lap)
		match z[2]:
			"hafen": _harbour(a, b, z.size() > 3)
			"dorf": _village(a, b)
			"platz": _yard(a, b)
			"moor": _moor(a, b)
			"damm": _dam(a, b)
			"strand": _beach(a, b)
			"duenen": _dunes(a, b)
			"klippe": _cliff(a, b)
	if tb.lap > 0.0:
		_fork()
	for l: Array in tb.def.get("lights", []):   # Leuchttürme: [Lauflänge, Abstand zum Meer hin, Insel?]
		_lighthouse(l[0], l[1], l[2])
	_b.flush()


# --- Hilfen -------------------------------------------------------------------

## Rahmen bei Lauflänge d, lat Meter zum Meer hin; ground = auf dem Gelände statt auf Straßenhöhe
func _at(d: float, lat: float, ground := true) -> Transform3D:
	var i := tb._index_at(d)
	var f := Vector3(tb.forwards[i].x, 0, tb.forwards[i].z).normalized()
	var p := tb._point_at(d) + tb._right_at(i) * lat * _s
	if ground:
		p.y = tb.terrain_height_at(p.x, p.z)
	# x zeigt immer zum Meer; links vom Fahrer ist der Rahmen deshalb umgedreht
	return Transform3D(Basis.looking_at(f * _s, Vector3.UP), p)


## Platz frei? Abstand zu jeder Fahrbahn, auch zu anderen Teilen der Strecke
func _free(t: Transform3D, half: Vector2, gap := 1.4) -> bool:
	for c: Vector2 in [Vector2.ZERO, Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 0)]:
		var p := t * Vector3(c.x * half.x, 0, c.y * half.y)
		var q := tb.nearest_any(p.x, p.z)
		if float(q.dist) < float(q.half_width) + tb.SHOULDER + gap:
			return false
	return true


func _solid(t: Transform3D, at: Vector3, size: Vector3, thing: String) -> void:
	var body := tb._static_body(thing, "")
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	cs.transform = t * Transform3D(Basis(), at)
	body.add_child(cs)
	tb._reserved.append(t * at)


func _keep(t: Transform3D) -> void:
	tb._reserved.append(t.origin)


func _light(p: Vector3, c: Color, energy: float, reach: float) -> void:
	var o := OmniLight3D.new()
	o.position = p
	o.light_color = c
	o.light_energy = energy
	o.omni_range = reach
	o.distance_fade_enabled = true
	o.distance_fade_begin = 90.0
	o.distance_fade_length = 40.0
	tb._gen.add_child(o)


func _pick(list: Array) -> Variant:
	return list[rng.randi_range(0, list.size() - 1)]


func _float(t: Transform3D) -> Transform3D:
	return Transform3D(t.basis, Vector3(t.origin.x, coast.level, t.origin.z))


# --- Einzelteile --------------------------------------------------------------

func _boat(t: Transform3D, c: Color, size := 1.0) -> void:
	var x := t.scaled_local(Vector3.ONE * size)
	_b.box(x, Vector3(0, 0.5, 0.6), Vector3(2.6, 1.5, 5.6), c)
	_b.prism(x, Vector3(0, 0.5, -3.2), Vector3(2.6, 2.0, 1.5), c, Vector3(-90, 0, 0))
	_b.box(x, Vector3(0, 1.28, 0.3), Vector3(2.7, 0.16, 6.2), WHITE)
	_b.box(x, Vector3(0, 1.36, 0.3), Vector3(2.2, 0.10, 5.6), WOOD)
	_b.box(x, Vector3(0, 2.3, 1.2), Vector3(1.7, 2.0, 2.0), WHITE)
	_b.box(x, Vector3(0, 2.6, 0.18), Vector3(1.4, 0.7, 0.08), LAMP if night else Color(0.15, 0.20, 0.30), night)
	_b.box(x, Vector3(0, 3.4, 1.2), Vector3(2.0, 0.16, 2.4), c)
	_b.box(x, Vector3(0, 4.2, -0.6), Vector3(0.14, 5.6, 0.14), WOOD)
	_b.box(x, Vector3(0, 5.2, 0.8), Vector3(0.1, 0.1, 3.0), WOOD, false, Vector3(22, 0, 0))


func _lamp(t: Transform3D, lit: bool) -> void:
	_b.box(t, Vector3(0, 2.8, 0), Vector3(0.18, 5.6, 0.18), DARK)
	_b.box(t, Vector3(-0.7, 5.6, 0), Vector3(1.6, 0.14, 0.14), DARK)
	_b.box(t, Vector3(-1.4, 5.4, 0), Vector3(0.6, 0.24, 0.4), LAMP if lit else WHITE, lit)
	if lit:
		_light(t * Vector3(-1.4, 4.9, 0), Color(1, 0.75, 0.4), 2.4, 15.0)
	_keep(t)


## Haus mit Tür und Fenstern zur Straße (Giebel quer dazu)
func _house(t: Transform3D, w: float, h: float, l: float, wall: Color, door: Color, roof: Color, lit: bool) -> void:
	_b.box(t, Vector3(0, h * 0.5 - 1.0, 0), Vector3(w, h + 2.0, l), wall)
	_b.prism(t, Vector3(0, h + w * 0.25, 0), Vector3(w + 0.9, w * 0.5, l + 0.7), roof)
	_b.box(t, Vector3(w * 0.22, h + w * 0.42, l * 0.2), Vector3(0.8, 1.9, 0.8), Color(0.55, 0.35, 0.28))
	var pane := LAMP if lit else Color(0.22, 0.30, 0.40)
	for s: float in [-1.0, 1.0]:
		var fx := s * (w * 0.5 + 0.04)
		_b.box(t, Vector3(fx, 1.05, 0), Vector3(0.12, 2.1, 1.1), door)
		for z: float in [-l * 0.3, l * 0.3]:
			for y: float in ([1.7, 4.3] if h > 5.0 else [1.7]):
				_b.box(t, Vector3(fx, y, z), Vector3(0.1, 1.2, 1.3), WHITE)
				_b.box(t, Vector3(fx + s * 0.04, y, z), Vector3(0.1, 0.95, 1.0), pane, lit)
				for q: float in [-0.85, 0.85]:
					_b.box(t, Vector3(fx + s * 0.02, y, z + q), Vector3(0.1, 1.2, 0.3), door)
	_solid(t, Vector3(0, h * 0.5, 0), Vector3(w, h + 1.0, l), "Building")


func _crates(t: Transform3D) -> void:
	for q in rng.randi_range(2, 5):
		_b.box(t, Vector3((q % 2) * 0.95 - 0.4, 0.45 + (q / 2) * 0.9, (q % 3) * 0.3), Vector3(0.85, 0.85, 0.85), Color(0.55, 0.40, 0.24).lightened(rng.randf() * 0.15))
	_solid(t, Vector3(0, 0.8, 0.2), Vector3(1.9, 1.7, 1.4), "Crates")


func _lighthouse(d: float, lat: float, island: bool) -> void:
	var t := _at(d, lat)
	if island or coast.is_wet(Vector2(t.origin.x, t.origin.z)):
		t = _float(t)
		var rock := Color(0.42, 0.40, 0.37)
		var top: float = maxf(tb._point_at(d).y * 0.8, 3.0)
		_b.tube(t, Vector3(0, top * 0.5 - 2.0, 0), 17.0, 12.0, top + 4.0, rock, 9)
		_b.tube(t, Vector3(0, top + 0.1, 0), 12.0, 11.4, 0.5, Color(0.38, 0.47, 0.25), 9)
		t.origin.y += top
	t = t.scaled_local(Vector3.ONE * 1.25)
	_b.tube(t, Vector3(0, -1.0, 0), 4.4, 4.2, 4.0, Color(0.48, 0.47, 0.46), 10)
	for k in 5:
		_b.tube(t, Vector3(0, 3.0 + k * 4.0, 0), 3.0 - k * 0.28, 3.0 - (k + 1) * 0.28, 4.0, RED if k % 2 else WHITE, 10)
	_b.tube(t, Vector3(0, 21.3, 0), 2.5, 2.5, 0.5, DARK, 10)
	_b.tube(t, Vector3(0, 22.8, 0), 1.3, 1.3, 2.6, Color(1.0, 0.93, 0.6), 8, true)
	_b.tube(t, Vector3(0, 24.9, 0), 2.0, 0.0, 1.8, RED, 8)
	for k in 8:
		_b.box(t, Vector3(sin(k * PI / 4.0) * 2.3, 22.2, cos(k * PI / 4.0) * 2.3), Vector3(0.12, 1.4, 0.12), DARK)
	_b.box(t, Vector3(5.5, 1.5, 0), Vector3(6, 4, 5), WHITE)
	_b.prism(t, Vector3(5.5, 4.7, 0), Vector3(7, 2.4, 6), RED)
	_solid(t, Vector3(0, 4.0, 0), Vector3(7, 10, 7), "Building")
	if tb.condition in ["nacht", "nebel", "regen"]:
		life.add_beam(t * Vector3(0, 22.8, 0))


# --- Zonen --------------------------------------------------------------------

## Weiche am Rundkurs: Erst ist die Zielgerade gesperrt, in der letzten Runde der Weg in die nächste
func _fork() -> void:
	var straight := tb.transform_at(tb.lap_end + 46.0)
	var turn := tb.transform_at(tb.lap_end - tb.lap * (tb.laps - 1) - tb.lap + 58.0 + 12.0)
	life.add_barrier(straight, tb.half_width_at(tb.lap_end + 46.0) + 1.0, -1.0, false)
	life.add_barrier(turn, tb.half_width_at(80.0) + 1.0, 1.0, true)


## Offener Platz im Hafen: Kisten, Lampen, Container in einer Ecke
func _yard(a: float, b: float) -> void:
	var lit := tb.condition != "sommer" and tb.condition != "wind"
	var d := a + 14.0
	var k := 0
	while d < minf(b, tb.finish_dist - 20.0):
		var t := _at(d, 8.4 if k % 2 else -8.4)
		if _free(t, Vector2(0.3, 0.3), 1.0):
			_lamp(t if k % 2 else t.rotated_local(Vector3.UP, PI), lit)
		var c := _at(d + 9.0, (-1.0 if k % 2 else 1.0) * rng.randf_range(11.0, 16.0))
		if rng.randf() < 0.6 and _free(c, Vector2(1.0, 0.8), 2.5):
			_crates(c)
		var boat := _at(d + 4.0, -20.0)
		if k % 3 == 1 and _free(boat, Vector2(3, 5), 4.0):   # Boote auf Böcken: die Werft
			_boat(boat.translated_local(Vector3.UP * 1.0), _pick(DOORS), 1.6)
			_solid(boat, Vector3(0, 1.5, 0), Vector3(4.4, 3.4, 9.4), "Boat")
		k += 1
		d += 26.0


func _harbour(a: float, b: float, inner := false) -> void:
	var lit := tb.condition != "sommer" and tb.condition != "wind"
	var d := a + 8.0
	var k := 0
	while d < b - 8.0:   # Lampen abwechselnd links und rechts
		var out := k % 2 == 0
		var t := _at(d, 7.9 if out else -7.7)
		if _free(t, Vector2(0.2, 0.2), 0.8):
			_lamp(t if out else t.rotated_local(Vector3.UP, PI), lit)
		k += 1
		d += 24.0
	d = a + 12.0
	k = 0
	while d < b - 12.0:   # Containerstapel auf der Landseite
		var t := _at(d, -13.0 - (k % 2) * 1.4)
		if _free(t, Vector2(1.4, 6.1), 1.8):
			var n := 1 + (k * 5 + rng.randi_range(0, 1)) % 3
			for y in n:
				var c: Color = _pick(PAINTS)
				var m := Vector3(0, 1.35 + y * 2.7, 0)
				_b.box(t, m, Vector3(2.6, 2.6, 12.0), c)
				for q in 11:
					_b.box(t, m + Vector3(1.32, 0, -5.4 + q * 1.08), Vector3(0.08, 2.3, 0.4), c.darkened(0.2))
				for q: float in [-0.65, 0.65]:
					for e: float in [-6.03, 6.03]:
						_b.box(t, m + Vector3(q, 0, e), Vector3(1.2, 2.4, 0.1), c.darkened(0.12))
			_solid(t, Vector3(0, n * 1.35, 0), Vector3(2.7, n * 2.7, 12.1), "Container")
		k += 1
		d += 13.4 if rng.randf() < 0.8 else 22.0
	d = a + 25.0
	k = 0
	while d < b - 20.0:   # Lagerhallen dahinter
		var t := _at(d, -32.0)
		if _free(t, Vector2(7, 12), 5.0):
			_house(t, 14.0, 8.0, 24.0, [Color(0.42, 0.24, 0.19), Color(0.48, 0.46, 0.42)][k % 2], Color(0.20, 0.25, 0.30), Color(0.25, 0.26, 0.29), lit)
		k += 1
		d += 34.0
	if inner:   # landeinwärts stehen auch auf der anderen Seite Container statt Kränen
		d = a + 6.0
		while d < b - 6.0:
			var t := _at(d, 12.0)
			if _free(t, Vector2(1.4, 6.1), 1.8):
				var c: Color = _pick(PAINTS)
				_b.box(t, Vector3(0, 1.35, 0), Vector3(2.6, 2.6, 12.0), c)
				for q in 11:
					_b.box(t, Vector3(-1.32, 1.35, -5.4 + q * 1.08), Vector3(0.08, 2.3, 0.4), c.darkened(0.2))
				_solid(t, Vector3(0, 1.35, 0), Vector3(2.7, 2.7, 12.1), "Container")
			d += 13.4
		return
	d = a + 40.0
	k = 0
	while d < b - 25.0:   # Kräne an der Kante, davor ein Schiff
		var t := _at(d, 9.6)
		if _free(t, Vector2(1.6, 2.6), 0.4):
			_crane(t, k)
		if k % 3 == 1:
			_ship(_float(_at(d + 20.0, 27.0)), lit)
		k += 1
		d += 46.0
	d = a + 6.0
	while d < b - 4.0:   # Poller, dazwischen Kisten
		var t := _at(d, 10.6)
		_b.tube(t, Vector3(0, 0.4, 0), 0.34, 0.28, 0.8, Color(0.12, 0.12, 0.14), 8)
		if rng.randf() < 0.20:
			var c := _at(d + 6.0, -8.0)
			if _free(c, Vector2(1.0, 0.8), 1.2):
				_crates(c)
		d += 13.0


func _crane(t: Transform3D, k: int) -> void:
	var y := Color(0.88, 0.60, 0.12)
	for sx: float in [-1.3, 1.3]:
		for sz: float in [-2.2, 2.2]:
			_b.box(t, Vector3(sx, 6, sz), Vector3(0.5, 13, 0.5), y)
	_b.box(t, Vector3(0, 12.6, 0), Vector3(4, 0.8, 5.4), y)
	_b.box(t, Vector3(0, 14.6, 0), Vector3(3, 3.4, 3.4), y)
	_b.box(t, Vector3(0, 14.8, 1.75), Vector3(2, 1.4, 0.1), LAMP, true)
	_b.box(t, Vector3(5, 20, 0), Vector3(17, 0.7, 0.7), y, false, Vector3(0, 0, 32))
	_b.box(t, Vector3(11.8, 17, 0), Vector3(0.08, 14, 0.08), DARK)
	_b.box(t, Vector3(11.8, 9.6, 0), Vector3(1.4, 1.2, 1.4), PAINTS[k % PAINTS.size()])
	_b.box(t, Vector3(12, 24.7, 0), Vector3(0.5, 0.5, 0.5), Color(1, 0.15, 0.1), true)
	_solid(t, Vector3(0, 2, 0), Vector3(3.1, 5, 4.9), "Crane")


func _ship(t: Transform3D, lit: bool) -> void:
	for q: Array in [[0, 2.5, 0, 9, 6, 70, Color(0.16, 0.18, 0.24)], [0, 0.4, 0, 9.1, 2.0, 70.2, Color(0.55, 0.14, 0.12)], [0, 8.5, 20, 7.5, 7, 12, WHITE],
			[0, 13, 21, 6, 2.4, 7, WHITE], [0, 16, 23, 2.4, 5, 2.4, RED]]:
		_b.box(t, Vector3(q[0], q[1], q[2]), Vector3(q[3], q[4], q[5]), q[6])
	for q in 5:
		_b.box(t, Vector3(-3 + q * 1.5, 13.4, 17.4), Vector3(1, 0.9, 0.1), LAMP if lit else Color(0.2, 0.28, 0.38), lit)
		_b.box(t, Vector3(-3.8, 8, 15 + q * 2.2), Vector3(0.1, 0.8, 0.8), LAMP if lit else Color(0.2, 0.28, 0.38), lit)
	for q in 8:
		_b.box(t, Vector3(-2 + (q % 2) * 4, 7, -28 + (q / 2) * 11), Vector3(3.6, 3.2, 10), PAINTS[(q * 3) % PAINTS.size()])


func _village(a: float, b: float) -> void:
	var d := a + 4.0
	var k := rng.randi_range(0, 3)
	while d < b - 6.0:
		var l := rng.randf_range(8.0, 11.0)
		var t := _at(d + l * 0.5, -10.8 - rng.randf() * 0.8)
		if _free(t, Vector2(4.1, l * 0.5), 1.0):
			_house(t, 8.0, [3.6, 6.2, 4.0][k % 3], l, WALLS[k % 4], DOORS[(k * 3) % 4], ROOFS[k % 2], night or k % 4 == 0)
		var sea := _at(d + l * 0.5, 11.2)
		if k % 5 < 2 and _free(sea, Vector2(4.1, l * 0.5), 1.0):
			_house(sea, 8.0, [6.0, 3.8, 5.8][k % 3], l - 1.0, WALLS[(k + 2) % 4], DOORS[(k * 3 + 1) % 4], ROOFS[(k + 1) % 2], night)
		elif k % 5 == 2 and _free(sea, Vector2(2.6, 3.8), 1.6):
			_boat(sea.rotated_local(Vector3.UP, 0.7), _pick(DOORS))
			_solid(sea, Vector3(0, 1.2, 0), Vector3(3.6, 2.6, 6.0), "Boat")
		elif k % 5 == 3:   # Fischernetze zum Trocknen
			var n := _at(d + l * 0.5, 8.6)
			if _free(n, Vector2(0.2, 2.2), 1.2):
				for q in 3:
					_b.box(n, Vector3(0, 1.2, q * 2.0 - 2.0), Vector3(0.12, 2.4, 0.12), WOOD)
				_b.box(n, Vector3(0, 1.4, 0), Vector3(0.04, 1.5, 4.0), Color(0.25, 0.42, 0.40))
				_keep(n)
		if k % 3 == 0:
			var c := _at(d, -6.1 if k % 2 else 6.3)
			_b.box(c, Vector3(0, 0.35, 0), Vector3(1.0, 0.6, 0.6), Color(0.52, 0.36, 0.22))
			_b.box(c, Vector3(0, 0.75, 0), Vector3(0.9, 0.3, 0.5), _pick([Color(0.8, 0.2, 0.2), Color(0.95, 0.75, 0.2)]))
		if k % 3 == 1:   # Wimpelkette
			var p0 := _at(d, -6.4, false).origin + Vector3.UP * 6.6
			var p1 := _at(d + 5.0, 6.8, false).origin + Vector3.UP * 6.2
			for q in 15:
				var f := q / 14.0
				var x := Transform3D(_at(d, 0, false).basis, p0.lerp(p1, f) - Vector3.UP * sin(f * PI))
				_b.prism(x, Vector3.ZERO, Vector3(0.42, 0.5, 0.04), DOORS[q % 4], Vector3(180, 0, 0))
		if k % 4 == 2:
			var w := _float(_at(d, rng.randf_range(38.0, 60.0)))
			if coast.is_wet(Vector2(w.origin.x, w.origin.z)):
				_boat(w.rotated_local(Vector3.UP, rng.randf() * TAU), _pick(DOORS), rng.randf_range(1.0, 1.7))
		if night and k % 3 == 2:
			_lamp(_at(d, -6.0).rotated_local(Vector3.UP, PI), true)
		d += l + 1.5
		k += 1
	life.add_gulls((a + b) * 0.5, 10.0, 11.0, 8)


func _moor(a: float, b: float) -> void:
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.13, 0.17, 0.17)
	water.roughness = 0.12
	water.metallic = 0.3
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.06
	disc.radial_segments = 9
	disc.rings = 0
	disc.material = water
	var ponds: Array[Transform3D] = []
	var reed: Array[Transform3D] = []
	var d := a + 6.0
	while d < b - 6.0:
		for side: float in [-1.0, 1.0]:
			var r := rng.randf_range(1.8, 5.8)
			var t := _at(d + rng.randf_range(-4, 4), side * rng.randf_range(8.5 + r, 36.0))
			if not _free(t, Vector2(r, r), 1.2):
				continue
			ponds.append(Transform3D(t.basis.scaled(Vector3(r, 1, r * rng.randf_range(0.6, 1.0))), t.origin + Vector3.UP * 0.05))
			for q in 9:
				var an := rng.randf() * TAU
				var p := t.origin + Vector3(cos(an) * r, 0, sin(an) * r)
				var s := rng.randf_range(0.8, 1.3)
				reed.append(Transform3D(Basis(Vector3.UP, an).scaled(Vector3(s, s * 2.2, s)), p))
		d += 7.0
	tb._multimesh("Ponds%d" % int(a), disc, ponds)
	tb._multimesh("Reed%d" % int(a), _meshes["tuft_dry"], reed)
	d = a + 4.0
	var k := 0
	while d < b - 4.0:   # Pfosten am Bohlenweg, jeder sechste mit Laterne
		var t := _at(d, 5.0 if k % 2 else -5.0)
		_b.box(t, Vector3(0, 0.5, 0), Vector3(0.2, 1.7, 0.2), Color(0.36, 0.28, 0.20), false, Vector3(rng.randf_range(-7, 7), 0, rng.randf_range(-7, 7)))
		_b.box(t, Vector3(0, 1.1, 0.12 * _s), Vector3(0.22, 0.2, 0.06), Color(0.95, 0.55, 0.1), true)
		if k % 6 == 2:
			_b.box(t, Vector3(0, 1.65, 0), Vector3(0.24, 0.34, 0.24), Color(1, 0.78, 0.35), true)
			if night:
				_light(t * Vector3(0, 1.9, 0), Color(1, 0.7, 0.35), 2.0, 11.0)
		k += 1
		d += 8.0
	for q in int((b - a) / 45.0):   # Irrlichter
		var t := _at(rng.randf_range(a, b), _s * rng.randf_range(12.0, 26.0) * (1.0 if q % 2 else -1.0))
		life.add_wisp(t.origin + Vector3.UP * rng.randf_range(1.2, 3.0))


func _dam(a: float, b: float) -> void:
	var stones := [Color(0.36, 0.36, 0.38), Color(0.43, 0.42, 0.42), Color(0.29, 0.31, 0.30)]
	var d := a
	while d < b:
		for side: float in [-1.0, 1.0]:
			for n in 2:
				var lat := rng.randf_range(6.3, 10.0)
				var t := _at(d + rng.randf() * 1.6, side * lat, false)
				t.origin.y = maxf(t.origin.y - 0.35 - (lat - 6.0) * 0.55, coast.level - 0.3)
				var s := rng.randf_range(0.5, 1.25)
				_b.box(t, Vector3.ZERO, Vector3(s * 1.5, s, s * 1.2), _pick(stones), false, Vector3(rng.randf() * 360, rng.randf() * 360, rng.randf() * 360))
		d += 1.6
	d = a
	while d < b:   # die Steinschüttung hält das Auto auf wie eine niedrige Mauer
		for side: float in [-1.0, 1.0]:
			var t := _at(d + 2.0, side * 7.2, false)
			_solid(t, Vector3(0, 0.1, 0), Vector3(1.0, 1.6, 4.3), "Rocks")
		d += 4.0
	d = a + 8.0
	var k := 0
	while d < b - 4.0:
		var t := _at(d, 5.5 if k % 2 else -5.5, false)
		_b.box(t, Vector3(0, 0.6, 0), Vector3(0.22, 1.5, 0.22), WHITE)
		_b.box(t, Vector3(0, 1.0, 0), Vector3(0.24, 0.3, 0.24), RED)
		k += 1
		d += 14.0
	d = a + 45.0
	while d < b - 30.0:   # hier schlagen Wellen über die Straße
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		life.add_wave(_at(d, 0, false), d, side)
		d += rng.randf_range(70.0, 115.0)
	life.add_gulls((a + b) * 0.5, 12.0, 8.0, 7)


func _beach(a: float, b: float) -> void:
	_driftfence(a + 10.0, b - 10.0, -7.2)
	var d := a + 14.0
	var k := 0
	while d < b - 10.0:   # Strandhütten, wo der Sand noch trocken ist
		var t := _at(d, 13.5 + (k % 2) * 2.5)
		if t.origin.y > coast.level + 0.7 and rng.randf() < 0.75 and _free(t, Vector2(1.2, 0.8), 2.0):
			var x := t.rotated_local(Vector3.UP, 0.5)
			var c: Color = [Color(0.85, 0.2, 0.15), Color(0.2, 0.45, 0.75), Color(0.95, 0.8, 0.2)][k % 3]
			for q in 5:
				_b.box(x, Vector3(-0.8 + q * 0.4, 1.0, 0), Vector3(0.4, 2.0, 1.1), c if q % 2 else WHITE)
			_b.box(x, Vector3(0, 2.1, 0.1), Vector3(2.2, 0.2, 1.5), c)
			_solid(x, Vector3(0, 1.0, 0), Vector3(2.1, 2.2, 1.2), "Hut")
		k += 1
		d += rng.randf_range(11.0, 26.0)
	for q in int((b - a) / 160.0) + 1:
		var w := _float(_at(rng.randf_range(a, b), rng.randf_range(70.0, 150.0)))
		if coast.sea_dist(Vector2(w.origin.x, w.origin.z), tb.nearest(w.origin.x, w.origin.z)) > 20.0:
			_boat(w.rotated_local(Vector3.UP, rng.randf() * TAU), _pick(DOORS), 1.8)
	life.add_gulls((a + b) * 0.5, 14.0, 10.0, 7)


func _driftfence(a: float, b: float, lat: float) -> void:
	var d := a
	var prev := Vector3.INF
	while d < b:
		var t := _at(d, lat)
		if not _free(t, Vector2(0.1, 0.1), 0.8) or rng.randf() < 0.06:
			prev = Vector3.INF
			d += 9.0
			continue
		_b.box(t, Vector3(0, 0.6, 0), Vector3(0.14, 1.6, 0.14), Color(0.55, 0.47, 0.36), false, Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6)))
		if prev != Vector3.INF:
			var m := Transform3D(Basis.looking_at(t.origin - prev, Vector3.UP), (t.origin + prev) * 0.5)
			for y: float in [0.5, 1.0]:
				_b.box(m, Vector3(0, y, 0), Vector3(0.05, 0.08, t.origin.distance_to(prev)), Color(0.62, 0.54, 0.42))
		prev = t.origin
		d += 9.0


func _dunes(a: float, b: float) -> void:
	_driftfence(a + 10.0, b - 10.0, -7.4)
	_driftfence(a + 40.0, b - 40.0, 7.4)
	life.add_gulls((a + b) * 0.5, 0.0, 14.0, 5)


func _cliff(a: float, b: float) -> void:
	var d := a + 20.0
	while d < b - 10.0:   # Felsnadeln im Wasser
		var lat := rng.randf_range(24.0, 85.0)
		var t := _float(_at(d, lat))
		var p := Vector2(t.origin.x, t.origin.z)
		if coast.sea_dist(p, tb.nearest(p.x, p.y)) > 14.0:
			var h := tb._point_at(d).y * rng.randf_range(0.3, 1.0) + 2.0
			var r := h * rng.randf_range(0.22, 0.34) + 1.0
			var c := Color(0.44, 0.42, 0.39).darkened(rng.randf() * 0.12)
			var off := Vector3.ZERO
			for j in 3:
				_b.tube(t, off + Vector3(0, h * (0.27 + 0.33 * j) - 2.0, 0), r * (1.0 - j * 0.22), r * (0.76 - j * 0.25), h * 0.42 + (3.0 if j == 0 else 0.0), c.lightened(j * 0.05), 7, false, Vector3(0, j * 40, 0))
				off += Vector3(rng.randf_range(-0.8, 0.8), 0, rng.randf_range(-0.8, 0.8))
		d += rng.randf_range(22.0, 60.0)
	d = a + 10.0
	var wall := false
	while d < b - 6.0:   # Bruchsteinmauer auf der Landseite, mit Lücken
		if int(d / 60.0) % 3 != 0:
			var t := _at(d, -10.5)
			if _free(t, Vector2(0.5, 1.6), 1.5):
				_b.box(t, Vector3(0, 0.35, 0), Vector3(0.7, 1.1, 3.1), Color(0.50, 0.49, 0.46).darkened(rng.randf() * 0.2))
				if not wall or int(d) % 2 == 0:
					_solid(t, Vector3(0, 0.4, 0), Vector3(0.7, 1.2, 3.1), "Fence")
				wall = true
		d += 3.0
	life.add_gulls((a + b) * 0.5, 16.0, 5.0, 8)

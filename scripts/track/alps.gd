extends "res://scripts/track/coast.gd"
## Gebirge: Abgrund, Felswand, Schlucht, Tunnel, Stausee und Steinbruch neben der Strecke. Eine Etappe
## hat dafür alps = {side (+1: das Tal liegt rechts, -1: links), floor (Talboden, m), lake (Wasserspiegel, m)}
## und zones wie an der Küste, Arten siehe ALPS. Gegenüber dem Tal liegt immer der Berg.
## Höhen gelten gegenüber der Straße, der Talboden ist fest: Je höher die Straße, desto tiefer der Abgrund.

## valley = Abgrund (0..1), lat und w = wo er beginnt und wie breit die Wand ist; rise = Felswand am Berg (m),
## both = auch auf der Talseite; slope = Hang dahinter; lake = Stausee auf der Bergseite; step = Stufen im Steinbruch (m), pave = Stein statt Gras neben der Fahrbahn
const ALPS := {
	"alm": {"trees": 0.22, "tufts": 1.0, "slope": 0.10, "lat": 9.0, "w": 9.0},
	"wald": {"trees": 1.0, "tufts": 0.9, "slope": 0.12, "lat": 9.0, "w": 9.0},
	"kehren": {"trees": 0.72, "tufts": 1.0, "lat": 9.0, "w": 9.0},
	"dorf": {"trees": 0.06, "tufts": 0.4, "flat": 0.9, "lat": 40.0, "w": 9.0},
	"hang": {"trees": 0.16, "tufts": 0.7, "valley": 1.0, "lat": 8.6, "w": 8.0, "rise": 11.0, "slope": 0.42},
	"klamm": {"trees": 0.06, "tufts": 0.4, "rise": 19.0, "both": 19.0, "slope": 0.30, "lat": 9.0, "w": 6.0},
	"tunnel": {"trees": 0.0, "tufts": 0.0, "rise": 18.0, "both": 18.0, "steep": 1.0, "slope": 0.30, "lat": 9.0, "w": 6.0, "pave": 1.0},
	"bruecke": {"trees": 0.0, "tufts": 0.0, "lat": 9.0, "w": 6.0, "pave": 1.0},
	"see": {"trees": 0.8, "tufts": 0.8, "lake": 1.0, "slope": 0.0, "lat": 9.0, "w": 9.0},
	"mauer": {"trees": 0.0, "tufts": 0.0, "lake": 1.0, "valley": 1.0, "lat": 7.5, "w": 3.0, "flat": 1.0, "pave": 1.0},
	"bruch": {"trees": 0.0, "tufts": 0.12, "step": 5.0, "grey": 1.0, "lat": 9.0, "w": 9.0},
}
const ALPS_FIELDS := ["lat", "w", "trees", "tufts", "dry", "dune", "snag", "flat", "valley", "rise", "both", "slope", "lake", "step", "steep", "grey", "pave"]
const ROCK := Color(0.43, 0.42, 0.42)
const GORGE := 34.0                  ## Tiefe der Schlucht unter einer Brücke
const LAKE_EDGE := 9.5               ## Ufer neben der Straßenmitte
const LAKE_WIDE := 235.0
const CELL := 24.0                   ## Raster für die weichen Übergänge zwischen den Zonen
const SOFT := Vector2(16.0, 40.0)    ## m neben der Straße: davor gilt nur die eigene Zone, dahinter das Raster
const STEP_H := 14.0                 ## Höhe einer Felsstufe am Abgrund (m)
const BARE := 0.15                   ## ab diesem Anteil Fels wächst nichts mehr
const FALL := 9.0                    ## so tief unter der Straße gilt das Auto als abgestürzt

var bottom := 0.0
var bridges: Array = []              ## [von, bis]
var tunnels: Array = []
var walls: Array = []                ## Staumauern
var _mix_at := Vector2.ZERO         ## Raster: Ecke, Breite in Zellen, Werte (Tal, Hang, Wand, See, Stufen)
var _mix_size := Vector2i.ZERO
var _mix: Array[PackedFloat32Array] = []
var _form := FastNoiseLite.new()     ## wo der Hang steiler oder flacher ist
var more_mixed: Array[String] = []   ## weitere Felder, die weich übergehen sollen (Raster ab Platz 5)
var _stride := 5
var _has_lake := false
var _in_lake := false                ## der letzte Absturz endete im See


## Zonen und Felder; der Norden (north.gd) bringt eigene mit
func _use_table() -> void:
	table = ALPS
	fields = ALPS_FIELDS


func setup() -> void:
	_use_table()
	side = tb.def.alps.side
	bottom = tb.def.alps.get("floor", 0.0)
	level = tb.def.alps.get("lake", -1000.0)
	zones = tb.def.zones
	white = tb.snowy
	for z: Array in zones:
		match z[2]:
			"bruecke": bridges.append([z[0], z[1]])
			"tunnel": tunnels.append([z[0], z[1]])
			"see": _has_lake = true
			"mauer":
				_has_lake = true
				walls.append([z[0], z[1]])
	_form.seed = int(tb.def.get("seed", 0)) + 41
	_form.frequency = 0.014
	_form.fractal_octaves = 2
	_sample_zones()
	for t: Array in tunnels:   # am Portal steht der Berg schon auf beiden Seiten
		for k in _n:
			var d := k * STEP
			var f := smoothstep(float(t[0]) - 12.0, float(t[0]) + 8.0, d) * (1.0 - smoothstep(float(t[1]) - 8.0, float(t[1]) + 12.0, d))
			if f > 0.0:
				_v.valley[k] *= 1.0 - f
				for key: String in ["rise", "both"]:
					_v[key][k] = maxf(_v[key][k], 18.0 * f)
				_v.steep[k] = maxf(_v.steep[k], f)
	_spread_zones()


## Hang am Abgrund: Felsstufen mit Absätzen, mal steiler, mal sanfter, unten läuft er in Geröll aus.
## x = Meter hinter der Kante, drop = Höhe bis zum Talboden. Ergebnis: [Meter unter der Kante, wie steil 0..1]
func _terrace(p: Vector2, x: float, drop: float) -> Vector2:
	if x <= 0.0 or drop <= 0.0:
		return Vector2.ZERO
	var soft := clampf(0.42 + _form.get_noise_2dv(p) * 1.5, 0.0, 1.0)
	var s := maxf(x + _form.get_noise_2dv(p * 2.6 + Vector2(700, 0)) * 7.0 * smoothstep(0.0, 9.0, x), 0.0) / lerpf(8.5, 15.0, soft)
	var r := fposmod(s, 1.0)
	var even := maxf(0.5 * soft, smoothstep(30.0, 44.0, x))   # weit weg ist das Netz zu grob für Stufen
	var h := STEP_H * lerpf(floorf(s) + 0.86 * smoothstep(0.0, 0.5, r) + 0.14 * r, s, even)
	var steep := lerpf(smoothstep(0.0, 0.08, r) * (1.0 - smoothstep(0.40, 0.54, r)), 0.35, even)
	var t := h / drop
	if t > 0.75:
		var rest := 1.0 - exp(-(t - 0.75) / 0.25)
		h = drop * (0.75 + 0.25 * rest)
		steep *= 1.0 - rest
	return Vector2(h, steep)


## Das Gelände richtet sich nach der nächsten Stelle der Straße. Grenzt dort ein Abgrund an Kehren oder
## einen Tunnel, spränge die Höhe um mehr als 100 m. Weiter weg zählen deshalb alle Straßenteile ringsum.
func _spread_zones() -> void:
	_stride = 5 + more_mixed.size()
	var at := PackedVector2Array()
	var right := PackedVector2Array()
	var val := []
	var box := Rect2(tb.points[0].x, tb.points[0].z, 0.0, 0.0)
	var d := 0.0
	while d < tb.total_length:
		var p := tb._point_at(d)
		var r := tb._right_at(tb._index_at(d))
		at.append(Vector2(p.x, p.z))
		right.append(Vector2(r.x, r.z) * side)
		val.append([get_v("valley", d), get_v("slope", d), get_v("rise", d), get_v("both", d), get_v("lake", d), get_v("step", d)] + more_mixed.map(func(key: String) -> float: return get_v(key, d)))
		box = box.expand(at[-1])
		d += 30.0
	box = box.grow(600.0)
	_mix_at = box.position
	_mix_size = Vector2i(ceili(box.size.x / CELL) + 1, ceili(box.size.y / CELL) + 1)
	var rows := tb.rows_in_parallel(_mix_size.y, func(iz: int) -> Array:
		var out := PackedFloat32Array()
		out.resize(_mix_size.x * _stride)
		for ix in _mix_size.x:
			var p := _mix_at + Vector2(ix, iz) * CELL
			var ws := 0.0
			var v := 0.0
			var s := 0.0
			var c := 0.0
			var l := 0.0
			var t := 0.0
			var more := PackedFloat32Array()
			more.resize(_stride - 5)
			for k in at.size():
				var w := 1.0 / pow(p.distance_squared_to(at[k]) + 400.0, 2.0)
				var e: Array = val[k]
				ws += w
				s += float(e[1]) * w
				t += float(e[5]) * w
				for m in more.size():
					more[m] += float(e[6 + m]) * w
				if (p - at[k]).dot(right[k]) >= 0.0:
					v += float(e[0]) * w
					c += float(e[3]) * w
				else:
					c += float(e[2]) * w
					l += float(e[4]) * w
			var o := ix * _stride
			for m in more.size():
				out[o + 5 + m] = more[m] / ws
			out[o] = smoothstep(0.12, 0.78, v / ws)
			out[o + 1] = s / ws
			out[o + 2] = c / ws
			out[o + 3] = l / ws
			out[o + 4] = t / ws
		return [out])
	for row: Array in rows:
		_mix.append(row[0])


## Wert n aus dem Raster (0 Tal, 1 Hang, 2 Wand, 3 See, 4 Stufen); own = Wert der eigenen Zone
func _mixed(p: Vector2, dist: float, n: int, own: float) -> float:
	if dist <= SOFT.x:
		return own
	var g := ((p - _mix_at) / CELL).clamp(Vector2.ZERO, Vector2(_mix_size) - Vector2(1.001, 1.001))
	var x := int(g.x)
	var z := int(g.y)
	var i := x * _stride + n
	var a := _mix[z]
	var b := _mix[z + 1]
	var v := lerpf(lerpf(a[i], a[i + _stride], g.x - x), lerpf(b[i], b[i + _stride], g.x - x), g.y - z)
	return lerpf(own, v, smoothstep(SOFT.x, SOFT.y, dist))


## Unter der Brücke: 0 = Land, 1 = Schluchtboden
func _gorge(d: float, dist := 0.0) -> float:
	for b: Array in bridges:
		if d > float(b[0]) and d < float(b[1]):
			var w := minf(13.0 + 0.6 * maxf(dist - 14.0, 0.0), (float(b[1]) - float(b[0])) * 0.42)   # weiter weg wird die Schlucht flacher
			return smoothstep(b[0], float(b[0]) + w, d) * (1.0 - smoothstep(float(b[1]) - w, b[1], d))
	return 0.0


func built_over(d: float) -> bool:
	for list: Array in [bridges, tunnels, walls]:
		for b: Array in list:
			if d > float(b[0]) - 6.0 and d < float(b[1]) + 6.0:
				return true
	return false


## Unter Fels? Dort gibt es keinen Regen, keinen Wind und keine Sonne.
func roofed(d: float) -> bool:
	for b: Array in tunnels:
		if d > float(b[0]) + 14.0 and d < float(b[1]) - 14.0:
			return true
	return false


func on_wall(p: Vector2, q: Dictionary) -> bool:
	return bare(p, q) > BARE


## Wie grau der Boden ist (0 = Gras, 1 = blanker Fels, Schotter oder Ufer)
func bare(p: Vector2, q: Dictionary) -> float:
	var d: float = q.along
	var dist: float = q.dist
	var grey := get_v("grey", d) * (1.0 - smoothstep(70.0, 130.0, dist))
	var pave := get_v("pave", d) * (1.0 - smoothstep(9.0, 11.0, dist))
	return maxf(maxf(grey, pave), maxf(_rock(p, q, _rough.get_noise_2dv(p * 1.7)), smoothstep(-4.0, 0.0, sea_dist(p, q))))


## Anteil Fels: wo es steil ist
func _rock(p: Vector2, q: Dictionary, n: float) -> float:
	var d: float = q.along
	var dist: float = q.dist
	var valley := float(q.side) == side
	var rock := 0.0
	var v := get_v("valley", d) if valley else 0.0
	if v > 0.0:
		var x := dist - get_v("lat", d) - (n + 0.3) * 1.6 * smoothstep(9.0, 12.0, dist)
		rock = v * clampf(_terrace(p, x, maxf(_drop(q), 5.0)).y * 1.5 + n * 0.35 * smoothstep(1.0, 4.0, x), 0.0, 1.0)
	var rise := get_v("both" if valley else "rise", d)
	if rise > 1.0:
		rock = maxf(rock, smoothstep(8.4, 10.0, dist) * (1.0 - smoothstep(15.0, 24.0, dist + n * 9.0)) * minf(rise / 6.0, 1.0))
	var step := get_v("step", d)
	if step > 0.0:
		rock = maxf(rock, 0.6 * smoothstep(11.0, 14.0, dist) * get_v("grey", d) * (1.0 - smoothstep(70.0, 130.0, dist)))
	if dist > SOFT.x and _drop(q) > 25.0:   # Flanke zwischen Tal und Berg
		var m := _mixed(p, dist, 0, v)
		rock = maxf(rock, smoothstep(0.02, 0.25, m) * (1.0 - smoothstep(0.75, 0.98, m)) * (1.0 - smoothstep(170.0, 260.0, dist)))
	var g := _gorge(d)
	if g > 0.0:
		rock = maxf(rock, minf(g * 4.0, 1.0))
	return rock


## Höhe direkt an und unter der Fahrbahn: nur unter Brücken fällt der Boden weg
func under(q: Dictionary, base: float) -> float:
	var g := _gorge(q.along)
	return base - GORGE * g if g > 0.0 else base


## Meter vom Ufer des Stausees, an Land negativ
func sea_dist(_p: Vector2, q: Dictionary) -> float:
	if not _has_lake or float(q.side) == side:
		return -1000.0
	var k := get_v("lake", q.along)
	if k <= 0.0:
		return -1000.0
	return minf(float(q.dist) - LAKE_EDGE, LAKE_WIDE - float(q.dist)) - 90.0 * (1.0 - k)


func shape(p: Vector2, q: Dictionary, y: float, x: float) -> float:
	var d: float = q.along
	var dist: float = q.dist
	var base: float = q.height
	var n := _rough.get_noise_2dv(p * 1.6)
	y = lerpf(y, base, get_v("flat", d) * (1.0 - smoothstep(30.0, 80.0, x)))
	var valley := float(q.side) == side
	var v := _mixed(p, dist, 0, get_v("valley", d) if valley else 0.0)
	var rise := _mixed(p, dist, 2, get_v("both" if valley else "rise", d))
	if rise > 0.0:
		var steep := get_v("steep", d)
		var from := lerpf(9.6, 8.7, steep)
		var t := clampf((dist - from) / lerpf(5.0, 2.6, steep) + n * 0.45 * (1.0 - steep) * smoothstep(from, from + 2.0, dist), 0.0, 1.0)
		if get_v("both", d) < 3.0:   # am Hang ist die Wand mal höher, mal niedriger
			rise *= 1.0 + 0.55 * _form.get_noise_2dv(p * 1.4)
		y += rise * (0.62 * smoothstep(0.0, 0.75, t) + 0.38 * smoothstep(from + 4.0, from + 15.0, dist))
	var slope := _mixed(p, dist, 1, get_v("slope", d))
	if slope > 0.0 and v < 1.0:
		y += slope * clampf(dist - 14.0, 0.0, 190.0) * (1.0 - v)
	var step := _mixed(p, dist, 4, get_v("step", d))
	if step > 0.0:   # Abbaustufen, je 12 m breit
		var s := maxf(x - 7.0 - n * 5.0, 0.0) / 12.0
		y = lerpf(y, base, minf(step / 2.5, 1.0)) + step * minf(floorf(s) + smoothstep(0.0, 0.28, fposmod(s, 1.0)), 5.0)
	if v > 0.0:
		var t := (dist - get_v("lat", d) - (n + 0.3) * 2.0 * smoothstep(9.0, 12.0, dist)) / maxf(get_v("w", d), 1.0)
		t += n * 0.30 * smoothstep(0.0, 0.4, t)
		var low := minf(bottom + (n + 0.5) * 5.0, base - 5.0)
		var wall := lerpf(y, low, clampf(t, 0.0, 1.0))
		var sheer := get_v("flat", d) if valley else 0.0   # nur die Staumauer fällt senkrecht ab
		if sheer < 1.0:
			var e := dist - get_v("lat", d) - (n + 0.3) * 1.6 * smoothstep(9.0, 12.0, dist)
			var top := lerpf(y, base, smoothstep(0.0, 6.0, e))
			wall = lerpf(top - _terrace(p, e, top - low).x + n * 1.6 * smoothstep(1.0, 6.0, e), wall, sheer)
		y = lerpf(y, wall, v)
	if _has_lake and not valley:
		var k := get_v("lake", d)
		if k > 0.0:
			var t := smoothstep(LAKE_EDGE - 1.0, LAKE_EDGE + 9.0, dist) * (1.0 - smoothstep(LAKE_WIDE - 20.0, LAKE_WIDE + 10.0, dist))
			y = lerpf(y, level - DEPTH, t * k)
	var g := _gorge(d, dist)
	return lerpf(y, base - GORGE + 5.0 * n * smoothstep(12.0, 30.0, dist), g) if g > 0.0 else y


## Berge erst jenseits von Tal und See
func inland(p: Vector2, q: Dictionary) -> float:
	var valley := float(q.side) == side
	var open := maxf(_mixed(p, q.dist, 0, get_v("valley", q.along) if valley else 0.0), _mixed(p, q.dist, 3, 0.0 if valley else get_v("lake", q.along)))
	return lerpf(1.0, smoothstep(170.0, 460.0, q.dist), open) * (1.0 - _gorge(q.along) * (1.0 - smoothstep(150.0, 400.0, q.dist)))


func ground(p: Vector2, q: Dictionary, h: float, grass: Color) -> Color:
	var d: float = q.along
	var dist: float = q.dist
	var n := _rough.get_noise_2dv(p * 1.7)
	var c := grass
	var grey := get_v("grey", d) * (1.0 - smoothstep(70.0, 130.0, dist))
	if grey > 0.0:
		c = c.lerp(Color(0.53, 0.52, 0.49).darkened(clampf(0.12 - n * 0.3, 0.0, 0.3)), grey)
	var pave := get_v("pave", d) * (1.0 - smoothstep(9.0, 11.0, dist))
	if pave > 0.0:
		c = c.lerp(Color(0.44, 0.43, 0.41), pave)
	var rock := _rock(p, q, n)
	if rock > 0.0:
		# liegende Schichten statt senkrechter Streifen
		var bed := _rough.get_noise_2d(h * 5.0 + n * 3.0, (p.x + p.y) * 0.25)
		c = c.lerp(ROCK.lerp(ROCK.darkened(0.40), clampf(0.42 + bed * 1.3 + n * 0.5, 0.0, 1.0)), rock)
	var shore := smoothstep(-4.0, 0.0, sea_dist(p, q))
	if shore > 0.0:
		c = c.lerp(Color(0.50, 0.47, 0.41), shore)
	c = c.lightened(clampf(n * 0.14, 0.0, 1.0)) if n > 0.0 else c.darkened(-n * 0.14)
	if white:
		c = c.lerp(Color(0.89, 0.92, 0.97), 1.0 - 0.62 * rock * smoothstep(-0.25, 0.15, n))
		c.a = 1.0
		return c
	c.a = maxf(maxf(grey, rock), maxf(shore, pave))
	return c


## Wie tief das Tal unter der Straße liegt
func _drop(q: Dictionary) -> float:
	return float(q.height) - bottom


func is_wet(p: Vector2) -> bool:
	var q := tb.nearest_any(p.x, p.y)
	return sea_dist(p, q) > -2.5 or _gorge(q.along) > 0.0


func sunk(p: Vector3) -> bool:
	var q := tb.nearest_any(p.x, p.z)
	var wet := water_at(p) and p.y < level - 0.2
	if wet or p.y < float(q.height) - FALL:
		_in_lake = wet
		return true
	return false


func fall_text() -> String:
	return super() if _in_lake else "ABGESTÜRZT!"


func water_at(p: Vector3) -> bool:
	return _has_lake and p.y < level + 0.2 and sea_dist(Vector2(p.x, p.z), tb.nearest_any(p.x, p.z)) > 0.0


func build(meshes: Dictionary) -> void:
	if _has_lake:
		_build_lake()
	load("res://scripts/track/alps_props.gd").new(tb, self, meshes).build()


func _build_lake() -> void:
	var lo := Vector2(INF, INF)
	var hi := -lo
	for i in range(0, tb.points.size(), 10):
		if get_v("lake", tb.dists[i]) > 0.0:
			var p := Vector2(tb.points[i].x, tb.points[i].z)
			lo = lo.min(p)
			hi = hi.max(p)
	var mat := water_material()
	mat.set_shader_parameter("deep", Color(0.10, 0.33, 0.38))
	mat.set_shader_parameter("shallow", Color(0.22, 0.52, 0.52))
	mat.set_shader_parameter("swell", 0.12)
	mat.set_shader_parameter("foam", 0.35)
	_water_grid(Rect2(lo, hi - lo).grow(LAKE_WIDE + 20.0), 7.0, Rect2(), mat)

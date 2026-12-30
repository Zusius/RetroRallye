extends RefCounted
## Küste: Meer neben der Strecke und die Landschaften daran. Eine Etappe hat dafür zwei Einträge:
##   sea = {side (+1 rechts, -1 links), level (Wasserspiegel, m), axis (nur Rundkurs: Richtung der Küste, Grad)}
##   zones = [[von m, bis m, Art], ...] lückenlos entlang der Strecke, Arten siehe ZONES
## Landscape fragt hier Höhe, Farbe und Bewuchs ab, Häuser und Kulissen baut coast_props.gd.
##
## Die Uferlinie hängt an der Straße: lat Meter daneben beginnt das Ufer, w Meter weiter ist es Meer.
## Vor dem Start und hinter dem Ziel gilt weit weg eine Linie quer zur Hauptrichtung.

const STEP := 5.0
const DEPTH := 3.0                   ## so tief liegt der Meeresgrund
const NEAR := Vector2(20.0, 80.0)
const DAM := 6.5                     ## halbe Breite des Damms samt Böschung

## lat, w = Ufer; edge = Farbe der Böschung; ground = Boden (a = Anteil, 0 = Wiese); flat = so eben ist das Gelände;
## dune = Höhe der Dünen; trees, tufts = Bewuchs gegenüber sonst; dry = trockene Halme; snag = tote Bäume
const ZONES := {
	"wiese": {"lat": 60.0, "w": 14.0, "edge": Color(0.44, 0.41, 0.36), "ground": Color(0, 0, 0, 0), "trees": 0.55, "tufts": 0.8},
	"klippe": {"lat": 8.6, "w": 5.0, "edge": Color(0.43, 0.40, 0.36), "ground": Color(0, 0, 0, 0), "trees": 0.12, "tufts": 0.7},
	"strand": {"lat": 10.0, "w": 24.0, "edge": Color(0.60, 0.51, 0.36), "ground": Color(0.80, 0.70, 0.48, 1.0), "trees": 0.0, "tufts": 0.35, "dry": 0.75, "dune": 6.0},
	"duenen": {"lat": 34.0, "w": 26.0, "edge": Color(0.60, 0.51, 0.36), "ground": Color(0.80, 0.70, 0.48, 1.0), "trees": 0.0, "tufts": 0.45, "dry": 0.75, "dune": 8.5},
	"hafen": {"lat": 11.5, "w": 1.6, "edge": Color(0.32, 0.32, 0.33), "ground": Color(0.37, 0.37, 0.38, 1.0), "trees": 0.0, "tufts": 0.0, "flat": 1.0},
	"dorf": {"lat": 25.0, "w": 3.0, "edge": Color(0.42, 0.41, 0.40), "ground": Color(0, 0, 0, 0), "trees": 0.05, "tufts": 0.3, "flat": 0.92},
	"platz": {"lat": 27.0, "w": 1.6, "edge": Color(0.32, 0.32, 0.33), "ground": Color(0.37, 0.37, 0.38, 1.0), "trees": 0.0, "tufts": 0.0, "flat": 1.0},
	"moor": {"lat": 95.0, "w": 20.0, "edge": Color(0.36, 0.33, 0.24), "ground": Color(0.25, 0.27, 0.15, 1.0), "trees": 0.34, "tufts": 1.0, "dry": 0.7, "snag": 1.0, "flat": 1.0},
	"damm": {"lat": DAM, "w": 5.0, "edge": Color(0.33, 0.33, 0.34), "ground": Color(0, 0, 0, 0), "trees": 0.0, "tufts": 0.15, "flat": 1.0},
}
const FIELDS := ["lat", "w", "trees", "tufts", "dry", "dune", "snag", "flat"]

var tb: TrackBuilder
var table: Dictionary = ZONES        ## Arten der Zonen, das Gebirge (alps.gd) hat eigene
var fields: Array = FIELDS
var white := false                   ## überall Schnee, auch neben Schotter
var side := 1.0
var level := 0.0
var zones: Array = []
var life: Node3D = null              ## coast_life.gd, sobald die Kulissen stehen
var both := false                    ## irgendwo ist auf beiden Seiten Wasser
var _n := 0
var _v := {}                         ## Feld -> Wert alle STEP Meter
var _ground := PackedColorArray()
var _edge := PackedColorArray()
var _other := PackedFloat32Array()   ## Ufer auf der Landseite, nur am Damm nah
var _inner := PackedByteArray()      ## Rundkurs: dieser Teil liegt landeinwärts
var _f := Vector2.ZERO               ## Richtung der Küste
var _r := Vector2.ZERO
var _c := Vector2.ZERO
var _line := PackedFloat32Array()
var _line2 := PackedFloat32Array()
var _mid := 0
var _dunes := FastNoiseLite.new()
var _rough := FastNoiseLite.new()


func _init(builder: TrackBuilder) -> void:
	tb = builder
	for e: Array in [[_dunes, 0.034, 2], [_rough, 0.05, 2]]:
		e[0].seed = int(tb.def.seed) + int(e[1] * 1e4)
		e[0].frequency = e[1]
		e[0].fractal_octaves = e[2]
	setup()


func setup() -> void:
	side = tb.def.sea.side
	level = tb.def.sea.get("level", 0.0)
	zones = tb.def.zones
	_sample_zones()
	_find_shore()


func zone_at(d: float) -> String:
	for z: Array in zones:
		if d < float(z[1]):
			return z[2]
	return zones.back()[2]


## Werte der Zonen alle 5 m, an den Grenzen über 40 m weich
func _sample_zones() -> void:
	_n = int(tb.total_length / STEP) + 2
	for key: String in fields:
		var raw := PackedFloat32Array()
		for k in _n:
			raw.append(float(table[zone_at(k * STEP)].get(key, 0.0)))
		_v[key] = _soft(raw)
	var parts := {}
	for ch: String in ["gr", "gg", "gb", "ga", "er", "eg", "eb"]:
		var raw := PackedFloat32Array()
		for k in _n:
			var z: Dictionary = table[zone_at(k * STEP)]
			var c: Color = z.get("ground", Color(0, 0, 0, 0)) if ch[0] == "g" else z.get("edge", Color.BLACK)
			raw.append({"r": c.r, "g": c.g, "b": c.b, "a": c.a}[ch[1]] * (c.a if ch[0] == "g" and ch[1] != "a" else 1.0))
		parts[ch] = _soft(raw)
	for k in _n:
		var a: float = parts.ga[k]
		var div := maxf(a, 0.001)
		_ground.append(Color(parts.gr[k] / div, parts.gg[k] / div, parts.gb[k] / div, a))
		_edge.append(Color(parts.er[k], parts.eg[k], parts.eb[k]))
		var d := k * STEP
		var out := INF
		for z: Array in zones:
			if z[2] == "damm":
				out = minf(out, maxf(maxf(float(z[0]) - d, d - float(z[1])), 0.0))
				both = true
		_other.append(DAM + 1.3 * out if out < 400.0 else 1e4)
		if out > 0.0 and out < 60.0:   # auch zur See hin läuft der Damm schräg aus
			_v.lat[k] = minf(_v.lat[k], DAM + 1.3 * out)
		_inner.append(0)
	for z: Array in zones:
		if z.size() > 3:
			# An der Weiche liegt außen noch die Zielgerade am Wasser
			var from: float = z[0] + (tb.FORK if absf(fposmod(tb.lap_end, tb.lap) - fposmod(z[0], tb.lap)) < 1.0 else 0.0)
			for k in range(int(from / STEP) + 1, mini(int(z[1] / STEP) + 1, _n)):
				_inner[k] = 1


static func _soft(a: PackedFloat32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for k in a.size():
		var sum := 0.0
		for j in range(-4, 5):
			sum += a[clampi(k + j, 0, a.size() - 1)]
		out.append(sum / 9.0)
	return out


func _find_shore() -> void:
	var a := Vector2(tb.points[0].x, tb.points[0].z)
	var b := Vector2(tb.points[-1].x, tb.points[-1].z)
	_c = a
	_f = Vector2.UP.rotated(deg_to_rad(-float(tb.def.sea.axis))) if tb.def.sea.has("axis") else (b - a).normalized()
	_r = Vector2(-_f.y, _f.x)
	_mid = 300
	var l1 := PackedFloat32Array()
	var l2 := PackedFloat32Array()
	l1.resize(1600)
	l1.fill(-INF)
	l2.resize(1600)
	l2.fill(-INF)
	for i in range(0, tb.points.size(), 2):
		var d := tb.dists[i]
		if _inner[int(d / STEP)] == 1:
			continue
		var rel := Vector2(tb.points[i].x, tb.points[i].z) - _c
		var u := int(rel.dot(_f) / STEP) + _mid
		var v := rel.dot(_r) * side
		for k in range(maxi(u - 2, 0), mini(u + 3, 1600)):
			l1[k] = maxf(l1[k], v + get_v("lat", d))
			l2[k] = maxf(l2[k], -v + _other[int(d / STEP)])
	_line = _blur(_fill(l1))
	_line2 = _blur(_fill(l2))


## Lücken und Enden mit dem nächsten bekannten Wert füllen
static func _fill(a: PackedFloat32Array) -> PackedFloat32Array:
	var first := 0
	while first < a.size() - 1 and a[first] < -1e9:
		first += 1
	var last := a[first]
	for k in a.size():
		if a[k] > -1e9:
			last = a[k]
		a[k] = last
	return a


static func _blur(a: PackedFloat32Array) -> PackedFloat32Array:
	var out := a.duplicate()
	for k in range(5, a.size() - 5):
		var sum := 0.0
		for j in range(-5, 6):
			sum += a[k + j]
		out[k] = sum / 11.0
	return out


func get_v(key: String, d: float) -> float:
	var x := clampf(d / STEP, 0.0, _n - 1.001)
	var i := int(x)
	var a: PackedFloat32Array = _v[key]
	return lerpf(a[i], a[i + 1], x - i)


func _val(a: PackedFloat32Array, d: float) -> float:
	var x := clampf(d / STEP, 0.0, _n - 1.001)
	var i := int(x)
	return lerpf(a[i], a[i + 1], x - i)


func _col(a: PackedColorArray, d: float) -> Color:
	var x := clampf(d / STEP, 0.0, _n - 1.001)
	var i := int(x)
	return a[i].lerp(a[i + 1], x - i)


## Meter vom Ufer Richtung Meer, an Land negativ. q = tb.nearest_any() oder Landscape._query()
func sea_dist(p: Vector2, q: Dictionary) -> float:
	var d: float = q.along
	var dist: float = q.dist
	var inner := _inner[clampi(int(d / STEP), 0, _n - 1)] == 1
	var on_sea: bool = float(q.side) == side
	var wild := 0.0
	if on_sea and not inner:
		wild = (_rough.get_noise_2dv(p) + 0.3) * 2.5 * smoothstep(3.0, 9.0, get_v("w", d))
	var main := (dist if on_sea and not inner else -dist) - get_v("lat", d) - wild
	var back := (dist if not on_sea and not inner else -dist) - _val(_other, d)
	if d < 1.0 or d > tb.total_length - 1.0:   # vor dem Start und hinter dem Ziel läuft die Küste gerade weiter
		var far := smoothstep(NEAR.x, NEAR.y, dist)
		var rel := p - _c
		var x := clampf(rel.dot(_f) / STEP + _mid, 0.0, 1598.0)
		var i := int(x)
		var v := rel.dot(_r) * side
		main = lerpf(main, v - lerpf(_line[i], _line[i + 1], x - i), far)
		back = lerpf(back, -v - lerpf(_line2[i], _line2[i + 1], x - i), far)
	return maxf(main, back)


## Nahes Gelände: ebnen, Dünen aufschütten, zum Meer hin abfallen lassen. y = bisherige Höhe, x = Meter neben dem ebenen Rand
func shape(p: Vector2, q: Dictionary, y: float, x: float) -> float:
	var d: float = q.along
	var s := sea_dist(p, q)
	y = lerpf(y, q.height, get_v("flat", d) * (1.0 - 0.6 * smoothstep(30.0, 90.0, x)))
	var dune := get_v("dune", d)
	if dune > 0.1:
		var h := pow(clampf(0.5 + 0.8 * _dunes.get_noise_2dv(p), 0.0, 1.0), 1.4)
		y = lerpf(y, float(q.height) + dune * h, minf(dune / 3.0, 1.0) * smoothstep(2.0, 16.0, x)) if s < -4.0 else y
		y = lerpf(q.height, y, smoothstep(-4.0, -22.0, s))
	y = maxf(y, level + 1.1)
	if s > 0.0:
		var w := maxf(get_v("w", d), 1.0)
		w = lerpf(w, 22.0, smoothstep(45.0, 90.0, q.dist))   # weit weg ist das Netz zu grob für steile Wände
		var t := s / w
		if w < 9.0 and w > 3.5:   # Felswand mit Vorsprüngen
			t += _rough.get_noise_2dv(p * 2.2) * 0.35 * smoothstep(0.0, 0.3, t)
		y = lerpf(y, level - DEPTH, clampf(t, 0.0, 1.0))
	return y


## Berge und Hügel in der Ferne verschwinden zum Meer hin
func inland(p: Vector2, q: Dictionary) -> float:
	return 1.0 - smoothstep(-110.0, -5.0, sea_dist(p, q))


## Farbe des Bodens; a = wie stark sie die übliche Wiese ersetzt
func ground(p: Vector2, q: Dictionary, h: float, grass: Color) -> Color:
	var d: float = q.along
	var s := sea_dist(p, q)
	var g := _col(_ground, d)
	var a := g.a * (1.0 - smoothstep(70.0, 150.0, q.dist))
	var c := grass.lerp(Color(g.r, g.g, g.b), a)
	var n := _rough.get_noise_2dv(p * 1.7)
	c = c.lightened(clampf(n * 0.18, 0.0, 1.0)) if n > 0.0 else c.darkened(-n * 0.18)
	var edge := smoothstep(-0.5, 1.5, s) if get_v("w", d) < 16.0 else smoothstep(4.0, 9.0, s)
	if edge > 0.0:
		var e := _col(_edge, d)
		c = c.lerp(e.lerp(e.darkened(0.35), clampf(0.5 + n * 1.4, 0.0, 1.0)), edge)
	c.a = maxf(a, edge)
	return c


func is_wet(p: Vector2) -> bool:
	return sea_dist(p, tb.nearest_any(p.x, p.y)) > -2.5


## Brücke oder Tunnel: keine Leitpfosten und Felsen am Rand
func built_over(_d: float) -> bool:
	return false


func roofed(_d: float) -> bool:
	return false


## Grauer Fels (Gebirge)? Dort wächst nichts.
func on_wall(_p: Vector2, _q: Dictionary) -> bool:
	return false


## Untergrund abseits der Straße, nur in der Wüste verschieden (Nummer in Desert.GROUND)
func kind_at(_p: Vector2, _q: Dictionary) -> int:
	return 0


func under(_q: Dictionary, base: float) -> float:
	return base


func fall_text() -> String:
	return "INS WASSER GEFALLEN!"


func build(meshes: Dictionary) -> void:
	build_water()
	load("res://scripts/track/coast_props.gd").new(tb, self, meshes).build()


## Steht das Auto im Meer? Am Strand darf man durch die Brandung fahren.
func sunk(p: Vector3) -> bool:
	return p.y < level - 0.2 and sea_dist(Vector2(p.x, p.z), tb.nearest_any(p.x, p.z)) > 0.0


func water_at(p: Vector3) -> bool:
	if life and life.waves.size() > 0:
		var q := tb.nearest(p.x, p.z)
		if float(q.dist) < 4.5 and life.is_wet(q.along):
			return true
	return p.y < level + 0.2 and sea_dist(Vector2(p.x, p.z), tb.nearest_any(p.x, p.z)) > 0.0


# --- Wasser -------------------------------------------------------------------

## Nahe am Ufer 7-m-Raster, weit draußen grob. Gebaut wird nur, wo wirklich Meer ist.
func build_water() -> void:
	var lo := Vector2(INF, INF)
	var hi := -lo
	for i in range(0, tb.points.size(), 10):
		var p := Vector2(tb.points[i].x, tb.points[i].z)
		lo = lo.min(p)
		hi = hi.max(p)
	var mat := water_material()
	var night: bool = tb.condition == "nacht"
	mat.set_shader_parameter("deep", Color(0.07, 0.17, 0.25) if night else (Color(0.13, 0.27, 0.34) if tb.condition in ["regen", "wind", "nebel"] else Color(0.09, 0.29, 0.43)))
	mat.set_shader_parameter("shallow", Color(0.12, 0.26, 0.33) if night else (Color(0.24, 0.42, 0.46) if tb.condition in ["regen", "wind", "nebel"] else Color(0.15, 0.43, 0.51)))
	mat.set_shader_parameter("swell", {"wind": 0.75, "regen": 0.55, "nacht": 0.25, "nebel": 0.2}.get(tb.condition, 0.35))
	var box := Rect2(lo, hi - lo).grow(260.0)
	_water_grid(box, 7.0, Rect2(), mat)
	_water_grid(box.grow(2600.0), 65.0, box, mat)


static func water_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/track/sea.gdshader")
	return mat


func _water_grid(box: Rect2, step: float, hole: Rect2, mat: Material) -> void:
	var nx := ceili(box.size.x / step) + 1
	var nz := ceili(box.size.y / step) + 1
	var rows := tb.rows_in_parallel(nz, func(iz: int) -> Array:
		var out := PackedFloat32Array()
		for ix in nx:
			var p := box.position + Vector2(ix, iz) * step
			out.append(sea_dist(p, tb.nearest(p.x, p.y)))
		return [out])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ids := {}
	var add := func(ix: int, iz: int) -> int:
		var key := iz * nx + ix
		if not ids.has(key):
			var p := box.position + Vector2(ix, iz) * step
			var s: float = rows[iz][0][ix]
			st.set_color(Color(smoothstep(2.0, 16.0, s) if hole.size == Vector2.ZERO else 0.0, 0, 0))
			st.set_uv2(Vector2(s, 0))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(p.x, level - (0.0 if hole.size == Vector2.ZERO else 0.12), p.y))
			ids[key] = ids.size()
		return ids[key]
	for iz in nz - 1:
		for ix in nx - 1:
			var p := box.position + Vector2(ix, iz) * step
			if hole.size != Vector2.ZERO and hole.grow(-step).has_point(p) and hole.grow(-step).has_point(p + Vector2.ONE * step):
				continue
			var top := maxf(maxf(rows[iz][0][ix], rows[iz][0][ix + 1]), maxf(rows[iz + 1][0][ix], rows[iz + 1][0][ix + 1]))
			if top < -2.0:
				continue
			var q := [add.call(ix, iz), add.call(ix + 1, iz), add.call(ix, iz + 1), add.call(ix + 1, iz + 1)]
			for k: int in [0, 1, 2, 1, 3, 2]:
				st.add_index(q[k])
	if ids.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.name = "Sea" if hole.size == Vector2.ZERO else "SeaFar"
	mi.mesh = st.commit()
	mi.mesh.surface_set_material(0, mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tb._gen.add_child(mi)

extends RefCounted
## Landschaft um die Strecke: durchgehendes Gelände bis zu den Bergen, Wald in
## Schichten, Häuser und Streckenrand. Arbeitet auf den Daten des TrackBuilder.
##
## Gelände in drei Stufen, alle aus derselben Höhenfunktion:
##   bis 55 m   feines Raster (track_builder.gd, befahrbar)
##   bis 290 m  mittleres Raster, 10 m (befahrbar)
##   bis Rand   grobes Raster, 50 m, mit Bergen (nur Kulisse)
## Eigener Zufallsgenerator: verändert nichts an der Strecke selbst.

const Coast := preload("res://scripts/track/coast.gd")
const Alps := preload("res://scripts/track/alps.gd")
const North := preload("res://scripts/track/north.gd")
const Desert := preload("res://scripts/track/desert.gd")
const Circuit := preload("res://scripts/track/circuit.gd")
const MID := 10.0
const MID_REACH := 290.0
const FAR := 50.0
const FAR_MARGIN := 2000.0
const CHUNK := 140.0
const TREE_LINE := 150.0
const SLOPE_REACH := 110.0        ## Bergstrecke: so weit wirken Straßenteile auf das Gelände
const SLOPE_CELL := 40.0
const SOLID_TREES := 24.0         ## Bäume bis zu diesem Abstand sind fest

var C_FOREST := Color(0.27, 0.38, 0.19)
var C_MEADOW := Color(0.40, 0.48, 0.24)
const C_SNOW := Color(0.90, 0.92, 0.97)
var C_ROCK := Color(0.42, 0.42, 0.45)

var tb: TrackBuilder
var rng := RandomNumberGenerator.new()
var open := false
var _hill := FastNoiseLite.new()
var _relief := FastNoiseLite.new()
var _ridge := FastNoiseLite.new()
var _dens := FastNoiseLite.new()
var _peaks: Array = []            ## [Vector2 Mitte, Höhe, Radius]
var _buckets := {}                ## Baumart -> Kachel -> [[Transform3D, Color], ...]
var _meshes := {}
var _blocked: Array = []          ## [Vector2, Radius] Grundstücke
var _mid := {}
var _far := {}
var _snow: Array[Vector2] = []
var _probes: Array = []           ## [Vector2, Höhe, Schnee] entlang der Strecke (nur Rundkurs)
var _outline := PackedVector2Array()
var _slope := false
var _bare := Vector2.ZERO
var _valleys: Array = []          ## [Vector2 Mitte, Radius, Tiefe]
var _samples := {}                ## Kachel -> [x, z, Höhe, rechts x, rechts z, Quergefälle, ...]
var _tree_line := TREE_LINE
var _lake := {}
var _stream := {}
var coast: Coast = null            ## nur Etappen am Meer (def.sea) und im Gebirge (def.alps)
var circuit: Circuit = null        ## nur Rennstrecken (def.circuit)


func _init(builder: TrackBuilder) -> void:
	tb = builder
	open = tb.def.terrain == "open"
	var sd := int(tb.def.seed)
	rng.seed = sd + 77
	for e: Array in [[_hill, 0.0030, 3], [_relief, 0.011, 2], [_ridge, 0.0042, 4], [_dens, 0.014, 2]]:
		e[0].seed = sd + int(e[1] * 1e4)
		e[0].frequency = e[1]
		e[0].fractal_octaves = e[2]
	_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	if tb.def.has("sea"):
		coast = Coast.new(tb)
		C_FOREST = Color(0.34, 0.44, 0.22)
		C_MEADOW = Color(0.46, 0.53, 0.28)
	elif tb.def.has("alps"):
		coast = Desert.new(tb) if tb.def.has("desert") else (North.new(tb) if tb.def.has("north") else Alps.new(tb))
		C_FOREST = Color(0.28, 0.42, 0.21)
		C_MEADOW = Color(0.42, 0.55, 0.25)
		if tb.def.has("desert"):
			C_FOREST = Desert.SAND[1]
			C_MEADOW = Desert.SAND[0]
			C_ROCK = Desert.RED_ROCK[0].lerp(Desert.RED_ROCK[1], 0.45)
	_make_peaks()
	_snow = tb._snow_ranges()
	if tb.def.get("loop", false):
		for d in range(0, int(tb.total_length), 160):
			_probes.append([_v2(tb._point_at(d)), tb._point_at(d).y, tb.surface_mix(d, 60.0).r])
			_outline.append(_v2(tb._point_at(d)))
	_slope = tb.def.get("slope", false)
	_tree_line = tb.def.get("tree_line", TREE_LINE)
	if _slope:
		for d in range(0, int(tb.total_length), 80):
			_probes.append([_v2(tb._point_at(d)), tb._point_at(d).y, tb.surface_mix(d, 60.0).r])
		_collect_samples()
		_bare = Vector2(tb.def.bare[0], tb.def.bare[1])
		for e: Array in tb.def.valleys:
			_valleys.append([_place({"at": e[0], "lat": e[1]}).c, float(e[2]), float(e[3])])
	if tb.def.has("circuit"):
		circuit = load("res://scripts/track/circuit_%s.gd" % tb.def.circuit.kind).new(tb, self)
		C_FOREST = circuit.GRASS[0]
		C_MEADOW = circuit.GRASS[1]
	if tb.def.has("lake"):
		_lake = _place(tb.def.lake)
		_lake["edge"] = (absf(_lake.lat) - 9.0) / float(_lake.ry)   # bis hierhin fällt das Ufer, davor ist die Straße
	if tb.def.has("stream"):
		_stream = _place(tb.def.stream)


func _collect_samples() -> void:
	for i in range(0, tb.points.size(), 6):
		var tilt := 0.0
		for r in tb.tilts:
			tilt += r.z * smoothstep(r.x, r.x + 60.0, tb.dists[i]) * (1.0 - smoothstep(r.y - 60.0, r.y, tb.dists[i]))
		_add_sample(tb.points[i], tb._right_at(i), tilt)
	for s in tb._stubs:
		for k in range(6, s.points.size(), 6):
			_add_sample(s.points[k], Vector3.ZERO, 0.0)


func _add_sample(p: Vector3, right: Vector3, tilt: float) -> void:
	var key := Vector2i(floori(p.x / SLOPE_CELL), floori(p.z / SLOPE_CELL))
	if not _samples.has(key):
		_samples[key] = PackedFloat32Array()
	var a: PackedFloat32Array = _samples[key]
	a.append_array([p.x, p.z, p.y, right.x, right.z, tilt])
	_samples[key] = a


## Bergstrecke: Grundhöhe aus allen Straßenteilen ringsum, nahe Teile zählen am
## meisten. So fällt der Hang zwischen zwei Serpentinen weich ab, statt in der
## Mitte zu brechen. x = Abstand zum ebenen Streifen neben der Straße.
func _slope_base(p: Vector2, x: float, own: float) -> float:
	var flat := maxf(tb.SNOW_HALF_WIDTH, float(tb.def.get("width", 0.0)) * 0.5) + tb.SHOULDER + tb.flat_beyond
	var sum := 0.0
	var ws := 0.0
	var cx := floori(p.x / SLOPE_CELL)
	var cz := floori(p.y / SLOPE_CELL)
	for iz in range(cz - 3, cz + 4):
		for ix in range(cx - 3, cx + 4):
			var a: Variant = _samples.get(Vector2i(ix, iz))
			if a == null:
				continue
			var s: PackedFloat32Array = a
			for k in range(0, s.size(), 6):
				var dx := p.x - s[k]
				var dz := p.y - s[k + 1]
				var d2 := dx * dx + dz * dz
				if d2 >= SLOPE_REACH * SLOPE_REACH:
					continue
				var h := s[k + 2]
				if s[k + 5] != 0.0:
					var lat := dx * s[k + 3] + dz * s[k + 4]
					h -= s[k + 5] * signf(lat) * clampf(absf(lat) - flat, 0.0, 70.0)
				var g := 1.0 - d2 / (SLOPE_REACH * SLOPE_REACH)
				var e := maxf(sqrt(d2) - flat, 0.5)
				var w := g * g / (e * e * e)
				sum += h * w
				ws += w
	return lerpf(own, sum / ws, smoothstep(0.0, 4.0, x)) if ws > 0.0 else own


## Feines Gelände der Bergstrecke: Fels in den Böschungen (ohne Schnee) und ein
## Rand, der unter das mittlere Raster taucht, damit dort keine Kante steht.
func bank_look(idx: int, px: float, pz: float, q: Dictionary, hgt: PackedFloat32Array, tint: PackedColorArray) -> void:
	hgt[idx] -= 2.0 * smoothstep(48.0, 55.0, float(q.dist))
	if tb.snowy or float(q.dist) > 26.0:
		return
	var x := float(q.dist) - float(q.half_width) - tb.SHOULDER - tb.flat_beyond
	var w := tb.range_weight(tb.walls, q.along, q.side) * smoothstep(0.0, 1.5, x) * (1.0 - smoothstep(4.0, 9.0, x))
	w *= smoothstep(-0.25, 0.1, _dens.get_noise_2d(px * 4.0, pz * 4.0))
	if w > 0.05:
		tint[idx] = Color(C_ROCK.r, C_ROCK.g, C_ROCK.b, w)


## Felsbrocken am Hang, oben mehr und größer. Nahe der Strecke fest.
func _boulders() -> void:
	if tb.def.has("desert"):
		return
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = tb._mats["rock"]
	var body := tb._static_body("Boulders", "")
	var xf: Array[Transform3D] = []
	for t in 900:
		var i := tb._index_at(rng.randf_range(330.0, tb.total_length))
		var high := smoothstep(5.0, 60.0, tb.points[i].y)
		if rng.randf() > 0.12 + 0.6 * high:
			continue
		var p := tb.points[i] + tb._right_at(i) * (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(15.0, 46.0)
		var q := tb.nearest_any(p.x, p.z)
		var s := rng.randf_range(0.5, 1.2) + 1.6 * high * pow(rng.randf(), 3.0)
		if float(q.dist) < float(q.half_width) + 6.5 + s or not _spot_ok(_v2(p)) or not tb._no_neighbor(p, 2.0 + s) or coast and coast.on_wall(_v2(p), q):
			continue
		p.y = tb._terrain_height(p.x, p.z, q) + s * 0.1
		xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.6, 0.95), s * rng.randf_range(0.8, 1.3))), p))
		tb._reserved.append(p)
		if float(q.dist) < SOLID_TREES + 6.0:
			var cs := CollisionShape3D.new()
			var sph := SphereShape3D.new()
			sph.radius = s * 0.85
			cs.shape = sph
			cs.position = p
			body.add_child(cs)
	tb._multimesh("BoulderMeshes", mesh, xf)


func _is_bare(along: float) -> bool:
	return _bare.y > _bare.x and along > _bare.x and along < _bare.y


## Ort neben der Strecke mit Achsen längs (f) und quer (r).
func _place(e: Dictionary) -> Dictionary:
	var i := tb._index_at(e.at)
	var f := _v2(tb.forwards[i]).normalized()
	var r := Vector2(-f.y, f.x)
	var out := e.duplicate()
	out.merge({"f": f, "r": r, "c": _v2(tb._point_at(e.at)) + r * float(e.get("lat", 0.0))})
	return out


## Rundkurs: Höhe und Schnee im Talinneren aus allen Streckenteilen gemittelt,
## damit in der Mitte keine Kante zwischen zwei gleich nahen Teilen entsteht.
func _climate(p: Vector2) -> Vector2:
	var sum := Vector3.ZERO
	for e: Array in _probes:
		var w := 1.0 / pow(p.distance_squared_to(e[0]) + 900.0, 2.0)
		sum += Vector3(e[1], e[2], 1.0) * w
	return Vector2(sum.x, sum.y) / sum.z


## Ellipsenabstand vom See: 1 = Ufer.
func _lake_dist(p: Vector2) -> float:
	if _lake.is_empty():
		return INF
	var rel: Vector2 = p - _lake.c
	return Vector2(rel.dot(_lake.f) / float(_lake.rx), rel.dot(_lake.r) / float(_lake.ry)).length()


## [Abstand zur Bachmitte, Abstand quer zur Strecke (+ = rechts)]
func _stream_pos(p: Vector2) -> Vector2:
	var rel: Vector2 = p - _stream.c
	var across := rel.dot(_stream.r)
	return Vector2(rel.dot(_stream.f) - _stream_bend(across), across)


static func _stream_bend(across: float) -> float:
	return 5.0 * sin(across / 11.0) * smoothstep(8.0, 25.0, absf(across))


## Bergkranz um die Strecke, dazu die großen Gipfel aus den Etappendaten.
func _make_peaks() -> void:
	var box := Rect2(_v2(tb.points[0]), Vector2.ZERO)
	for p in tb.points:
		box = box.expand(_v2(p))
	var c := box.get_center()
	var rx := box.size * 0.5 + Vector2.ONE * 1050.0
	for k in 15:
		var a := TAU * k / 15.0 + rng.randf_range(-0.12, 0.12)
		_peaks.append([c + Vector2(cos(a), sin(a)) * rx * rng.randf_range(0.95, 1.2),
			rng.randf_range(170.0, 330.0), rng.randf_range(520.0, 760.0)])
	for e: Array in tb.def.peaks:
		var i := tb._index_at(e[0])
		var f := _v2(tb.forwards[i]).normalized().rotated(deg_to_rad(e[1]))
		_peaks.append([_v2(tb.points[i]) + f * float(e[2]), e[3], 820.0])


static func _v2(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


# --- Höhe -------------------------------------------------------------------

func open_height(px: float, pz: float, q: Dictionary) -> float:
	var x := float(q.dist) - float(q.half_width) - tb.SHOULDER - tb.flat_beyond
	var base: float = q.height
	if x <= 0.0:
		return coast.under(q, base) if coast else base
	if _slope and float(q.dist) < SLOPE_REACH:
		base = _slope_base(Vector2(px, pz), x, base)
	var n := tb._noise.get_noise_2d(px, pz)
	var fade := clampf(x / 6.0, 0.0, 1.0)
	var near := minf(x, 40.0)
	# Schnee- und Waldprofil gehen ineinander über
	var snow := 1.0 if q.get("stub", false) else tb.surface_mix(q.along, 22.0).r
	var h := 0.10 * near * smoothstep(0.0, 3.0, x) + n * 1.5 * fade
	if snow > 0.0:
		var hs := 0.65 * smoothstep(0.0, 3.0, x) - 0.3 * smoothstep(4.0, 8.0, x) + 0.03 * near + n * 0.8 * fade
		if float(q.side) == tb.HANG_SIDE:
			hs = lerpf(hs, -1.5 * smoothstep(0.0, 5.0, x) - 0.32 * near + n * 0.5 * fade, tb._hang_weight(q.along))
		h = lerpf(h, hs, snow)
	if _slope and not q.get("stub", false):
		# Böschung bzw. Schneewand auf der Bergseite, steiler Abhang hinter der Leitplanke
		h += 2.7 * tb.range_weight(tb.walls, q.along, q.side) * (smoothstep(0.0, 2.4, x) - smoothstep(6.0, 15.0, x))
		h -= 3.2 * tb.range_weight(tb.rails, q.along, q.side) * (smoothstep(0.0, 6.0, x) - smoothstep(9.0, 20.0, x))
	var rel := _relief.get_noise_2d(px, pz)
	if not _probes.is_empty() and float(q.dist) > 60.0:
		base = lerpf(base, _climate(Vector2(px, pz)).x, smoothstep(60.0, 140.0 if _slope else 220.0, q.dist))
	var y := base + h + (rel * 17.0 + 3.0) * smoothstep(6.0, 80.0, x)
	for v: Array in _valleys:
		var t := 1.0 - Vector2(px, pz).distance_to(v[0]) / float(v[1])
		if t > 0.0:
			y -= float(v[2]) * smoothstep(0.0, 1.0, t) * smoothstep(8.0, 90.0, x)
	if not _lake.is_empty():
		# Zum Ufer hin abfallend, im See tiefer
		var e := _lake_dist(Vector2(px, pz))
		if e < float(_lake.edge):
			y = lerpf(y, float(_lake.level) + 0.4, 1.0 - smoothstep(1.1, _lake.edge, e))
			y = lerpf(y, float(_lake.level) - 2.5, 1.0 - smoothstep(0.85, 1.1, e))
	if not _stream.is_empty():
		var s := _stream_pos(Vector2(px, pz))
		if absf(s.y) < 80.0 and absf(s.x) < 30.0:
			var out := 1.0 - smoothstep(55.0, 80.0, absf(s.y))
			if s.y > 0.0:
				y -= 0.22 * near * (1.0 - smoothstep(8.0, 30.0, absf(s.x))) * out
			y -= 1.0 * (1.0 - smoothstep(1.5, 5.0, absf(s.x))) * smoothstep(0.0, 8.0, x) * out
	if circuit:
		return circuit.shape(Vector2(px, pz), q, y)
	return coast.shape(Vector2(px, pz), q, y, x) if coast else y


## Hügel und Berge, beginnen erst weit neben der Strecke.
func _distant(p: Vector2, d: float) -> float:
	var h := (_hill.get_noise_2dv(p) * 0.6 + 0.45) * 75.0 * smoothstep(90.0, 480.0, d)
	for v: Array in _valleys:
		h *= smoothstep(0.5, 1.4, p.distance_to(v[0]) / float(v[1]))
	if not _outline.is_empty() and Geometry2D.is_point_in_polygon(p, _outline):
		h *= 0.2   # flacher Talboden
	var m := 0.0
	for pk: Array in _peaks:
		var t := 1.0 - p.distance_to(pk[0]) / float(pk[2])
		if t > 0.0:
			m = maxf(m, float(pk[1]) * pow(t, 1.25))
	if m > 0.0:
		m *= 0.72 + 0.34 * _ridge.get_noise_2dv(p)
	return h + m * smoothstep(220.0, 620.0, d)


func _height(px: float, pz: float, q: Dictionary) -> float:
	var far := _distant(Vector2(px, pz), q.dist)
	if coast:
		far *= coast.inland(Vector2(px, pz), q)
	elif circuit:
		far *= circuit.hills(Vector2(px, pz))
	return tb._terrain_height(px, pz, q) + far


## Bach (auch der Film auf der Fahrbahn) oder See
func water_at(p: Vector3) -> bool:
	if coast and coast.water_at(p):
		return true
	var p2 := _v2(p)
	if not _stream.is_empty():
		var s := _stream_pos(p2)
		if absf(s.x) < 2.6 and absf(s.y) < 62.0:
			return true
	return not _lake.is_empty() and p.y < float(_lake.level) + 0.3 and _lake_dist(p2) < 1.12


## 0..1: verschneit? Rund um die Schneestraße und oben auf den Bergen.
func _snowy(p: Vector2, q: Dictionary, h: float) -> float:
	if tb.def.has("desert"):
		return 0.0
	if tb.condition == "sturm":
		return 1.0
	if coast and coast.white:
		return 0.92
	var n := _dens.get_noise_2dv(p)
	if not tb.snowy:
		return smoothstep(230.0, 300.0, h + n * 50.0)   # nur die Gipfel
	var s := 0.0
	if q.surface == "snow" or q.get("stub", false):
		s = 1.0
	else:
		if float(q.dist) > 30.0:
			for k in _snow.size():
				if float(q.along) > _snow[k].y:
					s = maxf(s, 1.0 - smoothstep(0.0, 120.0, float(q.along) - _snow[k].y + n * 60.0))
				elif k > 0:
					s = maxf(s, 1.0 - smoothstep(0.0, 120.0, _snow[k].x - float(q.along) + n * 60.0))
	if not _probes.is_empty() and float(q.dist) > 40.0:
		s = lerpf(s, smoothstep(0.3, 0.7, _climate(p).y + n * 0.3), smoothstep(40.0, 180.0, q.dist))
	return maxf(s, smoothstep(135.0, 185.0, h + n * 50.0))


func _is_meadow(along: float) -> bool:
	for m: Array in tb.def.meadows:
		if along >= float(m[0]) and along <= float(m[1]):
			return true
	return false


func _meadow_mix(along: float) -> float:
	var w := 0.0
	for m: Array in tb.def.meadows:
		w = maxf(w, smoothstep(float(m[0]) - 40.0, float(m[0]) + 40.0, along) * (1.0 - smoothstep(float(m[1]) - 40.0, float(m[1]) + 40.0, along)))
	return w


# --- Fernes Gelände ----------------------------------------------------------

func build_far() -> void:
	# Grobe Kurve reicht hier und ist zehnmal schneller
	var curve := Curve3D.new()
	curve.bake_interval = 12.0
	for i in range(0, tb.points.size(), 12):
		curve.add_point(Vector3(tb.points[i].x, 0, tb.points[i].z))
	var box := Rect2(_v2(tb.points[0]), Vector2.ZERO)
	for p in tb.points:
		box = box.expand(_v2(p))
	_mid = _grid(box.grow(MID_REACH + MID), MID, 0.0, MID_REACH, curve)
	_far = _grid(box.grow(FAR_MARGIN), FAR, 0.0, INF, curve)
	_grid_mesh(_mid, "Hills", 50.0, 0.9, Vector2(38.0, 47.0) if _slope else Vector2(47.0, 60.0), true)
	_grid_mesh(_far, "Mountains", 248.0, 6.0, Vector2(262.0, 330.0), false)
	_far_forest()
	_flush()


func _query(p: Vector2, curve: Curve3D) -> Dictionary:
	var off := curve.get_closest_offset(Vector3(p.x, 0, p.y))
	var along := off / curve.get_baked_length() * tb.total_length
	var i := tb._index_at(along)
	var f := tb.forwards[i]
	var rel := p - _v2(tb.points[i])
	return {"dist": rel.length(), "height": tb.points[i].y, "along": along, "surface": tb.sample_surface[i],
		"half_width": tb.half_widths[i], "side": 1.0 if rel.dot(Vector2(-f.z, f.x)) >= 0.0 else -1.0}


## Farbe des mittleren und fernen Geländes, a = Schnee.
func ground_color(p: Vector2, q: Dictionary, h: float) -> Color:
	var snow := _snowy(p, q, h)
	var n := _dens.get_noise_2dv(p * 1.7)
	var meadow := clampf(0.35 + n * 1.2, 0.0, 1.0)
	meadow = lerpf(meadow, 0.85, _meadow_mix(q.along) * (1.0 - smoothstep(110.0, 200.0, q.dist)))
	var c := C_FOREST.lerp(C_MEADOW, meadow)
	c = c.lerp(C_ROCK, smoothstep(_tree_line - 30.0, _tree_line + 40.0, h + n * (25.0 if _slope else 60.0)))
	if coast:
		c = coast.ground(p, q, h, c)
	c = c.lerp(C_SNOW, snow)
	c.a = snow
	return c


static func grain(builder: TrackBuilder) -> ImageTexture:
	return builder._tex_noise(32, Color(0.90, 0.90, 0.90), 0.08, 41)


func _grid(box: Rect2, step: float, _from: float, reach: float, curve: Curve3D) -> Dictionary:
	var nx := ceili(box.size.x / step) + 1
	var nz := ceili(box.size.y / step) + 1
	var h := PackedFloat32Array()
	var dist := PackedFloat32Array()
	var col := PackedColorArray()
	curve.get_baked_length()
	var alps: bool = tb.def.has("alps")
	var desert: bool = tb.def.has("desert") and reach < INF
	var rows := tb.rows_in_parallel(nz, func(iz: int) -> Array:
		var rh := PackedFloat32Array()
		var rd := PackedFloat32Array()
		var rc := PackedColorArray()
		rh.resize(nx)
		rd.resize(nx)
		rc.resize(nx)
		var rb := PackedFloat32Array()
		rb.resize(nx if alps else 0)
		var rk := PackedByteArray()
		rk.resize(nx if desert else 0)
		for ix in nx:
			var p := box.position + Vector2(ix, iz) * step
			var q := _query(p, curve)
			# Nahe der Strecke genau rechnen (Seitenstraße, Naht zum feinen Raster)
			if float(q.dist) < 130.0:
				q = tb.nearest_any(p.x, p.y)
			rd[ix] = q.dist
			if float(q.dist) > reach + step * 2.0:
				continue
			rh[ix] = _height(p.x, p.y, q)
			rc[ix] = ground_color(p, q, rh[ix])
			if alps:
				rb[ix] = coast.bare(p, q)
			if desert:
				rk[ix] = coast.kind_at(p, q)
		return [rh, rd, rc, rb, rk])
	var grey := PackedFloat32Array()
	var kind := PackedByteArray()
	for r: Array in rows:
		h.append_array(r[0])
		dist.append_array(r[1])
		col.append_array(r[2])
		grey.append_array(r[3])
		kind.append_array(r[4])
	var out := {"box": box, "step": step, "nx": nx, "nz": nz, "h": h, "dist": dist, "col": col}
	if alps:
		out["bare"] = grey   # Anteil Fels, siehe grows_far()
	if desert:
		out["kind"] = kind   # Untergrund, siehe Desert.GROUND
	return out


## Netz aus allen Zellen, die weiter als `from` von der Strecke weg liegen. Am
## inneren Rand liegt es `sink` m tiefer, damit das feinere Gelände oben bleibt.
func _grid_mesh(g: Dictionary, n: String, from: float, sink: float, blend: Vector2, solid: bool) -> void:
	if g.has("kind"):   # Wüste: je Untergrund ein eigener Körper
		for k in Desert.GROUND.size():
			_grid_part(g, n + "_" + Desert.GROUND[k], from, sink, blend, solid, k, Desert.GROUND[k])
		return
	_grid_part(g, n, from, sink, blend, solid, -1, "mud")


func _grid_part(g: Dictionary, n: String, from: float, sink: float, blend: Vector2, solid: bool, only: int, surface: String) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var some := false
	var nx: int = g.nx
	var step: float = g.step
	var dist: PackedFloat32Array = g.dist
	var h: PackedFloat32Array = g.h
	var col: PackedColorArray = g.col
	var limit := MID_REACH if solid else INF
	for iz in int(g.nz) - 1:
		for ix in nx - 1:
			var ids := [iz * nx + ix, iz * nx + ix + 1, (iz + 1) * nx + ix, (iz + 1) * nx + ix + 1]
			var lo := INF
			var hi := 0.0
			for k: int in ids:
				lo = minf(lo, dist[k])
				hi = maxf(hi, dist[k])
			if hi < from or hi > limit or only >= 0 and g.kind[ids[0]] != only:
				continue
			some = true
			var v: Array[Vector3] = []
			for k: int in ids:
				var y := h[k] - sink * (1.0 - smoothstep(blend.x, blend.y, dist[k]))
				v.append(Vector3(g.box.position.x + (k % nx) * step, y, g.box.position.y + (k / nx) * step))
			for tri: Array in [[0, 1, 2], [1, 3, 2]]:
				var nrm := (v[tri[2]] - v[tri[0]]).cross(v[tri[1]] - v[tri[0]]).normalized()
				var c := (col[ids[tri[0]]] + col[ids[tri[1]]] + col[ids[tri[2]]]) / 3.0
				# Steile Wände zeigen Fels
				if not solid and nrm.y < 0.80:
					c = c.lerp(C_ROCK, smoothstep(0.80, 0.66, nrm.y) * 0.8)
				c.a = 1.0
				for t: int in tri:
					st.set_normal(nrm)
					st.set_color(c)
					st.set_uv(Vector2(v[t].x, v[t].z) / (12.0 if solid else 60.0))
					st.add_vertex(v[t])
	if not some:
		return
	var mesh := st.commit()
	var m := tb._mat(grain(tb), true)
	m.vertex_color_is_srgb = true
	mesh.surface_set_material(0, m)
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if solid:
		var body := tb._static_body(n + "Body", surface)
		body.add_child(mi)
		var cs := CollisionShape3D.new()
		cs.shape = mesh.create_trimesh_shape()
		body.add_child(cs)
	else:
		tb._gen.add_child(mi)


## [Höhe, Schnee 0..1, Abstand] aus einem Raster
func _sample(g: Dictionary, p: Vector2) -> Vector3:
	var u: Vector2 = (p - g.box.position) / float(g.step)
	var ix := clampi(int(u.x), 0, int(g.nx) - 2)
	var iz := clampi(int(u.y), 0, int(g.nz) - 2)
	var fx := u.x - ix
	var fz := u.y - iz
	var k: int = iz * int(g.nx) + ix
	var nx: int = g.nx
	var h: PackedFloat32Array = g.h
	return Vector3(lerpf(lerpf(h[k], h[k + 1], fx), lerpf(h[k + nx], h[k + nx + 1], fx), fz), g.col[k].a, g.dist[k])


# --- Wald -------------------------------------------------------------------

func _far_forest() -> void:
	if tb.def.has("desert"):
		return
	# Zwischen 30 und 280 m: einzelne Bäume
	var box: Rect2 = _mid.box
	var step := 10.5
	var y := box.position.y
	while y < box.end.y:
		var x := box.position.x
		while x < box.end.x:
			var p := Vector2(x + rng.randf_range(-4.5, 4.5), y + rng.randf_range(-4.5, 4.5))
			x += step
			var s := _sample(_mid, p)
			var lo := 40.0 if open else 52.0
			if s.z < lo or s.z > MID_REACH - 15.0:
				continue
			var dens := _dens.get_noise_2dv(p) + (0.12 if open else 0.25)
			if s.z < 60.0 or s.z < 170.0 and open:
				var q := tb.nearest_any(p.x, p.y)
				if float(q.dist) < lo:
					continue
				if q.surface == "snow" and s.z < 100.0 or _is_meadow(q.along) and s.z < 120.0:
					dens -= 0.42
				if _is_bare(q.along):
					dens -= 0.3
				if float(q.dist) < 60.0:
					s.x = tb._terrain_height(p.x, p.y, q)
			if _slope:
				dens -= 0.9 * smoothstep(_tree_line - 35.0, _tree_line + 10.0, s.x)
			if dens < 0.0 and rng.randf() > 0.05:
				continue
			if coast:
				var qc := tb.nearest(p.x, p.y)
				if coast.sea_dist(p, qc) > -9.0 or not grows(p, qc, s.x, 2.0) or rng.randf() > lerpf(coast.get_v("trees", qc.along), 0.7, smoothstep(90.0, 220.0, qc.dist)):
					continue
			elif not _spot_ok(p):
				continue
			if not grows_far(p, s.x, 2.0, _mid):
				continue
			var other: String = circuit.grove(p) if circuit else ""
			if other == "-":   # hier soll nichts wachsen
				continue
			if other != "":
				_tree(other, Vector3(p.x, s.x - 0.3, p.y), rng.randf_range(0.8, 1.3), false)
				continue
			_tree("snag" if coast and s.z < 90.0 and coast.get_v("snag", tb.nearest(p.x, p.y).along) > 0.5 else "far", Vector3(p.x, s.x - 0.8, p.y), rng.randf_range(0.75, 1.35), _snow_tree(p, s.y))
		y += step
	# Dahinter bis zur Baumgrenze: Baumgruppen
	box = (_far.box as Rect2).grow(-650.0)
	step = 38.0
	y = box.position.y
	while y < box.end.y:
		var x := box.position.x
		while x < box.end.x:
			var p := Vector2(x + rng.randf_range(-17, 17), y + rng.randf_range(-17, 17))
			x += step
			var s := _sample(_far, p)
			if coast:
				var qc := tb.nearest(p.x, p.y)
				if coast.sea_dist(p, qc) > -25.0 or not grows(p, qc, s.x, 9.0):
					continue
			if s.z < MID_REACH + 45.0 or s.x > _tree_line + rng.randf_range(-35, 25) or _dens.get_noise_2dv(p * 0.45) < -0.10:
				continue
			if not grows_far(p, s.x, 9.0, _far):
				continue
			_tree("clump", Vector3(p.x, s.x - 2.5, p.y), rng.randf_range(0.9, 1.5), _snow_tree(p, s.y))
		y += step


## Gebirge: Pflanzen stehen nur auf Grün, nie auf grauem Fels. q = nächste Stelle der Straße, room = Platz, den sie brauchen (m)
func grows(p: Vector2, q: Dictionary, h: float, room: float) -> bool:
	if coast == null or not tb.def.has("alps"):
		return true
	if _above_trees(p, h) or coast.on_wall(p, q):
		return false
	# ringsum: ein Stück quer und längs zur Straße, dafür reicht dieselbe Stelle
	var f := _v2(tb.forwards[tb._index_at(q.along)]).normalized()
	var out := Vector2(-f.y, f.x) * float(q.side)
	var e := q.duplicate()
	for k: float in [-room, room]:
		e.dist = maxf(float(q.dist) + k, 0.0)
		e.along = q.along
		if coast.on_wall(p + out * k, e):
			return false
		e.dist = q.dist
		e.along = clampf(float(q.along) + k, 0.0, tb.total_length)
		if coast.on_wall(p + f * k, e):
			return false
	return true


## Dasselbe weiter weg: dort zählt die Farbe des groben Netzes, die man sieht
func grows_far(p: Vector2, h: float, room: float, grid: Dictionary) -> bool:
	if not grid.has("bare"):
		return true
	if _above_trees(p, h):
		return false
	var grey: PackedFloat32Array = grid.bare
	var nx: int = grid.nx
	for o: Vector2 in [Vector2.ZERO, Vector2(room, 0), Vector2(-room, 0), Vector2(0, room), Vector2(0, -room)]:
		var u: Vector2 = (p + o - grid.box.position) / float(grid.step)
		var ix := clampi(int(u.x), 0, nx - 2)
		var iz := clampi(int(u.y), 0, int(grid.nz) - 2)
		var k := iz * nx + ix
		if lerpf(lerpf(grey[k], grey[k + 1], u.x - ix), lerpf(grey[k + nx], grey[k + nx + 1], u.x - ix), u.y - iz) > Alps.BARE:
			return false
	return true


func _above_trees(p: Vector2, h: float) -> bool:
	return smoothstep(_tree_line - 30.0, _tree_line + 40.0, h + _dens.get_noise_2dv(p * 1.7) * 25.0) > 0.35


## Verschneite und grüne Bäume mischen sich im Übergang.
func _snow_tree(p: Vector2, snow: float) -> bool:
	return tb.condition == "sturm" or coast and coast.white or tb.snowy and snow > clampf(0.5 + 1.1 * _dens.get_noise_2dv(p * 13.0), 0.05, 0.95)


func _spot_ok(p: Vector2) -> bool:
	if _lake_dist(p) < 1.12 or coast and coast.is_wet(p):
		return false
	for b: Array in _blocked:
		if p.distance_to(b[0]) < float(b[1]):
			return false
	return true


## Vor dem fernen Gelände: Häuser, Streckenrand, naher Wald.
func build_near() -> void:
	_make_meshes()
	if circuit:
		circuit.build()
		return
	# Platz für den Heuballen hinter dem Ziel
	var last := tb.points.size() - 1
	_blocked.append([_v2(tb.points[last] + tb.forwards[last] * 8.0), 19.0])
	if tb.service_park:
		_blocked.append([_v2(tb.service_park.position), 17.0])
	if not _lake.is_empty():
		_build_lake()
	if not _stream.is_empty():
		_build_stream()
	for e: Array in tb.def.houses:
		_house(e)
	if coast:
		coast.build(_meshes)
	for e: Array in tb.def.props:
		_prop(e)
	for e: Array in tb.def.fences:
		_fence(e)
	if _slope:
		_boulders()
	if open:
		_near_forest()
	_verge()


func _near_forest() -> void:
	var shape := CylinderShape3D.new()
	shape.radius = 0.32
	shape.height = 4.0
	var body := tb._static_body("Trees", "")
	body.set_meta("bendable", true)
	var birch: float = tb.def.get("birch", 0.0)   # zusätzlicher Anteil Laubbäume
	# Reihen nach Abstand zum Fahrbahnrand: [von, bis, Wahrscheinlichkeit]
	var rows := [[2.4, 5.0, 0.24], [5.5, 9.5, 0.50], [9.5, 15.0, 0.55], [15.0, 23.0, 0.62], [23.0, 32.0, 0.60], [32.0, 41.0, 0.55]]
	var d := 4.0
	while d < tb.total_length - 3.0:
		var i := tb._index_at(d)
		var k := tb.curvature[i]
		var snow := tb.sample_surface[i] == "snow"
		var meadow := _is_meadow(d)
		for side: float in [-1.0, 1.0]:
			# Kurvenaußenseite: etwas mehr Luft zum Verzeihen
			var room := 1.2 if absf(k) > 0.012 and signf(k) == side else 0.0
			for r: Array in rows:
				var chance: float = r[2]
				if snow:
					chance *= 0.0 if float(r[0]) < 5.0 else (0.12 if float(r[0]) < 20.0 else 0.4)
				elif meadow:
					chance *= 0.0 if float(r[0]) < 9.0 else (0.10 if float(r[0]) < 30.0 else 0.3)
				if _is_bare(d):
					chance *= 0.45 if float(r[0]) < 20.0 else 0.22
				if _slope:
					chance *= 1.0 - 0.85 * smoothstep(_tree_line - 35.0, _tree_line - 10.0, tb.points[i].y)
				if coast:
					chance *= 0.0 if tb.passed_twice(d) else coast.get_v("trees", d) * 1.4
				if rng.randf() > chance:
					continue
				var p := tb._point_at(d) + tb._right_at(i) * side * (tb.half_widths[i] + room + rng.randf_range(r[0], r[1])) \
					+ tb.forwards[i] * rng.randf_range(-2.0, 2.0)
				var p2 := _v2(p)
				if _dens.get_noise_2dv(p2 * 1.5) < -0.28 or not _spot_ok(p2):
					continue
				var q := tb.nearest_any(p.x, p.z)
				if float(q.dist) < float(q.half_width) + 2.3 or not tb._no_neighbor(p, 2.7) or not grows(p2, q, p.y, 1.4):
					continue
				p.y = tb._terrain_height(p.x, p.z, q) - 0.35
				var kind := "spruce"
				var roll := rng.randf()
				if float(r[0]) < 5.0:
					kind = "small" if roll < 0.45 else ("birch" if roll < 0.7 else "spruce")
				elif roll < 0.22:
					kind = "slim"
				elif roll < 0.36 + birch:
					kind = "birch"
				elif roll < 0.50 + birch:
					kind = "small"
				elif roll < 0.53 + birch:
					kind = "snag"
				if coast and coast.get_v("snag", d) > rng.randf():
					kind = "snag"
				var solid := float(q.dist) < SOLID_TREES
				_tree(kind, p, rng.randf_range(0.8, 1.25), _snow_tree(p2, 1.0 if q.get("stub", false) else tb.surface_mix(q.along, 45.0).r), solid)
				if solid:
					var cs := CollisionShape3D.new()
					cs.shape = shape
					cs.position = p + Vector3.UP * 2.0
					body.add_child(cs)
				tb.tree_positions.append(p)
		d += 3.4


func _tree(kind: String, p: Vector3, s: float, snowy: bool, bend := false) -> void:
	var key := kind + ("_snow" if snowy and _meshes.has(kind + "_snow") else "")
	var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.88, 1.18), s)), p)
	var v := rng.randf_range(0.78, 1.12)
	var idx := _add(key, xf, Color(v * rng.randf_range(0.94, 1.1), v, v * rng.randf_range(0.88, 1.04)))
	if bend:
		var col := Color(0.92, 0.95, 1.0) if snowy else Color(0.16, 0.34, 0.2)
		tb._bendables.append(tb._bend_record(p, [[_chunk_name(key, p), idx, xf]], null, col))


func _chunk_name(key: String, p: Vector3) -> String:
	var size := CHUNK * (6.0 if key.begins_with("clump") else 1.0)
	return "%s_%d_%d" % [key, floori(p.x / size), floori(p.z / size)]


func _add(key: String, xf: Transform3D, c := Color.WHITE) -> int:
	var n := _chunk_name(key, xf.origin)
	if not _buckets.has(n):
		_buckets[n] = [key, []]
	_buckets[n][1].append([xf, c])
	return _buckets[n][1].size() - 1


## Alles Gesammelte als MultiMeshes anlegen, je Kachel eines (wird einzeln ausgeblendet).
func _flush() -> void:
	var root := Node3D.new()
	root.name = "Landscape"
	tb._gen.add_child(root)
	for n: String in _buckets:
		var key: String = _buckets[n][0]
		var list: Array = _buckets[n][1]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _meshes[key]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i][0])
			mm.set_instance_color(i, list[i][1])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = n
		mmi.multimesh = mm
		if key.begins_with("far") or key.begins_with("clump") or key.begins_with("tuft"):
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if key.begins_with("tuft"):
			mmi.visibility_range_end = 130.0 + CHUNK * 0.7
		root.add_child(mmi)
		tb._mm_by_name[n] = mm
	_buckets.clear()


# --- Formen -----------------------------------------------------------------

func _make_meshes() -> void:
	var trunk := tb._mat(tb._tex_noise(16, Color(0.36, 0.25, 0.16), 0.10, 7), true)
	var bark := tb._mat(_tex_birch(), true)
	var green := tb._mat(tb._tex_crown(false), true)
	var white := tb._mat(tb._tex_crown(true), true)
	var leaf := tb._mat(tb._tex_noise(16, Color(0.52, 0.55, 0.20), 0.09, 43), true)
	var gold := tb._mat(tb._tex_noise(16, Color(0.74, 0.70, 0.66), 0.10, 44), true)
	for w: Array in [["", green], ["_snow", white]]:
		var m: Material = w[1]
		# [Radius unten, Höhe, Unterkante] je Kegel
		_meshes["spruce" + w[0]] = _conifer(0.34, 3.4, [[2.9, 4.6, 2.0], [2.4, 4.4, 4.6], [1.8, 4.0, 7.3], [1.15, 3.6, 10.0]], 7, trunk, m)
		_meshes["slim" + w[0]] = _conifer(0.30, 5.0, [[2.0, 4.6, 3.6], [1.75, 4.6, 6.6], [1.4, 4.4, 9.8], [1.05, 4.2, 12.9], [0.65, 3.6, 15.8]], 6, trunk, m)
		_meshes["small" + w[0]] = _conifer(0.20, 1.6, [[1.5, 3.2, 0.9], [1.05, 2.8, 2.9]], 6, trunk, m)
		_meshes["far" + w[0]] = _conifer(0.0, 0.0, [[2.8, 7.5, 0.8], [1.8, 7.5, 6.6]], 5, trunk, m)
		var cl := SurfaceTool.new()
		cl.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 7:
			var a := k * 2.4
			var r := 4.0 + 4.6 * sqrt(float(k))
			cl.append_from(_cone(4.6, 14.0 + (k * 5) % 7, 4), 0, Transform3D(Basis(), Vector3(cos(a) * r, 7.0, sin(a) * r)))
		var cm := cl.commit()
		cm.surface_set_material(0, m)
		_meshes["clump" + w[0]] = cm
	for w: Array in [["", leaf], ["_snow", gold]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var ball := SphereMesh.new()
		ball.radius = 1.0
		ball.height = 2.0
		ball.radial_segments = 6
		ball.rings = 3
		for b: Array in [[0.0, 6.4, 0.0, 2.1, 2.3], [1.0, 5.0, 0.5, 1.5, 1.5], [-0.9, 5.4, -0.6, 1.5, 1.6], [0.1, 8.6, 0.1, 1.35, 1.7]]:
			st.append_from(ball, 0, Transform3D(Basis().scaled(Vector3(b[3], b[4], b[3])), Vector3(b[0], b[1], b[2])))
		_meshes["birch" + w[0]] = _with_trunk(st, w[1], 0.17, 6.0, bark)
	var sn := SurfaceTool.new()
	sn.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b: Array in [[0.9, 4.2, 0.9], [-0.8, 5.4, -1.0], [0.6, 6.3, 0.8]]:
		var br := BoxMesh.new()
		br.size = Vector3(1.6, 0.1, 0.1)
		sn.append_from(br, 0, Transform3D(Basis(Vector3.BACK, b[2] * 0.5).rotated(Vector3.UP, b[1]), Vector3(b[0] * 0.6, b[1], 0)))
	_meshes["snag"] = _with_trunk(sn, trunk, 0.26, 8.0, trunk)
	if coast and tb.def.has("alps"):   # Latschen und Büsche am Hang
		var shrub := tb._mat(tb._tex_noise(16, Color(0.27, 0.40, 0.19), 0.09, 45), true)
		for w: Array in [["", shrub], ["_snow", tb._mat(tb._tex_noise(16, Color(0.78, 0.85, 0.92), 0.15, 46), true)]]:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var ball := SphereMesh.new()
			ball.radius = 1.0
			ball.height = 2.0
			ball.radial_segments = 6
			ball.rings = 3
			for b: Array in [[0.0, 0.45, 0.0, 0.95, 0.75], [0.8, 0.3, 0.35, 0.65, 0.5], [-0.65, 0.35, -0.45, 0.7, 0.55]]:
				st.append_from(ball, 0, Transform3D(Basis().scaled(Vector3(b[3], b[4], b[3])), Vector3(b[0], b[1], b[2])))
			var mesh := st.commit()
			mesh.surface_set_material(0, w[1])
			_meshes["bush" + w[0]] = mesh
	for t: Array in [["tuft", Color(0.42, 0.50, 0.20), 1.1], ["tuft_fern", Color(0.24, 0.42, 0.17), 1.3], ["tuft_dry", Color(0.66, 0.56, 0.32), 1.0]]:
		var m := tb._mat(_tex_tuft(t[1], t[0] == "tuft_fern"), true)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if tb.def.has("desert"):   # auf hellem Sand wäre die Rückseite schwarz
			m.backlight_enabled = true
			m.backlight = Color(0.75, 0.75, 0.75)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for a in [0.3, 0.3 + PI / 2.0]:
			var x: Vector3 = Vector3(cos(a), 0, sin(a)) * float(t[2]) * 0.5
			var u := Vector3.UP * float(t[2]) * 0.62
			for v: Array in [[-x, 0, 1], [x, 1, 1], [x + u, 1, 0], [-x, 0, 1], [x + u, 1, 0], [-x + u, 0, 0]]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(v[1], v[2]))
				st.add_vertex(v[0])
		var mesh := st.commit()
		mesh.surface_set_material(0, m)
		_meshes[t[0]] = mesh


func _cone(r: float, h: float, seg: int) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	c.radial_segments = seg
	c.rings = 0
	c.cap_top = false
	return c


func _conifer(tr: float, th: float, cones: Array, seg: int, trunk: Material, crown: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in cones.size():
		var c: Array = cones[k]
		st.append_from(_cone(c[0], c[1], seg), 0, Transform3D(Basis(Vector3.UP, k * 0.5), Vector3(0, float(c[2]) + float(c[1]) * 0.5, 0)))
	if tr <= 0.0:
		var m := st.commit()
		m.surface_set_material(0, crown)
		return m
	return _with_trunk(st, crown, tr, th, trunk)


func _with_trunk(crown_st: SurfaceTool, crown: Material, r: float, h: float, trunk: Material) -> ArrayMesh:
	var mesh := crown_st.commit()
	mesh.surface_set_material(0, crown)
	var c := CylinderMesh.new()
	c.top_radius = r * 0.7
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 5
	c.rings = 0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(c, 0, Transform3D(Basis(), Vector3(0, h * 0.5, 0)))
	st.commit(mesh)
	mesh.surface_set_material(1, trunk)
	return mesh


func _tex_birch() -> ImageTexture:
	var r := tb._px_rng(47)
	var img := Image.create(8, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 8:
			img.set_pixel(x, y, tb._vary(Color(0.86, 0.85, 0.80) if r.randf() > 0.2 else Color(0.2, 0.19, 0.18), r, 0.04))
	return tb._img_tex(img)


func _tex_tuft(base: Color, fern: bool) -> ImageTexture:
	var r := tb._px_rng(53 + int(base.r * 100.0))
	var img := Image.create(16, 10, false, Image.FORMAT_RGBA8)
	img.fill(Color(base.r, base.g, base.b, 0.0))
	for b in (9 if fern else 11):
		var x := r.randf_range(3.0, 13.0)
		var lean := (x - 8.0) * (0.16 if fern else 0.07) + r.randf_range(-0.1, 0.1)
		var h := r.randi_range(5, 10)
		for y in h:
			var px := clampi(int(x + lean * y), 0, 15)
			img.set_pixel(px, 9 - y, Color(tb._vary(base * (0.75 + 0.05 * y), r, 0.05), 1.0))
			if fern and y > 2 and px < 15:
				img.set_pixel(px + 1, 9 - y, Color(tb._vary(base, r, 0.05), 1.0))
	return tb._img_tex(img)


# --- Streckenrand -------------------------------------------------------------

## Gras, Farn und trockene Halme neben der Fahrbahn (nur Optik).
func _verge() -> void:
	var d := 2.0
	while d < tb.total_length - 2.0:
		var i := tb._index_at(d)
		var surf := tb.sample_surface[i] if tb.snowy else "gravel"
		if tb.condition == "sturm" or coast and coast.white:
			surf = "snow"
		for side: float in [-1.0, 1.0]:
			for k in (1 if surf == "snow" else 3):
				if surf == "snow" and rng.randf() > 0.35:
					continue
				if coast and (tb.passed_twice(d) or rng.randf() > coast.get_v("tufts", d)):
					continue
				var lat := tb.half_widths[i] + 1.15 + 9.0 * pow(rng.randf(), 1.8)
				var p := tb._point_at(d) + tb._right_at(i) * side * lat + tb.forwards[i] * rng.randf_range(-1.0, 1.0)
				var q := tb.nearest_any(p.x, p.z)
				if float(q.dist) < float(q.half_width) + 1.05 or not _spot_ok(_v2(p)) or coast and coast.on_wall(_v2(p), q):
					continue
				p.y = tb._terrain_height(p.x, p.z, q) - 0.06
				var kind := "tuft_dry" if surf == "snow" or rng.randf() < 0.12 else ("tuft_fern" if rng.randf() < 0.35 and not _is_meadow(d) else "tuft")
				var s := rng.randf_range(0.65, 1.35)
				var v := rng.randf_range(0.8, 1.1)
				var tall := s
				if coast and rng.randf() < coast.get_v("dry", d):
					kind = "tuft_dry"
					tall = s * (1.0 + coast.get_v("snag", d) * rng.randf())   # Schilf im Moor
				_add(kind, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, tall, s)), p), Color(v, v, v))
		d += 2.0


func _water(color: Color, alpha: float) -> StandardMaterial3D:
	var m := tb._mat(tb._tex_noise(32, color, 0.035, 81))
	m.roughness = 0.2
	m.metallic = 0.25
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = alpha
	return m


func _water_mesh(n: String, st: SurfaceTool, m: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = st.commit()
	mi.mesh.surface_set_material(0, m)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tb._gen.add_child(mi)


func _build_lake() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c: Vector2 = _lake.c
	var ring := func(k: int) -> Vector2:
		var a := TAU * k / 40.0
		return c + (_lake.f * cos(a) * float(_lake.rx) + _lake.r * sin(a) * float(_lake.ry)) * 1.12
	for k in 40:
		for p: Vector2 in [c, ring.call(k), ring.call(k + 1)]:
			st.set_normal(Vector3.UP)
			st.set_uv(p / 16.0)
			st.add_vertex(Vector3(p.x, _lake.level, p.y))
	var m := _water(Color(0.20, 0.38, 0.50), 1.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_water_mesh("Lake", st, m)


## Bach quer über die Strecke: auf der Fahrbahn nur ein flacher Film (reine Optik).
func _build_stream() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = []
	for k in range(-34, 35):
		var across := k * 2.0
		var p: Vector2 = _stream.c + _stream.r * across + _stream.f * _stream_bend(across)
		var q := tb.nearest_any(p.x, p.y)
		var x := float(q.dist) - float(q.half_width) - tb.SHOULDER - tb.flat_beyond
		var y := tb._terrain_height(p.x, p.y, q) + lerpf(0.10, 0.45, smoothstep(0.0, 8.0, x))
		var w := lerpf(2.6, 2.1, smoothstep(0.0, 8.0, x)) * (1.0 - smoothstep(56.0, 70.0, absf(across)))
		rows.append([p - _stream.f * w, p + _stream.f * w, y])
		if absf(across) > 5.0:
			_blocked.append([p, 3.2])
	for k in rows.size() - 1:
		var a: Array = rows[k]
		var b: Array = rows[k + 1]
		for v: Array in [[a[0], a[2]], [b[0], b[2]], [a[1], a[2]], [a[1], a[2]], [b[0], b[2]], [b[1], b[2]]]:
			st.set_normal(Vector3.UP)
			st.set_uv((v[0] as Vector2) / 6.0)
			st.add_vertex(Vector3(v[0].x, v[1], v[0].y))
	var m := _water(Color(0.30, 0.52, 0.64), 0.8)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_water_mesh("Stream", st, m)


func _site(d: float, side: float, lat: float) -> Transform3D:
	var i := tb._index_at(d)
	var p := tb._point_at(d) + tb._right_at(i) * side * lat
	p.y = tb.terrain_height_at(p.x, p.z)
	# -Z zeigt zur Straße
	return Transform3D(Basis.looking_at(-tb._right_at(i) * side, Vector3.UP), p)


func _box(root: Node3D, c: Vector3, s: Vector3, m: Material) -> void:
	var b := BoxMesh.new()
	b.size = s
	b.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.position = c
	root.add_child(mi)


func _roof(root: Node3D, y: float, s: Vector3, m: Material) -> void:
	var b := PrismMesh.new()
	b.size = s
	b.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.position = Vector3(0, y + s.y * 0.5, 0)
	root.add_child(mi)


func _solid(xf: Transform3D, c: Vector3, s: Vector3) -> void:
	var body := tb._static_body("Building", "")
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = s
	cs.shape = b
	cs.transform = xf * Transform3D(Basis(), c)
	body.add_child(cs)


func _house(e: Array) -> void:
	var xf := _site(e[0], e[1], e[2])
	var kind: String = e[3]
	var snow := tb.snowy and tb.surface_at(e[0]) == "snow" or tb.condition == "sturm"
	var root := Node3D.new()
	root.name = "House"
	root.transform = xf
	tb._gen.add_child(root)
	var wood := tb._mat(tb._tex_noise(16, Color(0.36, 0.25, 0.17), 0.05, 61))
	var plaster := tb._mat(tb._tex_noise(16, [Color(0.88, 0.85, 0.78), Color(0.80, 0.70, 0.52), Color(0.72, 0.78, 0.76)][rng.randi_range(0, 2)], 0.03, 62))
	var tiles := tb._mat(tb._tex_noise(16, Color(0.88, 0.91, 0.97) if snow else Color(0.52, 0.22, 0.16), 0.05, 63))
	var glass := tb._mat(tb._tex_noise(4, Color(0.95, 0.80, 0.42) if rng.randf() < 0.6 else Color(0.20, 0.24, 0.32), 0.03, 64))
	var stone := tb._mat(tb._tex_noise(16, Color(0.48, 0.47, 0.46), 0.08, 65))
	var w := 9.0
	var l := 11.0
	match kind:
		"house":
			_box(root, Vector3(0, 1.3, 0), Vector3(w, 5.0, l), plaster)
			_box(root, Vector3(0, 4.9, 0), Vector3(w + 0.1, 2.2, l + 0.1), wood)
			_roof(root, 6.0, Vector3(w + 1.6, 3.8, l + 1.6), tiles)
			_box(root, Vector3(1.8, 8.6, 2.0), Vector3(0.9, 2.6, 0.9), stone)
			for sz: float in [-1.0, 1.0]:
				_box(root, Vector3(0, 1.0, sz * (l * 0.5 + 0.03)), Vector3(1.2, 2.2, 0.1), wood)
				for x in [-2.8, 2.8]:
					_box(root, Vector3(x, 1.9, sz * (l * 0.5 + 0.03)), Vector3(1.2, 1.2, 0.1), glass)
					_box(root, Vector3(x * 0.6, 5.0, sz * (l * 0.5 + 0.08)), Vector3(1.0, 1.1, 0.1), glass)
			for sx: float in [-1.0, 1.0]:
				for z in [-3.2, 0.0, 3.2]:
					_box(root, Vector3(sx * (w * 0.5 + 0.03), 1.9, z), Vector3(0.1, 1.2, 1.2), glass)
			_solid(xf, Vector3(0, 2.5, 0), Vector3(w, 7.0, l))
		"barn":
			w = 10.0
			l = 15.0
			_box(root, Vector3(0, 0.0, 0), Vector3(w + 0.2, 2.4, l + 0.2), stone)
			_box(root, Vector3(0, 2.8, 0), Vector3(w, 4.6, l), wood)
			_roof(root, 5.1, Vector3(w + 1.8, 4.4, l + 1.4), tiles)
			for sz: float in [-1.0, 1.0]:
				_box(root, Vector3(0, 1.9, sz * (l * 0.5 + 0.12)), Vector3(3.8, 3.8, 0.1), tb._mat(tb._tex_noise(8, Color(0.24, 0.16, 0.11), 0.03, 66)))
			_solid(xf, Vector3(0, 2.0, 0), Vector3(w, 6.4, l))
		"hut":
			w = 5.0
			l = 6.0
			_box(root, Vector3(0, 0.9, 0), Vector3(w, 3.8, l), wood)
			_roof(root, 2.8, Vector3(w + 1.4, 2.2, l + 1.2), tb._mat(tb._tex_noise(16, Color(0.24, 0.30, 0.18), 0.05, 67)))
			_box(root, Vector3(0, 1.0, -l * 0.5 - 0.03), Vector3(1.1, 2.0, 0.1), stone)
			_box(root, Vector3(1.6, 1.4, -l * 0.5 - 0.03), Vector3(0.9, 0.8, 0.1), glass)
			_solid(xf, Vector3(0, 0.9, 0), Vector3(w, 3.8, l))
		"church":
			w = 9.0
			l = 16.0
			_box(root, Vector3(0, 2.5, 0), Vector3(w, 9.0, l), plaster)
			_roof(root, 7.0, Vector3(w + 1.0, 6.0, l + 0.8), tiles)
			_box(root, Vector3(0, 8.0, -l * 0.5 - 2.2), Vector3(5.0, 20.0, 5.0), plaster)
			for x in [-2.53, 2.53]:
				_box(root, Vector3(x, 15.2, -l * 0.5 - 2.2), Vector3(0.1, 2.0, 1.2), wood)
			_box(root, Vector3(0, 15.2, -l * 0.5 - 4.73), Vector3(1.2, 2.0, 0.1), wood)
			var spire := MeshInstance3D.new()
			spire.mesh = _cone(4.1, 12.0, 4)
			(spire.mesh as CylinderMesh).material = tb._mat(tb._tex_noise(16, Color(0.27, 0.34, 0.36), 0.04, 68))
			spire.transform = Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(0, 24.0, -l * 0.5 - 2.2))
			root.add_child(spire)
			for z in [-4.5, 0.0, 4.5]:
				for sx: float in [-1.0, 1.0]:
					_box(root, Vector3(sx * (w * 0.5 + 0.03), 3.6, z), Vector3(0.1, 3.0, 1.1), glass)
			_solid(xf, Vector3(0, 4.0, -2.0), Vector3(w, 12.0, l + 4.0))
	_blocked.append([_v2(xf.origin), maxf(w, l) * 0.5 + 4.5])
	tb._reserved.append(xf.origin)


func _prop(e: Array) -> void:
	var xf := _site(e[0], e[1], e[2])
	var root := Node3D.new()
	root.name = "Prop"
	root.transform = xf
	tb._gen.add_child(root)
	if e[3] == "logs":
		# Holzpolter, längs zur Strecke
		var bark := tb._mat(tb._tex_noise(16, Color(0.40, 0.28, 0.18), 0.08, 71))
		var log_mesh := CylinderMesh.new()
		log_mesh.top_radius = 0.3
		log_mesh.bottom_radius = 0.3
		log_mesh.height = 6.0
		log_mesh.radial_segments = 7
		log_mesh.rings = 0
		log_mesh.material = bark
		var cut := CylinderMesh.new()
		cut.top_radius = 0.24
		cut.bottom_radius = 0.24
		cut.height = 6.05
		cut.radial_segments = 7
		cut.rings = 0
		cut.material = tb._mat(tb._tex_noise(8, Color(0.80, 0.64, 0.40), 0.05, 72))
		for row in 3:
			for k in 5 - row:
				for m: Mesh in [log_mesh, cut]:
					var mi := MeshInstance3D.new()
					mi.mesh = m
					mi.transform = Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(rng.randf_range(-0.25, 0.25) if m == log_mesh else 0.0, 0.3 + row * 0.53, (k - (4 - row) * 0.5) * 0.62))
					if m == cut:
						mi.position.x = (root.get_child(root.get_child_count() - 1) as Node3D).position.x
					root.add_child(mi)
		_solid(xf, Vector3(0, 0.8, 0), Vector3(6.0, 1.7, 3.0))
		_blocked.append([_v2(xf.origin), 4.6])
	else:
		# Hochsitz
		var wood := tb._mat(tb._tex_noise(8, Color(0.42, 0.31, 0.20), 0.06, 73))
		for x in [-0.9, 0.9]:
			for z in [-0.9, 0.9]:
				_box(root, Vector3(x, 2.2, z), Vector3(0.16, 5.0, 0.16), wood)
		_box(root, Vector3(0, 4.7, 0), Vector3(2.2, 0.15, 2.2), wood)
		_box(root, Vector3(0, 5.2, -1.0), Vector3(2.2, 0.9, 0.1), wood)
		for x in [-1.05, 1.05]:
			_box(root, Vector3(x, 5.5, 0), Vector3(0.1, 1.5, 2.1), wood)
		_box(root, Vector3(0, 6.9, 0), Vector3(2.7, 0.14, 2.7), wood)
		for y in range(1, 9):
			_box(root, Vector3(0, y * 0.52, 1.15), Vector3(0.8, 0.08, 0.08), wood)
		_solid(xf, Vector3(0, 2.2, 0), Vector3(2.0, 5.0, 2.0))
		_blocked.append([_v2(xf.origin), 3.4])
	tb._reserved.append(xf.origin)


## Weidezaun: Pfosten mit zwei Latten.
func _fence(e: Array) -> void:
	var wood := tb._mat(tb._tex_noise(8, Color(0.46, 0.37, 0.26), 0.07, 74))
	var post := BoxMesh.new()
	post.size = Vector3(0.16, 1.4, 0.16)
	post.material = wood
	var rail := BoxMesh.new()
	rail.size = Vector3(0.06, 0.14, 1.0)
	rail.material = wood
	var posts: Array[Transform3D] = []
	var rails: Array[Transform3D] = []
	var body := tb._static_body("Fence", "")
	var prev := Vector3.INF
	var d: float = e[0]
	while d <= float(e[1]):
		var i := tb._index_at(d)
		var p := tb._point_at(d) + tb._right_at(i) * float(e[2]) * (tb.half_widths[i] + 6.5)
		d += 3.5
		if not _spot_ok(_v2(p)):
			prev = Vector3.INF
			continue
		p.y = tb.terrain_height_at(p.x, p.z)
		posts.append(Transform3D(Basis(), p + Vector3.UP * 0.5))
		tb._reserved.append(p)
		if prev != Vector3.INF:
			var b := Basis.looking_at(p - prev, Vector3.UP)
			var len := p.distance_to(prev)
			for y in [0.55, 1.0]:
				rails.append(Transform3D(b.scaled_local(Vector3(1, 1, len)), (p + prev) * 0.5 + Vector3.UP * y))
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(0.2, 1.4, len)
			cs.shape = bs
			cs.transform = Transform3D(b, (p + prev) * 0.5 + Vector3.UP * 0.6)
			body.add_child(cs)
		prev = p
	var n := "%d" % int(e[0])
	tb._multimesh("FencePosts" + n, post, posts)
	tb._multimesh("FenceRails" + n, rail, rails)

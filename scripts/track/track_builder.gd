@tool
class_name TrackBuilder
extends Node3D
## Baut die Teststrecke vollständig prozedural auf (zur Laufzeit in _ready und
## im Editor über @tool). Die erzeugten Knoten liegen unter "Generated" und
## haben keinen Owner, werden also nicht in die .tscn gespeichert.
##
## Aufbau: Mittellinie aus LAYOUT (Länge, Richtungsänderung, Untergrund, Höhe)
## -> Fahrbahn-Ribbons je Untergrund-Abschnitt (StaticBody3D mit
## metadata/surface) -> Gelände als Höhenfeld (Höhe abhängig vom Abstand zur
## Mittellinie) -> Bäume, Felsen, Strohballen, Zuschauer, Banner.
##
## Koordinaten: alles lokal zum TestTrack-Knoten. Start bei (0,0,0),
## Fahrtrichtung am Start = -Z.

const HALF_WIDTH := 3.25          ## halbe Fahrbahnbreite (6,5 m)
const SHOULDER := 1.0             ## Bankett je Seite
const STEP := 1.0                 ## Abstand der Mittellinien-Punkte
const GRID := 2.5                 ## Rasterweite des Geländes
const TERRAIN_REACH := 55.0       ## Gelände reicht so weit neben die Mittellinie
const MAX_TREES := 290
const SEED := 1986
const TREE_MIN_CENTER_DIST := HALF_WIDTH + SHOULDER + 0.6

## Ein Eintrag = [Länge m, Richtungsänderung Grad (+ = links), Untergrund, Höhe am Ende m]
## Die Krümmung steigt in jedem Eintrag sinusförmig an und fällt wieder ab.
const LAYOUT := [
	# --- Schotter: Einrollen, mittlere Kurven ---
	[70.0, 0.0, "gravel", 0.0],
	[80.0, -40.0, "gravel", 1.5],
	[50.0, 0.0, "gravel", 3.0],
	[90.0, 60.0, "gravel", 4.5],
	[40.0, 0.0, "gravel", 5.0],
	[70.0, -35.0, "gravel", 5.5],
	[80.0, 45.0, "gravel", 6.0],
	[50.0, 0.0, "gravel", 5.5],
	# --- Matsch: Kehren und eine Haarnadel ---
	[30.0, 0.0, "mud", 4.5],
	[45.0, 90.0, "mud", 3.0],
	[40.0, 0.0, "mud", 2.0],
	[45.0, -100.0, "mud", 1.0],
	[45.0, 0.0, "mud", 0.5],
	[55.0, 180.0, "mud", 0.0],      # Haarnadel links
	[60.0, -20.0, "mud", -1.0],     # Ausfahrt leicht öffnend
	[45.0, -55.0, "mud", -1.5],
	[40.0, 0.0, "mud", -1.0],
	[45.0, 60.0, "mud", 0.0],
	[35.0, 0.0, "mud", 0.5],
	# --- Schnee: schnelle Wechselkurven, eine Kuppe ---
	[40.0, 0.0, "snow", 1.0],
	[55.0, -40.0, "snow", 1.5],
	[60.0, 50.0, "snow", 2.0],
	[60.0, -50.0, "snow", 2.0],
	[55.0, 40.0, "snow", 2.5],
	[30.0, 0.0, "snow", 3.0],
	[40.0, 0.0, "snow", 7.5],       # Kuppe hinauf
	[35.0, 0.0, "snow", 4.0],       # Kuppe hinab
	[60.0, -30.0, "snow", 3.5],
	[60.0, 35.0, "snow", 3.0],
	[40.0, 0.0, "snow", 3.0],
	# --- Schotter ins Ziel ---
	[70.0, -30.0, "gravel", 2.5],
	[130.0, 0.0, "gravel", 2.0],
]
const HAIRPIN_SEGMENT := 13
const CREST_SEGMENT := 25

const SPAWN_DIST := 8.0
const START_DIST := 20.0
const FINISH_BEFORE_END := 20.0

@export var rebuild_now: bool = false:
	set(value):
		rebuild_now = false
		if value and is_inside_tree():
			build()

# --- Öffentliche Daten (nach build() gefüllt) ---
var points := PackedVector3Array()      ## Mittellinie (lokal, mit Höhe)
var forwards := PackedVector3Array()    ## Tangente je Punkt (3D, normiert)
var dists := PackedFloat32Array()       ## Lauflänge je Punkt
var curvature := PackedFloat32Array()   ## Krümmung je Punkt (+ = links)
var sample_surface := PackedStringArray()
var segment_start := PackedFloat32Array()
var sections: Array[Dictionary] = []    ## {surface, start_index, end_index, start_dist, end_dist}
var tree_positions := PackedVector3Array()
var rock_positions := PackedVector3Array()
var obstacle_positions := PackedVector3Array()  ## Strohballen, Bannerpfosten
var total_length := 0.0
var start_dist := START_DIST
var finish_dist := 0.0

var _flat_curve: Curve3D
var _noise: FastNoiseLite
var _rng: RandomNumberGenerator
var _gen: Node3D
var _mats := {}
var _reserved: Array[Vector3] = []


func _ready() -> void:
	build()


# =====================================================================
# Öffentliche Abfragen
# =====================================================================

func get_length() -> float:
	return total_length


## Lauflänge (m) des nächstgelegenen Punktes der Mittellinie zu einer Weltposition.
func project_distance(world_pos: Vector3) -> float:
	var p := to_local(world_pos)
	return _flat_curve.get_closest_offset(Vector3(p.x, 0.0, p.z))


## Transform auf der Mittellinie bei Lauflänge d (lokal, -Z = Fahrtrichtung, waagerecht).
func transform_at(d: float) -> Transform3D:
	var i := _index_at(d)
	var f := forwards[i]
	var flat := Vector3(f.x, 0.0, f.z).normalized()
	return Transform3D(Basis.looking_at(flat, Vector3.UP), _point_at(d))


func surface_at(d: float) -> String:
	return sample_surface[_index_at(d)]


## Nächster Mittellinienpunkt: {dist, height, side (+1 rechts / -1 links), along, index, surface}
func nearest(px: float, pz: float) -> Dictionary:
	var q := Vector3(px, 0.0, pz)
	var off := _flat_curve.get_closest_offset(q)
	var cp := _flat_curve.sample_baked(off)
	var i := _index_at(off)
	var f := forwards[i]
	var right := Vector2(-f.z, f.x)
	var rel := Vector2(px - cp.x, pz - cp.z)
	return {
		"dist": rel.length(),
		"height": _height_from_dist(off),
		"side": 1.0 if rel.dot(right) >= 0.0 else -1.0,
		"along": off,
		"index": i,
		"surface": sample_surface[i],
	}


## Höhe des Geländes an (px, pz) – identisch zur Mesh-Erzeugung (bis auf Dreiecks-Interpolation).
func terrain_height_at(px: float, pz: float) -> float:
	return _terrain_height(px, pz, nearest(px, pz))


# =====================================================================
# Aufbau
# =====================================================================

func build() -> void:
	var t0 := Time.get_ticks_msec()
	if _gen != null and is_instance_valid(_gen):
		_gen.free()
	_gen = Node3D.new()
	_gen.name = "Generated"
	add_child(_gen)

	_rng = RandomNumberGenerator.new()
	_rng.seed = SEED
	_noise = FastNoiseLite.new()
	_noise.seed = SEED
	_noise.frequency = 0.035
	_noise.fractal_octaves = 3
	tree_positions.clear()
	rock_positions.clear()
	obstacle_positions.clear()
	_reserved.clear()

	_compute_centerline()
	_build_materials()
	_build_road()
	_build_terrain()
	_place_markers()
	_build_banners()
	_build_spectator_zones()
	_build_hay_bales()
	_build_rocks()
	_build_trees()
	if not Engine.is_editor_hint():
		print("TrackBuilder: Strecke %.0f m in %d ms aufgebaut (%d Bäume)." % [
			total_length, Time.get_ticks_msec() - t0, tree_positions.size()])


# ---------------------------------------------------------------------
# Mittellinie
# ---------------------------------------------------------------------

func _compute_centerline() -> void:
	points.clear()
	forwards.clear()
	dists.clear()
	curvature.clear()
	sample_surface.clear()
	segment_start.clear()
	sections.clear()

	var flat: Array[Vector2] = [Vector2.ZERO]
	var dl: Array[float] = [0.0]
	var kd := PackedFloat32Array([0.0])
	var kh := PackedFloat32Array([0.0])
	sample_surface.append(LAYOUT[0][2])
	curvature.append(0.0)
	var x := 0.0
	var z := 0.0
	var a := 0.0
	var d := 0.0
	for seg: Array in LAYOUT:
		segment_start.append(d)
		var length: float = seg[0]
		var turn := deg_to_rad(seg[1])
		var n := maxi(1, roundi(length / STEP))
		var ds := length / n
		for k in n:
			var t := (k + 0.5) / n
			var kappa := turn / length * (1.0 - cos(TAU * t))
			a += kappa * ds
			x += -sin(a) * ds
			z += -cos(a) * ds
			d += ds
			flat.append(Vector2(x, z))
			dl.append(d)
			sample_surface.append(seg[2])
			curvature.append(kappa)
		kd.append(d)
		kh.append(seg[3])
	total_length = d
	finish_dist = total_length - FINISH_BEFORE_END

	for i in flat.size():
		dists.append(dl[i])
		points.append(Vector3(flat[i].x, _hermite(dl[i], kd, kh), flat[i].y))
	for i in points.size():
		var i0 := maxi(i - 1, 0)
		var i1 := mini(i + 1, points.size() - 1)
		forwards.append((points[i1] - points[i0]).normalized())

	_heights_kd = kd
	_heights_kh = kh

	# Flache Kurve für schnelle Nächster-Punkt-Abfragen (C++-seitig).
	_flat_curve = Curve3D.new()
	_flat_curve.bake_interval = 1.0
	for p in points:
		_flat_curve.add_point(Vector3(p.x, 0.0, p.z))

	# Abschnitte (zusammenhängende Läufe gleichen Untergrunds)
	var s := 0
	for i in range(1, points.size() + 1):
		if i == points.size() or sample_surface[i] != sample_surface[s]:
			var e := mini(i, points.size() - 1)
			sections.append({
				"surface": sample_surface[s],
				"start_index": s,
				"end_index": e,
				"start_dist": dists[s],
				"end_dist": dists[e],
			})
			s = i

	# Pfad für andere Systeme (z. B. Beifahrer, Fortschritt)
	var path := Path3D.new()
	path.name = "Centerline"
	path.curve = Curve3D.new()
	for i in range(0, points.size(), 5):
		path.curve.add_point(points[i])
	path.curve.add_point(points[points.size() - 1])
	_gen.add_child(path)


var _heights_kd := PackedFloat32Array()
var _heights_kh := PackedFloat32Array()


func _height_from_dist(d: float) -> float:
	return _hermite(d, _heights_kd, _heights_kh)


func _hermite(d: float, kd: PackedFloat32Array, kh: PackedFloat32Array) -> float:
	var n := kd.size()
	d = clampf(d, kd[0], kd[n - 1])
	var i := 0
	while i < n - 2 and d > kd[i + 1]:
		i += 1
	var d0 := kd[i]
	var d1 := kd[i + 1]
	var span := d1 - d0
	var t := (d - d0) / span
	var m0 := _knot_slope(i, kd, kh)
	var m1 := _knot_slope(i + 1, kd, kh)
	var t2 := t * t
	var t3 := t2 * t
	return (2.0 * t3 - 3.0 * t2 + 1.0) * kh[i] + (t3 - 2.0 * t2 + t) * span * m0 \
		+ (-2.0 * t3 + 3.0 * t2) * kh[i + 1] + (t3 - t2) * span * m1


func _knot_slope(i: int, kd: PackedFloat32Array, kh: PackedFloat32Array) -> float:
	if i <= 0 or i >= kd.size() - 1:
		return 0.0
	return (kh[i + 1] - kh[i - 1]) / (kd[i + 1] - kd[i - 1])


func _index_at(d: float) -> int:
	var i := dists.bsearch(clampf(d, 0.0, total_length))
	return clampi(i, 0, points.size() - 1)


func _point_at(d: float) -> Vector3:
	var i := _index_at(d)
	if i == 0:
		return points[0]
	var d0 := dists[i - 1]
	var t := 0.0 if dists[i] == d0 else clampf((d - d0) / (dists[i] - d0), 0.0, 1.0)
	return points[i - 1].lerp(points[i], t)


func _right_at(i: int) -> Vector3:
	var f := forwards[i]
	return Vector3(-f.z, 0.0, f.x).normalized()


# ---------------------------------------------------------------------
# Materialien und Pixeltexturen
# ---------------------------------------------------------------------

func _build_materials() -> void:
	_mats.clear()
	_mats["road_gravel"] = _mat(_tex_road("gravel"))
	_mats["road_mud"] = _mat(_tex_road("mud"))
	_mats["road_snow"] = _mat(_tex_road("snow"))
	_mats["ground_forest"] = _mat(_tex_ground("forest"), true)
	_mats["ground_mud"] = _mat(_tex_ground("mud"), true)
	_mats["ground_snow"] = _mat(_tex_ground("snow"), true)
	_mats["trunk"] = _mat(_tex_noise(16, Color(0.36, 0.25, 0.16), 0.10, 7))
	_mats["crown"] = _mat(_tex_crown(false))
	_mats["crown_snow"] = _mat(_tex_crown(true))
	_mats["rock"] = _mat(_tex_noise(16, Color(0.46, 0.46, 0.48), 0.14, 11))
	_mats["hay"] = _mat(_tex_noise(16, Color(0.78, 0.66, 0.36), 0.12, 13))
	_mats["post"] = _mat(_tex_noise(8, Color(0.85, 0.85, 0.82), 0.05, 17))
	var tape := _mat(_tex_tape())
	tape.cull_mode = BaseMaterial3D.CULL_DISABLED
	tape.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats["tape"] = tape
	var under := _mat(_tex_ground("forest"))
	under.albedo_color = Color(0.55, 0.6, 0.5)
	_mats["under"] = under


func _mat(tex: Texture2D, vertex_color := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = 1.0
	m.vertex_color_use_as_albedo = vertex_color
	return m


func _img_tex(img: Image) -> ImageTexture:
	return ImageTexture.create_from_image(img)


func _px_rng(salt: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = SEED * 31 + salt
	return r


func _vary(c: Color, r: RandomNumberGenerator, amount: float) -> Color:
	var v := r.randf_range(-amount, amount)
	return Color(clampf(c.r + v, 0, 1), clampf(c.g + v, 0, 1), clampf(c.b + v, 0, 1))


## Fahrbahn: 32x32, U über die ganze Breite inkl. Bankett (8,5 m), V wiederholt alle 8,5 m.
func _tex_road(kind: String) -> ImageTexture:
	var r := _px_rng(kind.length() * 3 + 1)
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var base: Color
	var rut: Color
	var edge: Color
	var fleck_a: Color
	var fleck_b: Color
	match kind:
		"mud":
			base = Color(0.36, 0.25, 0.15)
			rut = Color(0.24, 0.16, 0.10)
			edge = Color(0.30, 0.28, 0.14)
			fleck_a = Color(0.45, 0.33, 0.21)
			fleck_b = Color(0.20, 0.17, 0.16)
		"snow":
			base = Color(0.88, 0.91, 0.96)
			rut = Color(0.70, 0.76, 0.86)
			edge = Color(0.95, 0.96, 0.99)
			fleck_a = Color(0.80, 0.85, 0.94)
			fleck_b = Color(0.98, 0.98, 1.0)
		_:
			base = Color(0.60, 0.53, 0.41)
			rut = Color(0.50, 0.44, 0.34)
			edge = Color(0.40, 0.44, 0.26)
			fleck_a = Color(0.72, 0.66, 0.55)
			fleck_b = Color(0.42, 0.37, 0.30)
	for y in 32:
		for x in 32:
			var c := base
			if x in [9, 10, 21, 22]:
				c = rut
			elif x <= 3 or x >= 28:
				c = edge.lerp(base, 0.35 if (x == 3 or x == 28) else 0.0)
			var roll := r.randf()
			if roll < 0.12:
				c = fleck_a
			elif roll < 0.22:
				c = fleck_b
			img.set_pixel(x, y, _vary(c, r, 0.03))
	if kind == "mud":
		# Pfützen: dunkle, leicht bläuliche Flecken, kachelbar
		for k in 5:
			var cx := r.randi_range(0, 31)
			var cy := r.randi_range(0, 31)
			var w := r.randi_range(2, 4)
			var h := r.randi_range(1, 3)
			for dy in range(-h, h + 1):
				for dx in range(-w, w + 1):
					if absf(dx) / w + absf(dy) / max(h, 1) <= 1.2:
						var puddle := Color(0.17, 0.17, 0.19) if (dx + dy) % 3 != 0 else Color(0.28, 0.30, 0.34)
						img.set_pixel(posmod(cx + dx, 32), posmod(cy + dy, 32), puddle)
	return _img_tex(img)


func _tex_ground(kind: String) -> ImageTexture:
	var r := _px_rng(kind.length() * 5 + 2)
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var base: Color
	var spots: Array[Color]
	match kind:
		"mud":
			base = Color(0.27, 0.29, 0.16)
			spots = [Color(0.34, 0.25, 0.15), Color(0.20, 0.22, 0.12), Color(0.33, 0.36, 0.19)]
		"snow":
			base = Color(0.90, 0.92, 0.97)
			spots = [Color(0.78, 0.83, 0.93), Color(1.0, 1.0, 1.0), Color(0.84, 0.88, 0.95)]
		_:
			base = Color(0.26, 0.38, 0.19)
			spots = [Color(0.34, 0.45, 0.22), Color(0.19, 0.28, 0.14), Color(0.38, 0.31, 0.18)]
	for y in 32:
		for x in 32:
			var c := base
			var roll := r.randf()
			if roll < 0.18:
				c = spots[0]
			elif roll < 0.32:
				c = spots[1]
			elif roll < 0.38:
				c = spots[2]
			img.set_pixel(x, y, _vary(c, r, 0.025))
	return _img_tex(img)


func _tex_noise(size: int, base: Color, amount: float, salt: int) -> ImageTexture:
	var r := _px_rng(salt)
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			img.set_pixel(x, y, _vary(base, r, amount))
	return _img_tex(img)


func _tex_crown(snowy: bool) -> ImageTexture:
	var r := _px_rng(23 if snowy else 19)
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var c := Color(0.13, 0.27, 0.17) if (y % 4) != 0 else Color(0.09, 0.19, 0.12)
			if snowy and r.randf() < 0.45:
				c = Color(0.90, 0.93, 0.98)
			img.set_pixel(x, y, _vary(c, r, 0.03))
	return _img_tex(img)


func _tex_tape() -> ImageTexture:
	var img := Image.create(8, 2, false, Image.FORMAT_RGBA8)
	for y in 2:
		for x in 8:
			img.set_pixel(x, y, Color(0.9, 0.12, 0.1) if x < 4 else Color(0.95, 0.95, 0.95))
	return _img_tex(img)


# ---------------------------------------------------------------------
# Fahrbahn
# ---------------------------------------------------------------------

func _build_road() -> void:
	# Querschnitt: Bankett außen leicht abgesenkt, Mitte minimal gewölbt.
	var cols := [-HALF_WIDTH - SHOULDER, -HALF_WIDTH, 0.0, HALF_WIDTH, HALF_WIDTH + SHOULDER]
	var lift := [-0.28, 0.0, 0.04, 0.0, -0.28]
	var full := 2.0 * (HALF_WIDTH + SHOULDER)
	var counter := {}
	for sec: Dictionary in sections:
		var surf: String = sec.surface
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var s: int = sec.start_index
		var e: int = sec.end_index
		for i in range(s, e + 1):
			var right := _right_at(i)
			for c in cols.size():
				var off: float = cols[c]
				st.set_uv(Vector2((off + HALF_WIDTH + SHOULDER) / full, dists[i] / full))
				st.add_vertex(points[i] + right * off + Vector3.UP * float(lift[c]))
		var nc := cols.size()
		for r in range(0, e - s):
			for c in nc - 1:
				var a_i := r * nc + c
				var b_i := a_i + 1
				var a_n := a_i + nc
				var b_n := a_n + 1
				st.add_index(a_n); st.add_index(b_n); st.add_index(a_i)
				st.add_index(b_n); st.add_index(b_i); st.add_index(a_i)
		st.generate_normals()
		var mesh := st.commit()
		mesh.surface_set_material(0, _mats["road_" + surf])
		counter[surf] = int(counter.get(surf, 0)) + 1
		var body := _static_body("Road_%s_%d" % [surf, counter[surf]], surf)
		_add_mesh_and_trimesh(body, mesh)


func _static_body(n: String, surface: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = n
	body.collision_layer = 1
	body.collision_mask = 0
	if surface != "":
		body.set_meta("surface", surface)
	_gen.add_child(body)
	return body


func _add_mesh_and_trimesh(body: StaticBody3D, mesh: ArrayMesh) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	body.add_child(cs)


# ---------------------------------------------------------------------
# Gelände (Höhenfeld nach Abstand zur Mittellinie)
# ---------------------------------------------------------------------

func _terrain_height(px: float, pz: float, q: Dictionary) -> float:
	var d: float = q.dist
	var base: float = float(q.height) - 0.3
	var flat_until := HALF_WIDTH + 3.0
	var surf: String = q.surface
	if surf == "snow":
		flat_until = HALF_WIDTH + 3.5
	if d <= flat_until:
		return base
	var x := d - flat_until
	var n := _noise.get_noise_2d(px, pz)
	var fade := clampf(x / 6.0, 0.0, 1.0)
	var far := pow(maxf(0.0, d - 22.0) / 30.0, 2.0)
	if surf == "snow":
		# Schneewand: steil ~1,8 m hoch, danach sanft weiter ansteigend
		var wall := 1.8 * smoothstep(0.0, 3.0, x)
		return base + wall + 0.10 * x + far * 7.0 + n * 1.0 * fade
	if surf == "mud":
		return base + 0.18 * x + far * 8.0 + n * 1.6 * fade
	return base + 0.22 * x + far * 9.0 + n * 1.8 * fade


func _ground_group(surf: String) -> int:
	match surf:
		"mud":
			return 1
		"snow":
			return 2
	return 0


func _build_terrain() -> void:
	var minp := Vector2(INF, INF)
	var maxp := Vector2(-INF, -INF)
	var min_h := INF
	for p in points:
		minp = minp.min(Vector2(p.x, p.z))
		maxp = maxp.max(Vector2(p.x, p.z))
		min_h = minf(min_h, p.y)
	minp -= Vector2.ONE * (TERRAIN_REACH + GRID)
	maxp += Vector2.ONE * (TERRAIN_REACH + GRID)
	var nx := int(ceil((maxp.x - minp.x) / GRID)) + 1
	var nz := int(ceil((maxp.y - minp.y) / GRID)) + 1

	# Grobe Maske: nur Rasterzellen in Reichweite der Strecke rechnen.
	var coarse := 10.0
	var near := {}
	var reach_cells := int(ceil(TERRAIN_REACH / coarse)) + 1
	for i in range(0, points.size(), 4):
		var cx := floori(points[i].x / coarse)
		var cz := floori(points[i].z / coarse)
		for dz in range(-reach_cells, reach_cells + 1):
			for dx in range(-reach_cells, reach_cells + 1):
				near[Vector2i(cx + dx, cz + dz)] = true

	var hgt := PackedFloat32Array()
	hgt.resize(nx * nz)
	var grp := PackedByteArray()
	grp.resize(nx * nz)
	grp.fill(255)
	for iz in nz:
		var pz := minp.y + iz * GRID
		for ix in nx:
			var px := minp.x + ix * GRID
			if not near.has(Vector2i(floori(px / coarse), floori(pz / coarse))):
				continue
			var q := nearest(px, pz)
			if float(q.dist) > TERRAIN_REACH:
				continue
			var idx := iz * nx + ix
			hgt[idx] = _terrain_height(px, pz, q)
			grp[idx] = _ground_group(q.surface)

	var names := ["forest", "mud", "snow"]
	var metas := ["mud", "mud", "snow"]
	var tools: Array[SurfaceTool] = []
	var maps: Array[Dictionary] = []
	var counts := [0, 0, 0]
	for g in 3:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools.append(st)
		maps.append({})
	for iz in nz - 1:
		for ix in nx - 1:
			var i00 := iz * nx + ix
			var i10 := i00 + 1
			var i01 := i00 + nx
			var i11 := i01 + 1
			if grp[i00] == 255 or grp[i10] == 255 or grp[i01] == 255 or grp[i11] == 255:
				continue
			var g: int = grp[i00]
			var st := tools[g]
			var m: Dictionary = maps[g]
			var li := []
			for vi: int in [i00, i10, i01, i11]:
				if not m.has(vi):
					var vx: float = minp.x + (vi % nx) * GRID
					var vz: float = minp.y + float(vi / nx) * GRID
					var shade := 0.86 + 0.14 * (0.5 + 0.5 * _noise.get_noise_2d(vx * 3.1, vz * 3.1))
					st.set_color(Color(shade, shade, shade))
					st.set_uv(Vector2(vx / 4.0, vz / 4.0))
					st.add_vertex(Vector3(vx, hgt[vi], vz))
					m[vi] = counts[g]
					counts[g] += 1
				li.append(m[vi])
			# (p00, p10, p01) und (p10, p11, p01) -> Vorderseite oben
			st.add_index(li[0]); st.add_index(li[1]); st.add_index(li[2])
			st.add_index(li[1]); st.add_index(li[3]); st.add_index(li[2])
	for g in 3:
		if counts[g] == 0:
			continue
		tools[g].generate_normals()
		var mesh := tools[g].commit()
		mesh.surface_set_material(0, _mats["ground_" + names[g]])
		var body := _static_body("Terrain_" + names[g], metas[g])
		_add_mesh_and_trimesh(body, mesh)

	# Auffangboden weit unten (falls jemand über den Geländerand fliegt)
	var under := _static_body("Underground", "mud")
	var size := Vector3(maxp.x - minp.x + 200.0, 1.0, maxp.y - minp.y + 200.0)
	var center := Vector3((minp.x + maxp.x) * 0.5, min_h - 4.0, (minp.y + maxp.y) * 0.5)
	under.position = center
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = _mats["under"]
	var umi := MeshInstance3D.new()
	umi.mesh = bm
	under.add_child(umi)
	var ucs := CollisionShape3D.new()
	var ub := BoxShape3D.new()
	ub.size = size
	ucs.shape = ub
	under.add_child(ucs)


# ---------------------------------------------------------------------
# Start, Ziel, Banner
# ---------------------------------------------------------------------

func _place_markers() -> void:
	var spawn := get_node_or_null("SpawnPoint") as Node3D
	if spawn:
		var t := transform_at(SPAWN_DIST)
		t.origin += Vector3.UP * 0.6
		spawn.transform = t
	var area_size := Vector3(2.0 * (HALF_WIDTH + SHOULDER) + 3.0, 5.0, 2.0)
	for pair in [["StartLine", start_dist], ["FinishLine", finish_dist]]:
		var area := get_node_or_null(pair[0]) as Area3D
		if area == null:
			continue
		area.transform = transform_at(pair[1])
		var cs := area.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if cs:
			cs.position = Vector3(0, 2.0, 0)
			if cs.shape is BoxShape3D:
				(cs.shape as BoxShape3D).size = area_size


const FONT := {
	"S": [" ####", "#    ", "#    ", " ### ", "    #", "    #", "#### "],
	"T": ["#####", "  #  ", "  #  ", "  #  ", "  #  ", "  #  ", "  #  "],
	"A": [" ### ", "#   #", "#   #", "#####", "#   #", "#   #", "#   #"],
	"R": ["#### ", "#   #", "#   #", "#### ", "# #  ", "#  # ", "#   #"],
	"Z": ["#####", "    #", "   # ", "  #  ", " #   ", "#    ", "#####"],
	"I": [" ### ", "  #  ", "  #  ", "  #  ", "  #  ", "  #  ", " ### "],
	"E": ["#####", "#    ", "#    ", "#### ", "#    ", "#    ", "#####"],
	"L": ["#    ", "#    ", "#    ", "#    ", "#    ", "#    ", "#####"],
}


func _tex_banner(text: String, bg: Color, checker: bool) -> ImageTexture:
	var w := text.length() * 6 + 3
	var h := 13
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(bg)
	if checker:
		for x in w:
			for y in [0, 1, h - 2, h - 1]:
				var black: bool = ((x / 2) + (y / 2)) % 2 == 0
				img.set_pixel(x, y, Color(0.08, 0.08, 0.08) if black else Color(0.95, 0.95, 0.95))
	for ci in text.length():
		var glyph: Array = FONT.get(text[ci], [])
		for gy in glyph.size():
			var row: String = glyph[gy]
			for gx in row.length():
				if row[gx] == "#":
					img.set_pixel(2 + ci * 6 + gx, 3 + gy, Color(0.98, 0.96, 0.88))
	return _img_tex(img)


func _build_banners() -> void:
	_banner(start_dist, "START", Color(0.15, 0.45, 0.22), false)
	_banner(finish_dist, "ZIEL", Color(0.70, 0.12, 0.10), true)
	_road_stripe(start_dist, false)
	_road_stripe(finish_dist, true)


func _banner(d: float, text: String, bg: Color, checker: bool) -> void:
	var t := transform_at(d)
	var root := Node3D.new()
	root.name = "Banner_" + text
	root.transform = t
	_gen.add_child(root)
	var span := HALF_WIDTH + SHOULDER + 1.4
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.3, 5.6, 0.3)
	post_mesh.material = _mats["post"]
	var post_shape := BoxShape3D.new()
	post_shape.size = post_mesh.size
	for side in [-1.0, 1.0]:
		var local := Vector3(side * span, 0.0, 0.0)
		var world := t * local
		var ground := terrain_height_at(world.x, world.z)
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = Vector3(local.x, ground - t.origin.y + 2.6, 0.0)
		var mi := MeshInstance3D.new()
		mi.mesh = post_mesh
		body.add_child(mi)
		var cs := CollisionShape3D.new()
		cs.shape = post_shape
		body.add_child(cs)
		root.add_child(body)
		obstacle_positions.append(world)
		_reserved.append(world)
	var tex := _tex_banner(text, bg, checker)
	var quad := QuadMesh.new()
	var bw := span * 2.0 - 0.3
	quad.size = Vector2(bw, bw * tex.get_height() / tex.get_width())
	var m := _mat(tex)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	quad.material = m
	var qi := MeshInstance3D.new()
	qi.mesh = quad
	qi.position = Vector3(0.0, 4.6, 0.0)
	root.add_child(qi)


func _road_stripe(d: float, checker: bool) -> void:
	var img := Image.create(16, 2, false, Image.FORMAT_RGBA8)
	for y in 2:
		for x in 16:
			var c := Color(0.95, 0.95, 0.95)
			if checker and (x + y) % 2 == 0:
				c = Color(0.08, 0.08, 0.08)
			img.set_pixel(x, y, c)
	var plane := PlaneMesh.new()
	plane.size = Vector2(HALF_WIDTH * 2.0, 1.0)
	var m := _mat(_img_tex(img))
	plane.material = m
	var mi := MeshInstance3D.new()
	mi.name = "Stripe_finish" if checker else "Stripe_start"
	var i := _index_at(d)
	var f := forwards[i]
	mi.transform = Transform3D(Basis.looking_at(f, Vector3.UP), _point_at(d) + Vector3.UP * 0.07)
	_gen.add_child(mi)
	mi.mesh = plane


# ---------------------------------------------------------------------
# Zuschauer und Absperrband (reine Kulisse, keine Kollision)
# ---------------------------------------------------------------------

func _spectator_tex(variant: int, arms_up: bool) -> ImageTexture:
	var jackets := [Color(0.80, 0.16, 0.12), Color(0.18, 0.32, 0.70), Color(0.90, 0.75, 0.15),
		Color(0.20, 0.55, 0.25), Color(0.90, 0.45, 0.10), Color(0.50, 0.22, 0.55)]
	var hairs := [Color(0.18, 0.12, 0.08), Color(0.55, 0.40, 0.20), Color(0.08, 0.08, 0.08),
		Color(0.85, 0.15, 0.12), Color(0.15, 0.25, 0.60)]
	var jacket: Color = jackets[variant % jackets.size()]
	var hair: Color = hairs[(variant * 7 + 3) % hairs.size()]
	var skin := Color(0.92, 0.72, 0.56) if variant % 3 != 2 else Color(0.62, 0.44, 0.30)
	var pants := Color(0.15, 0.16, 0.22) if variant % 2 == 0 else Color(0.30, 0.25, 0.20)
	var img := Image.create(8, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for x in range(2, 6):
		img.set_pixel(x, 0, hair)
		img.set_pixel(x, 1, hair)
		for y in range(2, 5):
			img.set_pixel(x, y, skin)
	img.set_pixel(3, 3, Color(0.1, 0.1, 0.1))
	img.set_pixel(5, 3, Color(0.1, 0.1, 0.1))
	for y in range(5, 11):
		for x in range(1, 7):
			img.set_pixel(x, y, jacket)
	for y in (range(1, 6) if arms_up else range(6, 11)):
		img.set_pixel(0, y, jacket)
		img.set_pixel(7, y, jacket)
	img.set_pixel(0, 0 if arms_up else 11, skin)
	img.set_pixel(7, 0 if arms_up else 11, skin)
	for y in range(11, 15):
		for x in [2, 3, 4, 5]:
			img.set_pixel(x, y, pants)
	for x in [2, 3, 4, 5]:
		img.set_pixel(x, 15, Color(0.08, 0.06, 0.05))
	return _img_tex(img)


func _build_spectator_zones() -> void:
	var hairpin_mid := segment_start[HAIRPIN_SEGMENT] + LAYOUT[HAIRPIN_SEGMENT][0] * 0.5
	var crest_end := segment_start[CREST_SEGMENT + 1]
	# [Lauflänge Mitte, Länge, Seite (0 = beide)]
	var zones := [
		[start_dist + 6.0, 34.0, 0],
		[segment_start[3] + 45.0, 24.0, 1],        # Außenseite Linkskurve Schotter
		[hairpin_mid, 30.0, 1],                     # Außenseite Haarnadel
		[crest_end, 26.0, 0],                       # Kuppe
		[segment_start[21] + 30.0, 20.0, 1],       # Schnee-Wechselkurve
		[finish_dist - 6.0, 34.0, 0],
	]
	var textures: Array[ImageTexture] = []
	for v in 12:
		textures.append(_spectator_tex(v % 6 + (v / 6) * 1, v % 2 == 1))
	var tape_st := SurfaceTool.new()
	tape_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tape_count := 0
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.06, 1.1, 0.06)
	post_mesh.material = _mats["post"]
	var post_xf: Array[Transform3D] = []
	var crowd := Node3D.new()
	crowd.name = "Spectators"
	_gen.add_child(crowd)
	for z: Array in zones:
		var mid: float = z[0]
		var length: float = z[1]
		var sides: Array = [-1.0, 1.0] if int(z[2]) == 0 else [float(z[2])]
		for side: float in sides:
			var tape_lat := HALF_WIDTH + SHOULDER + 2.3
			var d := mid - length * 0.5
			var prev := Vector3.ZERO
			var has_prev := false
			var u := 0.0
			while d <= mid + length * 0.5:
				var i := _index_at(d)
				var p := _point_at(d) + _right_at(i) * side * tape_lat
				p.y = terrain_height_at(p.x, p.z)
				_reserved.append(p)
				if int(roundf(d - (mid - length * 0.5))) % 4 == 0:
					post_xf.append(Transform3D(Basis(), p + Vector3.UP * 0.55))
				if has_prev:
					var u2 := u + prev.distance_to(p) / 1.0
					var base := tape_count
					tape_st.set_uv(Vector2(u, 0)); tape_st.add_vertex(prev + Vector3.UP * 0.85)
					tape_st.set_uv(Vector2(u2, 0)); tape_st.add_vertex(p + Vector3.UP * 0.85)
					tape_st.set_uv(Vector2(u, 1)); tape_st.add_vertex(prev + Vector3.UP * 0.97)
					tape_st.set_uv(Vector2(u2, 1)); tape_st.add_vertex(p + Vector3.UP * 0.97)
					tape_st.add_index(base); tape_st.add_index(base + 1); tape_st.add_index(base + 2)
					tape_st.add_index(base + 1); tape_st.add_index(base + 3); tape_st.add_index(base + 2)
					tape_count += 4
					u = u2
				prev = p
				has_prev = true
				d += 2.0
			# Zuschauer hinter dem Band
			var sd := mid - length * 0.5 + 1.0
			while sd <= mid + length * 0.5 - 1.0:
				var i := _index_at(sd)
				var lat := tape_lat + _rng.randf_range(1.0, 3.2)
				var p := _point_at(sd) + _right_at(i) * side * lat + forwards[i] * _rng.randf_range(-0.5, 0.5)
				p.y = terrain_height_at(p.x, p.z)
				_reserved.append(p)
				var spr := Sprite3D.new()
				spr.texture = textures[_rng.randi_range(0, textures.size() - 1)]
				spr.pixel_size = 0.11
				spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
				spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
				spr.shaded = false
				spr.position = p + Vector3.UP * 0.88
				crowd.add_child(spr)
				sd += _rng.randf_range(1.0, 2.2)
	if tape_count > 0:
		var tm := tape_st.commit()
		tm.surface_set_material(0, _mats["tape"])
		var tmi := MeshInstance3D.new()
		tmi.name = "Tape"
		tmi.mesh = tm
		_gen.add_child(tmi)
	_multimesh("TapePosts", post_mesh, post_xf)


# ---------------------------------------------------------------------
# Hindernisse
# ---------------------------------------------------------------------

func _build_hay_bales() -> void:
	var hairpin_mid := segment_start[HAIRPIN_SEGMENT] + LAYOUT[HAIRPIN_SEGMENT][0] * 0.5
	var spots := [
		[hairpin_mid, 22.0, 1.0],
		[segment_start[9] + 30.0, 14.0, 1.0],     # Matsch-Linkskehre außen
		[segment_start[11] + 28.0, 14.0, -1.0],   # Matsch-Rechtskehre außen
	]
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.65
	mesh.bottom_radius = 0.65
	mesh.height = 1.2
	mesh.radial_segments = 8
	mesh.rings = 1
	mesh.material = _mats["hay"]
	var shape := CylinderShape3D.new()
	shape.radius = 0.65
	shape.height = 1.2
	var body := _static_body("HayBales", "")
	var xf: Array[Transform3D] = []
	for s: Array in spots:
		var d: float = s[0] - s[1] * 0.5
		while d <= s[0] + s[1] * 0.5:
			var i := _index_at(d)
			var p := _point_at(d) + _right_at(i) * float(s[2]) * (HALF_WIDTH + SHOULDER + 0.9)
			p.y = terrain_height_at(p.x, p.z) + 0.6
			var f := Vector3(forwards[i].x, 0, forwards[i].z).normalized()
			# Zylinderachse entlang der Fahrtrichtung legen
			var b := Basis(f.cross(Vector3.UP), f, Vector3.UP).orthonormalized()
			var t := Transform3D(b, p)
			xf.append(t)
			var cs := CollisionShape3D.new()
			cs.shape = shape
			cs.transform = t
			body.add_child(cs)
			obstacle_positions.append(p)
			_reserved.append(p)
			d += 1.35
	_multimesh("HayBaleMeshes", mesh, xf)


func _build_rocks() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = _mats["rock"]
	var body := _static_body("Rocks", "")
	var xf: Array[Transform3D] = []
	var tries := 0
	while rock_positions.size() < 26 and tries < 400:
		tries += 1
		var d := _rng.randf_range(40.0, total_length - 40.0)
		var i := _index_at(d)
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var lat := HALF_WIDTH + SHOULDER + _rng.randf_range(1.2, 4.5)
		var p := _point_at(d) + _right_at(i) * side * lat
		if not _free_spot(p, 3.0):
			continue
		var sx := _rng.randf_range(0.6, 1.3)
		var sy := _rng.randf_range(0.45, 0.9)
		var sz := _rng.randf_range(0.6, 1.3)
		p.y = terrain_height_at(p.x, p.z) + sy * 0.35
		var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sx, sy, sz))
		xf.append(Transform3D(b, p))
		var cs := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = minf(sx, sz) * 0.9
		cs.shape = sph
		cs.position = p
		body.add_child(cs)
		rock_positions.append(p)
		_reserved.append(p)
	_multimesh("RockMeshes", mesh, xf)


func _build_trees() -> void:
	var tree_mesh := _make_tree_mesh(false)
	var snow_mesh := _make_tree_mesh(true)
	var shape := CylinderShape3D.new()
	shape.radius = 0.3
	shape.height = 4.0
	var body := _static_body("Trees", "")
	var xf_normal: Array[Transform3D] = []
	var xf_snow: Array[Transform3D] = []
	var d := 3.0
	var far_next := 6.0
	while d < total_length - 3.0 and tree_positions.size() < MAX_TREES:
		var i := _index_at(d)
		var k := curvature[i]
		for side in [-1.0, 1.0]:
			# Nahe Reihe: in Kurven-Außenseiten näher an der Fahrbahn
			if _rng.randf() < 0.30:
				var outside: bool = absf(k) > 0.012 and signf(k) == side
				var inside: bool = absf(k) > 0.012 and not outside
				var off := _rng.randf_range(2.2, 5.5)
				if outside:
					off = _rng.randf_range(1.6, 3.0)
				elif inside:
					off = _rng.randf_range(3.5, 7.0)
				_try_tree(d, side, HALF_WIDTH + off, xf_normal, xf_snow, body, shape)
			# Hintere Reihe: Waldkulisse
			if d >= far_next and _rng.randf() < 0.28:
				_try_tree(d, side, HALF_WIDTH + _rng.randf_range(9.0, 26.0), xf_normal, xf_snow, body, shape)
		if d >= far_next:
			far_next += 12.0
		d += 5.0
	_multimesh("TreeMeshes", tree_mesh, xf_normal)
	_multimesh("SnowTreeMeshes", snow_mesh, xf_snow)


func _try_tree(d: float, side: float, lat: float, xf_normal: Array[Transform3D],
		xf_snow: Array[Transform3D], body: StaticBody3D, shape: Shape3D) -> void:
	if tree_positions.size() >= MAX_TREES:
		return
	var i := _index_at(d)
	var p := _point_at(d) + _right_at(i) * side * lat + forwards[i] * _rng.randf_range(-2.0, 2.0)
	if not _free_spot(p, 2.4):
		return
	var q := nearest(p.x, p.z)
	p.y = _terrain_height(p.x, p.z, q) - 0.35
	var s := _rng.randf_range(0.8, 1.3)
	var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.9, 1.2), s))
	var t := Transform3D(b, p)
	if q.surface == "snow":
		xf_snow.append(t)
	else:
		xf_normal.append(t)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = p + Vector3.UP * 2.0
	body.add_child(cs)
	tree_positions.append(p)


## Prüft Abstand zur Fahrbahn, zu reservierten Punkten und zu anderen Bäumen.
func _free_spot(p: Vector3, min_sep: float) -> bool:
	var q := nearest(p.x, p.z)
	if float(q.dist) < TREE_MIN_CENTER_DIST:
		return false
	var p2 := Vector2(p.x, p.z)
	for r in _reserved:
		if p2.distance_to(Vector2(r.x, r.z)) < min_sep:
			return false
	for t in tree_positions:
		if p2.distance_to(Vector2(t.x, t.z)) < min_sep:
			return false
	return true


func _make_tree_mesh(snowy: bool) -> ArrayMesh:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.16
	trunk.bottom_radius = 0.24
	trunk.height = 1.8
	trunk.radial_segments = 5
	trunk.rings = 1
	var cone_a := CylinderMesh.new()
	cone_a.top_radius = 0.0
	cone_a.bottom_radius = 1.5
	cone_a.height = 3.2
	cone_a.radial_segments = 6
	cone_a.rings = 1
	var cone_b := CylinderMesh.new()
	cone_b.top_radius = 0.0
	cone_b.bottom_radius = 1.05
	cone_b.height = 2.6
	cone_b.radial_segments = 6
	cone_b.rings = 1
	var result := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(trunk, 0, Transform3D(Basis(), Vector3(0, 0.9, 0)))
	st.commit(result)
	result.surface_set_material(0, _mats["trunk"])
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(cone_a, 0, Transform3D(Basis(), Vector3(0, 1.4 + 1.6, 0)))
	st.append_from(cone_b, 0, Transform3D(Basis(), Vector3(0, 3.4 + 1.3, 0)))
	st.commit(result)
	result.surface_set_material(1, _mats["crown_snow" if snowy else "crown"])
	return result


func _multimesh(n: String, mesh: Mesh, xf: Array[Transform3D]) -> void:
	if xf.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = n
	mmi.multimesh = mm
	_gen.add_child(mmi)

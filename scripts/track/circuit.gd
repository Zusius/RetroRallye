extends RefCounted
## Rennstrecke des Drift-Modus (def.circuit, siehe drift_tracks.gd): Asphalt mit Randsteinen, gelbe Driftzonen außen,
## Kegel am Scheitel, Reifenstapel, Leitplanken, Tribünen. Ersetzt den Streckenrand der Rallye-Etappen. Die Kulisse und
## eigene Farben kommen aus circuit_<kind>.gd, die hiervon erben.

const Batch := preload("res://scripts/track/coast_batch.gd")
const RED := Color("d2261c")
const WHITE := Color("efeee8")
const BLACK := Color("1b1b20")
const YELLOW := Color("ffc21e")
const STEEL := Color("868c96")
const BAND := Vector2(3.1, 0.45)      ## Driftzone: so weit reicht sie vom Rand nach innen, so viel Abstand bleibt zum Rand (m)
const CLIP_AT := 0.62                 ## Kegel am Scheitel: so weit neben dem Rand
const SKID := Color(0.05, 0.05, 0.06, 0.42)

# Aussehen, jede Strecke setzt in _setup() ihre eigenen Werte
var GRASS := [Color(0.30, 0.42, 0.24), Color(0.46, 0.55, 0.30)]
var ASPHALT := [Color(0.285, 0.285, 0.310), Color(0.245, 0.245, 0.268), Color(0.325, 0.325, 0.345)]   ## Grund, Gummi, helle Körner
var VERGE := [Color(0.36, 0.40, 0.25), Color(0.40, 0.39, 0.37)]   ## Streifen neben der weißen Linie
var KERB := [RED, WHITE]
var tires_at := 2.1                   ## Reifenstapel: Abstand ihrer Mitte vom Fahrbahnrand (m)
var rail_at := 3.0
var board_at := 0.0                   ## Tafeln, 0 = einen Meter hinter den Reifen
var names := ["KAZAMI", "WARNECK", "SKARVIK", "GROUP P", "KESSLER", "MARENA"]   ## Werbetafeln
var tb: TrackBuilder
var land: RefCounted
var batch: Batch
var rng := RandomNumberGenerator.new()
var hw := 5.25
var lap := 0.0
var corners: Array = []
var _groves := FastNoiseLite.new()
var _paint := {}                      ## Netz je Material: "matt" oder "gummi"
var _fans := {}                       ## Zuschauer, siehe _fan()
var crowd_light := Color.WHITE        ## Helligkeit der Zuschauer
var _taken: Array[Vector3] = []       ## Plätze großer Bauten (x, z, Radius)


func _init(builder: TrackBuilder, landscape: RefCounted) -> void:
	tb = builder
	land = landscape
	hw = float(tb.def.width) * 0.5
	lap = float(tb.def.lap)
	corners = tb.def.corners
	rng.seed = int(tb.def.seed) + 5
	_groves.seed = int(tb.def.seed)
	_groves.frequency = 0.012
	_setup()


## Farben und Maße dieser Strecke
func _setup() -> void:
	pass


## Die Kulisse; alles aus batch wird danach zusammengefasst
func _scenery() -> void:
	pass


## Bäume, Gras und was sonst viele Male vorkommt
func _plants() -> void:
	pass


## Gelände neben der Strecke, y = Höhe der allgemeinen Landschaft
func shape(_p: Vector2, _q: Dictionary, y: float) -> float:
	return y


## 0..1: So hoch werden Hügel und Berge in dieser Richtung
func hills(_p: Vector2) -> float:
	return 1.0


## Muster des Bodens neben der Strecke, null = Wiese
func floor_tex() -> Texture2D:
	return null


## Wächst hier etwas anderes als eine Tanne? "-" = gar nichts, sonst Name des Baums
func grove(_p: Vector2) -> String:
	return ""


## Fahrbahn: dunkler Rennasphalt mit Gummi in der Mitte und weißen Randlinien, 48 Pixel über die ganze Breite
func asphalt() -> ShaderMaterial:
	var b := tb
	var r := b._px_rng(211)
	var img := Image.create(48, 36, false, Image.FORMAT_RGBA8)
	for y in 36:
		for x in 48:
			var c: Color = ASPHALT[0]
			var roll := r.randf()
			var mid := absf(x - 23.5)
			if x < 4 or x > 43:
				c = VERGE[0] if roll < 0.35 else VERGE[1]
			elif x == 4 or x == 43:
				c = Color(0.90, 0.90, 0.88) if roll > 0.05 else c
			elif mid < 10.0 and roll < 0.55 - mid * 0.04:
				c = ASPHALT[1]
			elif roll > 0.94:
				c = ASPHALT[2]
			img.set_pixel(x, y, b._vary(c, r, 0.014))
	var m := (b._mats.road as ShaderMaterial).duplicate() as ShaderMaterial
	for n in ["tex_snow", "tex_dirty"]:
		m.set_shader_parameter(n, b._img_tex(img))
	return m


func build() -> void:
	batch = Batch.new(tb)
	_kerbs()
	_zones()
	_skids()
	_flush_paint()
	_tire_walls()
	_rails()
	_clips()
	_start()
	for s: Array in tb.def.circuit.get("stands", []):
		_stand(s[0], s[1], s[2])
	_scenery()
	batch.flush()
	_boards()
	_plants()


## Tor über der Linie, an der Start und Ziel liegen
func _start() -> void:
	tb._gate(tb.start_dist, "DRIFT", true)
	tb._road_stripe(tb.start_dist, true)


## Punkt auf der Fahrbahn: lat = Abstand zur Mitte (+ = rechts), up = so viel über dem Asphalt
func _on(d: float, lat: float, up := 0.0) -> Vector3:
	var x := fposmod(d, lap)
	var outer := hw + tb.SHOULDER
	return tb._point_at(x) + tb._right_at(tb._index_at(x)) * lat + Vector3.UP * (tb.CROWN * maxf(1.0 - pow(lat / outer, 2.0), 0.0) + up)


## Punkt neben der Strecke auf dem Gelände
func _beside(d: float, lat: float) -> Vector3:
	var p := _on(d, lat)
	p.y = tb.terrain_height_at(p.x, p.z)
	return p


func _st(key: String) -> SurfaceTool:
	if not _paint.has(key):
		_paint[key] = SurfaceTool.new()
		_paint[key].begin(Mesh.PRIMITIVE_TRIANGLES)
	return _paint[key]


## Band längs der Strecke; a und b sind [Abstand zur Mitte, Höhe] der beiden Ränder
func _band(key: String, d0: float, d1: float, a: Vector2, b: Vector2, c: Color) -> void:
	if a.x > b.x:
		var t := a
		a = b
		b = t
	var st := _st(key)
	var q := [_on(d0, a.x, a.y), _on(d0, b.x, b.y), _on(d1, b.x, b.y), _on(d1, a.x, a.y)]
	for k: int in [0, 2, 1, 0, 3, 2]:
		st.set_color(c)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(q[k].x, q[k].z) * 0.5)
		st.add_vertex(q[k])


func _flush_paint() -> void:
	for key: String in _paint:
		var m := tb._mat(tb._tex_noise(16, Color(0.93, 0.93, 0.93), 0.06, 303), true)
		m.vertex_color_is_srgb = true
		if key == "gummi":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.render_priority = 1
		var mi := MeshInstance3D.new()
		mi.name = "Paint_" + key
		mi.mesh = (_paint[key] as SurfaceTool).commit()
		mi.mesh.surface_set_material(0, m)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tb._gen.add_child(mi)
	_paint.clear()


# --- Fahrbahn ---------------------------------------------------------------

## Kurven als [Anfang, Länge, Seite innen (+1 = rechts)], auch die ohne Driftzone
func _turns() -> Array:
	var out := []
	var d := 0.0
	for s: Array in tb.layout:
		if d > lap - 1.0:
			break
		if absf(s[1]) > 30.0:
			out.append([d, s[0], -signf(s[1])])
		d += s[0]
	return out


func _kerbs() -> void:
	for t: Array in _turns():
		for e: Array in [[t[0] + t[1] * 0.16, t[0] + t[1] * 0.84, t[2]], [t[0] + t[1] * 0.62, t[0] + t[1] + 7.0, -t[2]]]:
			var d: float = e[0]
			var k := 0
			while d < e[1]:
				var to := minf(d + 1.5, e[1])
				_band("matt", d, to, Vector2(e[2] * (hw - 0.02), 0.018), Vector2(e[2] * (hw + 1.05), 0.045), KERB[k % 2])
				d = to
				k += 1


func _zones() -> void:
	for z: Dictionary in corners:
		var s: float = z.side   # Linkskurve (+): außen ist rechts
		var a := Vector2(s * (hw - BAND.x), 0.02)
		var b := Vector2(s * (hw - BAND.y), 0.02)
		var n := maxi(roundi((z.to - z.from) / 3.0), 3)
		var step: float = (z.to - z.from) / n
		for k in n:
			var d: float = z.from + step * k
			_band("matt", d, d + step * 0.36, a, b, YELLOW)   # zwei kurze Netze, damit es dem Bogen folgt
			_band("matt", d + step * 0.36, d + step * 0.70, a, b, YELLOW)
			for j in 2:
				_band("matt", d + step * j * 0.5, d + step * (j + 1) * 0.5, a - Vector2(s * 0.42, 0), a - Vector2(s * 0.20, 0), YELLOW)


## Gummispuren: Wo alle quer fahren, zieht es vom Scheitel hinaus zum Rand
func _skids() -> void:
	for z: Dictionary in corners:
		var s: float = z.side
		for k in 5:
			var from: float = z.apex - rng.randf_range(12.0, 22.0)
			var to: float = z.to + rng.randf_range(-6.0, 8.0)
			var start := rng.randf_range(-3.0, -0.6)
			var out := rng.randf_range(1.8, 4.0)
			var gap := rng.randf_range(1.1, 1.9)
			var d := from
			while d < to:
				var t := (d - from) / (to - from)
				var t2 := minf((d + 1.5 - from) / (to - from), 1.0)
				var c := SKID
				c.a *= smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.80, 1.0, t))
				for w: float in [-0.5, 0.5]:
					var l0 := s * (lerpf(start, out, smoothstep(0.25, 0.95, t)) + w * gap)
					var l1 := s * (lerpf(start, out, smoothstep(0.25, 0.95, t2)) + w * gap)
					_tilted("gummi", d, minf(d + 1.5, to), l0, l1, 0.13, c)
				d += 1.5


## Schmaler Strich, der dabei die Spur wechselt
func _tilted(key: String, d0: float, d1: float, l0: float, l1: float, half: float, c: Color) -> void:
	var st := _st(key)
	var q := [_on(d0, l0 - half, 0.03), _on(d0, l0 + half, 0.03), _on(d1, l1 + half, 0.03), _on(d1, l1 - half, 0.03)]
	for k: int in [0, 2, 1, 0, 3, 2]:
		st.set_color(c)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(q[k].x, q[k].z) * 0.5)
		st.add_vertex(q[k])


# --- Rand -------------------------------------------------------------------

func _tire_span(z: Dictionary) -> Vector2:
	return z.wall


## Drei Reifen hoch, abwechselnd schwarz-weiß und schwarz-rot gestrichen; fangen das Auto weich
func _tire_walls() -> void:
	var meshes := [_stack(WHITE), _stack(RED)]
	for n in corners.size():
		var z: Dictionary = corners[n]
		var span := _tire_span(z)
		var xf := [[] as Array[Transform3D], [] as Array[Transform3D]]
		var d := span.x
		var k := 0
		while d <= span.y:
			var p := _beside(d, z.side * (hw + tires_at))
			xf[(k / 4) % 2].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p))
			tb._reserved.append(p)
			# außen ist der Bogen länger als auf der Mittellinie
			d += 1.02 / clampf(1.0 + absf(tb.curvature[tb._index_at(fposmod(d, lap))]) * (hw + tires_at), 1.0, 1.6)
			k += 1
		for w in 2:
			tb._multimesh("Tires%d_%d" % [n, w], meshes[w], xf[w])
		_wall("TireWall", span.x, span.y, z.side, hw + tires_at - 0.46, 1.3, 0.35, true)


func _stack(c: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 3:
		var tone := c if row == 1 else Color("24242a")
		var y := row * 0.36
		var seg := 8
		var rings := [[0.40, 0.0], [0.51, 0.07], [0.51, 0.27], [0.40, 0.34], [0.22, 0.34]]
		for k in seg:
			var a := Vector3(cos(TAU * k / seg), 0, sin(TAU * k / seg))
			var b := Vector3(cos(TAU * (k + 1) / seg), 0, sin(TAU * (k + 1) / seg))
			for r in rings.size() - 1:
				if row < 2 and r == 3:
					continue
				var lo: Array = rings[r]
				var hi: Array = rings[r + 1]
				var q := [a * lo[0] + Vector3.UP * (y + lo[1]), b * lo[0] + Vector3.UP * (y + lo[1]), b * hi[0] + Vector3.UP * (y + hi[1]), a * hi[0] + Vector3.UP * (y + hi[1])]
				for v: int in [0, 1, 2, 0, 2, 3]:
					st.set_color(tone if r != 3 else Color("131317"))
					st.add_vertex(q[v])
	st.generate_normals()
	var mesh := st.commit()
	var m := tb._mat(tb._tex_noise(8, Color(0.95, 0.95, 0.95), 0.05, 304), true)
	m.vertex_color_is_srgb = true
	mesh.surface_set_material(0, m)
	return mesh


## Unsichtbare Wand aus Kästen, die sich überlappen; at = Abstand ihrer Vorderseite zur Mitte
func _wall(n: String, from: float, to: float, side: float, at: float, high: float, friction: float, soft: bool) -> void:
	var body := tb._static_body(n, "")
	var pm := PhysicsMaterial.new()
	pm.friction = friction
	pm.bounce = 0.0
	body.physics_material_override = pm
	if soft:
		body.set_meta("soft", true)
	var d := from
	while d < to:
		var a := _beside(d, side * at)
		var b := _beside(minf(d + 2.0, to), side * at)
		var way := b - a
		if way.length() > 0.2:
			var out := tb._right_at(tb._index_at(fposmod(d + 1.0, lap))) * side
			var z := way.normalized()
			var x := (out - z * out.dot(z)).normalized()
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(1.0, high + 0.6, way.length() + 0.35)
			cs.shape = box
			var up := z.cross(x).normalized()
			cs.transform = Transform3D(Basis(x, up, x.cross(up)), (a + b) * 0.5 + x * 0.5 + Vector3.UP * (high * 0.5 - 0.3))
			body.add_child(cs)
		d += 2.0


## Leitplanken überall, wo keine Reifen stehen und wo es nicht innen um eine Kurve geht
func _rails() -> void:
	var nr := 0
	for side: float in [-1.0, 1.0]:
		var free: Array[Vector2] = [Vector2(0.0, lap)]
		for z: Dictionary in corners:
			if z.side == side:
				_cut(free, _tire_span(z) + Vector2(1.0, -1.0))
		for t: Array in _turns():
			if t[2] == side:
				_cut(free, Vector2(t[0] + t[1] * 0.10, t[0] + t[1] * 0.90))
		for f in free:
			if f.y - f.x > 7.0:
				tb._build_rail(f.x, f.y, side, "Ring%d" % nr, rail_at)
				nr += 1


## Nimmt ein Stück aus den Bereichen heraus, auch über Start und Ziel hinweg
func _cut(list: Array[Vector2], hole: Vector2) -> void:
	for shift: float in [-lap, 0.0, lap]:
		var h := hole + Vector2(shift, shift)
		for k in range(list.size() - 1, -1, -1):
			var f := list[k]
			if h.y <= f.x or h.x >= f.y:
				continue
			list.remove_at(k)
			if h.x > f.x:
				list.append(Vector2(f.x, h.x))
			if h.y < f.y:
				list.append(Vector2(h.y, f.y))


## Drei Kegel innen am Scheitel jeder Zone; sie fliegen weg, wenn man sie trifft
func _clips() -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.045
	mesh.bottom_radius = 0.24
	mesh.height = 0.85
	mesh.radial_segments = 8
	mesh.rings = 1
	mesh.material = tb._mat(tb._tex_cone())
	var shape := CylinderShape3D.new()
	shape.radius = 0.16
	shape.height = 0.85
	var root := Node3D.new()
	root.name = "ClipCones"
	tb._gen.add_child(root)
	for z: Dictionary in corners:
		for k: float in [-2.6, 0.0, 2.6]:
			var p := _on(z.apex + k, -z.side * (hw + CLIP_AT), 0.05)
			tb._add_knockable(root, "Kegel", mesh, shape, p + Vector3.UP * 0.43, 0.2)


## Tafeln über den Reifen: Pfeile an engen Kurven, sonst die Marken aus der Garage
func _boards() -> void:
	var post := BoxMesh.new()
	post.size = Vector3(0.10, 1.9, 0.10)
	post.material = tb._mats["metal"]
	var posts: Array[Transform3D] = []
	for n in corners.size():
		var z: Dictionary = corners[n]
		var spots := [[z.apex + 4.0, true]]
		if z.wall.y - z.wall.x > 62.0:
			spots.append([z.to - 2.0, false])
		for s: Array in spots:
			var i := tb._index_at(fposmod(s[0], lap))
			var p := _beside(s[0], z.side * (hw + (board_at if board_at > 0.0 else tires_at + 1.0)))
			var face := -tb._right_at(i) * float(z.side)
			var t := Transform3D(Basis.looking_at(-face, Vector3.UP), p)   # +Z zeigt zur Straße
			var img := _chevrons(z.side > 0.0) if s[1] else _advert(names[n % names.size()], n)
			var quad := QuadMesh.new()
			quad.size = Vector2(5.6, 1.05)
			quad.material = tb._mat(tb._img_tex(img))
			var mi := MeshInstance3D.new()
			mi.name = "Board"
			mi.mesh = quad
			mi.transform = t.translated_local(Vector3(0, 1.72, 0.06))
			tb._gen.add_child(mi)
			var back := MeshInstance3D.new()
			var plate := BoxMesh.new()
			plate.size = Vector3(5.6, 1.05, 0.08)
			plate.material = tb._mats["metal"]
			back.mesh = plate
			back.transform = t.translated_local(Vector3(0, 1.72, 0.0))
			tb._gen.add_child(back)
			for x: float in [-2.2, 0.0, 2.2]:
				posts.append(t.translated_local(Vector3(x, 0.75, -0.08)))
	tb._multimesh("BoardPosts", post, posts)


func _chevrons(left: bool) -> Image:
	var img := Image.create(80, 15, false, Image.FORMAT_RGBA8)
	img.fill(WHITE)
	for y in 15:
		for x in 80:
			var u := (x if left else 79 - x) - absi(y - 7)
			if posmod(u, 16) < 8:
				img.set_pixel(x, y, RED)
	return img


func _advert(text: String, n: int) -> Image:
	var img := Image.create(80, 15, false, Image.FORMAT_RGBA8)
	var c: Color = [Color("17171b"), Color("1f7f86"), Color("b32a6a"), Color("23407c")][n % 4]
	img.fill(c)
	for k in 3:
		img.fill_rect(Rect2i(k * 3, 0, 2, 15), [RED, YELLOW, WHITE][k])
		img.fill_rect(Rect2i(78 - k * 3, 0, 2, 15), [RED, YELLOW, WHITE][k])
	tb._paint_text(img, text, 3, 1, WHITE)
	return img


# --- Kulisse ----------------------------------------------------------------

func _block(p: Vector3, r: float) -> void:
	_taken.append(Vector3(p.x, p.z, r))
	land._blocked.append([Vector2(p.x, p.z), r])


func _is_free(p: Vector3, r: float) -> bool:
	for t in _taken:
		if Vector2(p.x - t.x, p.z - t.y).length() < t.z + r:
			return false
	return true


## Kleine Tribüne hinter der Leitplanke mit Dach und Zuschauern
func _stand(d: float, side: float, long: float) -> void:
	var t: Transform3D = land._site(fposmod(d, lap), side, hw + rail_at + 4.2)   # -Z zeigt zur Straße
	_block(t * Vector3(0, 0, 4.0), long * 0.55)
	var rows := 5
	for k in rows:
		batch.box(t, Vector3(0, 0.05 + k * 0.33, k * 1.05), Vector3(long, 1.1 + k * 0.66, 1.06), Color("8d8a88") if k % 2 else Color("7c7a7c"))
		batch.box(t, Vector3(0, 0.66 + k * 0.66, k * 1.05 + 0.25), Vector3(long, 0.14, 0.42), Color("b32a3c"))
	batch.box(t, Vector3(0, 0.75, -0.85), Vector3(long, 0.95, 0.10), WHITE)
	batch.box(t, Vector3(0, 0.98, -0.91), Vector3(long, 0.16, 0.05), RED)
	var back := (rows - 1) * 1.05 + 0.7
	batch.box(t, Vector3(0, 2.6, back), Vector3(long, 5.6, 0.18), Color("5c4a42"))
	batch.box(t, Vector3(0, 6.4, back * 0.5 + 0.1), Vector3(long + 1.4, 0.22, back + 2.6), Color("2f343d"), false, Vector3(5, 0, 0))
	batch.box(t, Vector3(0, 6.05, -1.05), Vector3(long + 1.4, 0.46, 0.14), RED)
	for k in 5:
		var x := (k / 4.0 - 0.5) * (long - 0.6)
		batch.box(t, Vector3(x, 4.5, back - 0.2), Vector3(0.22, 4.4, 0.22), Color("4a4f59"))
		batch.box(t, Vector3(x, 3.0, -0.75), Vector3(0.16, 6.2, 0.16), Color("4a4f59"))
	var crowd: Array = []   # je Aussehen eine Liste von Plätzen, gezeichnet wird jede in einem Rutsch
	for v in 12:
		crowd.append([] as Array[Transform3D])
	for k in rows:
		var x := -long * 0.5 + 0.6
		while x < long * 0.5 - 0.4:
			if rng.randf() < 0.82:
				crowd[rng.randi_range(0, 11)].append(Transform3D(Basis(), t * Vector3(x, 1.36 + k * 0.66, k * 1.05 - 0.1)))
			x += rng.randf_range(0.75, 1.15)
	for v in 12:
		tb._multimesh("Crowd%d_%d" % [roundi(d), v], _fan(v), crowd[v])


## Zuschauer als Bild, das sich zur Kamera dreht
func _fan(v: int) -> QuadMesh:
	if not _fans.has(v):
		var m := tb._mat(tb._spectator_tex(v % 6, v % 2 == 1))
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.albedo_color = crowd_light
		var quad := QuadMesh.new()
		quad.size = Vector2(8, 16) * 0.095
		quad.material = m
		_fans[v] = quad
	return _fans[v]


# --- Bäume und Gras ---------------------------------------------------------

func _tree(kind: String, p: Vector3, s: float, bend: bool, leaves: Color) -> void:
	var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.15), s)), p)
	var v := rng.randf_range(0.90, 1.06)
	var idx: int = land._add(kind, xf, Color(v, v, v))
	if bend:
		tb._bendables.append(tb._bend_record(p, [[land._chunk_name(kind, p), idx, xf]], null, leaves))


# --- Bäume und Gras ---------------------------------------------------------

## Baum für diese Stelle; away = nicht mehr direkt am Rand
func _tree_kind(_p: Vector3, _away: bool) -> String:
	return ["spruce", "birch", "slim", "small"][rng.randi() % 4]


## Farbe der Blätter, die bei einem Treffer fliegen
func _leaves(_kind: String) -> Color:
	return Color(0.16, 0.34, 0.20)


## Bäume entlang der Strecke; rows = [von, bis Meter neben dem Rand, Wahrscheinlichkeit]. Welcher Baum, sagt _tree_kind()
func _trees(rows: Array) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = 0.38
	shape.height = 4.0
	var body := tb._static_body("Trees", "")
	body.set_meta("bendable", true)
	var d := 2.0
	while d < lap - 2.0:
		var i := tb._index_at(d)
		for side: float in [-1.0, 1.0]:
			for r: Array in rows:
				if rng.randf() > r[2]:
					continue
				var p := tb._point_at(d) + tb._right_at(i) * side * (hw + rng.randf_range(r[0], r[1])) + tb.forwards[i] * rng.randf_range(-2.5, 2.5)
				var q := tb.nearest(p.x, p.z)
				if float(q.dist) < hw + rail_at + 2.6 or not tb._no_neighbor(p, 4.6) or not _is_free(p, 1.5):
					continue
				p.y = tb._terrain_height(p.x, p.z, q) - 0.15
				var solid := float(q.dist) < 24.0
				var kind := _tree_kind(p, float(r[0]) > 10.0)
				_tree(kind, p, rng.randf_range(0.85, 1.25), solid, _leaves(kind))
				if solid:
					var cs := CollisionShape3D.new()
					cs.shape = shape
					cs.position = p + Vector3.UP * 2.0
					body.add_child(cs)
				tb.tree_positions.append(p)
		d += 4.6


## Gras am Rand, dazwischen Blüten in dieser Farbe
func _grass(bloom: Color, per_side := 3, from := 1.25) -> void:
	var d := 1.0
	while d < lap:
		var i := tb._index_at(d)
		for side: float in [-1.0, 1.0]:
			for k in per_side:
				var lat := hw + from + 10.0 * pow(rng.randf(), 1.6)
				var p := tb._point_at(d) + tb._right_at(i) * side * lat + tb.forwards[i] * rng.randf_range(-1.0, 1.0)
				var q := tb.nearest(p.x, p.z)
				if float(q.dist) < hw + from - 0.05 or not _is_free(p, 0.0):
					continue
				p.y = tb._terrain_height(p.x, p.z, q) - 0.06
				var s := rng.randf_range(0.6, 1.2)
				var v := rng.randf_range(0.85, 1.1)
				var c := Color(v, v, v) if rng.randf() < 0.7 else bloom
				land._add("tuft" if c == bloom or rng.randf() < 0.7 else "tuft_fern", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), p), c)
		d += 1.0


## Passt ein Bau mit diesen halben Maßen (quer, längs) hierher, ohne einer Fahrbahn zu nahe zu kommen?
func _fits(t: Transform3D, half: Vector2, gap: float) -> bool:
	for u: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		for v: float in [-1.0, 0.0, 1.0]:
			var p := t * Vector3(half.x * v, 0, half.y * u)
			if float(tb.nearest(p.x, p.z).dist) < hw + gap:
				return false
	return _is_free(t.origin, maxf(half.x, half.y))


## Tribüne außen an der Kurve, wo Platz ist
func _stand_outside(d: float, long: float) -> void:
	var i := tb._index_at(fposmod(d, lap))
	var bend := 0.0
	for k in range(-20, 21, 5):
		bend += tb.curvature[tb._index_at(fposmod(d + k, lap))]
	var out := signf(bend) if bend != 0.0 else 1.0   # Linkskurve: außen ist rechts
	for side: float in [out, -out]:
		var t: Transform3D = land._site(fposmod(d, lap), side, hw + rail_at + 4.2)
		if _fits(t.translated_local(Vector3(0, 0, 3.0)), Vector2(long * 0.5, 3.4), rail_at + 1.4):
			_stand(d, side, long)
			return

extends Node
## Die Karten der Karriere als kleines 3D-Modell: Weltkarte und je eine Karte für Heimat, Küste, Gebirge, Norden und Wüste.
## Höhen, Farben und Bäume rechnet Land einmal im Hintergrund aus (prepare()), das Modell wird
## daraus gebaut und einmal in einen SubViewport gezeichnet. spots() sagt, wo ein Ort im Bild liegt.

const W := 480
const H := 270
const CELL := 3                      ## Kantenlänge der Dreiecke
const VIEW := {
	"world": {"tall": 40.0, "eye": Vector3(243, 455, 505), "aim": Vector3(243, 0, 137), "fov": 26.5},
	"home": {"tall": 50.0, "eye": Vector3(240, 420, 480), "aim": Vector3(240, 0, 137), "fov": 25.5},
	"coast": {"tall": 48.0, "eye": Vector3(240, 420, 512), "aim": Vector3(240, 0, 169), "fov": 24.5},   # weiter vorn: oben kein Kartenrand
	"north": {"tall": 46.0, "eye": Vector3(240, 420, 516), "aim": Vector3(240, 0, 175), "fov": 23.6},
	"desert": {"tall": 54.0, "eye": Vector3(240, 420, 512), "aim": Vector3(240, 0, 171), "fov": 24.0},
	"alps": {"tall": 66.0, "eye": Vector3(240, 420, 512), "aim": Vector3(240, 0, 169), "fov": 24.5},
}
const TOWNS := {
	"north": [[78, 132], [196, 78], [262, 160], [392, 120], [330, 66]],
	"home": [[70, 108], [152, 86], [250, 88], [344, 186], [246, 176], [120, 176], [396, 94], [308, 110]],
	"coast": [[78, 152], [138, 104], [238, 96], [252, 108], [340, 110], [406, 152], [240, 62], [150, 66]],
	"alps": [[214, 170], [228, 176], [82, 148], [402, 146], [300, 174]],
}
const LIGHTHOUSE := Vector2i(64, 214)   ## auf dem Kap der Küste
const HARBOUR := Vector2i(248, 122)
const DAM := Vector2i(156, 92)       ## Staumauer im Gebirge, dahinter der See
const HUTS := [[150, 124], [162, 134], [306, 104], [334, 128], [346, 112], [96, 80], [400, 60]]   ## Norden
const FIRE := Vector2i(398, 202)     ## Feuerberg im Norden, davor heiße Quellen
const SPRINGS := [[367, 199], [376, 216], [424, 186]]
const SUMMIT := Vector2i(258, 62)    ## Gipfelkreuz

static var _lands := {}              ## Name -> Land, bleibt über Szenenwechsel erhalten
static var _task := -1

var _views := {}                     ## Name -> SubViewport


## Rechnet alle Karten im Hintergrund; mehrfach aufrufen schadet nicht.
static func prepare() -> void:
	if _task < 0 and _lands.is_empty():
		_lands = {"world": Land.new("world"), "home": Land.new("home"), "coast": Land.new("coast"), "alps": Land.new("alps"), "north": Land.new("north"), "desert": Land.new("desert")}
		_task = WorkerThreadPool.add_task(func() -> void:
			for l: Land in _lands.values():
				l.make(), false, "Karrierekarten")


## Muss vor texture() und spots() gelaufen sein.
func build(key: String) -> void:
	if _views.has(key):
		return
	prepare()
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	_views[key] = _model(_lands[key])


func texture(key: String) -> Texture2D:
	return (_views[key] as SubViewport).get_texture()


## Bildpunkte zu Kartenpunkten. Selbst gerechnet: Camera3D.unproject_position() stimmt erst ein Bild
## nach dem Bauen.
func spots(key: String, places: Array) -> Array[Vector2i]:
	var view: Dictionary = VIEW[key]
	var eye: Vector3 = view.eye
	var cam := Transform3D(Basis.IDENTITY, eye).looking_at(view.aim).affine_inverse()
	var zoom := H * 0.5 / tan(deg_to_rad(view.fov) * 0.5)
	var out: Array[Vector2i] = []
	for p: Vector2i in places:
		var q := cam * (_lands[key] as Land).ground(p.x, p.y)
		out.append(Vector2i(roundi(W * 0.5 - q.x / q.z * zoom), roundi(H * 0.5 + q.y / q.z * zoom)))
	return out


func _model(l: Land) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)

	var ground := _mat(Color.WHITE)
	ground.albedo_texture = ImageTexture.create_from_image(l.colors)
	ground.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_mesh(vp, _from_arrays(l.ground_mesh), ground, Vector3.ZERO)
	var plane := PlaneMesh.new()
	plane.size = Vector2(1600, 1200)
	var water := _mat(Color(0.18, 0.42, 0.58, 0.72))
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mesh(vp, plane, water, Vector3(240, -0.4, 135))
	_mesh(vp, plane, _mat(Color("1b3550")), Vector3(240, -6.2, 135))
	for r: Array in l.road_meshes:
		var m := _mat(r[1])
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mesh(vp, _from_arrays(r[0]), m, Vector3.ZERO).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for leafy: bool in [false, true]:
		_forest(vp, l, leafy)
	if TOWNS.has(l.key):
		var wall := BoxMesh.new()
		wall.size = Vector3(4, 3, 3.4)
		var roof := PrismMesh.new()
		roof.size = Vector3(4.6, 2.2, 4)
		for t: Array in TOWNS[l.key]:
			for o: Vector2 in [Vector2(0, 0), Vector2(7, 2), Vector2(-6, 4), Vector2(2, 7)]:
				var p := l.ground(t[0] + o.x, t[1] + o.y)
				if p.y > 0.0:
					_mesh(vp, wall, _mat(Color("e8e6e0")), p + Vector3.UP * 1.5)
					_mesh(vp, roof, _mat(Color("b8402e")), p + Vector3.UP * 4.0)

	if l.key == "coast":
		_shore_marks(vp, l)
	elif l.key == "alps":
		_alps_marks(vp, l)
	elif l.key == "north":
		_north_marks(vp, l)
	elif l.key == "desert":
		_desert_marks(vp, l)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -58, 0)
	sun.light_energy = 1.25
	sun.light_color = Color("fff2dc")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 900
	vp.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("27465f")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a8c0dc")
	env.ambient_light_energy = 0.55
	var world := WorldEnvironment.new()
	world.environment = env
	vp.add_child(world)
	var cam := Camera3D.new()
	cam.fov = VIEW[l.key].fov
	cam.far = 3000
	vp.add_child(cam)
	cam.look_at_from_position(VIEW[l.key].eye, VIEW[l.key].aim)
	cam.make_current()
	return vp


## Leuchtturm am Kap und Boote im Hafen
func _shore_marks(vp: SubViewport, l: Land) -> void:
	var foot := l.ground(LIGHTHOUSE.x, LIGHTHOUSE.y)
	foot.y = maxf(foot.y, 0.0)
	for k in 3:
		var c := CylinderMesh.new()
		c.top_radius = 2.8 - k * 0.4
		c.bottom_radius = 3.2 - k * 0.4
		c.height = 6.5
		_mesh(vp, c, _mat(Color("e8291c") if k % 2 else Color("f4f5f7")), foot + Vector3.UP * (3.0 + k * 6.5))
	var lamp := BoxMesh.new()
	lamp.size = Vector3(4.2, 3.6, 4.2)
	_mesh(vp, lamp, _mat(Color("ffe27a")), foot + Vector3.UP * 21.5)
	var hull := BoxMesh.new()
	hull.size = Vector3(5, 1.6, 2)
	var sail := PrismMesh.new()
	sail.size = Vector3(0.4, 5, 3)
	for k in 5:
		var at := Vector3(HARBOUR.x - 16 + k * 8, 0.4, HARBOUR.y + 8 + (k % 2) * 7)
		_mesh(vp, hull, _mat([Color("f4f5f7"), Color("e8291c"), Color("ffc81e")][k % 3]), at)
		_mesh(vp, sail, _mat(Color("f4f5f7")), at + Vector3.UP * 3.4)


## Anglerhütten auf den Seen, Rauch über dem Feuerberg, Dampf über den Quellen
func _north_marks(vp: SubViewport, l: Land) -> void:
	for i in HUTS.size():
		var g := l.ground(HUTS[i][0], HUTS[i][1])
		var box := BoxMesh.new()
		box.size = Vector3(4, 4, 4)
		var roof := PrismMesh.new()
		roof.size = Vector3(5, 2.4, 5)
		_mesh(vp, box, _mat([Color("c8281e"), Color("ffc81e"), Color("2f6fa8")][i % 3]), g + Vector3.UP * 2.0)
		_mesh(vp, roof, _mat(Color("f4f8fb")), g + Vector3.UP * 5.0)
	for i in 5:
		_puff(vp, l.ground(FIRE.x, FIRE.y) + Vector3(i * 6.0, 4.0 + i * 3.0, -i * 1.2 + (i % 2) * 2.0), 2.4 + i * 0.8, Color("7c808a").lightened(i * 0.09))
	for q: Array in SPRINGS:
		for i in 3:
			_puff(vp, l.ground(q[0], q[1]) + Vector3(i * 1.8, 2.0 + i * 3.0, 0.0), 1.3 + i * 0.5, Color("eef5fa"))


## Biwak an der Strecke des Marathons, eine Karawane und die Pyramiden
func _desert_marks(vp: SubViewport, l: Land) -> void:
	for q in 5:
		var tent := PrismMesh.new()
		tent.size = Vector3(6, 4.5, 6)
		_mesh(vp, tent, _mat([Color("f4f5f7"), Color("e8291c"), Color("ffc81e"), Color("2f6fa8")][q % 4]), l.ground(228 + q * 8, 132 + (q % 2) * 6) + Vector3.UP * 2.0)
	for q in 5:
		var g := l.ground(322 + q * 9, 200 + (q % 2) * 2)
		for e: Array in [[Vector3(3.4, 2.2, 1.6), Vector3(0, 2.6, 0), Color("8a5a34")], [Vector3(1.0, 2.6, 1.0), Vector3(2.0, 4.2, 0), Color("8a5a34")], [Vector3(1.6, 1.4, 1.8), Vector3(0, 4.2, 0), [Color("e8291c"), Color("2f6fa8"), Color("ffc81e")][q % 3]]]:
			var box := BoxMesh.new()
			box.size = e[0]
			_mesh(vp, box, _mat(e[2]), g + e[1])
	for e: Array in [[128, 208, 19.0], [152, 216, 14.0], [108, 218, 10.0]]:
		var stone := CylinderMesh.new()
		stone.bottom_radius = e[2]
		stone.top_radius = 0.0
		stone.height = float(e[2]) * 1.1
		stone.radial_segments = 4
		_mesh(vp, stone, _mat(Color("f4dcae")), l.ground(e[0], e[1]) + Vector3.UP * float(e[2]) * 0.5)


static func _puff(vp: SubViewport, at: Vector3, r: float, c: Color) -> void:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 1.8
	s.radial_segments = 7
	s.rings = 4
	_mesh(vp, s, _mat(c), at)


## Staumauer, Gipfelkreuz und die Seilbahn dorthin
func _alps_marks(vp: SubViewport, l: Land) -> void:
	for k in 7:
		var wall := BoxMesh.new()
		wall.size = Vector3(5.4, 17, 3.2)
		var x := k - 3
		_mesh(vp, wall, _mat(Color("c4c8cc") if k % 2 else Color("b2b7bd")), Vector3(DAM.x + x * 5.2, 5.0, DAM.y + 3.0 - absf(x) * 0.9))
	var top := l.ground(SUMMIT.x, SUMMIT.y)
	for q: Array in [[Vector3(1.0, 11, 1.0), 5.0], [Vector3(6.0, 1.0, 1.0), 7.5]]:
		var beam := BoxMesh.new()
		beam.size = q[0]
		_mesh(vp, beam, _mat(Color("5a3a22")), top + Vector3.UP * float(q[1]))
	var foot := l.ground(214, 164)
	var line := (top + Vector3(-6, 7, 4)) - (foot + Vector3.UP * 7.0)
	var rope := BoxMesh.new()
	rope.size = Vector3(0.5, 0.5, line.length())
	var mi := _mesh(vp, rope, _mat(Color("24262c")), foot + Vector3.UP * 7.0 + line * 0.5)
	mi.basis = Basis.looking_at(line, Vector3.UP)
	for f: float in [0.3, 0.62]:
		var cabin := BoxMesh.new()
		cabin.size = Vector3(3.2, 2.8, 4.0)
		_mesh(vp, cabin, _mat(Color("e8291c") if f < 0.5 else Color("ffc81e")), foot + Vector3.UP * 5.0 + line * f)


static func _from_arrays(a: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	return m


static func _mesh(parent: Node, mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)
	return mi


func _forest(vp: SubViewport, l: Land, leafy: bool) -> void:
	var cone := CylinderMesh.new()
	cone.radial_segments = 6
	cone.rings = 1
	cone.top_radius = 1.2 if leafy else 0.0
	cone.bottom_radius = 1.9
	cone.height = 3.6 if leafy else 6.0
	var trees := l.trees.filter(func(t: Dictionary) -> bool: return t.leafy == leafy)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = cone
	mm.instance_count = trees.size()
	for i in trees.size():
		var t: Dictionary = trees[i]
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * t.size), l.ground(t.x, t.y) + Vector3.UP * 2.6 * t.size))
		mm.set_instance_color(i, t.color)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var mat := _mat(Color.WHITE)
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mmi.material_override = mat
	vp.add_child(mmi)


## Gelände einer Karte. make() läuft im Hintergrund: nur rechnen, keine Knoten.
class Land:
	const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	## Weltkarte: Landstücke als Mitte und Radien
	const LOBES := [
		[92, 150, 92, 70], [160, 158, 50, 40], [222, 168, 62, 48], [240, 82, 86, 50], [170, 105, 50, 40], [318, 78, 52, 32],
		[392, 62, 84, 42], [378, 162, 96, 52], [318, 122, 44, 40], [286, 200, 14, 12], [268, 214, 9, 7], [462, 22, 20, 14], [30, 60, 20, 13],
	]
	const CENTERS := [[92, 150], [222, 172], [240, 80], [392, 58], [376, 160]]   ## Regionen
	const RUGGED := [0.16, 0.12, 1.0, 0.5, 0.2]
	const GROUND := [
		["4c7a3a", "5b8a42", "6c9a4c", "80a858"], ["4a8060", "5a9068", "74a274", "8cb084"], ["5a7048", "6c7a5a", "7c8078", "8f939c"],
		["b8c8d6", "ccd8e2", "dfe7ee", "f2f6f9"], ["b8702e", "cc8438", "dc9a4a", "e8b064"],
	]
	const SEA := ["1b3550", "20405f", "284e70", "336384", "458099"]
	const FIELDS := ["c9a84a", "a8b04a", "d8bc62", "8a9a44", "b8953e", "93b052"]
	const ROADS := {
		"world": [
			[[92, 152], [150, 150], [222, 172]], [[150, 150], [186, 118], [240, 88]],
			[[240, 88], [318, 82], [392, 64]], [[318, 82], [322, 124], [376, 164]],
		],
		"coast": [
			[[72, 196], [68, 172], [78, 152], [104, 122], [138, 104], [186, 94], [238, 95], [288, 94], [340, 110], [380, 126], [406, 152], [418, 190]],
			[[138, 104], [150, 66], [240, 60], [330, 68], [340, 110]], [[238, 95], [240, 60]], [[150, 66], [128, 34], [150, 14]], [[330, 68], [372, 44], [390, 16]],
		],
		"alps": [
			[[30, 176], [82, 148], [120, 122], [152, 102], [170, 128], [214, 170], [250, 168], [292, 126], [340, 146], [402, 142], [452, 168]],
			[[292, 126], [322, 98], [364, 66], [396, 40], [410, 14]], [[214, 170], [222, 124], [232, 92]], [[250, 168], [330, 186], [402, 142]],
		],
		"north": [
			[[24, 150], [78, 134], [120, 104], [150, 98], [196, 80], [250, 88], [292, 116], [340, 124], [392, 122], [456, 138]],
			[[78, 134], [130, 160], [190, 174], [262, 162], [300, 140], [292, 116]], [[250, 88], [330, 68], [392, 78], [392, 122]], [[196, 80], [206, 40], [220, 10]], [[262, 162], [330, 186], [420, 180]],
		],
		"desert": [
			[[20, 146], [80, 132], [140, 100], [206, 88], [262, 108], [326, 92], [392, 104], [460, 90]],
			[[80, 132], [124, 166], [200, 178], [270, 162], [336, 176], [404, 164], [392, 104]], [[262, 108], [270, 162]], [[140, 100], [122, 54], [136, 10]],
		],
		"home": [
			[[62, 100], [146, 78], [240, 80], [330, 78], [404, 84]],
			[[404, 84], [418, 130], [398, 166], [350, 178], [236, 166], [112, 168], [58, 140], [62, 100]],
			[[240, 80], [300, 104], [292, 140], [236, 166]], [[146, 78], [150, 120], [112, 168]],
		],
	}
	const RIVERS := {
		"desert": [],
		"north": [],
		"world": [[[238, 92], [196, 118], [176, 150], [168, 206]], [[262, 92], [292, 140], [282, 178]], [[110, 110], [70, 140], [20, 170]]],
		"coast": [[[196, 14], [208, 60], [262, 108], [262, 160]], [[96, 30], [112, 84], [66, 118]], [[420, 20], [404, 78], [366, 120]]],
		"alps": [[[160, 100], [186, 140], [196, 196], [180, 240]], [[330, 30], [300, 84], [276, 130], [270, 200], [262, 250]], [[430, 60], [436, 120], [420, 190]]],
		"home": [
			[[402, 40], [330, 62], [268, 66], [238, 92], [262, 118], [318, 126]], [[366, 148], [402, 172], [420, 200], [430, 236]],
			[[20, 30], [90, 52], [120, 112], [178, 128], [186, 176], [150, 236]],
		],
	}

	var key: String
	var colors: Image
	var ground_mesh: Array
	var road_meshes := []            ## [Arrays, Farbe]
	var trees := []
	var roads := []                  ## je Straße eine Punktliste
	var _world: bool
	var _tall: float
	var _h := PackedFloat32Array()   ## Höhe je Bildpunkt, bis 0 = Meer
	var _region := PackedByteArray()
	var _wet := PackedByteArray()    ## Bach
	var _coast: FastNoiseLite
	var _hill: FastNoiseLite
	var _ridge: FastNoiseLite
	var _fine: FastNoiseLite

	func _init(k: String) -> void:
		key = k
		_world = k == "world"
		_tall = VIEW[k].tall

	func make() -> void:
		_coast = _noise({"world": 5, "home": 21, "coast": 71, "alps": 93, "north": 14, "desert": 65}[key], 0.018, 4)
		_hill = _noise(8, 0.02, 4)
		_ridge = _noise(11, 0.022 if _world else 0.016, 4)
		_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
		_fine = _noise(17, 0.035, 2)
		_h.resize(W * H)
		_region.resize(W * H)
		_wet.resize(W * H)
		for y in H:
			for x in W:
				_h[y * W + x] = _height(x, y)
		for r: Array in ROADS[key]:
			roads.append(_curve(r, 7.0))
		_clear_roads()
		_paint()
		_plant()
		ground_mesh = _build_ground()
		road_meshes = [
			[_build_roads(1.5 if _world else 2.4, 0.5), Color("35352f")],
			[_build_roads(0.75 if _world else 1.3, 0.9), Color("ece6d6")],
		]
		if key == "desert":
			road_meshes = [[_build_roads(2.6, 0.5), Color("4a2a18")], [_build_roads(1.4, 0.9), Color("fff4dc")]]
		if key == "north":   # auf Schnee sieht man nur kräftige Farben
			road_meshes = [[_build_roads(2.6, 0.5), Color("3c4450")], [_build_roads(1.4, 0.9), Color("ffd23c")]]

	func _height(x: int, y: int) -> float:
		match key:
			"world": return _world_height(x, y)
			"home": return _home_height(x, y)
			"alps": return _alps_height(x, y)
			"north": return _north_height(x, y)
			"desert": return _desert_height(x, y)
		return _coast_height(x, y)

	## Punkt auf dem Boden im Modell
	func ground(x: float, y: float) -> Vector3:
		var v := _at(int(x), int(y))
		return Vector3(x, v * _tall if v > 0.0 else maxf(v * 20.0, -5.0) - 1.0, y)

	func _at(x: int, y: int) -> float:
		return _h[clampi(y, 0, H - 1) * W + clampi(x, 0, W - 1)]

	static func _noise(s: int, f: float, octaves: int) -> FastNoiseLite:
		var n := FastNoiseLite.new()
		n.seed = s
		n.frequency = f
		n.fractal_octaves = octaves
		return n

	func _world_height(x: int, y: int) -> float:
		var wx := x + _fine.get_noise_2d(x + 900, y) * 16.0
		var wy := y + _fine.get_noise_2d(x, y + 900) * 16.0
		var sea := 1.0
		for l: Array in LOBES:
			sea *= 1.0 - clampf(1.15 - Vector2((wx - l[0]) / l[2], (wy - l[1]) / l[3]).length(), 0.0, 1.0)
		var m := 1.0 - sea + _coast.get_noise_2d(x, y) * 0.34 - 0.24
		var best := INF
		var rugged := 0.0
		var sum := 0.0
		for k in CENTERS.size():
			var d := Vector2((wx - CENTERS[k][0]) * 0.8, wy - CENTERS[k][1]).length()
			if d < best:
				best = d
				_region[y * W + x] = k
			var w := pow(maxf(0.0, 1.0 - d / 130.0), 4.0) + 1e-6
			sum += w
			rugged += w * RUGGED[k]
		if m <= 0.0:
			return m
		var peaks := pow(_ridge.get_noise_2d(x, y) * 0.5 + 0.5, 1.6) * 0.85 + _hill.get_noise_2d(x, y) * 0.2
		return 0.03 + minf(m, 0.5) * 0.3 + smoothstep(0.0, 0.35, m) * rugged / sum * peaks

	func _home_height(x: int, y: int) -> float:
		var n := _coast.get_noise_2d(x, y)
		var m := clampf((236.0 - y + n * 46.0 - maxf(0.0, 60.0 - x) * 0.5) / 60.0, -1.0, 1.0)
		if m <= 0.0:
			return m
		var rise := smoothstep(300, 440, x) * smoothstep(150, 50, y) + smoothstep(170, 60, x) * smoothstep(80, 20, y) * 0.8 \
			+ 0.1 + 0.25 * smoothstep(70, 20, y)
		var v := 0.04 + m * 0.1 + rise * pow(_ridge.get_noise_2d(x, y) * 0.5 + 0.5, 1.5) * 0.8 + maxf(0.0, _hill.get_noise_2d(x, y)) * 0.22
		v = lerpf(v, 0.09, 1.0 - smoothstep(40, 80, Vector2((x - 240) * 0.8, (y - 164) * 1.3).length()))   # Felder
		var lake := Vector2((x - 350) / 38.0, (y - 134) / 17.0).length() + n * 0.7
		if lake < 1.0:
			return -0.12 * (1.0 - lake) - 0.01
		return lerpf(v, 0.05, 1.0 - smoothstep(1.0, 1.9, lake))

	## Große Bucht: links Klippen, in der Mitte Hafen und Strand, rechts Dünen, dahinter Moor und Berge
	func _coast_height(x: int, y: int) -> float:
		var n := _coast.get_noise_2d(x, y)
		var f := _fine.get_noise_2d(x * 1.3, y * 1.3)
		var bay := Vector2((x - 246) / 152.0, (y - 262) / 134.0).length()
		var m := clampf((bay - 1.0) * 1.8 + n * 0.30 + f * 0.06, -1.0, 1.0)
		for c: Array in [[304, 172, 17, 9], [326, 179, 6, 4], [186, 186, 8, 5]]:   # Inseln
			m = maxf(m, (1.0 - Vector2((x - c[0]) / float(c[2]), (y - c[1]) / float(c[3])).length()) * 0.4 + f * 0.12)
		if m <= 0.0:
			return m
		var cliff := smoothstep(200, 95, x) * smoothstep(60, 110, y)
		var back := smoothstep(78, 12, y)          # nach oben hin Gebirge bis an den Rand
		var ridge := pow(_ridge.get_noise_2d(x, y) * 0.5 + 0.5, 1.5)
		var v := 0.035 + m * 0.09 + cliff * (0.15 * smoothstep(0.0, 0.05, m) + ridge * 0.22) + maxf(0.0, _hill.get_noise_2d(x, y)) * 0.17 \
			+ back * (0.10 + ridge * 0.62) + ridge * 0.25 * smoothstep(440, 478, x) + ridge * 0.25 * smoothstep(40, 4, x)
		if x > 340:
			v += maxf(0.0, sin((x * 0.5 + y * 0.9) * 0.32 + f * 6.0)) * 0.05 * smoothstep(340, 390, x) * smoothstep(126, 156, y)
		var bog := bog_at(x, y)
		v = lerpf(0.05 + maxf(0.0, f) * 0.02, v, smoothstep(0.7, 1.2, bog))
		return -0.05 if bog < 0.85 and f < -0.16 else v

	## Täler entlang der Straßen, dazwischen Grate; hinten und an den Seiten am höchsten
	func _alps_height(x: int, y: int) -> float:
		var n := _coast.get_noise_2d(x, y)
		var f := _fine.get_noise_2d(x * 1.3, y * 1.3)
		var p := Vector2(x + n * 14.0, y + f * 10.0)
		var road := INF
		for r: Array in ROADS.alps:
			for k in r.size() - 1:
				road = minf(road, p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(r[k][0], r[k][1]), Vector2(r[k + 1][0], r[k + 1][1]))))
		var ridge := pow(_ridge.get_noise_2d(x, y) * 0.5 + 0.5, 1.4)
		var back := smoothstep(130, 20, y)
		var v := 0.07 + maxf(0.0, _hill.get_noise_2d(x, y)) * 0.10 + 0.10 * back \
			+ smoothstep(6.0, 36.0, road) * (0.12 + ridge * (0.62 + 0.40 * back)) * (1.0 - 0.45 * smoothstep(180, 250, y))
		v = maxf(v, 0.98 - Vector2(x - SUMMIT.x, (y - SUMMIT.y) * 1.2).length() * 0.026 + f * 0.10)   # der Gipfel
		var lake := Vector2((x - 158) / 48.0, (y - 74) / 19.0).length() + n * 0.5
		if lake < 1.0 and y < DAM.y + 3:
			return -0.10 * (1.0 - lake) - 0.01
		if y < DAM.y + 3:
			v = lerpf(v, 0.10, 1.0 - smoothstep(1.0, 1.7, lake))
		var pit := pit_at(x, y)
		if pit < 1.0:   # Steinbruch mit Stufen
			v = 0.05 + floorf(pit * 5.0) * 0.045
		return maxf(v, 0.02)

	func pit_at(x: int, y: int) -> float:
		return Vector2((x - 424) / 27.0, (y - 126) / 15.0).length() + _fine.get_noise_2d(x * 1.5, y * 1.5) * 0.25

	func bog_at(x: int, y: int) -> float:
		return Vector2((x - 238) / 66.0, (y - 62) / 19.0).length() + _coast.get_noise_2d(x, y) * 0.5

	## Geschwungene Linie durch die Punkte, etwa alle 0,7 Bildpunkte ein Punkt
	func _curve(c: Array, wobble: float) -> PackedVector2Array:
		var curve := Curve2D.new()
		curve.bake_interval = 0.7
		for k in c.size():
			var a := Vector2(c[maxi(k - 1, 0)][0], c[maxi(k - 1, 0)][1])
			var b := Vector2(c[mini(k + 1, c.size() - 1)][0], c[mini(k + 1, c.size() - 1)][1])
			curve.add_point(Vector2(c[k][0], c[k][1]), (a - b) / 6.0, (b - a) / 6.0)
		var out := PackedVector2Array()
		for q in curve.get_baked_points():
			out.append(q + Vector2(_hill.get_noise_2d(q.x * 1.5, q.y * 1.5), _hill.get_noise_2d(q.x * 1.5 + 500.0, q.y * 1.5)) * wobble * 1.6)
		return out

	## Legt die Straßen auf weiche Höhen und nimmt alles weg, was zwischen ihnen und der Kamera steht.
	func _clear_roads() -> void:
		var eye: Vector3 = VIEW[key].eye
		var levels := []
		for r: PackedVector2Array in roads:
			var level := PackedFloat32Array()
			for q in r:
				level.append(maxf(_at(int(q.x), int(q.y)), 0.05))
			for pass_ in 2:
				var soft := level.duplicate()
				for i in level.size():
					var sum := 0.0
					for k in range(-14, 15):
						sum += level[clampi(i + k, 0, level.size() - 1)]
					soft[i] = sum / 29.0
				level = soft
			levels.append(level)
			for i in r.size():
				for dy in range(-6, 7):
					for dx in range(-6, 7):
						var x := int(r[i].x) + dx
						var y := int(r[i].y) + dy
						if x < 0 or y < 0 or x >= W or y >= H:
							continue
						var near := 1.0 - smoothstep(3.0, 6.5, Vector2(dx, dy).length())
						if near > 0.0:
							var v := _h[y * W + x]
							# Mehrere Straßenpunkte wirken auf dieselbe Stelle, deshalb nur ein Teil
							_h[y * W + x] = lerpf(v, level[i], near if near >= 1.0 else near * 0.12) if v > 0.0 or near >= 1.0 else v
		for k in roads.size():
			var r: PackedVector2Array = roads[k]
			for i in range(0, r.size(), 2):
				var top: float = levels[k][i] * _tall
				var to := Vector2(eye.x, eye.z) - r[i]
				var climb := (eye.y - top) / to.length() * 0.75
				var dir := to.normalized()
				for d in range(1, 34):
					for lat in range(-9, 10):
						var q := r[i] + dir * d + dir.orthogonal() * lat
						var x := int(q.x)
						var y := int(q.y)
						if x < 0 or y < 0 or x >= W or y >= H:
							continue
						var cap := (top + d * climb + maxf(0.0, absf(lat) - 3.0) * 1.3) / _tall
						if _h[y * W + x] > cap:
							_h[y * W + x] = cap

	static func _pick(list: Array, t: float) -> Color:
		return Color(list[clampi(int(t * list.size()), 0, list.size() - 1)])

	func _paint() -> void:
		colors = Image.create_empty(W, H, false, Image.FORMAT_RGB8)
		for y in H:
			for x in W:
				var v := _h[y * W + x]
				var dither: float = (BAYER[(y % 4) * 4 + x % 4] + 0.5) / 16.0 - 0.5
				colors.set_pixel(x, y, _sea_color(x, y, v, dither) if v <= 0.0 else _ground_color(x, y, v, dither))
		if key == "home":
			_paint_fields()
		for c: Array in RIVERS[key]:
			for q in _curve(c, 9.0):
				var x := int(q.x)
				var y := int(q.y)
				if x < 0 or y < 0 or x >= W - 1 or y >= H - 1 or _at(x, y) <= 0.0:
					continue
				for o: Array in [[0, 0]] if _world else [[0, 0], [1, 0], [0, 1]]:
					colors.set_pixel(x + o[0], y + o[1], Color("4a90b4"))
					_wet[(y + o[1]) * W + x + o[0]] = 1

	func _sea_color(x: int, y: int, v: float, dither: float) -> Color:
		var near := clampf(1.0 + v * (3.2 if _world else 2.2), 0.0, 0.999)
		if near > 0.93 and (y * 3 + x) % 7 < 5:
			return Color("8fc0cc")   # Brandung
		return _pick(SEA, near * near + dither * 0.16)

	func _ground_color(x: int, y: int, v: float, dither: float) -> Color:
		var r := _region[y * W + x]
		var n := _hill.get_noise_2d(x * 2.4 + 300.0, y * 2.4) * 0.5 + 0.5
		if key == "coast":
			return _coast_color(x, y, v, n, dither)
		if key == "alps":
			return _alps_color(x, y, v, n, dither)
		if key == "north":
			return _north_color(x, y, v, n, dither)
		if key == "desert":
			return _desert_color(x, y, v, n, dither)
		if r == 4:   # Wüste mit Dünen
			if v < 0.055:
				return Color("eac684")
			var c := _pick(GROUND[4], n * 0.9 + dither * 0.22)
			return c.darkened(0.13) if sin((x * 0.35 + y * 1.1) * 0.55 + _fine.get_noise_2d(x, y) * 7.0) > 0.75 else c
		if v > 0.56 + dither * 0.12 + (0.0 if _world else 0.1):
			return Color("eef2f6")
		if v < 0.055 and r != 3 and _world:
			return Color("e0cd92")
		if v > 0.40 + dither * 0.1 and r != 3:
			return _pick(["70747e", "7f838d", "9297a0"], n + dither * 0.3)
		return _pick(GROUND[r], n * 0.9 + dither * 0.22 + v * 0.4)

	func _alps_color(x: int, y: int, v: float, n: float, dither: float) -> Color:
		if pit_at(x, y) < 1.05:
			return _pick(["8a8378", "9c958a", "b0a898", "c0b8a6"], n * 0.5 + fposmod(v * 11.0, 0.5) + dither * 0.3)
		if v > 0.50 + dither * 0.10 + n * 0.08:
			return Color("eef2f6") if dither > -0.3 else Color("d8e2ec")
		var steep := absf(_at(x, y + 2) - _at(x, y - 2)) + absf(_at(x + 2, y) - _at(x - 2, y))
		if v > 0.34 + dither * 0.12 or steep > 0.13:
			return _pick(["5c6069", "6c707a", "7e828c", "9297a0"], n * 0.8 + dither * 0.4)
		return _pick(["447a3c", "559046", "6aa552", "86b85e"], n * 0.9 + dither * 0.22 + v * 0.5)

	const LAKES := [[154, 128, 52, 20], [318, 118, 60, 21], [404, 62, 40, 17], [104, 78, 38, 18], [232, 186, 60, 13], [330, 156, 34, 11], [258, 52, 30, 11]]

	## Abstand zu den Seen des Nordens, unter 1 = auf dem Eis
	func lake_at(x: int, y: int) -> float:
		var best := 9.0
		for c: Array in LAKES:
			best = minf(best, Vector2((x - c[0]) / float(c[2]), (y - c[1]) / float(c[3])).length())
		return best + _coast.get_noise_2d(x * 1.4, y * 1.4) * 0.55 + _fine.get_noise_2d(x * 1.5, y * 1.5) * 0.15

	## Gletscher oben am Rand, über 0 = Eis
	func ice_at(x: int, y: int) -> float:
		var top := 1.0 - Vector2((x - 322) / 62.0, (y - 14) / 28.0).length()
		var tongue := 1.0 - absf(x - 306 - 8.0 * sin(y * 0.09)) / 13.0 if y < 50 else -1.0
		return maxf(top, tongue) + _fine.get_noise_2d(x * 1.2, y * 1.2) * 0.25

	## Lavafeld rund um den Feuerberg, unter 1 = Lava
	func fire_at(x: int, y: int) -> float:
		return Vector2((x - 397) / 46.0, (y - 203) / 25.0).length() + _coast.get_noise_2d(x * 1.3, y * 1.3) * 0.5

	func _north_height(x: int, y: int) -> float:
		var f := _fine.get_noise_2d(x * 1.3, y * 1.3)
		var ridge := pow(_ridge.get_noise_2d(x, y) * 0.5 + 0.5, 1.5)
		var v := 0.10 + maxf(0.0, _hill.get_noise_2d(x, y)) * 0.22 + maxf(0.0, f) * 0.03 + ridge * 0.34 * smoothstep(62, 0, y)
		var cone := Vector2(x - FIRE.x, (y - FIRE.y) * 1.25).length()
		v = maxf(v, 0.62 - cone * 0.017 + f * 0.04) if cone > 6.5 else 0.46   # Feuerberg mit Krater
		var g := ice_at(x, y)
		if g > 0.0:
			v = lerpf(v, 0.24 + 0.24 * smoothstep(60, 0, y) + f * 0.02, smoothstep(0.0, 0.35, g))
		return lerpf(0.045, v, smoothstep(1.0, 1.5, lake_at(x, y)))

	func _north_color(x: int, y: int, v: float, n: float, dither: float) -> Color:
		var steep := absf(_at(x, y + 2) - _at(x, y - 2)) + absf(_at(x + 2, y) - _at(x - 2, y))
		if lake_at(x, y) < 1.02:   # Eis mit Rissen
			var crack := absf(_hill.get_noise_2d(x * 3.0, y * 3.0))
			return Color("e2f2f8") if crack < 0.022 else _pick(["6ba6c6", "7fb6d2", "95c6dc", "aed6e6"], n * 0.9 + dither * 0.3)
		if ice_at(x, y) > 0.06:
			if sin(y * 0.9 + _fine.get_noise_2d(x * 1.2, y * 1.2) * 9.0 + x * 0.12) > 0.72:
				return Color("5fa6cc")
			return _pick(["9ccfe6", "b4def0", "cdeaf6", "e4f5fb"], n * 0.7 + dither * 0.35 + 0.15)
		if fire_at(x, y) < 1.0:
			if Vector2(x - FIRE.x, (y - FIRE.y) * 1.25).length() < 7.0:
				return Color("ff7a28") if dither > -0.2 else Color("ffc840")
			for c: Array in SPRINGS:
				var to := Vector2(x - c[0], (y - c[1]) * 1.4).length()
				if to < 4.5:
					return Color("3fc0b8") if to < 3.0 else Color("d8e8c8")
			return _pick(["26262c", "33333a", "42424a", "56565e", "c4d0da"], n * 0.75 + dither * 0.3 + 0.1)
		if steep > 0.15:
			return _pick(["545b68", "687080", "808897", "a4adba"], n * 0.8 + dither * 0.4)
		return _pick(["bccbd9", "cddae5", "dde7ef", "edf3f8"], n * 0.9 + dither * 0.25 + 0.05)

	const OASES := [[204, 180, 16, 10], [404, 168, 11, 7]]
	const SALT := [[332, 134, 58, 19]]
	const MESAS := [[58, 74, 30], [104, 90, 17], [64, 186, 24], [170, 52, 22], [36, 122, 15], [150, 134, 13], [250, 40, 16]]

	static func _spot(list: Array, x: int, y: int) -> float:
		var best := 9.0
		for c: Array in list:
			best = minf(best, Vector2((x - c[0]) / float(c[2]), (y - c[1]) / float(c[3])).length())
		return best

	func salt_at(x: int, y: int) -> float:
		return _spot(SALT, x, y) + _coast.get_noise_2d(x * 1.4, y * 1.4) * 0.4

	func oasis_at(x: int, y: int) -> float:
		return _spot(OASES, x, y) + _fine.get_noise_2d(x * 1.6, y * 1.6) * 0.35

	## 0..1: wie sehr hier Dünen liegen; links ist Fels, rechts das Sandmeer
	func dune_at(x: int, y: int) -> float:
		return smoothstep(210, 290, x + _coast.get_noise_2d(x, y) * 60.0)

	func _desert_height(x: int, y: int) -> float:
		var n := _coast.get_noise_2d(x, y)
		var f := _fine.get_noise_2d(x * 1.3, y * 1.3)
		var v := 0.07 + maxf(0.0, _hill.get_noise_2d(x, y)) * 0.10 + maxf(0.0, f) * 0.02
		var saw := fposmod(((x * 0.42 + y * 1.05) * 0.135 + n * 4.2 + f * 0.35) / TAU, 1.0)
		v += dune_at(x, y) * (0.17 + 0.14 * n) * (smoothstep(0.0, 0.72, saw) * (1.0 - smoothstep(0.72, 1.0, saw)))
		v += pow(_ridge.get_noise_2d(x, y) * 0.5 + 0.5, 1.6) * 0.42 * smoothstep(46, 0, y)
		for c: Array in MESAS:   # Tafelberge mit Stufen
			var d := Vector2(x - c[0], (y - c[1]) * 1.35).length() / float(c[2]) + n * 0.7 + f * 0.25
			var top := 0.34 + 0.20 * fposmod(c[0] * 0.37, 1.0)
			v = maxf(v, 0.10 + top * (0.45 * (1.0 - smoothstep(0.92, 1.05, d)) + 0.55 * (1.0 - smoothstep(0.62, 0.74, d))))
		v = lerpf(0.05, v, smoothstep(1.0, 1.35, salt_at(x, y)))
		return lerpf(0.05, v, smoothstep(0.7, 1.3, oasis_at(x, y)))

	func _desert_color(x: int, y: int, v: float, n: float, dither: float) -> Color:
		var steep := absf(_at(x, y + 2) - _at(x, y - 2)) + absf(_at(x + 2, y) - _at(x - 2, y))
		var o := oasis_at(x, y)
		if o < 0.34:
			return Color("3f9db8")
		if o < 1.0:
			return _pick(["3f7a34", "549046", "6aa552"], n + dither * 0.3)
		if salt_at(x, y) < 1.02:   # Salz mit Rissen
			return Color("c9b8b0") if absf(_hill.get_noise_2d(x * 3.4, y * 3.4)) < 0.028 else _pick(["e8e2de", "f2eeea", "faf8f5"], n + dither * 0.3)
		var rock := 0.0
		for c: Array in MESAS:
			rock = maxf(rock, 1.0 - smoothstep(0.9, 1.3, Vector2(x - c[0], (y - c[1]) * 1.35).length() / float(c[2]) + _coast.get_noise_2d(x, y) * 0.7))
		if rock > 0.35 or steep > 0.17 and dune_at(x, y) < 0.5 or steep > 0.34:
			return _pick(["8a3f22", "a3512c", "bc6636", "cf7c46", "9a4a28"], fposmod(v * 13.0 + n * 0.5, 1.0) * 0.9 + dither * 0.2)
		return _pick(["b8702e", "cc8438", "dc9a4a", "e8ae5e", "f2c47a"], n * 0.25 + dither * 0.2 + clampf((_at(x + 2, y + 3) - _at(x - 2, y - 3)) * -5.0 + 0.45, 0.0, 0.75))

	func _coast_color(x: int, y: int, v: float, n: float, dither: float) -> Color:
		if bog_at(x, y) < 0.95:
			return _pick(["4f5a34", "5f6638", "74703e", "6a5a3a"], n + dither * 0.3)
		if x > 345 + n * 30.0 and y > 126 and v < 0.17:
			return _pick(["d8c284", "e4d096", "c8b476", "a8a860"], n * 0.8 + dither * 0.4)
		var sea := INF
		for o: Vector2i in [Vector2i(0, 5), Vector2i(4, 3), Vector2i(-4, 3), Vector2i(5, 0), Vector2i(-5, 0), Vector2i(0, 2), Vector2i(2, 0), Vector2i(-2, 0)]:
			if _at(x + o.x, y + o.y) <= 0.0:
				sea = minf(sea, Vector2(o).length())
		if sea < 3.2 + n * 2.0 and v < 0.12:
			return Color("e4d3a0") if n > 0.3 else Color("d6c28c")
		if absf(_at(x, y + 2) - _at(x, y - 2)) + absf(_at(x + 2, y) - _at(x - 2, y)) > 0.10 or sea < 6.0 and v > 0.13:
			return _pick(["54575f", "666a72", "7c8087", "93969b"], n * 0.7 + dither * 0.5 + 0.1)
		if v > 0.62 + dither * 0.12:
			return Color("eef2f6")
		if v > 0.42 + dither * 0.1:
			return _pick(["70747e", "7f838d", "9297a0"], n + dither * 0.3)
		return _pick(["4a7a50", "5a8c56", "70a060", "88b068"], n * 0.9 + dither * 0.22 + v * 0.3)

	func _paint_fields() -> void:
		for y in range(128, 206):
			for x in range(170, 318):
				var q := Vector2(x - 240, y - 166).rotated(-0.22)
				if Vector2(q.x / 64.0, q.y / 33.0).length() + _fine.get_noise_2d(x * 0.8, y * 0.8) * 0.5 > 1.0 or _at(x, y) <= 0.0:
					continue
				var cx := floori(q.x / 21.0)
				var shift := (cx % 2) * 5
				var cy := floori((q.y + shift) / 13.0)
				var in_x := fposmod(q.x, 21.0)
				var in_y := fposmod(q.y + shift, 13.0)
				var c := Color(FIELDS[posmod(cx * 7 + cy * 3, 6)])
				if in_x < 1.1 or in_y < 1.1:
					c = Color("4f7a3a")
				elif int(in_y if posmod(cx + cy, 2) == 0 else in_x) % 3 == 0:
					c = c.darkened(0.1)
				colors.set_pixel(x, y, c)

	func _plant() -> void:
		# Neben den Straßen frei, zur Kamera hin etwas weiter
		var free := PackedByteArray()
		free.resize(W * H)
		for r: PackedVector2Array in roads:
			for q in r:
				for dy in range(-3, 9):
					for dx in range(-4, 5):
						free[clampi(int(q.y) + dy, 0, H - 1) * W + clampi(int(q.x) + dx, 0, W - 1)] = 1
		var rng := RandomNumberGenerator.new()
		rng.seed = 4
		var step := 5 if _world else 6
		for gy in range(8, H - 2, step - 1):
			for gx in range(4, W - 4, step):
				var x := clampi(gx + rng.randi_range(-2, 2), 3, W - 4)
				var y := gy + rng.randi_range(-1, 1)
				var roll := rng.randf()
				var keep := rng.randf()
				var i := y * W + x
				var v := _h[i]
				var r := _region[i]
				if r == 4 or v < 0.045 or v > (0.5 if r == 3 else 0.36) or free[i] or _wet[i] or _wet[i - 2] or _wet[i + 2]:
					continue
				if _fine.get_noise_2d(x * 1.1 + 40.0, y * 1.1) < [0.02, 0.10, -0.06, 0.06][r] - (0.0 if _world else 0.06):
					continue
				if key == "home" and Vector2((x - 240) / 74.0, (y - 166) / 40.0).length() < 1.0 and keep < 0.93:
					continue
				if key == "desert":   # Palmen an den Oasen, sonst ein paar dürre Büsche
					var o := oasis_at(x, y)
					if o < 1.25 and o > 0.4 or keep < 0.05 and salt_at(x, y) > 1.2 and v < 0.2:
						trees.append({"x": x, "y": y, "leafy": o < 1.25, "size": 1.0 if o < 1.25 else 0.55, "color": Color("3f8a34").lightened(roll * 0.15) if o < 1.25 else Color("8a7a40")})
					continue
				if key == "north":
					if lake_at(x, y) > 1.15 and ice_at(x, y) < -0.1 and fire_at(x, y) > 1.05 and keep < 0.95:
						trees.append({"x": x, "y": y, "leafy": false, "size": 1.1 * (0.8 + roll * 0.45), "color": Color("e6eef4") if roll > 0.72 else Color("2c5648").lightened(roll * 0.22)})
					continue
				if key == "coast" and keep < 0.88 and x > 340 and y > 122:
					continue   # Dünen
				var leafy := roll > (0.95 if key == "alps" else 0.75) and r < 2
				trees.append({"x": x, "y": y, "leafy": leafy, "size": (0.75 if _world else 1.15) * (0.8 + roll * 0.4),
					"color": Color("6f9a3c") if leafy else Color(["2f6034", "33705a", "33583c", "c8d6de"][r]).lightened(roll * 0.1)})

	func _build_ground() -> Array:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for y in range(0, H - CELL, CELL):
			for x in range(0, W - CELL, CELL):
				var v := [ground(x, y), ground(x + CELL, y), ground(x, y + CELL), ground(x + CELL, y + CELL)]
				for t: Array in [[0, 1, 2], [1, 3, 2]]:
					st.set_normal((v[t[2]] - v[t[0]]).cross(v[t[1]] - v[t[0]]).normalized())
					for k: int in t:
						st.set_uv(Vector2(v[k].x / W, v[k].z / H))
						st.add_vertex(v[k])
		return st.commit_to_arrays()

	## Höhe des gebauten Netzes, das gröber ist als die Karte
	func _mesh_y(q: Vector2) -> float:
		var x := int(q.x / CELL) * CELL
		var y := int(q.y / CELL) * CELL
		var f := (q - Vector2(x, y)) / CELL
		var b := ground(x + CELL, y).y
		var c := ground(x, y + CELL).y
		if f.x + f.y <= 1.0:
			var a := ground(x, y).y
			return a + (b - a) * f.x + (c - a) * f.y
		var d := ground(x + CELL, y + CELL).y
		return d + (c - d) * (1.0 - f.x) + (b - d) * (1.0 - f.y)

	func road_point(q: Vector2, lift: float) -> Vector3:
		return Vector3(q.x, maxf(_mesh_y(q), 0.2) + lift, q.y)

	func _build_roads(half: float, lift: float) -> Array:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for r: PackedVector2Array in roads:
			for i in range(0, r.size() - 2, 2):
				var j := mini(i + 2, r.size() - 1)
				var n0 := (r[j] - r[maxi(i - 2, 0)]).normalized().orthogonal() * half
				var n1 := (r[mini(j + 2, r.size() - 1)] - r[i]).normalized().orthogonal() * half
				var v := [road_point(r[i] - n0, lift), road_point(r[i] + n0, lift), road_point(r[j] - n1, lift), road_point(r[j] + n1, lift)]
				for k in [0, 1, 2, 1, 3, 2]:
					st.set_normal(Vector3.UP)
					st.add_vertex(v[k])
		return st.commit_to_arrays()

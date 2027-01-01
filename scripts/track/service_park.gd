extends Node3D
## Serviceplatz hinter dem Ziel (nur in der Rallye vor einem Service): Teamzelt über der Fahrbahn, Transporter, Reifen,
## Werkzeug und die Mannschaft. Hält das Auto in der Box, öffnet main.gd die Service-Seite.
## Ursprung = Mitte der Box, -Z = Fahrtrichtung. set_working() stellt die Leute
## vom Fahrbahnrand ans Auto; sie bewegen nur die Arme, zwei Pixelbilder im Wechsel.

const TrackBuilder := preload("res://scripts/track/track_builder.gd")
const CarLift := preload("res://scripts/track/car_lift.gd")
const HALF := Vector2(5.4, 4.6)      ## halbe Zeltgröße (quer, längs); die Fahrbahn bleibt frei
const BOX := Vector2(2.2, 3.4)       ## halbe Größe der Box, in der das Auto stehen muss
const STOP_KMH := 8.0
const JACKET := Color(0.80, 0.13, 0.11)
## Haltung, Platz beim Warten, Platz am Auto
const CREW := [
	["stand", Vector3(-3.3, 0, -2.6), Vector3(-1.0, 0, -2.75)],
	["kneel", Vector3(-3.4, 0, 0.2), Vector3(1.6, 0, -1.25)],
	["kneel", Vector3(3.4, 0, -1.0), Vector3(1.6, 0, 1.35)],
	["stand", Vector3(3.3, 0, 1.8), Vector3(-1.75, 0, -0.6)],
	["wave", Vector3(-3.1, 0, -4.6), Vector3(-2.7, 0, -3.4)],
]

var tb: TrackBuilder
var lift: CarLift                    ## Hebebühne im Boden der Box
var _crew: Array[Sprite3D] = []
var _frames: Array = []              ## je Person zwei Bilder
var _working := false
var _goal: Array[Vector3] = []       ## wohin jeder gerade läuft
var _t := 0.0


func build(builder: TrackBuilder) -> void:
	tb = builder
	_tent()
	for side: float in [-1.0, 1.0]:
		_truck(Vector3(side * 9.2, 0, 3.0), side)
	_equipment()
	for i in CREW.size():
		var s := Sprite3D.new()
		_frames.append([_crew_tex(CREW[i][0], i, false), _crew_tex(CREW[i][0], i, true)])
		s.texture = _frames[i][0]
		s.pixel_size = 0.11
		s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		s.shaded = false
		add_child(s)
		_crew.append(s)
	set_working(false)


## Beim Warten winkt nur der Einweiser, am Auto arbeiten alle, jeder in seinem Takt.
func _process(delta: float) -> void:
	_t += delta
	for i in _crew.size():
		var busy: bool = _working or CREW[i][0] == "wave"
		_crew[i].position = _crew[i].position.move_toward(_goal[i], 5.0 * delta)
		_crew[i].texture = _frames[i][int(_t / (0.28 + 0.07 * i)) % 2 if busy else 0]


## Steht das Auto in der Box?
func holds(car: RigidBody3D) -> bool:
	var p := to_local(car.global_position)
	return absf(p.x) < BOX.x and absf(p.z) < BOX.y and car.linear_velocity.length() * 3.6 < STOP_KMH


## true = Mannschaft am Auto, false = sie wartet am Rand.
func set_working(on: bool) -> void:
	_working = on
	_goal.resize(_crew.size())
	for i in _crew.size():
		_send(i, CREW[i][2 if on else 1])
		if not on and _t == 0.0:
			_crew[i].position = _goal[i]


## Einzelne Leute an andere Plätze schicken: {Nummer in CREW -> Platz}
func place_crew(places: Dictionary) -> void:
	_working = true
	for i: int in places:
		_send(i, places[i])


func _send(i: int, p: Vector3) -> void:
	_goal[i] = p + Vector3.UP * (_ground(p) + _crew[i].texture.get_height() * 0.055)


func _ground(p: Vector3) -> float:
	var w := tb.to_local(to_global(p))
	return tb.terrain_height_at(w.x, w.z) - position.y + (0.05 if absf(p.x) < 3.0 else 0.0)


# --- Bau ----------------------------------------------------------------------

func _flat(c: Color, salt: int) -> StandardMaterial3D:
	return tb._mat(tb._tex_noise(16, c, 0.03, salt))


func _box(c: Vector3, s: Vector3, m: Material) -> void:
	var b := BoxMesh.new()
	b.size = s
	b.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.position = c
	add_child(mi)


func _solid(c: Vector3, s: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = s
	cs.shape = b
	body.position = c
	body.add_child(cs)
	add_child(body)


func _tent() -> void:
	var metal: Material = tb._mats["metal"]
	for x: float in [-HALF.x, HALF.x]:
		for z: float in [-HALF.y, HALF.y]:
			var g := _ground(Vector3(x, 0, z))
			_box(Vector3(x, g + 1.8, z), Vector3(0.14, 3.7, 0.14), metal)
			_solid(Vector3(x, g + 1.8, z), Vector3(0.2, 3.7, 0.2))
	# Dach in Rot-Weiß, vorn und hinten ein Banner
	var red := _flat(JACKET, 201)
	var white := _flat(Color(0.93, 0.93, 0.92), 202)
	for k in 5:
		var roof := PrismMesh.new()
		var len := HALF.y * 2.0 / 5.0
		roof.size = Vector3(HALF.x * 2.0 + 0.6, 1.3, len)
		roof.material = red if k % 2 == 0 else white
		var mi := MeshInstance3D.new()
		mi.mesh = roof
		mi.position = Vector3(0, 4.2, -HALF.y + len * (k + 0.5))
		add_child(mi)
	for z: float in [-HALF.y, HALF.y]:
		tb._gate_panel(self, tb._tex_gate_banner("SERVICE"), 5.6, Vector3(0, 3.55 + 0.45, z), 0.06)
	# Bodenmarkierung der Box
	var img := Image.create(20, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.17, 0.18, 0.20))
	for y in 32:
		for x in 20:
			if x < 1 or x > 18 or y < 1 or y > 30:
				img.set_pixel(x, y, Color(1.0, 0.78, 0.10))
	var plane := PlaneMesh.new()
	plane.size = BOX * 2.0
	plane.material = tb._mat(tb._img_tex(img))
	var mark := MeshInstance3D.new()
	mark.mesh = plane
	mark.position.y = 0.075
	add_child(mark)
	lift = CarLift.new()
	lift.position.y = mark.position.y
	add_child(lift)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 3.3, -1.5)
	lamp.omni_range = 9.0
	lamp.light_energy = 1.6
	lamp.light_color = Color(1.0, 0.93, 0.80)
	add_child(lamp)


## Weißer Transporter mit Rallye-Streifen, Heck zum Zelt gedreht wäre zu eng: steht längs.
func _truck(at: Vector3, side: float) -> void:
	var g := _ground(at)
	var body := _flat(Color(0.93, 0.93, 0.92), 203)
	var dark := _flat(Color(0.10, 0.11, 0.14), 204)
	_box(at + Vector3(0, g + 1.75, 0.6), Vector3(2.3, 2.5, 5.6), body)
	_box(at + Vector3(0, g + 1.25, -3.1), Vector3(2.2, 1.5, 1.8), body)
	_box(at + Vector3(0, g + 2.2, -2.7), Vector3(2.0, 0.9, 1.1), dark)
	var y := g + 1.0
	for s: Array in [[0.34, tb.GATE_RED], [0.16, tb.GATE_YELLOW]]:
		_box(at + Vector3(0, y + s[0] * 0.5, 0.6), Vector3(2.34, s[0], 5.62), _flat(s[1], 205))
		y += s[0]
	for z: float in [-2.9, 2.2]:
		for x: float in [-1.0, 1.0]:
			_wheel(at + Vector3(x, g + 0.42, z), 0.42, true)
	_solid(at + Vector3(0, g + 1.5, -0.3), Vector3(2.3, 3.0, 7.4))
	var img := Image.create(72, 14, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.93, 0.93, 0.92))
	tb._paint_text(img, "GROUP P", 3, 1, tb.GATE_INK)
	var quad := QuadMesh.new()
	quad.size = Vector2(5.0, 5.0 * 14.0 / 72.0)
	quad.material = tb._mat(tb._img_tex(img))
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.position = at + Vector3(-side * 1.18, g + 2.3, 0.6)
	mi.rotation.y = -side * PI * 0.5
	add_child(mi)


func _wheel(at: Vector3, r: float, upright: bool) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = 0.26
	c.radial_segments = 10
	c.rings = 1
	c.material = _flat(Color(0.09, 0.09, 0.10), 206)
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.position = at
	if upright:
		mi.rotation.z = PI * 0.5
	add_child(mi)


func _equipment() -> void:
	var red := _flat(JACKET, 201)
	var steel := _flat(Color(0.55, 0.57, 0.60), 207)
	var blue := _flat(Color(0.18, 0.32, 0.70), 208)
	# Reifenstapel
	for e: Array in [[-3.7, 2.2, 4], [-3.8, 3.1, 3], [3.8, 3.2, 4]]:
		var g := _ground(Vector3(e[0], 0, e[1]))
		for k in int(e[2]):
			_wheel(Vector3(e[0], g + 0.14 + k * 0.27, e[1]), 0.36, false)
	# Werkzeugwagen und Werkbank
	var t := Vector3(-3.7, 0, -1.2)
	t.y = _ground(t)
	_box(t + Vector3(0, 0.55, 0), Vector3(0.6, 0.9, 1.0), red)
	for k in 3:
		_box(t + Vector3(0.31, 0.3 + k * 0.25, 0), Vector3(0.02, 0.05, 0.8), steel)
	var w := Vector3(3.8, 0, 0.6)
	w.y = _ground(w)
	_box(w + Vector3(0, 0.85, 0), Vector3(0.8, 0.08, 2.0), steel)
	for z: float in [-0.9, 0.9]:
		_box(w + Vector3(0, 0.42, z), Vector3(0.7, 0.8, 0.08), steel)
	_box(w + Vector3(0, 1.0, -0.4), Vector3(0.4, 0.24, 0.6), red)
	# Kanister
	for k in 3:
		_box(Vector3(3.7, _ground(Vector3(3.7, 0, -2.6)) + 0.25, -2.4 - k * 0.4), Vector3(0.42, 0.5, 0.24), blue)


## Mechaniker: rote Teamjacke, gelbe Mütze, dunkle Hose.
func _crew_tex(pose: String, i: int, second: bool) -> ImageTexture:
	var skin := Color(0.92, 0.72, 0.56) if i % 3 != 2 else Color(0.62, 0.44, 0.30)
	var pants := Color(0.13, 0.14, 0.18)
	var kneel := pose == "kneel"
	var img := Image.create(8, 12 if kneel else 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	img.fill_rect(Rect2i(2, 0, 4, 2), Color(1.0, 0.78, 0.10))
	img.fill_rect(Rect2i(2, 2, 4, 3), skin)
	img.set_pixel(3, 3, Color(0.1, 0.1, 0.1))
	img.set_pixel(5, 3, Color(0.1, 0.1, 0.1))
	img.fill_rect(Rect2i(1, 5, 6, 5 if kneel else 6), JACKET)
	img.fill_rect(Rect2i(1, 7, 6, 1), Color(0.96, 0.96, 0.94))
	if second and pose != "wave":
		# Arme nach vorn am Werkzeug, der eine höher als der andere
		img.fill_rect(Rect2i(0, 4, 1, 3), JACKET)
		img.fill_rect(Rect2i(7, 6, 1, 3), JACKET)
		img.set_pixel(0, 3, skin)
		img.set_pixel(7, 9, skin)
	elif pose == "wave" and not second:
		img.fill_rect(Rect2i(0, 1, 1, 5), JACKET)
		img.fill_rect(Rect2i(7, 1, 1, 5), JACKET)
		img.set_pixel(0, 0, skin)
		img.set_pixel(7, 0, skin)
	else:
		img.fill_rect(Rect2i(0, 6, 1, 4), JACKET)
		img.fill_rect(Rect2i(7, 6, 1, 4), JACKET)
		img.set_pixel(0, 10, skin)
		img.set_pixel(7, 10, skin)
	if kneel:
		img.fill_rect(Rect2i(1, 10, 6, 1), pants)
		img.fill_rect(Rect2i(0, 11, 7, 1), pants)
	else:
		img.fill_rect(Rect2i(2, 11, 4, 4), pants)
		img.fill_rect(Rect2i(2, 15, 4, 1), Color(0.08, 0.06, 0.05))
	return tb._img_tex(img)

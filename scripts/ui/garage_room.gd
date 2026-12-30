extends Node
## Die Garage als kleiner 3D-Raum hinter den Menüseiten GARAGE und LOOK. Zeigt eine Kopie des
## echten Autos mit Lack und Dellen; spot() sagt, wo ein Punkt am Auto im 480x270-Bild liegt.

const Kit := preload("res://scripts/car/car_kit.gd")
const SIZE := Vector2i(960, 540)
const GRID := Vector2(480, 270)
const EYE := Vector3(3.9, 1.95, -5.6)
const AIM := Vector3(0, 0.55, 0)
const FOV := 44.0

var _vp: SubViewport
var _view: TextureRect
var _car: Node3D


## Muss vor der Pixelfläche des Menüs eingehängt werden, damit das Bild darunter liegt.
func _ready() -> void:
	_view = TextureRect.new()
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.visible = false
	add_child(_view)
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func close() -> void:
	_view.visible = false
	if _vp:
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


## visual = Knoten "Visual" des echten Autos
func show_car(visual: Node3D) -> void:
	if _vp == null:
		_build()
	if _car:
		_car.queue_free()
		_vp.remove_child(_car)
	_car = visual.duplicate(0)
	var lights := _car.get_node_or_null("Lights")
	if lights:
		lights.free()
	_car.transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.68 + Kit.stand(visual), 0))
	_vp.add_child(_car)
	_view.visible = true
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	_view.texture = _vp.get_texture()


## Punkt am Auto (Koordinaten des Modells) -> Bildpunkt
static func spot(p: Vector3) -> Vector2:
	var cam := Transform3D(Basis.IDENTITY, EYE).looking_at(AIM).affine_inverse()
	var q := cam * (p + Vector3(0, 0.68, 0))
	var zoom := GRID.y * 0.5 / tan(deg_to_rad(FOV) * 0.5)
	return Vector2(GRID.x * 0.5 - q.x / q.z * zoom, GRID.y * 0.5 + q.y / q.z * zoom).round()


func _build() -> void:
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.own_world_3d = true
	add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("3a3f49")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c4ccd8")
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var cam := Camera3D.new()
	cam.fov = FOV
	cam.transform = Transform3D(Basis.IDENTITY, EYE).looking_at(AIM)
	_vp.add_child(cam)
	cam.make_current()
	# Boden, zwei Wände mit rotem Sockel
	_box(Vector3(0, -0.1, 0), Vector3(16, 0.2, 16), "4b4e57")
	for i in 7:
		_box(Vector3(-6 + i * 2, 0.003, 0), Vector3(0.03, 0.01, 16), "3c3f47")
	_box(Vector3(0, 2.5, 4.6), Vector3(16, 5, 0.2), "6d7480")
	_box(Vector3(0, 0.5, 4.48), Vector3(16, 1, 0.05), "b3261d")
	_box(Vector3(0, 1.05, 4.47), Vector3(16, 0.1, 0.05), "ffc81e")
	_box(Vector3(-5.2, 2.5, 0), Vector3(0.2, 5, 16), "626975")
	_box(Vector3(-5.08, 0.5, 0), Vector3(0.05, 1, 16), "b3261d")
	_box(Vector3(-5.06, 1.05, 0), Vector3(0.05, 0.1, 16), "ffc81e")
	# Werkbank, Schlüssel, Reifenstapel
	_box(Vector3(-3, 0.45, 3.9), Vector3(2.6, 0.9, 0.8), "24262d")
	_box(Vector3(-3, 0.93, 3.9), Vector3(2.7, 0.08, 0.9), "9aa0aa")
	for i in 5:
		_box(Vector3(-4 + i * 0.5, 2.1, 4.42), Vector3(0.08, 0.5 + 0.12 * (i % 3), 0.06), "d5d8de")
	for i in 4:
		var tire := CylinderMesh.new()
		tire.top_radius = 0.34
		tire.bottom_radius = 0.34
		tire.height = 0.24
		tire.radial_segments = 12
		_mesh(tire, Vector3(-4.3, 0.13 + i * 0.25, 1.8), "15161a")
	for at: Vector3 in [Vector3(2.4, 3.4, -3.2), Vector3(-2, 3.4, 0.5)]:
		var l := OmniLight3D.new()
		l.position = at
		l.omni_range = 11.0
		l.light_energy = 1.3
		l.shadow_enabled = at.x > 0.0
		_vp.add_child(l)


func _box(at: Vector3, size: Vector3, c: String) -> void:
	var m := BoxMesh.new()
	m.size = size
	_mesh(m, at, c)


func _mesh(m: Mesh, at: Vector3, c: String) -> void:
	var mi := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(c)
	mat.roughness = 1.0
	mi.mesh = m
	mi.position = at
	mi.material_override = mat
	_vp.add_child(mi)

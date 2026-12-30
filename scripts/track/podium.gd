extends Node3D
## Siegerehrung der Karriere: Podest mit den drei besten Autos, dahinter ein Banner. Steht nur, solange
## die Seite PODIUM offen ist; main.gd stellt es an den Platz, an dem sonst das Auto als Kulisse parkt.
## Vorne ist -Z, von dort schaut die Kamera.

const Kit := preload("res://scripts/car/car_kit.gd")
const Look := preload("res://scripts/car/car_look.gd")
const PixelFont := preload("res://scripts/ui/pixel_canvas.gd")

const INK := Color("17171d")
const RED := Color("e8291c")
const YELLOW := Color("ffc81e")
const WHITE := Color("f4f5f7")
const WIDTH := 4.0
const DEPTH := 4.6
## Platz 1, 2, 3: [Mitte x aus Sicht des Podests (+ = im Bild links), Höhe]
const STEPS := [[0.0, 1.6], [4.05, 1.05], [-4.05, 0.75]]
const EYE := Vector3(0, 2.7, -13.5)
const AIM := Vector3(0, 1.25, 0)
const FOV := 47.0


## top = die ersten drei aus Career.standing(), my_visual = Knoten "Visual" des gefahrenen Autos
func build(title: String, top: Array, drivers: Dictionary, my_visual: Node3D) -> void:
	for i in mini(top.size(), STEPS.size()):
		var x: float = STEPS[i][0]
		var h: float = STEPS[i][1]
		_box(Vector3(x, h * 0.5 - 1.0, 0), Vector3(WIDTH, h + 2.0, DEPTH), INK)   # tief im Boden, falls es abfällt
		_box(Vector3(x, h - 0.12, 0), Vector3(WIDTH + 0.02, 0.16, DEPTH + 0.02), RED)
		_box(Vector3(x, h + 0.01, 0), Vector3(WIDTH + 0.04, 0.1, DEPTH + 0.04), WHITE)
		_sign(_number(str(i + 1), YELLOW if top[i].me else WHITE), 0.62, Vector3(x, h - 0.2 - 0.62 * 0.5 * minf(h, 1.0), -DEPTH * 0.5 - 0.03), h)
		var car := _my_car(my_visual) if top[i].me else _driver_car(drivers[top[i].name])
		add_child(car)
		car.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-38.0)), Vector3(x, h + 0.74 + Kit.stand(car), 0.0))
	# Scheinwerfer von vorn, damit es auch im Regen und im Schatten festlich aussieht
	for side: float in [-1.0, 1.0]:
		var spot := SpotLight3D.new()
		spot.light_color = Color("fff1d6")
		spot.light_energy = 7.0
		spot.spot_range = 24.0
		spot.spot_angle = 42.0
		spot.shadow_enabled = side > 0.0
		add_child(spot)
		spot.transform = Transform3D(Basis.IDENTITY, Vector3(side * 7.0, 6.5, -9.5)).looking_at(Vector3(-side * 0.8, 1.6, 0.8))
	for side: float in [-1.0, 1.0]:
		_box(Vector3(side * 6.3, 2.0, 2.9), Vector3(0.24, 7.0, 0.24), INK)
	_box(Vector3(0, 4.75, 2.9), Vector3(12.9, 1.5, 0.12), RED)
	_box(Vector3(0, 3.95, 2.9), Vector3(12.9, 0.16, 0.14), YELLOW)
	var text := title if title.contains("POKAL") else "RALLYE " + title
	_sign(_number(text, WHITE), 0.85, Vector3(0, 4.76, 2.8), 9.0)


## Kopie des echten Autos mit Lack und Beulen, ohne Scheinwerferlicht und Rauch
func _my_car(visual: Node3D) -> Node3D:
	var car := visual.duplicate(0) as Node3D
	var lights := car.get_node_or_null("Lights")
	if lights:
		lights.free()
	return _still(car)


func _driver_car(d: Array) -> Node3D:
	var car := (load(Kit.CARS[d[0]].scene) as PackedScene).instantiate() as Node3D
	Look.apply(car, d[0], d[1])
	return _still(car)


func _still(car: Node3D) -> Node3D:
	for n in car.find_children("*", "", true, false):
		if n is GPUParticles3D or n is CPUParticles3D:
			n.emitting = false
			n.visible = false
	return car


func _box(at: Vector3, size: Vector3, c: Color) -> void:
	var m := BoxMesh.new()
	m.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.roughness = 1.0
	m.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = at
	add_child(mi)


## Bild als Schild nach vorn; height = Höhe in m, höchstens so hoch wie die Stufe
func _sign(img: Image, height: float, at: Vector3, step: float) -> void:
	height = minf(minf(height, step * 0.62), 11.4 * img.get_height() / img.get_width())
	var q := QuadMesh.new()
	q.size = Vector2(height * img.get_width() / img.get_height(), height)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position = at
	mi.rotation.y = PI
	add_child(mi)


## Text in der Pixelschrift des Spiels
static func _number(text: String, c: Color) -> Image:
	var width := -1
	for ch in text:
		width += (PixelFont.FONT[ch] as String).get_slice(" ", 0).length() + 1
	var img := Image.create_empty(width, 7, false, Image.FORMAT_RGBA8)
	var x := 0
	for ch in text:
		var rows := (PixelFont.FONT[ch] as String).split(" ")
		for y in rows.size():
			for k in rows[y].length():
				if rows[y][k] == "1":
					img.set_pixel(x + k, y, c)
		x += rows[0].length() + 1
	return img

extends Node3D
## Scherenhebebühne im Boden der Servicebox. Abgesenkt liegen die beiden Platten bündig im Boden, das Auto fährt
## drüber. raise() fährt sie mit Gummiklötzen unter den Schweller des Autos, das gerade da steht.
## Ursprung = Boden in der Mitte der Box, -Z = Fahrtrichtung.

const X := 0.64                      ## Mitte einer Platte
const SIZE := Vector3(0.36, 0.06, 1.16)
const ARM := 1.02                    ## Länge eines Scherenarms
const PAD_Z := 0.46
const RED := Color(0.80, 0.13, 0.11)
const STEEL := Color(0.55, 0.57, 0.60)
const DARK := Color(0.13, 0.14, 0.17)

var _plates: Array[Node3D] = []
var _arms: Array = []                ## [Arm, Richtung]
var _rams: Array[Node3D] = []
var _pads: Array = []                ## [Klotz, Platte]
var _tie: Array[Node3D] = []


func _init() -> void:
	for s: float in [-1.0, 1.0]:
		_box(self, Vector3(s * X, 0.002, 0), Vector3(SIZE.x + 0.04, 0.008, SIZE.z + 0.04), DARK)
		var plate := Node3D.new()
		plate.position.x = s * X
		add_child(plate)
		_plates.append(plate)
		_box(plate, Vector3(0, -SIZE.y * 0.5, 0), SIZE, RED)
		_box(plate, Vector3(0, 0.002, 0), Vector3(SIZE.x - 0.05, 0.006, SIZE.z - 0.05), STEEL)
		for e: float in [-1.0, 1.0]:   # gelbe Kanten vorn und hinten
			_box(plate, Vector3(0, 0.004, e * (SIZE.z * 0.5 - 0.05)), Vector3(SIZE.x - 0.01, 0.006, 0.06), Color(1.0, 0.78, 0.10))
		for z: float in [-PAD_Z, PAD_Z]:
			_pads.append([_box(plate, Vector3(0, 0, z), Vector3(0.17, 1.0, 0.15), DARK), plate])   # Höhe stellt _pad()
		for side: float in [-1.0, 1.0]:
			for dir: float in [-1.0, 1.0]:
				_arms.append([_box(self, Vector3(s * X + side * (0.13 - 0.018 * dir), 0, 0), Vector3(0.034, 0.075, ARM), STEEL if dir > 0.0 else RED), dir])
		_rams.append(_box(self, Vector3(s * X, 0, 0), Vector3(0.06, 0.06, 1.0), Color(0.80, 0.83, 0.87)))
	rest()


## Platten bündig im Boden
func rest() -> void:
	_set_height(0.012)
	for p: Array in _pads:
		_pad(p[0], 0.001)


## Auto steht im Knoten visual; fit 0..1 = so weit sind die Platten an das Auto herangefahren
func raise(visual: Node3D, fit: float) -> void:
	var body := visual.get_node("Body") as Node3D
	var low := INF
	var under := []
	for p: Array in _pads:
		var at := Vector3((p[1] as Node3D).position.x, 0, (p[0] as Node3D).position.z)
		var y := _floor_of(body, at)
		under.append(y)
		low = minf(low, y)
	var plate := low - 0.05
	_set_height(lerpf(0.012, plate, fit))
	for i in _pads.size():
		_pad(_pads[i][0], lerpf(0.001, under[i] - plate, minf(fit * 3.0, 1.0)))


## Unterseite des Autos über dem Punkt at, in Koordinaten der Bühne
func _floor_of(body: Node3D, at: Vector3) -> float:
	var to := global_transform.affine_inverse() * body.global_transform
	var y := INF
	for n: String in ["Hull", "Underbody"]:
		var mi := body.get_node(n) as MeshInstance3D
		var box := mi.mesh.get_aabb()
		var half := box.size.x * 0.5
		if absf(at.x) - 0.085 > half:
			continue
		var p := mi.transform * Vector3(0, box.position.y, 0)
		p.z = at.z
		y = minf(y, (to * p).y)
	return y


func _pad(pad: Node3D, tall: float) -> void:
	pad.scale.y = maxf(tall, 0.001)
	pad.position.y = tall * 0.5


## Oberkante der Platten über dem Boden; die Arme gehen mit auf
func _set_height(top: float) -> void:
	for p in _plates:
		p.position.y = top
	var h := maxf(top - SIZE.y - 0.03, 0.0)
	var flat := sqrt(maxf(ARM * ARM - h * h, 0.0))
	var open := h > 0.02
	for a: Array in _arms:
		var n := a[0] as Node3D
		n.visible = open
		n.position.y = 0.015 + h * 0.5
		n.position.z = -(ARM - flat) * 0.5
		n.rotation.x = float(a[1]) * atan2(h, flat)
	for r in _rams:   # Zylinder von unten hinten an die Kreuzung
		var a := Vector3(r.position.x, 0.03, ARM * 0.42)
		var b := Vector3(r.position.x, 0.015 + h * 0.72, -(ARM - flat) * 0.5 - flat * 0.20)
		r.visible = open
		r.position = (a + b) * 0.5
		r.rotation.x = atan2(b.y - a.y, a.z - b.z)
		r.scale.z = a.distance_to(b)


func _box(root: Node3D, c: Vector3, s: Vector3, col: Color) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = s
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 1.0
	b.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.position = c
	root.add_child(mi)
	return mi

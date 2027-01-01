extends Node3D
## Offener Motorraum für die Werkstatt. Die Karosserien sind aus einem Stück: open() schneidet die Haube samt
## Lack und Hutzen heraus und hängt sie an ein Scharnier (lid), darunter kommt eine Wanne in Wagenfarbe mit
## Motor, Kühler, Leitungen und Kleinkram. restore() setzt das Auto wieder zusammen.
## Maße in Koordinaten des Autos (-Z = vorn). Hängt am Knoten "Visual", solange die Haube offen ist.

const Shape := preload("res://scripts/car/engine_shape.gd")

## z = Haube von, bis; x = halbe Breite vorn, hinten; top = Oberkante der Karosserie (z, y); axle = Achse, über der
## die Radläufe liegen; engine = Bauart und Farben, siehe engine_shape.gd. Der Skorpion fehlt: Sein Motor liegt offen.
const BAYS := {
	"falke": {"z": [-1.935, -0.905], "x": [0.70, 0.70], "top": [Vector2(-1.98, 0.06), Vector2(-0.86, 0.14)], "axle": -1.30,
		"engine": {"n": 5, "pitch": 0.104, "cover": "c9ced6", "rib": "23262c", "leads": "ffc81e", "plenum": "aeb4be", "brace": "ffc81e", "filter": "d8362c"}},
	"wiesel": {"z": [-1.64, -0.885], "x": [0.62, 0.62], "top": [Vector2(-1.70, 0.05), Vector2(-0.84, 0.15)], "axle": -1.12,
		"engine": {"n": 4, "pitch": 0.115, "cross": true, "cover": "c92a22", "rib": "e9d9d4", "leads": "2f6fd0", "plenum": "b9bfc8", "brace": "2f6fd0", "filter": "ffc81e"}},
	"dachs": {"z": [-2.03, -0.80], "x": [0.60, 0.645], "top": [Vector2(-2.08, 0.08), Vector2(-0.76, 0.145)], "axle": -1.38,
		"engine": {"n": 6, "pitch": 0.108, "cover": "24272d", "rib": "d5d9df", "leads": "c92a22", "plenum": "c9ced6", "brace": "d5d9df", "filter": "c92a22"}},
	"elch": {"z": [-2.01, -0.97], "x": [0.63, 0.69], "top": [Vector2(-2.06, 0.055), Vector2(-0.92, 0.135)], "axle": -1.34,
		"engine": {"n": 5, "pitch": 0.106, "cover": "b3261d", "rib": "24272d", "leads": "24272d", "plenum": "c9ced6", "brace": "c9ced6", "filter": "2f6fd0"}},
	"kranich": {"z": [-1.92, -0.965], "x": [0.61, 0.70], "top": [Vector2(-1.98, 0.0), Vector2(-0.92, 0.15)], "axle": -1.30,
		"engine": {"n": 6, "pitch": 0.088, "cover": "d6251f", "rib": "24272d", "leads": "24272d", "plenum": "dfe3e8", "brace": "ffc81e", "filter": "2f6fd0", "gold": true}},
	"d36": {"z": [-1.90, -0.845], "x": [0.63, 0.68], "top": [Vector2(-1.96, 0.035), Vector2(-0.80, 0.125)], "axle": -1.32,
		"engine": {"n": 6, "pitch": 0.098, "cover": "24272d", "rib": "e0457f", "leads": "ffc81e", "plenum": "c9ced6", "brace": "e0457f", "filter": "c92a22"}},
	"luchs": {"z": [0.80, 1.44], "x": [0.53, 0.53], "top": [Vector2(0.46, 0.21), Vector2(1.30, 0.23), Vector2(1.66, 0.22)], "axle": 1.06, "rear": true,
		"engine": {"n": 4, "pitch": 0.108, "vee": true, "cover": "c92a22", "rib": "e9d9d4", "plenum": "c9ced6", "leads": "24272d"}},
}
const LIP := 0.035                   ## Falz rund um die Öffnung
const PIT_X := 0.47                  ## halbe Breite der tiefen Mitte zwischen den Radläufen
const PIT_Y := -0.30
const SHELF_Y := 0.022               ## Blech über den Radläufen
const POCKET_Y := -0.14              ## Ecken vor den Radläufen

var lid: Node3D                      ## dreht um die Kante an der Scheibe, 0 = zu
var _was: Array = []                 ## [Teil, Mesh vorher]
var _bay: Dictionary


static func has_lid(car: String) -> bool:
	return BAYS.has(car)


## visual = Knoten "Visual" des Autos, danach lid.rotation.x = open_angle(0..1)
func open(visual: Node3D, car: String) -> void:
	_bay = BAYS[car]
	visual.add_child(self)
	var body := visual.get_node("Body") as Node3D
	var hull := body.get_node("Hull") as MeshInstance3D
	var paint := (hull.get_active_material(0) as StandardMaterial3D).albedo_color
	lid = Node3D.new()
	lid.position = Vector3(0, 0.0, _hinge())
	lid.position.y = _top(_hinge())
	add_child(lid)
	var around := _column(0.0, -INF)
	var holes := [_column(LIP, SHELF_Y), _box_planes(PIT_X, _z(0) + LIP, _z(1) - LIP, PIT_Y)]
	if _pocket() > 0.0:
		holes.append(_column(LIP, POCKET_Y) + [Plane(Vector3(0, 0, 1), _bay.axle - 0.46)])
	for c in body.get_children():
		var mi := c as MeshInstance3D
		if mi == null or not mi.visible:
			continue
		var part := String(mi.name)
		if part == "Hull":
			_cut(mi, around, holes, false)
		elif part == "Underbody":
			_cut(mi, [], holes, false)
		elif part.begins_with("D_") or (part == "EngineCover" if _bay.has("rear") else part.begins_with("Hood")):
			_cut(mi, around, [], true)
	_line_lid(paint)
	var s := Shape.new()
	_tub(s, paint)
	s.fill(_bay, _top, paint)
	add_child(s.node())


func restore() -> void:
	for e: Array in _was:
		if is_instance_valid(e[0]):
			(e[0] as MeshInstance3D).mesh = e[1]
	_was.clear()
	queue_free()


func open_angle(t: float) -> float:
	return deg_to_rad(64.0) * t * (-1.0 if _bay.has("rear") else 1.0)


func _z(i: int) -> float:
	return _bay.z[i]


func _hinge() -> float:
	return _z(0) if _bay.has("rear") else _z(1)


func _top(z: float) -> float:
	var t: Array = _bay.top
	for i in t.size() - 1:
		if z <= t[i + 1].x or i == t.size() - 2:
			return remap(z, t[i].x, t[i + 1].x, t[i].y, t[i + 1].y)
	return 0.0


func _x(z: float) -> float:
	return remap(z, _z(0), _z(1), _bay.x[0], _bay.x[1])


## So lang sind die Ecken vor den Radläufen
func _pocket() -> float:
	var long: float = _bay.axle - 0.46 - (_z(0) + LIP)
	return long if long > 0.03 else 0.0


# --- Schneiden ----------------------------------------------------------------

## Raum unter der Haube, rundum um inset kleiner. Innen = hinter allen Ebenen.
func _column(inset: float, floor_y: float) -> Array:
	var out := []
	for s: float in [-1.0, 1.0]:
		var a := Vector3(s * (_bay.x[0] - inset), 0, _z(0))
		var b := Vector3(s * (_bay.x[1] - inset), 0, _z(1))
		var n := (b - a).cross(Vector3.UP).normalized()
		out.append(Plane(n if n.x * s > 0.0 else -n, a))
	out.append(Plane(Vector3(0, 0, -1), -(_z(0) + inset)))
	out.append(Plane(Vector3(0, 0, 1), _z(1) - inset))
	if floor_y > -INF:
		out.append(Plane(Vector3(0, -1, 0), -floor_y))
	return out


func _box_planes(x: float, z0: float, z1: float, y: float) -> Array:
	return [Plane(Vector3(1, 0, 0), x), Plane(Vector3(-1, 0, 0), x), Plane(Vector3(0, 0, -1), -z0), Plane(Vector3(0, 0, 1), z1), Plane(Vector3(0, -1, 0), -y)]


## Was in around liegt, geht mit der Haube auf (bei der Karosserie nur, was nach oben zeigt); holes werden ausgehöhlt
func _cut(mi: MeshInstance3D, around: Array, holes: Array, everything: bool) -> void:
	var src := mi.mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	var idx := PackedInt32Array(src[Mesh.ARRAY_INDEX]) if src[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vs.size()))
	var keep := [PackedVector3Array(), PackedVector3Array()]
	var off := [PackedVector3Array(), PackedVector3Array()]
	var xf := mi.transform
	for t in range(0, idx.size(), 3):
		var tri := PackedVector3Array([xf * vs[idx[t]], xf * vs[idx[t + 1]], xf * vs[idx[t + 2]]])
		var n := (xf.basis * ns[idx[t]]).normalized()
		var rest: Array = [tri]
		if not around.is_empty() and (everything or n.y > 0.6):
			var r := _split(tri, around)
			_emit(off, r[0], n, Transform3D(Basis.IDENTITY, -lid.position))
			rest = r[1]
		else:
			for h: Array in holes:
				var left := []
				for p: PackedVector3Array in rest:
					left.append_array(_split(p, h)[1])
				rest = left
		for p: PackedVector3Array in rest:
			_emit(keep, p, n, xf.affine_inverse())
	_was.append([mi, mi.mesh])
	if not off[0].is_empty():
		var up := MeshInstance3D.new()
		up.mesh = _mesh(off, mi.mesh.surface_get_material(0))
		up.material_override = mi.material_override
		lid.add_child(up)
	mi.mesh = _mesh(keep, mi.mesh.surface_get_material(0))


## Zerlegt ein Vieleck in [innen, [Stücke außen]]
func _split(poly: PackedVector3Array, planes: Array) -> Array:
	var inside := poly
	var outside := []
	for pl: Plane in planes:
		var a := PackedVector3Array()
		var b := PackedVector3Array()
		for i in inside.size():
			var p := inside[i]
			var q := inside[(i + 1) % inside.size()]
			var dp := pl.distance_to(p)
			var dq := pl.distance_to(q)
			if dp <= 1e-5:
				a.append(p)
			if dp >= -1e-5:
				b.append(p)
			if (dp < -1e-5 and dq > 1e-5) or (dp > 1e-5 and dq < -1e-5):
				var m := p.lerp(q, dp / (dp - dq))
				a.append(m)
				b.append(m)
		if a.size() < 3:
			return [PackedVector3Array(), [poly]]
		if b.size() >= 3:
			outside.append(b)
		inside = a
	return [inside, outside]


func _emit(to: Array, poly: PackedVector3Array, n: Vector3, xf: Transform3D) -> void:
	for i in range(1, poly.size() - 1):
		if (poly[i] - poly[0]).cross(poly[i + 1] - poly[0]).length_squared() < 1e-12:
			continue
		for k: int in [0, i, i + 1]:
			to[0].append(xf * poly[k])
			to[1].append(xf.basis * n)


func _mesh(parts: Array, mat: Material) -> ArrayMesh:
	var m := ArrayMesh.new()
	if parts[0].is_empty():
		return m
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = parts[0]
	arr[Mesh.ARRAY_NORMAL] = parts[1]
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, mat)
	return m


# --- Blech --------------------------------------------------------------------

## Innenseite der Haube: Dämmmatte mit Blechrahmen und zwei schrägen Streben
func _line_lid(paint: Color) -> void:
	var s := Shape.new()
	s.at = Transform3D(Basis.IDENTITY, -lid.position)
	var at := func(u: float, v: float, down: float) -> Vector3:
		var z := lerpf(_z(0), _z(1), v)
		return Vector3(u * _x(z), _top(z) - down, z)
	var dark := paint.darkened(0.25)
	var mat := Color("2b2d33")
	s.face([at.call(-1, 0, 0.014), at.call(1, 0, 0.014), at.call(1, 1, 0.014), at.call(-1, 1, 0.014)], Vector3.DOWN, dark)
	for e: Array in [[-1, 0, 1, 0, Vector3(0, 0, -1)], [-1, 1, 1, 1, Vector3(0, 0, 1)], [-1, 0, -1, 1, Vector3.LEFT], [1, 0, 1, 1, Vector3.RIGHT]]:
		s.face([at.call(e[0], e[1], 0.0), at.call(e[2], e[3], 0.0), at.call(e[2], e[3], 0.014), at.call(e[0], e[1], 0.014)], e[4], dark)
	s.face([at.call(-0.86, 0.10, 0.017), at.call(0.86, 0.10, 0.017), at.call(0.86, 0.92, 0.017), at.call(-0.86, 0.92, 0.017)], Vector3.DOWN, mat)
	for k: float in [-1.0, 1.0]:
		s.slab([at.call(k * 0.72, 0.10, 0.017), at.call(k * 0.84, 0.10, 0.017), at.call(k * 0.14, 0.92, 0.017), at.call(k * 0.02, 0.92, 0.017)], Vector3.DOWN * 0.008, dark)
	lid.add_child(s.node())


## Wanne: Falz, Seitenbleche, Ecken vor den Radläufen, tiefe Mitte
func _tub(s: RefCounted, paint: Color) -> void:
	var light := paint.darkened(0.12)
	var wall := paint.darkened(0.28)
	var deep := Color("1d1f24")
	var z0 := _z(0) + LIP
	var z1 := _z(1) - LIP
	var dip := 0.018
	var c := func(u: float, z: float, y: float, inset := 0.0) -> Vector3:
		return Vector3(u * (_x(z) - inset), y, z)
	# Falz
	for u: float in [-1.0, 1.0]:
		s.face([c.call(u, _z(0), _top(_z(0))), c.call(u, _z(1), _top(_z(1))), c.call(u, _z(1), _top(_z(1)) - dip), c.call(u, _z(0), _top(_z(0)) - dip)], Vector3(-u, 0, 0), wall)
		s.face([c.call(u, _z(0), _top(_z(0)) - dip), c.call(u, _z(1), _top(_z(1)) - dip), c.call(u, _z(1), _top(_z(1)) - dip, LIP), c.call(u, _z(0), _top(_z(0)) - dip, LIP)], Vector3.UP, light)
	for e: Array in [[_z(0), z0, 1.0], [_z(1), z1, -1.0]]:
		s.face([c.call(-1, e[0], _top(e[0])), c.call(1, e[0], _top(e[0])), c.call(1, e[0], _top(e[0]) - dip), c.call(-1, e[0], _top(e[0]) - dip)], Vector3(0, 0, e[2]), wall)
		s.face([c.call(-1, e[0], _top(e[0]) - dip), c.call(1, e[0], _top(e[0]) - dip), c.call(1, e[1], _top(e[1]) - dip), c.call(-1, e[1], _top(e[1]) - dip)], Vector3.UP, light)
	var split: float = z0 + _pocket()      # dahinter liegen die Bleche über den Radläufen
	var front := minf(SHELF_Y, _top(split) - dip - 0.004)
	for u: float in [-1.0, 1.0]:
		var into := Vector3(-u, 0, 0)
		for seg: Array in [[z0, split, POCKET_Y, POCKET_Y, deep], [split, z1, front, SHELF_Y, light]]:
			if seg[1] - seg[0] < 0.01:
				continue
			s.face([c.call(u, seg[0], _top(seg[0]) - dip, LIP), c.call(u, seg[1], _top(seg[1]) - dip, LIP), c.call(u, seg[1], seg[3], LIP), c.call(u, seg[0], seg[2], LIP)], into, wall)
			s.face([c.call(u, seg[0], seg[2], LIP), c.call(u, seg[1], seg[3], LIP), Vector3(u * PIT_X, seg[3], seg[1]), Vector3(u * PIT_X, seg[2], seg[0])], Vector3.UP, seg[4])
			s.face([Vector3(u * PIT_X, seg[2], seg[0]), Vector3(u * PIT_X, seg[3], seg[1]), Vector3(u * PIT_X, PIT_Y, seg[1]), Vector3(u * PIT_X, PIT_Y, seg[0])], into, wall.darkened(0.25))
		if split > z0:
			s.face([c.call(u, split, front, LIP), Vector3(u * PIT_X, front, split), Vector3(u * PIT_X, POCKET_Y, split), c.call(u, split, POCKET_Y, LIP)], Vector3(0, 0, -1), wall)
	for e: Array in [[z0, 1.0], [z1, -1.0]]:
		var low := (POCKET_Y if split > z0 else front) if e[0] == z0 else SHELF_Y
		s.face([c.call(-1, e[0], _top(e[0]) - dip, LIP), c.call(1, e[0], _top(e[0]) - dip, LIP), c.call(1, e[0], low, LIP), c.call(-1, e[0], low, LIP)], Vector3(0, 0, e[1]), wall)
		s.face([Vector3(-PIT_X, low, e[0]), Vector3(PIT_X, low, e[0]), Vector3(PIT_X, PIT_Y, e[0]), Vector3(-PIT_X, PIT_Y, e[0])], Vector3(0, 0, e[1]), wall.darkened(0.25))
	s.face([Vector3(-PIT_X, PIT_Y, z0), Vector3(PIT_X, PIT_Y, z0), Vector3(PIT_X, PIT_Y, z1), Vector3(-PIT_X, PIT_Y, z1)], Vector3.UP, deep)

extends RefCounted
## Sammelt viele kleine Klötze, Dächer und Zylinder in wenigen Netzen: je 120 m Strecke eins für
## normale und eins für leuchtende Flächen. Farbe je Klotz über die Eckpunkte, das Pixelmuster kommt
## aus einer gemeinsamen Textur mit gleichbleibender Pixelgröße.

const CHUNK := 120.0
const PIXELS := 0.5                  ## Texturkacheln je Meter

var tb: TrackBuilder
var _parts := {}                     ## [Abschnitt, leuchtet] -> {v, n, c, u}


func _init(builder: TrackBuilder) -> void:
	tb = builder


func _bucket(t: Transform3D, glow: bool) -> Dictionary:
	var key := "%d_%d_%d" % [floori(t.origin.x / CHUNK), floori(t.origin.z / CHUNK), int(glow)]
	if not _parts.has(key):
		_parts[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "u": PackedVector2Array(), "glow": glow}
	return _parts[key]


func _face(b: Dictionary, t: Transform3D, pts: Array, c: Color) -> void:
	var q: Array[Vector3] = []
	for p: Vector3 in pts:
		q.append(t * p)
	var nrm := (q[2] - q[0]).cross(q[1] - q[0]).normalized()
	var ax := (q[1] - q[0]).normalized()
	var ay := nrm.cross(ax)
	for k in range(1, q.size() - 1):
		for v: Vector3 in [q[0], q[k], q[k + 1]]:
			b.v.append(v)
			b.n.append(nrm)
			b.c.append(c)
			b.u.append(Vector2((v - q[0]).dot(ax), (v - q[0]).dot(ay)) * PIXELS)


## Quader; at = Mitte im Raum von t
func box(t: Transform3D, at: Vector3, size: Vector3, c: Color, glow := false, turn := Vector3.ZERO) -> void:
	var x := t * Transform3D(Basis.from_euler(turn * PI / 180.0), at)
	var b := _bucket(x, glow)
	var h := size * 0.5
	var p := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	for f: Array in [[0, 1, 2, 3], [5, 4, 7, 6], [4, 0, 3, 7], [1, 5, 6, 2], [3, 2, 6, 7], [4, 5, 1, 0]]:
		_face(b, x, [p[f[0]], p[f[1]], p[f[2]], p[f[3]]], c)


## Dach oder Bug: Dreieck in der x-y-Ebene, First entlang z
func prism(t: Transform3D, at: Vector3, size: Vector3, c: Color, turn := Vector3.ZERO) -> void:
	var x := t * Transform3D(Basis.from_euler(turn * PI / 180.0), at)
	var b := _bucket(x, false)
	var h := size * 0.5
	var p := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(0, h.y, -h.z), Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(0, h.y, h.z)]
	for f: Array in [[0, 1, 2], [4, 3, 5], [3, 0, 2, 5], [1, 4, 5, 2], [3, 4, 1, 0]]:
		_face(b, x, f.map(func(k: int) -> Vector3: return p[k]), c)


func tube(t: Transform3D, at: Vector3, r0: float, r1: float, height: float, c: Color, seg := 8, glow := false, turn := Vector3.ZERO) -> void:
	var x := t * Transform3D(Basis.from_euler(turn * PI / 180.0), at)
	var b := _bucket(x, glow)
	var top := []
	for k in seg:
		var a0 := TAU * k / seg
		var a1 := TAU * (k + 1) / seg
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var lo := Vector3.DOWN * height * 0.5
		var pts := [d0 * r0 + lo, d1 * r0 + lo, d1 * r1 - lo, d0 * r1 - lo]
		if r1 < 0.01:
			pts = [d0 * r0 + lo, d1 * r0 + lo, -lo]
		_face(b, x, pts, c)
		top.append(d0 * r1 - lo)
	if r1 >= 0.01:
		_face(b, x, top, c)


func flush() -> void:
	var tex := tb._tex_noise(16, Color(0.95, 0.95, 0.95), 0.05, 301)
	var m := tb._mat(tex, true)
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_BACK
	var g := StandardMaterial3D.new()
	g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	g.vertex_color_use_as_albedo = true
	g.vertex_color_is_srgb = true
	for key: String in _parts:
		var b: Dictionary = _parts[key]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = b.v
		a[Mesh.ARRAY_NORMAL] = b.n
		a[Mesh.ARRAY_COLOR] = b.c
		a[Mesh.ARRAY_TEX_UV] = b.u
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.surface_set_material(0, g if b.glow else m)
		var mi := MeshInstance3D.new()
		mi.name = "Coast_" + key
		mi.mesh = mesh
		if b.glow:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tb._gen.add_child(mi)
	_parts.clear()

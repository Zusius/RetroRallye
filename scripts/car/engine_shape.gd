extends RefCounted
## Baut Motoren und Kleinteile für den offenen Motorraum (engine_bay.gd) und den Motor des Skorpions
## (tools/build_skorpion.gd) als ein Mesh mit Eckenfarben. Kantig wie die Autos.
## Motoren liegen im eigenen Rahmen `at`: Kurbelwelle entlang Z, Riemen vorn (-Z), Ansaugung links (-X),
## Auspuff rechts (+X), y = 0 ist die Dichtfläche unter dem Ventildeckel.

const IRON := Color("3a3d45")
const ALU := Color("a7adb8")
const BRIGHT := Color("d5d9df")
const BLACK := Color("1b1c21")
const RUBBER := Color("26282e")
const RUST := Color("8a5238")
const GOLD := Color("d9a441")

var at := Transform3D.IDENTITY
var _vs := PackedVector3Array()
var _ns := PackedVector3Array()
var _cs := PackedColorArray()


# --- Grundformen ----------------------------------------------------------------

## Ebene Fläche (konvex), Vorderseite zeigt nach out
func face(p: Array, out: Vector3, col: Color) -> void:
	for i in range(1, p.size() - 1):
		var a: Vector3 = at * (p[0] as Vector3)
		var b: Vector3 = at * (p[i] as Vector3)
		var c: Vector3 = at * (p[i + 1] as Vector3)
		var n := (b - a).cross(c - a)
		if n.length_squared() < 1e-14:
			continue
		if n.dot(at.basis * out) > 0.0:   # Godot: Vorderseite im Uhrzeigersinn
			_vs.append_array([a, c, b])
		else:
			_vs.append_array([a, b, c])
			n = -n
		n = n.normalized()
		_ns.append_array([n, n, n])
		_cs.append_array([col, col, col])


## Sechsflächner: vier Ecken unten, vier oben in gleicher Reihenfolge
func hexa(p: Array, col: Color) -> void:
	var m := Vector3.ZERO
	for v: Vector3 in p:
		m += v / 8.0
	for q: Array in [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]:
		var f := [p[q[0]], p[q[1]], p[q[2]], p[q[3]]]
		face(f, (f[0] + f[1] + f[2] + f[3]) / 4.0 - m, col)


## Kasten; taper = so viel schmaler ist er oben je Seite (x, z)
func box(c: Vector3, size: Vector3, col: Color, taper := Vector2.ZERO) -> void:
	var h := size * 0.5
	var t := Vector2(h.x - taper.x, h.z - taper.y)
	hexa([c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(-h.x, -h.y, h.z),
		c + Vector3(-t.x, h.y, -t.y), c + Vector3(t.x, h.y, -t.y), c + Vector3(t.x, h.y, t.y), c + Vector3(-t.x, h.y, t.y)], col)


## Viereck mit Dicke
func slab(p: Array, thick: Vector3, col: Color) -> void:
	hexa([p[0], p[1], p[2], p[3], p[0] + thick, p[1] + thick, p[2] + thick, p[3] + thick], col)


## Zylinder oder Kegel von a nach b, face_col = andere Farbe am Ende b
func rod(a: Vector3, b: Vector3, r: float, col: Color, r1 := -1.0, seg := 8, face_col: Variant = null) -> void:
	var d := (b - a).normalized()
	var x := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var y := d.cross(x)
	var e := r if r1 < 0.0 else r1
	var ends := [[], []]
	for i in seg:
		var o := x * cos(TAU * (i + 0.5) / seg) + y * sin(TAU * (i + 0.5) / seg)
		var o1 := x * cos(TAU * (i + 1.5) / seg) + y * sin(TAU * (i + 1.5) / seg)
		face([a + o * r, a + o1 * r, b + o1 * e, b + o * e], o + o1, col)
		ends[0].append(a + o * r)
		ends[1].append(b + o * e)
	face(ends[0], -d, col)
	face(ends[1], d, col if face_col == null else face_col)


## Rohr oder Schlauch durch die Punkte, Ecken rund
func pipe(points: Array, r: float, col: Color, seg := 6) -> void:
	var p := [points[0]]
	for i in range(1, points.size() - 1):
		var c: Vector3 = points[i]
		var a := c.lerp(points[i - 1], minf(0.45, 0.07 / maxf(c.distance_to(points[i - 1]), 0.001)))
		var b := c.lerp(points[i + 1], minf(0.45, 0.07 / maxf(c.distance_to(points[i + 1]), 0.001)))
		p.append_array([a, a.lerp(c, 0.5).lerp(c.lerp(b, 0.5), 0.5), b])
	p.append(points[-1])
	var rings := []
	var x := Vector3.ZERO
	for i in p.size():
		var d: Vector3 = (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized()
		x = (d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT) if i == 0 else x - d * x.dot(d)).normalized()
		var y := d.cross(x)
		var ring := []
		for k in seg:
			ring.append(p[i] + (x * cos(TAU * k / seg) + y * sin(TAU * k / seg)) * r)
		rings.append(ring)
	for i in p.size() - 1:
		for k in seg:
			var q := [rings[i][k], rings[i][(k + 1) % seg], rings[i + 1][(k + 1) % seg], rings[i + 1][k]]
			face(q, (q[0] + q[1] + q[2] + q[3]) / 4.0 - (p[i] + p[i + 1]) * 0.5, col)
	face(rings[0], p[0] - p[1], col)
	face(rings[-1], p[-1] - p[-2], col)


## Schelle um ein Rohr
func clamp_at(c: Vector3, d: Vector3, r: float) -> void:
	rod(c - d.normalized() * 0.008, c + d.normalized() * 0.008, r, BRIGHT)


func mesh() -> ArrayMesh:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.75
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _vs
	arr[Mesh.ARRAY_NORMAL] = _ns
	arr[Mesh.ARRAY_COLOR] = _cs
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, mat)
	return m


func node() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh()
	return mi


# --- Motoren --------------------------------------------------------------------

static func length(e: Dictionary) -> float:
	return float(e.n) * float(e.pitch) + 0.06


## Reihenmotor mit Ventildeckel, Zündkabeln, Saugrohr, Krümmer und Turbo
func inline(e: Dictionary) -> void:
	var n: int = e.n
	var long := length(e)
	var half := long * 0.5
	var cover := Color(e.cover)
	var rib := Color(e.rib)
	box(Vector3(0, -0.20, 0), Vector3(0.22, 0.24, long - 0.02), IRON)
	box(Vector3(0, -0.045, 0), Vector3(0.25, 0.07, long), ALU)
	box(Vector3(0, 0.014, 0), Vector3(0.215, 0.05, long - 0.02), cover, Vector2(0.022, 0.012))
	# Deckel: zwei Längsrippen, in der Mitte die Zündspulen, Schrauben am Rand, Öldeckel
	for s: float in [-1.0, 1.0]:
		box(Vector3(s * 0.058, 0.043, 0), Vector3(0.018, 0.010, long - 0.08), rib)
		for i in n:
			box(Vector3(s * 0.104, -0.006, _cyl(e, i)), Vector3(0.016, 0.014, 0.016), BRIGHT)
	for i in n:
		box(Vector3(0, 0.046, _cyl(e, i)), Vector3(0.034, 0.018, 0.034), BLACK)
		if i > 0:
			pipe([Vector3(0, 0.056, _cyl(e, i)), Vector3(0.024, 0.058, _cyl(e, i) - 0.02), Vector3(0.024, 0.054, _cyl(e, 0))], 0.0065, Color(e.leads), 4)
	rod(Vector3(-0.030, 0.036, -half + 0.045), Vector3(-0.030, 0.060, -half + 0.045), 0.024, GOLD if e.get("gold") else BLACK)
	_front_drive(half)
	# Saugrohr links mit Einspritzleiste
	var px := plenum_x(e)
	var plenum := Color(e.plenum)
	for i in n:
		pipe([Vector3(-0.115, -0.045, _cyl(e, i)), Vector3((px - 0.095) * 0.5, -0.015, _cyl(e, i)), Vector3(px, -0.005, _cyl(e, i))], 0.023, ALU)
		box(Vector3(-0.150, 0.004, _cyl(e, i)), Vector3(0.02, 0.05, 0.02), Color("2f6fd0"))
	rod(Vector3(-0.150, 0.030, -half + 0.03), Vector3(-0.150, 0.030, half - 0.03), 0.012, GOLD)
	rod(Vector3(px, 0.0, -half + 0.03), Vector3(px, 0.0, half - 0.05), 0.050, plenum)
	for z: float in [-half * 0.45, half * 0.35]:
		rod(Vector3(px, 0.0, z - 0.008), Vector3(px, 0.0, z + 0.008), 0.055, BRIGHT)
	rod(Vector3(px, 0.0, -half + 0.03), Vector3(px, 0.0, -half - 0.015), 0.036, IRON)
	# Krümmer rechts, sammelt sich am Turbo
	var t := turbo_at(e)
	for i in n:
		var z := _cyl(e, i)
		pipe([Vector3(0.115, -0.055, z), Vector3(0.175, -0.065, z), Vector3(t.x - 0.06, t.y - 0.055, lerpf(z, t.z, 0.6)), t + Vector3(-0.02, -0.02, 0.05)], 0.021, RUST)
	turbo(t)
	# Offener Luftfilter direkt am Lader
	var f := t + Vector3(0.012, -0.004, -0.105)
	var red := Color(e.filter)
	rod(f, f + Vector3(0, 0, -0.022), 0.044, BRIGHT)
	rod(f + Vector3(0, 0, -0.022), f + Vector3(0, 0, -0.112), 0.062, red, 0.044, 10, BRIGHT)
	for k in 3:
		rod(f + Vector3(0, 0, -0.034 - k * 0.026), f + Vector3(0, 0, -0.042 - k * 0.026), 0.0635 - k * 0.005, red.darkened(0.4), -1.0, 10)


func _cyl(e: Dictionary, i: int) -> float:
	return (i - (int(e.n) - 1) * 0.5) * float(e.pitch)


## Quer eingebaut muss alles enger an den Motor
func plenum_x(e: Dictionary) -> float:
	return -0.225 if e.get("cross") else -0.285


func turbo_at(e: Dictionary) -> Vector3:
	return Vector3(0.215, -0.095, -length(e) * 0.5 + 0.20) if e.get("cross") else Vector3(0.275, -0.035, -length(e) * 0.5 + 0.17)


## Stirnseite: Zahnriemendeckel, Riemenscheiben, Lichtmaschine
func _front_drive(half: float) -> void:
	box(Vector3(0, -0.10, -half - 0.018), Vector3(0.20, 0.22, 0.036), BLACK, Vector2(0.02, 0.0))
	rod(Vector3(0, -0.22, -half - 0.03), Vector3(0, -0.22, -half - 0.055), 0.06, IRON, -1.0, 10, ALU)
	rod(Vector3(0.15, -0.10, -half + 0.08), Vector3(0.15, -0.10, -half - 0.035), 0.048, ALU)
	rod(Vector3(0.15, -0.10, -half - 0.035), Vector3(0.15, -0.10, -half - 0.055), 0.030, IRON)
	rod(Vector3(-0.07, -0.10, -half - 0.03), Vector3(-0.07, -0.10, -half - 0.055), 0.036, IRON, -1.0, 8, BRIGHT)
	for q: Array in [[Vector3(0.04, -0.262, 0), Vector3(0.175, -0.120, 0)], [Vector3(0.14, -0.072, 0), Vector3(-0.07, -0.064, 0)], [Vector3(-0.102, -0.115, 0), Vector3(-0.055, -0.245, 0)]]:
		var off := Vector3(0, 0, -half - 0.048)
		pipe([q[0] + off, q[1] + off], 0.007, RUBBER, 4)


## Lader: hinten heißes Gehäuse, vorn blankes mit Ansaugstutzen
func turbo(t: Vector3) -> void:
	rod(t + Vector3(0, 0, 0.015), t + Vector3(0, 0, 0.075), 0.066, RUST, 0.056, 10)
	rod(t + Vector3(0, 0, 0.015), t + Vector3(0, 0, -0.02), 0.030, IRON)
	rod(t + Vector3(0, 0, -0.02), t + Vector3(0, 0, -0.075), 0.070, BRIGHT, 0.060, 10, ALU)
	rod(t + Vector3(0, 0, -0.075), t + Vector3(0, 0, -0.11), 0.038, ALU, -1.0, 8, BLACK)
	rod(t + Vector3(0.045, 0.045, -0.01), t + Vector3(0.045, 0.045, 0.04), 0.024, GOLD)   # Druckdose


## V-Motor: zwei Bänke, Sammler in der Mitte
func vee(e: Dictionary, trumpets := false) -> void:
	var half := length(e) * 0.5
	var cover := Color(e.cover)
	var home := at
	box(Vector3(0, -0.19, 0), Vector3(0.26, 0.22, half * 2.0 - 0.02), IRON)
	for s: float in [-1.0, 1.0]:
		at = home * Transform3D(Basis(Vector3.BACK, -s * deg_to_rad(38.0)), Vector3(s * 0.175, -0.035, 0))
		box(Vector3(0, -0.06, 0), Vector3(0.19, 0.11, half * 2.0), ALU)
		box(Vector3(0, 0.018, 0), Vector3(0.165, 0.05, half * 2.0 - 0.02), cover, Vector2(0.022, 0.012))
		for k: float in [-0.045, 0.0, 0.045]:
			box(Vector3(k, 0.046, 0), Vector3(0.012, 0.008, half * 2.0 - 0.09), Color(e.rib))
		for i in int(e.n):   # Kerzenstecker außen, Kabel zur Stirnseite
			rod(Vector3(s * 0.085, -0.01, _cyl(e, i)), Vector3(s * 0.125, 0.005, _cyl(e, i)), 0.011, BLACK, -1.0, 6)
			pipe([Vector3(s * 0.122, 0.005, _cyl(e, i)), Vector3(s * 0.108, 0.016, _cyl(e, i) - 0.03), Vector3(s * 0.102, 0.014, -half + 0.01)], 0.0065, Color(e.leads), 4)
		rod(Vector3(-s * 0.03, 0.04, half - 0.05), Vector3(-s * 0.03, 0.066, half - 0.05), 0.022, GOLD)
		at = home
		var out := 0.30 if trumpets else 0.34
		for i in int(e.n):   # Krümmer
			pipe([Vector3(s * 0.24, -0.10, _cyl(e, i)), Vector3(s * out, -0.12, _cyl(e, i)), Vector3(s * (out + 0.03), -0.14, half * 0.7)], 0.022, RUST)
	_front_drive(half)
	# Hinten die Kupplungsglocke
	rod(Vector3(0, -0.15, half - 0.02), Vector3(0, -0.15, half + 0.02), 0.125, ALU, -1.0, 12)
	rod(Vector3(0, -0.15, half + 0.02), Vector3(0, -0.15, half + 0.06), 0.105, IRON, 0.075, 12, ALU)
	if trumpets:
		box(Vector3(0, 0.0, 0), Vector3(0.20, 0.08, half * 2.0 - 0.06), ALU)
		return
	# Sammelkasten mit Rippen, acht Saugrohre
	for s: float in [-1.0, 1.0]:
		for i in int(e.n):
			pipe([Vector3(s * 0.115, -0.03, _cyl(e, i)), Vector3(s * 0.10, 0.05, _cyl(e, i)), Vector3(s * 0.04, 0.075, _cyl(e, i))], 0.022, ALU)
	box(Vector3(0, 0.075, 0), Vector3(0.13, 0.075, half * 2.0 - 0.08), Color(e.plenum), Vector2(0.016, 0.010))
	for i in 5:
		box(Vector3(0, 0.116, (i - 2) * half * 0.30), Vector3(0.085, 0.010, 0.020), IRON)


# --- Alles drumherum --------------------------------------------------------------

## Füllt die Wanne aus engine_bay.gd; top = Höhe der Haube an der Stelle z
func fill(bay: Dictionary, top: Callable, paint: Color) -> void:
	if bay.has("rear"):
		_fill_rear(bay, top)
	else:
		_fill_front(bay, top, paint)


func _fill_front(bay: Dictionary, top: Callable, paint: Color) -> void:
	var e: Dictionary = bay.engine
	var z0: float = bay.z[0] + 0.035
	var z1: float = bay.z[1] - 0.035
	var ax: float = bay.axle
	var wide := func(z: float) -> float: return remap(z, bay.z[0], bay.z[1], bay.x[0], bay.x[1]) - 0.035
	var slope := -atan((top.call(z1) - top.call(z0)) / (z1 - z0))
	var cross: bool = e.get("cross", false)
	# Motor so weit hinten wie möglich, parallel zur Haube
	var zc := z1 - (0.29 if cross else 0.05 + length(e) * 0.5)
	at = Transform3D(Basis(Vector3.RIGHT, slope), Vector3(0, top.call(zc) - 0.088, zc))
	if cross:
		at = at * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
	inline(e)
	var engine := at
	var t := engine * turbo_at(e)
	var throttle := engine * Vector3(plenum_x(e), 0, -length(e) * 0.5 - 0.015)
	at = Transform3D.IDENTITY
	_radiator(z0, top.call(z0) - 0.03)
	# Ladeluft: vom Lader nach unten zum Kühler und auf der anderen Seite hoch zur Drosselklappe
	var cold := z0 + 0.10
	if cross:
		pipe([t + Vector3(-0.05, -0.03, -0.03), Vector3(t.x - 0.05, -0.20, cold + 0.02)], 0.028, BRIGHT)
		pipe([Vector3(-0.41, -0.22, cold + 0.02), Vector3(-0.41, -0.04, cold + 0.04), Vector3(-0.42, throttle.y, throttle.z), throttle], 0.030, BRIGHT)
	else:
		pipe([t + Vector3(0.04, -0.03, -0.045), Vector3(0.415, t.y - 0.03, t.z - 0.07), Vector3(0.415, -0.06, cold + 0.03), Vector3(0.40, -0.22, cold + 0.01)], 0.030, BRIGHT)
		pipe([Vector3(-0.40, -0.22, cold + 0.01), Vector3(-0.40, -0.03, cold + 0.03), Vector3(throttle.x, throttle.y, cold + 0.07), throttle], 0.032, BRIGHT)
		clamp_at(throttle + Vector3(0, 0, -0.02), Vector3.BACK, 0.040)
	# Wasserschläuche
	var hose_y: float = top.call(z0 + 0.06) - 0.055
	if cross:
		pipe([Vector3(0.28, hose_y, z0 + 0.06), Vector3(0.34, hose_y, cold + 0.08), engine * Vector3(-0.05, -0.02, length(e) * 0.5)], 0.021, RUBBER)
	else:
		var out := engine * Vector3(-0.04, -0.03, -length(e) * 0.5 - 0.03)
		pipe([Vector3(-0.20, hose_y, z0 + 0.06), Vector3(-0.20, hose_y, (z0 + out.z) * 0.5), out], 0.021, RUBBER)
		clamp_at(Vector3(-0.20, hose_y, z0 + 0.085), Vector3.BACK, 0.026)
	# Dome mit Lagern, Streben zur Spritzwand
	for s: float in [-1.0, 1.0]:
		var x: float = s * (wide.call(ax) - 0.075)
		var y: float = top.call(ax) - 0.035
		rod(Vector3(x, 0.0, ax), Vector3(x, y, ax), 0.085, paint.darkened(0.06), 0.072, 10)
		rod(Vector3(x, y, ax), Vector3(x, y + 0.008, ax), 0.046, BLACK)
		for k in 3:
			var a := TAU * k / 3.0
			box(Vector3(x + cos(a) * 0.058, y + 0.004, ax + sin(a) * 0.058), Vector3(0.014, 0.012, 0.014), BRIGHT)
		pipe([Vector3(x, y + 0.006, ax + 0.03), Vector3(s * 0.33, top.call(z1) - 0.040, z1 - 0.005)], 0.012, Color(e.brace))
	# Hinter den Domen: links Bremskraftverstärker mit Behälter, rechts Batterie
	var by: float = top.call(z1) - 0.105
	rod(Vector3(-0.42, by, z1), Vector3(-0.42, by, z1 - 0.055), 0.072, BLACK, 0.060, 10)
	rod(Vector3(-0.42, by, z1 - 0.055), Vector3(-0.42, by, z1 - 0.15), 0.020, ALU)
	box(Vector3(-0.42, by + 0.045, z1 - 0.105), Vector3(0.05, 0.045, 0.075), Color("e8e4d4"))
	box(Vector3(-0.42, by + 0.072, z1 - 0.105), Vector3(0.034, 0.012, 0.034), Color("ffc81e"))
	var room: float = z1 - ax - 0.095
	var bat := Vector3(wide.call(z1) - 0.095, 0, z1 - minf(room, 0.25) * 0.5 - 0.005)
	var tall: float = minf(0.085, top.call(bat.z) - 0.022 - 0.035)
	var deep := minf(room - 0.01, 0.23)
	box(bat + Vector3(0, 0.022 + tall * 0.5, 0), Vector3(0.155, tall, deep), BLACK)
	box(bat + Vector3(0, 0.022 + tall, 0), Vector3(0.140, 0.008, deep - 0.02), Color("3b6fc4"))
	for s: float in [-1.0, 1.0]:
		var c := Color("c92a22") if s > 0.0 else Color("24272d")
		var p := bat + Vector3(0.035, 0.030 + tall, s * deep * 0.28)
		box(p, Vector3(0.032, 0.014, 0.032), c)
		pipe([p, p + Vector3(-0.10, 0.006, 0), Vector3(0.20, -0.06, p.z + s * 0.02)], 0.009, c, 4)
	# Sicherungskasten auf dem linken Blech, Kabelbaum an der Spritzwand
	box(Vector3(-wide.call(z1) + 0.07, 0.045, z1 - minf(room, 0.25) * 0.5), Vector3(0.10, 0.050, minf(room - 0.02, 0.17)), BLACK, Vector2(0.006, 0.006))
	box(Vector3(-wide.call(z1) + 0.07, 0.072, z1 - minf(room, 0.25) * 0.5), Vector3(0.05, 0.004, 0.06), Color("ffc81e"))
	pipe([Vector3(-0.46, top.call(z1) - 0.030, z1 - 0.012), Vector3(0.46, top.call(z1) - 0.030, z1 - 0.012)], 0.010, RUBBER, 5)
	# Vorn: links Kühlwasser, rechts Wischwasser
	var nose := ax - 0.27
	var tank := Vector3(-wide.call(nose) + 0.075, top.call(nose) - 0.075, nose)
	box(tank, Vector3(0.11, 0.075, 0.13), Color("e8e4d4"), Vector2(0.006, 0.006))
	box(tank + Vector3(0, -0.018, 0), Vector3(0.113, 0.030, 0.133), Color("58b0a0"))
	rod(tank + Vector3(0, 0.036, 0.02), tank + Vector3(0, 0.050, 0.02), 0.022, BLACK)
	tank.x = wide.call(nose) - 0.065
	box(tank, Vector3(0.09, 0.070, 0.17), Color("aebfd8"), Vector2(0.006, 0.006))
	rod(tank + Vector3(0, 0.034, -0.045), tank + Vector3(0, 0.048, -0.045), 0.020, Color("2f6fd0"))


## Kühler mit Wasserkasten, Lamellen und Lüfter dahinter
func _radiator(z0: float, y1: float) -> void:
	var z := z0 + 0.035
	box(Vector3(0, (y1 + PIT) * 0.5, z), Vector3(0.84, y1 - PIT, 0.045), BLACK)
	box(Vector3(0, y1 - 0.012, z), Vector3(0.86, 0.034, 0.056), ALU, Vector2(0.01, 0.006))
	rod(Vector3(0.30, y1, z), Vector3(0.30, y1 + 0.018, z), 0.022, IRON)
	for i in 14:
		box(Vector3((i - 6.5) * 0.058, (y1 + PIT) * 0.5 - 0.02, z + 0.024), Vector3(0.010, y1 - PIT - 0.06, 0.006), Color("5d636e"))
	rod(Vector3(0.02, -0.14, z + 0.022), Vector3(0.02, -0.14, z + 0.045), 0.135, RUBBER, -1.0, 12)
	for i in 6:
		var d := Vector3(cos(TAU * i / 6.0), sin(TAU * i / 6.0), 0)
		var q := Vector3(-d.y, d.x, 0) * 0.022
		var c := Vector3(0.02, -0.14, z + 0.049)
		face([c + d * 0.03 - q, c + d * 0.03 + q, c + d * 0.125 + q * 1.3, c + d * 0.125 - q * 1.3], Vector3.BACK, Color("aeb4be"))
	rod(Vector3(0.02, -0.14, z + 0.04), Vector3(0.02, -0.14, z + 0.062), 0.034, IRON, -1.0, 8, ALU)


const PIT := -0.28


## Mittelmotor: V8 längs, zwei Lader hinten, Luftkästen an den Seiten
func _fill_rear(bay: Dictionary, top: Callable) -> void:
	var e: Dictionary = bay.engine
	var z0: float = bay.z[0] + 0.035
	var z1: float = bay.z[1] - 0.035
	var zc := z0 + 0.06 + length(e) * 0.5
	at = Transform3D(Basis.IDENTITY, Vector3(0, top.call(zc) - 0.085, zc))
	vee(e)
	at = Transform3D.IDENTITY
	for s: float in [-1.0, 1.0]:
		var t := Vector3(s * 0.33, top.call(z1) - 0.10, z1 - 0.10)
		turbo(t)
		pipe([t + Vector3(-s * 0.03, 0.03, -0.05), Vector3(s * 0.20, top.call(z1) - 0.030, z1 - 0.06), Vector3(s * 0.05, top.call(z1) - 0.020, z1 - 0.07)], 0.026, BRIGHT)
		# Luftkasten an der Seitenwand, Rohr zum Lader
		var box_at := Vector3(s * 0.42, top.call(z0) - 0.10, z0 + 0.13)
		box(box_at, Vector3(0.10, 0.13, 0.24), BLACK)
		box(box_at + Vector3(0, 0.066, 0), Vector3(0.085, 0.012, 0.21), Color("2f6fd0"))
		for k in 4:
			box(box_at + Vector3(0, 0.074, (k - 1.5) * 0.046), Vector3(0.070, 0.008, 0.014), Color("e9d9d4"))
		pipe([box_at + Vector3(0, 0, 0.11), box_at + Vector3(0, 0, 0.18), t + Vector3(0, 0, -0.10)], 0.030, RUBBER)
	pipe([Vector3(-0.46, top.call(z0) - 0.03, z0 + 0.012), Vector3(0.46, top.call(z0) - 0.03, z0 + 0.012)], 0.010, RUBBER, 5)

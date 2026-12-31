extends RefCounted
## Baukasten für die Innenräume (Sicht vom Fahrersitz). Jedes Auto hat in diesem Ordner eine eigene Datei, die hiervon
## erbt und in rooms() ihre Räume nennt; gebaut wird mit tools/build_cockpit.gd.
## Ursprung = Auge des Fahrers, vorwärts -Z, Meter. Die Maße sind auf gute Sicht hin gewählt und nicht auf das
## Blechkleid: Von innen sieht man das Auto außen nicht (siehe Car.set_cockpit()). Farben stecken in den
## Eckpunkten (Deckkraft 0 = leuchtet von selbst), jedes Teil ist ein einziges Netz. Bewegt und beschriftet wird
## alles in scripts/car/cockpit.gd, das die Knoten am Namen erkennt: Room, Wheel/Turn, Wheel/HandL/R, SleeveL/R,
## CuffL/R, Dangle (hängt am Spiegel), Nod (wackelt auf dem Brett), WiperL/R, Mirror, Glass und die Bildflächen
## aus SLOTS. Was der Raum sonst braucht (Auge, Uhrenfarben, Lenkrad), steht in info.

## Lenkrad: vor dem ersten Bauteil setzen, wenn es anders sein soll
var wheel_at := Vector3(0, -0.345, -0.46)
var wheel_r := 0.185
var wheel_tilt := 22.0
var hand_deg := 66.0               ## so weit neben oben greifen die Hände

var info := {}                     ## kommt als Meta "room" ins Modell
var root_node: Node3D
var vs := PackedVector3Array()
var ns := PackedVector3Array()
var cs := PackedColorArray()
var place := Transform3D.IDENTITY   ## alles, was gebaut wird, sitzt an dieser Stelle
var marks := []                    ## [Name, Umriss im Bild] aller Geräte auf dem Brett, siehe flaws()


## Räume dieses Autos: Name der Szene -> Funktion
func rooms() -> Dictionary:
	return {}


func build(room: Callable) -> PackedScene:
	root_node = Node3D.new()
	root_node.name = "Cockpit"
	room.call()
	info.merge({"wheel_r": wheel_r, "hand_deg": hand_deg})
	root_node.set_meta("room", info)
	_own(root_node)
	var ps := PackedScene.new()
	ps.pack(root_node)
	root_node.free()
	return ps


# --- Armaturenbrett am Stück -----------------------------------------------------------

var _rows: Array                   ## Tabelle des Autos (siehe falke.gd)
var _rows_at := PackedFloat32Array()   ## Lauflänge der Vorderkante je Zeile (m)
var _edge := PackedVector2Array()  ## Kante des Kamms im Bild
var _above := ["Shift", "Compass"]  ## stehen oben auf dem Brett oder an der Säule, die Kante verdeckt sie nicht
var soft := 1.0                    ## Rundung des Kamms: 1 = weich gepolstert, 0.3 = fast scharfkantig
var smooth := 0.55                 ## Knicke bis zu diesem Kosinus werden rund schattiert, 0.99 = kantig


func _sweep(rows: Array) -> void:
	_rows = rows
	_rows_at = PackedFloat32Array([0.0])
	for i in range(1, rows.size()):
		_rows_at.append(_rows_at[-1] + Vector2(rows[i][0], rows[i][1]).distance_to(Vector2(rows[i - 1][0], rows[i - 1][1])))


## Tabelle aus kurzen Zeilen [x, z, Blickrichtung, Höhe, Tiefe, Unterkante, Dicke, Ablage?], beide Türen kommen dazu.
## door: y und waist verschieben Oberkante und Polster der Türen, fat = Dicke der Armlehne
func _around(mid: Array, door := {}) -> void:
	var up: float = door.get("y", 0.0)
	var low: float = door.get("waist", 0.0)
	var fat: float = door.get("fat", 1.9)
	var deep: float = door.get("depth", 0.018)
	var rows := []
	for e: Array in [[-0.835, 0.25, 90, -0.90, 0.25, -0.262, -0.385, 1.0], [-0.830, -0.15, 90, -0.90, -0.15, -0.257, -0.380, 1.0],
			[-0.812, -0.36, 76, -0.90, -0.60, -0.245, -0.372, 0.8], [-0.735, -0.490, 40, -0.88, -0.93, -0.233, -0.364, 0.6]]:
		rows.append([e[0], e[1], e[2], e[3], e[4], float(e[5]) + up, deep, float(e[6]) + low, float(e[7]) * fat, 0.0])
	for m: Array in mid:
		rows.append([m[0], m[1], m[2], m[0], -0.95, m[3], m[4], m[5], m[6], m[7] if m.size() > 7 else 0.0])
	for e: Array in [[1.320, -0.500, -44, 1.46, -0.92, -0.236, -0.364, 0.6], [1.392, -0.36, -76, 1.48, -0.60, -0.246, -0.372, 0.8], [1.405, 0.25, -90, 1.48, 0.25, -0.262, -0.385, 1.0]]:
		rows.append([e[0], e[1], e[2], e[3], e[4], float(e[5]) + up, deep, float(e[6]) + low, float(e[7]) * fat, 0.0])
	_sweep(rows)


## Querschnitt an der Stelle s: hinten an der Scheibe, über den Kamm, in die Nische, über das Polster nach unten
func _cut(s: float) -> PackedVector3Array:
	s = clampf(s, 0.0, _rows_at[-1])
	var i := clampi(_rows_at.bsearch(s) - 1, 0, _rows.size() - 2)
	var h := maxi(i - 1, 0)
	var j := mini(i + 2, _rows.size() - 1)
	var span := _rows_at[i + 1] - _rows_at[i]
	var w := (s - _rows_at[i]) / span
	var v := []
	for k: int in _rows[i].size():
		v.append(cubic_interpolate_in_time(_rows[i][k], _rows[i + 1][k], _rows[h][k], _rows[j][k], w, span,
			_rows_at[h] - _rows_at[i] if h < i else -span, _rows_at[j] - _rows_at[i] if j > i + 1 else span * 2.0))
	v[5] = clampf(v[5], minf(_rows[i][5], _rows[i + 1][5]) - 0.012, maxf(_rows[i][5], _rows[i + 1][5]) + 0.012)   # bei weiten Abständen schießt die Kurve sonst über
	var out := Vector3(sin(deg_to_rad(v[2])), 0, cos(deg_to_rad(v[2])))
	var lip := Vector3(v[0], 0, v[1])
	var at := func(y: float, d: float) -> Vector3: return lip + out * d + Vector3(0, y, 0)
	var crest: float = v[5]
	var depth: float = v[6]
	var waist: float = v[7]
	var fat: float = v[8]
	var rear := Vector3(v[3], -0.258, v[4])
	var back: Vector3 = at.call(crest - 0.008 * soft, -0.060)
	var tray: float = v[9] if v.size() > 9 else 0.0   # 1 = offene Ablage: der Boden geht bis zur Vorderkante
	var foot := -depth + (crest - 0.032 - waist) * 0.15
	var bulge := func(d: float) -> float: return lerpf(foot + d * fat, d * fat * 0.5 - 0.012, tray)
	return PackedVector3Array([rear, rear.lerp(back, 0.55) - Vector3(0, 0.010 * soft, 0), back, at.call(crest, -0.030 * soft), at.call(crest - 0.005 * soft, -0.006 * soft),
		at.call(crest - 0.010 * soft, 0.0), at.call(crest - 0.010 * soft - 0.0065, 0.0), at.call(crest - 0.024, -0.004), at.call(crest - 0.032, -depth), at.call(waist, foot),
		at.call(waist - 0.005, lerpf(foot + 0.010, -0.020, tray)), at.call(waist - 0.009 + 0.016 * tray, bulge.call(0.022)), at.call(waist - 0.030, bulge.call(0.034)),
		at.call(waist - 0.058, bulge.call(0.026)), at.call(waist - 0.070, bulge.call(0.0)), at.call(-0.74, foot - 0.03)])


## Farben: top, crest (Kamm), edge (Kante und unten), inside (Nische; Liste = Streifen von oben nach unten, etwa Holz),
## trim (Zierleiste), pad (Polster), piping (Keder, sonst edge), seam (zwei Farben für die Doppelnaht), knee (ganz unten)
func _dashboard(c: Dictionary) -> void:
	var edge: String = c.edge
	var inside: Array = c.inside if c.inside is Array else [c.inside]
	var tint := [c.top, c.top, c.crest, c.crest, edge, c.get("piping", edge), edge, "0c0c0f"] + inside + [c.get("trim", edge), c.pad,
		Color(c.pad).lightened(0.07).to_html(false), c.pad, edge, c.get("knee", edge)]
	var n := ceili(_rows_at[-1] / 0.022)
	var cuts := []
	for i in n + 1:
		var cut := _cut(_rows_at[-1] * i / n)
		var high := cut[8]
		var low := cut[9]
		for k in range(1, inside.size()):
			cut.insert(8 + k, high.lerp(low, float(k) / inside.size()))
		cuts.append(cut)
	_skin(cuts, tint)
	if not c.has("seam"):
		return
	var s := 0.02
	while s < _rows_at[-1]:
		var a := _cut(s)
		var b := _cut(s + 0.012)
		for t: float in [0.10, 0.22]:
			var p := a[2].lerp(a[1], t)
			var q := b[2].lerp(b[1], t)
			beam(p, q, Vector2(0.0028, 0.0028), c.seam[0] if t < 0.2 else c.seam[1])
		s += 0.021


## Haut über mehrere Querschnitte mit gleich vielen Punkten: längs rund, quer nur dort rund, wo der Knick klein ist
func _skin(cuts: Array, tint: Array) -> void:
	var n := cuts.size()
	var flat := []
	for i in n:
		var line := []
		for k in tint.size():
			var along: Vector3 = (cuts[mini(i + 1, n - 1)][k] - cuts[maxi(i - 1, 0)][k]) + (cuts[mini(i + 1, n - 1)][k + 1] - cuts[maxi(i - 1, 0)][k + 1])
			line.append((cuts[i][k + 1] - cuts[i][k]).cross(along).normalized())
		flat.append(line)
	var normal := func(i: int, k: int, point: int) -> Vector3:
		var other := k - 1 if point == k else k + 1
		if other < 0 or other >= tint.size() or flat[i][k].dot(flat[i][other]) < smooth:
			return flat[i][k]
		return (flat[i][k] + flat[i][other]).normalized()
	for i in n - 1:
		for k in tint.size():
			for c: Array in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i, k + 1]]:
				vs.append(cuts[c[0]][c[1]])
				ns.append(normal.call(c[0], k, c[1]))
				cs.append(Color(tint[k]))


## Stelle auf dem Brett, an der die Vorderkante bei x liegt
func _s_at(x: float) -> float:
	var best := 0.0
	var gap := INF
	var s := 0.0
	while s < _rows_at[-1]:
		var c := _cut(s)[5]
		if absf(c.x - x) < gap:
			gap = absf(c.x - x)
			best = s
		s += 0.002
	return best


func _patch(s: float, k: int, t: float) -> Transform3D:
	var c := _cut(s)
	var along := (_cut(s + 0.01)[k].lerp(_cut(s + 0.01)[k + 1], t) - _cut(s - 0.01)[k].lerp(_cut(s - 0.01)[k + 1], t)).normalized()
	var up := (c[k] - c[k + 1]).normalized()
	var out := along.cross(up).normalized()
	return Transform3D(Basis(along, out.cross(along), out), c[k].lerp(c[k + 1], t))


## Platz in der Nische (Höhe y), z zeigt aus der Fläche heraus
func _on(x: float, y: float) -> Transform3D:
	return _on_s(_s_at(x), y)


func _on_s(s: float, y: float) -> Transform3D:
	var c := _cut(s)
	return _patch(s, 8, (y - c[8].y) / (c[9].y - c[8].y))


func _on_door(z: float, y: float, right: bool) -> Transform3D:
	var s := _rows_at[-1] if right else 0.0
	while _cut(s)[5].z > z:
		s += -0.004 if right else 0.004
	return _on_s(s, y)


## Platz auf der Türverkleidung unter der Armlehne, t = 0 oben, 1 unten
func _door_low(z: float, t: float, right: bool) -> Transform3D:
	var s := _rows_at[-1] if right else 0.0
	while _cut(s)[5].z > z:
		s += -0.004 if right else 0.004
	return _patch(s, 14, t)


## Beide Türen: Zuggriff, Fensterkurbel und Lautsprecher. style: chrome, sport, bare (nur Zugschlaufe)
func _doors(metal: String, dark: String, style := "sport") -> void:
	for right: bool in [false, true]:
		var s := 1.0 if right else -1.0
		place = _on_door(-0.27, -0.315, right)
		if style == "bare":
			for k in 6:   # Zugschlaufe aus Gurtband
				var a := lerpf(-1.0, 1.0, k / 6.0)
				var b := lerpf(-1.0, 1.0, (k + 1) / 6.0)
				beam(Vector3(a * 0.070, 0.012 - 0.034 * (1.0 - a * a), 0.004 + 0.018 * (1.0 - a * a)), Vector3(b * 0.070, 0.012 - 0.034 * (1.0 - b * b), 0.004 + 0.018 * (1.0 - b * b)), Vector2(0.018, 0.004), metal)
			for e: float in [-1.0, 1.0]:
				cylinder(Vector3(e * 0.070, 0.012, 0.005), 0.011, 0.008, dark, Vector3(90, 0, 0), 8)
			continue
		_grab(0.120, metal, dark if style == "sport" else metal, 0.026)
		place = _on_door(-0.40, -0.318, right)
		cylinder(Vector3(0, 0, 0.004), 0.015, 0.008, metal, Vector3(90, 0, 0), 12)
		rod(Vector3(0, 0, 0.010), Vector3(s * 0.050, -0.022, 0.014), 0.0055, metal, 6)
		cylinder(Vector3(s * 0.050, -0.022, 0.022), 0.010, 0.018, dark, Vector3(90, 0, 0), 8)
		_speaker(_door_low(-0.34, 0.24, right), 0.062, "0c0c0f", metal)
	place = Transform3D.IDENTITY


## Platz oben auf dem Brett, t = 0 an der Scheibe, 1 kurz vor dem Kamm
func _on_top(x: float, t: float) -> Transform3D:
	return _patch(_s_at(x), 0, t / 0.55) if t < 0.55 else _patch(_s_at(x), 1, (t - 0.55) / 0.45)


## Platz auf dem Boden der offenen Ablage, y zeigt nach oben. t = 0 hinten, 1 vorn
func _shelf(x: float, t: float, turn := 0.0) -> Transform3D:
	var c := _cut(_s_at(x))
	return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), c[9].lerp(c[10], t) + Vector3(0, 0.001, 0))


## Platz oben auf dem Kamm, y zeigt nach oben
func _ledge(x: float, t: float, turn := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), _on_top(x, t).origin)


# --- Bausteine für das Armaturenbrett: liegen an place, z zeigt zum Fahrer ------------------------

## Uhr mit Metallring in der Nische, thick = Stärke des Rings
func _dial(part: String, t: Transform3D, r: float, rim: String, thick := 1.0) -> void:
	place = t
	_mark(part, Vector2.ONE * (r + 0.003 + 0.0045 * thick) * 2.0, 0.003, true)
	ring(r + 0.003, 0.0045 * thick, "0c0c0f", 28)
	ring(r - 0.001, 0.0026 * thick, rim, 28)
	place = Transform3D.IDENTITY
	screen_on(part, t, Vector2.ONE * r * 2.0, 0.003)


## Drehzahl und Tempo nebeneinander, dazwischen die Warnlampen. So groß, dass weder Kante noch Hände noch Bildrand stören
func _cluster(rim: String) -> void:
	_dial("Rpm", _on(-0.0765, -0.3130), 0.0665, rim, 0.8)
	_dial("Speed", _on(0.0765, -0.3130), 0.0665, rim, 0.8)
	screen_on("Lamps", _on(0.0, -0.2485), Vector2(0.050, 0.0143))


## Runder Lüfter mit Lamellen
func _vent(r: float, rim: String, mark: String) -> void:
	_mark("Lüfter", Vector2.ONE * (r + 0.011) * 2.0, 0.012, true)
	cylinder(Vector3(0, 0, 0.001), r, 0.004, "08080a", Vector3(90, 0, 0), 20)
	ring(r + 0.004, 0.007, "26272d", 22)
	ring(r - 0.002, 0.0035, rim, 22)
	for i in range(-2, 3):
		var y := i * r * 0.36
		box(Vector3(0, y, 0.006), Vector3(sqrt(maxf(r * r - y * y, 0.0)) * 1.86, 0.004, 0.010), "3d3f4a", Vector3(24, 0, 0))
	box(Vector3(0, 0, 0.012), Vector3(0.006, r * 1.5, 0.004), "26272d")
	cylinder(Vector3(0, 0, 0.014), 0.007, 0.006, mark, Vector3(90, 0, 0), 8)


## Wippschalter mit Kontrollleuchte
func _rocker(lamp: String) -> void:
	_mark("Wippe", Vector2(0.031, 0.044), 0.010)
	box(Vector3(0, 0, 0.002), Vector3(0.031, 0.044, 0.006), "0c0c0f")
	box(Vector3(0, 0.008, 0.007), Vector3(0.025, 0.021, 0.008), "3d3f4a", Vector3(-10, 0, 0))
	box(Vector3(0, -0.011, 0.007), Vector3(0.025, 0.017, 0.008), "2b2c34", Vector3(12, 0, 0))
	box(Vector3(0, 0.012, 0.0125), Vector3(0.013, 0.005, 0.002), lamp, Vector3(-10, 0, 0))


## Kippschalter, mit guard auch unter einer farbigen Klappe
func _toggle(guard: String) -> void:
	_mark("Kippschalter", Vector2(0.020, 0.028), 0.012)
	cylinder(Vector3(0, 0, 0.003), 0.010, 0.006, "6a6d77", Vector3(90, 0, 0), 8)
	if guard != "":
		box(Vector3(0, 0.004, 0.010), Vector3(0.020, 0.030, 0.014), guard, Vector3(-14, 0, 0))
	else:
		rod(Vector3(0, 0, 0.004), Vector3(0, 0.012, 0.022), 0.0042, "d5d8de", 6)


## Lüftungsschlitz an der Scheibe mit Stegen
func _defrost(x0: float, x1: float, t: float, hole: String, bar: String) -> void:
	var n := roundi((x1 - x0) / 0.045)
	for i in n:
		if i % 12 == 11:
			continue
		place = _on_top(lerpf(x0, x1, (i + 0.5) / n), t)
		box(Vector3(0, 0, 0.001), Vector3((x1 - x0) / n + 0.002, 0.040, 0.006), hole)
		box(Vector3(0, 0, 0.004), Vector3(0.008, 0.040, 0.006), bar)
	place = Transform3D.IDENTITY


## Hochtöner: Ring mit Lochblech
func _speaker(t: Transform3D, r: float, hole: String, rim: String) -> void:
	place = t
	cylinder(Vector3(0, 0, 0.002), r, 0.004, hole, Vector3(90, 0, 0), 18)
	ring(r, 0.004, rim, 18)
	for x in range(-2, 3):
		for y in range(-2, 3):
			if Vector2(x, y).length() < 2.3:
				box(Vector3(x, y, 0) * r * 0.36 + Vector3(0, 0, 0.004), Vector3(0.006, 0.006, 0.002), rim)
	place = Transform3D.IDENTITY


## Fuge, die der Rundung folgt: Deckel mit den Ecken x0/x1 und y0/y1
func _groove(x0: float, x1: float, y0: float, y1: float, color: String) -> void:
	const N := 10
	place = Transform3D.IDENTITY
	for y: float in [y0, y1]:
		for i in N:
			beam(_on(lerpf(x0, x1, float(i) / N), y).origin, _on(lerpf(x0, x1, float(i + 1) / N), y).origin, Vector2(0.004, 0.004), color)
	for x: float in [x0, x1]:
		beam(_on(x, y0).origin, _on(x, y1).origin, Vector2(0.004, 0.004), color)


## Schmaler Rahmen um ein eingebautes Gerät
func _frame(size: Vector2, w: float, color: String) -> void:
	_mark("Rahmen", size + Vector2(w, w), 0.017)
	for s: float in [-1.0, 1.0]:
		box(Vector3(0, s * size.y * 0.5, 0.004), Vector3(size.x + w, w, 0.026), color)
		box(Vector3(s * size.x * 0.5, 0, 0.004), Vector3(w, size.y + w, 0.026), color)


# --- Bausteine -------------------------------------------------------------------

## Dach, Scheibenrahmen, Säulen und Türen. head = Oberkante der Scheibe
func _shell(trim: String, roof: String, head: float) -> void:
	profile([Vector2(head, -0.62), Vector2(head + 0.05, -0.66), Vector2(head + 0.08, 0.6), Vector2(head + 0.03, 0.6)], -0.85, 1.5, roof)
	box(Vector3(0.32, head + 0.005, -0.635), Vector3(2.4, 0.045, 0.05), trim)
	for s: Array in [[-0.86, -0.66], [1.44, 1.24]]:
		beam(Vector3(s[0], -0.30, -0.92), Vector3(s[1], head + 0.02, -0.62), Vector2(0.075, 0.06), trim)
		box(Vector3(s[0] + signf(s[0]) * 0.02, -0.55, -0.35), Vector3(0.05, 0.55, 1.3), trim)
		box(Vector3(s[1] + signf(s[1]) * 0.03, head, -0.05), Vector3(0.06, 0.06, 1.2), trim)


func _mirror(at: Vector3, size: Vector2, frame: String) -> void:
	box(at + Vector3(0, 0, -0.012), Vector3(size.x + 0.014, size.y + 0.014, 0.02), frame, Vector3(0, 14, 0))
	rod(at + Vector3(0, 0, -0.02), at + Vector3(0, 0.09, -0.05), 0.007, frame)
	screen("Mirror", at + Vector3(-0.001, 0, 0.002), size, Vector3(0, 14, 0))


## Schrieb auf dem Schoß des Beifahrers, frei vor dem Armaturenbrett, dazu Klemmbrett und Arme
func _codriver(at: Vector3, tilt: Vector3, sleeve: String, glove: String) -> void:
	screen("Pad", at, Vector2(0.25, 0.17), tilt)
	box(at + Vector3(0.004, -0.012, -0.006), Vector3(0.27, 0.185, 0.008), "22242b", tilt)
	for s: float in [-1.0, 1.0]:
		var h := at + Vector3(s * 0.125, -0.035, 0.03 + s * 0.045)
		box(h, Vector3(0.045, 0.035, 0.07), glove, Vector3(-30, tilt.y, 0))
		rod(h + Vector3(0, -0.01, 0.03), h + Vector3(s * 0.1 + 0.06, -0.25, 0.28), 0.036, sleeve, 8)


func _dice(at: Vector3, color: String) -> void:
	for s: float in [-1.0, 1.0]:
		rod(Vector3.ZERO, Vector3(s * 0.024, -0.070 - s * 0.017, 0), 0.0016, "f2f2ec", 4)
		var t := Transform3D(Basis.from_euler(Vector3(12, 25 + s * 20, 8 * s) * PI / 180.0), Vector3(s * 0.026, -0.090 - s * 0.017, 0))
		box(Vector3.ZERO, Vector3.ONE * 0.036, color, Vector3.ZERO, t)
		for q: Vector2 in [Vector2(-0.009, -0.009), Vector2(0.009, 0.009), Vector2.ZERO]:
			box(Vector3(q.x, q.y, 0.0185), Vector3(0.006, 0.006, 0.001), "f7f7f2", Vector3.ZERO, t)
			for x: float in [-0.0185, 0.0185]:
				box(Vector3(x, q.y, q.x), Vector3(0.001, 0.006, 0.006), "f7f7f2", Vector3.ZERO, t)
	add("Dangle", root_node, at)


## Lenkrad. Pflicht: rim (Farbe), thick, spokes = [[Winkel, Breite], …], spoke (Farbe). Wahlweise mark (Strich oben),
## square (eckiger Kranz), wood (zweite Farbe im Wechsel), hub + hub_r, horn (Farbe eines dünnen Rings innen),
## holes (Farbe der Löcher in den Speichen), pads = [[Winkel, Farbe], …] Knöpfe auf den Speichen
func _wheel(o: Dictionary) -> void:
	var w := Node3D.new()
	w.name = "Wheel"
	w.position = wheel_at
	w.rotation_degrees.x = -wheel_tilt
	root_node.add_child(w)
	var square: bool = o.get("square", false)
	const SEG := 32
	for i in SEG:
		var a := TAU * i / SEG
		var b := TAU * (i + 1) / SEG
		var c: String = o.rim if not o.has("wood") or i % 4 < 2 else o.wood
		_bow(a, b, square, o.thick, c)
	if o.has("mark"):
		for i in 2:
			_bow(deg_to_rad(85 + i * 5), deg_to_rad(90 + i * 5), square, float(o.thick) + 0.002, o.mark)
	var hub_r: float = o.get("hub_r", 0.045)
	for q: Array in o.spokes:
		var a := deg_to_rad(q[0])
		var d := Vector3(cos(a), sin(a), 0)
		var r := _rim(a, square)
		box(d * r * 0.55 + Vector3(0, 0, -0.012), Vector3(r * 0.92, q[1], 0.008), o.spoke, Vector3(0, 0, q[0]))
		if o.has("holes"):
			for k in 3:
				cylinder(d * r * (0.42 + k * 0.18) + Vector3(0, 0, -0.0075), float(q[1]) * (0.34 - k * 0.05), 0.002, o.holes, Vector3(90, 0, 0), 8)
	for q: Array in o.get("pads", []):
		var a := deg_to_rad(q[0])
		cylinder(Vector3(cos(a), sin(a), 0) * wheel_r * 0.62 + Vector3(0, 0, -0.004), 0.011, 0.012, q[1], Vector3(90, 0, 0), 8)
	if o.has("horn"):
		ring(wheel_r * 0.62, 0.0035, o.horn, 28)
	cylinder(Vector3(0, 0, -0.008), hub_r, 0.03, o.get("hub", o.spoke), Vector3(90, 0, 0), 12)
	add("Turn", w)
	info["grip_r"] = _rim(deg_to_rad(90.0 - hand_deg), square)


## Halbmesser des Kranzes in Richtung a
func _rim(a: float, square: bool) -> float:
	return wheel_r if not square else wheel_r * 0.95 / pow(pow(absf(cos(a)), 5.0) + pow(absf(sin(a)), 5.0), 0.2)


func _bow(a: float, b: float, square: bool, thick: float, color: String) -> void:
	const SIDES := 6
	var mid := (a + b) * 0.5
	for k in SIDES:
		var q := []
		for e: Array in [[a, k], [b, k], [b, k + 1], [a, k + 1]]:
			var t := TAU * float(e[1]) / SIDES
			q.append(Vector3(cos(e[0]), sin(e[0]), 0) * (_rim(e[0], square) + thick * cos(t)) + Vector3(0, 0, thick * sin(t)))
		face(q, (q[0] + q[1] + q[2] + q[3]) * 0.25 - Vector3(cos(mid), sin(mid), 0) * _rim(mid, square), Color(color))


## Hände hängen am Lenkrad (gedreht wird in cockpit.gd), Ärmel und Bündchen sind Rohre der Länge 1.
## o: stripe = Farbe von Ringeln auf dem Ärmel, watch = Uhr am linken Handgelenk, knuckles = Farbe der Fingerknöchel
func _hands(glove: String, cuff: String, sleeve: String, o := {}) -> void:
	for s: float in [-1.0, 1.0]:
		var n := "L" if s < 0.0 else "R"
		box(Vector3(0, -0.004, 0.020), Vector3(0.078, 0.050, 0.030), glove)
		for f in 4:
			box(Vector3(-0.029 + f * 0.0195, 0.024, 0.006), Vector3(0.017, 0.024, 0.042), Color(o.get("knuckles", glove)).lightened(0.05 * (f % 2)).to_html(false), Vector3(12, 0, 0))
		box(Vector3(-s * 0.040, -0.018, 0.012), Vector3(0.020, 0.046, 0.022), glove, Vector3(0, 0, s * 24))
		var back := Vector3(-18, 0, s * 38)
		box(Vector3(s * 0.026, -0.026, 0.030), Vector3(0.050, 0.018, 0.038), cuff, back)   # Handgelenk nach außen, sonst verdeckt es die Uhren
		if s < 0.0 and o.has("watch"):
			box(Vector3(s * 0.022, -0.020, 0.036), Vector3(0.030, 0.026, 0.034), o.watch, back)
			box(Vector3(s * 0.022, -0.020, 0.0535), Vector3(0.022, 0.018, 0.002), "e8ecef", back)
		add("Hand" + n, root_node.get_node("Wheel"))
		rod(Vector3(0, -0.5, 0), Vector3(0, 0.5, 0), 0.033, sleeve, 8)
		if o.has("stripe"):
			for k in 7:
				rod(Vector3(0, -0.5 + k * 0.145, 0), Vector3(0, -0.44 + k * 0.145, 0), 0.0345, o.stripe, 8)
		add("Sleeve" + n)
		rod(Vector3(0, -0.5, 0), Vector3(0, 0.5, 0), 0.035, cuff, 8)
		add("Cuff" + n)


## Scheibe für Tropfen und Risse, davor zwei Wischer. Wischer liegen in der Scheibenebene, Drehpunkt unten
func _glass(head: float) -> void:
	var low := Vector3(0.29, -0.275, -0.925)
	var up := Vector3(0.29, head, -0.655) - low
	var b := Basis(Vector3.RIGHT, up.normalized(), Vector3.RIGHT.cross(up.normalized()))
	var q := QuadMesh.new()
	q.size = Vector2(2.22, up.length())
	var g := MeshInstance3D.new()
	g.name = "Glass"
	g.mesh = q
	g.transform = Transform3D(b, low + up * 0.5)
	root_node.add_child(g)
	for x: Array in [["WiperL", -0.42], ["WiperR", 0.46]]:
		rod(Vector3.ZERO, Vector3(0.50, 0, 0), 0.0035, "0d0d10", 5)
		box(Vector3(0.29, 0.007, 0), Vector3(0.40, 0.006, 0.006), "0d0d10")
		add(x[0], root_node, low + Vector3(float(x[1]) - 0.29, 0, 0) + b * Vector3(0, 0.012, -0.012))
		(root_node.get_node(String(x[0])) as Node3D).basis = b


## Käfig. style: y = Eckstreben wie im Falken, x = Kreuz im Seitenfenster, slim = nur Säulen und Querrohr
func _cage(color: String, pad: String, style := "y", r := 0.021) -> void:
	for s: Array in [[-0.80, -0.615, 1.0], [1.38, 1.18, -1.0]]:
		var foot := Vector3(s[0], -0.35, -0.86)
		var top := Vector3(s[1], 0.285, -0.56)
		rod(foot, top, r, color, 8)
		rod(top, Vector3(s[1], 0.31, 0.6), r, color, 8)
		if style == "y":
			rod(foot.lerp(top, 0.62), top + Vector3(s[2] * 0.20, 0, 0), r * 0.71, color, 8)
		elif style == "x":
			rod(foot.lerp(top, 0.30), Vector3(s[1] - s[2] * 0.12, 0.29, 0.30), r * 0.8, color, 8)
			rod(top.lerp(foot, 0.04), Vector3(s[0] - s[2] * 0.03, -0.27, 0.30), r * 0.8, color, 8)
		cylinder(foot.lerp(top, 0.155), r * 1.7, 0.024, pad, Vector3.ZERO, 10)
	rod(Vector3(-0.615, 0.285, -0.56), Vector3(1.18, 0.285, -0.56), r, color, 8)
	rod(Vector3(-0.60, 0.285, -0.56), Vector3(0.34, 0.285, -0.56), 0.034, pad, 8)


func _visor(x0: float, x1: float, color: String) -> void:
	profile([Vector2(0.272, -0.52), Vector2(0.282, -0.52), Vector2(0.262, -0.38), Vector2(0.252, -0.38)], x0, x1, color)


# --- Kleinteile: liegen an place, z zeigt zum Fahrer --------------------------------------------------

func _button(size: Vector2, color: String, lamp := "") -> void:
	_mark("Taste", size, 0.007)
	box(Vector3(0, 0, 0.003), Vector3(size.x, size.y, 0.008), color)
	if lamp != "":
		box(Vector3(0, size.y * 0.22, 0.0075), Vector3(size.x * 0.55, maxf(size.y * 0.16, 0.0025), 0.002), lamp)


func _knob(r: float, color: String, mark: String, turn := -40.0) -> void:
	_mark("Drehknopf", Vector2.ONE * r * 2.7, 0.019, true)
	cylinder(Vector3(0, 0, 0.002), r * 1.35, 0.005, "0c0c0f", Vector3(90, 0, 0), 12)
	cylinder(Vector3(0, 0, 0.010), r, 0.018, color, Vector3(90, 0, 0), 10)
	box(Vector3(sin(deg_to_rad(-turn)) * r * 0.4, cos(deg_to_rad(turn)) * r * 0.4, 0.020), Vector3(0.003, r, 0.003), mark, Vector3(0, 0, turn))


## Blech mit Nieten in den Ecken und an den langen Kanten
func _plate(size: Vector2, color: String, bolt: String, thick := 0.005) -> void:
	_mark("Blech", size, thick)
	box(Vector3(0, 0, thick * 0.5), Vector3(size.x, size.y, thick), color)
	var n := maxi(roundi(size.x / 0.09), 1)
	for i in n + 1:
		for s: float in [-1.0, 1.0]:
			box(Vector3(lerpf(-0.5, 0.5, float(i) / n) * (size.x - 0.014), s * (size.y * 0.5 - 0.007), thick + 0.001), Vector3(0.0055, 0.0055, 0.003), bolt)


## Eckiger Lüfter
func _louvre(size: Vector2, rim: String, slat: String, n := 4) -> void:
	box(Vector3(0, 0, 0.001), Vector3(size.x, size.y, 0.004), "08080a")
	_frame(size, 0.005, rim)
	for i in n:
		box(Vector3(0, lerpf(-0.5, 0.5, (i + 0.5) / n) * size.y, 0.006), Vector3(size.x * 0.96, 0.0035, 0.010), slat, Vector3(24, 0, 0))


## Aufkleber: Grundfarbe und Streifen [Höhe -0.5..0.5, Dicke, Farbe]
func _sticker(size: Vector2, color: String, stripes := [], turn := 0.0) -> void:
	box(Vector3(0, 0, 0.0015), Vector3(size.x, size.y, 0.002), color, Vector3(0, 0, turn))
	for q: Array in stripes:
		var at := Vector3(0, float(q[0]) * size.y, 0.003).rotated(Vector3.BACK, deg_to_rad(turn))
		box(at, Vector3(size.x * 0.86, float(q[1]) * size.y, 0.002), q[2], Vector3(0, 0, turn))


## Sicherungen in einer Reihe
func _fuses(n: int, step: float) -> void:
	for i in n:
		box(Vector3((i - (n - 1) * 0.5) * step, 0, 0.007), Vector3(step * 0.6, 0.017, 0.010), ["d8262b", "2f6fd6", "ffc81e", "5fd35a"][i % 4])


func _grab(width: float, color: String, grip: String, out := 0.045) -> void:
	for s: float in [-1.0, 1.0]:
		rod(Vector3(s * width * 0.5, 0, 0), Vector3(s * width * 0.5, 0, out), 0.009, color, 8)
	rod(Vector3(-width * 0.5, 0, out), Vector3(width * 0.5, 0, out), 0.010, color, 8)
	rod(Vector3(-width * 0.36, 0, out), Vector3(width * 0.36, 0, out), 0.0135, grip, 8)


## Leitung durch mehrere Punkte
func cable(pts: Array, r: float, color: String) -> void:
	for i in pts.size() - 1:
		rod(pts[i], pts[i + 1], r, color, 5)


## Spiralkabel von a nach b, hängt in der Mitte um sag durch
func coil(a: Vector3, b: Vector3, sag: float, color: String, turns := 14, r := 0.009) -> void:
	var last := a
	for i in range(1, turns * 5 + 1):
		var t := float(i) / (turns * 5)
		var p := a.lerp(b, t) - Vector3(0, sin(t * PI) * sag, 0) + Vector3(cos(i * TAU / 5.0) * r * 0.4, sin(i * TAU / 5.0), cos(i * TAU / 5.0)) * r
		rod(last, p, 0.0024, color, 4)
		last = p


## Kassette, liegt oder steht je nach place
func _tape(color: String) -> void:
	box(Vector3(0, 0, 0.008), Vector3(0.100, 0.064, 0.016), "1a1a1e")
	box(Vector3(0, 0.008, 0.0165), Vector3(0.088, 0.036, 0.002), color)
	box(Vector3(0, 0.004, 0.0178), Vector3(0.048, 0.014, 0.001), "0c0c0f")


## Zusatzuhr in einem Becher, frei auf dem Brett oder an der Säule. Schaut zum Fahrer
func _cup(part: String, at: Vector3, r: float, color: String, rim: String) -> void:
	place = Transform3D(Basis.looking_at(at.normalized(), Vector3.UP), at)
	cylinder(Vector3(0, 0, -0.022), r * 1.14, 0.044, color, Vector3(90, 0, 0), 16)
	var t := place
	_above.append(part)
	_dial(part, t.translated_local(Vector3(0, 0, 0.002)), r, rim)


## Netz im linken Seitenfenster
func _net(color: String) -> void:
	for i in 9:
		var z := -0.50 + i * 0.085
		rod(Vector3(-0.80, -0.26, z), Vector3(-0.68, 0.27, z), 0.0045, color, 4)
	for i in 6:
		var t := i / 5.0
		rod(Vector3(lerpf(-0.80, -0.68, t), lerpf(-0.24, 0.26, t), -0.50), Vector3(lerpf(-0.80, -0.68, t), lerpf(-0.24, 0.26, t), 0.20), 0.0045, color, 4)


## Trinkflasche, liegt an place mit der Achse nach oben
func _bottle(r: float, h: float, color: String, cap: String) -> void:
	cylinder(Vector3(0, h * 0.42, 0), r, h * 0.84, color, Vector3.ZERO, 12)
	cylinder(Vector3(0, h * 0.90, 0), r * 0.5, h * 0.18, cap, Vector3.ZERO, 8)
	cylinder(Vector3(0, h * 0.42, 0), r * 1.03, h * 0.26, "e8ecef", Vector3.ZERO, 12)


## Handmikrofon des Funkgeräts am Haken, Kabel hängt bis to
func _mic(to: Vector3, color: String) -> void:
	box(Vector3(0, 0, 0.018), Vector3(0.050, 0.070, 0.028), color)
	for i in 4:
		box(Vector3(0, 0.018 - i * 0.008, 0.0325), Vector3(0.032, 0.003, 0.002), "4a4d57")
	box(Vector3(-0.028, 0.006, 0.018), Vector3(0.008, 0.034, 0.016), "8d929c")
	var from := place * Vector3(0, -0.038, 0.018)
	var keep := place
	place = Transform3D.IDENTITY
	coil(from, to, 0.05, "0c0c0f")
	place = keep


## Federbein: gelbe Feder um einen Dämpfer
func _shock(a: Vector3, b: Vector3, r: float, spring: String, body_color: String) -> void:
	rod(a, b, r * 0.45, body_color, 8)
	var u := _along(b - a)
	var last := a + u.x * r
	for i in range(1, 49):
		var w := TAU * i / 8.0
		var p := a.lerp(b, 0.12 + 0.76 * i / 48.0) + (u.x * cos(w) + u.z * sin(w)) * r
		if i > 1:
			rod(last, p, r * 0.17, spring, 5)
		last = p


## Staub und Sand auf dem Brett
func _dust(colors: Array, x0: float, x1: float, n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in n:
		var t := rng.randf_range(0.05, 0.55)
		place = _on_top(rng.randf_range(x0, x1), t)
		box(Vector3(0, 0, 0.0008), Vector3(rng.randf_range(0.02, 0.09), rng.randf_range(0.008, 0.030), 0.0016), colors[i % colors.size()], Vector3(0, 0, rng.randf_range(-20, 20)))
	place = Transform3D.IDENTITY


# --- Am Spiegel und auf dem Brett ----------------------------------------------------------------------

func _string(length: float, color: String) -> void:
	rod(Vector3.ZERO, Vector3(0, -length, 0), 0.0016, color, 4)


## Duftbaum
func _tree(at: Vector3, color: String) -> void:
	_string(0.05, "f2f2ec")
	for i in 3:
		var y := -0.070 - i * 0.026
		face([Vector3(-0.018 - i * 0.008, y - 0.016, 0), Vector3(0.018 + i * 0.008, y - 0.016, 0), Vector3(0, y + 0.022, 0)], Vector3.BACK, Color(color).lightened(0.06 * i))
	box(Vector3(0, -0.146, 0), Vector3(0.012, 0.022, 0.002), "5a3a22")
	add("Dangle", root_node, at)


## Duftkrone
func _crown(at: Vector3, gold: String, gem: String) -> void:
	_string(0.05, "f2f2ec")
	cylinder(Vector3(0, -0.092, 0), 0.030, 0.026, gold, Vector3.ZERO, 10)
	for i in 5:
		var a := TAU * i / 5.0
		rod(Vector3(cos(a) * 0.027, -0.080, sin(a) * 0.027), Vector3(cos(a) * 0.033, -0.054, sin(a) * 0.033), 0.0055, gold, 5)
		box(Vector3(cos(a) * 0.033, -0.050, sin(a) * 0.033), Vector3.ONE * 0.010, gem)
	box(Vector3(0, -0.092, 0.030), Vector3(0.012, 0.012, 0.004), gem)
	add("Dangle", root_node, at)


## Medaille am Band
func _medal(at: Vector3, band: String, stripe: String, metal: String) -> void:
	for s: float in [-1.0, 1.0]:
		beam(Vector3(s * 0.020, 0, 0), Vector3(0, -0.085, 0), Vector2(0.012, 0.002), band)
		beam(Vector3(s * 0.020, 0, 0.0015), Vector3(0, -0.085, 0.0015), Vector2(0.004, 0.002), stripe)
	cylinder(Vector3(0, -0.108, 0), 0.026, 0.006, metal, Vector3(90, 0, 0), 14)
	cylinder(Vector3(0, -0.108, 0.003), 0.018, 0.003, Color(metal).darkened(0.18).to_html(false), Vector3(90, 0, 0), 12)
	add("Dangle", root_node, at)


## Hundemarken
func _tags(at: Vector3, metal: String) -> void:
	_string(0.075, "8d929c")
	for i in 2:
		var turn := -14.0 + i * 24.0
		box(Vector3(0.010 * (i * 2 - 1), -0.100, i * 0.003), Vector3(0.024, 0.044, 0.002), Color(metal).darkened(0.12 * i).to_html(false), Vector3(0, 0, turn))
		for k in 3:
			box(Vector3(0.010 * (i * 2 - 1), -0.094 - k * 0.009, i * 0.003 + 0.0015), Vector3(0.015, 0.002, 0.001), "3a3d46", Vector3(0, 0, turn))
	add("Dangle", root_node, at)


## Zwei Chilischoten
func _chili(at: Vector3) -> void:
	for s: float in [-1.0, 1.0]:
		var p := Vector3(s * 0.016, -0.055 - s * 0.012, 0)
		rod(Vector3.ZERO, p, 0.0016, "f2f2ec", 4)
		rod(p, p + Vector3(0, -0.012, 0), 0.008, "3f9a3a", 6)
		var last := p + Vector3(0, -0.012, 0)
		for i in 4:
			var next := last + Vector3(s * 0.004 * i, -0.016, 0)
			rod(last, next, 0.0105 - i * 0.0022, "d2261a", 7)
			last = next
	add("Dangle", root_node, at)


## Wiesel aus Stoff: langer, schmaler Körper mit Schwanz
func _weasel(at: Vector3, fur: String, belly: String) -> void:
	_string(0.040, "f2f2ec")
	box(Vector3(0, -0.108, 0), Vector3(0.028, 0.080, 0.024), fur)
	box(Vector3(0, -0.106, 0.0125), Vector3(0.016, 0.066, 0.002), belly)
	for s: float in [-1.0, 1.0]:
		box(Vector3(s * 0.017, -0.088, 0.010), Vector3(0.009, 0.026, 0.012), fur, Vector3(0, 0, s * 24))
		box(Vector3(s * 0.010, -0.150, 0.008), Vector3(0.011, 0.012, 0.020), fur)
	rod(Vector3(0.008, -0.140, -0.012), Vector3(0.034, -0.176, -0.020), 0.0075, fur, 6)
	rod(Vector3(0.034, -0.176, -0.020), Vector3(0.050, -0.186, -0.022), 0.0065, "2a1a12", 6)
	_head(Vector3(0, -0.055, 0.004), fur, belly, "")
	add("Dangle", root_node, at)


## Schutzbrille am Gummiband
func _goggles(at: Vector3, frame: String, lens: String, band: String) -> void:
	for s: float in [-1.0, 1.0]:
		rod(Vector3.ZERO, Vector3(s * 0.050, -0.070, 0), 0.0045, band, 5)
		box(Vector3(s * 0.027, -0.086, 0), Vector3(0.054, 0.044, 0.026), frame, Vector3(0, s * 14, 0))
		box(Vector3(s * 0.027, -0.086, 0.0135), Vector3(0.042, 0.031, 0.003), lens, Vector3(0, s * 14, 0))
		box(Vector3(s * 0.036, -0.079, 0.016), Vector3(0.010, 0.008, 0.002), "ffffff", Vector3(0, s * 14, 0))
	add("Dangle", root_node, at)


## Kleines Stofftier, von vorn: Körper, Kopf, Schnauze, Ohren. stripe = heller Streifen (Dachs)
func _plush(at: Vector3, fur: String, belly: String, stripe := "") -> void:
	_string(0.045, "f2f2ec")
	_animal(Vector3(0, -0.112, 0), fur, belly, stripe)
	add("Dangle", root_node, at)


func _animal(at: Vector3, fur: String, belly: String, stripe: String) -> void:
	box(at + Vector3(0, 0, 0), Vector3(0.040, 0.046, 0.030), fur)
	box(at + Vector3(0, -0.002, 0.0155), Vector3(0.022, 0.034, 0.002), belly)
	for s: float in [-1.0, 1.0]:
		box(at + Vector3(s * 0.026, 0.004, 0.004), Vector3(0.012, 0.030, 0.014), fur, Vector3(0, 0, s * 18))
		box(at + Vector3(s * 0.013, -0.030, 0.006), Vector3(0.014, 0.018, 0.020), fur)
	_head(at + Vector3(0, 0.040, 0.004), fur, belly, stripe)


func _head(at: Vector3, fur: String, belly: String, stripe: String) -> void:
	box(at, Vector3(0.042, 0.034, 0.034), belly if stripe != "" else fur)
	box(at + Vector3(0, -0.006, 0.022), Vector3(0.018, 0.014, 0.018), belly)
	box(at + Vector3(0, -0.002, 0.032), Vector3(0.008, 0.007, 0.004), "0d0c10")
	for s: float in [-1.0, 1.0]:
		if stripe != "":
			box(at + Vector3(s * 0.012, 0.002, 0.0175), Vector3(0.009, 0.034, 0.003), stripe)
			box(at + Vector3(s * 0.010, 0.0175, 0), Vector3(0.012, 0.003, 0.034), stripe)
		box(at + Vector3(s * 0.012, 0.004, 0.0195), Vector3(0.006, 0.006, 0.002), "f7f7f2")
		box(at + Vector3(s * 0.012, 0.004, 0.0208), Vector3(0.003, 0.004, 0.001), "0d0c10")
		box(at + Vector3(s * 0.017, 0.020, -0.002), Vector3(0.012, 0.012, 0.008), fur if stripe == "" else stripe)


## Wackelfigur auf dem Brett: Körper steht fest, der Kopf (Knoten Nod) wackelt. at = Standfläche
func _bobble(at: Vector3, fur: String, belly: String, stripe := "", turn := 0.0, size := 1.0) -> void:
	place = Transform3D(Basis(Vector3.UP, deg_to_rad(turn)).scaled(Vector3.ONE * size), at)
	box(Vector3(0, 0.020, 0), Vector3(0.044, 0.040, 0.050), fur)
	box(Vector3(0, 0.020, 0.0255), Vector3(0.024, 0.030, 0.002), belly)
	for s: float in [-1.0, 1.0]:
		box(Vector3(s * 0.015, 0.006, 0.030), Vector3(0.016, 0.012, 0.022), fur)
	var rest := [vs, ns, cs]   # der Kopf wird ein eigenes Teil, der Raum geht danach weiter
	vs = PackedVector3Array()
	ns = PackedVector3Array()
	cs = PackedColorArray()
	place = Transform3D(Basis(Vector3.UP, deg_to_rad(turn)).scaled(Vector3.ONE * size), Vector3.ZERO)
	_head(Vector3(0, 0.022, 0.012), fur, belly, stripe)
	place = Transform3D.IDENTITY
	add("Nod", root_node, at + Vector3(0, 0.040 * size, 0))
	vs = rest[0]
	ns = rest[1]
	cs = rest[2]


## Fläche, auf die cockpit.gd zeichnet
func screen(part: String, at: Vector3, size: Vector2, rot := Vector3.ZERO) -> void:
	var q := QuadMesh.new()
	q.size = size
	var mi := MeshInstance3D.new()
	mi.name = part
	mi.mesh = q
	mi.position = at
	mi.rotation_degrees = rot
	root_node.add_child(mi)


## Dasselbe an einer Stelle auf dem Armaturenbrett, lift = Abstand von der Fläche
func screen_on(part: String, t: Transform3D, size: Vector2, lift := 0.003) -> void:
	if marks.is_empty() or marks[-1][0] != part:   # Uhren haben sich schon mit Ring eingetragen
		var keep := place
		place = t.translated_local(Vector3(0, 0, lift))
		_mark(part, size, 0.0)
		place = keep
	screen(part, Vector3.ZERO, size)
	(root_node.get_node(part) as Node3D).transform = t.translated_local(Vector3(0, 0, lift))


# --- Prüfung ---------------------------------------------------------------------

## Trägt ein Gerät an place ein: Umriss, wie der Fahrer ihn sieht (Blick geradeaus, z = -1)
func _mark(part: String, size: Vector2, high: float, round_shape := false) -> void:
	var pts := PackedVector2Array()
	for z: float in [0.0, high]:
		for i in (20 if round_shape else 4):
			var v := Vector2.from_angle(TAU * i / 20.0) if round_shape else [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)][i] as Vector2
			var p := place * Vector3(v.x * size.x * 0.5, v.y * size.y * 0.5, z)
			pts.append(Vector2(p.x, p.y) / -p.z)
	var hull := Geometry2D.convex_hull(pts)
	hull.remove_at(hull.size() - 1)
	marks.append([part, hull])


## Was stört: Geräte, die sich halb überdecken (ganz ineinander ist gewollt), unter der Kante des Kamms verschwinden
## oder unten aus dem Bild ragen. Ein Pixel Luft (0.0033) muss überall bleiben
func flaws() -> Array[String]:
	var out: Array[String] = []
	for i in marks.size():
		var a: PackedVector2Array = marks[i][1]
		for k in i:
			var b: PackedVector2Array = marks[k][1]
			var both := 0.0
			var wide := Geometry2D.offset_polygon(a, 0.0033)[0]
			for q in Geometry2D.intersect_polygons(wide, b):
				both += _area(q)
			var part := both / minf(_area(wide), _area(b))
			if part > 0.002 and part < 0.97:
				out.append("%s auf %s %.0f%%" % [marks[i][0], marks[k][0], part * 100])
		var low := 0.0
		var hidden := 0.0
		for q in a:
			var v := Vector3(q.x, q.y, -1).rotated(Vector3.RIGHT, deg_to_rad(2.6))   # der Kopf ist leicht geneigt
			low = maxf(low, v.y / v.z / tan(deg_to_rad(31.0)))
			hidden = maxf(hidden, q.y - _lip(q.x))
		if low > 1.0:
			out.append("%s ragt unten aus dem Bild %.0f%%" % [marks[i][0], low * 100])
		if hidden > 0.002 and not marks[i][0] in _above:
			out.append("%s steckt unter der Kante %.0f mm" % [marks[i][0], hidden * 560])
	return out


static func _area(p: PackedVector2Array) -> float:
	var sum := 0.0
	for i in p.size():
		sum += p[i].cross(p[(i + 1) % p.size()])
	return absf(sum) * 0.5


## Höhe der Kammkante im Bild an der Stelle x
func _lip(x: float) -> float:
	if _rows.is_empty():
		return INF
	if _edge.is_empty():
		var s := 0.0
		while s < _rows_at[-1]:
			var c := _cut(s)
			if c[6].z < -0.1:
				_edge.append(Vector2(c[6].x, minf(c[6].y / -c[6].z, c[7].y / -c[7].z) * -c[6].z) / -c[6].z)
			s += 0.01
	var best := _edge[0]
	for q in _edge:
		if absf(q.x - x) < absf(best.x - x):
			best = q
	return best.y


# --- Netze -----------------------------------------------------------------------

## Ebene Fläche (konvex), Vorderseite zeigt nach out
func face(p: Array, out: Vector3, color: Color) -> void:
	for i in range(1, p.size() - 1):
		var n: Vector3 = (p[i] - p[0]).cross(p[i + 1] - p[0])
		if n.length_squared() < 1e-16:
			continue
		var idx := [0, i + 1, i] if n.dot(out) > 0.0 else [0, i, i + 1]
		n = n if n.dot(out) > 0.0 else -n
		for k: int in idx:
			vs.append(place * p[k])
			ns.append((place.basis * n).normalized())
			cs.append(color)


func box(at: Vector3, size: Vector3, color: String, rot := Vector3.ZERO, t := Transform3D.IDENTITY) -> void:
	_block(t * Transform3D(Basis.from_euler(rot * PI / 180.0), at), size, color)


func _block(t: Transform3D, size: Vector3, color: String) -> void:
	var h := size * 0.5
	for axis in 3:
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = s
			var a := (axis + 1) % 3
			var b := (axis + 2) % 3
			var q := []
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var v := n
				v[a] = c.x
				v[b] = c.y
				q.append(t * (v * h))
			face(q, t.basis * n, Color(color))


## Balken von a nach b mit rechteckigem Querschnitt
func beam(a: Vector3, b: Vector3, size: Vector2, color: String) -> void:
	_block(Transform3D(_along(b - a), (a + b) * 0.5), Vector3(size.x, a.distance_to(b), size.y), color)


static func _along(d: Vector3) -> Basis:
	var y := d.normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y).normalized())


func rod(a: Vector3, b: Vector3, r: float, color: String, seg := 6) -> void:
	var u := _along(b - a)
	var ends := [[], []]
	for i in seg:
		var d := u.x * cos(TAU * i / seg) + u.z * sin(TAU * i / seg)
		var e := u.x * cos(TAU * (i + 1) / seg) + u.z * sin(TAU * (i + 1) / seg)
		face([a + d * r, a + e * r, b + e * r, b + d * r], d + e, Color(color))
		ends[0].append(a + d * r)
		ends[1].append(b + d * r)
	face(ends[0], a - b, Color(color))
	face(ends[1], b - a, Color(color))


func cylinder(at: Vector3, r: float, h: float, color: String, rot := Vector3.ZERO, seg := 12) -> void:
	var up := Basis.from_euler(rot * PI / 180.0).y * h * 0.5
	rod(at - up, at + up, r, color, seg)


## Körper aus einem Querschnitt (y, z), von x0 bis x1
func profile(pts: Array, x0: float, x1: float, color: String) -> void:
	var poly := PackedVector2Array(pts)
	var c := Color(color)
	for i in pts.size():
		var p: Vector2 = pts[i]
		var q: Vector2 = pts[(i + 1) % pts.size()]
		var out := Vector2(q.y - p.y, p.x - q.x)
		if Geometry2D.is_point_in_polygon((p + q) * 0.5 + out.normalized() * 0.0005, poly):
			out = -out
		face([Vector3(x0, p.x, p.y), Vector3(x1, p.x, p.y), Vector3(x1, q.x, q.y), Vector3(x0, q.x, q.y)], Vector3(0, out.x, out.y), c)
	var tris := Geometry2D.triangulate_polygon(poly)
	for x: float in [x0, x1]:
		for t in range(0, tris.size(), 3):
			var f := []
			for k in 3:
				f.append(Vector3(x, poly[tris[t + k]].x, poly[tris[t + k]].y))
			face(f, Vector3(x - (x0 + x1) * 0.5, 0, 0), c)


## Ring in der XY-Ebene, auch nur ein Stück davon
func ring(radius: float, r: float, color: String, seg := 28, a0 := 0.0, a1 := TAU) -> void:
	const SIDES := 6
	for i in seg:
		var mid := lerpf(a0, a1, (i + 0.5) / seg)
		for k in SIDES:
			var q := []
			for e: Array in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var a := lerpf(a0, a1, float(e[0]) / seg)
				var b := TAU * float(e[1]) / SIDES
				q.append(Vector3(cos(a), sin(a), 0) * (radius + r * cos(b)) + Vector3(0, 0, r * sin(b)))
			face(q, (q[0] + q[1] + q[2] + q[3]) * 0.25 - Vector3(cos(mid), sin(mid), 0) * radius, Color(color))


## Schließt das aktuelle Teil ab
func add(part: String, parent: Node3D = null, at := Vector3.ZERO) -> void:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_COLOR] = cs
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	vs = PackedVector3Array()
	ns = PackedVector3Array()
	cs = PackedColorArray()
	var mi := MeshInstance3D.new()
	mi.name = part
	mi.mesh = m
	mi.position = at
	(parent if parent else root_node).add_child(mi)


func _own(n: Node) -> void:
	for c in n.get_children():
		c.owner = root_node
		_own(c)

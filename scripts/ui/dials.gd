extends RefCounted
## Zeichnet Drehzahlmesser und Ladedruckuhr in allen Varianten aus der Garage. "schwarz" ist der
## Serientacho und sieht überall gleich aus. Muster werden einmal als Bild gerechnet.

const PixelCanvas := preload("res://scripts/ui/pixel_canvas.gd")
const START := deg_to_rad(135.0)
const SWEEP := deg_to_rad(270.0)
const R := 50.0
const WHITE := Color("eceef0")

## face Grund, rim Rand, mark Striche, num Zahlen, needle Zeiger, gear Gang, kmh Tempo, hub Nabe,
## fine = feine Teilung, outline = Zahlen mit Rand
const STYLES := {
	"schwarz": {"face": "17161c", "rim": "9a937f", "mark": "f3e9cf", "num": "f3e9cf", "needle": "ffc81e", "gear": "ffc81e", "kmh": "f3e9cf", "hub": "0d0c10"},
	"flammen": {"face": "100e12", "rim": "8a8f9a", "mark": "eceef0", "num": "ffffff", "needle": "ffffff", "gear": "ffc81e", "kmh": "eceef0", "hub": "0d0c10", "fine": true, "outline": true},
	"carbon": {"face": "1b1c20", "rim": "c8cdd6", "mark": "eceef0", "num": "eceef0", "needle": "e8291c", "gear": "eceef0", "kmh": "eceef0", "hub": "0d0c10", "fine": true},
	"zielflagge": {"face": "17161c", "rim": "eceef0", "mark": "ffc81e", "num": "ffc81e", "needle": "e8291c", "gear": "ffc81e", "kmh": "eceef0", "hub": "0d0c10", "fine": true, "outline": true},
	"rennuhr": {"face": "0e1014", "rim": "d5d9e0", "mark": "eceef0", "num": "eceef0", "needle": "eceef0", "gear": "ffc81e", "kmh": "eceef0", "hub": "0d0c10"},
	"digital": {"face": "0a0f0c", "rim": "3a3d46", "mark": "38e05a", "num": "38e05a", "needle": "38e05a", "gear": "38e05a", "kmh": "38e05a", "hub": "0a0f0c"},
	"neon": {"face": "150c26", "rim": "5a2a8a", "mark": "35e6ff", "num": "35e6ff", "needle": "ff3fb4", "gear": "ff3fb4", "kmh": "35e6ff", "hub": "150c26"},
	"werksteam": {"face": "eceef0", "rim": "0d0c10", "mark": "0d0c10", "num": "0d0c10", "needle": "e8291c", "gear": "ffc81e", "kmh": "eceef0", "hub": "0d0c10", "fine": true},
	"schrauber": {"face": "8b9099", "rim": "55585f", "mark": "0d0c10", "num": "0d0c10", "needle": "ff6a00", "gear": "ff6a00", "kmh": "eceef0", "hub": "24262c"},
}

static var _patterns := {}


static func _dir(f: float) -> Vector2:
	return Vector2.from_angle(START + SWEEP * f)


static func _ticks(p: PixelCanvas, c: Vector2, n: int, from: float, to: float, w: float, col: Color, red := 2.0) -> void:
	for i in n + 1:
		var d := _dir(float(i) / n)
		p.line(c + d * from, c + d * to, w, p.RED if float(i) / n > red else col)


static func _face(p: PixelCanvas, c: Vector2, r: float, kind: String) -> Dictionary:
	var s: Dictionary = STYLES.get(kind, STYLES["schwarz"])
	p.g.draw_circle(c, r + 3.0, p.INK)
	p.g.draw_circle(c, r + 1.0, Color(s.rim))
	p.g.draw_circle(c, r, Color(s.face))
	var tex := _pattern(kind, int(r))
	if tex:
		p.g.draw_texture(tex, c - Vector2(r, r))
	return s


## f = Zeiger 0..1, red = Beginn des roten Felds 0..1
static func rpm(p: PixelCanvas, c: Vector2, kind: String, f: float, red: float, gear: String, kmh: int, flash := false) -> void:
	var s := _face(p, c, R, kind)
	var mark := Color(s.mark)
	match kind:
		"digital":
			for k in 40:
				var at := (k + 0.5) / 40.0
				var col := p.RED if at >= red else (p.YELLOW if at >= red - 0.17 else mark)
				var d := _dir(at)
				p.line(c + d * 38.0, c + d * 48.0, 3.0, col if at <= f else col.darkened(0.78))
		"rennuhr":
			p.g.draw_circle(c, 47.0, Color("8a909c"))
			p.g.draw_circle(c, 46.0, Color(s.face))
			for z: Array in [[red - 0.32, red - 0.08, Color("2f9a4a")], [red - 0.08, red, p.YELLOW], [red, 1.0, p.RED]]:
				p.g.draw_arc(c, 43.0, START + SWEEP * z[0], START + SWEEP * z[1], 24, z[2], 5.0)
			_ticks(p, c, 80, 43.0, 46.0, 1.0, mark)
			_ticks(p, c, 16, 39.0, 46.0, 1.0, mark)
		"neon":
			p.g.draw_arc(c, 47.0, START, START + SWEEP, 48, Color(mark, 0.3), 6.0)
			p.g.draw_arc(c, 47.0, START, START + SWEEP * red, 48, mark, 1.0)
			p.g.draw_arc(c, 47.0, START + SWEEP * red, START + SWEEP, 24, p.RED, 2.0)
			_ticks(p, c, 16, 41.0, 47.0, 1.0, mark, red)
		_:
			p.g.draw_arc(c, R - 3.5, START + SWEEP * red, START + SWEEP, 24, p.RED, 5.0)
			if s.get("fine", false):
				_ticks(p, c, 40, 45.0, 49.0, 1.0, mark)
			_ticks(p, c, 8, 43.0, 49.0, 2.0, mark)
	# Zahlen
	var big := kind == "rennuhr"
	for i in range(0, 9, 2 if big or kind == "digital" else 1):
		var large := big and i > 0 and i < 8   # 0 und 8 liegen neben dem Tempo, da ist nur Platz für kleine
		var q := c + _dir(i / 8.0) * (30.0 if large else (31.0 if kind == "digital" else 36.0))
		var at := Vector2i(roundi(q.x) + 1, roundi(q.y) - (6 if large else 3))
		if kind == "werksteam":   # weißer Punkt, damit die Streifen nicht stören
			p.g.draw_circle(q, 6.0, Color(s.face))
		p.text(str(i), at.x, at.y, 2 if large else 1, p.RED if i / 8.0 >= red else Color(s.num), s.get("outline", false), 1)
	# Zeiger
	var v := _dir(clampf(f, 0.0, 1.02))
	var needle := Color(s.needle)
	match kind:
		"digital": pass
		"neon":
			p.line(c + v * 18.0, c + v * 46.0, 7.0, Color(needle, 0.35))
			p.line(c + v * 18.0, c + v * 46.0, 2.0, needle)
		"rennuhr": pass
		"flammen", "werksteam":
			p.line(c + v * 18.0, c + v * 47.0, 5.0, p.INK)
			p.line(c + v * 18.0, c + v * 46.0, 3.0 if kind == "flammen" else 2.0, needle)
		_: p.line(c + v * 18.0, c + v * 47.0, 3.0, needle)
	# Mitte mit Gang, darunter das Tempo; kurz vor dem Begrenzer blitzt die Mitte rot
	var x := int(c.x)
	var y := int(c.y)
	if big:
		p.box(x - 18, y + 19, 38, 19, p.INK)
		p.text(str(kmh), x + 1, y + 22, 2, Color(s.kmh), false, 1)
		p.line(c - v * 14.0, c + v * 45.0, 2.0, needle)
		p.g.draw_circle(c, 11.0, p.RED if flash else Color("d5d9e0"))
		p.g.draw_circle(c, 9.0, p.INK)
		p.text(gear, x + 1, y - 6, 2, Color(s.gear), false, 1)
		return
	p.g.draw_circle(c, 20.0, p.RED if flash else Color(s.hub))
	p.text(gear, x + 1, y - 13, 3, Color(s.kmh) if flash else Color(s.gear), false, 1)
	p.box(x - 18, y + 17, 38, 21, Color(s.hub))
	p.text(str(kmh), x + 1, y + 21, 2, Color(s.kmh), false, 1)
	if kind != "flammen" and kind != "zielflagge":
		var unit := Color(s.kmh).lerp(Color(s.face), 0.45)
		if kind == "schwarz":
			unit = p.DIM
		elif kind in ["werksteam", "schrauber"]:
			unit = p.INK
		p.text("KM/H", x + 1, y + 40, 1, unit, false, 1)


## Kleine Uhr für den Ladedruck, 24 Bildpunkte Radius
static func boost(p: PixelCanvas, c: Vector2, kind: String, f: float, red: float) -> void:
	var s := _face(p, c, 24.0, kind)
	var v := _dir(f)
	if kind == "digital":
		for k in 16:
			var at := (k + 0.5) / 16.0
			var d := _dir(at)
			var col := p.RED if at >= red else p.BLUE
			p.line(c + d * 15.0, c + d * 22.0, 3.0, col if at <= f else col.darkened(0.78))
	else:
		p.g.draw_arc(c, 21.5, START + SWEEP * red, START + SWEEP, 24, p.RED, 3.0)
		_ticks(p, c, 4, 19.0, 23.0, 1.0, Color(s.mark))
	p.text("BAR", int(c.x) + 1, int(c.y) + 11, 1, p.DIM if kind == "schwarz" else Color(s.num), s.get("outline", false), 1)
	if kind == "digital":
		p.text("%d.%d" % [int(f * 2.0), int(f * 20.0) % 10], int(c.x) + 1, int(c.y) - 3, 1, p.BLUE, false, 1)
		return
	if kind in ["werksteam", "schrauber", "flammen"]:   # heller Grund: Zeiger mit Rand
		p.line(c - v * 5.0, c + v * 21.0, 4.0, p.INK)
	p.line(c - v * 5.0, c + v * 20.0, 2.0, p.BLUE)
	p.g.draw_circle(c, 3.0, p.CREAM if kind == "schwarz" else WHITE)


# --- Muster ----------------------------------------------------------------------

static func _pattern(kind: String, r: int) -> ImageTexture:
	if not kind in ["flammen", "carbon", "zielflagge", "neon", "werksteam", "schrauber"]:
		return null
	var key := "%s%d" % [kind, r]
	if not _patterns.has(key):
		var im := Image.create_empty(r * 2, r * 2, false, Image.FORMAT_RGBA8)
		var flames := _flames() if kind == "flammen" else []
		for py in r * 2:
			for px in r * 2:
				var q := Vector2(px + 0.5 - r, py + 0.5 - r)
				if q.length() < r - 0.5:
					im.set_pixel(px, py, _pixel(kind, q * (50.0 / r) if kind in ["flammen", "werksteam"] else q, flames))
		_patterns[key] = ImageTexture.create_from_image(im)
	return _patterns[key]


static func _pixel(kind: String, q: Vector2, flames: Array) -> Color:
	const NONE := Color(0, 0, 0, 0)
	var x := floori(q.x)
	var y := floori(q.y)
	match kind:
		"flammen":
			for f: Array in flames:
				# Spitzen der inneren Farben, die nur als Punkt hinter der Nabe hervorschauen, weglassen
				var stray: bool = f[2] and q.x > 0.0 and q.x < 26.0 and q.y < 6.0
				if not stray and Geometry2D.is_point_in_polygon(q, f[0]):
					return f[1]
		"carbon":
			if posmod(x + floori(y / 4.0) * 4, 8) < 4:
				return Color("34363d") if posmod(y, 4) < 2 else Color("2a2c32")
			return Color("202126") if posmod(x, 4) < 2 else NONE
		"zielflagge":
			if y > 8 - x * 0.25 and (floori((x + y * 0.35) / 9.0) + floori((y - x * 0.2) / 9.0)) % 2 != 0:
				return Color("e8eaee")
		"neon":
			if y > 6 and (posmod(int((y - 6) * (y - 6) / 14.0), 10) < 1 or fmod(absf(x) / (1.0 + (y - 6) * 0.06), 9.0) < 0.8):
				return Color("2a1450")
		"werksteam":
			var k := q.x + q.y * 0.6
			if k > -30.0 and k < 2.0:
				return Color("e8291c") if k < -18.0 else (Color("ffc81e") if k < -8.0 else Color("1747b8"))
		"schrauber":
			var n := sin(y * 2.3) * 3.0 + sin(y * 7.1)
			for l: Array in [[-24, -30, 14, 5], [8, 27, 13, 4], [-38, 6, 12, -4], [22, -12, 12, 6], [-14, 34, 10, -3]]:   # Kratzer
				var t: float = (q.x - l[0]) / float(l[2])
				if t > 0.0 and t < 1.0 and absf(q.y - l[1] - t * l[3]) < 0.6:
					return Color("c8ccd4")
			return Color("989da6") if n > 2.0 else (Color("7f848d") if n < -2.4 else NONE)
	return NONE


## Eine große, spitze Flamme wie auf Aufklebern der 90er: Hauptzunge links um die Nabe herum bis ganz
## nach oben, kleinere Zungen daneben. Die inneren Farben sind dieselbe Form, zum Fuß hin geschrumpft.
static func _flames() -> Array:
	# Startpunkt, dann je Bogen zwei Griffe und das Ende
	var way := [
		[Vector2(-52, -2), Vector2(-49, -10), Vector2(-46, -18), Vector2(-47, -30)],
		[Vector2(-47, -30), Vector2(-41, -22), Vector2(-39, -14), Vector2(-37, -6)],
		[Vector2(-37, -6), Vector2(-36, -26), Vector2(-18, -36), Vector2(24, -47)],
		[Vector2(24, -47), Vector2(4, -36), Vector2(-14, -24), Vector2(-6, -8)],
		[Vector2(-6, -8), Vector2(0, 8), Vector2(16, 14), Vector2(22, 2)],
		[Vector2(22, 2), Vector2(25, -8), Vector2(32, -18), Vector2(46, -28)],
		[Vector2(46, -28), Vector2(39, -12), Vector2(36, 2), Vector2(40, 8)],
		[Vector2(40, 8), Vector2(44, 6), Vector2(48, 0), Vector2(52, -8)],
	]
	var shape := PackedVector2Array([Vector2(-52, 52)])
	for w: Array in way:
		for i in 13:
			shape.append((w[0] as Vector2).bezier_interpolate(w[1], w[2], w[3], i / 12.0))
	shape.append(Vector2(52, 52))
	var out := []
	for layer: Array in [[0.50, Color("fff0a0")], [0.68, Color("ffc21a")], [0.85, Color("ff7a14")], [1.0, Color("d8261a")]]:
		var inner := PackedVector2Array()
		for v in shape:
			inner.append(Vector2(v.x * lerpf(1.0, layer[0], 0.35), 52.0 + (v.y - 52.0) * float(layer[0])))
		out.append([inner, layer[1], layer[0] < 0.7])
	return out

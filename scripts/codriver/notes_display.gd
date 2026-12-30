extends Control
## Beifahrer-Symbole ohne Schild: Pfeil und grosse Zahl schweben oben mittig mit
## dunklem Rand, darunter ein Balken, der bis zum Kurveneingang ablaeuft, rechts
## daneben klein die uebernaechste Note. Die Farbe zeigt, wie eng die Kurve ist
## (Gruen = schnell ... Rot = eng). Gefahren-Noten (Haarnadel, Abzweig, Achtung,
## zieht zu, Staerke 1) sind immer rot, die naechste davon pulsiert.
## Gezeichnet im 480x270-Raster (pixel_canvas.gd). Die Symbole tragen die
## eigentliche Information. Beim Start einer Ansage blitzen sie weiss.

const PixelCanvas := preload("res://scripts/ui/pixel_canvas.gd")

const FLASH_TIME := 0.35
## Ab dieser Entfernung (m) beginnt der Balken abzulaufen.
const BAR_DIST := 150.0
const MAIN_CENTER := Vector2i(240, 30)
const NEXT_CENTER := Vector2i(334, 26)
const BAR_RECT := Rect2i(190, 57, 100, 8)
## Farbe je Staerke (Index 0 = Haarnadel, 6 = fast gerade).
const SEV_COLORS := [Color("ff3324"), Color("ff3324"), Color("ff7a1a"), Color("ffb01e"),
	Color("ffe14a"), Color("a6e84a"), Color("5fdc5a")]
const OUTLINE_R := 2           # Breite des dunklen Rands in Pixeln


## Abbiegewinkel und Radius (in Zellen) der Pfeilform je Stärke (Index 0 = Haarnadel).
const ARROW_ANGLE := [180.0, 125.0, 100.0, 80.0, 60.0, 42.0, 25.0]
const ARROW_RADIUS := [3.4, 3.0, 3.6, 4.4, 5.6, 7.5, 10.0]

const ICONS := {
	"kuppe": ["  ###  ", " #   # ", "#     #", "#######"],
	"sprung": ["   #   ", "  ###  ", "   #   ", " ##### ", "#######"],
	"zieht_zu": ["##   ##", " ## ## ", "  ###  "],
	"oeffnet": ["  ###  ", " ## ## ", "##   ##"],
	"lang": ["#     #", "#######", "#     #"],
	"achtung": [" ## ", " ## ", " ## ", "    ", " ## "],
	"abzweig": ["#######", "   #   ", "   #   ", "   #   "],
}

var _codriver: Node
var _mode_text := ""
var _mode_time := 0.0
var _shape_cache := {}
var _symbol_cache := {}
var _flash_index := -99
var _flash_t := 0.0
var _time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_codriver = get_parent().get_parent()
	var canvas := PixelCanvas.new()
	canvas.name = "Pixels"
	canvas.painter = _paint
	add_child(canvas)


func show_mode(text: String) -> void:
	_mode_text = text.to_upper()
	_mode_time = 1.6


## Aufblitzen synchron zum Brabbel-Start (index -1 = Ziel).
func flash(index: int) -> void:
	_flash_index = index
	_flash_t = FLASH_TIME


func _process(delta: float) -> void:
	_time += delta
	_mode_time = maxf(0.0, _mode_time - delta)
	_flash_t = maxf(0.0, _flash_t - delta)


func _paint(p: PixelCanvas) -> void:
	if _codriver == null or not _codriver.has_method("upcoming"):
		return
	if _codriver.call("symbols_on"):
		var up: Array = _codriver.call("upcoming", 2)
		if up.size() > 0:
			_paint_note(p, up[0], MAIN_CENTER, true)
			_paint_bar(p, float(up[0].dist), _note_color(up[0].note))
		if up.size() > 1:
			_paint_note(p, up[1], NEXT_CENTER, false)
	if _mode_time > 0.0:
		p.text(_mode_text, 240, 76, 1, p.YELLOW, true, 1)


static func is_danger(nt: Dictionary) -> bool:
	var mods: Array = nt.get("mods", [])
	return String(nt.get("kind", "")) == "corner" and (int(nt.get("sev", 9)) <= 1
		or mods.has("abzweig") or mods.has("achtung") or mods.has("zieht_zu"))


static func _note_color(nt: Dictionary) -> Color:
	if String(nt.kind) != "corner":
		return PixelCanvas.WHITE
	return SEV_COLORS[1] if is_danger(nt) else SEV_COLORS[clampi(int(nt.sev), 0, 6)]


func _paint_bar(p: PixelCanvas, dist: float, color: Color) -> void:
	var r := BAR_RECT
	p.box(r.position.x, r.position.y, r.size.x, r.size.y, p.INK)
	p.box(r.position.x + 2, r.position.y + 2, r.size.x - 4, r.size.y - 4, Color("3a3830"))
	p.box(r.position.x + 2, r.position.y + 2, (r.size.x - 4) * clampf(dist / BAR_DIST, 0.0, 1.0), r.size.y - 4, color)


func _paint_note(p: PixelCanvas, entry: Dictionary, center: Vector2i, big: bool) -> void:
	var nt: Dictionary = entry.note
	var kind := String(nt.kind)
	var color := _note_color(nt)
	if big and is_danger(nt):
		color = color.lerp(Color("ff7a5c"), 0.3 + 0.3 * sin(_time * 9.0))
	if big and int(entry.index) == _flash_index and _flash_t > 0.0:
		color = color.lerp(Color.WHITE, _flash_t / FLASH_TIME)
	var ds := 5 if big else 3
	match kind:
		"corner":
			var fit := Vector2i(40, 40) if big else Vector2i(26, 26)
			var icon := ""      # Zusaetze, nur neben dem grossen Symbol lesbar
			if big:
				for m: String in ["achtung", "abzweig", "zieht_zu", "lang", "oeffnet", "kuppe", "sprung"]:
					if nt.mods.has(m):
						icon += ("" if icon == "" else ",") + m
			var left := center.x - (fit.x + 4 + ds * 5 + (22 if icon != "" else 0)) / 2
			var akey := "a%d_%d_%d" % [int(nt.sev), int(nt.dir), fit.x]
			_symbol(p, akey, _arrow_cells(int(nt.sev), int(nt.dir), fit), Vector2i(left + fit.x / 2, center.y), 1, color)
			var digit := "H" if int(nt.sev) == 0 else str(nt.sev)
			_symbol(p, "d" + digit, glyph_cells(digit), Vector2i(left + fit.x + 4 + ds * 5 / 2, center.y), ds, color)
			if icon != "":
				var names := icon.split(",")
				var total := -4
				for m in names:
					total += ICONS[m].size() * 2 + 4
				var y := center.y - total / 2
				for m in names:
					var h: int = ICONS[m].size() * 2
					_symbol(p, m, _icon_cells(m), Vector2i(left + fit.x + ds * 5 + 19, y + h / 2), 2, SEV_COLORS[1] if m == "achtung" else p.WHITE)
					y += h + 4
		"crest":
			var m := "sprung" if nt.mods.has("sprung") else "kuppe"
			_symbol(p, m, _icon_cells(m), center, 6 if big else 3, color)
		"finish":
			_symbol(p, "flag", flag_cells(), center - Vector2i(24 if big else 14, 0), 2 if big else 1, color)
			p.text("ZIEL", center.x - (6 if big else 4), center.y - (7 if big else 3), 2 if big else 1, color, true)


# --- Pixelformen -------------------------------------------------------

## Pfeil als Pixelmenge im Raster, eingepasst in fit: Schaft und Bogen je Staerke,
## dazu eine saubere dreieckige Spitze. Ergebnis wird gecacht.
func _arrow_cells(sev: int, dir: int, fit: Vector2i) -> Array[Vector2i]:
	var key := "%d_%d_%d" % [sev, dir, fit.x]
	if _shape_cache.has(key):
		return _shape_cache[key]
	const HALF := 1.0        # halbe Strichbreite
	const HEAD_W := 2.7      # halbe Breite der Spitze
	const HEAD_L := 3.6
	sev = clampi(sev, 0, 6)
	var turn := deg_to_rad(float(ARROW_ANGLE[sev])) * float(dir)   # + = rechts
	var arc := absf(turn) * float(ARROW_RADIUS[sev])
	var stem := 5.0 if sev == 0 else 4.0
	var pos := Vector2.ZERO
	var h := Vector2.UP
	var path := PackedVector2Array([pos])
	pos += h * stem
	path.append(pos)
	for i in 24:
		h = h.rotated(turn / 24.0)
		pos += h * arc / 24.0
		path.append(pos)
	pos += h * (1.5 if sev == 0 else 0.6)
	path.append(pos)
	var side := h.orthogonal() * HEAD_W
	var head := PackedVector2Array([pos + side, pos - side, pos + h * HEAD_L])
	var bounds := Rect2(path[0], Vector2.ZERO)
	for q in path:
		bounds = bounds.expand(q - Vector2(HALF, HALF)).expand(q + Vector2(HALF, 0.0))
	for q in head:
		bounds = bounds.expand(q)
	var k := minf(fit.x / bounds.size.x, fit.y / bounds.size.y)
	var arr: Array[Vector2i] = []
	for y in ceili(bounds.size.y * k):
		for x in ceili(bounds.size.x * k):
			var q := bounds.position + Vector2(x + 0.5, y + 0.5) / k
			var hit := Geometry2D.is_point_in_polygon(q, head)
			if not hit and q.y <= 0.0:
				for i in path.size() - 1:
					if q.distance_to(Geometry2D.get_closest_point_to_segment(q, path[i], path[i + 1])) <= HALF:
						hit = true
						break
			if hit:
				arr.append(Vector2i(x, y))
	_shape_cache[key] = arr
	return arr


func _icon_cells(name: String) -> Array[Vector2i]:
	var arr: Array[Vector2i] = []
	var rows: Array = ICONS.get(name, [])
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] == "#":
				arr.append(Vector2i(x, y))
	return arr


static func flag_cells() -> Array[Vector2i]:
	var arr: Array[Vector2i] = []
	for y in 14:
		arr.append(Vector2i(0, y))
	for y in 6:
		for x in range(1, 9):
			if (x / 2 + y / 2) % 2 == 0:
				arr.append(Vector2i(x, y))
	return arr


static func glyph_cells(ch: String) -> Array[Vector2i]:
	var arr: Array[Vector2i] = []
	var rows: PackedStringArray = String(PixelCanvas.FONT[ch]).split(" ")
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == "1":
				arr.append(Vector2i(x, y))
	return arr


## Symbol mittig auf center zeichnen: dunkler Rand mit Schatten, dann die Form.
## Beides wird einmal als Textur gebaut und gecacht (key + Groesse).
func _symbol(p: PixelCanvas, key: String, cells: Array[Vector2i], center: Vector2i, s: int, color: Color) -> void:
	var id := "%s@%d" % [key, s]
	if not _symbol_cache.has(id):
		_symbol_cache[id] = build_symbol(cells, s)
	var tex: Array = _symbol_cache[id]
	var pos := Vector2(center - Vector2i(tex[0].get_size()) / 2)
	p.g.draw_texture(tex[0], pos)
	p.g.draw_texture(tex[1], pos, color)


static func build_symbol(cells: Array[Vector2i], s: int) -> Array:
	var mn := cells[0]
	var mx := cells[0]
	for c in cells:
		mn = mn.min(c)
		mx = mx.max(c)
	var pad := OUTLINE_R + 1
	var size := (mx - mn + Vector2i.ONE) * s + Vector2i(pad, pad) * 2
	var fill := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	var rim := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for c in cells:
		var o := (c - mn) * s + Vector2i(pad, pad)
		fill.fill_rect(Rect2i(o, Vector2i(s, s)), Color.WHITE)
		# Rand mit abgeschnittenen Ecken, dazu 1 px Schatten nach unten rechts
		for shift in 2:
			var q := o + Vector2i(shift, shift)
			rim.fill_rect(Rect2i(q - Vector2i(OUTLINE_R, 1), Vector2i(s + OUTLINE_R * 2, s + 2)), PixelCanvas.INK)
			rim.fill_rect(Rect2i(q - Vector2i(1, OUTLINE_R), Vector2i(s + 2, s + OUTLINE_R * 2)), PixelCanvas.INK)
	return [ImageTexture.create_from_image(rim), ImageTexture.create_from_image(fill)]

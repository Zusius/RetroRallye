extends Control
## Pixel-Symbole der nächsten zwei Beifahrer-Noten (960x540-Canvas, oben mittig
## im Band y 100..185, unter der Etappenzeit). Alles per _draw, keine Assets.
## Die Symbole tragen die eigentliche Information (das Funk-Brabbeln ist ohne
## Worte): dunkle, fast deckende Tafel mit dicker Outline, große Ziffer,
## Pfeilform je Stärke, Haarnadel-Symbol, Zusatz-Icons und Distanz.
## Beim Start einer Ansage poppt die Tafel kurz auf und blitzt; Gefahren-Noten
## (Haarnadel, Abzweig, Achtung, zieht zu, Stärke 1) haben einen roten,
## pulsierenden Rahmen.

const COL_YELLOW := Color("ffd200")
const COL_ORANGE := Color("ff7a00")
const COL_RED := Color("ff2a2a")
const COL_WHITE := Color("ffffff")
const COL_DIM := Color("b4bad0")
const COL_INK := Color("05060c")
const COL_PANEL := Color(0.035, 0.04, 0.085, 0.93)

const BAND_TOP := 100.0
const BAND_H := 100.0
const FLASH_TIME := 0.35

## Abbiegewinkel und Radius (in Zellen) der Pfeilform je Stärke (Index 0 = Haarnadel).
const ARROW_ANGLE := [180.0, 125.0, 100.0, 80.0, 60.0, 42.0, 25.0]
const ARROW_RADIUS := [2.6, 3.0, 3.6, 4.4, 5.6, 7.5, 10.0]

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
var _font: Font
var _mode_text := ""
var _mode_time := 0.0
var _shape_cache := {}
var _flash_index := -99
var _flash_t := 0.0
var _time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_codriver = get_parent().get_parent()
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Consolas", "Lucida Console", "DejaVu Sans Mono", "Courier New", "monospace"])
	f.font_weight = 800
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.generate_mipmaps = false
	_font = f


func show_mode(text: String) -> void:
	_mode_text = text
	_mode_time = 1.6


## Aufpoppen/Aufblitzen synchron zum Brabbel-Start (index -1 = Ziel).
func flash(index: int) -> void:
	_flash_index = index
	_flash_t = FLASH_TIME


func _process(delta: float) -> void:
	_time += delta
	if _mode_time > 0.0:
		_mode_time -= delta
	if _flash_t > 0.0:
		_flash_t -= delta
	queue_redraw()


func _draw() -> void:
	if _codriver == null or not _codriver.has_method("upcoming"):
		return
	if _codriver.call("symbols_on"):
		var up: Array = _codriver.call("upcoming", 2)
		if up.size() > 0:
			_draw_note(up[0], Rect2(240.0, BAND_TOP, 340.0, BAND_H), 5.4, 1.0, 80, true)
		if up.size() > 1:
			_draw_note(up[1], Rect2(592.0, BAND_TOP + 12.0, 150.0, BAND_H - 24.0), 3.2, 0.8, 42, false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _mode_time > 0.0:
		var a := clampf(_mode_time / 0.4, 0.0, 1.0)
		_text_outlined(_mode_text, Vector2(480.0, BAND_TOP + BAND_H + 14.0), 16, Color(COL_YELLOW, a), true)


static func is_danger(nt: Dictionary) -> bool:
	var mods: Array = nt.get("mods", [])
	return String(nt.get("kind", "")) == "corner" and (int(nt.get("sev", 9)) <= 1
		or mods.has("abzweig") or mods.has("achtung") or mods.has("zieht_zu"))


func _draw_note(entry: Dictionary, box: Rect2, cell: float, alpha: float, digit_size: int, big: bool) -> void:
	var nt: Dictionary = entry.note
	var kind := String(nt.kind)
	var danger := is_danger(nt)
	# Aufpoppen: um die Tafelmitte skalieren
	var k := 0.0
	if big and int(entry.index) == _flash_index and _flash_t > 0.0:
		k = _flash_t / FLASH_TIME
	var sc := 1.0 + 0.14 * k * k
	var c := box.get_center()
	draw_set_transform(c, 0.0, Vector2(sc, sc))
	var pos := -box.size * 0.5
	var size := box.size
	# Tafel mit Schatten und dicker Outline
	draw_rect(Rect2(pos + Vector2(5, 5), size), Color(COL_INK, 0.75 * alpha))
	draw_rect(Rect2(pos - Vector2(3, 3), size + Vector2(6, 6)), Color(COL_INK, alpha))
	draw_rect(Rect2(pos, size), Color(COL_PANEL, COL_PANEL.a * alpha))
	var border := COL_ORANGE
	var bw := 4.0 if big else 2.0
	if danger:
		var pulse := 0.5 + 0.5 * sin(_time * 9.0)
		border = COL_RED.lerp(Color("ffb0a0"), pulse * 0.6)
		bw = lerpf(4.0, 6.0, pulse) if big else 3.0
	draw_rect(Rect2(pos + Vector2(bw, bw) * 0.5, size - Vector2(bw, bw)), Color(border, alpha), false, bw)

	var accent := COL_RED if int(nt.get("sev", -1)) == 0 else COL_YELLOW
	var arrow_box := Vector2(size.y - 8.0, size.y - 8.0)
	var arrow_center := pos + Vector2(8.0 + arrow_box.x * 0.5, size.y * 0.5)
	var text_x := pos.x + arrow_box.x + 18.0
	var digit := ""
	match kind:
		"corner":
			_draw_cells(_arrow_cells(int(nt.sev), int(nt.dir)), arrow_center, cell, Color(accent, alpha))
			digit = "H" if int(nt.sev) == 0 else str(nt.sev)
		"crest":
			_draw_cells(_icon_cells("sprung" if nt.mods.has("sprung") else "kuppe"), arrow_center, cell * 1.6, Color(accent, alpha))
		"finish":
			_draw_cells(_flag_cells(), arrow_center, cell, Color(COL_WHITE, alpha))
			digit = "ZIEL"
	var ds := digit_size if digit.length() == 1 else int(digit_size * 0.45)
	if digit != "":
		_text_outlined(digit, Vector2(text_x, pos.y + ds * 0.80 + 6.0), ds, Color(COL_WHITE, alpha), false, false, 10 if big else 6)
	# Zusätze
	var ix := text_x + (ds * 0.62 + 12.0 if digit.length() == 1 else 0.0)
	var iy := pos.y + 11.0
	var icell := 3.5 if big else 2.0
	for m in ["achtung", "abzweig", "lang", "zieht_zu", "oeffnet", "kuppe", "sprung"]:
		if not nt.mods.has(m) or (kind == "crest" and (m == "kuppe" or m == "sprung")):
			continue
		_draw_cells_at(_icon_cells(m), Vector2(ix, iy), icell, Color(COL_RED if m == "achtung" else COL_YELLOW, alpha))
		iy += icell * 6.0 + 3.0
		if iy > pos.y + size.y - 22.0:
			iy = pos.y + 11.0
			ix += icell * 8.0 + 5.0
	# Distanz bis Kurveneingang
	if big:
		var dist := maxf(0.0, float(entry.dist))
		_text_outlined("%d m" % int(roundf(dist / 10.0) * 10.0), Vector2(pos.x + size.x - 10.0, pos.y + size.y - 9.0),
			18, Color(COL_DIM, alpha), false, true, 6)
	# Blitz
	if k > 0.0:
		draw_rect(Rect2(pos, size), Color(1, 1, 1, 0.45 * k))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# --- Pixelformen -------------------------------------------------------

func _arrow_cells(sev: int, dir: int) -> Array[Vector2i]:
	var key := "%d_%d" % [sev, dir]
	if _shape_cache.has(key):
		return _shape_cache[key]
	var cells := {}
	var p := Vector2(0, 0)
	var h := Vector2(0, -1)
	var turn := deg_to_rad(float(ARROW_ANGLE[clampi(sev, 0, 6)])) * float(dir)   # + = rechts
	var r: float = ARROW_RADIUS[clampi(sev, 0, 6)]
	var stem := 4.0 if sev != 0 else 5.0
	var step := 0.25
	var t := 0.0
	while t < stem:
		_stamp(cells, p)
		p += h * step
		t += step
	var arc := absf(turn) * r
	t = 0.0
	while t < arc:
		_stamp(cells, p)
		h = h.rotated(turn / arc * step)
		p += h * step
		t += step
	t = 0.0
	var tail := 1.5 if sev == 0 else 1.0
	while t < tail:
		_stamp(cells, p)
		p += h * step
		t += step
	# Pfeilspitze
	var perp := Vector2(-h.y, h.x)
	for k in 4:
		var w := 3 - k
		for s in range(-w, w + 1):
			var c := p + h * k + perp * s
			cells[Vector2i(floori(c.x), floori(c.y))] = true
	var arr: Array[Vector2i] = []
	for c in cells:
		arr.append(c)
	_shape_cache[key] = arr
	return arr


func _stamp(cells: Dictionary, p: Vector2) -> void:
	var b := Vector2i(floori(p.x - 0.5), floori(p.y - 0.5))
	for dx in 2:
		for dy in 2:
			cells[b + Vector2i(dx, dy)] = true


func _icon_cells(name: String) -> Array[Vector2i]:
	var arr: Array[Vector2i] = []
	var rows: Array = ICONS.get(name, [])
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] == "#":
				arr.append(Vector2i(x, y))
	return arr


func _flag_cells() -> Array[Vector2i]:
	var arr: Array[Vector2i] = []
	for y in 14:
		arr.append(Vector2i(0, y))
	for y in 6:
		for x in range(1, 9):
			if (x / 2 + y / 2) % 2 == 0:
				arr.append(Vector2i(x, y))
	return arr


## Zellen zentriert um center zeichnen (mit 1-Zellen-Outline).
func _draw_cells(cells: Array[Vector2i], center: Vector2, cell: float, color: Color) -> void:
	if cells.is_empty():
		return
	var mn := Vector2i(1 << 20, 1 << 20)
	var mx := Vector2i(-(1 << 20), -(1 << 20))
	for c in cells:
		mn = Vector2i(mini(mn.x, c.x), mini(mn.y, c.y))
		mx = Vector2i(maxi(mx.x, c.x), maxi(mx.y, c.y))
	var size := Vector2(mx - mn + Vector2i.ONE) * cell
	var origin := (center - size * 0.5).floor() - Vector2(mn) * cell
	_draw_cells_at(cells, origin, cell, color)


func _draw_cells_at(cells: Array[Vector2i], origin: Vector2, cell: float, color: Color) -> void:
	var ink := Color(COL_INK, color.a)
	for c in cells:
		draw_rect(Rect2(origin + Vector2(c) * cell - Vector2(cell, cell) * 0.6, Vector2(cell, cell) * 2.2), ink)
	for c in cells:
		draw_rect(Rect2(origin + Vector2(c) * cell, Vector2(cell, cell)), color)


func _text_outlined(text: String, baseline: Vector2, size: int, color: Color, centered: bool, right: bool = false, outline: int = 6) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := baseline
	if centered:
		p.x -= w * 0.5
	elif right:
		p.x -= w
	p = p.floor()
	draw_string_outline(_font, p + Vector2(3, 3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(COL_INK, color.a))
	draw_string_outline(_font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(COL_INK, color.a))
	draw_string(_font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

extends Control
## Beifahrer-Schild im Roadbook-Look: helles Schild mit dunklem Pfeil und grosser
## Zahl oben mittig, darunter ein Balken, der bis zum Kurveneingang ablaeuft,
## rechts daneben klein die uebernaechste Note. Gezeichnet im 480x270-Raster
## (pixel_canvas.gd). Die Symbole tragen die eigentliche Information.
## Beim Start einer Ansage blitzt das Schild gelb; Gefahren-Noten (Haarnadel,
## Abzweig, Achtung, zieht zu, Staerke 1) haben rote Zahl und roten, pulsierenden Rahmen.

const PixelCanvas := preload("res://scripts/ui/pixel_canvas.gd")

const FLASH_TIME := 0.35
## Ab dieser Entfernung (m) beginnt der Balken abzulaufen.
const BAR_DIST := 150.0
const MAIN_RECT := Rect2i(190, 6, 100, 48)
const NEXT_RECT := Rect2i(302, 10, 60, 34)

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
			_paint_note(p, up[0], MAIN_RECT, true)
			_paint_bar(p, float(up[0].dist))
		if up.size() > 1:
			_paint_note(p, up[1], NEXT_RECT, false)
	if _mode_time > 0.0:
		p.text(_mode_text, 240, 76, 1, p.YELLOW, true, 1)


static func is_danger(nt: Dictionary) -> bool:
	var mods: Array = nt.get("mods", [])
	return String(nt.get("kind", "")) == "corner" and (int(nt.get("sev", 9)) <= 1
		or mods.has("abzweig") or mods.has("achtung") or mods.has("zieht_zu"))


func _paint_bar(p: PixelCanvas, dist: float) -> void:
	var r := MAIN_RECT
	var f := clampf(dist / BAR_DIST, 0.0, 1.0)
	p.box(r.position.x - 3, r.end.y + 5, r.size.x + 6, 8, p.INK)
	p.box(r.position.x - 1, r.end.y + 7, r.size.x + 2, 4, Color("4a4436"))
	p.box(r.position.x - 1, r.end.y + 7, (r.size.x + 2) * f, 4, p.YELLOW if dist > 40.0 else p.RED)


func _paint_note(p: PixelCanvas, entry: Dictionary, r: Rect2i, big: bool) -> void:
	var nt: Dictionary = entry.note
	var kind := String(nt.kind)
	var danger := is_danger(nt)
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y
	# Schild: dunkler Rand + Schatten, damit es sich auch vom Schnee abhebt
	var plate := p.CREAM if big else p.CREAM_DIM
	if big and int(entry.index) == _flash_index and _flash_t > 0.0:
		plate = plate.lerp(p.YELLOW, _flash_t / FLASH_TIME)
	p.box(x - 3, y - 3, w + 8, h + 8, p.INK)
	p.box(x - 1, y - 1, w + 2, h + 2, plate)
	var frame := p.INK
	if danger:
		frame = p.RED.lerp(Color("ff8a70"), 0.5 + 0.5 * sin(_time * 9.0)) if big else p.RED
	var fw := (3 if danger else 1) if big else (2 if danger else 0)
	if fw > 0:
		p.box(x + 1, y + 1, w - 2, h - 2, frame)
		p.box(x + 1 + fw, y + 1 + fw, w - 2 - fw * 2, h - 2 - fw * 2, plate)

	# Zusaetze einsammeln (nur grosses Schild, klein waeren sie unlesbar);
	# ohne Zusaetze sitzen Pfeil und Zahl mittig
	var icons: Array[String] = []
	for m: String in ["achtung", "abzweig", "lang", "zieht_zu", "oeffnet", "kuppe", "sprung"]:
		if big and nt.mods.has(m) and not (kind == "crest" and (m == "kuppe" or m == "sprung")):
			icons.append(m)
	var cy := y + h / 2
	var arrow_w := 40 if big else 26
	var ds := 5 if big else 3
	var fit := Vector2i(arrow_w, h - 8)
	var icon_w := 0 if icons.is_empty() else 17
	var left := x + (w - arrow_w - 3 - ds * 5 - icon_w) / 2
	match kind:
		"corner":
			_cells(p, _arrow_cells(int(nt.sev), int(nt.dir), fit), Vector2i(left + arrow_w / 2, cy), fit, 1, p.INK)
			p.text("H" if int(nt.sev) == 0 else str(nt.sev), left + arrow_w + 3, cy - ds * 7 / 2, ds, p.RED if danger else p.INK)
		"crest":
			_cells(p, _icon_cells("sprung" if nt.mods.has("sprung") else "kuppe"), Vector2i(x + w / 2, cy), Vector2i(w - 12, h - 10), 6 if big else 4, p.INK)
		"finish":
			_cells(p, _flag_cells(), Vector2i(x + w / 4, cy), fit, 2, p.INK)
			p.text("ZIEL", x + w / 4 + 13, cy - (7 if big else 3), 2 if big else 1, p.INK)
	# Zusaetze untereinander rechts neben der Zahl
	var s := 2
	var total := -3
	for m in icons:
		total += ICONS[m].size() * s + 3
	var iy := cy - total / 2
	for m in icons:
		_cells_at(p, _icon_cells(m), Vector2i(left + arrow_w + 3 + ds * 5 + 3, iy), s, p.RED if m == "achtung" else p.INK)
		iy += ICONS[m].size() * s + 3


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


func _flag_cells() -> Array[Vector2i]:
	var arr: Array[Vector2i] = []
	for y in 14:
		arr.append(Vector2i(0, y))
	for y in 6:
		for x in range(1, 9):
			if (x / 2 + y / 2) % 2 == 0:
				arr.append(Vector2i(x, y))
	return arr


## Zellen mittig in fit einpassen, Zellgroesse ganzzahlig (hoechstens max_cell).
func _cells(p: PixelCanvas, cells: Array[Vector2i], center: Vector2i, fit: Vector2i, max_cell: int, color: Color) -> void:
	if cells.is_empty():
		return
	var mn := cells[0]
	var mx := cells[0]
	for c in cells:
		mn = mn.min(c)
		mx = mx.max(c)
	var n := mx - mn + Vector2i.ONE
	var s := clampi(mini(fit.x / n.x, fit.y / n.y), 1, max_cell)
	_cells_at(p, cells, center - n * s / 2 - mn * s, s, color)


func _cells_at(p: PixelCanvas, cells: Array[Vector2i], origin: Vector2i, s: int, color: Color) -> void:
	for c in cells:
		p.g.draw_rect(Rect2(origin + c * s, Vector2(s, s)), color)

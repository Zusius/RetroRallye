extends Control
## Klapptafel im Ziel (und per Tab): eigene Zeit, persoenliche Bestzeit und die
## besten fuenf Laeufe mit Abstand zur Bestzeit. Die Ziffern rattern beim
## Anzeigen durch, Zeile fuer Zeile von oben. Gezeichnet im 480x270-Raster
## (pixel_canvas.gd). Namen, Strafen und Fahrhilfen zeigt spaeter die
## ausfuehrliche Bestenliste im Hauptmenue.

const PixelCanvas := preload("res://scripts/ui/pixel_canvas.gd")

const TOP := 5
const BOARD := Rect2i(120, 104, 240, 140)
const TILE := Vector2i(9, 14)
const STEP := 10               ## Kachelabstand waagerecht
const X_PLACE := 184           ## 2 Kacheln
const X_TIME := 208            ## 8 Kacheln
const X_GAP := 293             ## 6 Kacheln
const FLIP_TIME := 0.055       ## Dauer einer Klappe
const FLIP_CHARS := "0123456789"

const COL_CASE := Color("2b2c33")
const COL_TOP := Color("1f2027")
const COL_BOTTOM := Color("111217")
const COL_EMPTY := Color("5a5e68")

var _stage := ""
var _new_best := false
var _t := 0.0
## Zeilen: {y, place, time, gap, hi, best}
var _rows: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var canvas := PixelCanvas.new()
	canvas.name = "Pixels"
	canvas.painter = _paint
	add_child(canvas)


func _process(delta: float) -> void:
	if visible:
		_t += delta


## entries: Eintraege der Bestenliste (sortiert). highlight_id: aktuelle Fahrt.
## current_ms >= 0: aktuelle Zeit, wenn sie nicht in die Top 10 kam.
func show_list(stage_id: String, entries: Array, highlight_id: String, new_best: bool, current_ms: int = -1) -> void:
	_stage = stage_id.replace("_", " ").to_upper()
	_new_best = new_best
	_t = 0.0
	_rows.clear()
	var best := _ms(entries, 0)
	var hi := -1
	for i in entries.size():
		if highlight_id != "" and str(entries[i].get("id", "")) == highlight_id:
			hi = i
	var mine := _ms(entries, hi) if hi >= 0 else current_ms
	# Neue Bestzeit: Abstand zur bisherigen Bestzeit zeigen (negativ)
	var ref := _ms(entries, 1) if new_best else best
	_add_row(121, "", mine, ref if hi != 0 or new_best else -1, mine >= 0, false)
	_add_row(138, "", best, -1, false, true)
	for k in TOP:
		# Eigener Lauf auf Platz 6-10: letzte Zeile zeigt ihn statt Platz 5
		var i := hi if k == TOP - 1 and hi >= TOP else k
		_add_row(162 + k * 15, "%2d" % (i + 1), _ms(entries, i), best if i > 0 else -1, i == hi, i == 0)
	visible = true


static func _ms(entries: Array, i: int) -> int:
	return int(entries[i].get("time_ms", -1)) if i >= 0 and i < entries.size() else -1


func _add_row(y: int, place: String, ms: int, ref_ms: int, hi: bool, best: bool) -> void:
	_rows.append({
		"y": y, "place": place, "hi": hi, "best": best,
		"time": Leaderboard.format_ms(ms) if ms >= 0 else "        ",
		"gap": _format_gap(ms, ref_ms) if ms >= 0 and ref_ms >= 0 else "      ",
	})


## Abstand in Sekunden, rechtsbuendig auf 6 Kacheln.
static func _format_gap(ms: int, ref_ms: int) -> String:
	var cs := ms / 10 - ref_ms / 10
	var a := absi(cs)
	var s := "%d.%02d" % [a / 100, a % 100]
	if a >= 100000:
		s = str(a / 100)
	elif a >= 10000:
		s = "%d.%d" % [a / 100, (a % 100) / 10]
	return (("-" if cs < 0 else "+") + s).lpad(6)


# --- Zeichnen ----------------------------------------------------------------

func _paint(p: PixelCanvas) -> void:
	if _rows.is_empty():
		return
	var b := BOARD
	_plate(p, b.grow(2), p.INK)
	_plate(p, b, COL_CASE)
	p.text("BESTENLISTE", 128, 109, 1, p.YELLOW)
	p.text(_stage, 352, 109, 1, p.GREY, false, 2)
	p.text("DEINE ZEIT", 128, 125, 1, p.WHITE)
	p.text("PERSÖNLICHE", 128, 137, 1, p.YELLOW)
	p.text("BESTZEIT", 128, 146, 1, p.YELLOW)
	p.box(128, 157, 225, 1, Color("4a4c55"))
	p.text("TOP %d" % TOP, 128, 166, 1, p.GREY)
	for r in _rows.size():
		var row := _rows[r]
		var y: int = row.y
		var lit: bool = row.hi
		# Neue Bestzeit: Bestzeit-Zeile blinkt hart
		if r == 1 and _new_best:
			lit = fmod(_t, 0.5) < 0.3
		var col := p.INK if lit else (p.YELLOW if row.best else p.WHITE)
		if row.place != "":
			var has: bool = row.time[0] != " "
			_tiles(p, X_PLACE, y, row.place, col if has else COL_EMPTY, lit, r, 0)
		_tiles(p, X_TIME, y, row.time, col, lit, r, 2)
		_tiles(p, X_GAP, y, "  NEU!" if r == 1 and _new_best else row.gap, col, lit, r, 10)


## Kacheln mit Klappziffern. first = Spaltenindex fuer die Verzoegerung.
func _tiles(p: PixelCanvas, x: int, y: int, t: String, c: Color, lit: bool, row: int, first: int) -> void:
	for i in t.length():
		var ch := t[i]
		p.box(x, y, TILE.x, 7, Color("ffd650") if lit else COL_TOP)
		p.box(x, y + 7, TILE.x, 7, Color("e0ac10") if lit else COL_BOTTOM)
		if ch != " ":
			var squash := 1.0
			# Jede Kachel klappt, bis ihre Zeit um ist: Zeile fuer Zeile, links zuerst
			var left := 0.25 + row * 0.13 + (first + i) * 0.03 - _t
			if left > 0.0 and FLIP_CHARS.contains(ch):
				var n := ceili(left / FLIP_TIME)
				ch = FLIP_CHARS[posmod(int(ch) - n, 10)]
				squash = absf(fmod(left, FLIP_TIME) / FLIP_TIME * 2.0 - 1.0)
			_flap(p, ch, x, y, squash, c)
		x += STEP


func _flap(p: PixelCanvas, ch: String, x: int, y: int, squash: float, c: Color) -> void:
	var tex := PixelCanvas._glyph(ch)
	var h := maxi(1, roundi(7.0 * squash))
	p.g.draw_texture_rect(tex, Rect2(x + (TILE.x - tex.get_width()) / 2, y + 4 + (7 - h) / 2, tex.get_width(), h), false, c)


func _plate(p: PixelCanvas, r: Rect2i, c: Color) -> void:
	p.box(r.position.x + 2, r.position.y, r.size.x - 4, r.size.y, c)
	p.box(r.position.x + 1, r.position.y + 1, r.size.x - 2, r.size.y - 2, c)
	p.box(r.position.x, r.position.y + 2, r.size.x, r.size.y - 4, c)

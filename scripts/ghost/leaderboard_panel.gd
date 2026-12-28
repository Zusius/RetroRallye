extends Control
## Klapptafel im Ziel (und per Tab): eigene Zeit, persoenliche Bestzeit und die
## besten fuenf Laeufe mit Abstand zur Bestzeit. Die Ziffern rattern beim
## Anzeigen durch, Zeile fuer Zeile von oben. Gezeichnet im 480x270-Raster
## (pixel_canvas.gd). Namen, Strafen und Fahrhilfen zeigt spaeter die
## ausfuehrliche Bestenliste im Hauptmenue.

const PixelCanvas := preload("res://scripts/ui/pixel_canvas.gd")
const FlipBoard := preload("res://scripts/ui/flip_board.gd")

const Stages := preload("res://scripts/track/stages.gd")

const TOP := 5
const BOARD := Rect2i(120, 104, 240, 140)
const X_PLACE := 184           ## 2 Kacheln
const X_TIME := 208            ## 8 Kacheln
const X_GAP := 293             ## 6 Kacheln


var _stage := ""
var _new_best := false
var online_place := 0          ## Platz online, sobald der Server geantwortet hat; 0 = nichts zeigen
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
	_stage = Stages.run_title(stage_id)
	_new_best = new_best
	online_place = 0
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
	FlipBoard.case(p, BOARD)
	p.text("BESTENLISTE", 128, 109, 1, p.YELLOW)
	p.text(_stage, 352, 109, 1, p.GREY, false, 2)
	p.text("DEINE ZEIT", 128, 125, 1, p.WHITE)
	p.text("PERSÖNLICHE", 128, 137, 1, p.YELLOW)
	p.text("BESTZEIT", 128, 146, 1, p.YELLOW)
	p.box(128, 157, 225, 1, Color("4a4c55"))
	p.text("TOP %d" % TOP, 128, 166, 1, p.GREY)
	if online_place > 0:
		p.text("ONLINE", 128, 208, 1, p.GREEN)
		p.text("PLATZ %d" % online_place, 128, 218, 1, p.GREEN)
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
			FlipBoard.tiles(p, X_PLACE, y, row.place, col if has else FlipBoard.COL_EMPTY, lit, _t, r, 0)
		FlipBoard.tiles(p, X_TIME, y, row.time, col, lit, _t, r, 2)
		FlipBoard.tiles(p, X_GAP, y, "  NEU!" if r == 1 and _new_best else row.gap, col, lit, _t, r, 10)

extends Control
## Bestenlisten-Panel (960x540-Canvas, Bereich Mitte y 250..520).
## Per Code gebaut, Pixel-Stil wie das HUD (SystemFont fett, ohne Antialiasing,
## Outline, harte Schatten). Aktuelle Fahrt blinkt, "NEUE BESTZEIT!" bei Platz 1.

const COL_YELLOW := Color("ffd200")
const COL_ORANGE := Color("ff7a00")
const COL_GREEN := Color("3cff5a")
const COL_CYAN := Color("2ae6ff")
const COL_WHITE := Color("f4f4f4")
const COL_DIM := Color("8a90a8")
const COL_INK := Color("0a0c18")
const COL_PANEL := Color(0.06, 0.08, 0.16, 0.86)
const COL_HILITE := Color(1.0, 0.82, 0.0, 0.28)

const ROWS := 10
const X0 := 272.0
const X1 := 688.0
const Y0 := 250.0
const Y1 := 520.0
const ROW_H := 18.0

var _font: Font
var _title: Label
var _banner: Label
var _footer: Label
var _rows: Array = []        # je Zeile: {bg, place, name, time, pen, assist}
var _hi_row := -1
var _blink := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2(X0, Y0)
	size = Vector2(X1 - X0, Y1 - Y0)
	_font = _make_font()
	_build()


func _process(delta: float) -> void:
	if not visible:
		return
	_blink += delta
	var on := fmod(_blink, 0.5) < 0.3
	if _hi_row >= 0:
		var r: Dictionary = _rows[_hi_row]
		(r["bg"] as ColorRect).color = COL_HILITE if on else Color(0, 0, 0, 0)
		for k in ["place", "name", "time", "pen"]:
			(r[k] as Label).modulate = Color.WHITE if on else Color(1, 1, 1, 0.55)
	if _banner.visible:
		_banner.modulate = Color.WHITE if fmod(_blink, 0.4) < 0.26 else Color(1, 1, 1, 0.35)


## entries: Eintraege der Bestenliste (sortiert). highlight_id: aktuelle Fahrt.
## current_ms >= 0: aktuelle Zeit ausserhalb der Top 10 in der Fusszeile zeigen.
func show_list(stage_id: String, entries: Array, highlight_id: String, new_best: bool, current_ms: int = -1) -> void:
	_title.text = "BESTENLISTE  " + stage_id.replace("_", " ").to_upper()
	_hi_row = -1
	for i in ROWS:
		var r: Dictionary = _rows[i]
		var has := i < entries.size()
		var e: Dictionary = entries[i] if has else {}
		var is_hi := has and highlight_id != "" and str(e.get("id", "")) == highlight_id
		if is_hi:
			_hi_row = i
		(r["bg"] as ColorRect).color = Color(0, 0, 0, 0)
		(r["place"] as Label).text = "%2d." % (i + 1)
		(r["name"] as Label).text = _clip(str(e.get("name", "")), 12) if has else "---"
		(r["time"] as Label).text = Leaderboard.format_ms(int(e.get("time_ms", 0))) if has else "--:--.--"
		var pen := int(e.get("penalty_ms", 0)) if has else 0
		(r["pen"] as Label).text = ("+%d.%ds" % [pen / 1000, (pen % 1000) / 100]) if pen > 0 else ""
		(r["assist"] as Control).visible = has and bool(e.get("assisted", false))
		var col := COL_WHITE if has else COL_DIM
		if i == 0 and has:
			col = COL_YELLOW
		if is_hi:
			col = COL_GREEN
		for k in ["place", "name", "time"]:
			(r[k] as Label).label_settings.font_color = col
			(r[k] as Label).modulate = Color.WHITE
	_banner.visible = new_best
	if current_ms >= 0:
		_footer.text = "DEINE ZEIT " + Leaderboard.format_ms(current_ms) + "  (NICHT IN TOP 10)"
	else:
		_footer.text = "TAB = LISTE   G = GHOST   R HALTEN = NEUSTART"
	_blink = 0.0
	visible = true


# --- Aufbau -----------------------------------------------------------------

func _build() -> void:
	var bg := Panel.new()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.position = Vector2.ZERO
	bg.size = size
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_PANEL
	sb.border_color = COL_CYAN
	sb.set_border_width_all(3)
	sb.shadow_color = COL_INK
	sb.shadow_size = 0
	sb.shadow_offset = Vector2(4, 4)
	sb.anti_aliasing = false
	bg.add_theme_stylebox_override("panel", sb)
	add_child(bg)

	_title = _label("BESTENLISTE", _settings(16, COL_CYAN), Vector2(12, 6), 300)
	_banner = _label("NEUE BESTZEIT!", _settings(16, COL_YELLOW), Vector2(size.x - 172, 6), 160)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_banner.visible = false

	var hy := 28.0
	var head := _settings(11, COL_DIM, 3, 2)
	_label("PL", head, Vector2(14, hy), 40)
	_label("NAME", head, Vector2(52, hy), 140)
	_label("ZEIT", head, Vector2(200, hy), 100)
	_label("STRAFE", head, Vector2(298, hy), 70)
	_label("HILFE", head, Vector2(362, hy), 50)

	var y0 := 44.0
	for i in ROWS:
		var y := y0 + i * ROW_H
		var rbg := ColorRect.new()
		rbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rbg.position = Vector2(6, y - 1)
		rbg.size = Vector2(size.x - 12, ROW_H)
		rbg.color = Color(0, 0, 0, 0)
		add_child(rbg)
		var r := {
			"bg": rbg,
			"place": _label("", _settings(14, COL_WHITE), Vector2(12, y), 40),
			"name": _label("", _settings(14, COL_WHITE), Vector2(52, y), 140),
			"time": _label("", _settings(14, COL_WHITE), Vector2(200, y), 100),
			"pen": _label("", _settings(12, COL_ORANGE), Vector2(302, y + 1), 64),
			"assist": _assist_icon(Vector2(372, y + 1)),
		}
		_rows.append(r)

	_footer = _label("", _settings(11, COL_DIM, 3, 2), Vector2(12, size.y - 20), size.x - 24)
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## Kleines Fahrhilfen-Symbol: cyanfarbenes Kaestchen mit "H".
func _assist_icon(pos: Vector2) -> Control:
	var box := ColorRect.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.position = pos
	box.size = Vector2(15, 15)
	box.color = COL_CYAN
	var shadow := ColorRect.new()
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.position = pos + Vector2(2, 2)
	shadow.size = box.size
	shadow.color = COL_INK
	add_child(shadow)
	add_child(box)
	var l := Label.new()
	l.text = "H"
	l.label_settings = _settings(12, COL_INK, 0, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = Vector2(0, -1)
	l.size = box.size
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(l)
	box.visibility_changed.connect(func(): shadow.visible = box.visible)
	return box


func _make_font() -> Font:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Consolas", "Lucida Console", "DejaVu Sans Mono", "Courier New", "monospace"])
	f.font_weight = 700
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NORMAL
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.generate_mipmaps = false
	return f


func _settings(sz: int, color: Color, outline: int = 4, shadow: int = 2) -> LabelSettings:
	var s := LabelSettings.new()
	s.font = _font
	s.font_size = sz
	s.font_color = color
	s.outline_size = outline
	s.outline_color = COL_INK
	if shadow > 0:
		s.shadow_size = outline
		s.shadow_color = COL_INK
		s.shadow_offset = Vector2(shadow, shadow)
	return s


func _label(text: String, s: LabelSettings, pos: Vector2, w: float) -> Label:
	var l := Label.new()
	l.text = text
	l.label_settings = s
	l.position = pos
	l.size = Vector2(w, s.font_size + 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


static func _clip(s: String, n: int) -> String:
	return s if s.length() <= n else s.substr(0, n - 1) + "."

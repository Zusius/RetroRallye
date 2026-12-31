extends Control
## Zeichenflaeche im festen 480x270-Raster (halbe HUD-Aufloesung), hart skaliert.
## Alles landet dadurch auf demselben Pixelraster. `painter` wird pro Frame mit
## dieser Flaeche aufgerufen und zeichnet ueber die Helfer unten bzw. ueber `g`.
## Enthaelt die selbst gezeichnete 5x7-Pixelschrift (nur Grossbuchstaben).

const GRID := Vector2i(480, 270)

# Palette, gemeinsam fuer HUD und Beifahrer-Symbole (Creme nur auf den Instrumenten)
const INK := Color("0d0c10")
const FACE := Color("17161c")
const WHITE := Color("f7f7f2")
const GREY := Color("b4b9c2")
const CREAM := Color("f3e9cf")
const DIM := Color("9a937f")
const YELLOW := Color("ffc81e")
const ORANGE := Color("ff8a1a")
const RED := Color("e8291c")
const GREEN := Color("5fd35a")
const BLUE := Color("4cc9ff")

const FONT := {
	"0": "01110 10001 10011 10101 11001 10001 01110", "1": "00100 01100 00100 00100 00100 00100 01110",
	"2": "01110 10001 00001 00110 01000 10000 11111", "3": "11110 00001 00001 01110 00001 00001 11110",
	"4": "00010 00110 01010 10010 11111 00010 00010", "5": "11111 10000 11110 00001 00001 10001 01110",
	"6": "00110 01000 10000 11110 10001 10001 01110", "7": "11111 00001 00010 00100 01000 01000 01000",
	"8": "01110 10001 10001 01110 10001 10001 01110", "9": "01110 10001 10001 01111 00001 00010 01100",
	"A": "01110 10001 10001 11111 10001 10001 10001", "B": "11110 10001 10001 11110 10001 10001 11110",
	"C": "01110 10001 10000 10000 10000 10001 01110", "D": "11110 10001 10001 10001 10001 10001 11110",
	"E": "11111 10000 10000 11110 10000 10000 11111", "F": "11111 10000 10000 11110 10000 10000 10000",
	"G": "01110 10001 10000 10111 10001 10001 01110", "H": "10001 10001 10001 11111 10001 10001 10001",
	"I": "111 010 010 010 010 010 111", "J": "00111 00010 00010 00010 00010 10010 01100",
	"K": "10001 10010 10100 11000 10100 10010 10001", "L": "10000 10000 10000 10000 10000 10000 11111",
	"M": "10001 11011 10101 10101 10001 10001 10001", "N": "10001 11001 10101 10011 10001 10001 10001",
	"O": "01110 10001 10001 10001 10001 10001 01110", "P": "11110 10001 10001 11110 10000 10000 10000",
	"Q": "01110 10001 10001 10001 10101 10010 01101", "R": "11110 10001 10001 11110 10100 10010 10001",
	"S": "01111 10000 10000 01110 00001 00001 11110", "T": "11111 00100 00100 00100 00100 00100 00100",
	"U": "10001 10001 10001 10001 10001 10001 01110", "V": "10001 10001 10001 10001 10001 01010 00100",
	"W": "10001 10001 10001 10101 10101 11011 10001", "X": "10001 10001 01010 00100 01010 10001 10001",
	"Y": "10001 10001 01010 00100 00100 00100 00100", "Z": "11111 00001 00010 00100 01000 10000 11111",
	"Ä": "01010 00000 01110 10001 11111 10001 10001", "Ö": "01010 00000 01110 10001 10001 10001 01110",
	"Ü": "01010 00000 10001 10001 10001 10001 01110",
	":": "000 010 010 000 010 010 000", ".": "000 000 000 000 000 010 010",
	",": "000 000 000 000 010 010 100", "-": "0000 0000 0000 1111 0000 0000 0000",
	"<": "001 010 100 100 100 010 001", ">": "100 010 001 001 001 010 100", "+": "00000 00100 00100 11111 00100 00100 00000", "/": "001 001 010 010 010 100 100",
	"!": "1 1 1 1 1 0 1", " ": "000 000 000 000 000 000 000",
	"?": "01110 10001 00001 00110 00100 00000 00100", "'": "1 1 0 0 0 0 0", "\"": "101 101 000 000 000 000 000",
	"(": "01 10 10 10 10 10 01", ")": "10 01 01 01 01 01 10", "&": "01100 10010 10100 01000 10101 10010 01101",
	"#": "01010 01010 11111 01010 11111 01010 01010", "%": "11001 11001 00010 00100 01000 10011 10011", "$": "00100 01111 10100 01110 00101 11110 00100",
}
const PLAIN := {   ## fremde Buchstaben und Zeichen für Liedtitel, siehe plain()
	"ß": "SS", "ẞ": "SS", "Æ": "AE", "Œ": "OE", "Ő": "Ö", "Ű": "Ü", "Ð": "D", "Þ": "TH", "ÀÁÂÃÅĀĂĄ": "A", "ÇĆČĈĊ": "C", "ĎĐ": "D", "ÈÉÊËĒĖĘĚ": "E", "ĞĢĜĠ": "G",
	"ÌÍÎÏĪĮİ": "I", "ŁĻĽĹ": "L", "ÑŃŅŇ": "N", "ÒÓÔÕØŌ": "O", "ŘŔ": "R", "ŚŠŞȘ": "S", "ŤŢȚ": "T", "ÙÚÛŪŮŲ": "U", "ÝŸ": "Y", "ŹŻŽ": "Z",
	"’‘´`": "'", "“”„«»": "\"", "–—−_~=·•": "-", "…": "...", "[{": "(", "]}": ")", "|\\": "/", ";": ",", "*™®©\u200b\ufeff": "", "×": "X", "\u00a0\u3000\t": " "}
const OUTLINE := [Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0),
	Vector2(-1, 1), Vector2(0, 1), Vector2(1, 1), Vector2(2, 1), Vector2(1, 2), Vector2(2, 2)]

const THIN := [Vector2(0, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]

const FOREIGN_SIZE := 10    ## Höhe der Ersatzschrift bei einfacher Größe

static var _glyphs := {}
static var _plain := {}
static var _foreign: SystemFont

var painter: Callable
var grid := GRID            ## feiner für kleine Schrift, vor dem Einhängen setzen
var bare := false           ## nur die Textur für 3D-Flächen, nichts auf dem Bildschirm; vor dem Einhängen setzen
var edge: Array = OUTLINE   ## Rand bei text(outline)
var g: Node2D
var _vp: SubViewport


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vp := SubViewport.new()
	vp.size = grid
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.gui_disable_input = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	_vp = vp
	g = Node2D.new()
	g.draw.connect(func() -> void:
		if painter.is_valid():
			painter.call(self))
	vp.add_child(g)
	if bare:
		return
	var view := TextureRect.new()
	view.texture = vp.get_texture()
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func texture() -> ViewportTexture:
	return _vp.get_texture()


func _process(_delta: float) -> void:
	# Ausgeblendet (z. B. Bestenliste waehrend der Fahrt) nichts rendern
	var on := is_visible_in_tree()
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if on:
		g.queue_redraw()


# --- Zeichenhelfer (Koordinaten im 480x270-Raster) ---------------------------

func box(x: float, y: float, w: float, h: float, c: Color) -> void:
	g.draw_rect(Rect2(roundf(x), roundf(y), roundf(w), roundf(h)), c)


func line(a: Vector2, b: Vector2, width: float, c: Color) -> void:
	g.draw_line(a, b, c, width, false)


static func _glyph(ch: String) -> ImageTexture:
	if not _glyphs.has(ch):
		var rows: PackedStringArray = String(FONT[ch]).split(" ")
		var im := Image.create_empty(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
		for y in rows.size():
			for x in rows[y].length():
				if rows[y][x] == "1":
					im.set_pixel(x, y, Color.WHITE)
		_glyphs[ch] = ImageTexture.create_from_image(im)
	return _glyphs[ch]


## foreign = Zeichen, die der Pixelschrift fehlen, kommen aus einer Schrift des Rechners (Liedtitel auf Japanisch, Kyrillisch …)
static func text_width(t: String, s: int, foreign := false) -> int:
	var w := 0
	for ch in t:
		if FONT.has(ch):
			w += (String(FONT[ch]).find(" ") if ch != " " else 3) * s + s
		elif foreign:
			w += _foreign_width(ch, s) + s
	return maxi(w - s, 0)


## align: 0 links, 1 mittig, 2 rechts von x. outline = dunkler Rand mit Schatten.
func text(t: String, x: int, y: int, s: int, c: Color, outline := false, align := 0, foreign := false) -> void:
	if align == 1:
		x -= text_width(t, s, foreign) / 2
	elif align == 2:
		x -= text_width(t, s, foreign)
	if outline:
		for o: Vector2 in edge:
			_glyph_run(t, Vector2(x, y) + o, s, INK, foreign)
	_glyph_run(t, Vector2(x, y), s, c, foreign)


## Beliebiger Text so, dass die Pixelschrift möglichst viel davon kennt
static func plain(t: String) -> String:
	if _plain.is_empty():
		for from: String in PLAIN:
			for ch in from:
				_plain[ch] = PLAIN[from]
	var out := ""
	for ch in t.to_upper():
		out += String(_plain.get(ch, ch))
	return out.strip_edges()


## Kürzt auf w Pixel Breite, mit drei Punkten am Ende
static func fit(t: String, s: int, w: int) -> String:
	if text_width(t, s, true) <= w:
		return t
	while t != "" and text_width(t + "...", s, true) > w:
		t = t.left(-1)
	return t.strip_edges() + "..."


static func _foreign_font() -> Font:
	if _foreign == null:
		_foreign = SystemFont.new()
		_foreign.font_names = PackedStringArray(["MS Gothic", "Noto Sans CJK JP", "Noto Sans", "sans-serif"])
		_foreign.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		_foreign.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		_foreign.disable_embedded_bitmaps = false
	return _foreign


static func _foreign_width(ch: String, s: int) -> int:
	return ceili(_foreign_font().get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, FOREIGN_SIZE * s).x)


func _glyph_run(t: String, p: Vector2, s: int, c: Color, foreign := false) -> void:
	for ch in t:
		if not FONT.has(ch):
			if foreign:
				g.draw_string(_foreign_font(), p + Vector2(0, 8 * s), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, FOREIGN_SIZE * s, c)
				p.x += _foreign_width(ch, s) + s
			continue
		var tex := _glyph(ch)
		g.draw_texture_rect(tex, Rect2(p, tex.get_size() * s), false, c)
		p.x += (tex.get_width() + 1) * s

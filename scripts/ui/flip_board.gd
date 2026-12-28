extends RefCounted
## Klapptafel-Bausteine (Ziel und Hauptmenue): Kacheln, deren Ziffern beim
## Anzeigen durchrattern. Gezeichnet wird auf eine PixelCanvas.

const PixelCanvas := preload("res://scripts/ui/pixel_canvas.gd")

const TILE := Vector2i(9, 14)
const STEP := 10               ## Kachelabstand waagerecht
const FLIP_TIME := 0.055       ## Dauer einer Klappe
const FLIP_CHARS := "0123456789"
const COL_CASE := Color("2b2c33")
const COL_TOP := Color("1f2027")
const COL_BOTTOM := Color("111217")
const COL_EMPTY := Color("5a5e68")


## t = Sekunden seit dem Anzeigen. first = Spaltenindex fuer die Verzoegerung.
static func tiles(p: PixelCanvas, x: int, y: int, s: String, c: Color, lit: bool, t: float, row: int, first: int) -> void:
	for i in s.length():
		var ch := s[i]
		p.box(x, y, TILE.x, 7, Color("ffd650") if lit else COL_TOP)
		p.box(x, y + 7, TILE.x, 7, Color("e0ac10") if lit else COL_BOTTOM)
		if PixelCanvas.FONT.has(ch) and ch != " ":
			var squash := 1.0
			# Jede Kachel klappt, bis ihre Zeit um ist: Zeile fuer Zeile, links zuerst
			var left := 0.25 + row * 0.13 + (first + i) * 0.03 - t
			if left > 0.0 and FLIP_CHARS.contains(ch):
				var n := ceili(left / FLIP_TIME)
				ch = FLIP_CHARS[posmod(int(ch) - n, 10)]
				squash = absf(fmod(left, FLIP_TIME) / FLIP_TIME * 2.0 - 1.0)
			_flap(p, ch, x, y, squash, c)
		x += STEP


static func _flap(p: PixelCanvas, ch: String, x: int, y: int, squash: float, c: Color) -> void:
	var tex := PixelCanvas._glyph(ch)
	var h := maxi(1, roundi(7.0 * squash))
	p.g.draw_texture_rect(tex, Rect2(x + (TILE.x - tex.get_width()) / 2, y + 4 + (7 - h) / 2, tex.get_width(), h), false, c)


## Gehaeuse mit dunklem Rand
static func case(p: PixelCanvas, r: Rect2i) -> void:
	_plate(p, r.grow(2), PixelCanvas.INK)
	_plate(p, r, COL_CASE)


static func _plate(p: PixelCanvas, r: Rect2i, c: Color) -> void:
	p.box(r.position.x + 2, r.position.y, r.size.x - 4, r.size.y, c)
	p.box(r.position.x + 1, r.position.y + 1, r.size.x - 2, r.size.y - 2, c)
	p.box(r.position.x, r.position.y + 2, r.size.x, r.size.y - 4, c)

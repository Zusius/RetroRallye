extends "res://tools/entwuerfe/icon.gd"
## Bild am linken Rand des Setups, gezeichnet auf 82x157 Pixeln wie Icon und Menü.
##   godot --path . -s res://tools/installer/bilder.gd

const W := 82
const H := 157
const SCALE := 6


func _initialize() -> void:
	var im := Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
	im.fill(PC.INK)
	for y in H:   # Streifen wie im Hauptmenü
		var x := 98.0 - y * 0.45
		for s: Array in [[11.0, PC.RED], [6.0, PC.YELLOW], [3.0, PC.WHITE]]:
			for k in range(maxi(roundi(x), 0), clampi(roundi(x + s[0]), 0, W)):
				im.set_pixel(k, y, s[1])
			x += s[0]
	for i in 5:
		_letter(im, "GROUP"[i], 7 + i * 12, 8, 2, PC.WHITE)
	_letter(im, "P", 7, 28, 6, PC.RED)
	var car: Image = await _with_car(Image.create_empty(N, N, false, Image.FORMAT_RGBA8), FRONT, FRONT_AT, 29.5, 0.0, false)
	im.fill_rect(Rect2i(0, 141, W, H - 141), Color("4a4d59"))
	_shadow(im, 41, 143, 28, 3)
	im.blend_rect(car, Rect2i(0, 0, N, N), Vector2i(9, 89))
	im.resize(W * SCALE, H * SCALE, Image.INTERPOLATE_NEAREST)
	im.convert(Image.FORMAT_RGB8)
	im.save_png("res://tools/installer/setup.png")
	quit()


func _shadow(im: Image, x: int, y: int, rx: int, ry: int) -> void:
	for dy in range(-ry, ry + 1):
		var w := roundi(rx * sqrt(1.0 - float(dy * dy) / float(ry * ry + 1)))
		im.fill_rect(Rect2i(x - w, y + dy, w * 2, 1), Color("23252d"))

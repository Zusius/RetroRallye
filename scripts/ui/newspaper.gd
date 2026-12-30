extends RefCounted
## Zeitungsausschnitt nach einer Karriere-Rallye: Schlagzeile, gerastertes Foto, eine Zeile dazu.
## write() wählt gleich nach der Rallye, worüber berichtet wird; die Bilder liefert press.gd.

const PixelCanvas := preload("res://scripts/ui/pixel_canvas.gd")

const PAPER := Color("e4e6ea")
const PRINT := Color("8d929c")
const SIZE := Vector2(262, 200)
const PHOTO := Vector2i(150, 104)
const SHADES := 5.0
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
## Was der Fahrer getroffen hat: zwei Zeilen, %s = Auto
const CRASHES := {
	"tree": ["%s UMARMT", "EINEN BAUM"], "hay": ["%s LANDET", "IM HEUBALLEN"], "rail": ["%s KÜSST", "DIE LEITPLANKE"],
	"sign": ["%s RÄUMT", "SCHILDER AB"], "house": ["%s KLOPFT", "AN DIE TÜR"], "rock": ["%s GEGEN", "FELS: 0 ZU 1"],
	"fence": ["%s SUCHT", "EINE ABKÜRZUNG"], "crate": ["%s PACKT", "KISTEN AUS"], "box": ["%s ÖFFNET", "CONTAINER"],
	"boat": ["%s WILL", "IN SEE STECHEN"], "hut": ["%s BUCHT", "STRANDHÜTTE"],
	"tunnel": ["%s SUCHT", "DEN TUNNEL"], "logs": ["%s MACHT", "BRENNHOLZ"],
	"icehut": ["%s GEHT", "EISANGELN"], "snow": ["%s BAUT", "SCHNEEMANN"], "ice": ["%s BRICHT", "DAS EIS"],
	"palm": ["%s PFLÜCKT", "DATTELN"], "tent": ["%s ZELTET", "OHNE HERINGE"], "truck": ["%s PARKT", "IM LKW EIN"], "clay": ["%s WOHNT", "JETZT IM LEHM"],
	"stall": ["%s KAUFT", "DEN MARKT LEER"], "ruin": ["%s MACHT", "RUINEN NEU"], "sphinx": ["%s STÖRT", "DIE SPHINX"], "plane": ["%s RAMMT", "EIN FLUGZEUG"],
	"wreck": ["%s FINDET", "ERSATZTEILE"], "pond": ["%s GEHT", "BADEN"],
}
const HARD_CRASH := 11.0             ## m/s, ab da ist ein Einschlag eine Meldung wert
const FAST_JUMP := 27.0              ## m/s beim Abheben
const WILD_DRIFT := 850.0            ## Grad mal m/s

static var _source: Image            ## Foto, aus dem _photo gerastert ist
static var _photo: ImageTexture


## l = Career.last samt board, moments = Career.moments, king_of = Region, wenn es das Finale war. Ergebnis: {lines, photo = Art des Bildes}
static func write(l: Dictionary, moments: Dictionary, car: String, rally: String, king_of: String) -> Dictionary:
	var place := int(l.place)
	var crash: Dictionary = moments.get("crash", {})
	var hard := float(crash.get("score", 0.0)) >= HARD_CRASH and CRASHES.has(crash.get("what", ""))
	var list := []   # [Gewicht, Zeilen, Bild]
	if place == 1:
		if king_of != "":
			list.append([120, ["KÖNIG DES" if king_of == "NORDEN" else "KÖNIG DER", {"GEBIRGE": "BERGE", "NORDEN": "NORDENS"}.get(king_of, king_of) + ": %s"], "finish"])
		if hard and float(l.worst) >= 0.6:
			list.append([95, ["SCHROTTREIF", "ZUM SIEG"], "crash"])
		if hard:
			list.append([92, ["CRASH UND", "TROTZDEM SIEG"], "crash"])
		list.append([90, ["%s GEWINNT", rally], "finish"])
		list.append([88, ["%s FÄHRT", "ALLEN DAVON"], "drift"])
	elif place <= 3:
		list.append([64, ["%s FÄHRT", "AUFS PODEST"], "finish"])
	if hard:
		list.append([60 + minf(float(crash.score), 20.0), CRASHES[crash.what], "crash"])
	var duel := int(l.get("duel", 0))   # ms vor dem Rivalen, 0 = ausgefallen
	if duel != 0 and absi(duel) < 1500:
		list.append([72, ["KRANZ UM EINEN", "HAUCH BESIEGT"] if duel > 0 else ["KRANZ RETTET", "SICH KNAPP"], "finish"])
	elif duel > 0 and place > 1:
		list.append([44, ["KRANZ SCHÄUMT", "VOR WUT"], "drift"])
	if int(l.power) == 1 and place > 1:
		list.append([66, ["%s HOLT", "LETZTE ETAPPE"], "finish"])
	if float(moments.get("jump", {}).get("score", 0.0)) >= FAST_JUMP:
		list.append([56, ["%s LERNT", "DAS FLIEGEN"], "jump"])
	if float(moments.get("drift", {}).get("score", 0.0)) >= WILD_DRIFT:
		list.append([54, ["%s FÄHRT", "NUR NOCH QUER"], "drift"])
	if place >= 10:
		list.append([50, ["%s SUCHT", "NOCH DEN WEG"], "finish"])
	list.append([20, ["%s KOMMT", "INS ZIEL"], "finish"])
	var best: Array = []
	for e: Array in list:
		e[0] += randf_range(0.0, 10.0)
		if best.is_empty() or e[0] > best[0]:
			best = e
	return {"lines": best[1].map(func(t: String) -> String: return t % car if "%s" in t else t), "photo": best[2]}


## Zeile unter dem Foto
static func caption(l: Dictionary) -> String:
	var board: Array = l.board
	if int(l.place) == 1:
		return "SIEG MIT %s S VORSPRUNG AUF %s" % [_seconds(int(board[1].ms) - int(board[0].ms)), board[1].name] if not board[1].out else "SIEG, ALLE ANDEREN AUSGEFALLEN"
	return "PLATZ %d, %s S HINTER %s" % [l.place, _seconds(int(board[int(l.place) - 1].ms) - int(board[0].ms)), board[0].name]


static func _seconds(ms: int) -> String:
	return "%d.%02d" % [ms / 1000, (ms % 1000) / 10]


static func paint(p: PixelCanvas, l: Dictionary, moments: Dictionary) -> void:
	p.g.draw_set_transform(Vector2(30, 34), -0.06)
	p.box(5, 6, SIZE.x, SIZE.y, Color(0, 0, 0, 0.6))
	p.box(0, 0, SIZE.x, SIZE.y, PAPER)
	for i in 27:
		p.box(i * 10, SIZE.y - 2 + (i % 2) * 3, 5, 4, PAPER)
	for i in 2:
		var t: String = l.news.lines[i]
		var s := 3 if PixelCanvas.text_width(t, 3) <= SIZE.x - 10 else 2
		p.text(t, int(SIZE.x / 2), 8 + i * 26 + (3 if s == 2 else 0), s, p.INK, false, 1)
	var shot := _picture(l.news.photo, moments)
	if shot:
		p.g.draw_texture_rect(shot, Rect2(Vector2(10, 62), PHOTO), false)
	else:
		p.box(10, 62, PHOTO.x, PHOTO.y, PRINT)
	_lines(p, 168, 63, 84, 26)
	p.text(caption(l), 10, 171, 1, p.INK)
	_lines(p, 10, 183, 242, 4)
	p.g.draw_set_transform(Vector2.ZERO)


## Blindtext
static func _lines(p: PixelCanvas, x: int, y: int, w: int, n: int) -> void:
	for i in n:
		p.box(x, y + i * 4, w if i % 5 != 4 else roundi(w * 0.6), 1, PRINT)


## Fehlt das gewünschte Bild (z. B. nach einem Neustart des Spiels), tut es das Zielfoto.
static func _picture(kind: String, moments: Dictionary) -> ImageTexture:
	var img: Image = moments.get(kind, {}).get("image")
	if img == null:
		img = moments.get("finish", {}).get("image")
	if img == null:
		return null
	if img != _source:
		_source = img
		_photo = ImageTexture.create_from_image(_halftone(img))
	return _photo


## Grau mit wenigen Stufen und Punktraster; Kontrast wird vorher auf den ganzen Bereich gezogen
static func _halftone(from: Image) -> Image:
	var img := from.duplicate() as Image
	img.convert(Image.FORMAT_RGB8)
	img.resize(PHOTO.x, PHOTO.y, Image.INTERPOLATE_LANCZOS)
	var all := PackedFloat32Array()
	for y in PHOTO.y:
		for x in PHOTO.x:
			all.append(img.get_pixel(x, y).get_luminance())
	var sorted := all.duplicate()
	sorted.sort()
	var low := sorted[int(sorted.size() * 0.02)]
	var high := maxf(sorted[int(sorted.size() * 0.98)], low + 0.1)
	for y in PHOTO.y:
		for x in PHOTO.x:
			var v := pow(clampf((all[y * PHOTO.x + x] - low) / (high - low), 0.0, 1.0), 0.8)
			v = clampf(floorf(v * SHADES + BAYER[(y % 4) * 4 + x % 4] / 16.0) / SHADES, 0.07, 0.93)
			img.set_pixel(x, y, Color(v, v, v * 1.02))
	return img

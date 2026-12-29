extends RefCounted
## Menüseiten der Karriere: Weltkarte, Region, Anmeldung, Zwischenstand, Kassenbon, Werkstatt.
## main_menu.gd reicht Eingaben und Zeichnen hierher durch und bleibt Herr über page und sel.

signal preview_requested(state: Dictionary)   ## Schaden, den das Auto in der Kulisse zeigen soll

const PixelCanvas := preload("res://scripts/ui/pixel_canvas.gd")
const FlipBoard := preload("res://scripts/ui/flip_board.gd")
const Career := preload("res://scripts/core/career.gd")
const Rally := preload("res://scripts/core/rally.gd")

const SEA := Color("27465f")
const DARK := Color("6a6d76")
const PAPER := Color("f4f5f7")
const WAY := Color(1, 1, 1, 0.5)
const PART_NAMES := {"steering": "LENKUNG", "engine": "MOTOR", "suspension": "FEDERUNG", "body": "KAROSSERIE"}

## Weltkarte: Umriss, Farbe, Schild, Untertitel
const LANDS := [
	[[[40, 128], [92, 104], [150, 118], [164, 160], [140, 204], [84, 212], [38, 180]], Color("5b7f45"), Vector2i(100, 160), "LOKAL"],
	[[[172, 128], [226, 116], [262, 140], [262, 186], [214, 210], [176, 188]], Color("4f7a5f"), Vector2i(216, 146), "REGIONAL"],
	[[[186, 52], [250, 34], [300, 50], [304, 92], [256, 108], [204, 98]], Color("6c7a58"), Vector2i(246, 54), "NATIONAL"],
	[[[330, 34], [400, 28], [452, 50], [446, 88], [386, 100], [334, 78]], Color("dfe6ee"), Vector2i(390, 46), "INTERNATIONAL"],
	[[[288, 130], [360, 114], [440, 126], [462, 166], [426, 204], [346, 208], [290, 178]], Color("d08a3e"), Vector2i(376, 150), "MARATHON"],
]
## Region Heimat: Ort und Kennung in career.gd, leer = noch nicht gebaut
const PINS := [
	[Vector2i(62, 92), "BIRKENTAL", "birkental"], [Vector2i(146, 74), "FUCHSWALD", ""], [Vector2i(238, 78), "MÜHLBACH", ""],
	[Vector2i(404, 78), "HIRSCHBERG", ""], [Vector2i(352, 180), "SEEUFER", "seeufer"], [Vector2i(236, 168), "ACKERSPRINT", "ackersprint"],
	[Vector2i(112, 172), "HEIMATPOKAL", ""],
]
const SHOP := Vector2i(300, 104)
const ROAD := [[62, 92], [146, 74], [238, 78], [404, 78], [352, 172], [236, 168], [112, 168], [62, 92]]

var menu: Node                       ## main_menu.gd
var rally := "ackersprint"           ## auf der Karte gewählt
var loaner := false
var sponsor := 0
var note := ""                       ## kurze Meldung, z. B. zu wenig Geld

static var _shapes := {}


# --- Bedienen -----------------------------------------------------------------

func items(page: String) -> Array:
	match page:
		"WORLD":
			return Career.REGIONS + ["NEU ANFANGEN", "ZURÜCK"]
		"REGION":
			return PINS.map(func(q: Array) -> String: return q[1]) + ["WERKSTATT", "KARTE"]
		"ENTRY":
			return ["AUTO", "SPONSOR", "STARTEN", "ZURÜCK"]
		"RECEIPT":
			return ["WEITER"]
	return Rally.PARTS.map(func(q: String) -> String: return PART_NAMES[q]) + ["ALLES", "ZUR KARTE"]


func rect(page: String, i: int) -> Rect2:
	match page:
		"WORLD":
			if i < 5:
				return Rect2(LANDS[i][2].x - 46, LANDS[i][2].y - 5, 92, 43)
			return Rect2(248 if i == 5 else 384, 246, 130 if i == 5 else 88, 18)
		"REGION":
			if i < PINS.size():
				return Rect2(PINS[i][0].x - 34, PINS[i][0].y - 19, 68, 32)
			return Rect2(SHOP.x - 30, SHOP.y - 19, 60, 32) if i == PINS.size() else Rect2(400, 249, 72, 18)
		"ENTRY":
			return [Rect2(8, 196, 146, 70), Rect2(160, 196, 190, 70), Rect2(356, 200, 116, 21), Rect2(356, 236, 116, 21)][i]
		"RECEIPT":
			return Rect2(340, 239, 124, 21)
	return Rect2(0, 58 + i * 28, 196, 27) if i < 4 else Rect2(0, 200 + (i - 4) * 22, 170, 21)


## Seite wurde geöffnet
func opened(page: String) -> void:
	note = ""
	match page:
		"REGION":
			var i := PINS.map(func(q: Array) -> String: return q[2]).find(rally)
			menu.sel = maxi(i, 0)
			preview_requested.emit(Career.car_state)
		"ENTRY":
			loaner = not Career.can_pay(rally)
			_show_car()
		"WORKSHOP":
			preview_requested.emit(Career.car_state)


func _show_car() -> void:
	preview_requested.emit({} if loaner else Career.car_state)


## Karten: zum nächsten Ziel in Richtung des Sticks. Anmeldung: links/rechts ändert das Feld.
func steer(page: String, dir: Vector2i) -> void:
	note = ""
	if page == "ENTRY":
		if dir.x == 0:
			menu._move(dir.y)
		elif menu.sel == 0:
			loaner = not loaner
			if not loaner and not Career.can_pay(rally):
				loaner = true
				note = "GELD REICHT NUR FÜR DEN LEIHWAGEN"
			_show_car()
		elif menu.sel == 1:
			sponsor = posmod(sponsor + dir.x, Career.SPONSORS.size())
		return
	if not page in ["WORLD", "REGION"]:
		if dir.y != 0:
			menu._move(dir.y)
		return
	var from := rect(page, menu.sel).get_center()
	var best := -1
	var best_d := INF
	for i in items(page).size():
		var to := rect(page, i).get_center() - from
		var along := to.dot(Vector2(dir))
		var across := absf(to.dot(Vector2(dir.y, dir.x)))
		if i != menu.sel and along > 4.0 and along + across * 2.0 < best_d and across < along * 3.0:
			best = i
			best_d = along + across * 2.0
	if best >= 0:
		menu._move(best - menu.sel)


func activate(page: String, item: String) -> void:
	note = ""
	match page:
		"WORLD":
			if item == "ZURÜCK":
				back(page)
			elif item == "NEU ANFANGEN":
				Career.reset()
				Career.save()
				menu._confirm = ""
				menu._go(menu.Page.WORLD)
			elif menu.sel < Career.BUILT_REGIONS:
				menu._go(menu.Page.REGION)
		"REGION":
			if item == "KARTE":
				back(page)
			elif item == "WERKSTATT":
				menu._go(menu.Page.WORKSHOP)
			elif PINS[menu.sel][2] != "":
				rally = PINS[menu.sel][2]
				menu._go(menu.Page.ENTRY)
		"ENTRY":
			match item:
				"STARTEN":
					Career.start(rally, loaner, sponsor)
					menu.rally_leg_requested.emit()
				"ZURÜCK": back(page)
				_: steer(page, Vector2i(1, 0))
		"RECEIPT":
			menu._go(menu.Page.WORKSHOP if Career.repair_total() > 0 else menu.Page.REGION)
		"WORKSHOP":
			if item == "ZUR KARTE":
				back(page)
				return
			var parts: Array = Rally.PARTS if item == "ALLES" else [Rally.PARTS[menu.sel]]
			var broke := false
			for q: String in parts:
				if Career.repair_cost(q) > 0 and not Career.repair(q):
					broke = true
			note = "DAS GELD REICHT NICHT" if broke else ""
			preview_requested.emit(Career.car_state)


func back(page: String) -> void:
	match page:
		"WORLD": menu.menu_requested.emit()
		"REGION": menu._go(menu.Page.WORLD)
		"RECEIPT": activate(page, "WEITER")
		_: menu._go(menu.Page.REGION)


# --- Zeichnen -----------------------------------------------------------------

func paint(p: PixelCanvas, page: String) -> void:
	match page:
		"WORLD": _paint_world(p)
		"REGION": _paint_region(p)
		"ENTRY": _paint_entry(p)
		"RECEIPT": _paint_receipt(p)
		_: _paint_workshop(p)


static func coin(p: PixelCanvas, x: int, y: int, s: int) -> void:
	p.box(x + s, y, 5 * s, 7 * s, Color("e0ac10"))
	p.box(x, y + s, 7 * s, 5 * s, Color("e0ac10"))
	p.box(x + 2 * s, y + s, 3 * s, 5 * s, Color("ffe27a"))


## Betrag mit Münze; right = Münze endet bei x, sonst beginnt der Text dort
static func money(p: PixelCanvas, t: String, x: int, y: int, s: int, c: Color, right := true) -> void:
	if right:
		coin(p, x - 7 * s, y, s)
		p.text(t, x - 10 * s, y, s, c, false, 2)
	else:
		p.text(t, x, y, s, c)
		coin(p, x + PixelCanvas.text_width(t, s) + 3 * s, y, s)


static func stars(p: PixelCanvas, x: int, y: int, n: int) -> void:
	for i in 5:
		var c := p.YELLOW if i < n else menu_off()
		for k in 4:
			p.box(x + i * 11 + 4 - k, y + k, 1 + 2 * k, 1, c)
			p.box(x + i * 11 + 4 - k, y + 7 - k, 1 + 2 * k, 1, c)


static func menu_off() -> Color:
	return Color("3a3b42")


static func bar(p: PixelCanvas, x: int, y: int, n: int, of: int, c: Color, w: int) -> void:
	for i in of:
		p.box(x + i * (w + 2), y, w, 6, c if i < n else menu_off())


func _button(p: PixelCanvas, page: String, i: int, label := "") -> void:
	var r := rect(page, i)
	var on: bool = i == menu.sel
	var item: String = items(page)[i]
	var sure: bool = menu._confirm == item
	p.box(r.position.x, r.position.y, r.size.x, r.size.y, p.INK)
	if on:
		p.box(r.position.x + 2, r.position.y + 2, r.size.x - 4, r.size.y - 4, p.RED if sure else p.YELLOW)
	var t := "SICHER?" if sure else (label if label != "" else item)
	var s := 2 if PixelCanvas.text_width(t, 2) < r.size.x - 6 and r.size.y > 18 else 1
	p.text(t, int(r.get_center().x), int(r.get_center().y) - (3 if s == 1 else 6), s, p.WHITE if sure or not on else p.INK, false, 1)


## Kopfzeile mit Ruf und Konto
func _top(p: PixelCanvas, title: String, extra := "") -> void:
	p.box(0, 0, 480, 21, p.INK)
	p.text(title, 10, 4, 2, p.WHITE)
	p.text(extra, 22 + PixelCanvas.text_width(title, 2), 7, 1, p.GREY)
	p.text("RUF", 334, 7, 1, p.GREY, false, 2)
	stars(p, 340, 7, Career.level())
	money(p, Career.money_text(Career.money), 470, 7, 1, p.WHITE)


## Weicher Umriss aus wenigen Punkten
static func _shape(pts: Array) -> PackedVector2Array:
	var key := hash(pts)
	if not _shapes.has(key):
		var out := PackedVector2Array()
		var v := pts.map(func(q: Array) -> Vector2: return Vector2(q[0], q[1]))
		var n := v.size()
		for i in n:
			for k in 6:
				out.append(v[i].cubic_interpolate(v[(i + 1) % n], v[(i - 1 + n) % n], v[(i + 2) % n], k / 6.0))
		_shapes[key] = out
	return _shapes[key]


static func _land(p: PixelCanvas, pts: Array, c: Color, shade := Color("1a2f42")) -> void:
	p.g.draw_set_transform(Vector2(0, 5))
	p.g.draw_colored_polygon(_shape(pts), shade)
	p.g.draw_set_transform(Vector2.ZERO)
	p.g.draw_colored_polygon(_shape(pts), c)


static func _tree(p: PixelCanvas, x: int, y: int) -> void:
	p.box(x, y, 1, 3, p.INK)
	for k in 3:
		p.box(x - 1 - k, y - 6 + k * 2, 3 + k * 2, 2, Color("2f5a33"))


static func _way(p: PixelCanvas, pts: Array) -> void:
	for i in pts.size() - 1:
		var a := Vector2(pts[i][0], pts[i][1])
		var b := Vector2(pts[i + 1][0], pts[i + 1][1])
		var n := int(a.distance_to(b) / 6.0)
		for k in n:
			var q := a.lerp(b, k / float(n))
			p.box(q.x, q.y, 3, 1, WAY)


func _paint_world(p: PixelCanvas) -> void:
	p.box(0, 0, 480, 270, SEA)
	for l: Array in LANDS:
		_land(p, l[0], l[1])
	for q in [[70, 142], [82, 152], [62, 160], [120, 136], [132, 148], [100, 190], [112, 182], [54, 176], [352, 60], [362, 68], [430, 66], [422, 76]]:
		_tree(p, q[0], q[1])
	for q in [[204, 84, 12], [222, 100, 9], [288, 86, 13]]:
		p.g.draw_colored_polygon(PackedVector2Array([Vector2(q[0] - q[2], q[1]), Vector2(q[0], q[1] - q[2] * 1.3), Vector2(q[0] + q[2], q[1])]), Color("7c828e"))
		p.g.draw_colored_polygon(PackedVector2Array([Vector2(q[0] - q[2] * 0.3, q[1] - q[2] * 0.91), Vector2(q[0], q[1] - q[2] * 1.3), Vector2(q[0] + q[2] * 0.3, q[1] - q[2] * 0.91)]), p.WHITE)
	for i in 8:
		p.box(310 + (i * 41) % 126, 142 + (i * 17) % 52, 12, 1, Color("a9682a"))
	_way(p, [[108, 160], [214, 158], [246, 92], [386, 64], [376, 160]])
	var level := Career.level()
	var finished := Career.RALLIES.keys().filter(func(id: String) -> bool: return Career.done(id)).size()
	for i in LANDS.size():
		var r := rect("WORLD", i)
		var at: Vector2i = LANDS[i][2]
		var open := i < Career.BUILT_REGIONS
		p.box(r.position.x - 1, r.position.y - 1, r.size.x + 2, r.size.y + 2, p.YELLOW if i == menu.sel else p.INK)
		p.box(r.position.x, r.position.y, r.size.x, r.size.y, p.INK)
		p.text(Career.REGIONS[i], at.x, at.y, 2, p.YELLOW if i == menu.sel else (p.WHITE if open else p.GREY), false, 1)
		p.text(LANDS[i][3], at.x, at.y + 17, 1, p.WHITE if open else DARK, false, 1)
		p.text("%d/%d" % [finished, Career.RALLIES.size()] if open else ("KOMMT BALD" if level > i else "AB RUF %d" % (i + 1)), at.x, at.y + 28, 1, p.GREEN if open else p.RED, false, 1)
	_top(p, "KARRIERE")
	p.box(0, 226, 480, 44, p.INK)
	p.box(0, 226, 480, 2, p.YELLOW)
	var pts := Career.points()
	var from: int = Career.LEVELS[level - 1]
	var to: int = Career.LEVELS[mini(level, Career.LEVELS.size() - 1)]
	p.text("RUF %d" % level, 12, 234, 2, p.YELLOW)
	bar(p, 80, 235, pts - from, maxi(to - from, 1), p.YELLOW, 10)
	p.text("NOCH %d PUNKTE BIS RUF %d" % [to - pts, level + 1] if to > pts else "HÖCHSTER RUF", 12, 254, 1, p.GREY)
	_button(p, "WORLD", 5)
	_button(p, "WORLD", 6)


func _paint_region(p: PixelCanvas) -> void:
	p.box(0, 0, 480, 270, SEA)
	_land(p, [[-30, 60], [60, 22], [180, 40], [300, 16], [440, 34], [520, 110], [470, 190], [330, 214], [180, 206], [50, 226], [-30, 170]], Color("5b7f45"))
	for i in 46:
		var x := 14 + (i * 97) % 440
		var y := 44 + (i * 61) % 156
		if not (x > 262 and x < 402 and y > 80 and y < 156 or x > 190 and x < 300 and y > 130):
			_tree(p, x, y)
	p.box(196, 142, 92, 40, Color("c9a24a"))
	p.box(212, 158, 60, 30, Color("a8b04a"))
	_land(p, [[322, 128], [346, 108], [388, 114], [386, 142], [348, 152], [322, 146]], Color("4a89b8"), Color("35688f"))
	_way(p, ROAD)
	for i in PINS.size():
		_pin(p, i)
	_shop(p)
	_top(p, "HEIMAT", "%d VON %d GEFAHREN" % [Career.RALLIES.keys().filter(func(id: String) -> bool: return Career.done(id)).size(), Career.RALLIES.size()])
	p.box(0, 212, 480, 58, p.INK)
	p.box(0, 212, 480, 2, p.YELLOW)
	if menu.sel < PINS.size() and PINS[menu.sel][2] != "":
		var id: String = PINS[menu.sel][2]
		var def: Dictionary = Career.RALLIES[id]
		p.text(def.title, 12, 219, 2, p.YELLOW)
		p.text("%d ETAPPEN, %d KM" % [def.legs.size(), def.km], 24 + PixelCanvas.text_width(def.title, 2), 224, 1, p.WHITE)
		p.text(def.ground, 12, 238, 1, p.WHITE)
		p.text(def.text, 12, 249, 1, p.GREY)
		p.text("PREIS BIS", 312, 220, 1, p.GREY)
		money(p, Career.money_text(def.prize), 466, 220, 1, p.WHITE)
		p.text("STARTGELD", 312, 232, 1, p.GREY)
		money(p, Career.money_text(def.fee), 466, 232, 1, p.WHITE if Career.can_pay(id) else p.RED)
		var left := 4 - int(Career.results.get(id, {}).get("points", 0))
		p.text("BRINGT NOCH BIS ZU %d RUF" % left if left > 0 else "ALLES GEHOLT, ABER GELD GIBT ES", 12, 260, 1, p.GREEN if left > 0 else p.GREY)
	elif menu.sel == PINS.size():
		p.text("WERKSTATT", 12, 219, 2, p.YELLOW)
		var cost := Career.repair_total()
		p.text("DEIN FALKE IST HEIL" if cost == 0 else "SCHADEN FÜR %s REPARIEREN" % Career.money_text(cost), 12, 239, 1, p.GREEN if cost == 0 else p.ORANGE)
	elif menu.sel < PINS.size():
		p.text(PINS[menu.sel][1], 12, 219, 2, p.GREY)
		p.text("DIESE RALLYE KOMMT BALD", 12, 239, 1, p.WHITE)
	else:
		p.text("WELTKARTE", 12, 219, 2, p.YELLOW)
		p.text("ZURÜCK ZU DEN REGIONEN", 12, 239, 1, p.WHITE)
	_button(p, "REGION", PINS.size() + 1)


func _pin(p: PixelCanvas, i: int) -> void:
	var q: Array = PINS[i]
	var on: bool = i == menu.sel
	var ready: bool = q[2] != ""
	var done := ready and Career.done(q[2])
	var c := p.YELLOW if on else (p.GREEN if done else (p.WHITE if ready else menu_off()))
	var s := 1 if on else 0
	var x: int = q[0].x
	var y: int = q[0].y
	p.box(x - 7 - s, y - 18 - s, 15 + 2 * s, 14 + 2 * s, p.INK)
	p.box(x - 6 - s, y - 17 - s, 13 + 2 * s, 12 + 2 * s, c)
	p.box(x - 1, y - 4 + s, 3, 5, p.INK)
	if done:
		p.text(str(Career.results[q[2]].place), x + 1, y - 14, 1, p.INK, false, 1)
	elif not ready:   # Schloss
		var lock := p.INK if on else p.GREY
		p.box(x - 3, y - 12, 7, 5, lock)
		p.box(x - 2, y - 15, 5, 1, lock)
		p.box(x - 2, y - 14, 1, 2, lock)
		p.box(x + 2, y - 14, 1, 2, lock)
	p.text(q[1], x, y + 4, 1, p.YELLOW if on else (p.WHITE if ready else p.GREY), true, 1)


func _shop(p: PixelCanvas) -> void:
	var on: bool = menu.sel == PINS.size()
	var x := SHOP.x
	var y := SHOP.y
	p.box(x - 12, y - 14, 25, 16, p.INK)
	p.box(x - 11, y - 9, 23, 10, p.YELLOW if on else p.WHITE)
	p.box(x - 11, y - 13, 23, 4, p.RED)
	p.box(x - 6, y - 6, 13, 7, p.INK)
	if Career.repair_total() > 0:
		p.text("!", x + 17, y - 11, 1, p.ORANGE, true)
	p.text("WERKSTATT", x, y + 5, 1, p.YELLOW if on else p.WHITE, true, 1)


func _paint_entry(p: PixelCanvas) -> void:
	var def: Dictionary = Career.RALLIES[rally]
	p.box(0, 0, 480, 30, p.INK)
	p.box(0, 30, 480, 5, p.RED)
	p.box(0, 35, 480, 3, p.YELLOW)
	p.box(0, 38, 480, 1, p.WHITE)
	p.text("ANMELDUNG " + def.title, 12, 8, 2, p.WHITE)
	money(p, Career.money_text(Career.money), 468, 12, 1, p.WHITE)
	p.box(0, 190, 480, 80, p.INK)
	p.box(0, 190, 480, 2, p.YELLOW)
	for i in 2:
		if menu.sel == i:
			var r := rect("ENTRY", i)
			p.box(r.position.x, r.position.y, r.size.x, r.size.y, p.YELLOW)
			p.box(r.position.x + 1, r.position.y + 1, r.size.x - 2, r.size.y - 2, p.INK)
	p.text("AUTO", 14, 201, 1, p.GREY)
	p.text("< LEIHWAGEN >" if loaner else "< FALKE B8 >", 14, 212, 2, p.WHITE)
	if loaner:
		p.text("KOSTET NICHTS", 14, 234, 1, p.GREEN)
		p.text("HALBES PREISGELD", 14, 246, 1, p.ORANGE)
	else:
		p.text("STARTGELD %s" % Career.money_text(def.fee), 14, 234, 1, p.WHITE)
		var cost := Career.repair_total()
		p.text("AUTO IST HEIL" if cost == 0 else "SCHADEN: %s" % Career.money_text(cost), 14, 246, 1, p.GREEN if cost == 0 else p.ORANGE)
	var s: Dictionary = Career.SPONSORS[sponsor]
	var c: Color = [p.GREEN, p.YELLOW, p.RED][sponsor]
	p.text("SPONSOR", 168, 201, 1, p.GREY)
	p.text("< " + s.name + " >", 168, 212, 2, c)
	p.text(s.goal, 168, 234, 1, p.WHITE)
	money(p, Career.money_text(s.money, true), 168, 246, 1, p.YELLOW, false)
	p.text(["SICHER", "MITTEL", "SCHWER"][sponsor], 342, 246, 1, c, false, 2)
	# Aufkleber
	p.box(334, 60, 104, 22, p.INK)
	p.box(336, 62, 100, 18, c)
	p.text(s.name, 386, 68, 1, p.INK, false, 1)
	p.line(Vector2(334, 78), Vector2(276, 112), 1, p.WHITE)
	_button(p, "ENTRY", 2)
	_button(p, "ENTRY", 3)
	if note != "":
		p.box(110, 168, 260, 17, p.INK)
		p.text(note, 240, 173, 1, p.ORANGE, false, 1)
	else:
		p.text("LINKS/RECHTS: ÄNDERN" if menu.sel < 2 else "", 240, 176, 1, p.WHITE, true, 1)


## Zwischenstand neben dem Auto, dazu das Duell mit dem Rivalen
func paint_standing(p: PixelCanvas) -> void:
	var n := Rally.legs.size()
	var total := Rally.plan.size()
	var list := Career.standing(n)
	var before := Career.standing(n - 1) if n > 1 else []
	var old := {}
	for i in before.size():
		old[before[i].name] = i
	p.text("ENDSTAND" if n == total else "NACH WP%d" % n, 16, 12, 3, p.WHITE)
	p.text("%s, %s" % [Career.RALLIES[Career.event.rally].title, "BEENDET" if n == total else ("NOCH 1 ETAPPE" if total - n == 1 else "NOCH %d ETAPPEN" % (total - n))], 16, 38, 1, p.GREY)
	for i in list.size():
		var e: Dictionary = list[i]
		var y := 52 + i * 13
		if e.me:
			p.box(0, y - 3, 190, 13, p.YELLOW)
		var c: Color = p.INK if e.me else (p.RED if e.rival else (DARK if e.out else p.WHITE))
		p.text("-" if e.out else str(i + 1), 26, y, 1, c, false, 2)
		p.text(e.name, 34, y, 1, c)
		p.text("AUSFALL" if e.out else (Leaderboard.format_ms(e.ms) if i == 0 else _gap(e.ms - list[0].ms)), 172, y, 1, c, false, 2)
		var d: int = int(old.get(e.name, i)) - i
		if d != 0 and not e.out:
			for k in 3:
				p.box(180 - k, y + 1 + k if d > 0 else y + 5 - k, 1 + 2 * k, 1, p.INK if e.me else (p.GREEN if d > 0 else p.RED))
	_paint_duel(p, n, total)
	for i in menu._items().size():
		menu._item(p, i, 216 + i * 20, 150)


func _paint_duel(p: PixelCanvas, n: int, total: int) -> void:
	var rows := maxi(n, 2)
	var top := 226 - rows * 12
	p.box(290, top - 8, 180, 262 - top, p.INK)
	p.text("DUELL", 298, top, 1, p.GREY)
	p.text(Career.DRIVERS[0][0], 298, top + 12, 1, p.RED)
	var diff := 0
	for i in n:
		var d := int(Career.event.times[0][i]) - int(Rally.legs[i].ms)   # + = ich war schneller
		diff += d
		p.text("WP%d" % (i + 1), 404, top + i * 12, 1, p.GREY)
		p.text(("+" if d >= 0 else "-") + _seconds(absi(d)), 462, top + i * 12, 1, p.GREEN if d >= 0 else p.RED, false, 2)
	p.text("%s S %s DIR" % [_seconds(absi(diff)), "HINTER" if diff >= 0 else "VOR"], 298, 230, 1, p.WHITE)
	var t := "WP%d ENTSCHEIDET" % total if n == total - 1 else ""
	if n == total:
		t = "RIVALE GESCHLAGEN" if diff >= 0 else "RIVALE WAR SCHNELLER"
	p.text(t, 298, 242, 1, p.YELLOW)


static func _seconds(ms: int) -> String:
	return "%d.%02d" % [ms / 1000, (ms % 1000) / 10]


static func _gap(ms: int) -> String:
	return "+" + (_seconds(ms) if ms < 60000 else "%d:%05.2f" % [ms / 60000, floorf((ms % 60000) / 10.0) / 100.0])


func _paint_receipt(p: PixelCanvas) -> void:
	var l: Dictionary = Career.last
	if l.is_empty():
		return
	const X := 30
	const W := 176
	p.box(X + 5, 5, W, 265, Color(0, 0, 0, 0.5))
	p.box(X, 0, W, 262, PAPER)
	for i in 18:
		p.box(X + i * 10, 262, 5, 4, PAPER)
	p.text("RALLYE-BÜRO", X + W / 2, 10, 2, p.INK, false, 1)
	p.text(Career.RALLIES[l.rally].title + (", LEIHWAGEN" if l.loaner else ""), X + W / 2, 29, 1, p.INK, false, 1)
	_cut(p, X, 42)
	var rows := [["PREISGELD, PLATZ %d" % l.place, l.prize], [l.sponsor, l.sponsor_money]]
	if l.power_money > 0:
		rows.append(["LETZTE WP GEWONNEN", l.power_money])
	if l.fee > 0:
		rows.append(["STARTGELD", -l.fee])
	var sum := 0
	for i in rows.size():
		var y := 54 + i * 17
		sum += int(rows[i][1])
		p.text(rows[i][0], X + 9, y, 1, p.INK)
		var missed: bool = i == 1 and rows[i][1] == 0
		p.text("ZIEL VERFEHLT" if missed else Career.money_text(rows[i][1], true), X + W - 9, y, 1, p.RED if missed or rows[i][1] < 0 else p.INK, false, 2)
	_cut(p, X, 126)
	p.text("SUMME", X + 9, 136, 2, p.INK)
	p.text(Career.money_text(sum, true), X + W - 9, 136, 2, p.INK if sum >= 0 else p.RED, false, 2)
	p.text("KONTO NEU", X + 9, 160, 1, p.INK)
	p.text(Career.money_text(l.money), X + W - 9, 160, 1, p.INK, false, 2)
	for i in 38:
		p.box(X + 20 + roundi(i * 3.6), 178, 1 + (i * 7) % 3, 20, p.INK)
	p.text("DANKE UND BIS BALD", X + W / 2, 205, 1, p.INK, false, 1)
	p.box(X + 102, 220, 62, 26, p.RED)
	p.box(X + 104, 222, 58, 22, PAPER)
	p.text("BEZAHLT", X + 133, 230, 1, p.RED, false, 1)
	# Ruf
	p.box(318, 40, 150, 92, p.INK)
	p.box(318, 40, 3, 92, p.YELLOW)
	p.text("RUF", 330, 48, 1, p.GREY)
	p.text("+%d" % l.points, 330, 60, 3, p.GREEN if l.points > 0 else p.GREY)
	stars(p, 380, 66, Career.level())
	var next: int = Career.LEVELS[mini(Career.level(), Career.LEVELS.size() - 1)]
	p.text("RUF %d ERREICHT!" % Career.level() if l.level_up else "NOCH %d BIS RUF %d" % [next - Career.points(), Career.level() + 1], 330, 92, 1, p.YELLOW if l.level_up else p.WHITE)
	p.text("LETZTE WP: PLATZ %d" % l.power, 330, 106, 1, p.GREEN if l.power <= 3 else p.GREY)
	p.text("BISHER BESSER GEFAHREN" if l.points == 0 and Career.results[l.rally].runs > 1 and Career.points_for(l.place) > 0 else "", 330, 118, 1, p.GREY)
	_button(p, "RECEIPT", 0, "WERKSTATT" if Career.repair_total() > 0 else "ZUR KARTE")


func _cut(p: PixelCanvas, x: int, y: int) -> void:
	for i in 27:
		p.box(x + 8 + i * 6, y, 3, 1, p.INK)


## Vorläufig als Liste; die Garage mit Teilen am Auto kommt im nächsten Schritt.
func _paint_workshop(p: PixelCanvas) -> void:
	p.text("WERKSTATT", 16, 12, 3, p.WHITE)
	p.text("KONTO", 16, 40, 1, p.GREY)
	money(p, Career.money_text(Career.money), 54, 40, 1, p.WHITE, false)
	for i in Rally.PARTS.size():
		var part: String = Rally.PARTS[i]
		var y := 58 + i * 28
		var cost := Career.repair_cost(part)
		if i == menu.sel:
			p.box(0, y, 196, 27, p.YELLOW)
			p.box(0, y + 2, 194, 23, Color("26272e"))
		p.text(PART_NAMES[part], 12, y + 4, 1, p.WHITE)
		if cost > 0:
			money(p, Career.money_text(cost), 188, y + 4, 1, p.WHITE if cost <= Career.money else p.RED)
		else:
			p.text("HEIL", 188, y + 4, 1, p.GREEN, false, 2)
		var d := Career.damage_of(part) if cost > 0 else 0.0
		for k in 20:
			p.box(12 + k * 6, y + 15, 5, 5, (p.RED if d >= Career.HEAVY else p.ORANGE) if k < ceili(d * 20.0) else menu_off())
	p.text(note if note != "" else "X: TEIL REPARIEREN" if not Input.get_connected_joypads().is_empty() else "ENTER: TEIL REPARIEREN", 16, 178, 1, p.ORANGE if note != "" else p.GREY)
	for i in [4, 5]:
		menu._item(p, i, 204 + (i - 4) * 22, 170)
	var total := Career.repair_total()
	if total > 0:
		p.text(Career.money_text(total), 96, 208, 1, p.INK if menu.sel == 4 else p.GREY)

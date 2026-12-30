extends RefCounted
## Menüseiten der Karriere: Weltkarte, Region, Anmeldung, Zwischenstand, Podest, Zeitung, Kassenbon.
## Garage, Optik und Reifenwahl stehen in garage_pages.gd.
## main_menu.gd reicht Eingaben und Zeichnen hierher durch und bleibt Herr über page und sel.

signal preview_requested(state: Dictionary, kit: Dictionary)   ## Schaden und Aufbau des Autos in der Kulisse

const PixelCanvas := preload("res://scripts/ui/pixel_canvas.gd")
const FlipBoard := preload("res://scripts/ui/flip_board.gd")
const Career := preload("res://scripts/core/career.gd")
const Rally := preload("res://scripts/core/rally.gd")
const CareerMap := preload("res://scripts/ui/career_map.gd")
const GaragePages := preload("res://scripts/ui/garage_pages.gd")
const Kit := preload("res://scripts/car/car_kit.gd")
const Newspaper := preload("res://scripts/ui/newspaper.gd")

const DARK := Color("6a6d76")
const PAPER := Color("f4f5f7")

## Orte auf den Karten, in Kartenpunkten von career_map.gd
const LANDS: Array[Vector2i] = [Vector2i(92, 150), Vector2i(222, 172), Vector2i(240, 88), Vector2i(392, 64), Vector2i(376, 164)]
## Je Region Name und Kennung in career.gd
const REGION_PINS := [[

	["BIRKENTAL", "birkental"], ["FUCHSWALD", "fuchswald"], ["MÜHLBACH", "muehlbach"], ["HIRSCHBERG", "hirschberg"],
	["SEEUFER", "seeufer"], ["ACKERSPRINT", "ackersprint"], ["HEIMATPOKAL", "heimatpokal"],
], [
	["KAP FINSTER", "kapfinster"], ["KLIPPENWEG", "klippenweg"], ["TEUFELSMOOR", "teufelsmoor"], ["HAFENNACHT", "hafennacht"],
	["STRANDLAUF", "strandlauf"], ["DÜNENJAGD", "duenenjagd"], ["KÜSTENPOKAL", "kuestenpokal"],
], [
	["ALMABTRIEB", "almabtrieb"], ["STAUDAMM", "staudamm"], ["WOLFSKLAMM", "wolfsklamm"], ["STEINBRUCH", "steinbruch"],
	["PASSJAGD", "passjagd"], ["GIPFELPOKAL", "gipfelpokal"],
], [
	["POLARLICHT", "polarlicht"], ["EISANGLER", "eisangler"], ["EISSEE", "eissee"], ["SCHNEESTURM", "schneesturm"], ["NORDPOKAL", "nordpokal"],
], [
	["ROTER FELS", "roterfels"], ["OASENTOUR", "oasentour"], ["SALZSEE", "salzsee"], ["SANDSTURM", "sandsturm"], ["WÜSTENMARATHON", "wuestenmarathon"],
]]
## Dieselbe Reihenfolge, am Ende die Garage
const REGION_PLACES: Array = [
	[Vector2i(62, 100), Vector2i(146, 78), Vector2i(240, 80), Vector2i(404, 84), Vector2i(350, 178), Vector2i(236, 166), Vector2i(112, 168), Vector2i(300, 104)],
	[Vector2i(78, 152), Vector2i(138, 104), Vector2i(212, 58), Vector2i(254, 112), Vector2i(340, 110), Vector2i(406, 152), Vector2i(72, 196), Vector2i(352, 64)],
	[Vector2i(82, 148), Vector2i(152, 102), Vector2i(292, 126), Vector2i(402, 142), Vector2i(364, 66), Vector2i(232, 90), Vector2i(214, 172)],
	[Vector2i(78, 134), Vector2i(196, 80), Vector2i(292, 116), Vector2i(392, 122), Vector2i(262, 162), Vector2i(338, 184)],
	[Vector2i(80, 132), Vector2i(200, 178), Vector2i(326, 92), Vector2i(404, 164), Vector2i(262, 108), Vector2i(284, 164)],
]
const MAPS := ["home", "coast", "alps", "north", "desert"]

var menu: Node                       ## main_menu.gd
var rally := "ackersprint"           ## auf der Karte gewählt
var region := 0                      ## offene Region
var pins: Array:
	get:
		return REGION_PINS[region]
var loaner := false
var sponsor := 0
var note := ""                       ## kurze Meldung, z. B. zu wenig Geld
var garage := GaragePages.new()

var _map := CareerMap.new()
var _lands: Array[Vector2i] = []     ## Bildpunkte zu LANDS
var _places: Array[Vector2i] = []    ## und zu REGION_PLACES


# --- Bedienen -----------------------------------------------------------------

func attach(to: Node) -> void:
	menu = to
	menu.add_child(_map)
	garage.attach(self)


func items(page: String) -> Array:
	if page in GaragePages.PAGES:
		return garage.items(page)
	match page:
		"WORLD":
			return Career.REGIONS + ["NEU ANFANGEN", "ZURÜCK"]
		"REGION":
			return pins.map(func(q: Array) -> String: return q[0]) + ["GARAGE", "KARTE"]
		"ENTRY":
			return ["AUTO", "SPONSOR", "REIFEN WÄHLEN", "ZURÜCK"]
	return ["WEITER"]


func rect(page: String, i: int) -> Rect2:
	if page in GaragePages.PAGES:
		return garage.rect(page, i)
	match page:
		"WORLD":
			if i < 5:
				return Rect2(_lands[i].x - 50, _lands[i].y - 25, 100, 40)
			return Rect2(306 if i == 5 else 412, 245, 92 if i == 5 else 60, 17)
		"REGION":
			if i <= pins.size():
				return Rect2(_places[i].x - 32, _places[i].y - 21, 64, 34)
			return Rect2(400, 249, 72, 18)
		"ENTRY":
			return [Rect2(6, 194, 468, 23), Rect2(6, 218, 468, 23), Rect2(298, 245, 176, 21), Rect2(6, 245, 100, 21)][i]
		"PODIUM":
			return Rect2(186, 249, 108, 18)
	return Rect2(340, 239, 124, 21)


## Seite wurde geöffnet
func opened(page: String) -> void:
	note = ""
	garage.room.close()
	if page in GaragePages.PAGES:
		garage.opened(page)
		return
	match page:
		"WORLD":
			_map.build("world")
			_lands = _map.spots("world", LANDS)
		"REGION":
			_map.build(MAPS[region])
			_places = _map.spots(MAPS[region], REGION_PLACES[region])
			var i := pins.map(func(q: Array) -> String: return q[1]).find(rally)
			menu.sel = maxi(i, 0)
			preview_requested.emit(Career.car_state, Career.kit())
		"ENTRY":
			if menu.sel == 0:   # sonst zurück von der Reifenwahl
				loaner = not Career.can_pay(rally)
			_show_car()
		"PODIUM":
			rally = Career.last.rally
			region = Career.region_of(rally)
		"PAPER", "RECEIPT":
			garage.show_own()


func _show_car() -> void:
	preview_requested.emit({} if loaner else Career.car_state, Career.kit(loaner))


## Nach der Probefahrt zurück zur Reifenwahl, mit allem, was schon gewählt war
func resume_test() -> void:
	rally = Career.test.rally
	region = Career.region_of(rally)
	loaner = Career.test.loaner
	sponsor = Career.test.sponsor
	_show_car()


## Mitten in der Rallye: Auto, mit dem gerade gefahren wird
func show_event_car() -> void:
	preview_requested.emit(Rally.car_state, Career.event_kit())


## Eigene Autos der Reihe nach, danach der Leihwagen
func _next_car(step: int) -> void:
	var list: Array = Career.cars.keys() + [""]
	var to: String = list[posmod(list.find("" if loaner else Career.car) + step, list.size())]
	loaner = to == ""
	if not loaner and not Career.can_pay(rally):
		loaner = true
		note = "GELD REICHT NUR FÜR DEN LEIHWAGEN"
	elif not loaner:
		Career.car = to
		Career.save()
	_show_car()


## Karten: zum nächsten Ziel in Richtung des Sticks. Anmeldung: links/rechts ändert das Feld.
func steer(page: String, dir: Vector2i) -> void:
	note = ""
	if page in GaragePages.PAGES:
		garage.steer(page, dir)
		return
	if page == "ENTRY":
		# Zeilen untereinander: hoch/runter wechselt die Zeile, links/rechts ändert sie
		if dir.y > 0:
			menu._move(mini(menu.sel + 1, 2) - menu.sel if menu.sel < 3 else 0)
		elif dir.y < 0:
			menu._move((1 if menu.sel >= 2 else 0) - menu.sel)
		elif menu.sel >= 2:
			menu._move((2 if dir.x > 0 else 3) - menu.sel)
		elif menu.sel == 0:
			_next_car(dir.x)
		elif menu.sel == 1:
			sponsor = posmod(sponsor + dir.x, Career.SPONSORS.size())
		return
	if not page in ["WORLD", "REGION"]:
		if dir.y != 0:
			menu._move(dir.y)
		return
	jump(page, dir)


## Zum nächsten Feld in dieser Richtung
func jump(page: String, dir: Vector2i) -> void:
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


## Mausklick, den die Seite selbst auswertet
func click(page: String, m: Vector2) -> bool:
	if page == "ENTRY" and rect(page, 0).merge(rect(page, 1)).has_point(m):
		menu.sel = int(rect(page, 1).has_point(m))
		steer(page, Vector2i(-1 if m.x < 150.0 else 1, 0))
		return true
	return page in GaragePages.PAGES and garage.click(page, m)


func hovered(page: String) -> void:
	if page in GaragePages.PAGES:
		garage.hovered(page)


func activate(page: String, item: String) -> void:
	note = ""
	if page in GaragePages.PAGES:
		garage.activate(page, item)
		return
	match page:
		"WORLD":
			if item == "ZURÜCK":
				back(page)
			elif item == "NEU ANFANGEN":
				Career.reset()
				Career.save()
				menu._confirm = ""
				menu._go(menu.Page.WORLD)
			elif Career.region_open(menu.sel):
				region = menu.sel
				menu._go(menu.Page.REGION)
		"REGION":
			if item == "KARTE":
				back(page)
			elif item == "GARAGE":
				menu._go(menu.Page.GARAGE)
			elif Career.missing(pins[menu.sel][1]) == 0:
				rally = pins[menu.sel][1]
				menu._go(menu.Page.ENTRY)
		"ENTRY":
			match item:
				"REIFEN WÄHLEN": menu._go(menu.Page.TIRES)
				"ZURÜCK": back(page)
				_: steer(page, Vector2i(0, 1))   # weiter zur nächsten Zeile
		"PODIUM": menu._go(menu.Page.PAPER)
		"PAPER": menu._go(menu.Page.RECEIPT)
		"RECEIPT":
			menu._go(menu.Page.GARAGE if Career.repair_total() > 0 else menu.Page.REGION)


func back(page: String) -> void:
	if page in GaragePages.PAGES:
		garage.back(page)
		return
	match page:
		"WORLD": menu.menu_requested.emit()
		"REGION": menu._go(menu.Page.WORLD, region)
		"PODIUM", "PAPER", "RECEIPT": activate(page, "WEITER")
		_: menu._go(menu.Page.REGION)


# --- Zeichnen -----------------------------------------------------------------

func paint(p: PixelCanvas, page: String) -> void:
	match page:
		"WORLD": _paint_world(p)
		"REGION": _paint_region(p)
		"ENTRY": _paint_entry(p)
		"PODIUM": _paint_podium(p)
		"PAPER": _paint_paper(p)
		"RECEIPT": _paint_receipt(p)
		_: garage.paint(p, page)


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


func _paint_world(p: PixelCanvas) -> void:
	p.g.draw_texture(_map.texture("world"), Vector2.ZERO)
	var level := Career.level()
	for i in LANDS.size():
		var at := _lands[i]
		var on: bool = i == menu.sel
		var open := Career.region_open(i)
		var all := Career.rallies_in(i)
		var finished := all.filter(func(id: String) -> bool: return Career.done(id)).size()
		var title: String = Career.REGIONS[i]
		var w := PixelCanvas.text_width(title, 2) + 12
		p.box(at.x - 1, at.y - 6, 3, 8, p.INK)
		p.box(at.x - w / 2 - 1, at.y - 25, w + 2, 20, p.INK)
		p.box(at.x - w / 2, at.y - 24, w, 18, p.YELLOW if on else Color("26272e"))
		p.text(title, at.x + 1, at.y - 21, 2, p.INK if on else (p.WHITE if open else p.GREY), false, 1)
		p.box(at.x - 2, at.y + 1, 5, 2, p.YELLOW if on else p.WHITE)
		var t := "%d/%d GEFAHREN" % [finished, all.size()] if open else ("KOMMT BALD" if level > i else "AB RUF %d" % (i + 1))
		p.text(t, at.x + (0 if open else 5), at.y + 6, 1, p.WHITE, true, 1)
		if not open:
			var x := at.x - PixelCanvas.text_width(t, 1) / 2 - 3
			p.box(x - 5, at.y + 4, 9, 10, p.INK)
			_lock(p, x - 1, at.y + 8, p.GREY)
	_top(p, "KARRIERE")
	p.box(0, 238, 480, 32, p.INK)
	p.box(0, 238, 480, 2, p.YELLOW)
	var pts := Career.points()
	var from: int = Career.LEVELS[level - 1]
	var to: int = Career.LEVELS[mini(level, Career.LEVELS.size() - 1)]
	p.text("RUF %d" % level, 12, 246, 2, p.YELLOW)
	bar(p, 74, 246, pts - from, maxi(to - from, 1), p.YELLOW, 10 if to - from <= 12 else 6)
	p.text("NOCH %d PUNKTE BIS RUF %d" % [to - pts, level + 1] if to > pts else "HÖCHSTER RUF", 74, 257, 1, p.GREY)
	_button(p, "WORLD", 5)
	_button(p, "WORLD", 6)


func _paint_region(p: PixelCanvas) -> void:
	p.g.draw_texture(_map.texture(MAPS[region]), Vector2.ZERO)
	for i in pins.size():
		_pin(p, i)
	_shop(p)
	var all := Career.rallies_in(region)
	_top(p, Career.REGIONS[region], "%d VON %d GEFAHREN" % [all.filter(func(id: String) -> bool: return Career.done(id)).size(), all.size()])
	p.box(0, 212, 480, 58, p.INK)
	p.box(0, 212, 480, 2, p.YELLOW)
	if menu.sel < pins.size():
		var id: String = pins[menu.sel][1]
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
		var need := Career.missing(id)
		if need > 0:
			p.text("ERST NOCH %d MAL AUFS PODEST IN DIESER REGION" % need, 12, 260, 1, p.ORANGE)
		else:
			p.text("BRINGT NOCH BIS ZU %d RUF" % left if left > 0 else "ALLES GEHOLT, ABER GELD GIBT ES", 12, 260, 1, p.GREEN if left > 0 else p.GREY)
	elif menu.sel == pins.size():
		p.text("GARAGE", 12, 219, 2, p.YELLOW)
		var cost := Career.repair_total()
		p.text(Kit.CARS[Career.car].title + " IST HEIL" if cost == 0 else "SCHADEN FÜR %s REPARIEREN" % Career.money_text(cost), 12, 239, 1, p.GREEN if cost == 0 else p.ORANGE)
	else:
		p.text("WELTKARTE", 12, 219, 2, p.YELLOW)
		p.text("ZURÜCK ZU DEN REGIONEN", 12, 239, 1, p.WHITE)
	_button(p, "REGION", pins.size() + 1)


## Fähnchen am Ort
func _pin(p: PixelCanvas, i: int) -> void:
	var id: String = pins[i][1]
	var on: bool = i == menu.sel
	var done := Career.done(id)
	var open := Career.missing(id) == 0
	var at := _places[i]
	p.box(at.x - 1, at.y - 20, 2, 21, p.INK)
	p.box(at.x - 1, at.y - 21, 16, 12, p.INK)
	p.box(at.x + 1, at.y - 20, 13, 10, p.YELLOW if on else (p.GREEN if done else (p.WHITE if open else menu_off())))
	if done:
		p.text(str(Career.results[id].place), at.x + 8, at.y - 18, 1, p.INK, false, 1)
	elif not open:
		_lock(p, at.x + 7, at.y - 15, p.INK if on else p.GREY)
	p.text(pins[i][0], at.x, at.y + 4, 1, p.YELLOW if on else (p.WHITE if open else p.GREY), true, 1)


static func _lock(p: PixelCanvas, x: int, y: int, c: Color) -> void:
	p.box(x - 3, y, 7, 5, c)
	p.box(x - 2, y - 3, 5, 1, c)
	p.box(x - 2, y - 2, 1, 2, c)
	p.box(x + 2, y - 2, 1, 2, c)


func _shop(p: PixelCanvas) -> void:
	var on: bool = menu.sel == pins.size()
	var x := _places[pins.size()].x
	var y := _places[pins.size()].y
	p.box(x - 12, y - 14, 25, 16, p.INK)
	p.box(x - 11, y - 9, 23, 10, p.YELLOW if on else p.WHITE)
	p.box(x - 11, y - 13, 23, 4, p.RED)
	p.box(x - 6, y - 6, 13, 7, p.INK)
	if Career.repair_total() > 0:
		p.text("!", x + 17, y - 11, 1, p.ORANGE, true)
	p.text("GARAGE", x, y + 5, 1, p.YELLOW if on else p.WHITE, true, 1)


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
	p.text("AUTO", 14, 202, 1, p.GREY)
	_choice(p, "LEIHWAGEN" if loaner else Kit.CARS[Career.car].title, 199, menu.sel == 0, p.WHITE)
	if loaner:
		p.text("KOSTET NICHTS", 236, 202, 1, p.GREEN)
		p.text("HALBES PREISGELD", 466, 202, 1, p.ORANGE, false, 2)
	else:
		p.text("STARTGELD %s" % Career.money_text(def.fee), 236, 202, 1, p.WHITE)
		var cost := Career.repair_total()
		p.text("AUTO IST HEIL" if cost == 0 else "SCHADEN: %s" % Career.money_text(cost), 466, 202, 1, p.GREEN if cost == 0 else p.ORANGE, false, 2)
	var s: Dictionary = Career.SPONSORS[sponsor]
	var c: Color = [p.GREEN, p.YELLOW, p.RED][sponsor]
	p.text("SPONSOR", 14, 226, 1, p.GREY)
	_choice(p, s.name, 223, menu.sel == 1, c)
	p.text(s.goal, 236, 226, 1, p.WHITE)
	money(p, Career.money_text(s.money, true), 466, 226, 1, p.YELLOW)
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
		p.text("LINKS/RECHTS: ÄNDERN" if menu.sel < 2 else "", 202, 252, 1, p.GREY, false, 1)


## Wert zum Durchblättern; Pfeile nur in der gewählten Zeile
func _choice(p: PixelCanvas, t: String, y: int, on: bool, c: Color) -> void:
	p.text(t, 146, y, 2, c, false, 1)
	if on:
		p.text("<", 66, y, 2, p.YELLOW)
		p.text(">", 220, y, 2, p.YELLOW)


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


## Unter dem Podest (track/podium.gd) die drei Besten, darüber Konfetti
func _paint_podium(p: PixelCanvas) -> void:
	var l: Dictionary = Career.last
	if l.is_empty():
		return
	var t: float = menu._t
	for i in 90:
		var y := fmod(i * 43.0 + t * (16.0 + i % 7 * 4.0), 224.0) - 6.0
		var x := fmod(i * 71.0 + sin(t * 1.4 + i) * 5.0 + 480.0, 480.0)
		p.box(x, y, 3 if fmod(t * 2.0 + i * 0.37, 1.0) > 0.4 else 1, 2 + i % 2, [p.YELLOW, p.RED, p.WHITE, p.BLUE, p.GREEN][i % 5])
	p.box(0, 213, 480, 5, p.RED)
	p.box(0, 218, 480, 3, p.YELLOW)
	p.box(0, 221, 480, 49, p.INK)
	var board: Array = l.board
	for i in mini(3, board.size()):
		var e: Dictionary = board[i]
		if e.out:
			continue
		var x: int = [240, 118, 362][i]
		p.text(e.name, x, 227, 1, p.YELLOW if e.me else (p.RED if e.rival else p.WHITE), false, 1)
		p.text(Leaderboard.format_ms(e.ms) if i == 0 else _gap(e.ms - board[0].ms), x, 238, 1, p.GREY, false, 1)
	if l.place > 3:
		var me: Dictionary = board[l.place - 1]
		p.text("DU: PLATZ %d" % l.place, 470, 248, 1, p.YELLOW, false, 2)
		p.text(_gap(me.ms - board[0].ms), 470, 259, 1, p.GREY, false, 2)
	p.text("LETZTE WP GEWONNEN" if l.power == 1 else "LETZTE WP: PLATZ %d" % l.power, 10, 248, 1, p.GREEN if l.power <= 3 else p.GREY)
	p.text("+1 RUF EXTRA" if l.power <= 3 and l.points > 0 else "", 10, 259, 1, p.WHITE)
	_button(p, "PODIUM", 0)


## Zeitungsausschnitt vor der Garage, dazu der Ruf
func _paint_paper(p: PixelCanvas) -> void:
	var l: Dictionary = Career.last
	if l.is_empty():
		return
	p.box(0, 0, 480, 270, Color(0, 0, 0, 0.35))
	Newspaper.paint(p, l, Career.moments)
	p.box(318, 60, 150, 92, p.INK)
	p.box(318, 60, 3, 92, p.YELLOW)
	p.text("RUF", 330, 68, 1, p.GREY)
	p.text("+%d" % l.points, 330, 80, 3, p.GREEN if l.points > 0 else p.GREY)
	var level := Career.level()
	stars(p, 380, 86, level)
	var from: int = Career.LEVELS[level - 1]
	var to: int = Career.LEVELS[mini(level, Career.LEVELS.size() - 1)]
	var pts := Career.points()
	var t := "NOCH %d BIS RUF %d" % [to - pts, level + 1] if to > pts else "HÖCHSTER RUF"
	p.text("RUF %d ERREICHT!" % level if l.level_up else t, 330, 110, 1, p.YELLOW if l.level_up else p.WHITE)
	if to > from:
		var of := to - from
		bar(p, 330, 122, pts - from, of, p.YELLOW, 13 if of <= 8 else 126 / of - 2)
	if l.level_up and Career.region_open(level - 1):
		p.text("%s IST JETZT OFFEN" % Career.REGIONS[level - 1], 330, 136, 1, p.GREEN)
	p.text("BISHER BESSER GEFAHREN" if l.points == 0 and Career.results[l.rally].runs > 1 and Career.points_for(l.place) > 0 else "", 330, 136, 1, p.GREY)
	_button(p, "PAPER", 0)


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
	_button(p, "RECEIPT", 0, "GARAGE" if Career.repair_total() > 0 else "ZUR KARTE")


func _cut(p: PixelCanvas, x: int, y: int) -> void:
	for i in 27:
		p.box(x + 8 + i * 6, y, 3, 1, p.INK)

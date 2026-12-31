extends RefCounted
## Menüseiten der Garage: GARAGE (Reparatur, Tuning, Autowechsel), LOOK (Optik) und TIRES (Reifenwahl).
## career_pages.gd reicht dieselben Aufrufe hierher durch.

const PixelCanvas := preload("res://scripts/ui/pixel_canvas.gd")
const FlipBoard := preload("res://scripts/ui/flip_board.gd")
const Career := preload("res://scripts/core/career.gd")
const Rally := preload("res://scripts/core/rally.gd")
const Stages := preload("res://scripts/track/stages.gd")
const Kit := preload("res://scripts/car/car_kit.gd")
const Look := preload("res://scripts/car/car_look.gd")
const Controls := preload("res://scripts/core/controls.gd")
const Room := preload("res://scripts/ui/garage_room.gd")
const Dials := preload("res://scripts/ui/dials.gd")

const PAGES := ["GARAGE", "LOOK", "TIRES"]
const PANEL := Color("2b2c33")
const ROW := Color("17161c")
## Schilder in der Garage: Titel, Tuningteil, Schadensteil, Stelle am Auto (Maße des Falken)
const CALLS := [
	["LENKUNG", "", "steering", Vector3(0.35, 0.36, -0.62)],
	["GETRIEBE", "gears", "", Vector3(0.84, 0.0, -0.35)],
	["FAHRWERK", "chassis", "suspension", Vector3(0.98, -0.02, 1.25)],
	["REIFEN", "rubber", "", Vector3(0.95, -0.55, -1.35)],
	["MOTOR", "motor", "engine", Vector3(-0.1, 0.19, -1.15)],
	["TURBO", "turbo", "", Vector3(-0.45, 0.14, -1.6)],
	["BREMSEN", "brakes", "", Vector3(0.95, -0.36, -1.22)],
	["KAROSSERIE", "", "body", Vector3(-0.5, -0.25, -2.0)],
]
const LOOKS := [
	["design", Vector3(0.85, 0.02, 0.3)], ["body", Vector3(0.90, 0.02, -0.75)], ["stripe", Vector3(0.15, 0.17, -1.2)],
	["rimstyle", Vector3(0.95, -0.36, 1.25)], ["rim", Vector3(0.95, -0.36, -1.3)],
	["wing", Vector3(-0.5, 0.88, 1.85)], ["roof", Vector3(0.0, 0.62, 0.05)], ["roofpaint", Vector3(-0.35, 0.58, 0.5)],
	["room", Vector3(0.55, 0.36, -0.35)], ["dial", Vector3(0.2, 0.38, -0.55)], ["lamps", Vector3(-0.36, 0.0, -2.08)],
]
const GROUND := {"asphalt": Color("7d828c"), "gravel": Color("a89068"), "mud": Color("6e4a2c"), "sand": Color("e4d096"), "planks": Color("b0602c"), "ice": Color("6fc0ea"), "ash": Color("5a5464"),
	"piste": Color("cf9348"), "fels": Color("a34a26"), "salz": Color("f2eeea")}
const GROUND_NAMES := {"asphalt": "STRASSE", "gravel": "SCHOTTER", "mud": "MATSCH", "sand": "SAND", "planks": "BOHLEN", "ice": "EIS", "ash": "ASCHE",
	"piste": "PISTE", "fels": "FELS", "salz": "SALZ", "tiefsand": "TIEFSAND"}   ## Pflaster zählt als Straße
const SNOW_ROAD := Color("eef3f8")    ## Straße im Norden, immer verschneit
const UNDER_SNOW := {"asphalt": "snow", "gravel": "gravel_snow", "mud": "mud_snow"}

static var _shares := {}             ## Etappe -> {km, dazu je Untergrund aus GROUND der Anteil}

var pages: RefCounted                ## career_pages.gd
var room := Room.new()
var _car := ""                       ## in der Garage gezeigtes Auto, vielleicht noch nicht gekauft
var _shot: Texture2D                 ## Bild des angesehenen Innenraums; bleibt hier, bis es gezeichnet ist
var _pick := ""                      ## in der Optik gezeigte Wahl
var _tires := "schotter"
var _before_start := false           ## Reifenwahl direkt nach der Anmeldung


func attach(to: RefCounted) -> void:
	pages = to
	pages.menu.add_child(room)


func items(page: String) -> Array:
	match page:
		"GARAGE":
			return CALLS.map(func(c: Array) -> String: return c[0]) + ["AUTO", "OPTIK", "ALLES REPARIEREN", "KARTE"]
		"LOOK":
			return LOOKS.map(func(l: Array) -> String: return Look.PARTS[l[0]].title) + ["FERTIG"]
	return Kit.TIRES.keys().map(func(k: String) -> String: return Kit.TIRES[k].title) + ["ZUM START"] + (["PROBEFAHRT"] if _before_start else [])


func rect(page: String, i: int) -> Rect2:
	match page:
		"GARAGE":
			if i < 8:
				return Rect2(12 if i < 4 else 366, 46 + (i % 4) * 37, 102, 27)
			return [Rect2(150, 4, 180, 21), Rect2(358, 202, 112, 20), Rect2(358, 224, 112, 20), Rect2(358, 246, 112, 20)][i - 8]
		"LOOK":
			if i < LOOKS.size():
				return Rect2(12, 42 + i * 30, 102, 27) if i < 5 else Rect2(366, 42 + (i - 5) * 25, 102, 23)
			return Rect2(358, 246, 112, 20)
	return Rect2(40 + i * 101, 153, 97, 74) if i < 4 else Rect2(178 if i == 4 else 313, 238, 124, 21)


func opened(page: String) -> void:
	match page:
		"GARAGE":
			_car = Career.car
			_show(Career.kit())
		"LOOK":
			_pick = Career.look_of(LOOKS[pages.menu.sel][0])
			_show(Career.kit())
		"TIRES":
			_before_start = Career.event.is_empty()
			_tires = String(Career.test.get("tires", "schotter")) if _before_start else String(Career.event.tires)
			pages.menu.sel = Kit.TIRES.keys().find(_tires)


## Auto draußen und seine Kopie in der Garage auf dieses Kit bringen
func _show(kit: Dictionary) -> void:
	var state: Dictionary = Career.cars[kit.car].state if Career.cars.has(kit.car) else {}
	pages.preview_requested.emit(state, kit)
	var car: Node = pages.menu.get_tree().get_first_node_in_group("player_car")
	if car:
		room.show_car(car.get_node("Visual"))


## Eigenes Auto in der Garage, auch hinter Zeitung und Kassenbon
func show_own() -> void:
	_show(Career.kit())


func steer(page: String, dir: Vector2i) -> void:
	var menu: Node = pages.menu
	match page:
		"GARAGE":
			if menu.sel == 8 and dir.x != 0:
				_next_car(dir.x)
				return
			menu._move(_garage_step(menu.sel, dir) - menu.sel)
			if menu.sel != 8 and _car != Career.car:   # nur angesehen
				_car = Career.car
				_show(Career.kit())
		"LOOK":
			if dir.y != 0:
				menu._move(dir.y)
				_reset_pick()
			elif menu.sel < LOOKS.size():
				var part: String = LOOKS[menu.sel][0]
				var list := Look.picks(part, Career.car)
				_try(part, list[posmod(list.find(_pick) + dir.x, list.size())])
		"TIRES":
			if menu.sel < 4:
				if dir.x != 0:
					menu._move(posmod(menu.sel + dir.x, 4) - menu.sel)
				elif dir.y > 0:
					menu._move(4 - menu.sel)
			elif dir.y < 0:
				menu._move(Kit.TIRES.keys().find(_tires) - menu.sel)
			elif dir.x != 0 and _before_start:
				menu._move(9 - 2 * menu.sel)   # ZUM START <-> PROBEFAHRT


## Zwei Spalten mit vier Schildern (0-3, 4-7), oben das Auto (8), unten rechts die Knöpfe (9-11)
static func _garage_step(sel: int, dir: Vector2i) -> int:
	if sel == 8:
		return 0 if dir.y > 0 else 8
	if sel > 8:
		if dir.x < 0:
			return 3
		return 7 if sel == 9 and dir.y < 0 else clampi(sel + dir.y, 9, 11)
	if dir.x != 0:
		return sel % 4 + (4 if dir.x > 0 else 0)
	if sel % 4 == 0 and dir.y < 0:
		return 8
	return 9 if sel % 4 == 3 and dir.y > 0 else sel + dir.y


func _next_car(step: int) -> void:
	var list: Array = Kit.CARS.keys().filter(func(k: String) -> bool: return not Kit.CARS[k].has("drift"))
	_car = list[posmod(list.find(_car) + step, list.size())]
	pages.menu._confirm = ""
	if Career.cars.has(_car):
		Career.car = _car
		Career.save()
	_show(Career.kit(false, "", _car))


## Nicht gekaufte Farbe wieder vergessen
func _reset_pick() -> void:
	var sel: int = pages.menu.sel
	_pick = Career.look_of(LOOKS[sel][0]) if sel < LOOKS.size() else ""
	_show(Career.kit())


func _try(part: String, pick: String) -> void:
	_pick = pick
	var kit := Career.kit()
	kit.look[part] = pick
	_show(kit)


## Mausklicks auf Farbfelder und Pfeile; true = erledigt
func click(page: String, m: Vector2) -> bool:
	var sel: int = pages.menu.sel
	if page == "GARAGE" and rect(page, 8).has_point(m):
		pages.menu.sel = 8
		if m.x < 180.0 or m.x > 300.0:
			_next_car(-1 if m.x < 180.0 else 1)
			return true
	elif page == "LOOK" and sel < LOOKS.size():
		var part: String = LOOKS[sel][0]
		var list := Look.picks(part, Career.car)
		for i in list.size():
			if _pick_rect(part, i).grow(2).has_point(m):
				_try(part, list[i])
				return true
	return false


## Maus über einem anderen Schild
func hovered(page: String) -> void:
	if page == "LOOK":
		_reset_pick()


func activate(page: String, item: String) -> void:
	var menu: Node = pages.menu
	var sure: bool = menu._confirm == item
	menu._confirm = ""
	match page:
		"GARAGE":
			match item:
				"KARTE": back(page)
				"OPTIK": menu._go(menu.Page.LOOK)
				"AUTO":
					if Career.cars.has(_car):
						_next_car(1)
					elif Career.money < int(Kit.CARS[_car].price):
						pages.note = "DAS GELD REICHT NICHT"
					elif not sure:
						menu._confirm = item
					else:
						Career.buy_car(_car)
						_show(Career.kit())
				"ALLES REPARIEREN": _repair(Rally.PARTS)
				_: _use_part(CALLS[menu.sel], sure)
		"LOOK":
			if item == "FERTIG":
				back(page)
			elif not Career.set_look(LOOKS[menu.sel][0], _pick):
				pages.note = "DAS GELD REICHT NICHT"
			else:
				_show(Career.kit())
		"TIRES":
			if item == "PROBEFAHRT":
				Career.start_test(pages.rally, pages.loaner, pages.sponsor, _tires)
				menu.test_requested.emit()
				return
			if item != "ZUM START":
				_tires = Kit.TIRES.keys()[menu.sel]
				menu._move(4 - menu.sel)
				return
			if _before_start:
				Career.start(pages.rally, pages.loaner, pages.sponsor, _tires)
			else:
				Career.choose_tires(_tires)
			menu.rally_leg_requested.emit()


## Kaputt: reparieren. Heil: nächste Stufe, nach Rückfrage.
func _use_part(c: Array, sure: bool) -> void:
	if c[2] != "" and Career.repair_cost(c[2]) > 0:
		_repair([c[2]])
	elif c[1] != "" and Career.upgrade_price(c[1]) > 0:
		if Career.upgrade_price(c[1]) > Career.money:
			pages.note = "DAS GELD REICHT NICHT"
		elif not sure:
			pages.menu._confirm = c[0]
		else:
			Career.upgrade(c[1])
			_show(Career.kit())


func _repair(parts: Array) -> void:
	for q: String in parts:
		if Career.repair_cost(q) > 0 and not Career.repair(q):
			pages.note = "DAS GELD REICHT NICHT"
	_show(Career.kit())


func back(page: String) -> void:
	var menu: Node = pages.menu
	match page:
		"GARAGE": menu._go(menu.Page.REGION)
		"LOOK": menu._go(menu.Page.GARAGE, 9)
		"TIRES":
			if _before_start:
				menu._go(menu.Page.ENTRY, 2)
			else:
				menu.menu_requested.emit()


# --- Zeichnen -----------------------------------------------------------------

func paint(p: PixelCanvas, page: String) -> void:
	match page:
		"GARAGE": _paint_garage(p)
		"LOOK": _paint_look(p)
		_: _paint_tires(p)


func _head(p: PixelCanvas, title: String) -> void:
	p.box(0, 0, 480, 30, p.INK)
	p.box(0, 30, 480, 5, p.RED)
	p.box(0, 35, 480, 3, p.YELLOW)
	p.box(0, 38, 480, 1, p.WHITE)
	p.text(title, 12, 8, 2, p.WHITE)
	pages.money(p, Career.money_text(Career.money), 468, 12, 1, p.WHITE)
	p.box(0, 196, 480, 74, p.INK)
	p.box(0, 196, 480, 2, p.YELLOW)


## Schild mit Linie zur Stelle am Auto
func _call(p: PixelCanvas, r: Rect2, on: bool, title: String, sub: String, c: Color, at: Vector3, car: String) -> void:
	var shape: Dictionary = Kit.CARS[car].shape
	var to := Room.spot(at * (shape.signs as Vector3) + Vector3.UP * float(shape.get("eye", 0.0)))
	var from := Vector2(r.end.x if r.position.x < 240 else r.position.x, r.position.y + 13)
	p.line(from, to, 1, p.YELLOW if on else p.WHITE)
	p.box(to.x - 2, to.y - 2, 5, 5, p.YELLOW if on else p.WHITE)
	if on:
		p.box(r.position.x - 2, r.position.y - 2, r.size.x + 4, r.size.y + 4, p.YELLOW)
	p.box(r.position.x, r.position.y, r.size.x, r.size.y, p.INK)
	p.box(r.position.x, r.position.y, 3, r.size.y, c)
	p.text(title, int(r.position.x) + 8, int(r.position.y) + (4 if r.size.y > 25.0 else 3), 1, p.WHITE)
	p.text(sub, int(r.position.x) + 8, int(r.end.y) - 11, 1, c)


func _paint_garage(p: PixelCanvas) -> void:
	var menu: Node = pages.menu
	var own := Career.cars.has(_car)
	var kit := Career.kit(false, "", _car)
	_head(p, "GARAGE")
	if own:
		for i in CALLS.size():
			var c: Array = CALLS[i]
			var cost := Career.repair_cost(c[2]) if c[2] != "" else 0
			var sub := "HEIL"
			var col := p.GREEN
			if cost > 0:
				sub = "SCHADEN " + Career.money_text(cost)
				col = p.RED if Career.damage_of(c[2]) >= Career.HEAVY else p.ORANGE
			elif c[1] != "":
				var n := Kit.level(kit, c[1])
				sub = "STUFE %d" % n
				col = p.GREEN if n == Kit.MAX_LEVEL else p.GREY
			var at: Vector3 = c[3]
			if Kit.CARS[_car].shape.hood[2] and c[0] in ["MOTOR", "TURBO"]:   # Mittelmotor
				at = Vector3(0.62, 0.36, 0.95) if c[0] == "MOTOR" else Vector3(0.75, 0.26, 1.45)
			_call(p, rect("GARAGE", i), i == menu.sel, c[0], sub, col, at, _car)
	var on: bool = menu.sel == 8
	p.text("< " + Kit.CARS[_car].title + " >", 240, 8, 2, p.YELLOW if on else p.WHITE, false, 1)
	_garage_text(p, own)
	# Werte; bei der nächsten Stufe grün dazu, rot weg
	var now := Kit.bars(kit)
	var then := now
	if own and menu.sel < 8 and CALLS[menu.sel][1] != "" and _next_level(CALLS[menu.sel]):
		var more := kit.duplicate(true)
		more.levels[CALLS[menu.sel][1]] = Kit.level(kit, CALLS[menu.sel][1]) + 1
		then = Kit.bars(more)
	for i in Kit.BARS.size():
		var y := 205 + i * 12
		p.text(Kit.BARS[i], 172, y, 1, p.GREY)
		for k in Kit.BAR_MAX:
			var c: Color = p.WHITE if k < mini(now[i], then[i]) else (p.GREEN if k < then[i] else (p.RED if k < now[i] else pages.menu_off()))
			p.box(244 + k * 10, y, 8, 6, c)
	pages._button(p, "GARAGE", 9)
	pages._button(p, "GARAGE", 10, "" if Career.repair_total() > 0 else "ALLES HEIL")
	pages._button(p, "GARAGE", 11)


func _next_level(c: Array) -> bool:
	return Career.upgrade_price(c[1]) > 0 and (c[2] == "" or Career.repair_cost(c[2]) == 0)


## Links unten: was das gewählte Schild tut und kostet
func _garage_text(p: PixelCanvas, own: bool) -> void:
	var sel: int = pages.menu.sel
	var title := ""
	var lines := []
	var cost := 0
	var verb := "KAUFEN"
	if sel < 8 and own:
		var c: Array = CALLS[sel]
		title = c[0]
		if c[2] != "" and Career.repair_cost(c[2]) > 0:
			cost = Career.repair_cost(c[2])
			lines = ["MUSS REPARIERT WERDEN", ""]
			verb = "REPARIEREN"
		elif c[1] != "" and Career.upgrade_price(c[1]) > 0:
			cost = Career.upgrade_price(c[1])
			title += " STUFE %d" % (Kit.level(Career.kit(), c[1]) + 1)
			lines = Kit.PARTS[c[1]].text
		else:
			lines = ["VOLL AUSGEBAUT" if c[1] != "" else "ALLES IN ORDNUNG", ""]
	elif sel == 8:
		title = Kit.CARS[_car].title
		lines = Kit.CARS[_car].text
		cost = 0 if own else int(Kit.CARS[_car].price)
	elif sel == 9:
		title = "OPTIK"
		lines = ["LACK, FELGEN, FLÜGEL,", "TACHO UND INNENRAUM"]
	elif sel == 10:
		cost = Career.repair_total()
		title = "REPARATUR"
		lines = ["ALLES AUF EINMAL" if cost > 0 else "DAS AUTO IST HEIL", ""]
		verb = "REPARIEREN"
	else:
		title = "KARTE"
		lines = ["ZURÜCK ZU DEN RALLYES", ""]
	p.text(title, 12, 204, 2 if PixelCanvas.text_width(title, 2) < 154 else 1, p.YELLOW)
	p.text(lines[0], 12, 222, 1, p.WHITE)
	p.text(lines[1], 12, 233, 1, p.WHITE)
	if cost > 0:
		pages.money(p, Career.money_text(cost), 12, 246, 1, p.WHITE if cost <= Career.money else p.RED, false)
	if pages.note != "":
		p.text(pages.note, 12, 258, 1, p.ORANGE)
	elif pages.menu._confirm != "":
		p.text("SICHER? NOCHMAL DRÜCKEN", 12, 258, 1, p.RED)
	elif cost > 0:
		p.text(Controls.ok() + ": " + verb, 12, 258, 1, p.GREY)
	elif sel == 8:
		p.text("LINKS/RECHTS: AUTO", 12, 258, 1, p.GREY)


func _pick_rect(part: String, i: int) -> Rect2:
	if Look.PARTS[part].has("color"):
		return Rect2(14 + i * 27, 224, 22, 17)
	return Rect2(12 + (i % 5) * 69, 221 + (i / 5) * 18, 67, 13)


func _paint_look(p: PixelCanvas) -> void:
	var sel: int = pages.menu.sel
	_head(p, "OPTIK")
	p.text(Kit.CARS[Career.car].title, 240, 8, 2, p.YELLOW, false, 1)
	for i in LOOKS.size():
		var part: String = LOOKS[i][0]
		var v: String = _pick if i == sel else Career.look_of(part)
		var at: Vector3 = LOOKS[i][1]
		if part == "wing" and v in ["bürzel", "lamellen", "finne", "ohne"]:   # Heckscheibe statt Flügel
			at = Vector3(-0.5, 0.25, 1.95) if v == "bürzel" else Vector3(-0.4, 0.58, 1.0)
		var c: Color = p.GREY
		if Look.PARTS[part].has("color"):
			c = Look.color(v if v != "wagenfarbe" else Career.look_of("body"))
		_call(p, rect("LOOK", i), i == sel, Look.PARTS[part].title, v.to_upper(), c.lightened(0.4) if c.get_luminance() < 0.42 else c, at, Career.car)
	if sel < LOOKS.size():
		_paint_picks(p, LOOKS[sel][0])
	else:
		p.text("NUR FÜRS AUGE", 12, 204, 2, p.YELLOW)
		p.text("MACHT DAS AUTO NICHT SCHNELLER", 12, 224, 1, p.WHITE)
	pages._button(p, "LOOK", LOOKS.size())


## Streifen unten: alle Möglichkeiten des gewählten Teils, grün unterstrichen = gehört dir
func _paint_picks(p: PixelCanvas, part: String) -> void:
	var def: Dictionary = Look.PARTS[part]
	p.text(def.title, 12, 202, 2, p.YELLOW)
	p.text(_pick.to_upper(), 22 + PixelCanvas.text_width(def.title, 2), 206, 1, p.WHITE)
	var list := Look.picks(part, Career.car)
	for i in list.size():
		var r := _pick_rect(part, i)
		var on: bool = list[i] == _pick
		if on:
			p.box(r.position.x - 2, r.position.y - 2, r.size.x + 4, r.size.y + 4, p.YELLOW)
			p.box(r.position.x - 1, r.position.y - 1, r.size.x + 2, r.size.y + 2, p.INK)
		if not def.has("color"):
			p.box(r.position.x, r.position.y, r.size.x, r.size.y, PANEL)
			p.text(String(list[i]).to_upper(), int(r.get_center().x), int(r.position.y) + 2, 1, p.YELLOW if on else p.WHITE, false, 1)
		elif list[i] == "wagenfarbe":
			p.box(r.position.x, r.position.y, r.size.x, r.size.y, Look.color(Career.look_of("body")))
			p.box(r.position.x + 3, r.position.y + 5, r.size.x - 6, 7, p.INK)
			p.text("WIE", int(r.get_center().x), int(r.position.y) + 5, 1, p.WHITE, false, 1)
		else:
			p.box(r.position.x, r.position.y, r.size.x, r.size.y, Look.color(list[i]))
		if Career.look_price(part, list[i]) == 0:
			p.box(r.position.x, r.end.y + 1, r.size.x, 2, p.GREEN)
	if part == "dial":
		Dials.rpm(p, Vector2(240, 118), _pick, 0.66, 0.91, "4", 128)
		Dials.boost(p, Vector2(168, 144), _pick, 0.6, 0.8)
	elif part == "room":   # Vorschau in der Mitte, dahinter das Auto
		_shot = load("res://assets/cockpits/%s.png" % Look.room_of(Career.car, {"room": _pick}))
		p.box(131, 58, 218, 124, p.INK)
		p.g.draw_texture_rect(_shot, Rect2(133, 60, 214, 120), false)
	var cost := Career.look_price(part, _pick)
	if cost > 0:
		pages.money(p, Career.money_text(cost), 468, 206, 1, p.WHITE if cost <= Career.money else p.RED)
	var ok := Controls.ok() + ": "
	var hint := "SCHON AM AUTO" if _pick == Career.look_of(part) else ok + ("KAUFEN" if cost > 0 else "NEHMEN, GEHÖRT DIR SCHON")
	if part == "stripe" and not Career.look_of("design") in ["streifen", "blitz", "zweifarbig", "diagonal"]:
		hint += "   NUR AM FLÜGEL ZU SEHEN"
	p.text(pages.note if pages.note != "" else "LINKS/RECHTS: WÄHLEN   " + hint, 12, 259, 1, p.ORANGE if pages.note != "" else p.GREY)


# --- Reifen -------------------------------------------------------------------

static func shares(id: String) -> Dictionary:
	if not _shares.has(id):
		var def: Dictionary = Stages.get_def(id)
		var sum := {"asphalt": 0.0, "gravel": 0.0, "mud": 0.0, "sand": 0.0, "planks": 0.0, "ice": 0.0, "ash": 0.0, "piste": 0.0, "fels": 0.0, "salz": 0.0}
		var all := 0.0
		for e: Array in def.layout:
			var own: String = e[4] if e.size() > 4 else ""
			sum[own if sum.has(own) else ("asphalt" if e[2] == "snow" else e[2])] += float(e[0])
			all += float(e[0])
		for k: String in sum:
			sum[k] /= all
		sum["km"] = def.length_km
		_shares[id] = sum
	return _shares[id]


func _rally() -> String:
	return pages.rally if _before_start else String(Career.event.rally)


func _paint_tires(p: PixelCanvas) -> void:
	var id := _rally()
	var def: Dictionary = Career.RALLIES[id]
	var from := 0 if _before_start else Rally.legs.size()
	var to: int = def.legs.size()
	for n: int in def.service:
		if n > from:
			to = mini(to, n)
	p.box(0, 0, 480, 270, Color(0.05, 0.05, 0.07, 0.55))
	FlipBoard._plate(p, Rect2i(38, 6, 404, 142), p.INK)
	FlipBoard._plate(p, Rect2i(40, 8, 400, 138), PANEL)
	p.text(def.title, 50, 14, 2, p.YELLOW)
	var x := 428
	var north: bool = int(def.get("region", 0)) == 3
	var only_used: bool = int(def.get("region", 0)) >= 3
	for k: String in ["salz", "fels", "piste", "ash", "ice", "planks", "sand", "mud", "gravel", "asphalt"]:
		if def.legs.all(func(l: Array) -> bool: return shares(l[0])[k] < 0.01) and (only_used or not k in ["mud", "gravel", "asphalt"]):
			continue
		var word: String = "SCHNEE" if north and k == "asphalt" else GROUND_NAMES[k]
		x -= PixelCanvas.text_width(word, 1)
		p.text(word, x, 18, 1, p.GREY)
		p.box(x - 10, 18, 7, 7, SNOW_ROAD if north and k == "asphalt" else GROUND[k])
		x -= 20
	var y := 33
	var pitch := mini((113 - 12 * def.service.size()) / def.legs.size(), 27)   # fünf Etappen rücken zusammen
	for i in def.legs.size():
		if i > 0 and i in def.service:
			p.box(48, y, 384, 10, p.RED)
			p.text("SERVICE, REIFENWECHSEL", 240, y + 2, 1, p.WHITE, false, 1)
			y += 12 if pitch < 27 else 13
		_leg(p, i, def.legs[i], y, pitch - (3 if pitch >= 20 else 2), i < from, i >= from and i < to)
		y += pitch
	for i in 4:
		_tire(p, i)
	for i in range(4, items("TIRES").size()):
		pages._button(p, "TIRES", i)
	# Urteil über den angewählten Reifen für die Etappen bis zum nächsten Service
	var sort: String = Kit.TIRES.keys()[pages.menu.sel] if pages.menu.sel < 4 else _tires
	for i in range(from, to):
		var f := _fit(p, sort, def.legs[i])
		var at := 234 + (i - from) * 10 if to - from > 2 else 236 + (i - from) * 12 + (6 if to - from == 1 else 0)
		p.text("WP%d" % (i + 1), 40, at, 1, p.WHITE, true)
		p.text(f[0], 66, at, 1, f[1], true)
	p.text(Kit.TIRES[sort].text, 240, 262, 1, p.WHITE, true, 1)


func _leg(p: PixelCanvas, i: int, l: Array, y: int, high: int, done: bool, now: bool) -> void:
	var s := shares(l[0])
	p.box(48, y, 384, high, ROW)
	if now:
		p.box(48, y, 3, high, p.YELLOW)
	var c := p.GREY if done else p.WHITE
	y -= (24 - high) / 2   # die Zeile ist für 24 Punkte gezeichnet
	p.text("WP%d" % (i + 1), 56, y + 9, 1, p.GREY)
	p.text(Stages.title(l[0]), 80, y + (5 if high >= 20 else 9), 2 if high >= 20 else 1, c)
	p.text("%s KM" % s.km, 272, y + 9, 1, p.GREY, false, 2)
	var x := 278.0
	for k: String in GROUND:
		var w := roundf(48.0 * s[k])
		var tint: Color = SNOW_ROAD if k == "asphalt" and Career.region_of(_rally()) == 3 else GROUND[k]
		p.box(x, y + 7, w, 10, tint.darkened(0.5) if done else tint)
		x += w
	if done:
		p.text("GEFAHREN", 426, y + 9, 1, p.GREY, false, 2)
		return
	var f := Career.forecast(l)
	_weather(p, f[1], 334, y + 5)
	p.text(f[0], 428, y + 9, 1, p.WHITE, false, 2)


static func _weather(p: PixelCanvas, k: String, x: int, y: int) -> void:
	if k in ["sommer", "wechsel", "klar", "hitze"]:
		p.box(x + 5, y + 3, 6, 8, p.YELLOW)
		p.box(x + 4, y + 4, 8, 6, p.YELLOW)
		for q: Vector2i in [Vector2i(7, 0), Vector2i(7, 12), Vector2i(1, 6), Vector2i(13, 6), Vector2i(3, 2), Vector2i(12, 2), Vector2i(3, 11), Vector2i(12, 11)]:
			p.box(x + q.x, y + q.y, 2, 2, p.YELLOW)
	if k == "wind":
		for i in 3:
			p.box(x + (i % 2) * 3, y + 3 + i * 4, 11 - i, 2, p.WHITE)
			p.box(x + (i % 2) * 3 + 10 - i, y + 1 + i * 4, 2, 2, p.WHITE)
	elif k in ["sternnacht", "nachtsturm"]:   # Mond und Sterne, dazu vielleicht fliegender Sand
		p.box(x + 4, y + 2, 6, 9, p.WHITE)
		p.box(x + 2, y + 4, 9, 5, p.WHITE)
		p.box(x + 6, y + 2, 6, 6, ROW)
		for q: Vector2i in [Vector2i(13, 1), Vector2i(1, 1), Vector2i(14, 9)] if k == "sternnacht" else []:
			p.box(x + q.x, y + q.y, 1, 1, p.YELLOW)
		for i in 3 if k == "nachtsturm" else 0:
			p.box(x + 1 + (i % 2) * 4, y + 11 + i * 2 - (i / 2) * 2, 7, 1, GROUND["piste"])
	elif k == "sandsturm":
		for i in 5:
			p.box(x + (i * 5) % 7, y + 1 + i * 3, 10 - (i % 2) * 2, 2, GROUND["piste"] if i % 2 == 0 else GROUND["sand"])
	elif k in ["abend", "abendrot"]:   # Sonne am Horizont
		p.box(x + 4, y + 4, 8, 6, Color("ff9a4a"))
		p.box(x + 6, y + 2, 4, 2, Color("ff9a4a"))
		p.box(x, y + 10, 16, 2, p.GREY)
	elif k == "polar":   # Mond und Polarlicht
		p.box(x + 5, y + 5, 6, 9, p.WHITE)
		p.box(x + 3, y + 7, 9, 5, p.WHITE)
		p.box(x + 7, y + 5, 6, 6, ROW)
		for i in 5:
			p.box(x + i * 3, y + [2, 0, 1, 2, 0][i], 3, 3, p.GREEN)
	elif k == "nacht":   # Mond und Regen
		p.box(x + 5, y, 6, 9, p.YELLOW)
		p.box(x + 3, y + 2, 9, 5, p.YELLOW)
		p.box(x + 7, y, 6, 6, ROW)
		for i in 3:
			p.box(x + 3 + i * 4, y + 11, 1, 3, p.BLUE)
	elif k == "nebel":
		for i in 4:
			p.box(x + (i % 2) * 3, y + 2 + i * 3, 13, 2, p.GREY)
	elif not k in ["sommer", "klar", "hitze"]:
		p.box(x + 1, y + 6, 14, 4, p.GREY)
		p.box(x + 4, y + 3, 7, 4, p.GREY)
		p.box(x + 2, y + 5, 11, 3, p.GREY)
		if k == "regen":
			for i in 3:
				p.box(x + 3 + i * 4, y + 11, 1, 3, p.BLUE)
		elif k in ["winter", "wehen"]:
			for i in 3:
				p.box(x + 2 + i * 5, y + 11 + i % 2, 2, 2, p.WHITE)


func _tire(p: PixelCanvas, i: int) -> void:
	var sort: String = Kit.TIRES.keys()[i]
	var r := rect("TIRES", i)
	var on: bool = i == pages.menu.sel
	var mine := sort == _tires
	p.box(r.position.x - 2, r.position.y - 2, r.size.x + 4, r.size.y + 4, p.YELLOW if on else (p.WHITE if mine else p.INK))
	p.box(r.position.x, r.position.y, r.size.x, r.size.y, PANEL)
	p.text(Kit.TIRES[sort].title, int(r.get_center().x), int(r.position.y) + 4, 1, p.YELLOW if on or mine else p.WHITE, false, 1)
	_tread(p, int(r.position.x) + 7, int(r.position.y) + 19, sort)
	if _before_start:
		var times := Career.test_times(pages.rally, pages.loaner)
		if times.has(sort):   # grün = bisher schnellster Reifen
			p.box(r.position.x, r.position.y - 12, r.size.x, 10, p.INK)
			p.text("PROBE " + Leaderboard.format_ms(times[sort]), int(r.get_center().x), int(r.position.y) - 10, 1,
				p.GREEN if times.size() > 1 and int(times[sort]) == times.values().min() else p.WHITE, false, 1)
	# Untergrund beim Namen, Balken grün, gelb oder rot
	for k in 4:
		var region := Career.region_of(_rally())
		var ground: String = (["piste", "fels", "salz", "tiefsand"] if region == 4 else (["snow", "ice", "ash", "gravel"] if region == 3 else ["asphalt", "gravel", "mud", "sand" if region == 1 else "snow"]))[k]
		var y := int(r.position.y) + 15 + k * 15
		var n := _stars(sort, ground)
		var c: Color = p.RED if n <= 2 else (p.YELLOW if n == 3 else p.GREEN)
		p.text(GROUND_NAMES.get(ground, "SCHNEE"), int(r.position.x) + 41, y, 1, p.WHITE)
		for q in 5:
			p.box(r.position.x + 41 + q * 10, y + 8, 9, 4, c if q < n else pages.menu_off())


## 1 bis 5, trocken und nass gemittelt
static func _stars(sort: String, ground: String) -> int:
	var grip: Dictionary = Kit.TIRES[sort].grip
	var g := (float(grip.get(ground, 1.0)) + float(grip.get(ground + "_wet", grip.get(ground, 1.0)))) * 0.5
	if ground in ["snow", "ice"]:   # ohne Spikes geht dort wenig
		return 5 if sort == "spikes" else (1 if sort == "asphalt" else 2)
	return clampi(roundi((g - 0.74) / 0.075), 1, 5)


## Wie gut passt der Reifen zur Etappe laut Vorhersage: [Wort, Farbe]
static func _fit(p: PixelCanvas, sort: String, l: Array) -> Array:
	var s := shares(l[0])
	var white: bool = l[1] == "winter" or l[1] in Stages.NORTH
	var wet := "" if l[1] in ["sommer", "wind"] or l[1] in Stages.DESERT or white else "_wet"
	var mine := 0.0
	var best := 0.0
	for t: String in Kit.TIRES:
		var g := 0.0
		for k: String in GROUND:
			g += s[k] * float(Kit.TIRES[t].grip.get(UNDER_SNOW.get(k, k) if white else k + wet, 1.0))
		best = maxf(best, g)
		if t == sort:
			mine = g
	if mine > best - 0.012:
		return ["PASST SUPER", p.GREEN]
	return ["PASST GUT", p.GREEN] if mine > best - 0.035 else (["GEHT SO", p.YELLOW] if mine > best - 0.1 else ["PASST NICHT", p.RED])


## Reifen von vorn mit Profil, 26x44
static func _tread(p: PixelCanvas, x: int, y: int, sort: String) -> void:
	const LIGHT := Color("7a7f8a")
	p.box(x + 2, y, 22, 46, p.INK)
	p.box(x, y + 3, 26, 40, p.INK)
	match sort:
		"schotter":
			for j in 6:
				for i in 3:
					p.box(x + 2 + i * 8, y + 2 + j * 7 + (i % 2) * 3, 6, 4, LIGHT)
		"matsch":
			for j in 4:
				p.box(x, y + 3 + j * 11, 11, 5, LIGHT)
				p.box(x + 15, y + 8 + j * 11 - (3 if j == 3 else 0), 11, 5, LIGHT)
		"asphalt":
			p.box(x + 2, y + 2, 22, 42, Color("3a3c44"))
			p.box(x + 8, y + 1, 2, 44, p.INK)
			p.box(x + 16, y + 1, 2, 44, p.INK)
		"spikes":
			for j in 7:
				for i in 4:
					p.box(x + 3 + i * 6 + (j % 2) * 2, y + 3 + j * 6, 2, 2, p.WHITE)

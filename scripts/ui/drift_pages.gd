extends RefCounted
## Menüseiten des Drift-Modus: vor dem Start und das Ergebnis danach. Gezeichnet auf dem Band von main_menu.gd.

const Drift := preload("res://scripts/core/drift.gd")
const Tracks := preload("res://scripts/track/drift_tracks.gd")
const PixelCanvas := preload("res://scripts/ui/pixel_canvas.gd")
const ARROWS_Y := 68

static var track := "d_kirsch"       ## gewählte Strecke, bleibt über den Szenenwechsel erhalten


## Nächste Strecke in der Reihenfolge leicht, mittel, schwer
static func step(dir: int) -> void:
	var list: Array = Tracks.LIST.keys()
	track = list[posmod(list.find(track) + dir, list.size())]


## Pfeil links oder rechts neben dem Namen getroffen? -1, 1 oder 0
static func arrow_at(m: Vector2) -> int:
	if m.y < ARROWS_Y - 34 or m.y > ARROWS_Y + 18:
		return 0
	return -1 if m.x < 120.0 else (1 if m.x < 262.0 else 0)


static func paint_start(menu: CanvasLayer, p: PixelCanvas) -> void:
	var e: Dictionary = Tracks.LIST[track]
	var nr: int = Tracks.LIST.keys().find(track)
	p.text("DRIFT", 16, 10, 3, p.WHITE)
	p.text("<", 16, ARROWS_Y, 2, p.WHITE)
	p.text("STRECKE %d/%d" % [nr + 1, Tracks.LIST.size()], 34, ARROWS_Y + 4, 1, p.WHITE)
	p.text(">", 112, ARROWS_Y, 2, p.WHITE)
	p.text(e.title, 16, 36, 2, p.YELLOW)
	p.text("%s KM   %d RUNDEN" % [Tracks.data(track).length_km, Tracks.LAPS], 16, 55, 1, p.WHITE)
	p.text(e.level, 122, 55, 1, {"LEICHT": p.GREEN, "MITTEL": p.YELLOW, "SCHWER": p.RED}[e.level])
	p.text("PUNKTE GIBT ES FÜR TEMPO UND WINKEL.", 16, 97, 1, p.GREY)
	p.text("GELBES FELD: DOPPELT", 16, 108, 1, p.GREY)
	p.text("NASE AN DIE KEGEL: EXTRA", 16, 119, 1, p.GREY)
	p.text("NICHT ABSETZEN: BIS ZU MAL 5", 16, 130, 1, p.GREY)
	p.text("360 OHNE ANZUSTOSSEN: %d EXTRA" % Drift.TURN_BONUS, 16, 141, 1, p.GREY)
	_list(p, Drift.runs(track), 155, -1, 2)
	_map(p, Rect2(154, 151, 30, 46))
	for i in menu._items().size():
		menu._item(p, i, menu._rally_y(i), 150)


static func paint_end(menu: CanvasLayer, p: PixelCanvas) -> void:
	var s: Drift = menu.drift
	var id: String = s._track.stage_id
	p.text(Tracks.LIST[id].title, 16, 16, 2, p.WHITE)
	p.text(Drift.dots(s.total), 16, 38, 4, p.YELLOW)
	if s.place == 0:
		p.text("NEUER REKORD" if s.record > 0 else "ERSTER LAUF", 16, 70, 1, p.GREEN)
	elif s.record > 0:
		p.text("REKORD " + Drift.dots(s.record), 16, 70, 1, p.GREY)
	if s.online_place > 0:
		p.text("ONLINE PLATZ %d" % s.online_place, 16, 79, 1, p.GREEN)
	p.text(Drift.grade(s.total, float(s._track.lap)), 176, 38, 7, p.RED)
	var all: int = s._track.def.corners.size() * int(s._track.laps)
	for r: Array in [["BESTER DRIFT", Drift.dots(s.best_drift)], ["ZONEN", "%d/%d" % [s.zones_hit, all]], ["SCHEITEL", "%d/%d" % [s.clips_hit, all]]]:
		var y: int = 93 + 13 * ["BESTER DRIFT", "ZONEN", "SCHEITEL"].find(r[0])
		p.text(r[0], 16, y, 1, p.GREY)
		p.text(r[1], 150, y, 1, p.WHITE, false, 2)
	_list(p, Drift.runs(id), 140, s.place)
	for i in menu._items().size():
		menu._item(p, i, menu._rally_y(i), 160)


static func _map(p: PixelCanvas, r: Rect2) -> void:
	var pts := Tracks.outline(track)
	var box := Rect2(pts[0], Vector2.ZERO)
	for q in pts:
		box = box.expand(q)
	var s := minf(r.size.x / box.size.x, r.size.y / box.size.y)
	var from := r.position + (r.size - box.size * s) * 0.5
	for k in pts.size():
		p.line((from + (pts[k] - box.position) * s).round(), (from + (pts[(k + 1) % pts.size()] - box.position) * s).round(), 2.0, p.WHITE)
	var start := (from + (Vector2.ZERO - box.position) * s).round()
	p.box(start.x - 1, start.y - 1, 3, 3, p.RED)


static func _list(p: PixelCanvas, runs: Array, y: int, own: int, rows := 4) -> void:
	p.text("DEINE BESTEN LÄUFE" if not runs.is_empty() else "NOCH NICHT GEFAHREN", 16, y, 1, p.WHITE)
	for k in mini(runs.size(), rows):
		var c := p.YELLOW if k == own else p.GREY
		p.text(str(k + 1), 16, y + 13 + k * 11, 1, c)
		p.text(Drift.dots(int(runs[k].points)), 84, y + 13 + k * 11, 1, c, false, 2)
		var day := String(runs[k].get("date", "")).split("-")
		if day.size() == 3:
			p.text("%s.%s." % [day[2], day[1]], 150, y + 13 + k * 11, 1, c, false, 2)

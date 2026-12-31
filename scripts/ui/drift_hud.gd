extends RefCounted
## Anzeige im Drift-Modus: links oben Gesamtpunkte und Runde, rechts oben die Strecke, in der Mitte der laufende Drift.
## Werte kommen aus core/drift.gd. Gezeichnet im 480x270-Raster des HUD.

const Drift := preload("res://scripts/core/drift.gd")
const PixelCanvas := preload("res://scripts/ui/pixel_canvas.gd")
const MAP := Rect2(404, 14, 62, 100)
const MAP_INSIDE := Vector2(-392, 60)   ## vom Fahrersitz aus hängt rechts oben der Spiegel, dann rückt sie nach links

var _shape: Array[Vector2i] = []     ## Rundkurs auf der kleinen Karte
var _zones: Array[bool] = []
var _lap := 0.0


func paint(p: PixelCanvas, score: Drift, track: Node3D, car: Node3D, timer: StageTimer) -> void:
	_paint_total(p, score, track, timer)
	_paint_map(p, track, car)
	if timer.state == StageTimer.State.READY:
		p.text("QUER ÜBER DIE GELBEN FELDER,", 240, 112, 1, p.WHITE, true, 1)
		p.text("NASE NAH AN DIE KEGEL", 240, 124, 1, p.WHITE, true, 1)
		return
	if timer.state == StageTimer.State.FINISHED:
		_notes(p, score, 60)
		return
	_paint_counter(p, score)


func _paint_total(p: PixelCanvas, score: Drift, track: Node3D, timer: StageTimer) -> void:
	p.text(Drift.dots(score.total), 9, 9, 3, p.YELLOW if score.finished else p.WHITE, true)
	var ahead: bool = score.record > 0 and score.total > score.record
	p.text("NEUER REKORD" if ahead else ("REKORD " + Drift.dots(score.record) if score.record > 0 else "NOCH KEIN REKORD"), 9, 35, 1, p.GREEN if ahead else p.GREY, true)
	if timer.state != StageTimer.State.FINISHED:
		p.text("RUNDE %d/%d" % [track.lap_at(track._lap_hint), track.laps], 9, 48, 2, p.YELLOW, true)


func _paint_map(p: PixelCanvas, track: Node3D, car: Node3D) -> void:
	if _lap != track.lap:
		_lap = track.lap
		_shape.clear()
		_zones.clear()
		var box := Rect2(Vector2(track.points[0].x, track.points[0].z), Vector2.ZERO)
		for k in int(_lap):
			box = box.expand(Vector2(track.points[k].x, track.points[k].z))
		var s := minf(MAP.size.x / box.size.x, MAP.size.y / box.size.y)
		var from := MAP.position + Vector2(MAP.size.x - box.size.x * s, 0.0)
		for k in range(0, int(_lap), 9):
			var q := Vector2(track.points[k].x, track.points[k].z)
			_shape.append(Vector2i((from + (q - box.position) * s).round()))
			_zones.append(track.def.corners.any(func(z: Dictionary) -> bool: return k > float(z.apex) - 8.0 and k < float(z.to)))
	var n := _shape.size()
	var o := MAP_INSIDE if car.in_cockpit() else Vector2.ZERO
	for k in n:
		p.line(o + Vector2(_shape[k]), o + Vector2(_shape[(k + 1) % n]), 5.0, p.INK)
	for k in n:
		p.line(o + Vector2(_shape[k]), o + Vector2(_shape[(k + 1) % n]), 2.0, p.YELLOW if _zones[k] else p.WHITE)
	var d := fposmod(float(track.project_distance(car.global_position)), _lap) / 9.0
	var at := o + Vector2(_shape[int(d) % n]).lerp(Vector2(_shape[(int(d) + 1) % n]), fposmod(d, 1.0)).round()
	p.box(at.x - 4, at.y - 4, 9, 9, p.INK)
	p.box(at.x - 3, at.y - 3, 7, 7, p.RED)


func _heat(score: Drift) -> Color:
	return PixelCanvas.YELLOW if score.in_zone else [PixelCanvas.WHITE, PixelCanvas.WHITE, PixelCanvas.WHITE, PixelCanvas.ORANGE, PixelCanvas.ORANGE, PixelCanvas.RED][score.chain]


func _notes(p: PixelCanvas, score: Drift, y: int) -> void:
	for k in range(score.notes.size() - 1, -1, -1):
		var e: Dictionary = score.notes[k]
		if e.t < 0.35 and fmod(e.t, 0.12) < 0.05:   # flackert aus
			continue
		var c: Color = (p.YELLOW if e.text == "ZONE" else p.GREEN) if e.good else p.RED
		var sum := "%s%s" % ["+" if e.points > 0 else "", Drift.dots(e.points)]
		if e.text == "360":
			p.text("360!", 240, y, 3, p.YELLOW, true, 1)
			p.text(sum, 240, y + 25, 1, c, true, 1)
			y += 38
		elif e.points == 0 or e.text.begins_with("SCHEITEL"):   # Kleinigkeiten in einer Zeile
			p.text(e.text + (" " + sum if e.points != 0 else ""), 240, y, 1, c, true, 1)
			y += 13
		else:
			p.text(sum, 240, y, 2, c, true, 1)
			p.text(e.text, 240, y + 18, 1, c, true, 1)
			y += 31


## Restzeit beim Umsetzen: Balken, der zur Mitte zusammenläuft. Beim Drehen füllt er sich, bis der 360 voll ist
func _hold_bar(p: PixelCanvas, score: Drift, y: int, w: int) -> void:
	var f := clampf(score.hold / Drift.HOLD, 0.0, 1.0)
	p.box(240 - w / 2 - 2, y - 2, w + 4, 7, p.INK)
	if score.spinning:
		p.box(240 - w / 2, y, roundf(w * clampf(absf(score.turned) / Drift.FULL_TURN, 0.0, 1.0)), 3, p.YELLOW)
		return
	var half := roundf(w * 0.5 * f)
	p.box(240 - half, y, half * 2, 3, p.WHITE if f > 0.99 else (p.YELLOW if f > 0.4 else p.RED))


## Laufender Drift: große Zahl oben in der Mitte, Faktor daneben, darunter die Restzeit
func _paint_counter(p: PixelCanvas, score: Drift) -> void:
	if score.is_running():
		var words := Drift.dots(roundi(score.running))
		var w := PixelCanvas.text_width(words, 4)
		p.text(words, 240, 14, 4, _heat(score), true, 1)
		p.text("X%d" % score.chain, 240 + w / 2 + 10, 14, 2, p.YELLOW, true)
		if score.in_zone:
			p.text("ZONE X2", 240 - w / 2 - 10, 14, 1, p.YELLOW, true, 2)
		_hold_bar(p, score, 49, 110)
	_notes(p, score, 62)

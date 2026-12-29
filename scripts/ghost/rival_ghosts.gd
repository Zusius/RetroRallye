extends Node
## Ghosts anderer Spieler aus der Online-Bestenliste, höchstens MAX zugleich.
## Kind von ghost_system.gd, das auch den Takt gibt. Die Namen zeichnet hud.gd (tags()).

const GhostCar := preload("res://scripts/ghost/ghost_car.gd")
const GhostRun := preload("res://scripts/ghost/ghost_run.gd")
const Online := preload("res://scripts/save/online.gd")

const MAX := 3
const CLOSE_ALPHA := 0.3            ## so blass wird ein Gegner, der im eigenen Auto steckt
## Eigene Farbe je Auto; Blau bleibt der eigene Ghost
const COLORS := [Color("ff9d3c"), Color("7fe06a"), Color("d58bff")]

var shown := false                  ## Einstellung GEGNER
var _stage := ""
var _own_ms := -1
var _list: Array[Dictionary] = []   ## {name, time_ms, run, car, color, fade}
var _next: Array[Dictionary] = []   ## fertig geladen, kommt bei nächster Gelegenheit auf die Strecke
var _fresh := false                 ## _next ist noch nicht übernommen
var _wanted := 0                    ## Nummer der letzten Anfrage, ältere Antworten verfallen
var _running := false


func _ready() -> void:
	Online.of(get_tree()).board_loaded.connect(_on_board)


## Bestenliste holen und die passenden Gegner laden. own_ms = eigene Bestzeit, -1 = noch keine.
func load_for(stage: String, own_ms: int) -> void:
	_own_ms = own_ms
	if stage != _stage:
		_stage = stage
		_take([])
	_wanted += 1
	if shown:
		Online.of(get_tree()).load_board(stage)


## Die nächsten vor mir, langsamster zuerst; ist da niemand mehr, die direkt dahinter.
## Ohne eigene Zeit die langsamsten der Liste: Die Schnellsten wären sofort außer Sicht.
static func choose(entries: Array, own_ms: int) -> Array:
	var ahead := []
	var behind := []
	for e: Dictionary in entries:
		if e.get("me", false) == true:
			continue
		if own_ms < 0 or int(e.time_ms) <= own_ms:
			ahead.push_front(e)
		else:
			behind.append(e)
	return (ahead + behind).slice(0, MAX)


func _on_board(stage: String) -> void:
	if stage != _stage or not shown:
		return
	var online := Online.of(get_tree())
	var picked := choose(online.boards[stage].get("entries", []), _own_ms)
	if picked.is_empty() and online.boards[stage].has("error"):
		return   # keine Verbindung: die bisherigen fahren weiter mit
	_wanted += 1
	var ask := _wanted
	var got := {}
	var left := [picked.size()]
	if picked.is_empty():
		_take([])
	for i in picked.size():
		var e: Dictionary = picked[i]
		online.load_ghost(stage, e, func(run: GhostRun) -> void:
			if ask != _wanted or not is_inside_tree():
				return
			if run:
				got[i] = {"name": str(e.name), "time_ms": int(e.time_ms), "run": run}
			left[0] -= 1
			if left[0] == 0:
				var list: Array[Dictionary] = []
				for k in picked.size():
					if got.has(k):
						list.append(got[k])
				_take(list))


func _take(list: Array[Dictionary]) -> void:
	_next = list
	_fresh = true
	if not _running or _list.is_empty():
		_swap()


## Neue Gegner auf die Strecke stellen, vorhandene Autos weiterbenutzen.
func _swap() -> void:
	_fresh = false
	var cars := _list.map(func(r: Dictionary) -> Node3D: return r.car)
	_list = []
	for r in _next:
		var i := _list.size()
		var car: Node3D = cars.pop_front() if not cars.is_empty() else _build()
		if car == null:
			break
		car.set_tint(COLORS[i])
		_list.append({"name": r.name, "time_ms": r.time_ms, "run": r.run, "car": car, "color": COLORS[i], "fade": 1.0})
		r.run.pose(car, 0.0)
		car.reset_physics_interpolation()
	for car: Node3D in cars:
		car.queue_free()
	apply_alpha()


func _build() -> Node3D:
	var world: Node3D = get_parent().ghost_world()
	if world == null:
		return null
	var car := GhostCar.new()
	if not car.build_from_scene(load(get_parent().DEFAULT_CAR_SCENE)):
		car.free()
		return null
	car.name = "Rival"
	car.fade_near_start = 8.5   # nicht zwischen Kamera und eigenem Auto stehen
	car.fade_near_end = 5.0
	world.add_child(car)
	return car


func to_start() -> void:
	_running = false
	if _fresh:
		_swap()
	for r in _list:
		r.fade = 1.0
		r.run.pose(r.car, 0.0)
		r.car.reset_physics_interpolation()
	apply_alpha()


func start() -> void:
	_running = true


## tick = Lauf-Tick des Spielers; läuft nach dessen Ziel weiter, bis jeder angekommen ist.
func update(tick: float, delta: float, fade_time: float) -> void:
	for r in _list:
		if r.fade <= 0.0:
			continue
		var last: float = r.run.last_tick()
		if tick >= last:
			r.fade = maxf(0.0, r.fade - delta / maxf(fade_time, 0.01))
			apply_alpha()
		r.run.pose(r.car, minf(tick, last))


func build_splits(track: Node, steps: int) -> void:
	for r in _list:
		r.run.build_split(track, steps)


func update_fade(cam: Camera3D, player: Node3D) -> void:
	for r in _list:
		var close := 1.0
		if is_instance_valid(player):
			close = clampf(remap(player.global_position.distance_to(r.car.global_position), 2.0, 7.0, CLOSE_ALPHA, 1.0), CLOSE_ALPHA, 1.0)
		r.car.set_alpha_scale(r.fade * close if get_parent().rivals_visible() else 0.0)
		r.car.update_fade(cam)


func apply_alpha() -> void:
	var on: bool = get_parent().rivals_visible()
	for r in _list:
		r.car.set_alpha_scale(r.fade if on else 0.0)


## Für das HUD: alle Gegner, die gerade mitfahren
func tags() -> Array[Dictionary]:
	return _list.filter(func(r: Dictionary) -> bool: return r.fade > 0.0) if get_parent().rivals_visible() else ([] as Array[Dictionary])

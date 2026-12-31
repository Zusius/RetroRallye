extends Node
## Wurzel des Spiels: Spielablauf fuer den Vertical Slice.
##
## - Haengt Controller-Rueckmeldung (haptics.gd) sowie, falls vorhanden,
##   Beifahrer und Ghost-System zur Laufzeit an.
## - Merkt sich laufend die letzte gueltige Stelle auf der Strecke.
## - reset_car kurz  -> zurueck auf die Strecke (+5 s Strafe im Lauf, Schaden bleibt);
##   vor dem Start ohne Strafe auf den Spawn.
## - reset_car 1 s halten oder restart_stage -> Neustart der Etappe.
## - Rallye (rally.gd): kein Neustart, Schaden bleibt, nach dem Ziel Zwischenstand. Vor einem
##   Service rollt man hinter dem Ziel direkt weiter ins Teamzelt.
## - Hauptmenue (Auto steht als Kulisse im Wald) und Pause, siehe main_menu.gd.
## Einziger Knoten, der reset_car/restart_stage auswertet (siehe CONTRACTS.md).

const CODRIVER_SCENE := "res://scenes/codriver/codriver.tscn"
const GATE_RUNUP := 38.0               ## so weit vor einem verpassten Tor geht es weiter (m)
## Bei diesem Wetter brennt das Licht; nasser Asphalt schluckt viel davon, Schnee und Sandsturm werfen es zurück
const LIGHTS := {"regen": 1.9, "nebel": 1.9, "nacht": 1.9, "sturm": 1.0, "polar": 1.0, "wehen": 1.0, "sandsturm": 1.0, "sternnacht": 1.4, "nachtsturm": 1.4, "hafennacht": 1.0}
const Checkpoints := preload("res://scripts/core/checkpoints.gd")
const GHOST_SCENE := "res://scenes/ghost/ghost_system.tscn"
const CAR_AUDIO_SCENE := "res://scenes/audio/car_audio.tscn"
const MainMenu := preload("res://scripts/ui/main_menu.gd")
const Settings := preload("res://scripts/core/settings.gd")
const Stages := preload("res://scripts/track/stages.gd")
const Rally := preload("res://scripts/core/rally.gd")
const Career := preload("res://scripts/core/career.gd")
const Online := preload("res://scripts/save/online.gd")
const Daily := preload("res://scripts/track/daily.gd")
const Kit := preload("res://scripts/car/car_kit.gd")
const Podium := preload("res://scripts/track/podium.gd")
const Press := preload("res://scripts/core/press.gd")
const ServiceShow := preload("res://scripts/track/service_show.gd")
const Music := preload("res://scripts/audio/music.gd")
const Drift := preload("res://scripts/core/drift.gd")
const RandomRally := preload("res://scripts/core/random_rally.gd")
const TimeTrial := preload("res://scripts/core/time_trial.gd")
## So lange sieht man in der Rallye das Auto im Heuballen, dann kommt der Zwischenstand (s).
const RALLY_FINISH_VIEW := 3.5
const WRECK_VIEW := 4.5            ## Hardcore: so lange sieht man das kaputte Auto, dann ist die Rallye vorbei
const SEA_TIME := 0.9              ## so lange schwimmt das Auto, bevor es zurückgesetzt wird (s)
## Nach der Probefahrt etwas länger, damit man noch einen Neustart halten kann
const TEST_FINISH_VIEW := 5.0
const DRIFT_FINISH_VIEW := 3.0
const ROOF_TIME := 1.2             ## Drift-Modus: so lange liegt das Auto auf dem Dach, dann steht es wieder auf der Strecke (s)

## false = direkt am Start stehen (Tests).
@export var start_in_menu: bool = true

## Strafe fuer Zuruecksetzen auf die Strecke (s).
@export var reset_penalty_sec: float = 5.0
## So lange reset_car halten fuer Neustart (s).
@export var restart_hold_time: float = 1.0
## Abstand der Streckenproben (s).
@export var sample_interval: float = 0.25
## Mindesttempo entlang der Strecke fuer eine gueltige Probe (m/s).
@export var min_forward_speed: float = 1.0
## Hoehe ueber der Fahrbahnmitte beim Absetzen (m) = Ruhelage auf den Federn.
## Zu niedrig: Das Auto springt hoch; zu hoch: Es faellt herunter.
@export var reset_height: float = 0.79
## Neigung in Ruhelage (Grad, Nase hoch).
@export var rest_pitch_deg: float = 1.3
## So viele Meter vor der letzten gueltigen Stelle wird zurueckgesetzt,
## damit man nicht direkt wieder am Abflugpunkt steht.
@export var reset_back_distance: float = 8.0

## 0..1 waehrend reset_car gehalten wird (fuer die HUD-Anzeige "NEUSTART...").
var restart_hold_progress: float = 0.0
## Letzte gueltige Lauflaenge auf der Strecke (m), -1 = keine.
var checkpoints: Checkpoints           ## Fahnentore an den Kehren
var last_valid_dist: float = -1.0
var sunk_t := 0.0                  ## Restzeit der Meldung im HUD
var _in_sea := 0.0
var _on_roof := 0.0
var _trail: Array[Transform3D] = []   ## freie Fahrt: die letzten sicheren Stellen, älteste zuerst

var _hold_time := 0.0
var _hold_active := false
var _hold_consumed := false
var _sample_accum := 0.0
var _menu: MainMenu
var _music: Music
var _menu_cam: Camera3D
var _menu_t := 0.0
var _view := MENU_VIEW.duplicate()      ## Kamera im Menü gerade
var _view_from := MENU_VIEW.duplicate()
var _view_to := MENU_VIEW
var _view_t := VIEW_TIME
var _show: ServiceShow            ## Reparatur läuft
var _press: Press                 ## nur auf Etappen der Karriere
var _drift: Drift                 ## Punktezähler, nur auf den Rennstrecken des Drift-Modus
var _podium: Podium               ## steht nur auf der Seite PODIUM
var _in_main_menu := false
var _rally_view := -1.0        ## Restzeit bis zum Zwischenstand, < 0 = aus
var _first_try := false          ## dieser Lauf ist der erste Versuch auf der Tagesstrecke
var _block_reset := false      ## bis die Tasten nach einem Menue losgelassen sind


func _ready() -> void:
	add_to_group("game_main")
	var haptics: Node = preload("res://scripts/core/haptics.gd").new()
	haptics.name = "Haptics"
	add_child(haptics)
	if not Drift.is_track(Stages.current):   # auf dem Rundkurs gibt es nichts anzusagen
		_add_optional_scene(CODRIVER_SCENE, "CoDriver")
	if (Stages.condition in Stages.HARD or Stages.condition in ["nacht", "polar", "wehen", "sandsturm", "nachtsturm"]) and has_node("CoDriver"):
		# Wenig Sicht: Kurven früher ansagen
		var cd := get_node("CoDriver")
		cd.lead_time *= 1.35
		cd.min_call_dist *= 1.6
	_add_optional_scene(GHOST_SCENE, "GhostSystem")
	_add_optional_scene(CAR_AUDIO_SCENE, "CarAudio")
	if _car():
		var splash: Node3D = preload("res://scripts/car/splash.gd").new()
		splash.name = "Splash"
		_car().add_child(splash)
		_car().set_lights(LIGHTS.has(Stages.condition), LIGHTS.get(Stages.condition, 1.0))
	if _car() and Drift.is_track(Stages.current):
		_drift = Drift.new()
		_drift.name = "Drift"
		add_child(_drift)
		_car().damage_enabled = false
		_car().add_child(preload("res://scripts/car/tire_fx.gd").new())
	if _car():
		_car().damage_changed.connect(_on_damage)
		if not _stage_kit().is_empty():
			_car().set_kit(_stage_kit())
	checkpoints = Checkpoints.new()
	checkpoints.name = "Checkpoints"
	checkpoints.missed.connect(_on_gate_missed)
	add_child(checkpoints)
	_setup_menu()
	if not Stages.autostart:
		Rally.load_state()
	var timer := get_tree().get_first_node_in_group("stage_timer")
	if timer:
		timer.run_started.connect(_on_run_started)
		timer.run_finished.connect(_on_run_finished.unbind(4))
	if _car() and Rally.career and Rally.driving and not Rally.service_due and _track() and timer:
		_press = Press.new()
		add_child(_press)
		_press.setup(_car(), _track(), timer)
	restart_stage()
	if Stages.autostart:   # Etappe im Menue gewechselt
		Stages.autostart = false
		start_stage()
	elif start_in_menu:
		open_main_menu()


func _add_optional_scene(path: String, node_name: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var ps := load(path) as PackedScene
	if ps == null:
		push_warning("Main: %s konnte nicht geladen werden." % path)
		return
	var n := ps.instantiate()
	n.name = node_name
	add_child(n)


func _process(delta: float) -> void:
	if _in_main_menu:
		_update_podium()
		if not is_instance_valid(_show):
			_update_menu_camera(delta)
		return
	if _rally_view >= 0.0:
		_rally_view -= delta
		if _rally_view < 0.0:
			if _drift:
				_show_drift()
			elif Rally.testing:
				_end_test()
			else:
				_show_standing()
			return
	if Rally.wrecked:   # Totalschaden: nichts mehr zu machen
		return
	if Input.is_action_just_pressed("pause") and not _block_reset:
		_open_pause()
		return
	_radio()
	if _block_reset:
		_block_reset = Input.is_action_pressed("restart_stage") or Input.is_action_pressed("reset_car") or Input.is_action_pressed("pause")
		return
	if Input.is_action_just_pressed("restart_stage") and not Rally.driving:
		_cancel_hold()
		restart_stage()

	# reset_car: Kurz-Druck erst beim Loslassen, Halten = Neustart.
	var pressed := Input.is_action_pressed("reset_car")
	if pressed:
		if not _hold_active:
			_hold_active = true
			_hold_consumed = false
			_hold_time = 0.0
		elif not _hold_consumed and not Rally.driving:   # Rallye: kein Neustart
			_hold_time += delta
		if not _hold_consumed and _hold_time >= restart_hold_time:
			_hold_consumed = true
			restart_stage()
	elif _hold_active:
		if not _hold_consumed:
			reset_to_track()
		_cancel_hold()
	restart_hold_progress = 0.0 if (_hold_consumed or not _hold_active) \
			else clampf(_hold_time / restart_hold_time, 0.0, 1.0)


## Musik beim Fahren umschalten: Steuerkreuz links/rechts = Playlist, hoch/runter = Lied (Tasten M und N)
func _radio() -> void:
	var list := int(Input.is_action_just_pressed("music_list_next")) - int(Input.is_action_just_pressed("music_list_prev"))
	var song := int(Input.is_action_just_pressed("music_song_next")) - int(Input.is_action_just_pressed("music_song_prev"))
	if list != 0:
		_music.step_list("drive", list)
		_menu.settings.save()
	elif song != 0:
		_music.step_song("drive", song)


func _physics_process(delta: float) -> void:
	var park := _service_park()
	if park and not _in_main_menu and Rally.driving and Rally.service_due and park.holds(_car()):
		_arrive_at_service(park)
		return
	_check_sea(delta)
	if _drift:
		_check_roof(delta)
	_sample_accum += delta
	if _sample_accum >= sample_interval:
		_sample_accum = 0.0
		_sample_track_position()


func _cancel_hold() -> void:
	_hold_active = false
	_hold_consumed = false
	_hold_time = 0.0
	restart_hold_progress = 0.0


# --- oeffentliche API -------------------------------------------------------

## Neustart der Etappe: Spawn, Zeit auf Bereit, Schaden repariert, Kulisse ueber run_reset.
func restart_stage() -> void:
	var car := _car()
	var spawn := get_tree().get_first_node_in_group("spawn_point") as Node3D
	if car == null or spawn == null:
		push_warning("Main: Auto oder SpawnPoint nicht gefunden.")
		return
	_rally_view = -1.0
	car.reset_to(_settled(spawn.global_transform))
	if car.has_method("repair_all"):
		if Rally.driving:
			car.set_damage_state(Rally.car_state)
		elif Rally.testing:
			car.set_damage_state(Career.test_state())
		else:
			car.repair_all()
	get_tree().call_group("stage_timer", "reset_run")
	if _service_park():
		_service_park().set_working(false)
	get_tree().call_group("chase_camera", "snap")
	last_valid_dist = _dist_of(spawn.global_position)
	_trail.clear()
	_sample_accum = 0.0


## Kurzes Zuruecksetzen: im Lauf auf die letzte gueltige Stelle (+Strafe),
## vor dem Start ohne Strafe auf den Spawn. Schaden bleibt.
func reset_to_track() -> void:
	var car := _car()
	if car == null:
		return
	var timer := get_tree().get_first_node_in_group("stage_timer")
	var timer_state := int(timer.get("state")) if timer and "state" in timer else -1
	if timer_state == StageTimer.State.READY:
		var spawn := get_tree().get_first_node_in_group("spawn_point") as Node3D
		if spawn:
			car.reset_to(_settled(spawn.global_transform))
			get_tree().call_group("chase_camera", "snap")
		return
	var xf: Variant = _track_reset_transform()
	if xf == null:
		var spawn := get_tree().get_first_node_in_group("spawn_point") as Node3D
		if spawn == null:
			return
		xf = _settled(spawn.global_transform)
	car.reset_to(xf)
	get_tree().call_group("chase_camera", "snap")
	if _drift:   # hier kostet es keine Zeit, nur den laufenden Drift
		_drift.lose("ZURÜCKGESETZT")
	elif timer_state == StageTimer.State.RUNNING and timer.has_method("add_penalty"):
		timer.add_penalty(Rally.HARD_RESET if Rally.is_hard() else reset_penalty_sec)
	_sample_accum = 0.0


## Küste: Im Meer geht es nach einem Moment zurück auf die Strecke, mit Strafe.
func _check_sea(delta: float) -> void:
	sunk_t = maxf(sunk_t - delta, 0.0)
	var t := _track()
	var car := _car()
	if _in_main_menu or car == null or t == null or not t.has_method("sunk") or not t.sunk(car.global_position):
		_in_sea = 0.0
		return
	_in_sea += delta
	if _in_sea > SEA_TIME:
		_in_sea = 0.0
		sunk_t = 2.5
		reset_to_track()


## Drift-Modus: Nach einem Überschlag geht es von allein weiter, der laufende Drift ist weg.
func _check_roof(delta: float) -> void:
	var car := _car()
	if _in_main_menu or car == null or car.global_basis.y.y > 0.35:
		_on_roof = 0.0
		return
	_on_roof += delta
	if _on_roof > ROOF_TIME:
		_on_roof = 0.0
		_drift.lose("ÜBERSCHLAGEN")
		reset_to_track()


## Kehre abgekürzt: wie Zurücksetzen (mit Strafe), aber bis vor das Tor.
func _on_gate_missed(gate_dist: float) -> void:
	last_valid_dist = gate_dist - GATE_RUNUP + reset_back_distance
	reset_to_track()


## Hauptmenue: Auto steht im Wald, HUD und Beifahrer sind aus.
func open_main_menu() -> void:
	get_tree().paused = false
	if Rally.on_stage:   # mitten in der Etappe aufgegeben
		if Rally.career:
			Career.abandon(_car().get_damage_state())
		else:
			Rally.clear()
	Rally.driving = false
	Rally.wrecked = false
	Rally.testing = false
	Career.test = {}
	_rally_view = -1.0
	if _car():
		_car().set_kit(Drift.KIT if _drift else {})
	restart_stage()
	_set_driving(false)
	_park_for_menu()
	var ghosts := get_node_or_null("GhostSystem")
	if ghosts:
		var old := []
		for id: String in ghosts.leaderboard.data.stages:
			_menu.boards[id] = ghosts.leaderboard.get_entries(id)
			if Daily.is_daily(id) and id != Daily.today_id() and id != Stages.current:
				old.append(id)
		ghosts.leaderboard.drop_ghosts(old)
		Rally.use_normal()
		Rally.best = ghosts.leaderboard.best_entry(Rally.run_id())
		_menu.board_stage = Stages.current if _drift else Stages.run_id(Stages.current, Stages.condition)
	Online.of(get_tree()).flush()
	_menu_t = 0.0
	_update_menu_camera(0.0)
	_menu_cam.make_current()
	_menu.open(MainMenu.Page.MAIN)


## Stellt das Auto als Kulisse an die schöne Stelle der Etappe.
func _park_for_menu() -> void:
	var t := _track()
	var car := _car()
	if t and car:
		var xf: Transform3D = t.global_transform * t.transform_at(t.def.menu_dist)
		xf.basis = xf.basis.orthonormalized()
		xf.origin += xf.basis.y * reset_height
		car.reset_to(_settled(xf))


func start_stage() -> void:
	if Rally.driving and Rally.service_due and _service_park():
		restart_stage()   # später weitergefahren: das Auto steht schon im Zelt
		get_tree().paused = false
		_arrive_at_service(_service_park())
		return
	_menu.close()
	get_tree().paused = false
	if not Rally.career or not Rally.driving:   # im Menü stand vielleicht ein anderes Auto da
		_car().set_kit(_stage_kit())
	_car().damage_scale = Rally.HARD_DAMAGE if Rally.is_hard() else 1.0
	_set_driving(true)
	get_tree().call_group("chase_camera", "make_current")
	restart_stage()
	_block_reset = true
	var ghosts := get_node_or_null("GhostSystem")
	if ghosts:
		ghosts.load_rivals()


## Auto für das, was gleich gefahren wird; leer = Falke im Serienzustand
func _stage_kit() -> Dictionary:
	if _drift:
		return Drift.KIT
	if Rally.testing:
		return Career.test_kit()
	if Rally.driving:
		if Rally.career:
			return Career.event_kit()
		return _own_room(TimeTrial.kit(Stages.current, Stages.condition) if Rally.random else {})
	return _own_room(TimeTrial.kit(Stages.current, Stages.condition))


## Der Innenraum aus der eigenen Garage gilt auch außerhalb der Karriere
static func _own_room(k: Dictionary) -> Dictionary:
	var room := Career.saved_room("falke")
	return k if room == "serie" else {"car": "falke", "tires": k.get("tires", ""), "look": {"room": room}}


func _on_stage_chosen(id: String, condition: String) -> void:
	Rally.use_normal()
	Rally.driving = false
	_load_stage(id, condition, (Daily.date_text(id) + "  " if Daily.is_daily(id) else "") + Stages.weather_word(condition))


## Drift-Modus: Rennstrecke laden, das Auto steht fest
func _on_drift_chosen(id: String) -> void:
	Rally.use_normal()
	Rally.driving = false
	_load_stage(id, Stages.DriftTracks.LIST[id].weather, "DRIFT")


## Nach der letzten Runde: Ergebnis zeigen
func _show_drift() -> void:
	_menu.drift = _drift
	_set_driving(false)
	_park_for_menu()
	_menu_t = 0.0
	_update_menu_camera(0.0)
	_menu_cam.make_current()
	_menu.open(MainMenu.Page.DRIFT_END)


## Andere Etappe: Szene neu laden, vorher ein Bild lang das Ladebild zeigen.
func _load_stage(id: String, condition: String, sub: String, with_service := false) -> void:
	if id == Stages.current and condition == Stages.condition and with_service == (_service_park() != null):
		start_stage()
		return
	_menu.show_loading(Stages.title(id), sub)
	for i in 3:
		await get_tree().process_frame
	Stages.current = id
	Stages.condition = condition
	Stages.with_service = with_service
	Stages.autostart = true
	get_tree().reload_current_scene()


# --- Rallye -----------------------------------------------------------------

## Nächster Abschnitt der Rallye. Steht noch ein Service an, geht es dort im Zelt weiter.
func _on_rally_leg() -> void:
	Rally.testing = false
	Rally.driving = true
	if Rally.service_due:
		Rally.leg = Rally.legs.size() - 1
		_load_stage(Rally.plan[Rally.leg][0], Rally.plan[Rally.leg][1], "SERVICE", true)
		return
	Rally.leg = Rally.legs.size()
	_load_stage(Rally.leg_id(), Rally.leg_condition(),
		"ETAPPE %d/%d  %s" % [Rally.leg + 1, Rally.plan.size(), Stages.weather_word(Rally.leg_condition())], Rally.service_after(Rally.leg))


## Probefahrt vor der Rallye. Danach geht es zurück zur Reifenwahl.
func _on_test_drive() -> void:
	Rally.driving = false
	_load_stage(Career.TEST_STAGE, Career.test_weather(), Kit.TIRES[Career.test.tires].title + "  " + Career.test_weather().to_upper())


func _end_test() -> void:
	Rally.testing = false
	_rally_view = -1.0
	get_tree().paused = false
	_set_driving(false)
	restart_stage()
	_park_for_menu()
	_menu.career.resume_test()
	_menu_t = 0.0
	_update_menu_camera(0.0)
	_menu_cam.make_current()
	_menu.open(MainMenu.Page.TIRES)


func _on_run_started() -> void:
	_car().reset_assists_used()
	# Tagesstrecke: der allererste Start zählt als erster Versuch, auch wenn er nicht im Ziel endet
	_first_try = Daily.is_daily(Stages.current) and not Daily.firsts().has(Stages.current)
	if _first_try:
		Daily.set_first(Stages.current, -1)
	if Rally.driving:
		Rally.begin_stage()


func _on_run_finished() -> void:
	var timer := get_tree().get_first_node_in_group("stage_timer") as StageTimer
	if _drift:
		_rally_view = DRIFT_FINISH_VIEW
		return
	if _first_try:
		_first_try = false
		Daily.set_first(Stages.current, roundi(timer.elapsed_seconds() * 1000.0))
	if Rally.testing:
		Career.finish_test(roundi(timer.elapsed_seconds() * 1000.0))
		_rally_view = TEST_FINISH_VIEW
		return
	if not Rally.driving or not Rally.on_stage:
		return
	var car := _car()
	Rally.finish_stage(roundi(timer.elapsed_seconds() * 1000.0), roundi(timer.penalty_seconds() * 1000.0),
		car.get_damage_state(), car.assists_used != Vector2.ZERO)
	if Rally.random and not Rally.career:
		var n := Rally.legs.size() - 1
		Rally.field.append(RandomRally.times(Rally.number, n, Rally.plan[n][0], Rally.plan[n][1], _track()))
		Rally.save()
	_menu.rally_place = -1
	if Rally.career:
		Career.note_damage()
		if _press:
			_press.finish()
		if Rally.finished():
			Career.settle()
	elif Rally.finished():
		var ghosts := get_node_or_null("GhostSystem")
		if ghosts and not Rally.random:
			var entry := Rally.entry(ghosts.player_name)
			_menu.rally_place = ghosts.leaderboard.add_entry(Rally.run_id(), entry)
			Online.of(get_tree()).submit(Rally.run_id(), entry)
		Rally.active = false
		DirAccess.remove_absolute(Rally.path)
	if not Rally.service_due:   # sonst erst ins Zelt, der Zwischenstand kommt nach der Reparatur
		_rally_view = RALLY_FINISH_VIEW


## Hardcore: Ist ein wichtiges Teil ganz kaputt, bleibt das Auto liegen und die Rallye ist vorbei
func _on_damage(damage: Dictionary) -> void:
	if not Rally.is_hard() or Rally.wrecked or not Rally.on_stage or _in_main_menu or not Rally.is_wreck(damage):
		return
	Rally.wreck()
	Rally.driving = true   # bis das Ergebnis kommt, sonst zählte der Lauf als Zeitjagd
	var car := _car()
	car.kill_engine()
	car.use_player_input = false
	car.input_throttle = 0.0
	car.input_brake = 0.0
	car.input_handbrake = 0.0
	_cancel_hold()
	_rally_view = WRECK_VIEW


func _service_park() -> Node3D:
	var t := _track()
	return t.service_park if t else null


## Auto steht in der Box: ordentlich hinstellen, Mannschaft ran, Service-Seite auf.
func _arrive_at_service(park: Node3D) -> void:
	var car := _car()
	Rally.car_state = car.get_damage_state()   # unterwegs kann noch etwas dazugekommen sein
	Rally.save()
	if Rally.career:
		Career.note_damage()
	var xf := park.global_transform
	xf.origin += xf.basis.y * reset_height
	car.reset_to(_settled(xf))
	park.set_working(true)
	car.set_lights(false)   # Licht aus, sonst blendet es die Mannschaft
	_set_driving(false)
	_menu_t = 0.0
	_update_menu_camera(0.0)
	_menu_cam.make_current()
	_menu.open(MainMenu.Page.SERVICE)


## Minuten sind verteilt: Reparatur zeigen, dann der Zwischenstand. Gespeichert wird sofort.
func _on_service(plan: Dictionary) -> void:
	var states := {}
	for p: String in ServiceShow.SHOTS:
		if int(plan.get(p, 0)) > 0:
			Rally.repair(p, plan[p])
			states[p] = Rally.car_state.duplicate(true)
	Rally.finish_service()
	if states.is_empty():
		_show_standing()
		return
	var car := _car()
	var park := _service_park()
	_show = ServiceShow.new()
	park.add_child(_show)
	_show.position = Vector3.UP * reset_height
	_show.part_done.connect(func(p: String) -> void: car.set_damage_state(states[p]))
	_show.finished.connect(func() -> void:
		car.set_damage_state(Rally.car_state)
		park.set_working(false)
		_show.queue_free()
		_menu_t = 0.0
		_show_standing(), CONNECT_ONE_SHOT)
	_show.begin(car, park, _menu_cam, plan)
	_menu.work = _show
	_menu.open(MainMenu.Page.WORK)


func _show_standing() -> void:
	_set_driving(false)
	if Rally.career:   # hier ist das Auto neben der Liste zu sehen
		var state: Dictionary = _car().get_damage_state()
		_park_for_menu()
		_car().set_damage_state(state)
		_update_menu_camera(0.0)
		_menu_cam.make_current()
	_menu.open(MainMenu.Page.STANDING)


# --- Menue ------------------------------------------------------------------

func _setup_menu() -> void:
	_menu = MainMenu.new()
	_menu.name = "MainMenu"
	_menu.settings = Settings.new()
	_menu.online = Online.of(get_tree())
	_music = Music.of(get_tree())   # läuft über den Wechsel der Etappe hinweg weiter
	_music.settings = _menu.settings
	_menu.music = _music
	add_child(_menu)
	_menu.start_requested.connect(_on_stage_chosen)
	_menu.drift_requested.connect(_on_drift_chosen)
	_menu.drift_shown.connect(func(on: bool) -> void: _car().set_kit(Drift.KIT if on or _drift else {}))
	_menu.rally_leg_requested.connect(_on_rally_leg)
	_menu.test_requested.connect(_on_test_drive)
	_menu.test_ended.connect(_end_test)
	_menu.service_requested.connect(_on_service)
	_menu.video_changed.connect(_apply_video)
	_menu.restart_requested.connect(start_stage)
	_menu.resume_requested.connect(_resume)
	_menu.menu_requested.connect(open_main_menu)
	_menu.career.preview_requested.connect(func(state: Dictionary, kit: Dictionary) -> void:
		_car().set_kit(kit)
		_car().set_damage_state(state))
	_menu.quit_requested.connect(get_tree().quit)
	_menu.volume_changed.connect(_on_volume_changed)
	_menu.assists_changed.connect(_apply_assists)
	_menu.codriver_changed.connect(_apply_codriver)
	_menu.name_changed.connect(_apply_name)
	_apply_name()
	_apply_assists()
	_apply_codriver()
	_apply_video()
	if has_node("CoDriver"):   # F4 schaltet beim Fahren um
		get_node("CoDriver").mode_changed.connect(func(m: String) -> void:
			_menu.settings.codriver = m
			_menu.settings.save())
	var cam := get_tree().get_first_node_in_group("chase_camera") as ChaseCamera
	if cam:   # die gewählte Kamera gilt auch auf der nächsten Etappe
		cam.set_mode(_menu.settings.view)
		cam.mode_changed.connect(func(m: int) -> void:
			_menu.settings.view = m
			_menu.settings.save())
	Input.joy_connection_changed.connect(_on_joy_changed)
	for pad in Input.get_connected_joypads():
		_log_pad(pad)
	_menu_cam = Camera3D.new()
	_menu_cam.name = "MenuCamera"
	_menu_cam.fov = 56.0
	_menu_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var car := _car()
	if car:
		car.get_parent().add_child(_menu_cam)


func _open_pause() -> void:
	_cancel_hold()
	get_tree().paused = true
	_menu.open(MainMenu.Page.PAUSE)


func _resume() -> void:
	_menu.close()
	get_tree().paused = false
	_block_reset = true


## Schaltet zwischen Fahren und Menuekulisse um.
func _set_driving(on: bool) -> void:
	_in_main_menu = not on
	_music.place = "drive" if on else "menu"
	_cancel_hold()
	var car := _car()
	if car:
		car.use_player_input = on
		car.input_throttle = 0.0
		car.input_brake = 0.0
		car.input_steer = 0.0
		car.input_handbrake = 0.0 if on else 1.0
	for path in ["HUDLayer", "CoDriver/NotesLayer", "GhostSystem/LeaderboardLayer"]:
		var l := get_node_or_null(path) as CanvasLayer
		if l:
			l.visible = on
	for n in ["CoDriver", "GhostSystem"]:
		var node := get_node_or_null(n)
		if node:
			node.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


## Siegerehrung auf- und abbauen; das echte Auto ist solange unsichtbar, seine Kopie steht oben
func _update_podium() -> void:
	var on := _menu.visible and _menu.page == MainMenu.Page.PODIUM and not Career.last.is_empty()
	if on == is_instance_valid(_podium):
		return
	var car := _car()
	car.visible = not on
	if not on:
		_podium.queue_free()
		_podium = null
		return
	_podium = Podium.new()
	car.get_parent().add_child(_podium)
	var b := car.global_basis
	var fwd := Vector3(-b.z.x, 0, -b.z.z).normalized()
	_podium.global_transform = Transform3D(Basis.looking_at(fwd), car.global_position - Vector3.UP * reset_height)
	_podium.build(Career.RALLIES[Career.last.rally].title, Career.last.board.slice(0, 3).filter(func(e: Dictionary) -> bool: return not e.out),
		Career.driver_cars(Career.region_of(Career.last.rally)), car.get_node("Visual"))


## Blick auf das Auto im Menü, das Auto steht immer rechts im Bild. Je Seite: Kamera [Winkel ums Auto (Grad, 0 = von vorn,
## 90 = von rechts), Abstand, Höhe], Blickpunkt [Winkel, Abstand, Höhe], Bildwinkel. Beim Wechsel schwenkt sie herum.
const MENU_VIEW := [25.6, 5.55, 0.75, 90.0, 1.7, 0.9, 56.0]
const VIEW_PLAY := [148.0, 5.7, 1.3, 234.0, 2.15, 0.8, 56.0]
const VIEW_SIDE := [108.0, 6.4, 0.65, 194.0, 2.15, 0.75, 54.0]
const MENU_VIEWS := {
	MainMenu.Page.PLAY: VIEW_PLAY, MainMenu.Page.RALLY: VIEW_PLAY, MainMenu.Page.DAILY: VIEW_PLAY,
	MainMenu.Page.GROUPS: VIEW_SIDE, MainMenu.Page.STAGES: VIEW_SIDE,
	MainMenu.Page.DRIFT: [40.0, 5.6, 0.55, 118.0, 1.75, 0.8, 56.0],
}
const VIEW_TIME := 0.9             ## so lange dauert der Schwenk (s)


## Langsam schwebend. delta = 0: ohne Schwenk gleich an die richtige Stelle.
func _update_menu_camera(delta: float) -> void:
	var car := _car()
	if car == null:
		return
	_menu_t += delta
	if is_instance_valid(_podium):
		_menu_cam.fov = Podium.FOV
		_menu_cam.global_position = _podium.to_global(Podium.EYE + Vector3(sin(_menu_t * 0.3) * 0.7, 0, 0))
		_menu_cam.look_at(_podium.to_global(Podium.AIM))
		return
	var b := car.global_basis
	var o := car.global_position - Vector3.UP * 0.7
	if _menu.page == MainMenu.Page.ENTRY:   # Auto in der Bildmitte
		_menu_cam.fov = 48.0
		_menu_cam.global_position = o + b.x * (3.3 + sin(_menu_t * 0.25) * 0.3) + Vector3.UP * 1.45 - b.z * 4.0
		_menu_cam.look_at(o + Vector3.UP * 0.7)
		return
	var to: Array = MENU_VIEWS.get(_menu.page, MENU_VIEW)
	if to != _view_to:
		_view_from = _view.duplicate()
		_view_to = to
		_view_t = 0.0
	_view_t = VIEW_TIME if delta <= 0.0 else _view_t + delta
	var k := smoothstep(0.0, 1.0, _view_t / VIEW_TIME)
	for i in _view.size():
		_view[i] = lerpf(_view_from[i], to[i], k)
	var eye: Vector3 = o + _around(b, _view[0] + sin(_menu_t * 0.25) * 5.0) * _view[1] + Vector3.UP * (_view[2] + sin(_menu_t * 0.17) * 0.12)
	# Steht unterwegs etwas im Weg (Mauer, Felswand), bleibt die Kamera davor
	var ray := PhysicsRayQueryParameters3D.create(o + Vector3.UP, eye, 1, [car.get_rid()])
	var hit := car.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		eye = hit.position.move_toward(ray.from, 0.3)
	_menu_cam.fov = _view[6]
	_menu_cam.global_position = eye
	_menu_cam.look_at(o + _around(b, _view[3]) * _view[4] + Vector3.UP * _view[5])


## Richtung vom Auto aus: 0 Grad = nach vorn, 90 = nach rechts
static func _around(b: Basis, degrees: float) -> Vector3:
	return -b.z * cos(deg_to_rad(degrees)) + b.x * sin(deg_to_rad(degrees))


func _apply_name() -> void:
	var ghosts := get_node_or_null("GhostSystem")
	if ghosts and _menu.settings.player != "":
		ghosts.player_name = _menu.settings.player


func _apply_assists() -> void:
	if _car():
		_car().set_assists(_menu.settings.assist("steering"), _menu.settings.assist("traction"))


func _apply_codriver() -> void:
	var cd := get_node_or_null("CoDriver")
	if cd and cd.mode != _menu.settings.codriver:
		cd.set_mode(_menu.settings.codriver, false)


func _apply_video() -> void:
	_menu.settings.apply_video(get_window(), get_node("GameView"))
	var ghosts := get_node_or_null("GhostSystem")
	if ghosts:
		ghosts.set_mode(_menu.settings.video.ghosts)


## F11: zwischen Fenster und Vollbild wechseln
func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and (event as InputEventKey).keycode == KEY_F11:
		_menu.settings.video.window = 0 if _menu.settings.video.window > 0 else 1
		_menu.settings.save()
		_apply_video()


## Nicht im Vordergrund: kein Ton
func _notification(what: int) -> void:
	if _menu == null:
		return
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_menu.settings.set_background(true)
	elif what == NOTIFICATION_WM_WINDOW_FOCUS_IN or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_menu.settings.set_background(false)


## Fürs Terminal: zeigt, ob das Spiel den Controller sieht und seine Belegung kennt.
func _log_pad(device: int) -> void:
	print("Controller %d: %s (%s)" % [device, Input.get_joy_name(device), "Belegung bekannt" if Input.is_joy_known(device) else "Belegung UNBEKANNT"])


## Controller weg, während man damit fährt: Pause statt ungebremst in den Baum.
func _on_joy_changed(device: int, connected: bool) -> void:
	if connected:
		_log_pad(device)
	if connected or _in_main_menu or get_tree().paused or _car() == null or _car().is_on_keyboard():
		return
	_open_pause()


## Hoerprobe: Der Beifahrer ist im Menue sonst still.
func _on_volume_changed(key: String) -> void:
	var cd := get_node_or_null("CoDriver")
	if key != "codriver" or cd == null:
		return
	var pl := _menu.get_node_or_null("Preview") as AudioStreamPlayer
	if pl == null:
		pl = AudioStreamPlayer.new()
		pl.name = "Preview"
		pl.bus = &"CoDriver"
		_menu.add_child(pl)
	if not pl.playing:
		pl.stream = cd.babble_for(0)
		pl.play()


# --- intern -----------------------------------------------------------------

func _car() -> RigidBody3D:
	return get_tree().get_first_node_in_group("player_car") as RigidBody3D


func _track() -> Node3D:
	var t := get_tree().get_first_node_in_group("track") as Node3D
	if t and t.has_method("transform_at") and t.has_method("project_distance"):
		return t
	return null


func _dist_of(world_pos: Vector3) -> float:
	var t := _track()
	return float(t.project_distance(world_pos)) if t else -1.0


## Auf ebener Strecke steht das Auto mit leicht angehobener Nase; so abgesetzt nickt es nicht.
func _settled(xf: Transform3D) -> Transform3D:
	return Transform3D(xf.basis * Basis(Vector3.RIGHT, deg_to_rad(rest_pitch_deg)), xf.origin)


func _track_reset_transform() -> Variant:
	var t := _track()
	if t == null or last_valid_dist < 0.0:
		return null
	if not _trail.is_empty():
		return _free_spot(t)
	var d := maxf(last_valid_dist - reset_back_distance, 0.0)
	if t.service_park:
		d = minf(d, float(t.def.service_at) - 25.0)   # an der Box vorbei: noch mal davor
	var xf: Transform3D = t.global_transform * t.transform_at(d)
	xf.basis = xf.basis.orthonormalized()
	xf.origin += xf.basis.y * reset_height
	return _settled(xf)


## Freie Fahrt: zurück an die Stelle von vor zwei Sekunden, Nase zum nächsten Wegpunkt
func _free_spot(t: Node3D) -> Transform3D:
	var at: Vector3 = _trail[0].origin
	_trail = [_trail[0]]
	var hit := _car().get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 25.0, at - Vector3.UP * 25.0, 1, [_car().get_rid()]))
	var up: Vector3 = hit.normal if not hit.is_empty() else Vector3.UP
	if not hit.is_empty():
		at = hit.position
	var to: Vector3 = t.to_global(checkpoints.goal()) - at
	to = (to - up * to.dot(up)).normalized()
	if not to.is_finite() or to.length() < 0.5:
		to = -_trail[0].basis.z
	return _settled(Transform3D(Basis.looking_at(to, up), at + up * reset_height))


## Merkt sich die letzten Stellen, an denen das Auto sicher stand oder fuhr (alle 0,25 s eine)
func _sample_free(car: RigidBody3D, t: Node3D) -> void:
	if car.linear_velocity.length() < 2.0 or car.global_basis.y.y < 0.82 or t.sunk(car.global_position):
		return
	_trail.append(car.global_transform)
	if _trail.size() > 8:
		_trail.pop_front()


## Merkt sich die Lauflaenge, wenn das Auto auf der Fahrbahn ist, Bodenkontakt
## hat und entlang der Strecke vorwaerts faehrt.
func _sample_track_position() -> void:
	var car := _car()
	var t := _track()
	if car == null or t == null:
		return
	if "is_grounded" in car and not bool(car.get("is_grounded")):
		return
	if t.def.has("free") and checkpoints.is_open():
		_sample_free(car, t)
		return
	var pos := car.global_position
	var d := float(t.project_distance(pos))
	var center: Transform3D = t.global_transform * t.transform_at(d)
	var fwd := -center.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var rel := pos - center.origin
	rel.y = 0.0
	var lateral := rel.length()
	var half_w := float(t.half_width_at(d)) if t.has_method("half_width_at") else 4.0
	if lateral >= half_w:
		return
	if car.linear_velocity.dot(fwd) < min_forward_speed:
		return
	last_valid_dist = d

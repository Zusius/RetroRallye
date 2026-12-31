extends RefCounted
## Rallye: sechs Etappen am Stück, die Zeiten werden addiert, der Schaden bleibt.
## Hält nur den Spielstand (statisch, übersteht den Wechsel der Etappe) und rechnet;
## Ablauf in main.gd, Seiten in main_menu.gd.
##
## Gespeichert wird nach jeder Etappe und jedem Service (user://rally.json). Beim
## Überfahren der Startlinie steht on_stage = true in der Datei: Wer dann abbricht oder
## das Spiel beendet, ist raus, sonst ließen sich schlechte Etappen wiederholen.

## Dieselbe Mechanik fährt auch die Rallyes der Karriere: career.gd stellt dafür plan, services
## und path um, use_normal() wieder zurück.
##
## Vor dem Start wählt man die Art (klassisch oder Zufall, siehe random_rally.gd) und die Regeln. Hardcore: Treffer
## zählen mehr, Zurücksetzen kostet doppelt, und wer ein Teil ganz zerstört (Karosserie ausgenommen), ist raus.

const Stages := preload("res://scripts/track/stages.gd")

const PATH := "user://rally.json"
const FORMAT := 1
## Kennung in der Bestenliste. Ändern sich Etappen oder Regeln, hochzählen.
const RUN := "rallye_1"
const RUN_HARD := RUN + "_hart"      ## dieselben Etappen mit Hardcore-Regeln, eigene Bestenliste
const HARD_DAMAGE := 1.3             ## Hardcore: so viel mehr Schaden macht jeder Treffer
const HARD_RESET := 10.0             ## Hardcore: Strafe fürs Zurücksetzen (s)
const WRECK := 0.995                 ## ab hier ist ein Teil hin
const LEGS := [["forstweg", "sommer"], ["moorpfad", "regen"], ["seestrasse", "winter"],
	["talrunde", "nebel"], ["talfahrt", "winter"], ["passstrasse", "sturm"]]
## Nach so vielen gefahrenen Etappen ist Service.
const SERVICE_AFTER := [2, 4]

const PARTS := ["steering", "engine", "suspension", "body"]
## Minuten für ein ganz kaputtes Teil. Jede Minute repariert ihren Anteil, Teile lassen
## sich also auch nur halb richten. Mehr als BUDGET Minuten gibt es nicht.
const FULL_MINUTES := {"steering": 14, "engine": 18, "suspension": 14, "body": 6}
const BUDGET := 12
const DAMAGE_MIN := 0.02             ## darunter gilt ein Teil als heil

static var path := PATH              ## Tests schreiben woanders hin
static var career := false           ## der Stand gehört zu einer Karriere-Rallye
static var plan: Array = LEGS        ## Etappen der gewählten Rallye
static var services: Array = SERVICE_AFTER
static var rival_legs: Array = []    ## Karriere: Zeiten des Rivalen je Etappe in ms, -1 = ausgefallen
static var driving := false          ## gerade läuft eine Etappe der Rallye (statt Zeitjagd)
static var random := false           ## Zufalls-Rallye statt der klassischen
static var hard := false             ## Hardcore-Regeln
static var number := 0               ## Nummer der Zufalls-Rallye
static var field: Array = []         ## Zufalls-Rallye: je Etappe die Zeiten der Gegner (ms)
static var wrecked := false          ## Totalschaden: Rallye vorbei, bis das Ergebnis weggeklickt ist
static var testing := false         ## Probefahrt der Karriere: keine Wertung, kein Schaden, der bleibt
static var test_best := -1           ## beste Zeit der Probefahrt in ms, -1 = noch keine
static var leg := 0                  ## Nummer der Etappe, die gerade gefahren wird (ab 0)
static var active := false           ## eine Rallye ist begonnen und noch nicht zu Ende
static var on_stage := false         ## Startlinie überfahren, Ziel noch nicht erreicht
static var service_due := false
static var legs: Array = []          ## je gefahrener Etappe {ms, penalty_ms}
static var service_ms: Array = []    ## Strafzeit je Service
static var car_state := {}           ## Schaden, siehe Car.get_damage_state()
static var assisted := false
static var best := {}                ## beste Rallye aus der Bestenliste ({} = noch keine)


## Von der Karriere zurück zur normalen Rallye
static func use_normal() -> void:
	if not career:
		return
	career = false
	wrecked = false
	services = SERVICE_AFTER
	rival_legs = []
	path = PATH
	load_state()


## Zeiten dieser Fahrt gehören nicht in die Bestenliste, Ghosts fahren nicht mit
static func off_board() -> bool:
	return driving or testing or Stages.DriftTracks.has(Stages.current)


## Kennung für die Bestenliste
static func run_id() -> String:
	return RUN_HARD if hard else RUN


## Gelten für diese Fahrt die Hardcore-Regeln?
static func is_hard() -> bool:
	return driving and hard and not career


static func is_wreck(damage: Dictionary) -> bool:
	return PARTS.any(func(p: String) -> bool: return p != "body" and float(damage.get(p, 0.0)) >= WRECK)


## Totalschaden: Die Rallye ist zu Ende, der Spielstand weg
static func wreck() -> void:
	clear()
	wrecked = true


static func start_new() -> void:
	active = true
	wrecked = false
	field = []
	on_stage = false
	service_due = false
	legs = []
	service_ms = []
	car_state = {}
	assisted = false
	save()


## Aufgegeben oder beendet: Spielstand weg.
static func clear() -> void:
	active = false
	driving = false
	on_stage = false
	service_due = false
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


static func leg_id() -> String:
	return plan[legs.size()][0]


static func leg_condition() -> String:
	return plan[legs.size()][1]


## Steht nach der Etappe i (ab 0) ein Service an?
static func service_after(i: int) -> bool:
	return i + 1 in services


static func leg_title(i: int) -> String:
	var name := Stages.title(plan[i][0])
	var sky := Stages.weather_word(plan[i][1])
	return name if name == sky else name + " " + sky   # NACHT UND STURM heißt schon die Strecke


static func finished() -> bool:
	return legs.size() >= plan.size()


static func begin_stage() -> void:
	on_stage = true
	save()


static func finish_stage(ms: int, penalty_ms: int, state: Dictionary, used_assists: bool) -> void:
	legs.append({"ms": ms, "penalty_ms": penalty_ms})
	car_state = state
	assisted = assisted or used_assists
	on_stage = false
	service_due = legs.size() in services
	save()


# --- Service ------------------------------------------------------------------

static func damage_of(part: String) -> float:
	return float(car_state.get("damage", {}).get(part, 0.0))


static func minutes_for(part: String) -> int:
	var d := damage_of(part)
	return 0 if d < DAMAGE_MIN else ceili(d * int(FULL_MINUTES[part]))


## work: Teil -> Minuten
static func minutes(work: Dictionary) -> int:
	var sum := 0
	for p: String in work:
		sum += int(work[p])
	return sum


## Schaden, der nach so vielen Minuten übrig bleibt
static func left_after(part: String, mins: int) -> float:
	if mins >= minutes_for(part):
		return 0.0
	return maxf(damage_of(part) - float(mins) / float(FULL_MINUTES[part]), 0.0)


static func repair(part: String, mins: int) -> void:
	if mins > 0:
		heal(car_state, part, left_after(part, mins))


## Schaden eines Teils auf left senken, samt Beulen, Lampen und schiefen Rädern
static func heal(state: Dictionary, part: String, left: float) -> void:
	var before := float(state.get("damage", {}).get(part, 0.0))
	if before <= 0.0:
		return
	var k := left / before
	state.damage[part] = left
	match part:
		"steering":
			if left == 0.0:
				state.pull = 0.0
		"suspension":
			state.corners = state.get("corners", [0.0, 0.0, 0.0, 0.0]).map(func(v: float) -> float: return v * k)
		"body":
			var dents: Dictionary = state.get("dents", {})
			for n: String in dents:
				dents[n] = dents[n].map(func(v: float) -> float: return v * k)
			if left == 0.0:
				state.dents = {}
				state.lamps = []


static func finish_service() -> void:
	service_ms.append(0)   # Feld aus der Zeit mit Strafsekunden, Bestenliste und Server kennen es
	service_due = false
	save()


# --- Zeiten -------------------------------------------------------------------

## Gesamtzeit nach n Etappen; Strafen aus einem Service zählen, sobald er vorbei ist.
static func total_after(n: int, leg_list: Array, extra: Array) -> int:
	var sum := 0
	for i in mini(n, leg_list.size()):
		sum += int(leg_list[i].ms)
	for k in extra.size():
		if n > int(services[k]) or leg_list.size() == n:
			sum += int(extra[k])
	return sum


static func total() -> int:
	return total_after(legs.size(), legs, service_ms)


static func has_best() -> bool:
	return not career and not random and (best.get("legs", []) as Array).size() == LEGS.size()


## Abstand zur besten Rallye nach gleich vielen Etappen (ms).
static func gap() -> int:
	return total() - total_after(legs.size(), best.legs, best.get("service_ms", []))


## Vergleichszeit im HUD; in der Karriere die des Rivalen
static func best_leg_ms(i: int) -> int:
	if career:
		return int(rival_legs[i]) if i < rival_legs.size() else -1
	return int(best.legs[i].ms) if has_best() and i < LEGS.size() else -1


static func penalty_total() -> int:
	var sum := 0
	for l: Dictionary in legs:
		sum += int(l.penalty_ms)
	for s: int in service_ms:
		sum += s
	return sum


## Eintrag für die Bestenliste (Leaderboard.add_entry).
static func entry(player: String) -> Dictionary:
	return {"name": player, "id": Leaderboard.make_id(), "time_ms": total(), "penalty_ms": penalty_total(),
		"assisted": assisted, "legs": legs.duplicate(true), "service_ms": service_ms.duplicate()}


# --- Speichern ----------------------------------------------------------------

static func save() -> void:
	Leaderboard.write_json_atomic(path, {"format": FORMAT, "run": RUN, "on_stage": on_stage,
		"service_due": service_due, "legs": legs, "service_ms": service_ms, "car": car_state,
		"assisted": assisted, "random": random, "hard": hard, "number": number, "plan": plan if random else [], "field": field}, "\t")


## Art und Regeln der gespeicherten Rallye. false = die Datei passt nicht
static func _take_kind(d: Dictionary) -> bool:
	random = d.get("random", false) == true
	hard = d.get("hard", false) == true
	number = int(d.get("number", 0))
	field = d.get("field", []) if d.get("field") is Array else []
	plan = LEGS
	if random:
		var saved: Variant = d.get("plan", [])
		if not saved is Array or saved.size() != 6 or not saved.all(func(l: Variant) -> bool: return l is Array and l.size() == 2):
			random = false
			return false
		plan = saved
	return true


## Beim Spielstart: begonnene Rallye laden. Mitten in einer Etappe beendet = vorbei.
static func load_state() -> void:
	driving = false
	active = false
	field = []
	if not career and not random:
		plan = LEGS
	if not FileAccess.file_exists(path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		clear()
		return
	var d: Dictionary = json.data
	if int(d.get("format", 0)) != FORMAT or d.get("run", "") != RUN or d.get("on_stage", true) \
			or not d.get("legs") is Array or not d.get("service_ms") is Array or not d.get("car") is Dictionary \
			or not career and not _take_kind(d) \
			or d.legs.size() >= plan.size():
		clear()
		return
	legs = []
	for l: Variant in d.legs:
		if not l is Dictionary or not l.has("ms"):
			clear()
			return
		legs.append({"ms": int(l.ms), "penalty_ms": int(l.get("penalty_ms", 0))})
	service_ms = d.service_ms.map(func(v: Variant) -> int: return int(v))
	car_state = d.car
	service_due = bool(d.get("service_due", false))
	assisted = bool(d.get("assisted", false))
	on_stage = false
	active = true

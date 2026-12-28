extends RefCounted
## Rallye: sechs Etappen am Stück, die Zeiten werden addiert, der Schaden bleibt.
## Hält nur den Spielstand (statisch, übersteht den Wechsel der Etappe) und rechnet;
## Ablauf in main.gd, Seiten in main_menu.gd.
##
## Gespeichert wird nach jeder Etappe und jedem Service (user://rally.json). Beim
## Überfahren der Startlinie steht on_stage = true in der Datei: Wer dann abbricht oder
## das Spiel beendet, ist raus, sonst ließen sich schlechte Etappen wiederholen.

const Stages := preload("res://scripts/track/stages.gd")

const PATH := "user://rally.json"
const FORMAT := 1
## Kennung in der Bestenliste. Ändern sich Etappen oder Regeln, hochzählen.
const RUN := "rallye_1"
const LEGS := [["forstweg", "sommer"], ["moorpfad", "regen"], ["seestrasse", "winter"],
	["talrunde", "nebel"], ["talfahrt", "winter"], ["passstrasse", "sturm"]]
## Nach so vielen gefahrenen Etappen ist Service.
const SERVICE_AFTER := [2, 4]

const PARTS := ["steering", "engine", "suspension", "body"]
## Minuten für ein ganz kaputtes Teil; weniger Schaden kostet anteilig weniger.
const FULL_MINUTES := {"steering": 10, "engine": 15, "suspension": 10, "body": 5}
const BUDGET := 20
const PENALTY_PER_MINUTE := 10       ## Strafsekunden je Minute über dem Budget
const DAMAGE_MIN := 0.02             ## darunter gilt ein Teil als heil

static var path := PATH              ## Tests schreiben woanders hin
static var driving := false          ## gerade läuft eine Etappe der Rallye (statt Zeitjagd)
static var leg := 0                  ## Nummer der Etappe, die gerade gefahren wird (ab 0)
static var active := false           ## eine Rallye ist begonnen und noch nicht zu Ende
static var on_stage := false         ## Startlinie überfahren, Ziel noch nicht erreicht
static var service_due := false
static var legs: Array = []          ## je gefahrener Etappe {ms, penalty_ms}
static var service_ms: Array = []    ## Strafzeit je Service
static var car_state := {}           ## Schaden, siehe Car.get_damage_state()
static var assisted := false
static var best := {}                ## beste Rallye aus der Bestenliste ({} = noch keine)


static func start_new() -> void:
	active = true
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
	return LEGS[legs.size()][0]


static func leg_condition() -> String:
	return LEGS[legs.size()][1]


## Zustand auf der Zufahrt zum Service: wie auf der Etappe davor.
static func service_condition() -> String:
	return LEGS[legs.size() - 1][1]


static func leg_title(i: int) -> String:
	return Stages.title(LEGS[i][0]) + " " + String(LEGS[i][1]).to_upper()


static func finished() -> bool:
	return legs.size() >= LEGS.size()


static func begin_stage() -> void:
	on_stage = true
	save()


static func finish_stage(ms: int, penalty_ms: int, state: Dictionary, used_assists: bool) -> void:
	legs.append({"ms": ms, "penalty_ms": penalty_ms})
	car_state = state
	assisted = assisted or used_assists
	on_stage = false
	service_due = legs.size() in SERVICE_AFTER
	save()


# --- Service ------------------------------------------------------------------

static func damage_of(part: String) -> float:
	return float(car_state.get("damage", {}).get(part, 0.0))


static func minutes_for(part: String) -> int:
	var d := damage_of(part)
	return 0 if d < DAMAGE_MIN else ceili(d * int(FULL_MINUTES[part]))


static func minutes(parts: Array) -> int:
	var sum := 0
	for p: String in parts:
		sum += minutes_for(p)
	return sum


static func service_penalty_ms(parts: Array) -> int:
	return maxi(0, minutes(parts) - BUDGET) * PENALTY_PER_MINUTE * 1000


static func do_service(parts: Array) -> void:
	service_ms.append(service_penalty_ms(parts))
	for p: String in parts:
		car_state.damage[p] = 0.0
		match p:
			"steering": car_state.pull = 0.0
			"suspension": car_state.corners = [0.0, 0.0, 0.0, 0.0]
			"body":
				car_state.dents = {}
				car_state.lamps = []
	service_due = false
	save()


# --- Zeiten -------------------------------------------------------------------

## Gesamtzeit nach n Etappen; Strafen aus einem Service zählen, sobald er vorbei ist.
static func total_after(n: int, leg_list: Array, services: Array) -> int:
	var sum := 0
	for i in mini(n, leg_list.size()):
		sum += int(leg_list[i].ms)
	for k in services.size():
		if n > int(SERVICE_AFTER[k]) or leg_list.size() == n:
			sum += int(services[k])
	return sum


static func total() -> int:
	return total_after(legs.size(), legs, service_ms)


static func has_best() -> bool:
	return (best.get("legs", []) as Array).size() == LEGS.size()


## Abstand zur besten Rallye nach gleich vielen Etappen (ms).
static func gap() -> int:
	return total() - total_after(legs.size(), best.legs, best.get("service_ms", []))


static func best_leg_ms(i: int) -> int:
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
		"assisted": assisted}, "\t")


## Beim Spielstart: begonnene Rallye laden. Mitten in einer Etappe beendet = vorbei.
static func load_state() -> void:
	driving = false
	active = false
	if not FileAccess.file_exists(path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		clear()
		return
	var d: Dictionary = json.data
	if int(d.get("format", 0)) != FORMAT or d.get("run", "") != RUN or d.get("on_stage", true) \
			or not d.get("legs") is Array or not d.get("service_ms") is Array or not d.get("car") is Dictionary \
			or d.legs.size() >= LEGS.size():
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

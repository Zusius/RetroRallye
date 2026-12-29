extends RefCounted
## Karriere: Ruf, Geld, Gegner, eigenes Auto. Hält nur den Stand (statisch, übersteht den
## Wechsel der Etappe) und rechnet. Eine laufende Karriere-Rallye fährt über rally.gd, das dafür
## einen eigenen Plan und eine eigene Datei bekommt; Seiten in ui/career_pages.gd.
##
## Gespeichert in user://career.json. Das Startgeld ist beim Losfahren weg. Wer aufgibt, bekommt
## nichts, behält den Schaden und kann neu antreten. Abgerechnet wird sofort nach der letzten Etappe.

const Rally := preload("res://scripts/core/rally.gd")

const PATH := "user://career.json"
const RALLY_PATH := "user://career_rally.json"
const FORMAT := 1
const START_MONEY := 1500

## Ruf-Punkte, ab denen das nächste Level beginnt
const LEVELS := [0, 8, 20, 34, 50]
const REGIONS := ["HEIMAT", "KÜSTE", "GEBIRGE", "NORDEN", "WÜSTE"]
const BUILT_REGIONS := 1

## legs wie in rally.gd, service = nach so vielen Etappen
const RALLIES := {
	"birkental": {"title": "BIRKENTAL", "km": 15, "fee": 400, "prize": 4500,
		"ground": "SCHOTTER, MATSCH, KEHREN", "text": "VON ALLEM ETWAS, AM ENDE BERGAUF",
		"legs": [["k_hirschwald", "sommer"], ["k_kaltenmoor", "regen"], ["k_adlerstieg", "sommer"]], "service": [2]},
	"seeufer": {"title": "SEEUFER", "km": 15, "fee": 300, "prize": 3800,
		"ground": "STRASSE, MATSCH, REGEN", "text": "ENGE UFERSTRASSE, VIEL WASSER",
		"legs": [["k_uferstrasse", "regen"], ["k_weihergrund", "sommer"], ["k_talblick", "regen"]], "service": [2]},
	"ackersprint": {"title": "ACKERSPRINT", "km": 15, "fee": 200, "prize": 3000,
		"ground": "STRASSE, SCHOTTER, TROCKEN", "text": "SCHNELL, GUT ZUM ANFANGEN",
		"legs": [["k_kornfeld", "sommer"], ["k_muehlgrund", "sommer"], ["k_lerchenhang", "sommer"]], "service": [2]},
}

## Zeit eines guten Fahrers in Sekunden im Zustand der Rallye: Mittel aus pace.gd und einer
## Testfahrt des Bots (geteilt durch 1,21). Neu messen, wenn sich Strecke oder Fahrverhalten ändern.
const PAR := {
	"k_hirschwald": 181.0, "k_kaltenmoor": 218.5, "k_adlerstieg": 188.7,
	"k_uferstrasse": 170.1, "k_weihergrund": 186.4, "k_talblick": 198.6,
	"k_kornfeld": 161.5, "k_muehlgrund": 182.7, "k_lerchenhang": 183.6,
}

## Name und Können (Vielfaches der PAR-Zeit). Der erste ist der Rivale.
const DRIVERS := [["M. KRANZ", 1.03], ["J. HOLM", 1.0], ["A. VETTER", 1.05], ["R. STAHL", 1.07], ["T. LINDE", 1.09],
	["K. OTTER", 1.11], ["E. MOOR", 1.13], ["L. BERG", 1.16], ["S. BRANDT", 1.19], ["H. NAGEL", 1.23], ["P. RABE", 1.28]]
const SPREAD := 0.013                ## Tagesform je Etappe
const TROUBLE := 0.08                ## Dreher oder Reifenschaden, kostet 8 bis 35 s
const DROP_OUT := 0.025              ## Ausfall je Etappe, trifft nie den Rivalen

const PRIZE_SHARE := [1.0, 0.67, 0.5, 0.38, 0.3, 0.24, 0.19, 0.15, 0.12, 0.1, 0.08, 0.06]
const POWER_PRIZE := 300             ## für den Sieg auf der letzten Etappe
const LOANER_SHARE := 0.5            ## Preisgeld mit dem Leihwagen

## Ziele der Sponsoren, siehe _sponsor_done()
const SPONSORS := [
	{"name": "ÖL-BRANDT", "goal": "UNTER DIE ERSTEN 5", "money": 500, "risk": 1},
	{"name": "REIFEN-OTTO", "goal": "OHNE SCHWEREN SCHADEN", "money": 800, "risk": 2},
	{"name": "TURBO-KING", "goal": "SCHNELLER ALS M. KRANZ", "money": 1500, "risk": 3},
]
const HEAVY := 0.45                  ## ab hier gilt ein Teil als schwer beschädigt

## Reparatur eines ganz kaputten Teils
const REPAIR := {"steering": 1000, "engine": 2200, "suspension": 1400, "body": 700}

static var path := PATH              ## Tests schreiben woanders hin
static var rally_path := RALLY_PATH
static var money := START_MONEY
static var results := {}             ## Rallye -> {place, points, runs}, jeweils das Beste
static var car_state := {}           ## Schaden am eigenen Auto
static var event := {}               ## laufende Rallye: {rally, loaner, sponsor, times, worst}
static var last := {}                ## letzte Abrechnung für den Kassenbon


# --- Stand --------------------------------------------------------------------

static func points() -> int:
	var sum := 0
	for id: String in results:
		sum += int(results[id].points)
	return sum


static func level() -> int:
	var n := 1
	while n < LEVELS.size() and points() >= int(LEVELS[n]):
		n += 1
	return n


static func done(id: String) -> bool:
	return results.has(id) and int(results[id].place) > 0


## "12500" -> "12.500"
static func money_text(v: int, with_plus := false) -> String:
	var s := str(absi(v))
	for i in range(s.length() - 3, 0, -3):
		s = s.insert(i, ".")
	return ("-" if v < 0 else ("+" if with_plus else "")) + s


# --- Rallye -------------------------------------------------------------------

## Karriere betreten: Stand laden und rally.gd auf die Karriere umstellen.
static func enter() -> void:
	load_state()
	_use_event()
	Rally.load_state()
	if not event.is_empty() and not Rally.active:
		abandon(car_state)   # mitten in der Etappe beendet


static func _use_event() -> void:
	Rally.career = true
	Rally.path = rally_path
	var def: Dictionary = RALLIES[event.rally] if not event.is_empty() else {}
	Rally.plan = def.get("legs", [])
	Rally.services = def.get("service", [])
	Rally.rival_legs = event.times[0] if not event.is_empty() else []
	Rally.best = {}


static func can_pay(id: String) -> bool:
	return money >= int(RALLIES[id].fee)


static func start(id: String, loaner: bool, sponsor: int) -> void:
	if not loaner:
		money -= int(RALLIES[id].fee)
	event = {"rally": id, "loaner": loaner, "sponsor": sponsor, "times": _roll_times(RALLIES[id].legs), "worst": 0.0}
	_use_event()
	Rally.start_new()
	if not loaner:
		Rally.car_state = car_state.duplicate(true)
	Rally.save()
	save()


## Alle Zeiten der Gegner stehen vor dem Start fest. -1 = ausgefallen, dann auch für den Rest.
static func _roll_times(legs: Array) -> Array:
	var r := RandomNumberGenerator.new()
	r.randomize()
	var all := []
	for i in DRIVERS.size():
		var list := []
		var out := false
		for l: Array in legs:
			var s: float = PAR[l[0]] * DRIVERS[i][1] * maxf(r.randfn(1.0, SPREAD), 0.96)
			if r.randf() < TROUBLE:
				s += r.randf_range(8.0, 35.0)
			out = out or (i > 0 and r.randf() < DROP_OUT)
			list.append(-1 if out else roundi(s * 1000.0))
		all.append(list)
	return all


## Schwerster Schaden der Rallye, auch wenn ihn der Service wieder richtet
static func note_damage() -> void:
	for p: String in Rally.PARTS:
		event.worst = maxf(event.worst, Rally.damage_of(p))
	save()


## Gesamtstand nach n Etappen: [{name, ms, me, rival, out}], Ausgefallene am Ende.
static func standing(n: int) -> Array:
	var list := [{"name": "DU", "ms": _sum(Rally.legs.map(func(l: Dictionary) -> int: return int(l.ms)), n), "me": true, "rival": false, "out": false}]
	for i in DRIVERS.size():
		var ms := _sum(event.times[i], n)
		list.append({"name": DRIVERS[i][0], "ms": ms, "me": false, "rival": i == 0, "out": ms < 0})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.ms < b.ms if a.out == b.out else b.out)
	return list


static func _sum(times: Array, n: int) -> int:
	var sum := 0
	for i in n:
		if int(times[i]) < 0:
			return -1
		sum += int(times[i])
	return sum


static func place_of(list: Array) -> int:
	for i in list.size():
		if list[i].me:
			return i + 1
	return 0


## Platz auf einer einzelnen Etappe
static func leg_place(i: int) -> int:
	var place := 1
	for times: Array in event.times:
		if int(times[i]) >= 0 and int(times[i]) < int(Rally.legs[i].ms):
			place += 1
	return place


static func points_for(place: int) -> int:
	return 3 if place == 1 else (2 if place <= 3 else (1 if place <= 6 else 0))


static func _sponsor_done(i: int, place: int, list: Array) -> bool:
	match i:
		0: return place <= 5
		1: return float(event.worst) < HEAVY
	for e: Dictionary in list:   # wer zuerst kommt, ist vorn
		if e.me or e.rival:
			return e.me
	return false


## Nach der letzten Etappe: Preisgeld, Sponsor und Ruf gutschreiben.
static func settle() -> void:
	var def: Dictionary = RALLIES[event.rally]
	var list := standing(Rally.legs.size())
	var place := place_of(list)
	var power := leg_place(Rally.legs.size() - 1)
	var share := LOANER_SHARE if event.loaner else 1.0
	var prize := roundi(def.prize * PRIZE_SHARE[place - 1] * share / 10.0) * 10
	var sponsor: Dictionary = SPONSORS[int(event.sponsor)]
	var paid := int(sponsor.money) if _sponsor_done(int(event.sponsor), place, list) else 0
	var extra := POWER_PRIZE if power == 1 else 0
	var got := points_for(place) + (1 if power <= 3 else 0)
	var before := points()
	var old_level := level()
	var old: Dictionary = results.get(event.rally, {"place": 0, "points": 0, "runs": 0})
	results[event.rally] = {"place": place if int(old.place) == 0 else mini(place, int(old.place)),
		"points": maxi(got, int(old.points)), "runs": int(old.runs) + 1}
	money += prize + paid + extra
	if not event.loaner:
		car_state = Rally.car_state.duplicate(true)
	last = {"rally": event.rally, "place": place, "prize": prize, "sponsor": sponsor.name, "sponsor_money": paid,
		"power": power, "power_money": extra, "fee": 0 if event.loaner else int(def.fee), "loaner": event.loaner,
		"points": points() - before, "level_up": level() > old_level, "money": money}
	Rally.active = false
	DirAccess.remove_absolute(rally_path)
	save()


## Nach Zwischenstand und Kassenbon ist die Rallye vorbei.
static func close_event() -> void:
	event = {}
	save()


## Aufgegeben: kein Geld, kein Ruf. state = Schaden im Moment des Aufgebens, falls bekannt.
static func abandon(state := {}) -> void:
	if not event.is_empty() and not event.loaner:
		if not state.is_empty():
			car_state = state.duplicate(true)
		elif not Rally.car_state.is_empty():
			car_state = Rally.car_state.duplicate(true)
	Rally.clear()
	event = {}
	save()


# --- Werkstatt ----------------------------------------------------------------

static func damage_of(part: String) -> float:
	return float(car_state.get("damage", {}).get(part, 0.0))


## Auf 10 gerundet, 0 = heil
static func repair_cost(part: String) -> int:
	var d := damage_of(part)
	return 0 if d < Rally.DAMAGE_MIN else maxi(10, roundi(d * REPAIR[part] / 10.0) * 10)


static func repair_total() -> int:
	return Rally.PARTS.reduce(func(sum: int, p: String) -> int: return sum + repair_cost(p), 0)


static func repair(part: String) -> bool:
	var cost := repair_cost(part)
	if cost == 0 or cost > money:
		return false
	money -= cost
	Rally.heal(car_state, part, 0.0)
	save()
	return true


# --- Speichern ----------------------------------------------------------------

static func reset() -> void:
	money = START_MONEY
	results = {}
	car_state = {}
	event = {}
	last = {}


static func save() -> void:
	Leaderboard.write_json_atomic(path, {"format": FORMAT, "money": money, "results": results, "car": car_state, "event": event}, "\t")


static func load_state() -> void:
	reset()
	if not FileAccess.file_exists(path):
		return
	var json := JSON.new()
	var ok := json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Dictionary
	var d: Dictionary = json.data if ok else {}
	if int(d.get("format", 0)) != FORMAT or not d.get("results") is Dictionary or not d.get("car") is Dictionary or not d.get("event") is Dictionary:
		# Kaputt oder aus einer neueren Version: beiseitelegen statt überschreiben
		DirAccess.rename_absolute(path, path + ".alt")
		return
	money = maxi(int(d.get("money", START_MONEY)), 0)
	car_state = d.car
	for id: String in d.results:
		var e: Variant = d.results[id]
		if RALLIES.has(id) and e is Dictionary:
			results[id] = {"place": int(e.get("place", 0)), "points": int(e.get("points", 0)), "runs": int(e.get("runs", 0))}
	if _valid_event(d.event):
		event = d.event


static func _valid_event(e: Dictionary) -> bool:
	if not RALLIES.has(e.get("rally", "")) or not e.get("times") is Array or not e.has_all(["loaner", "sponsor", "worst"]):
		return false
	var n: int = RALLIES[e.rally].legs.size()
	return e.times.size() == DRIVERS.size() and e.times.all(func(t: Variant) -> bool: return t is Array and t.size() == n) \
		and int(e.sponsor) in range(SPONSORS.size())

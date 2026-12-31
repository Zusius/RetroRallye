extends RefCounted
## Zufalls-Rallye: sechs Etappen aus einer Nummer. Dieselbe Nummer ergibt überall dieselbe Rallye mit denselben Gegnerzeiten,
## so kann man sie weitersagen. Abwechselnd eine frisch gewürfelte Strecke (Generator der Tagesstrecke, Kennung
## "zufall_<Nummer><Etappe>") und eine aus drei verschiedenen Regionen der Karriere.
## Eine Bestenliste gibt es nicht, dafür fahren die elf Gegner der Karriere mit.

const Stages := preload("res://scripts/track/stages.gd")
const Career := preload("res://scripts/core/career.gd")
const Rally := preload("res://scripts/core/rally.gd")
const TimeTrial := preload("res://scripts/core/time_trial.gd")
const Pace := preload("res://scripts/core/pace.gd")

const NUMBERS := 9999                ## 1 bis 9999
## Wetter der gewürfelten Strecken: [Zustand, Gewicht]
const WEATHER := [["sommer", 24], ["regen", 18], ["winter", 18], ["nebel", 8], ["sturm", 8], ["gewitter", 14], ["einbruch", 10]]
const SPREAD := 0.018                ## so sehr schwanken die Gegner von Etappe zu Etappe


static func plan(number: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = number * 7919 + 11
	var regions := range(1, TimeTrial.GROUPS.size())
	for i in range(regions.size() - 1, 0, -1):
		var k := r.randi_range(0, i)
		var swap: int = regions[i]
		regions[i] = regions[k]
		regions[k] = swap
	var out := []
	for i in 6:
		if i % 2 == 0:
			out.append([Stages.RANDOM + str(number * 10 + i), _weather(r)])
			continue
		var list := TimeTrial.stages(regions[i / 2]).filter(func(id: String) -> bool: return id != "k_durchquerung")   # ohne Straße, zu lang für hier
		var id: String = list[r.randi_range(0, list.size() - 1)]
		var sky := TimeTrial.weathers(id)
		out.append([id, sky[r.randi_range(0, sky.size() - 1)]])
	return out


static func _weather(r: RandomNumberGenerator) -> String:
	var sum := 0
	for w: Array in WEATHER:
		sum += int(w[1])
	var roll := r.randi_range(0, sum - 1)
	for w: Array in WEATHER:
		roll -= int(w[1])
		if roll < 0:
			return w[0]
	return WEATHER[0][0]


## Zeiten der Gegner auf der Etappe i (ms); track = die gerade gebaute Strecke
static func times(number: int, i: int, id: String, cond: String, track: Node3D) -> Array:
	var par: float = Career.PAR.get(id + ":" + cond, 0.0)
	if par <= 0.0:
		par = Pace.profile(track)[-1]
	var r := RandomNumberGenerator.new()
	r.seed = number * 31 + i * 1009 + 5
	return Career.DRIVERS.map(func(d: Array) -> int: return roundi(par * float(d[1]) * maxf(r.randfn(1.0, SPREAD), 0.96) * 1000.0))


## Stand nach den bisherigen Etappen, der Schnellste zuerst: {name, ms, me}
static func standing() -> Array:
	var n := Rally.legs.size()
	var list := [{"name": "DU", "ms": Rally.total(), "me": true}]
	for i in Career.DRIVERS.size():
		var sum := 0
		for k in mini(n, Rally.field.size()):
			sum += int(Rally.field[k][i])
		list.append({"name": Career.DRIVERS[i][0], "ms": sum, "me": false})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.ms < b.ms)
	return list


static func place() -> int:
	var list := standing()
	for i in list.size():
		if list[i].me:
			return i + 1
	return 0


static func leg_place(i: int) -> int:
	return 1 + Rally.field[i].filter(func(ms: Variant) -> bool: return int(ms) < int(Rally.legs[i].ms)).size() if i < Rally.field.size() else 0

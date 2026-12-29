extends RefCounted
## Etappen der Karriere, rund 5 km lang. Gebaut mit den Bausteinen der Tagesstrecke, aber mit
## festen Startwerten: Jede Etappe sieht immer gleich aus, man kann sie lernen.
##
## seed, kind oder die Bausteine unten ändern heißt: andere Strecke, dann auch PAR neu messen
## (career.gd). Dasselbe gilt für Änderungen am Generator in daily.gd.

const Daily := preload("res://scripts/track/daily.gd")

const MIN_LENGTH := 4700.0
const MAX_LENGTH := 5400.0
const RUN_OUT := 270.0               ## Platz hinter dem Ziel, dort steht vielleicht das Teamzelt

## kind: "wald" Schotter, "moor" viel Matsch, "strasse" Landstraße, "berg" Kehren hinauf, "tal" Kehren hinunter
const LIST := {
	"k_hirschwald": {"title": "HIRSCHWALD", "kind": "wald", "seed": 25},
	"k_kaltenmoor": {"title": "KALTENMOOR", "kind": "moor", "seed": 155},
	"k_adlerstieg": {"title": "ADLERSTIEG", "kind": "berg", "seed": 19},
	"k_uferstrasse": {"title": "UFERSTRASSE", "kind": "strasse", "seed": 155},
	"k_weihergrund": {"title": "WEIHERGRUND", "kind": "moor", "seed": 4},
	"k_talblick": {"title": "TALBLICK", "kind": "tal", "seed": 367},
	"k_kornfeld": {"title": "KORNFELD", "kind": "strasse", "seed": 226},
	"k_muehlgrund": {"title": "MÜHLGRUND", "kind": "wald", "seed": 7},
	"k_lerchenhang": {"title": "LERCHENHANG", "kind": "wald", "seed": 20},
}

static var _cache := {}


static func has(id: String) -> bool:
	return LIST.has(id)


static func data(id: String) -> Dictionary:
	if not _cache.has(id):
		var def := make(LIST[id].kind, LIST[id].seed)
		if def.is_empty():
			push_error("Karriere: %s lässt sich mit diesem Startwert nicht bauen" % id)
			def = make("wald", 1)
		def["title"] = LIST[id].title
		_cache[id] = def
	return _cache[id]


## Ein Versuch; leer, wenn der Verlauf nicht passt. Die Startwerte in LIST passen beim ersten Mal.
static func make(kind: String, start: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(kind) + start
	var g := _Long.new(r)
	match kind:
		"strasse": g.road()
		"moor": g.moor()
		"berg", "tal": g.hill(kind == "berg")
		_: g.forest()
	var tr := Daily._trace(g)
	if Daily._check(g, tr, MIN_LENGTH, MAX_LENGTH, RUN_OUT) != "":
		return {}
	var def := Daily._dress(r, g, tr)
	def["seed"] = absi(hash(kind) + start) % 1000000 + 17
	return def


class _Long extends Daily._Layout:
	## Vor dem Ziel noch ein Stück, damit es 5 km werden
	var more := true

	func finish() -> void:
		if more:
			gravel(r.randi_range(4, 6), 0.02, r.randf() < 0.8)
			if r.randf() < 0.6:
				mud(r.randi_range(2, 3), ford < 0 and r.randf() < 0.5, hairpins.size() < 2)
			gravel(r.randi_range(2, 5), 0.02, r.randf() < 0.5)
		super()

	func moor() -> void:
		more = false
		add(rnd(110.0, 150.0), 0.0, "snow")
		for k in r.randi_range(1, 3):
			curve(85.0, 130.0, 35.0, 60.0, "snow", 0.015)
		turn_off(side(80.0))
		gravel(r.randi_range(2, 4), 0.02, r.randf() < 0.6)
		mud(r.randi_range(6, 8), true, true)
		gravel(r.randi_range(4, 6), 0.02, true)
		mud(r.randi_range(6, 8), false, true)
		gravel(r.randi_range(2, 4), 0.02, r.randf() < 0.5)
		finish()

	func road() -> void:
		add(rnd(120.0, 160.0), 0.0, "snow")
		_road_part(r.randi_range(6, 8))
		turn_off(side(80.0))
		gravel(r.randi_range(4, 6), 0.02, true)
		# Einmündung (immer rechts) zurück auf die Landstraße
		add(60.0, 0.0, "gravel", 0.0)
		merge = add(40.0, -75.0, "gravel", 0.0)
		add(rnd(140.0, 170.0), 0.0, "snow", 0.0)
		_road_part(r.randi_range(7, 10))
		add(rnd(210.0, 250.0), 0.0, "snow", 0.0)

	func _road_part(n: int) -> void:
		var crest := r.randi_range(2, n - 1)
		for k in n:
			if r.randf() < 0.25:
				curve(60.0, 80.0, 55.0, 85.0, "snow", 0.01)
			else:
				curve(85.0, 145.0, 35.0, 65.0, "snow", 0.02)
			if k == crest:
				var up_h := rnd(3.5, 4.2)
				jumps.append(add(50.0, 0.0, "snow", up_h))
				add(65.0, 0.0, "snow", -up_h)
			elif r.randf() < 0.45:
				straight(60.0, 160.0, "snow", 0.015)

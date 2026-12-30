extends "res://scripts/track/alps.gd"
## Wüste: Dünenmeer, Canyon, Salzsee, Oase, Lehmdorf, Steinwüste, Ruinen und Biwak. Baut auf dem Gebirge auf:
## Eine Etappe hat desert = true und dazu alps {side, floor} und zones wie dort, Arten siehe DESERT.
## Schnee, Wald und Abgrund gibt es nicht.
##
## free = true: Freie Fahrt. Es gibt keine Straße, nur Wegpunkte (def.waypoints, Lauflängen). Die Mittellinie ist
## dann eine Talsohle aus festem Sand, die sich zwischen hohen Dünen durchschlängelt. Der gerade Weg über die
## Dünen ist kürzer, führt aber durch Tiefsand.

## dunes = Höhe der Dünen (m), red = roter Fels statt Sand, pale = Salz, lush = grün; der Rest wie in alps.gd
const DESERT := {
	"sandmeer": {"dunes": 13.0, "tufts": 0.10, "dry": 1.0, "lat": 9.0, "w": 9.0},
	"canyon": {"rise": 24.0, "both": 24.0, "steep": 0.8, "slope": 0.16, "red": 1.0, "tufts": 0.12, "dry": 1.0, "lat": 9.0, "w": 9.0},
	"salz": {"flat": 1.0, "pale": 1.0, "lat": 9.0, "w": 9.0},
	"oase": {"flat": 0.75, "lush": 1.0, "dunes": 3.0, "tufts": 1.0, "dry": 0.25, "lat": 9.0, "w": 9.0},
	"lehmdorf": {"flat": 0.95, "lush": 0.25, "tufts": 0.2, "dry": 0.6, "lat": 9.0, "w": 9.0},
	"steinfeld": {"flat": 0.4, "dunes": 3.0, "red": 0.55, "tufts": 0.35, "dry": 1.0, "lat": 9.0, "w": 9.0},
	"ruinen": {"flat": 0.8, "dunes": 3.5, "tufts": 0.12, "dry": 1.0, "lat": 9.0, "w": 9.0},
	"biwak": {"flat": 0.95, "tufts": 0.12, "dry": 1.0, "lat": 9.0, "w": 9.0},
}
## Untergrund neben der Straße, siehe kind_at()
const GROUND := ["tiefsand", "fels", "salz", "piste", "sand"]
const WAVE := 96.0                   ## Abstand der Dünenkämme (m)
const FREE_WAVE := 172.0
const CREST := 0.68                  ## so viel davon steigt an, der Rest ist die steile Seite im Windschatten
const FIRM := 13.0                   ## freie Fahrt: halbe Breite der festen Talsohle
const SALT_REACH := Vector2(330.0, 480.0)
const EDGE := 262.0                  ## weiter draußen wird man zurückgesetzt
const SAND := [Color(0.86, 0.62, 0.34), Color(0.78, 0.50, 0.25)]
const RED_ROCK := [Color(0.52, 0.22, 0.12), Color(0.80, 0.45, 0.25)]
const SALT := Color(0.87, 0.845, 0.82)

var free := false
var _wind := Vector2.RIGHT


func _use_table() -> void:
	table = DESERT
	fields = ALPS_FIELDS + ["dunes", "red", "pale", "lush"]
	more_mixed = ["dunes", "red", "pale", "lush"]


func setup() -> void:
	free = tb.def.has("free")
	_wind = Vector2.RIGHT.rotated(fposmod(float(tb.def.seed) * 0.37, TAU))
	super()
	white = false


## Form der Dünen, 0 = Tal, 1 = höchster Kamm: flach im Wind, steil dahinter, mal größer, mal kleiner
func dune(p: Vector2) -> float:
	var u := (p.dot(_wind) + _form.get_noise_2dv(p * (0.36 if free else 0.45)) * (48.0 if free else 70.0)) / (FREE_WAVE if free else WAVE)
	var f := fposmod(u, 1.0)
	var rise := smoothstep(0.0, CREST, f) if f < CREST else 1.0 - smoothstep(CREST, 1.0, f)
	return rise * clampf(0.62 + _form.get_noise_2dv(p * 0.30 + Vector2(900, 0)) * 1.2, 0.18, 1.0)


## Freie Fahrt: halbe Breite der festen Talsohle an dieser Stelle
func _firm(p: Vector2) -> float:
	return FIRM + 4.0 * _rough.get_noise_2dv(p * 0.8)


func shape(p: Vector2, q: Dictionary, y: float, x: float) -> float:
	y = super(p, q, y, x)
	var d: float = q.along
	var dist: float = q.dist
	var high := _mixed(p, dist, 5, get_v("dunes", d))
	if high > 0.1:
		# Die allgemeinen Hügel aus landscape.gd würden die Dünen verbeulen
		y -= (tb._land._relief.get_noise_2dv(p) * 17.0 + 3.0) * smoothstep(6.0, 80.0, x) * minf(high / 8.0, 1.0) * (0.9 if free else 0.6)
		var from := FIRM + 3.0 if free else 8.5
		y += high * (1.1 if free else 1.0) * dune(p) * smoothstep(from, from + (42.0 if free else 26.0), dist)
	var pale := _mixed(p, dist, 7, get_v("pale", d))
	if pale > 0.0:
		y = lerpf(y, float(q.height) - 0.02, smoothstep(0.2, 0.8, pale) * (1.0 - smoothstep(SALT_REACH.x, SALT_REACH.y, dist)))
	return y




func inland(p: Vector2, q: Dictionary) -> float:
	var pale := _mixed(p, q.dist, 7, get_v("pale", q.along))
	return super(p, q) * lerpf(1.0, smoothstep(SALT_REACH.x, 900.0, q.dist), pale)


## Untergrund abseits der Straße, Nummer in GROUND
func kind_at(p: Vector2, q: Dictionary) -> int:
	var d: float = q.along
	var dist: float = q.dist
	if _mixed(p, dist, 7, get_v("pale", d)) > 0.5:
		return 2
	if free and dist < _firm(p):
		return 3
	var red := _mixed(p, dist, 6, get_v("red", d))
	if red > 0.78:
		return 1
	if red > 0.35:
		return 3
	return 0 if _mixed(p, dist, 5, get_v("dunes", d)) > 4.5 else 4


func ground(p: Vector2, q: Dictionary, h: float, _grass: Color) -> Color:
	var d: float = q.along
	var dist: float = q.dist
	var n := _rough.get_noise_2dv(p * 1.7)
	var c: Color = SAND[0].lerp(SAND[1], clampf(0.40 + n * 0.8, 0.0, 1.0))
	# Kämme hell, Mulden dunkel; von Weitem liest man daran die Form
	var high := _mixed(p, dist, 5, get_v("dunes", d))
	if high > 0.5:
		var f := dune(p)
		c = c.lightened(0.16 * smoothstep(0.55, 0.95, f)).darkened(0.12 * (1.0 - smoothstep(0.0, 0.35, f)) * smoothstep(10.0, 30.0, dist))
	if free:
		var firm := 1.0 - smoothstep(-3.0, 1.5, dist - _firm(p))
		c = c.lerp(Color(0.70, 0.48, 0.27).lerp(Color(0.76, 0.54, 0.31), clampf(0.5 + n * 1.5, 0.0, 1.0)), firm * 0.85 * (1.0 - _mixed(p, dist, 7, get_v("pale", d))))
	var red := _mixed(p, dist, 6, get_v("red", d))
	c = c.lerp(Color(0.74, 0.40, 0.21).darkened(clampf(-n * 0.25, 0.0, 0.2)), red * 0.85)
	var rock := maxf(_rock(p, q, n), smoothstep(40.0, 105.0, h - float(q.height) + n * 14.0) * smoothstep(230.0, 480.0, dist))
	if rock > 0.0:   # waagerechte Schichten
		var band := sin(h * 0.95 + n * 1.2) * 0.5 + 0.5
		c = c.lerp(RED_ROCK[0].lerp(RED_ROCK[1], band), rock)
	var pale := _mixed(p, dist, 7, get_v("pale", d)) * (1.0 - smoothstep(420.0, 700.0, dist + n * 150.0))
	c = c.lerp(SALT.darkened(clampf(-n * 0.12, 0.0, 0.1)), smoothstep(0.35, 0.65, pale + n * 0.12))
	var lush := get_v("lush", d) * (1.0 - smoothstep(26.0, 60.0, dist + n * 30.0))
	c = c.lerp(Color(0.36, 0.50, 0.20), lush * smoothstep(-0.15, 0.1, n))
	c.a = 1.0
	return c


## Auf Fels und Salz wächst nichts
func bare(p: Vector2, q: Dictionary) -> float:
	return maxf(_rock(p, q, _rough.get_noise_2dv(p * 1.7)), _mixed(p, q.dist, 7, get_v("pale", q.along)))


func is_wet(_p: Vector2) -> bool:
	return false


func water_at(_p: Vector3) -> bool:
	return false


func sunk(p: Vector3) -> bool:
	return float(tb.nearest(p.x, p.z).dist) > EDGE


func fall_text() -> String:
	return "ZU WEIT DRAUSSEN!"


func build(meshes: Dictionary) -> void:
	load("res://scripts/track/desert_props.gd").new(tb, self, meshes).build()

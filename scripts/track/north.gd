extends "res://scripts/track/alps.gd"
## Norden: zugefrorene Seen, Taiga, Gletscher, Schneewände, Dorf und Lavafeld. Baut auf dem Gebirge auf:
## Eine Etappe hat north = true und dazu alps {side, floor} und zones wie dort, Arten siehe NORTH.
## Hier liegt immer Schnee, einen Abgrund gibt es nicht.

## icy = blankes Eis statt Schnee, blue = Fels ist Gletschereis, black = Lava statt Schnee; der Rest wie in alps.gd
const NORTH := {
	"eis": {"trees": 0.0, "tufts": 0.0, "flat": 1.0, "icy": 1.0, "lat": 9.0, "w": 9.0},
	"taiga": {"trees": 1.15, "tufts": 0.35, "flat": 0.35, "slope": 0.04, "lat": 9.0, "w": 9.0},
	"fjell": {"trees": 0.12, "tufts": 0.3, "slope": 0.10, "lat": 9.0, "w": 9.0},
	"norddorf": {"trees": 0.10, "tufts": 0.1, "flat": 0.9, "lat": 9.0, "w": 9.0},
	"gletscher": {"trees": 0.0, "tufts": 0.0, "rise": 15.0, "both": 15.0, "steep": 0.7, "slope": 0.20, "blue": 1.0, "lat": 9.0, "w": 9.0},
	"eistor": {"trees": 0.0, "tufts": 0.0, "rise": 16.0, "both": 16.0, "steep": 1.0, "slope": 0.20, "blue": 1.0, "lat": 9.0, "w": 9.0},
	"wehe": {"trees": 0.0, "tufts": 0.0, "flat": 0.6, "lat": 9.0, "w": 9.0},
	"lava": {"trees": 0.0, "tufts": 0.0, "flat": 0.8, "black": 1.0, "lat": 9.0, "w": 9.0},
}
const LAKE_FROM := 150.0             ## bis hier ist der See ganz eben, danach steigt das Ufer an
const LAKE_TO := 250.0

var caves: Array = []                ## [von, bis]: Eishöhlen
var drifts: Array = []               ## [von, bis]: zwischen Schneewänden


func _use_table() -> void:
	table = NORTH
	fields = ALPS_FIELDS + ["icy", "blue", "black"]
	more_mixed = ["icy", "blue", "black"]


func setup() -> void:
	super()
	white = true
	for z: Array in zones:
		match z[2]:
			"eistor": caves.append([z[0], minf(z[1], tb.total_length)])
			"wehe": drifts.append([z[0], minf(z[1], tb.total_length)])


func built_over(d: float) -> bool:
	for list: Array in [caves, drifts]:
		for c: Array in list:
			if d > float(c[0]) - 4.0 and d < float(c[1]) + 4.0:
				return true
	return false


func roofed(d: float) -> bool:
	for c: Array in caves:
		if d > float(c[0]) + 5.0 and d < float(c[1]) - 5.0:
			return true
	return false


func icy_at(p: Vector2, q: Dictionary) -> float:
	return _mixed(p, q.dist, 5, get_v("icy", q.along))


func black_at(p: Vector2, q: Dictionary) -> float:
	var black := _mixed(p, q.dist, 7, get_v("black", q.along)) * (1.0 - smoothstep(170.0, 330.0, q.dist))
	return black * (1.0 - smoothstep(0.20, 0.36, _form.get_noise_2dv(p * 2.2)))


func shape(p: Vector2, q: Dictionary, y: float, x: float) -> float:
	y = super(p, q, y, x)
	var icy := smoothstep(0.25, 0.75, icy_at(p, q))
	return lerpf(y, float(q.height) - 0.04, icy * (1.0 - smoothstep(LAKE_FROM, LAKE_TO, q.dist))) if icy > 0.0 else y


func inland(p: Vector2, q: Dictionary) -> float:
	return super(p, q) * lerpf(1.0, smoothstep(LAKE_FROM, 480.0, q.dist), icy_at(p, q))


func ground(p: Vector2, q: Dictionary, h: float, grass: Color) -> Color:
	var c := super(p, q, h, grass)
	var dist: float = q.dist
	var n := _rough.get_noise_2dv(p * 1.7)
	var icy := smoothstep(0.45, 0.70, icy_at(p, q)) * (1.0 - smoothstep(LAKE_FROM - 25.0, LAKE_FROM + 20.0, dist + n * 50.0))
	if icy > 0.0:
		c = c.lerp(Color(0.42, 0.66, 0.80).lerp(Color(0.66, 0.84, 0.92), clampf(0.5 + n * 1.6, 0.0, 1.0)), icy)
		c = c.lerp(Color(0.90, 0.94, 0.98), icy * smoothstep(0.12, 0.30, _form.get_noise_2dv(p * 3.0)))
	var blue := _mixed(p, dist, 6, get_v("blue", q.along))
	if blue > 0.0:
		var bed := _rough.get_noise_2d(h * 4.0, (p.x + p.y) * 0.3)
		c = c.lerp(Color(0.30, 0.60, 0.80).lerp(Color(0.72, 0.90, 0.97), clampf(0.55 + bed * 1.8, 0.0, 1.0)), blue * _rock(p, q, n))
	var black := black_at(p, q) * smoothstep(5.0, 7.0, dist)
	if black > 0.0:
		c = c.lerp(Color(0.10, 0.10, 0.115).lightened(clampf(n * 0.22, 0.0, 0.2)), black)
	c.a = 1.0
	return c


## Pflanzen stehen weder auf Fels noch auf Eis oder Lava
func bare(p: Vector2, q: Dictionary) -> float:
	return maxf(super(p, q), maxf(icy_at(p, q) * (1.0 - smoothstep(LAKE_TO - 60.0, LAKE_TO - 20.0, q.dist)), _mixed(p, q.dist, 7, get_v("black", q.along)) * (1.0 - smoothstep(200.0, 330.0, q.dist))))


func is_wet(_p: Vector2) -> bool:
	return false


func sunk(_p: Vector3) -> bool:
	return false


func build(meshes: Dictionary) -> void:
	load("res://scripts/track/north_props.gd").new(tb, self, meshes).build()

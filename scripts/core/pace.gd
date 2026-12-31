extends RefCounted
## Rechnet aus, wie lange ein guter Fahrer bis zu jeder Stelle der Strecke braucht:
## Kurventempo aus Krümmung und Untergrund, davor bremsen, danach beschleunigen.
## Damit stehen die Richtzeiten der Karriere (career.gd, PAR) und die Zwischenzeiten der Gegner.
## Die Zahlen sind an echten Bestzeiten geeicht, nicht aus der Fahrphysik abgeleitet.

const Stages := preload("res://scripts/track/stages.gd")

const STEP := 5.0                    ## m
const GRIP := {"asphalt": 1.5, "gravel": 1.33, "mud": 1.02, "snow": 1.04, "asphalt_wet": 1.1, "gravel_wet": 1.12,
	"sand": 1.06, "sand_wet": 1.10, "cobble": 1.34, "cobble_wet": 1.06, "planks": 1.20, "planks_wet": 0.97, "ice": 0.98, "ash": 1.22,
	"piste": 1.24, "fels": 1.36, "salz": 1.20, "tiefsand": 0.96,
	"mud_wet": 0.88, "snow_storm": 0.96, "gravel_snow": 1.08, "mud_snow": 0.9}
const CORNER := 8.2                  ## Seitenbeschleunigung je Grip (m/s²)
const BRAKE := 6.5                   ## Verzögerung je Grip
const PULL := 6.0                    ## stärkste Beschleunigung (m/s²)
const POWER := 105.0                 ## Leistung je Masse: Beschleunigung = POWER / Tempo
const TOP := 43.0                    ## schneller wird es auf den kurzen Geraden kaum (m/s)
const SIGHT := {"nebel": 0.9, "sturm": 0.78, "nacht": 0.96, "polar": 0.97, "wehen": 0.92, "sandsturm": 0.92, "sternnacht": 0.98, "nachtsturm": 0.96}   ## so viel vom Tempo bleibt bei schlechter Sicht


## Sekunden vom Startplatz bis zu jedem Schritt; letzter Wert = Ziellinie.
## grip und power: ein anderes Auto im Verhältnis zum Falken.
static func profile(track: Node3D, grip := 1.0, power := 1.0) -> PackedFloat32Array:
	var finish: float = track.finish_dist
	var n := int(ceil(finish / STEP))
	var sight: float = SIGHT.get(track.condition, 1.0)
	var later: float = SIGHT.get(Stages.CHANGE[track.condition].to, 1.0) if Stages.CHANGE.has(track.condition) else sight
	var v := PackedFloat32Array()
	var mu := PackedFloat32Array()
	for i in n + 1:
		var d := minf(i * STEP, finish)
		var k := 0.0
		for o in [0.0, 1.0, 2.0, 3.0, 4.0]:
			k = maxf(k, absf(track.curvature[track._index_at(d + o)]))
		var g: float = GRIP.get(track.road_at(d), 1.0) * grip
		mu.append(g)
		v.append(minf(TOP, sqrt(CORNER * g / maxf(k, 0.0005))) * lerpf(sight, later, track.change_at(d)))
	for i in range(n - 1, -1, -1):
		v[i] = minf(v[i], sqrt(v[i + 1] * v[i + 1] + 2.0 * BRAKE * mu[i] * STEP))
	v[0] = 0.0
	var t := PackedFloat32Array([0.0])
	for i in range(1, n + 1):
		var a := minf(PULL * mu[i], POWER / maxf(v[i - 1], 5.0)) * power
		v[i] = minf(v[i], sqrt(v[i - 1] * v[i - 1] + 2.0 * a * STEP))
		var len := STEP if i < n else finish - (n - 1) * STEP
		t.append(t[i - 1] + len * 2.0 / maxf(v[i - 1] + v[i], 1.0))
	return t


## Anteil der Etappenzeit (0..1), der bei Lauflänge dist vergangen ist
static func share(t: PackedFloat32Array, dist: float) -> float:
	var x := clampf(dist / STEP, 0.0, t.size() - 1.0)
	var i := mini(int(x), t.size() - 2)
	return lerpf(t[i], t[i + 1], x - i) / t[-1]

@tool
class_name TrackBuilder
extends Node3D
## Baut die Teststrecke vollständig prozedural auf (zur Laufzeit in _ready und
## im Editor über @tool). Die erzeugten Knoten liegen unter "Generated" und
## haben keinen Owner, werden also nicht in die .tscn gespeichert.
##
## Aufbau: Mittellinie aus stages.gd (Länge, Richtungsänderung, Untergrund, Höhe)
## -> Fahrbahn-Ribbons je Untergrund-Abschnitt (StaticBody3D mit
## metadata/surface) -> Gelände als Höhenfeld (Höhe abhängig vom Abstand zur
## Mittellinie) -> Bäume, Felsen, Strohballen, Zuschauer, Banner.
##
## Koordinaten: alles lokal zum TestTrack-Knoten. Start bei (0,0,0),
## Fahrtrichtung am Start = -Z.

const HALF_WIDTH := 3.25          ## halbe Fahrbahnbreite Waldweg (6,5 m)
const SNOW_HALF_WIDTH := 3.75     ## halbe Fahrbahnbreite Schnee-Landstraße (7,5 m)
const WIDTH_BLEND := 25.0         ## Übergangslänge der Breite am Anfang/Ende des Schneeabschnitts
const SHOULDER := 1.0             ## Bankett je Seite
const CROWN := 0.07               ## Wölbung: Mitte liegt so viel über dem Bankett-Außenrand
const FLAT_BEYOND := 3.75         ## so weit neben dem Bankett liegt das Gelände exakt auf Randhöhe
const STEP := 1.0                 ## Abstand der Mittellinien-Punkte
const GRID := 2.5                 ## Rasterweite des Geländes
const TERRAIN_REACH := 55.0       ## Gelände reicht so weit neben die Mittellinie
const MAX_TREES := 290
const SEED := 1986
const FORK := 32.0                ## Rundkurs: so weit hinter der Weiche sind beide Wege kaum zu unterscheiden (m)
const SPECIAL := ["sand", "cobble", "planks", "ice", "ash", "piste", "fels", "salz"]   ## Untergründe von Küste, Norden und Wüste
const TREE_MIN_EDGE_DIST := SHOULDER + 0.6   ## Mindestabstand Hindernis <-> Fahrbahnrand
const HANG_SIDE := -1.0           ## Hangseite (links) im Schnee-Abschnitt, dort Leitplanke

const Stages := preload("res://scripts/track/stages.gd")
const ServicePark := preload("res://scripts/track/service_park.gd")
const Landscape := preload("res://scripts/track/landscape.gd")

const FinishBale := preload("res://scripts/track/finish_bale.gd")
const Weather := preload("res://scripts/track/weather.gd")
const SURFACE_SHADER := preload("res://scripts/track/surface.gdshader")
const SURFACE_BLEND := 14.0        ## Untergründe laufen so weit vor und hinter dem Wechsel aus (Optik)

const STUB_LENGTH := 90.0         ## gesperrte Straßenfortsetzung hinter dem Abzweig
const DIRTY_LENGTH := 30.0        ## vor dem Abzweig: Matsch/Schotter auf die Straße getragen

const SPAWN_DIST := 8.0
const START_DIST := 20.0
const FINISH_BEFORE_END := 20.0

## Etappe aus stages.gd; im Spiel gilt Stages.current.
@export var stage_id: String = "test_track"
@export var rebuild_now: bool = false:
	set(value):
		rebuild_now = false
		if value and is_inside_tree():
			build()

# --- Öffentliche Daten (nach build() gefüllt) ---
var points := PackedVector3Array()      ## Mittellinie (lokal, mit Höhe)
var forwards := PackedVector3Array()    ## Tangente je Punkt (3D, normiert)
var dists := PackedFloat32Array()       ## Lauflänge je Punkt
var curvature := PackedFloat32Array()   ## Krümmung je Punkt (+ = links)
var sample_surface := PackedStringArray()
var sample_special := PackedStringArray()   ## "sand", "cobble", "planks" oder leer; steht als fünfter Wert im layout
var segment_start := PackedFloat32Array()
var sections: Array[Dictionary] = []    ## {surface, start_index, end_index, start_dist, end_dist}
var tree_positions := PackedVector3Array()
var rock_positions := PackedVector3Array()
var obstacle_positions := PackedVector3Array()  ## Strohballen, Bannerpfosten
var half_widths := PackedFloat32Array()  ## halbe Fahrbahnbreite je Punkt
var furniture_positions := PackedVector3Array()  ## Leitpfosten, Schilder, Masten
var guardrail_points := PackedVector3Array()     ## Stützpunkte der Leitplanke
var hang_start := 0.0
## Bergstrecke: [von m, bis m, Seite bzw. Gefälle], siehe stages.gd
var rails: Array[Vector3] = []
var drifts: Array[Vector3] = []          ## Verwehungen im Schneesturm
var walls: Array[Vector3] = []
var tilts: Array[Vector3] = []
var stub_points := PackedVector3Array()  ## Mittellinie der gesperrten Straßenfortsetzung
var _stub_curve: Curve3D
var _stub_forward := Vector3.FORWARD
var _stubs: Array[Dictionary] = []       ## alle gesperrten Straßenenden: Abzweig und Einmündung (def.merge)
var _snow_b := 0.0
var hang_end := 0.0
var total_length := 0.0
var def := {}                            ## Etappendaten aus stages.gd
var layout: Array = []
var junction_segment := 0
var condition := "winter"                ## siehe Stages.CONDITIONS
var run_id := ""                         ## Kennung für Bestenliste und Ghosts
## Liegt Schnee? "snow" in Layout und sample_surface heißt sonst nur "Landstraße".
var snowy := true
var _land: Landscape
var start_dist := START_DIST
var flat_beyond := FLAT_BEYOND           ## Rennstrecken mit Kiesbett haben daneben mehr ebene Fläche (def.apron)
var service_park: ServicePark = null       ## nur in der Rallye vor einem Service
var finish_dist := 0.0
## Fahnentore an den Kehren: {dist, xf, span = Abstand der Fahnen zur Mitte, outer = Außenseite (+1 rechts)}
var gates: Array[Dictionary] = []
var _flags: Array[Dictionary] = []       ## Fahnen, die nachgeben, wenn das Auto sie streift

var _flat_curve: Curve3D
var _noise: FastNoiseLite
var _rng: RandomNumberGenerator
var _gen: Node3D
var _mats := {}
var change_from := 0.0                   ## Wetterwechsel von hier (m) ...
var change_to := 0.0                     ## ... bis hier, 0 = keiner
var lap := 0.0                           ## Länge einer Runde, 0 = keine Runden
var laps := 1
var lap_end := 0.0                       ## ab hier verlässt die Strecke den Rundkurs zum Ziel
var _lap_hint := 0.0                     ## Lauflänge des Autos im letzten Tick
var _reserved: Array[Vector3] = []

# --- Laufzeit: umfahrbare Pfosten/Hütchen und nachgebende Bäume/Masten/Schilder ---
const PROP_LAYER := 8             ## Layer 4 "props": kollidiert mit Welt, nicht mit dem Auto
var knockables: Array[RigidBody3D] = []   ## Leitpfosten + Hütchen
var _knock_start := {}            ## RigidBody3D -> Start-Transform (lokal)
var _knock_cool := {}             ## RigidBody3D -> Sperrzeit bis zum nächsten Treffer
var _bendables: Array[Dictionary] = []
var _active_bend: Array[Dictionary] = []
var _mm_by_name := {}
var _car: Node3D
var _car_has_signal := false
var _car_prev := Vector3.ZERO
var _car_vel := Vector3.ZERO
var _timer_node: Node


func _ready() -> void:
	if not Engine.is_editor_hint():
		stage_id = Stages.current
		condition = Stages.condition
	build()


# =====================================================================
# Öffentliche Abfragen
# =====================================================================

## Steht an diesem Punkt (global) Wasser?
func water_at(p: Vector3) -> bool:
	return _land != null and _land.water_at(to_local(p))


## Küste: Ist das Auto ins Meer gefallen?
func sunk(p: Vector3) -> bool:
	return _land != null and _land.coast != null and _land.coast.sunk(to_local(p))


func fall_text() -> String:
	return _land.coast.fall_text() if _land != null and _land.coast != null else ""


## Tatsächlicher Untergrund für die Physik je nach Zustand. Fahrbahnen der
## Landstraße heißen im Layout immer "snow".
func _real_surface(surface: String, road: bool) -> String:
	if surface in SPECIAL:
		return surface + "_wet" if condition in Stages.WET else surface
	if condition == "sturm":
		return {"snow": "snow_storm", "gravel": "gravel_snow", "mud": "mud_snow"}.get(surface, surface)
	if snowy and def.has("alps"):   # oben am Berg liegt auch auf dem Schotter Schnee
		return {"gravel": "gravel_snow", "mud": "mud_snow"}.get(surface, surface)
	if snowy or surface == "":
		return surface
	var s := surface
	if s == "snow":
		s = "asphalt" if road else "mud"
	return s + "_wet" if condition in Stages.WET else s


## Untergrund der Fahrbahn bei Lauflänge d, so wie ihn das Auto spürt
func road_at(d: float) -> String:
	var i := _index_at(d)
	var s := _real_surface(sample_special[i] if sample_special[i] != "" else sample_surface[i], true)
	return Stages.CHANGE[condition].ground.get(s, s) if change_at(d) > 0.5 else s


## Wetterwechsel (Stages.CHANGE): 0 = noch wie am Start, 1 = ganz umgeschlagen. Hängt nur am Ort
func change_at(d: float) -> float:
	return smoothstep(change_from, change_to, d) if change_to > 0.0 else 0.0


## Boden zum Wetterwechsel: nass oder zugeschneit
func show_change(t: float) -> void:
	for n: String in ["road", "ground"]:
		if condition == "gewitter":
			_mats[n].set_shader_parameter("wet", smoothstep(0.1, 1.0, t))
		else:
			_mats[n].set_shader_parameter("snow_cover", t * (0.55 if n == "road" else 1.0))


## Rundkurs (def.lap = Länge einer Runde): Die Lauflänge zählt über alle Runden weiter, gebaut wird
## die Straße nur einmal. true = dieser Teil liegt auf einem schon gebauten.
func passed_twice(d: float) -> bool:
	return lap > 0.0 and d >= lap - 0.01 and d < lap_end


## Runde ab 1, auf der sich der Fahrer gerade befindet
func lap_at(d: float) -> int:
	return 1 if lap <= 0.0 else mini(int(maxf(d - start_dist, 0.0) / lap) + 1, laps)


func get_length() -> float:
	return total_length


## Lauflänge (m) des nächstgelegenen Punktes der Mittellinie zu einer Weltposition.
func project_distance(world_pos: Vector3) -> float:
	var p := to_local(world_pos)
	return _this_lap(_flat_curve.get_closest_offset(Vector3(p.x, 0.0, p.z)))


## Von den gleichwertigen Stellen aller Runden die, die zum bisherigen Weg des Autos passt
func _this_lap(d: float) -> float:
	# An der Weiche liegen Kurve und Zielgerade anfangs aufeinander: auch dort entscheidet der bisherige Weg
	if lap <= 0.0 or d >= lap_end + FORK:
		return d
	var best := fposmod(d, lap)
	var out := best
	while best + lap < minf(lap_end + FORK, total_length):
		best += lap
		if absf(best - _lap_hint) < absf(out - _lap_hint):
			out = best
	return out


## Transform auf der Mittellinie bei Lauflänge d (lokal, -Z = Fahrtrichtung, waagerecht).
func transform_at(d: float) -> Transform3D:
	var i := _index_at(d)
	var f := forwards[i]
	var flat := Vector3(f.x, 0.0, f.z).normalized()
	return Transform3D(Basis.looking_at(flat, Vector3.UP), _point_at(d))


func surface_at(d: float) -> String:
	return sample_surface[_index_at(d)]


## Nächster Mittellinienpunkt: {dist, height, side (+1 rechts / -1 links), along, index, surface}
func nearest(px: float, pz: float) -> Dictionary:
	var q := Vector3(px, 0.0, pz)
	var off := _flat_curve.get_closest_offset(q)
	if lap > 0.0:
		off = _this_lap(off)
	var cp := _flat_curve.sample_baked(off)
	var i := _index_at(off)
	var f := forwards[i]
	var right := Vector2(-f.z, f.x)
	var rel := Vector2(px - cp.x, pz - cp.z)
	return {
		"dist": rel.length(),
		"height": _height_from_dist(off),
		"side": 1.0 if rel.dot(right) >= 0.0 else -1.0,
		"along": off,
		"index": i,
		"surface": sample_surface[i],
		"half_width": half_widths[i],
	}


## Wie nearest(), berücksichtigt aber auch die gesperrte Straßenfortsetzung
## (für Gelände und Platzierung). Zusätzlicher Schlüssel "stub".
func nearest_any(px: float, pz: float) -> Dictionary:
	var q := nearest(px, pz)
	q["stub"] = false
	for s in _stubs:
		q = _nearest_stub(px, pz, q, s)
	return q


func _nearest_stub(px: float, pz: float, q: Dictionary, s: Dictionary) -> Dictionary:
	var curve: Curve3D = s.curve
	var off := curve.get_closest_offset(Vector3(px, 0.0, pz))
	var cp := curve.sample_baked(off)
	var rel := Vector2(px - cp.x, pz - cp.z)
	var dist := rel.length()
	if dist >= float(q.dist):
		return q
	var fwd: Vector3 = s.forward
	var right := Vector2(-fwd.z, fwd.x)
	return {
		"dist": dist,
		"height": (s.points as PackedVector3Array)[0].y,
		"side": 1.0 if rel.dot(right) >= 0.0 else -1.0,
		"along": s.along,
		"index": _index_at(s.along),
		"surface": "snow",
		"half_width": SNOW_HALF_WIDTH,
		"stub": true,
	}


## Halbe Fahrbahnbreite (ohne Bankett) bei Lauflänge d.
func half_width_at(d: float) -> float:
	return half_widths[_index_at(d)]


## Höhe des Geländes an (px, pz) – identisch zur Mesh-Erzeugung (bis auf Dreiecks-Interpolation).
func terrain_height_at(px: float, pz: float) -> float:
	return _terrain_height(px, pz, nearest_any(px, pz))


# =====================================================================
# Aufbau
# =====================================================================

func build() -> void:
	var t0 := Time.get_ticks_msec()
	if _gen != null and is_instance_valid(_gen):
		_gen.free()
	def = Stages.get_def(stage_id)
	snowy = condition in ["winter", "sturm"] or condition in Stages.NORTH
	run_id = Stages.run_id(stage_id, condition)
	layout = def.layout
	flat_beyond = float(def.get("apron", FLAT_BEYOND))
	junction_segment = def.junction
	_gen = Node3D.new()
	_gen.name = "Generated"
	add_child(_gen)

	_rng = RandomNumberGenerator.new()
	_rng.seed = int(def.seed)
	_noise = FastNoiseLite.new()
	_noise.seed = int(def.seed)
	_noise.frequency = 0.035
	_noise.fractal_octaves = 3
	tree_positions.clear()
	knockables.clear()
	_knock_start.clear()
	_knock_cool.clear()
	_bendables.clear()
	_active_bend.clear()
	_mm_by_name.clear()
	furniture_positions.clear()
	guardrail_points.clear()
	drifts.clear()
	rock_positions.clear()
	obstacle_positions.clear()
	_reserved.clear()
	_spot_hash.clear()
	_hashed_reserved = 0
	_hashed_trees = 0

	_compute_centerline()
	change_to = 0.0
	if Stages.CHANGE.has(condition):
		var r := RandomNumberGenerator.new()
		r.seed = int(def.seed) + 77
		change_from = finish_dist * r.randf_range(0.28, 0.42)
		change_to = change_from + 420.0
	_land = Landscape.new(self)
	_build_materials()
	_build_road()
	if condition == "sturm":
		_build_drifts()
	_build_terrain()
	if not def.has("circuit"):
		_build_finish_bale()
	_place_markers()
	service_park = null
	if def.has("service_at"):
		_build_service_park()
	if def.has("circuit"):   # Rennstrecke: Tore, Zuschauer und Streckenrand baut circuit.gd
		gates.clear()
		_flags.clear()
	else:
		_build_banners()
		_build_gates()
		_build_spectator_zones()
		_build_hay_bales()
		var snow := _snow_ranges()
		for k in snow.size():
			_build_snow_road_furniture(snow[k], k)
		for k in _stubs.size():
			_use_stub(k)
			_build_junction(k)
		_use_stub(0)
		_build_cones()
		_build_rocks()
	_land.build_near()
	if def.terrain == "valley":
		_build_trees()
	_land.build_far()
	_finalize_bendables()
	if not Engine.is_editor_hint():
		var weather := Weather.new()
		weather.name = "Weather"
		weather.condition = condition
		weather.moor = def.has("zones") and def.zones.any(func(z: Array) -> bool: return z[2] == "moor")
		weather.track = self
		_gen.add_child(weather)
	if not Engine.is_editor_hint():
		print("TrackBuilder: Strecke %.0f m in %d ms aufgebaut (%d Bäume)." % [
			total_length, Time.get_ticks_msec() - t0, tree_positions.size()])


# ---------------------------------------------------------------------
# Mittellinie
# ---------------------------------------------------------------------

func _compute_centerline() -> void:
	points.clear()
	forwards.clear()
	dists.clear()
	curvature.clear()
	sample_surface.clear()
	sample_special.clear()
	segment_start.clear()
	sections.clear()

	var flat: Array[Vector2] = [Vector2.ZERO]
	var dl: Array[float] = [0.0]
	var kd := PackedFloat32Array([0.0])
	var kh := PackedFloat32Array([float(def.get("start_height", 0.0))])
	sample_surface.append(layout[0][2])
	sample_special.append(layout[0][4] if layout[0].size() > 4 else "")
	curvature.append(0.0)
	var x := 0.0
	var z := 0.0
	var a := 0.0
	var d := 0.0
	for seg: Array in layout:
		segment_start.append(d)
		var length: float = seg[0]
		var turn := deg_to_rad(seg[1])
		var n := maxi(1, roundi(length / STEP))
		var ds := length / n
		for k in n:
			var t := (k + 0.5) / n
			var kappa := turn / length * (1.0 - cos(TAU * t))
			a += kappa * ds
			x += -sin(a) * ds
			z += -cos(a) * ds
			d += ds
			flat.append(Vector2(x, z))
			dl.append(d)
			sample_surface.append(seg[2])
			sample_special.append(seg[4] if seg.size() > 4 else "")
			curvature.append(kappa)
		kd.append(d)
		kh.append(seg[3])
	total_length = d
	finish_dist = float(def.get("finish_at", total_length - FINISH_BEFORE_END))

	lap = float(def.get("lap", 0.0))
	laps = int(def.get("laps", 1))
	lap_end = float(def.get("lap_end", 0.0))
	_lap_hint = 0.0
	for i in flat.size():
		dists.append(dl[i])
		points.append(Vector3(flat[i].x, _hermite(dl[i], kd, kh), flat[i].y))
	for i in points.size():
		var i0 := maxi(i - 1, 0)
		var i1 := mini(i + 1, points.size() - 1)
		forwards.append((points[i1] - points[i0]).normalized())

	_heights_kd = kd
	_heights_kh = kh
	if lap > 0.0:
		_close_lap()

	# Flache Kurve für schnelle Nächster-Punkt-Abfragen (C++-seitig).
	_flat_curve = Curve3D.new()
	_flat_curve.bake_interval = 1.0
	for p in points:
		_flat_curve.add_point(Vector3(p.x, 0.0, p.z))

	# Abschnitte (zusammenhängende Läufe gleichen Untergrunds)
	var s := 0
	for i in range(1, points.size() + 1):
		if i == points.size() or sample_surface[i] != sample_surface[s]:
			var e := mini(i, points.size() - 1)
			sections.append({
				"surface": sample_surface[s],
				"start_index": s,
				"end_index": e,
				"start_dist": dists[s],
				"end_dist": dists[e],
			})
			s = i

	# Fahrbahnbreite: im Schnee breiter, mit weichem Übergang
	half_widths.clear()
	var snow := _snow_ranges()
	for i in points.size():
		var di := dists[i]
		var w := 0.0
		for r in snow:
			if di < r.x:
				w = maxf(w, smoothstep(r.x - WIDTH_BLEND, r.x, di))
			elif di > r.y:
				w = maxf(w, 1.0 - smoothstep(r.y, r.y + WIDTH_BLEND, di))   # Einmündung breit
			else:
				w = 1.0
		half_widths.append(float(def.width) * 0.5 if def.has("width") else lerpf(HALF_WIDTH, SNOW_HALF_WIDTH, w))
	_snow_b = snow[0].y if not snow.is_empty() else -INF
	hang_start = 0.0
	hang_end = 0.0
	if def.has("hang"):
		hang_start = segment_start[int(def.hang[0])] + float(def.hang[1])
		hang_end = segment_start[int(def.hang[2])] + float(def.hang[3])
	rails = _ranges("rails")
	walls = _ranges("walls")
	tilts = _ranges("tilt")

	# Gesperrte Straßenfortsetzung geradeaus hinter dem Abzweig (ohne Wölbung,
	# 3 mm unter der Etappenfahrbahn, damit diese im Überlappungsbereich oben liegt)
	_stubs.clear()
	if junction_segment >= 0:
		_add_stub(segment_start[junction_segment], 1.0, junction_segment)
	# Einmündung: die Straße kommt von hinten, gespiegelter Abzweig am Kurvenende
	if def.has("merge"):
		_add_stub(segment_start[int(def.merge) + 1], -1.0, int(def.merge))
	_use_stub(0)

	# Pfad für andere Systeme (z. B. Beifahrer, Fortschritt)
	var path := Path3D.new()
	path.name = "Centerline"
	path.curve = Curve3D.new()
	for i in range(0, points.size(), 5):
		path.curve.add_point(points[i])
	path.curve.add_point(points[points.size() - 1])
	_gen.add_child(path)


var _heights_kd := PackedFloat32Array()
var _heights_kh := PackedFloat32Array()


## Alle Runden liegen exakt auf der ersten. Die Zielgerade taucht an der Weiche ein wenig unter die
## Kurve, sonst flimmern die beiden Fahrbahnen ineinander.
func _close_lap() -> void:
	var n := 0
	while dists[n] < lap - 0.01:
		n += 1
	var off := Vector3.ZERO
	for i in range(n, points.size()):
		if dists[i] < lap_end + 0.01:
			off = points[i - n] - points[i]
			points[i] = points[i - n]
			forwards[i] = forwards[i - n]
		else:
			points[i] += off + Vector3.DOWN * 0.04 * (1.0 - smoothstep(30.0, 60.0, dists[i] - lap_end)) * smoothstep(0.0, 1.0, dists[i] - lap_end)


## Bereiche aus den Etappendaten in Lauflängen umgerechnet.
func _ranges(key: String) -> Array[Vector3]:
	var list: Array[Vector3] = []
	for e: Array in def.get(key, []):
		list.append(Vector3(segment_start[int(e[0])] + float(e[1]), segment_start[int(e[2])] + float(e[3]), e[4]))
	return list


## 0..1: liegt `along` auf dieser Seite in einem der Bereiche? Weiche Enden.
static func range_weight(list: Array[Vector3], along: float, side: float, blend := 14.0) -> float:
	var w := 0.0
	for r in list:
		if r.z == side:
			w = maxf(w, smoothstep(r.x, r.x + blend, along) * (1.0 - smoothstep(r.y - blend, r.y, along)))
	return w


func _on_rail(d: float, side: float) -> bool:
	for r in rails:
		if r.z == side and d > r.x - 4.0 and d < r.y + 4.0:
			return true
	return false


func _add_stub(along: float, dir: float, segment: int) -> void:
	var j := _index_at(along)
	var jf := Vector3(forwards[j].x, 0.0, forwards[j].z).normalized() * dir
	var pts := PackedVector3Array()
	var curve := Curve3D.new()
	curve.bake_interval = 1.0
	for k in int(STUB_LENGTH) + 1:
		var sp := points[j] + jf * k + Vector3.DOWN * 0.003
		sp.y = points[j].y - 0.003
		pts.append(sp)
		curve.add_point(Vector3(sp.x, 0.0, sp.z))
	# Außenseite der Kurve, vom Straßenende aus gesehen (+1 rechts)
	var out_side := signf(float(layout[segment][1])) * dir
	_stubs.append({"points": pts, "curve": curve, "forward": jf, "along": along, "out_side": out_side})


func _use_stub(k: int) -> void:
	if _stubs.is_empty():
		return
	stub_points = _stubs[k].points
	_stub_curve = _stubs[k].curve
	_stub_forward = _stubs[k].forward


## Serviceplatz hinter dem Ziel: Zelt mit Mannschaft, davor ein Tor.
func _build_service_park() -> void:
	service_park = ServicePark.new()
	service_park.name = "ServicePark"
	service_park.transform = transform_at(def.service_at)
	_gen.add_child(service_park)
	service_park.build(self)
	_gate(float(def.service_at) - 45.0, "SERVICE", false)


func _built_over(d: float) -> bool:
	return _land.coast != null and _land.coast.built_over(d)


## Im Tunnel? (Lauflänge)
func roofed(d: float) -> bool:
	return _land != null and _land.coast != null and _land.coast.roofed(d)


## Rund ums Teamzelt bleibt der Straßenrand frei.
func _in_park(d: float) -> bool:
	return def.has("service_at") and absf(d - float(def.service_at)) < 18.0


func _build_finish_bale() -> void:
	var bale := FinishBale.new()
	bale.name = "FinishBale"
	var straw: StandardMaterial3D = _mats["hay"].duplicate()
	straw.uv1_scale = Vector3(5.0, 7.0, 1.0)   # riesiger Ballen, trotzdem kleine Pixel
	bale.hay = straw
	bale.band = _mat(_tex_noise(16, Color(0.86, 0.13, 0.10), 0.05, 97))
	bale.transform = transform_at(total_length)
	bale.position = points[points.size() - 1]
	_gen.add_child(bale)


## Schneesturm: Verwehungen, die von einer Seite in die Fahrbahn ragen. Dort ist
## wenig Grip, daneben bleibt eine freie Spur. Immer an denselben Stellen.
func _build_drifts() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(def.seed) + 505
	var mat := _mat(_tex_noise(32, Color(0.93, 0.95, 1.0), 0.025, 98))
	var stay_clear: Array[float] = [segment_start[junction_segment]]
	if def.has("merge"):
		stay_clear.append(segment_start[int(def.merge)])
	if def.has("stream"):
		stay_clear.append(def.stream.at)
	var d := start_dist + 90.0
	var side := 1.0
	while d < finish_dist - 60.0:
		var length := r.randf_range(15.0, 25.0)
		var cover := r.randf_range(0.50, 0.72)      # Anteil der Fahrbahnbreite
		var gap := r.randf_range(90.0, 170.0)
		side = -side if r.randf() < 0.65 else side
		var ok := true
		for c in stay_clear:
			ok = ok and (d + length < c - 45.0 or d > c + 60.0)
		for k in range(0, int(length), 3):
			ok = ok and absf(curvature[_index_at(d + k)]) < 0.022
		if not ok:
			d += 20.0
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rows := int(length)
		var cols := 7
		for a in rows + 1:
			var i := _index_at(d + a)
			var outer := half_widths[i] + SHOULDER
			var t := float(a) / rows
			var reach := outer * 2.0 * cover * pow(sin(PI * clampf(t, 0.02, 0.98)), 0.5) + r.randf_range(-0.35, 0.35)
			for b in cols:
				var u := float(b) / (cols - 1)
				var lat := side * (outer - maxf(reach, 0.3) * u)
				var crown := CROWN * (1.0 - pow(lat / outer, 2.0))
				var bump := 0.02 + 0.07 * sin(PI * t) * (1.0 - u * u)
				st.set_uv(Vector2(lat, float(a)) / 4.0)
				st.add_vertex(points[i] + _right_at(i) * lat + Vector3.UP * (crown + bump))
		for a in rows:
			for b in cols - 1:
				var p0 := a * cols + b
				var quad := [p0, p0 + 1, p0 + cols, p0 + 1, p0 + cols + 1, p0 + cols] if side > 0.0 \
						else [p0, p0 + cols, p0 + 1, p0 + 1, p0 + cols, p0 + cols + 1]
				for v: int in quad:
					st.add_index(v)
		st.generate_normals()
		var mesh := st.commit()
		mesh.surface_set_material(0, mat)
		var body := _static_body("RoadDrift%d" % int(d), "snow_deep")
		body.set_meta("road", true)
		_add_mesh_and_trimesh(body, mesh)
		drifts.append(Vector3(d, d + length, side))
		d += length + gap


## Anteile bei Lauflänge d: r Schnee, g Matsch, b schmutziger Schnee (Rest Schotter).
func surface_mix(d: float, blend := SURFACE_BLEND) -> Color:
	var c := Color(0, 0, 0)
	for k in sections.size():
		var sec: Dictionary = sections[k]
		var w := 1.0
		if k > 0:
			w *= smoothstep(sec.start_dist - blend, sec.start_dist + blend, d)
		if k < sections.size() - 1:
			w *= 1.0 - smoothstep(sec.end_dist - blend, sec.end_dist + blend, d)
		if sec.surface == "snow":
			c.r += w
			if k > 0:
				c.b = maxf(c.b, 1.0 - smoothstep(5.0, 55.0, absf(d - float(sec.start_dist))))
			if k < sections.size() - 1:
				c.b = maxf(c.b, 1.0 - smoothstep(5.0, 55.0, absf(d - float(sec.end_dist))))
		elif sec.surface == "mud":
			c.g += w
	return c


func _height_from_dist(d: float) -> float:
	return _hermite(d, _heights_kd, _heights_kh)


func _hermite(d: float, kd: PackedFloat32Array, kh: PackedFloat32Array) -> float:
	var n := kd.size()
	d = clampf(d, kd[0], kd[n - 1])
	var i := 0
	while i < n - 2 and d > kd[i + 1]:
		i += 1
	var d0 := kd[i]
	var d1 := kd[i + 1]
	var span := d1 - d0
	var t := (d - d0) / span
	var m0 := _knot_slope(i, kd, kh)
	var m1 := _knot_slope(i + 1, kd, kh)
	var t2 := t * t
	var t3 := t2 * t
	return (2.0 * t3 - 3.0 * t2 + 1.0) * kh[i] + (t3 - 2.0 * t2 + t) * span * m0 \
		+ (-2.0 * t3 + 3.0 * t2) * kh[i + 1] + (t3 - t2) * span * m1


func _knot_slope(i: int, kd: PackedFloat32Array, kh: PackedFloat32Array) -> float:
	if i <= 0 or i >= kd.size() - 1:
		return 0.0
	return (kh[i + 1] - kh[i - 1]) / (kd[i + 1] - kd[i - 1])


func _index_at(d: float) -> int:
	var i := dists.bsearch(clampf(d, 0.0, total_length))
	return clampi(i, 0, points.size() - 1)


func _point_at(d: float) -> Vector3:
	var i := _index_at(d)
	if i == 0:
		return points[0]
	var d0 := dists[i - 1]
	var t := 0.0 if dists[i] == d0 else clampf((d - d0) / (dists[i] - d0), 0.0, 1.0)
	return points[i - 1].lerp(points[i], t)


func _right_at(i: int) -> Vector3:
	var f := forwards[i]
	return Vector3(-f.z, 0.0, f.x).normalized()


# ---------------------------------------------------------------------
# Materialien und Pixeltexturen
# ---------------------------------------------------------------------

func _build_materials() -> void:
	_mats.clear()
	for n: String in ["road", "ground"]:
		var m := ShaderMaterial.new()
		m.shader = SURFACE_SHADER
		m.set_shader_parameter("road", n == "road")
		_mats[n] = m
	var tex := {"tex_gravel": _tex_road("gravel"), "tex_mud": _tex_road("mud"),
		"tex_snow": _tex_snow_road(false) if snowy else _tex_asphalt(false),
		"tex_dirty": _tex_snow_road(true) if snowy else _tex_asphalt(true),
		"ground_forest": _tex_ground("forest"), "ground_mud": _tex_ground("mud"),
		"ground_snow": _tex_ground("snow" if snowy or condition == "einbruch" else "forest"), "far_grain": Landscape.grain(self)}
	for n: String in ["road", "ground"]:
		_mats[n].set_shader_parameter("wet", {"regen": 1.0, "nebel": 0.55, "nacht": 1.0}.get(condition, 0.0))
		_mats[n].set_shader_parameter("snow_cover", 0.0 if condition != "sturm" and not (snowy and def.has("alps")) else (0.42 if n == "road" else 1.0))
		_mats[n].set_shader_parameter("splat_snow", 0.0 if condition == "einbruch" else 1.0)
	for n: String in tex:
		_mats.road.set_shader_parameter(n, tex[n])
		_mats.ground.set_shader_parameter(n, tex[n])
	if def.has("sea") or def.has("alps"):
		_mats.ground.set_shader_parameter("tint_grain", 0.16)
		_mats.ground.set_shader_parameter("strata", 1.0 if _land.coast is Landscape.Desert and _has_zone("canyon") else 0.0)
	if def.has("circuit"):
		_mats["road_snow"] = _land.circuit.asphalt()
		var floor_tex: Texture2D = _land.circuit.floor_tex()
		if floor_tex:
			for n in ["ground_forest", "ground_mud", "ground_snow"]:
				_mats.ground.set_shader_parameter(n, floor_tex)
	for s: String in SPECIAL:
		if s in sample_special:
			_mats["road_" + s] = _special_road(s)
	_mats["trunk"] = _mat(_tex_noise(16, Color(0.36, 0.25, 0.16), 0.10, 7))
	_mats["crown"] = _mat(_tex_crown(false))
	_mats["crown_snow"] = _mat(_tex_crown(snowy))
	_mats["rock"] = _mat(_tex_noise(16, Color(0.46, 0.46, 0.48) if not def.has("desert") else Color(0.62, 0.34, 0.20), 0.14, 11))
	_mats["hay"] = _mat(_tex_noise(16, Color(0.78, 0.66, 0.36), 0.12, 13))
	_mats["post"] = _mat(_tex_noise(8, Color(0.85, 0.85, 0.82), 0.05, 17))
	var tape := _mat(_tex_tape())
	tape.cull_mode = BaseMaterial3D.CULL_DISABLED
	tape.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats["tape"] = tape
	var delin := _mat(_tex_delineator())
	_mats["delineator"] = delin
	var rail := _mat(_tex_rail())
	rail.cull_mode = BaseMaterial3D.CULL_DISABLED
	rail.metallic = 0.5
	rail.roughness = 0.55
	_mats["rail"] = rail
	_mats["metal"] = _mat(_tex_noise(8, Color(0.55, 0.57, 0.6), 0.04, 29))
	_mats["wood"] = _mat(_tex_noise(8, Color(0.32, 0.24, 0.17), 0.06, 31))
	var wire := _mat(_tex_noise(2, Color(0.12, 0.12, 0.13), 0.0, 37))
	wire.cull_mode = BaseMaterial3D.CULL_DISABLED
	wire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats["wire"] = wire
	var under := _mat(_tex_ground("forest"))
	under.albedo_color = Color(0.55, 0.6, 0.5)
	_mats["under"] = under


func _has_zone(z: String) -> bool:
	return def.get("zones", []).any(func(e: Array) -> bool: return e[2] == z)


## Fahrbahn aus Sand, Pflaster oder Bohlen: überall dieselbe Textur, am Rand nicht ausgefranst
func _special_road(kind: String) -> ShaderMaterial:
	var m := (_mats.road as ShaderMaterial).duplicate() as ShaderMaterial
	var tex := _tex_special(kind)
	for n in ["tex_gravel", "tex_mud", "tex_snow", "tex_dirty"]:
		m.set_shader_parameter(n, tex)
	m.set_shader_parameter("own_edge", not kind in ["piste", "fels"])   # dort läuft der Rand in den Sand aus
	if kind == "ash":   # die Asche ist warm, da bleibt kaum Schnee liegen
		m.set_shader_parameter("snow_cover", 0.10)
	return m


func _tex_special(kind: String) -> ImageTexture:
	var r := _px_rng(kind.length() * 7 + 3)
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var c: Color
			match kind:
				"cobble":
					var row := y / 4
					var xx := x + (row % 2) * 3
					c = Color(0.36, 0.35, 0.36).lerp(Color(0.55, 0.52, 0.49), float((row * 37 + (xx / 6) * 91) % 17) / 17.0)
					if y % 4 == 0 or xx % 6 == 0:
						c = Color(0.20, 0.20, 0.21)
					if x < 5 or x > 58:   # Bordstein
						c = Color(0.50, 0.49, 0.47) if y % 8 else Color(0.25, 0.25, 0.25)
				"ice":
					var worn := x in [12, 13, 14, 15, 16, 47, 48, 49, 50, 51]
					var roll := r.randf()
					c = Color(0.40, 0.63, 0.77) if worn else Color(0.56, 0.76, 0.87)
					if x < 7 + (y * 7 % 13) % 5 or x > 56 - (y * 5 % 11) % 5:
						c = Color(0.88, 0.92, 0.97)
					elif roll < (0.05 if worn else 0.24):
						c = Color(0.86, 0.92, 0.97)
					elif roll > 0.93:
						c = Color(0.30, 0.52, 0.68)
				"ash":
					var roll := r.randf()
					c = Color(0.20, 0.20, 0.22)
					if x in [13, 14, 15, 16, 17, 46, 47, 48, 49, 50]:
						c = Color(0.13, 0.13, 0.15)
					elif roll < 0.12:
						c = Color(0.34, 0.32, 0.33)
					elif roll < 0.18:
						c = Color(0.62, 0.66, 0.71)
				"piste":
					var roll := r.randf()
					c = Color(0.80, 0.57, 0.31) if roll < 0.7 else Color(0.74, 0.51, 0.27)
					if x in [16, 17, 18, 19, 20, 43, 44, 45, 46, 47] and (y + (x % 5)) % 4 < 3:   # Profil der Reifen
						c = Color(0.62, 0.41, 0.21)
				"fels":
					var roll := r.randf()
					c = Color(0.72, 0.42, 0.24)
					if roll < 0.18:
						c = Color(0.82, 0.54, 0.34)
					elif roll < 0.34:
						c = Color(0.56, 0.30, 0.17)
					if x in [14, 15, 16, 17, 18, 45, 46, 47, 48, 49] and roll > 0.3:
						c = Color(0.62, 0.35, 0.20)
				"salz":
					c = Color(0.93, 0.91, 0.89) if r.randf() < 0.75 else Color(0.86, 0.83, 0.81)
					if x in [16, 17, 18, 19, 44, 45, 46, 47]:
						c = Color(0.80, 0.76, 0.73)
				"planks":
					var row := y / 5
					c = Color(0.33, 0.26, 0.19).lerp(Color(0.50, 0.42, 0.32), float((row * 53) % 13) / 13.0)
					if y % 5 == 0 and y < 64:
						c = Color(0.10, 0.09, 0.08)
					if x < 6 + (row * 7) % 4 or x > 57 - (row * 5) % 4:
						c = Color(0.20, 0.22, 0.13)
					elif x in [16, 17, 46, 47] and y % 5 == 2:   # Nägel
						c = Color(0.18, 0.17, 0.17)
				_:
					c = Color(0.80, 0.69, 0.47)
					if x in [17, 18, 19, 20, 43, 44, 45, 46]:
						c = Color(0.66, 0.55, 0.36)
					elif x < 6 or x > 57:
						c = Color(0.84, 0.74, 0.52)
					var roll := r.randf()
					if roll < 0.12:
						c = Color(0.88, 0.79, 0.58)
					elif roll < 0.22:
						c = Color(0.70, 0.60, 0.40)
			img.set_pixel(x, y, _vary(c, r, 0.02))
	return _img_tex(img)


func _mat(tex: Texture2D, vertex_color := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = 1.0
	m.vertex_color_use_as_albedo = vertex_color
	return m


func _img_tex(img: Image) -> ImageTexture:
	return ImageTexture.create_from_image(img)


func _px_rng(salt: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = SEED * 31 + salt
	return r


func _vary(c: Color, r: RandomNumberGenerator, amount: float) -> Color:
	var v := r.randf_range(-amount, amount)
	return Color(clampf(c.r + v, 0, 1), clampf(c.g + v, 0, 1), clampf(c.b + v, 0, 1))


## Fahrbahn: 32x32, U über die ganze Breite inkl. Bankett (8,5 m), V wiederholt alle 8,5 m.
func _tex_road(kind: String) -> ImageTexture:
	var r := _px_rng(kind.length() * 3 + 1)
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var base: Color
	var rut: Color
	var edge: Color
	var fleck_a: Color
	var fleck_b: Color
	match kind:
		"mud":
			base = Color(0.36, 0.25, 0.15)
			rut = Color(0.24, 0.16, 0.10)
			edge = Color(0.30, 0.28, 0.14)
			fleck_a = Color(0.45, 0.33, 0.21)
			fleck_b = Color(0.20, 0.17, 0.16)
		"snow":
			base = Color(0.88, 0.91, 0.96)
			rut = Color(0.70, 0.76, 0.86)
			edge = Color(0.95, 0.96, 0.99)
			fleck_a = Color(0.80, 0.85, 0.94)
			fleck_b = Color(0.98, 0.98, 1.0)
		_:
			base = Color(0.60, 0.53, 0.41)
			rut = Color(0.50, 0.44, 0.34)
			edge = Color(0.40, 0.44, 0.26)
			fleck_a = Color(0.72, 0.66, 0.55)
			fleck_b = Color(0.42, 0.37, 0.30)
	for y in 32:
		for x in 32:
			var c := base
			if x in [9, 10, 21, 22]:
				c = rut
			elif x <= 3 or x >= 28:
				c = edge.lerp(base, 0.35 if (x == 3 or x == 28) else 0.0)
			var roll := r.randf()
			if roll < 0.12:
				c = fleck_a
			elif roll < 0.22:
				c = fleck_b
			img.set_pixel(x, y, _vary(c, r, 0.03))
	if kind == "mud":
		# Pfützen: dunkle, leicht bläuliche Flecken, kachelbar
		for k in 5:
			var cx := r.randi_range(0, 31)
			var cy := r.randi_range(0, 31)
			var w := r.randi_range(2, 4)
			var h := r.randi_range(1, 3)
			for dy in range(-h, h + 1):
				for dx in range(-w, w + 1):
					if absf(dx) / w + absf(dy) / max(h, 1) <= 1.2:
						var puddle := Color(0.17, 0.17, 0.19) if (dx + dy) % 3 != 0 else Color(0.28, 0.30, 0.34)
						img.set_pixel(posmod(cx + dx, 32), posmod(cy + dy, 32), puddle)
	return _img_tex(img)


## Schnee-Landstraße: 32x32 über 9,5 m Breite (Fahrbahn 7,5 m + Bankett).
## Festgefahrene Schneedecke, in den Radspuren schimmert Asphalt durch,
## verwehte Mittel- und Randmarkierung, lockerer Schnee auf dem Bankett.
func _tex_snow_road(dirty: bool) -> ImageTexture:
	var r := _px_rng(97)
	var dirt := _px_rng(101)
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var packed := Color(0.80, 0.83, 0.88)
	var asphalt := Color(0.22, 0.23, 0.26)
	var slush := Color(0.56, 0.59, 0.64)
	var loose := Color(0.66, 0.69, 0.75)   # graues, geräumtes Bankett (Kontrast zum Feld)
	var marking := Color(0.95, 0.93, 0.80)
	for y in 32:
		for x in 32:
			var c := packed
			var roll := r.randf()
			if x <= 2 or x >= 29:
				c = loose if roll > 0.25 else Color(0.56, 0.58, 0.63)
			elif x in [6, 7, 12, 13, 18, 19, 24, 25]:
				# Radspuren: Asphalt / Matschschnee, Ränder der Spur seltener frei
				var inner := x in [7, 12, 19, 24]
				if roll < (0.62 if inner else 0.38):
					c = asphalt
				elif roll < 0.85:
					c = slush
			elif (x == 3 or x == 28) and roll < 0.75:
				c = marking   # Randlinie, halb verweht
			elif (x == 15 or x == 16) and y < 12 and roll < 0.5:
				c = marking   # Mittelleitlinie (Strich 3,6 m, Lücke 5,9 m), verweht
			elif roll < 0.10:
				c = Color(0.88, 0.90, 0.95)
			elif roll < 0.16:
				c = Color(0.72, 0.75, 0.80)
			if dirty and x >= 4 and x <= 27 and dirt.randf() < (0.5 if c == asphalt or c == slush else 0.22):
				c = Color(0.40, 0.29, 0.18) if dirt.randf() < 0.6 else Color(0.50, 0.44, 0.33)
			img.set_pixel(x, y, _vary(c, r, 0.02))
	return _img_tex(img)


## Landstraße ohne Schnee: gleicher Aufbau wie _tex_snow_road, nur Asphalt.
func _tex_asphalt(dirty: bool) -> ImageTexture:
	var r := _px_rng(113)
	var dirt := _px_rng(127)
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var base := Color(0.33, 0.34, 0.36)
	var worn := Color(0.40, 0.41, 0.42)
	var marking := Color(0.88, 0.87, 0.80)
	for y in 32:
		for x in 32:
			var c := base
			var roll := r.randf()
			if x <= 2 or x >= 29:
				c = Color(0.46, 0.43, 0.36) if roll < 0.6 else Color(0.34, 0.40, 0.22)   # Bankett
			elif x == 3 or x == 28:
				c = marking if roll > 0.08 else base
			elif (x == 15 or x == 16) and y < 12:
				c = marking if roll > 0.10 else base
			elif x in [6, 7, 12, 13, 18, 19, 24, 25]:
				c = worn
			elif roll < 0.05:
				c = Color(0.25, 0.26, 0.28)
			if dirty and dirt.randf() < 0.42:
				c = Color(0.44, 0.35, 0.24) if dirt.randf() < 0.6 else Color(0.55, 0.48, 0.37)
			img.set_pixel(x, y, _vary(c, r, 0.02))
	return _img_tex(img)


func _tex_delineator() -> ImageTexture:
	# Leitpfosten: weiß, oben schwarzes Band mit orangem Rückstrahler
	var img := Image.create(4, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.93, 0.93, 0.9))
	for y in range(0, 4):
		for x in 4:
			img.set_pixel(x, y, Color(0.08, 0.08, 0.08))
	img.set_pixel(1, 1, Color(0.95, 0.55, 0.1))
	img.set_pixel(1, 2, Color(0.95, 0.55, 0.1))
	return _img_tex(img)


func _tex_rail() -> ImageTexture:
	var img := Image.create(4, 6, false, Image.FORMAT_RGBA8)
	var rows := [0.72, 0.55, 0.66, 0.66, 0.55, 0.72]
	for y in 6:
		for x in 4:
			var v: float = rows[y]
			img.set_pixel(x, y, Color(v, v + 0.01, v + 0.03))
	return _img_tex(img)


## Warnschild "Kurve": rot umrandetes Dreieck mit schwarzem Pfeil (rechts; links = gespiegelt).
func _tex_curve_sign(left: bool) -> ImageTexture:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var red := Color(0.80, 0.10, 0.08)
	var white := Color(0.96, 0.96, 0.94)
	for y in range(1, 15):
		var half := (y - 1) * 7.6 / 13.0
		for x in 16:
			var dx := absf(x + 0.5 - 8.0)
			if dx > half + 0.5:
				continue
			var border := y >= 13 or dx > half - 1.6
			img.set_pixel(x, y, red if border else white)
	var black := Color(0.06, 0.06, 0.06)
	for px: Vector2i in [Vector2i(6, 11), Vector2i(6, 10), Vector2i(6, 9), Vector2i(7, 8),
			Vector2i(8, 7), Vector2i(9, 7), Vector2i(9, 6), Vector2i(9, 8), Vector2i(10, 7)]:
		img.set_pixel(px.x, px.y, black)
	if left:
		img.flip_x()
	return _img_tex(img)


func _tex_ground(kind: String) -> ImageTexture:
	var r := _px_rng(kind.length() * 5 + 2)
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var base: Color
	var spots: Array[Color]
	if def.has("desert"):
		kind = "dune"
	match kind:
		"dune":
			base = Color(0.84, 0.60, 0.33)
			spots = [Color(0.88, 0.66, 0.39), Color(0.76, 0.51, 0.27), Color(0.80, 0.55, 0.30)]
		"mud":
			base = Color(0.27, 0.29, 0.16)
			spots = [Color(0.34, 0.25, 0.15), Color(0.20, 0.22, 0.12), Color(0.33, 0.36, 0.19)]
		"snow":
			base = Color(0.90, 0.92, 0.97)
			spots = [Color(0.78, 0.83, 0.93), Color(1.0, 1.0, 1.0), Color(0.84, 0.88, 0.95)]
		_:
			base = Color(0.26, 0.38, 0.19) if not def.has("sea") else Color(0.33, 0.44, 0.21)
			spots = [Color(0.34, 0.45, 0.22), Color(0.19, 0.28, 0.14), Color(0.38, 0.31, 0.18)]
			if def.has("sea"):
				spots = [Color(0.38, 0.49, 0.25), Color(0.29, 0.39, 0.19), Color(0.42, 0.47, 0.27)]
	for y in 32:
		for x in 32:
			var c := base
			var roll := r.randf()
			if roll < 0.18:
				c = spots[0]
			elif roll < 0.32:
				c = spots[1]
			elif roll < 0.38:
				c = spots[2]
			img.set_pixel(x, y, _vary(c, r, 0.025))
	return _img_tex(img)


func _tex_noise(size: int, base: Color, amount: float, salt: int) -> ImageTexture:
	var r := _px_rng(salt)
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			img.set_pixel(x, y, _vary(base, r, amount))
	return _img_tex(img)


func _tex_crown(snowy: bool) -> ImageTexture:
	var r := _px_rng(23 if snowy else 19)
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var c := Color(0.13, 0.27, 0.17) if (y % 4) != 0 else Color(0.09, 0.19, 0.12)
			if snowy and r.randf() < 0.45:
				c = Color(0.90, 0.93, 0.98)
			img.set_pixel(x, y, _vary(c, r, 0.03))
	return _img_tex(img)


func _tex_tape() -> ImageTexture:
	var img := Image.create(8, 2, false, Image.FORMAT_RGBA8)
	for y in 2:
		for x in 8:
			img.set_pixel(x, y, Color(0.9, 0.12, 0.1) if x < 4 else Color(0.95, 0.95, 0.95))
	return _img_tex(img)


# ---------------------------------------------------------------------
# Fahrbahn
# ---------------------------------------------------------------------

func _build_road() -> void:
	# Querschnitt: Bankett-Außenrand liegt exakt auf Geländehöhe (= Höhe der
	# Mittellinienkurve), zur Mitte hin flach gewölbt (CROWN). Kein Damm.
	# Läufe gleichen Materials -> je ein StaticBody3D mit metadata/surface.
	var keys := PackedStringArray()
	for i in points.size():
		var k := sample_surface[i]
		if k == "snow" and dists[i] > _snow_b - DIRTY_LENGTH and dists[i] <= _snow_b:
			k = "snow_dirty"
		if sample_special[i] != "":
			k = sample_special[i]
		keys.append("" if passed_twice(dists[i]) or def.has("free") else k)   # freie Fahrt: nur Gelände, keine Fahrbahn
	var counter := {}
	var s := 0
	for i in range(1, points.size() + 1):
		if i < points.size() and keys[i] == keys[s]:
			continue
		var e := mini(i, points.size() - 1)
		var key := keys[s]
		if key == "":
			s = i
			continue
		var surf := sample_special[s] if key in SPECIAL else sample_surface[s]
		var rights := PackedVector3Array()
		for r in range(s, e + 1):
			rights.append(_right_at(r))
		var mixes := PackedColorArray()
		for r in range(s, e + 1):
			mixes.append(surface_mix(dists[r]))
		var mesh := _ribbon(points.slice(s, e + 1), rights, half_widths.slice(s, e + 1),
			dists.slice(s, e + 1), mixes, CROWN)
		mesh.surface_set_material(0, _mats.get("road_" + key, _mats.road))
		counter[key] = int(counter.get(key, 0)) + 1
		var body := _static_body("Road_%s_%d" % [key, counter[key]], surf)
		body.set_meta("road", true)   # Grip gleicht sich hier beim Wechsel an (car.gd)
		_add_mesh_and_trimesh(body, mesh)
		s = i

	# Gesperrte Fortsetzung der Landstraße (eben, damit sie bündig unter der
	# Etappenfahrbahn herausläuft)
	for nr in _stubs.size():
		_use_stub(nr)
		var n := stub_points.size()
		var rights := PackedVector3Array()
		var hws := PackedFloat32Array()
		var vs := PackedFloat32Array()
		var stub_mix := PackedColorArray()
		var right := Vector3(-_stub_forward.z, 0.0, _stub_forward.x)
		for k in n:
			rights.append(right)
			hws.append(SNOW_HALF_WIDTH)
			vs.append(float(k))
			stub_mix.append(Color(1, 0, 1.0 - smoothstep(5.0, 30.0, k)))   # Schmutz vom Abzweig läuft aus
		var stub_mesh := _ribbon(stub_points, rights, hws, vs, stub_mix, 0.0)
		stub_mesh.surface_set_material(0, _mats.road)
		var stub_body := _static_body("RoadStub_closed", "snow")
		_add_mesh_and_trimesh(stub_body, stub_mesh)
	_use_stub(0)


func _ribbon(pts: PackedVector3Array, rights: PackedVector3Array, hws: PackedFloat32Array,
		vdist: PackedFloat32Array, mixes: PackedColorArray, crown: float) -> ArrayMesh:
	var rel_cols := [-1.0, -0.77, -0.4, 0.0, 0.4, 0.77, 1.0]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pts.size():
		var outer := hws[i] + SHOULDER
		for c in rel_cols.size():
			var rc: float = rel_cols[c]
			if absf(rc) == 0.77:
				rc = signf(rc) * hws[i] / outer   # Fahrbahnrand
			st.set_color(mixes[i])
			st.set_uv(Vector2((rc + 1.0) * 0.5, 0.0))
			st.set_uv2(Vector2(vdist[i], 0.0))
			st.add_vertex(pts[i] + rights[i] * (rc * outer) + Vector3.UP * (crown * (1.0 - rc * rc)))
	var nc := rel_cols.size()
	for r in pts.size() - 1:
		for c in nc - 1:
			var a_i := r * nc + c
			var b_i := a_i + 1
			var a_n := a_i + nc
			var b_n := a_n + 1
			st.add_index(a_n); st.add_index(b_n); st.add_index(a_i)
			st.add_index(b_n); st.add_index(b_i); st.add_index(a_i)
	st.generate_normals()
	return st.commit()


func _static_body(n: String, surface: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = n
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("thing", n)   # der Name kann doppelt sein, dann benennt Godot um
	if surface != "":
		body.set_meta("surface", _real_surface(surface, n.begins_with("Road")))
	_gen.add_child(body)
	return body


func _add_mesh_and_trimesh(body: StaticBody3D, mesh: ArrayMesh) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	body.add_child(cs)


# ---------------------------------------------------------------------
# Gelände (Höhenfeld nach Abstand zur Mittellinie)
# ---------------------------------------------------------------------

func _terrain_height(px: float, pz: float, q: Dictionary) -> float:
	var y := _shape_height(px, pz, q)
	if float(q.along) < total_length - 25.0 or def.has("circuit"):
		return y
	# Ebener Auslauf hinter dem Ziel
	var end := points[points.size() - 1]
	var f := Vector2(forwards[forwards.size() - 1].x, forwards[forwards.size() - 1].z).normalized()
	var rel := Vector2(px - end.x, pz - end.z)
	var lat := absf(rel.dot(Vector2(-f.y, f.x)))
	var on := rel.dot(f)
	return lerpf(y, end.y, smoothstep(-8.0, 1.0, on) * (1.0 - smoothstep(26.0, 42.0, on)) * (1.0 - smoothstep(14.0, 24.0, lat)))


func _shape_height(px: float, pz: float, q: Dictionary) -> float:
	if def.terrain == "open":
		return _land.open_height(px, pz, q)
	var d := minf(q.dist, TERRAIN_REACH)
	# Bis FLAT_BEYOND neben dem Bankett exakt Fahrbahnrandhöhe -> bündig.
	var base: float = q.height
	var flat_until: float = float(q.half_width) + SHOULDER + flat_beyond
	var surf: String = q.surface
	if d <= flat_until:
		return base
	var x := d - flat_until
	var n := _noise.get_noise_2d(px, pz)
	var fade := clampf(x / 6.0, 0.0, 1.0)
	var far := pow(maxf(0.0, x - 12.0) / 30.0, 2.0)
	if surf == "snow":
		# Landstraße: niedriger, flacher Räumschneehaufen, dahinter offenes Feld
		var berm := 0.65 * smoothstep(0.0, 3.0, x) - 0.3 * smoothstep(4.0, 8.0, x)
		var open_h := base + berm + 0.05 * x + far * 4.0 + n * 0.8 * fade
		var w := 0.0
		if float(q.side) == HANG_SIDE:
			w = _hang_weight(q.along)
		if w <= 0.0:
			return open_h
		var hang := base - 1.5 * smoothstep(0.0, 5.0, x) - 0.3 * x - far * 5.0 + n * 0.5 * fade
		return lerpf(open_h, hang, w)
	var ramp := smoothstep(0.0, 3.0, x)
	if surf == "mud":
		return base + 0.18 * x * ramp + far * 8.0 + n * 1.6 * fade
	return base + 0.22 * x * ramp + far * 9.0 + n * 1.8 * fade


## 0..1: wie stark an dieser Lauflänge die Hangseite abfällt.
func _hang_weight(along: float) -> float:
	return smoothstep(hang_start, hang_start + 30.0, along) \
		* (1.0 - smoothstep(hang_end - 30.0, hang_end, along))


func _ground_group(surf: String) -> int:
	match surf:
		"mud":
			return 1
		"snow":
			return 2
	return 0


## Ruft make(Zeile) für jede Zeile auf mehreren Kernen auf und liefert die Ergebnisse der Reihe
## nach. make darf nur lesen: keine Knoten, kein Zufall, keine Felder ändern.
func rows_in_parallel(n: int, make: Callable) -> Array:
	# Kurven backen sich beim ersten Zugriff selbst; das muss vor den Threads passiert sein
	_flat_curve.get_baked_length()
	for s in _stubs:
		(s.curve as Curve3D).get_baked_length()
	var out := []
	out.resize(n)
	var lock := Mutex.new()
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void:
		var row: Variant = make.call(i)
		lock.lock()
		out[i] = row
		lock.unlock(), n, -1, true, "Gelände")
	WorkerThreadPool.wait_for_group_task_completion(task)
	return out


func _build_terrain() -> void:
	var minp := Vector2(INF, INF)
	var maxp := Vector2(-INF, -INF)
	var min_h := INF
	for p in points:
		minp = minp.min(Vector2(p.x, p.z))
		maxp = maxp.max(Vector2(p.x, p.z))
		min_h = minf(min_h, p.y)
	minp -= Vector2.ONE * (TERRAIN_REACH + GRID)
	maxp += Vector2.ONE * (TERRAIN_REACH + GRID)
	# Straßenenden mit einschließen; in ganzen Rasterschritten, damit das Raster liegen bleibt
	for s in _stubs:
		for p: Vector3 in s.points:
			var lo := (minp - Vector2(p.x, p.z) + Vector2.ONE * (TERRAIN_REACH + GRID)) / GRID
			minp -= lo.ceil().max(Vector2.ZERO) * GRID
			maxp = maxp.max(Vector2(p.x, p.z) + Vector2.ONE * (TERRAIN_REACH + GRID))
	var nx := int(ceil((maxp.x - minp.x) / GRID)) + 1
	var nz := int(ceil((maxp.y - minp.y) / GRID)) + 1

	# Grobe Maske: nur Rasterzellen in Reichweite der Strecke rechnen.
	var coarse := 10.0
	var near := {}
	var reach_cells := int(ceil(TERRAIN_REACH / coarse)) + 1
	var line := points.duplicate()
	for s in _stubs:
		line.append_array(s.points)
	for i in range(0, line.size(), 4):
		var cx := floori(line[i].x / coarse)
		var cz := floori(line[i].z / coarse)
		for dz in range(-reach_cells, reach_cells + 1):
			for dx in range(-reach_cells, reach_cells + 1):
				near[Vector2i(cx + dx, cz + dz)] = true

	var desert := def.has("desert")
	# Zeile für Zeile auf alle Kerne verteilt, siehe rows_in_parallel()
	var rows := rows_in_parallel(nz, func(iz: int) -> Array:
		var hgt := PackedFloat32Array()
		hgt.resize(nx)
		var grp := PackedByteArray()
		grp.resize(nx)
		grp.fill(255)
		var tint := PackedColorArray()     # Farbe des fernen Geländes, a = Anteil
		tint.resize(nx)
		tint.fill(Color(0, 0, 0, 0))
		var splat := PackedByteArray()
		splat.resize(nx * 3)
		var pz := minp.y + iz * GRID
		for ix in nx:
			var px := minp.x + ix * GRID
			if not near.has(Vector2i(floori(px / coarse), floori(pz / coarse))):
				continue
			var q := nearest_any(px, pz)
			if float(q.dist) > TERRAIN_REACH:
				continue
			hgt[ix] = _terrain_height(px, pz, q)
			grp[ix] = _land.coast.kind_at(Vector2(px, pz), q) if desert else _ground_group(q.surface)
			splat[ix * 3] = 255 if grp[ix] == 2 else 0
			splat[ix * 3 + 1] = 255 if grp[ix] == 1 else 0
			splat[ix * 3 + 2] = 255
			var to_far := smoothstep(24.0, 50.0, float(q.dist))
			if to_far > 0.0:
				tint[ix] = _land.ground_color(Vector2(px, pz), q, hgt[ix])
				tint[ix].a = to_far
			if def.get("slope", false):
				_land.bank_look(ix, px, pz, q, hgt, tint)
			if _land.coast and to_far < 1.0:
				var own := _land.coast.ground(Vector2(px, pz), q, hgt[ix], _land.C_FOREST.lerp(_land.C_MEADOW, 0.35))
				if own.a > to_far:
					tint[ix] = own
		return [hgt, grp, tint, splat])
	var hgt := PackedFloat32Array()
	var grp := PackedByteArray()
	var tint := PackedColorArray()
	var splat := PackedByteArray()
	for r: Array in rows:
		hgt.append_array(r[0])
		grp.append_array(r[1])
		tint.append_array(r[2])
		splat.append_array(r[3])
	# Weich verkleinerte Karte der Untergründe für den Shader
	var smap := Image.create_from_data(nx, nz, false, Image.FORMAT_RGB8, splat)
	smap.resize(maxi(4, nx / 5), maxi(4, nz / 5), Image.INTERPOLATE_LANCZOS)
	_mats.ground.set_shader_parameter("splat", _img_tex(smap))
	_mats.ground.set_shader_parameter("splat_rect", Vector4(minp.x - GRID * 0.5, minp.y - GRID * 0.5, nx * GRID, nz * GRID))

	var names := ["forest", "mud", "snow"]
	var metas := ["mud", "mud", "snow_deep" if def.has("north") else "snow"]   # im Norden liegt neben der Straße Tiefschnee
	if desert:
		names = Landscape.Desert.GROUND
		metas = names
	var tools: Array[SurfaceTool] = []
	var maps: Array[Dictionary] = []
	var counts := []
	counts.resize(names.size())
	counts.fill(0)
	for g in names.size():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools.append(st)
		maps.append({})
	for iz in nz - 1:
		for ix in nx - 1:
			var i00 := iz * nx + ix
			var i10 := i00 + 1
			var i01 := i00 + nx
			var i11 := i01 + 1
			if grp[i00] == 255 or grp[i10] == 255 or grp[i01] == 255 or grp[i11] == 255:
				continue
			var g: int = grp[i00]
			var st := tools[g]
			var m: Dictionary = maps[g]
			var li := []
			for vi: int in [i00, i10, i01, i11]:
				if not m.has(vi):
					var vx: float = minp.x + (vi % nx) * GRID
					var vz: float = minp.y + float(vi / nx) * GRID
					var shade := 0.86 + 0.14 * (0.5 + 0.5 * _noise.get_noise_2d(vx * 3.1, vz * 3.1))
					st.set_color(tint[vi])
					st.set_uv2(Vector2(shade, 0.0))
					# Normale aus dem Höhenfeld, damit an Gruppengrenzen keine Kante entsteht
					var hc := hgt[vi]
					var hl := hgt[vi - 1] if vi % nx > 0 and grp[vi - 1] != 255 else hc
					var hr := hgt[vi + 1] if vi % nx < nx - 1 and grp[vi + 1] != 255 else hc
					var hu := hgt[vi - nx] if vi >= nx and grp[vi - nx] != 255 else hc
					var hd := hgt[vi + nx] if vi + nx < hgt.size() and grp[vi + nx] != 255 else hc
					st.set_normal(Vector3(hl - hr, 2.0 * GRID, hu - hd).normalized())
					st.add_vertex(Vector3(vx, hgt[vi], vz))
					m[vi] = counts[g]
					counts[g] += 1
				li.append(m[vi])
			# (p00, p10, p01) und (p10, p11, p01) -> Vorderseite oben
			st.add_index(li[0]); st.add_index(li[1]); st.add_index(li[2])
			st.add_index(li[1]); st.add_index(li[3]); st.add_index(li[2])
	for g in names.size():
		if counts[g] == 0:
			continue
		var mesh := tools[g].commit()
		mesh.surface_set_material(0, _mats.ground)
		var body := _static_body("Terrain_" + names[g], metas[g])
		_add_mesh_and_trimesh(body, mesh)

	# Auffangboden weit unten (falls jemand über den Geländerand fliegt)
	var under := _static_body("Underground", "mud")
	var size := Vector3(maxp.x - minp.x + 200.0, 1.0, maxp.y - minp.y + 200.0)
	var center := Vector3((minp.x + maxp.x) * 0.5, min_h - 60.0, (minp.y + maxp.y) * 0.5)
	under.position = center
	var ucs := CollisionShape3D.new()
	var ub := BoxShape3D.new()
	ub.size = size
	ucs.shape = ub
	under.add_child(ucs)


# ---------------------------------------------------------------------
# Start, Ziel, Banner
# ---------------------------------------------------------------------

func _place_markers() -> void:
	var spawn := get_node_or_null("SpawnPoint") as Node3D
	if spawn:
		var t := transform_at(SPAWN_DIST)
		t.origin += Vector3.UP * 0.79
		spawn.transform = t
	var area_size := Vector3(2.0 * (maxf(HALF_WIDTH, float(def.get("width", 0.0)) * 0.5) + SHOULDER) + 3.0, 5.0, 2.0)
	for pair in [["StartLine", start_dist], ["FinishLine", finish_dist]]:
		var area := get_node_or_null(pair[0]) as Area3D
		if area == null:
			continue
		area.transform = transform_at(pair[1])
		var cs := area.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if cs:
			cs.position = Vector3(0, 2.0, 0)
			if cs.shape is BoxShape3D:
				(cs.shape as BoxShape3D).size = area_size


const PixelFont := preload("res://scripts/ui/pixel_canvas.gd")
const GATE_RED := Color(0.80, 0.13, 0.11)
const GATE_YELLOW := Color(1.0, 0.78, 0.10)
const GATE_WHITE := Color(0.96, 0.96, 0.94)
const GATE_INK := Color(0.05, 0.05, 0.07)


func _build_banners() -> void:
	_gate(start_dist, "START", false)
	_gate(finish_dist, "ZIEL", true)
	_road_stripe(start_dist, false)
	_road_stripe(finish_dist, true)


const WAYPOINT := 14.0            ## freie Fahrt: so weit stehen die Fahnen eines Wegpunkts neben der Mitte (m)
const GATE_ALWAYS := 140.0        ## Kehren ab diesem Winkel bekommen immer ein Tor (Grad) ...
const GATE_MIN := 95.0            ## ... ab diesem nur mit genug Abstand zum nächsten
const GATE_SPACING := 200.0
const GATE_COUNT := 2             ## so viele Tore hat jede Strecke mindestens
const GATE_SHORTCUT := 60.0       ## Abkürzung quer durchs Gelände, die so viel spart, bekommt auch eins (m)
const GATE_REACH := 130.0         ## ... wenn die Straßenteile höchstens so weit auseinanderliegen

## Tore stehen im Scheitel der Kehre, dort hilft nur Durchfahren. [Lauflänge, Winkel (+ = links)]
func _gate_spots() -> Array[Array]:
	if def.has("free"):
		var points_on: Array[Array] = []
		for d: float in def.waypoints:
			points_on.append([d, 1.0])
		return points_on
	var turns := []
	for k in layout.size():
		if absf(float(layout[k][1])) > 0.0:
			turns.append([segment_start[k] + float(layout[k][0]) * 0.5, float(layout[k][1])])
	turns.sort_custom(func(a: Array, b: Array) -> bool: return absf(a[1]) > absf(b[1]))
	var out: Array[Array] = []
	for t: Array in turns:
		var apart := out.all(func(o: Array) -> bool: return absf(o[0] - t[0]) >= GATE_SPACING)
		var room: bool = t[0] > start_dist + 100.0 and t[0] < finish_dist - 60.0
		if absf(t[1]) >= GATE_ALWAYS or (apart and room and (absf(t[1]) >= GATE_MIN or out.size() < GATE_COUNT)):
			out.append(t)
	while true:
		var cut := _worst_shortcut(out)
		if cut == Vector2.ZERO:
			break
		out.append(_shortcut_gate(cut))
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return out


## [von, bis] der größten Abkürzung, die noch kein Tor sperrt
func _worst_shortcut(spots: Array[Array]) -> Vector2:
	var at := PackedVector2Array()
	var step := 15.0
	var d := start_dist
	while d < finish_dist:
		at.append(_flat(_point_at(d)))
		d += step
	var best := GATE_SHORTCUT
	var cut := Vector2.ZERO
	for i in at.size():
		for j in range(i + 6, at.size()):
			var gap := at[i].distance_to(at[j])
			var saved := (j - i) * step - gap
			if gap > GATE_REACH or saved <= best:
				continue
			var a := start_dist + i * step
			var b := start_dist + j * step
			if spots.all(func(s: Array) -> bool: return s[0] <= a or s[0] >= b):
				best = saved
				cut = Vector2(a, b)
	return cut


## Tor an der Stelle, die am weitesten neben der Abkürzung liegt
func _shortcut_gate(cut: Vector2) -> Array:
	var a := _flat(_point_at(cut.x))
	var b := _flat(_point_at(cut.y))
	var best := -1.0
	var spot := (cut.x + cut.y) * 0.5
	var d := cut.x + 15.0
	while d < cut.y - 10.0:
		var p := _flat(_point_at(d))
		var off := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
		if off > best:
			best = off
			spot = d
		d += 5.0
	var inward := Geometry2D.get_closest_point_to_segment(_flat(_point_at(spot)), a, b) - _flat(_point_at(spot))
	return [spot, -1.0 if inward.dot(_flat(_right_at(_index_at(spot)))) > 0.0 else 1.0]


## Je Seite eine hohe Fahne an einem biegsamen Mast, ohne Kollision.
func _build_gates() -> void:
	gates.clear()
	_flags.clear()
	var pole := CylinderMesh.new()
	pole.top_radius = 0.035
	pole.bottom_radius = 0.07
	pole.height = 7.6
	pole.radial_segments = 5
	pole.rings = 1
	pole.material = _mats["metal"]
	var cloth := QuadMesh.new()
	cloth.size = Vector2(2.1, 5.6)
	var flag_tex := _img_tex(_tex_flag())
	cloth.material = _mat(flag_tex)
	(cloth.material as StandardMaterial3D).emission_enabled = true   # im Waldschatten sonst kaum zu sehen
	(cloth.material as StandardMaterial3D).emission_texture = flag_tex
	(cloth.material as StandardMaterial3D).emission_energy_multiplier = 0.35
	(cloth.material as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	(cloth.material as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_BACK
	for s: Array in _gate_spots():
		var i := _index_at(s[0])
		var t := transform_at(s[0])
		var span := half_widths[i] + SHOULDER + 1.0 if not def.has("free") else WAYPOINT
		gates.append({"dist": s[0], "xf": t, "span": span, "outer": 1.0 if s[1] > 0.0 else -1.0})
		if passed_twice(s[0]):
			continue   # die Fahnen stehen schon
		for side: float in [-1.0, 1.0]:
			var p := t * Vector3(side * span, 0.0, 0.0)
			p.y = terrain_height_at(p.x, p.z)
			var flag := Node3D.new()
			flag.name = "Flag"
			flag.transform = Transform3D(t.basis if not def.has("free") else t.basis.scaled(Vector3(1.7, 1.9, 1.7)), p)   # von Weitem zu sehen
			_gen.add_child(flag)
			var mi := MeshInstance3D.new()
			mi.mesh = pole
			mi.position.y = 3.7
			flag.add_child(mi)
			for back in 2:   # Vorder- und Rückseite, das Tuch hängt immer nach außen
				var c := MeshInstance3D.new()
				c.mesh = cloth
				c.position = Vector3(side * 1.1, 4.6, 0.0)
				c.rotation.y = PI * back
				if (side < 0.0) != (back == 1):
					c.scale.x = -1.0
				flag.add_child(c)
			var rec := _bend_record(p, [], flag, Color(0.9, 0.2, 0.15))
			_bendables.append(rec)
			_flags.append(rec)
			_reserved.append(p)
			furniture_positions.append(p)


## Tuch mit schräger Unterkante; links ist der Mast.
func _tex_flag() -> Image:
	var img := Image.create(12, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for x in 12:
		var top := maxi(0, (x - 7))
		var low := 32 - x / 2
		for y in range(top, low):
			var c := GATE_RED
			var k := y - x / 2
			if k >= 12 and k < 17:
				c = GATE_YELLOW
			elif k >= 17 and k < 19:
				c = GATE_WHITE
			elif k >= 19:
				c = GATE_INK
			img.set_pixel(x, y, c)
	return img


## Gittertor mit schwarzem Banner und Rallye-Streifen, am Ziel mit Karokante.
func _gate(d: float, text: String, checker: bool) -> void:
	var t := transform_at(d)
	var root := Node3D.new()
	root.name = "Banner_" + text
	root.transform = t
	_gen.add_child(root)
	var edge := maxf(HALF_WIDTH, float(def.get("width", 0.0)) * 0.5) + SHOULDER
	var span := edge + 1.6
	var frame := SurfaceTool.new()
	frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.7, 7.2, 0.6)
	var board := _tex_gate_board(checker)
	for side: float in [-1.0, 1.0]:
		var world := t * Vector3(side * (edge + 1.4), 0.0, 0.0)
		obstacle_positions.append(world)
		_reserved.append(world)
		var foot := t * Vector3(side * span, 0.0, 0.0)
		var ground := terrain_height_at(foot.x, foot.z) - t.origin.y
		_gate_tower(frame, Vector3(side * span, ground, 0.0), 6.4)
		_gate_panel(root, board, 0.7, Vector3(side * span, ground + 1.7, 0.0), 0.3)
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = Vector3(side * span, ground + 3.0, 0.0)
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		root.add_child(body)
	for y in [4.6, 6.3]:
		for z in [-0.25, 0.25]:
			_gate_bar(frame, Vector3(-span, y, z), Vector3(span, y, z), 0.08)
	frame.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = frame.commit()
	mi.mesh.surface_set_material(0, _mats["metal"])
	root.add_child(mi)
	_gate_panel(root, _tex_gate_banner(text), span * 2.0 - 0.5, Vector3(0.0, 5.45, 0.0), 0.31)
	if checker:
		var strip := Image.create(150, 6, false, Image.FORMAT_RGBA8)
		_paint_checker(strip, 3)
		_gate_panel(root, strip, span * 2.0 - 0.5, Vector3(0.0, 4.37, 0.0), 0.31)


func _gate_bar(st: SurfaceTool, a: Vector3, b: Vector3, w: float) -> void:
	var box := BoxMesh.new()
	box.size = Vector3(w, w, a.distance_to(b))
	var up := Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.RIGHT
	st.append_from(box, 0, Transform3D(Basis.looking_at(b - a, up), (a + b) * 0.5))


func _gate_tower(st: SurfaceTool, foot: Vector3, top: float) -> void:
	for x in [-0.25, 0.25]:
		for z in [-0.25, 0.25]:
			_gate_bar(st, Vector3(foot.x + x, foot.y - 0.5, z), Vector3(foot.x + x, top, z), 0.08)
	var y := foot.y
	var dir := 1.0
	while y < top - 0.5:
		for z in [-0.25, 0.25]:
			_gate_bar(st, Vector3(foot.x - 0.25 * dir, y, z), Vector3(foot.x + 0.25 * dir, y + 0.5, z), 0.05)
		y += 0.5
		dir = -dir


## Tafel mit Vorder- und Rückseite, damit die Schrift von beiden Seiten stimmt.
func _gate_panel(root: Node3D, img: Image, width: float, pos: Vector3, depth: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(width, width * img.get_height() / img.get_width())
	quad.material = _mat(_img_tex(img))
	for side: float in [1.0, -1.0]:
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.position = pos + Vector3(0.0, 0.0, depth * side)
		mi.rotation.y = 0.0 if side > 0.0 else PI
		root.add_child(mi)


func _tex_gate_banner(text: String) -> Image:
	var img := Image.create(150, 24, false, Image.FORMAT_RGBA8)
	img.fill(GATE_INK)
	for y in 24:
		var o := (23 - y) / 2 - 6
		for s: Array in [[0, 14, GATE_RED], [14, 6, GATE_YELLOW], [20, 3, GATE_WHITE]]:
			img.fill_rect(Rect2i(o + s[0], y, s[1], 1), s[2])
			img.fill_rect(Rect2i(150 - o - s[0] - s[1], y, s[1], 1), s[2])
	var size := 3 if text.length() < 6 else 2
	_paint_text(img, text, 2 if size == 3 else 5, size, GATE_WHITE)
	return img


func _tex_gate_board(checker: bool) -> Image:
	var img := Image.create(16, 40, false, Image.FORMAT_RGBA8)
	if checker:
		_paint_checker(img, 4)
		return img
	img.fill(GATE_INK)
	img.fill_rect(Rect2i(0, 0, 16, 12), GATE_RED)
	img.fill_rect(Rect2i(0, 12, 16, 5), GATE_YELLOW)
	img.fill_rect(Rect2i(0, 17, 16, 2), GATE_WHITE)
	_paint_text(img, "P", 22, 2, GATE_WHITE)
	return img


func _paint_checker(img: Image, cell: int) -> void:
	for y in img.get_height():
		for x in img.get_width():
			img.set_pixel(x, y, GATE_INK if (x / cell + y / cell) % 2 == 0 else GATE_WHITE)


## Text mittig in der Pixelschrift des Spiels.
func _paint_text(img: Image, text: String, top: int, size: int, c: Color) -> void:
	var width := -size
	for ch in text:
		width += ((PixelFont.FONT[ch] as String).split(" ")[0].length() + 1) * size
	var x := (img.get_width() - width) / 2
	for ch in text:
		var rows := (PixelFont.FONT[ch] as String).split(" ")
		for ry in rows.size():
			for rx in rows[ry].length():
				if rows[ry][rx] == "1":
					img.fill_rect(Rect2i(x + rx * size, top + ry * size, size, size), c)
		x += (rows[0].length() + 1) * size


func _road_stripe(d: float, checker: bool) -> void:
	var img := Image.create(16, 2, false, Image.FORMAT_RGBA8)
	for y in 2:
		for x in 16:
			var c := Color(0.95, 0.95, 0.95)
			if checker and (x + y) % 2 == 0:
				c = Color(0.08, 0.08, 0.08)
			img.set_pixel(x, y, c)
	var plane := PlaneMesh.new()
	plane.size = Vector2(float(def.get("width", HALF_WIDTH * 2.0)), 1.0)
	var m := _mat(_img_tex(img))
	plane.material = m
	var mi := MeshInstance3D.new()
	mi.name = "Stripe_finish" if checker else "Stripe_start"
	var i := _index_at(d)
	var f := forwards[i]
	mi.transform = Transform3D(Basis.looking_at(f, Vector3.UP), _point_at(d) + Vector3.UP * 0.07)
	_gen.add_child(mi)
	mi.mesh = plane


# ---------------------------------------------------------------------
# Zuschauer und Absperrband (reine Kulisse, keine Kollision)
# ---------------------------------------------------------------------

func _spectator_tex(variant: int, arms_up: bool) -> ImageTexture:
	var jackets := [Color(0.80, 0.16, 0.12), Color(0.18, 0.32, 0.70), Color(0.90, 0.75, 0.15),
		Color(0.20, 0.55, 0.25), Color(0.90, 0.45, 0.10), Color(0.50, 0.22, 0.55)]
	var hairs := [Color(0.18, 0.12, 0.08), Color(0.55, 0.40, 0.20), Color(0.08, 0.08, 0.08),
		Color(0.85, 0.15, 0.12), Color(0.15, 0.25, 0.60)]
	var jacket: Color = jackets[variant % jackets.size()]
	var hair: Color = hairs[(variant * 7 + 3) % hairs.size()]
	var skin := Color(0.92, 0.72, 0.56) if variant % 3 != 2 else Color(0.62, 0.44, 0.30)
	var pants := Color(0.15, 0.16, 0.22) if variant % 2 == 0 else Color(0.30, 0.25, 0.20)
	var img := Image.create(8, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for x in range(2, 6):
		img.set_pixel(x, 0, hair)
		img.set_pixel(x, 1, hair)
		for y in range(2, 5):
			img.set_pixel(x, y, skin)
	img.set_pixel(3, 3, Color(0.1, 0.1, 0.1))
	img.set_pixel(5, 3, Color(0.1, 0.1, 0.1))
	for y in range(5, 11):
		for x in range(1, 7):
			img.set_pixel(x, y, jacket)
	for y in (range(1, 6) if arms_up else range(6, 11)):
		img.set_pixel(0, y, jacket)
		img.set_pixel(7, y, jacket)
	img.set_pixel(0, 0 if arms_up else 11, skin)
	img.set_pixel(7, 0 if arms_up else 11, skin)
	for y in range(11, 15):
		for x in [2, 3, 4, 5]:
			img.set_pixel(x, y, pants)
	for x in [2, 3, 4, 5]:
		img.set_pixel(x, 15, Color(0.08, 0.06, 0.05))
	return _img_tex(img)


func _build_spectator_zones() -> void:
	# [Lauflänge Mitte, Länge, Seite (0 = beide)]
	var zones := [[start_dist + 6.0, 34.0, 0]]
	for e: Array in def.spectators:
		zones.append([segment_start[int(e[0])] + float(e[1]), e[2], e[3]])
	zones.append([finish_dist - 6.0, 34.0, 0])
	var textures: Array[ImageTexture] = []
	for v in 12:
		textures.append(_spectator_tex(v % 6 + (v / 6) * 1, v % 2 == 1))
	var tape_st := SurfaceTool.new()
	tape_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tape_count := 0
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.06, 1.1, 0.06)
	post_mesh.material = _mats["post"]
	var post_xf: Array[Transform3D] = []
	var crowd := Node3D.new()
	crowd.name = "Spectators"
	_gen.add_child(crowd)
	for z: Array in zones:
		var mid: float = z[0]
		var length: float = z[1]
		var sides: Array = [-1.0, 1.0] if int(z[2]) == 0 else [float(z[2])]
		for side: float in sides:
			var tape_lat := half_width_at(mid) + SHOULDER + 2.3
			var d := mid - length * 0.5
			var prev := Vector3.ZERO
			var has_prev := false
			var u := 0.0
			while d <= mid + length * 0.5:
				var i := _index_at(d)
				var p := _point_at(d) + _right_at(i) * side * tape_lat
				p.y = terrain_height_at(p.x, p.z)
				_reserved.append(p)
				if int(roundf(d - (mid - length * 0.5))) % 4 == 0:
					post_xf.append(Transform3D(Basis(), p + Vector3.UP * 0.55))
				if has_prev:
					var u2 := u + prev.distance_to(p) / 1.0
					var base := tape_count
					tape_st.set_uv(Vector2(u, 0)); tape_st.add_vertex(prev + Vector3.UP * 0.85)
					tape_st.set_uv(Vector2(u2, 0)); tape_st.add_vertex(p + Vector3.UP * 0.85)
					tape_st.set_uv(Vector2(u, 1)); tape_st.add_vertex(prev + Vector3.UP * 0.97)
					tape_st.set_uv(Vector2(u2, 1)); tape_st.add_vertex(p + Vector3.UP * 0.97)
					tape_st.add_index(base); tape_st.add_index(base + 1); tape_st.add_index(base + 2)
					tape_st.add_index(base + 1); tape_st.add_index(base + 3); tape_st.add_index(base + 2)
					tape_count += 4
					u = u2
				prev = p
				has_prev = true
				d += 2.0
			# Zuschauer hinter dem Band
			var sd := mid - length * 0.5 + 1.0
			while sd <= mid + length * 0.5 - 1.0:
				var i := _index_at(sd)
				var lat := tape_lat + _rng.randf_range(1.0, 3.2)
				var p := _point_at(sd) + _right_at(i) * side * lat + forwards[i] * _rng.randf_range(-0.5, 0.5)
				p.y = terrain_height_at(p.x, p.z)
				_reserved.append(p)
				var spr := Sprite3D.new()
				spr.texture = textures[_rng.randi_range(0, textures.size() - 1)]
				spr.pixel_size = 0.11
				spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
				spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
				spr.shaded = false
				spr.position = p + Vector3.UP * 0.88
				crowd.add_child(spr)
				sd += _rng.randf_range(1.0, 2.2)
	if tape_count > 0:
		var tm := tape_st.commit()
		tm.surface_set_material(0, _mats["tape"])
		var tmi := MeshInstance3D.new()
		tmi.name = "Tape"
		tmi.mesh = tm
		_gen.add_child(tmi)
	_multimesh("TapePosts", post_mesh, post_xf)


# ---------------------------------------------------------------------
# Hindernisse
# ---------------------------------------------------------------------

func _build_hay_bales() -> void:
	var spots := []
	for e: Array in def.hay:
		spots.append([segment_start[int(e[0])] + float(e[1]), e[2], e[3]])
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.65
	mesh.bottom_radius = 0.65
	mesh.height = 1.2
	mesh.radial_segments = 8
	mesh.rings = 1
	mesh.material = _mats["hay"]
	# Senkrechte Seiten: unter eine Rundung geriete das Auto und würde nach unten gedrückt
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.2, 1.4, 1.3)
	var body := _static_body("HayBales", "")
	body.set_meta("soft", true)
	var xf: Array[Transform3D] = []
	for s: Array in spots:
		var d: float = s[0] - s[1] * 0.5
		while d <= s[0] + s[1] * 0.5:
			var i := _index_at(d)
			var p := _point_at(d) + _right_at(i) * float(s[2]) * (half_widths[i] + SHOULDER + 0.9)
			p.y = terrain_height_at(p.x, p.z) + 0.6
			var f := Vector3(forwards[i].x, 0, forwards[i].z).normalized()
			# Zylinderachse entlang der Fahrtrichtung legen
			var b := Basis(f.cross(Vector3.UP), f, Vector3.UP).orthonormalized()
			var t := Transform3D(b, p)
			xf.append(t)
			var cs := CollisionShape3D.new()
			cs.shape = shape
			cs.transform = t
			body.add_child(cs)
			obstacle_positions.append(p)
			_reserved.append(p)
			d += 1.35
	_multimesh("HayBaleMeshes", mesh, xf)


## [Anfang, Ende] aller verschneiten Abschnitte
func _snow_ranges() -> Array[Vector2]:
	var list: Array[Vector2] = []
	for sec: Dictionary in sections:
		if sec.surface == "snow":
			list.append(Vector2(sec.start_dist, sec.end_dist))
	return list


## Leitplanke von rail_a bis rail_b auf einer Seite (+1 rechts, -1 links), out = Abstand vom Fahrbahnrand.
func _build_rail(rail_a: float, rail_b: float, rail_side: float, tag: String, out := SHOULDER + 0.9) -> void:
	var rail_st := SurfaceTool.new()
	rail_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rail_body := _static_body("Guardrail", "")
	# Kollision: glatte, durchgehende senkrechte Wand (Trimesh) auf der Planken-
	# linie, dahinter überlappende, dem Gefälle folgende Pufferboxen (gegen
	# Durchtunneln). Unelastisch, wenig Reibung -> Auto schrammt entlang statt
	# abzuprallen.
	var rail_mat := PhysicsMaterial.new()
	rail_mat.bounce = 0.0
	rail_mat.friction = 0.3
	rail_body.physics_material_override = rail_mat
	var wall_faces := PackedVector3Array()
	var rail_posts: Array[Transform3D] = []
	var rv := 0
	var prev := Vector3.ZERO
	var u := 0.0
	var d := rail_a
	while d <= rail_b:
		var i := _index_at(d)
		var p := _point_at(d) + _right_at(i) * rail_side * (half_widths[i] + out)
		p.y = terrain_height_at(p.x, p.z)
		guardrail_points.append(p)
		_reserved.append(p)
		if d > rail_a:
			var u2 := u + prev.distance_to(p) / 2.0
			rail_st.set_uv(Vector2(u, 1)); rail_st.add_vertex(prev + Vector3.UP * 0.45)
			rail_st.set_uv(Vector2(u2, 1)); rail_st.add_vertex(p + Vector3.UP * 0.45)
			rail_st.set_uv(Vector2(u, 0)); rail_st.add_vertex(prev + Vector3.UP * 0.78)
			rail_st.set_uv(Vector2(u2, 0)); rail_st.add_vertex(p + Vector3.UP * 0.78)
			rail_st.add_index(rv); rail_st.add_index(rv + 1); rail_st.add_index(rv + 2)
			rail_st.add_index(rv + 1); rail_st.add_index(rv + 3); rail_st.add_index(rv + 2)
			rv += 4
			u = u2
			# Wand: Quad von 0,6 m unter bis 1,1 m über Gelände, gemeinsame Kanten
			var a0 := prev + Vector3.DOWN * 0.6
			var a1 := prev + Vector3.UP * 1.1
			var b0 := p + Vector3.DOWN * 0.6
			var b1 := p + Vector3.UP * 1.1
			wall_faces.append_array([a0, b0, a1, a1, b0, b1])
			# Puffer: 1 m tief hinter der Wand, entlang des Gefälles geneigt,
			# 0,3 m Überlappung je Ende, Vorderseite 0,08 m hinter der Wand
			var dir := p - prev
			var flat_dir := Vector3(dir.x, 0.0, dir.z).normalized()
			var to_road := -_right_at(i) * rail_side
			to_road = (to_road - flat_dir * to_road.dot(flat_dir)).normalized()
			var fwd := dir.normalized()
			var up := fwd.cross(to_road).normalized()
			if up.y < 0.0:
				up = -up
			var side := up.cross(fwd).normalized()
			if side.dot(to_road) < 0.0:
				side = -side
			var depth := 1.0
			var mid := (prev + p) * 0.5 + Vector3.UP * 0.25 - side * (0.08 + depth * 0.5)
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(depth, 1.7, dir.length() + 0.6)
			cs.shape = box
			cs.transform = Transform3D(Basis(side, up, -fwd), mid)
			rail_body.add_child(cs)
		if int(roundf(d - rail_a)) % 4 == 0:
			rail_posts.append(Transform3D(Basis(), p + Vector3.UP * 0.4))
		prev = p
		d += 2.0
	if wall_faces.size() > 0:
		var wall := ConcavePolygonShape3D.new()
		wall.backface_collision = true
		wall.set_faces(wall_faces)
		var wcs := CollisionShape3D.new()
		wcs.name = "RailWall"
		wcs.shape = wall
		rail_body.add_child(wcs)
	if rv > 0:
		rail_st.generate_normals()
		var rm := rail_st.commit()
		rm.surface_set_material(0, _mats["rail"])
		var rmi := MeshInstance3D.new()
		rmi.mesh = rm
		rail_body.add_child(rmi)
	var rp_mesh := BoxMesh.new()
	rp_mesh.size = Vector3(0.1, 0.8, 0.1)
	rp_mesh.material = _mats["metal"]
	_multimesh("GuardrailPosts" + tag, rp_mesh, rail_posts)


## Schnee-Landstraße: Leitpfosten (leichte RigidBodys), Leitplanke an der
## Hangseite, Kurvenwarnschilder, Telegrafenmasten mit Leitungen.
func _build_snow_road_furniture(sr: Vector2, nr: int) -> void:
	var tag := "" if nr == 0 else str(nr + 1)   # Namen der MultiMeshes müssen eindeutig sein
	var root := Node3D.new()
	root.name = "SnowRoad"
	_gen.add_child(root)
	var rail_a := hang_start + 18.0
	var rail_b := hang_end - 18.0
	if nr > 0:   # Hang und Leitplanke nur am ersten Abschnitt
		rail_a = INF
		rail_b = -INF

	# --- Leitpfosten ---
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.06
	post_mesh.bottom_radius = 0.06
	post_mesh.height = 1.0
	post_mesh.radial_segments = 6
	post_mesh.rings = 1
	post_mesh.material = _mats["delineator"]
	# Schneestange obenauf: im Weiß sieht man den Straßenverlauf sonst erst spät
	var snow_pole := BoxMesh.new()
	snow_pole.size = Vector3(0.09, 1.5, 0.09)
	snow_pole.material = _mat(_tex_noise(8, Color(0.93, 0.27, 0.08), 0.03, 99))
	var post_shape := CylinderShape3D.new()
	post_shape.radius = 0.06
	post_shape.height = 1.0
	var d := sr.x + 12.0
	while d < sr.y - DIRTY_LENGTH:
		var i := _index_at(d)
		for side: float in [-1.0, 1.0]:
			if passed_twice(d) or _in_park(d) or _built_over(d) or (side == HANG_SIDE and d > rail_a - 4.0 and d < rail_b + 4.0):
				continue   # dort steht die Leitplanke
			if _on_rail(d, side):
				continue
			var p := _point_at(d) + _right_at(i) * side * (half_widths[i] + SHOULDER + 0.7)
			if not _free_spot(p, 1.5):
				continue
			p.y = terrain_height_at(p.x, p.z)
			var post := _add_knockable(root, "Leitpfosten", post_mesh, post_shape, p + Vector3.UP * 0.505, 0.06)
			if snowy:
				var stick := MeshInstance3D.new()
				stick.mesh = snow_pole
				stick.position.y = 0.95
				post.add_child(stick)
			furniture_positions.append(p)
			_reserved.append(p)
		d += 25.0

	_build_rail(rail_a, rail_b, HANG_SIDE, tag)
	if nr == 0:
		for k in rails.size():
			_build_rail(rails[k].x, rails[k].y, rails[k].z, "Berg%d" % k)

	# --- Kurvenwarnschilder vor den Wechselkurven ---
	var sign_body := _static_body("Signs", "")
	sign_body.set_meta("bendable", true)
	var pole_shape := CylinderShape3D.new()
	pole_shape.radius = 0.05
	pole_shape.height = 2.4
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.04
	pole_mesh.bottom_radius = 0.04
	pole_mesh.height = 2.4
	pole_mesh.radial_segments = 5
	pole_mesh.rings = 1
	pole_mesh.material = _mats["metal"]
	var sign_tex := {true: _tex_curve_sign(true), false: _tex_curve_sign(false)}
	for k in layout.size():
		var seg: Array = layout[k]
		if absf(seg[1]) < 30.0:
			continue
		var sd := segment_start[k] - 40.0
		if sd < sr.x + 30.0 or sd > sr.y or passed_twice(sd):
			continue
		var i := _index_at(sd)
		var side := 1.0
		var p := _point_at(sd) + _right_at(i) * side * (half_widths[i] + SHOULDER + 1.3)
		if not _free_spot(p, 1.5):
			p += forwards[i] * 3.0
		p.y = terrain_height_at(p.x, p.z)
		var holder := Node3D.new()
		holder.name = "CurveSign"
		var f := Vector3(forwards[i].x, 0.0, forwards[i].z).normalized()
		holder.transform = Transform3D(Basis.looking_at(f, Vector3.UP), p)
		root.add_child(holder)
		_bendables.append(_bend_record(p, [], holder, Color(0.6, 0.6, 0.62)))
		var pole := MeshInstance3D.new()
		pole.mesh = pole_mesh
		pole.position = Vector3.UP * 1.2
		holder.add_child(pole)
		var quad := QuadMesh.new()
		quad.size = Vector2(1.0, 1.0)
		var m := _mat(sign_tex[float(seg[1]) > 0.0])
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		quad.material = m
		var qi := MeshInstance3D.new()
		qi.mesh = quad
		qi.position = Vector3(0.0, 2.35, 0.06)
		holder.add_child(qi)
		var cs := CollisionShape3D.new()
		cs.shape = pole_shape
		cs.position = p + Vector3.UP * 1.2
		sign_body.add_child(cs)
		furniture_positions.append(p)
		_reserved.append(p)

	# --- Telegrafenmasten mit Leitungen (Talseite gegenüber dem Hang) ---
	var mast_body := _static_body("Masts", "")
	mast_body.set_meta("bendable", true)
	var mast_shape := CylinderShape3D.new()
	mast_shape.radius = 0.15
	mast_shape.height = 7.5
	var mast_mesh := CylinderMesh.new()
	mast_mesh.top_radius = 0.11
	mast_mesh.bottom_radius = 0.15
	mast_mesh.height = 7.5
	mast_mesh.radial_segments = 6
	mast_mesh.rings = 1
	mast_mesh.material = _mats["wood"]
	var bar_mesh := BoxMesh.new()
	bar_mesh.size = Vector3(1.6, 0.1, 0.1)
	bar_mesh.material = _mats["wood"]
	var mast_xf: Array[Transform3D] = []
	var bar_xf: Array[Transform3D] = []
	var tops: Array = []
	d = sr.x + 5.0
	while d < minf(sr.y - 10.0, def.get("masts_to", INF)):
		var i := _index_at(d)
		var p := _point_at(d) + _right_at(i) * -HANG_SIDE * (half_widths[i] + SHOULDER + FLAT_BEYOND + 2.5)
		if not _in_park(d) and _free_spot(p, 2.5):
			p.y = terrain_height_at(p.x, p.z) - 0.2
			var f := Vector3(forwards[i].x, 0.0, forwards[i].z).normalized()
			var b := Basis.looking_at(f, Vector3.UP)
			_bendables.append(_bend_record(p, [["MastMeshes" + tag, mast_xf.size(), Transform3D(b, p + Vector3.UP * 3.75)],
				["MastBars" + tag, mast_xf.size(), Transform3D(b, p + Vector3.UP * 7.2)]], null, Color(0.85, 0.9, 0.98)))
			mast_xf.append(Transform3D(b, p + Vector3.UP * 3.75))
			bar_xf.append(Transform3D(b, p + Vector3.UP * 7.2))
			tops.append([p + b.x * 0.7 + Vector3.UP * 7.25, p - b.x * 0.7 + Vector3.UP * 7.25])
			var cs := CollisionShape3D.new()
			cs.shape = mast_shape
			cs.position = p + Vector3.UP * 3.75
			mast_body.add_child(cs)
			furniture_positions.append(p)
			_reserved.append(p)
		d += 40.0
	_multimesh("MastMeshes" + tag, mast_mesh, mast_xf)
	_multimesh("MastBars" + tag, bar_mesh, bar_xf)
	if tops.size() >= 2:
		var wst := SurfaceTool.new()
		wst.begin(Mesh.PRIMITIVE_TRIANGLES)
		var wv := 0
		for t in tops.size() - 1:
			for w in 2:
				var a: Vector3 = tops[t][w]
				var b: Vector3 = tops[t + 1][w]
				for k in 8:
					var t0 := k / 8.0
					var t1 := (k + 1) / 8.0
					var p0 := a.lerp(b, t0) + Vector3.DOWN * 0.6 * (1.0 - pow(2.0 * t0 - 1.0, 2.0))
					var p1 := a.lerp(b, t1) + Vector3.DOWN * 0.6 * (1.0 - pow(2.0 * t1 - 1.0, 2.0))
					wst.add_vertex(p0); wst.add_vertex(p1)
					wst.add_vertex(p0 + Vector3.UP * 0.04); wst.add_vertex(p1 + Vector3.UP * 0.04)
					wst.add_index(wv); wst.add_index(wv + 1); wst.add_index(wv + 2)
					wst.add_index(wv + 1); wst.add_index(wv + 3); wst.add_index(wv + 2)
					wv += 4
		var wm := wst.commit()
		wm.surface_set_material(0, _mats["wire"])
		var wmi := MeshInstance3D.new()
		wmi.name = "Wires"
		wmi.mesh = wm
		root.add_child(wmi)


## Abzweig: Die Landstraße läuft geradeaus weiter und ist mit Absperrband,
## Strohballen und einem Streckenposten gesperrt. Zuschauer stehen auf der
## gesperrten Straße hinter der Absperrung.
## Kleinster Abstand ab 24 m, bei dem die Sperre nicht mehr in die Etappenfahrbahn ragt.
func _clear_distance(o: Vector3, f: Vector3, right: Vector3, outer: float) -> float:
	var back := 24.0
	while back < STUB_LENGTH - 45.0:
		var free := true
		for lat: float in [-outer - 0.5, -outer * 0.5, 0.0, outer * 0.5, outer + 0.5]:
			var p := o + f * back + right * lat
			var q := nearest(p.x, p.z)
			free = free and float(q.dist) > float(q.half_width) + SHOULDER + 0.7
		if free:
			break
		back += 1.0
	return back


func _build_junction(nr: int) -> void:
	var tag := "" if nr == 0 else str(nr + 1)
	if stub_points.size() < 2:
		return
	var root := Node3D.new()
	root.name = "Junction"
	_gen.add_child(root)
	var o := stub_points[0]
	var f := _stub_forward
	var right := Vector3(-f.z, 0.0, f.x)
	var outer := SNOW_HALF_WIDTH + SHOULDER

	# Strohballen quer über die Straße (Kollision, leicht verschoben je Ballen)
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.65
	mesh.bottom_radius = 0.65
	mesh.height = 1.2
	mesh.radial_segments = 8
	mesh.rings = 1
	mesh.material = _mats["hay"]
	# Senkrechte Seiten: unter eine Rundung geriete das Auto und würde nach unten gedrückt
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.2, 1.4, 1.3)
	var body := _static_body("JunctionBarrier", "")
	body.set_meta("soft", true)
	var xf: Array[Transform3D] = []
	# Weit genug hinten, dass die Etappenfahrbahn frei bleibt
	var back := _clear_distance(o, f, right, outer)
	var bale_basis := Basis(right.cross(Vector3.UP), right, Vector3.UP).orthonormalized()
	var lat := -outer
	while lat <= outer + 0.01:
		var p := o + f * back + right * lat
		var q := nearest(p.x, p.z)
		if float(q.dist) >= float(q.half_width) + SHOULDER + 0.9:
			p.y = terrain_height_at(p.x, p.z) + 0.65
			var t := Transform3D(bale_basis, p)
			xf.append(t)
			var cs := CollisionShape3D.new()
			cs.shape = shape
			cs.transform = t
			body.add_child(cs)
			obstacle_positions.append(p)
			_reserved.append(p)
		lat += 1.3
	_multimesh("JunctionBales" + tag, mesh, xf)

	# Absperrband direkt hinter den Ballen, etwas höher gespannt
	var tape_st := SurfaceTool.new()
	tape_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := o + f * (back + 1.0) - right * (outer + 0.5)
	var b := o + f * (back + 1.0) + right * (outer + 0.5)
	a.y = terrain_height_at(a.x, a.z)
	b.y = terrain_height_at(b.x, b.z)
	var u2 := a.distance_to(b)
	tape_st.set_uv(Vector2(0, 0)); tape_st.add_vertex(a + Vector3.UP * 1.42)
	tape_st.set_uv(Vector2(u2, 0)); tape_st.add_vertex(b + Vector3.UP * 1.42)
	tape_st.set_uv(Vector2(0, 1)); tape_st.add_vertex(a + Vector3.UP * 1.54)
	tape_st.set_uv(Vector2(u2, 1)); tape_st.add_vertex(b + Vector3.UP * 1.54)
	for idx in [0, 1, 2, 1, 3, 2]:
		tape_st.add_index(idx)
	var tm := tape_st.commit()
	tm.surface_set_material(0, _mats["tape"])
	var tmi := MeshInstance3D.new()
	tmi.name = "JunctionTape"
	tmi.mesh = tm
	root.add_child(tmi)
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.06, 1.7, 0.06)
	post_mesh.material = _mats["post"]
	_multimesh("JunctionTapePosts" + tag, post_mesh,
		[Transform3D(Basis(), a + Vector3.UP * 0.8), Transform3D(Basis(), b + Vector3.UP * 0.8)] as Array[Transform3D])

	# Streckenposten mit Fahne (Kulisse) und Zuschauer hinter der Sperre
	var marshal := Sprite3D.new()
	marshal.name = "Streckenposten"
	marshal.texture = _marshal_tex()
	marshal.pixel_size = 0.11
	marshal.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	marshal.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	marshal.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	marshal.shaded = false
	# Posten auf der Kurvenaußenseite
	var out_side: float = _stubs[nr].out_side
	var mp := o + f * (back - 5.0) + right * out_side * (outer + 1.2)
	mp.y = terrain_height_at(mp.x, mp.z)
	marshal.position = mp + Vector3.UP * 0.88
	root.add_child(marshal)
	_reserved.append(mp)
	for k in 14:
		var sp := o + f * (back - 24.0 + _rng.randf_range(27.0, 40.0)) + right * _rng.randf_range(-outer, outer + 2.0)
		sp.y = terrain_height_at(sp.x, sp.z)
		var spr := Sprite3D.new()
		spr.texture = _spectator_tex(_rng.randi_range(0, 5), _rng.randf() < 0.5)
		spr.pixel_size = 0.11
		spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		spr.shaded = false
		spr.position = sp + Vector3.UP * 0.88
		root.add_child(spr)
		_reserved.append(sp)

	# Leitpfosten entlang der gesperrten Straße
	var dpost := CylinderMesh.new()
	dpost.top_radius = 0.06
	dpost.bottom_radius = 0.06
	dpost.height = 1.0
	dpost.radial_segments = 6
	dpost.rings = 1
	dpost.material = _mats["delineator"]
	var dshape := CylinderShape3D.new()
	dshape.radius = 0.06
	dshape.height = 1.0
	for sdist in [45.0, 70.0]:
		for side: float in [-1.0, 1.0]:
			var p: Vector3 = o + f * float(sdist) + right * side * (outer + 0.7)
			if not _free_spot(p, 1.5):
				continue
			p.y = terrain_height_at(p.x, p.z)
			_add_knockable(root, "Leitpfosten", dpost, dshape, p + Vector3.UP * 0.505, 0.06)
			furniture_positions.append(p)
			_reserved.append(p)


func _marshal_tex() -> ImageTexture:
	var src := _spectator_tex(4, true).get_image()
	var img := Image.create(12, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	img.blit_rect(src, Rect2i(0, 0, 8, 16), Vector2i(0, 0))
	for y in range(5, 11):
		img.set_pixel(1, y, Color(0.95, 0.9, 0.2))   # Warnweste-Streifen
		img.set_pixel(6, y, Color(0.95, 0.9, 0.2))
	for y in range(0, 10):
		img.set_pixel(8, y, Color(0.35, 0.25, 0.15))  # Fahnenstange
	for y in range(0, 4):
		for x in range(9, 12):
			img.set_pixel(x, y, Color(0.95, 0.85, 0.1))  # gelbe Fahne
	return _img_tex(img)


func _build_rocks() -> void:
	if def.has("desert"):
		return   # eigene Steine, siehe desert_props.gd
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = _mats["rock"]
	var body := _static_body("Rocks", "")
	var xf: Array[Transform3D] = []
	var tries := 0
	while rock_positions.size() < 26 and tries < 400:
		tries += 1
		var d := _rng.randf_range(40.0, total_length - 40.0)
		var i := _index_at(d)
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		if sample_surface[i] == "snow":
			continue   # Schneestraße: offene Felder, keine Felsen am Rand
		if _built_over(d):
			continue
		var lat := half_widths[i] + SHOULDER + _rng.randf_range(1.2, 4.5)
		var p := _point_at(d) + _right_at(i) * side * lat
		if not _free_spot(p, 3.0):
			continue
		var sx := _rng.randf_range(0.6, 1.3)
		var sy := _rng.randf_range(0.45, 0.9)
		var sz := _rng.randf_range(0.6, 1.3)
		p.y = terrain_height_at(p.x, p.z) + sy * 0.35
		var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sx, sy, sz))
		xf.append(Transform3D(b, p))
		var cs := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = minf(sx, sz) * 0.9
		cs.shape = sph
		cs.position = p
		body.add_child(cs)
		rock_positions.append(p)
		_reserved.append(p)
	_multimesh("RockMeshes", mesh, xf)


func _build_trees() -> void:
	var tree_mesh := _make_tree_mesh(false)
	var snow_mesh := _make_tree_mesh(true)
	var shape := CylinderShape3D.new()
	shape.radius = 0.3
	shape.height = 4.0
	var body := _static_body("Trees", "")
	body.set_meta("bendable", true)
	var xf_normal: Array[Transform3D] = []
	var xf_snow: Array[Transform3D] = []
	var d := 3.0
	var far_next := 6.0
	while d < total_length - 3.0 and tree_positions.size() < MAX_TREES:
		var i := _index_at(d)
		var k := curvature[i]
		var hw := half_widths[i]
		var snowy := sample_surface[i] == "snow"
		for side in [-1.0, 1.0]:
			# Schneestraße: nur vereinzelt Bäume, mit Abstand zum Rand
			if snowy:
				if _rng.randf() < 0.10:
					_try_tree(d, side, hw + _rng.randf_range(9.0, 16.0), xf_normal, xf_snow, body, shape)
				if d >= far_next and _rng.randf() < 0.28:
					_try_tree(d, side, hw + _rng.randf_range(14.0, 30.0), xf_normal, xf_snow, body, shape)
				continue
			# Nahe Reihe: in Kurven-Außenseiten näher an der Fahrbahn
			if _rng.randf() < 0.36:
				var outside: bool = absf(k) > 0.012 and signf(k) == side
				var inside: bool = absf(k) > 0.012 and not outside
				var off := _rng.randf_range(2.2, 5.5)
				if outside:
					off = _rng.randf_range(1.6, 3.0)
				elif inside:
					off = _rng.randf_range(3.5, 7.0)
				_try_tree(d, side, hw + off, xf_normal, xf_snow, body, shape)
			# Hintere Reihe: Waldkulisse
			if d >= far_next and _rng.randf() < 0.28:
				_try_tree(d, side, hw + _rng.randf_range(9.0, 26.0), xf_normal, xf_snow, body, shape)
		if d >= far_next:
			far_next += 12.0
		d += 5.0
	_multimesh("TreeMeshes", tree_mesh, xf_normal)
	_multimesh("SnowTreeMeshes", snow_mesh, xf_snow)


func _try_tree(d: float, side: float, lat: float, xf_normal: Array[Transform3D],
		xf_snow: Array[Transform3D], body: StaticBody3D, shape: Shape3D) -> void:
	if tree_positions.size() >= MAX_TREES:
		return
	var i := _index_at(d)
	var p := _point_at(d) + _right_at(i) * side * lat + forwards[i] * _rng.randf_range(-2.0, 2.0)
	if not _free_spot(p, 2.4):
		return
	var q := nearest_any(p.x, p.z)
	p.y = _terrain_height(p.x, p.z, q) - 0.35
	var s := _rng.randf_range(0.8, 1.3)
	var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.9, 1.2), s))
	var t := Transform3D(b, p)
	if q.surface == "snow":
		_bendables.append(_bend_record(p, [["SnowTreeMeshes", xf_snow.size(), t]], null, Color(0.92, 0.95, 1.0) if snowy else Color(0.16, 0.34, 0.2)))
		xf_snow.append(t)
	else:
		_bendables.append(_bend_record(p, [["TreeMeshes", xf_normal.size(), t]], null, Color(0.16, 0.34, 0.2)))
		xf_normal.append(t)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = p + Vector3.UP * 2.0
	body.add_child(cs)
	tree_positions.append(p)


## Prüft Abstand zur Fahrbahn, zu reservierten Punkten und zu anderen Bäumen.
func _free_spot(p: Vector3, min_sep: float) -> bool:
	var q := nearest_any(p.x, p.z)
	if float(q.dist) < float(q.half_width) + TREE_MIN_EDGE_DIST:
		return false
	return _no_neighbor(p, min_sep)


const HASH_CELL := 4.0
var _spot_hash := {}              ## Rasterzelle -> Punkte aus _reserved und tree_positions
var _hashed_reserved := 0
var _hashed_trees := 0


func _no_neighbor(p: Vector3, min_sep: float) -> bool:
	while _hashed_reserved < _reserved.size():
		_hash_point(_reserved[_hashed_reserved])
		_hashed_reserved += 1
	while _hashed_trees < tree_positions.size():
		_hash_point(tree_positions[_hashed_trees])
		_hashed_trees += 1
	var p2 := Vector2(p.x, p.z)
	var c := Vector2i((p2 / HASH_CELL).floor())
	var n := ceili(min_sep / HASH_CELL)
	for cy in range(c.y - n, c.y + n + 1):
		for cx in range(c.x - n, c.x + n + 1):
			for o: Vector2 in _spot_hash.get(Vector2i(cx, cy), []):
				if p2.distance_to(o) < min_sep:
					return false
	return true


func _hash_point(p: Vector3) -> void:
	var c := Vector2i((Vector2(p.x, p.z) / HASH_CELL).floor())
	if not _spot_hash.has(c):
		_spot_hash[c] = []
	_spot_hash[c].append(Vector2(p.x, p.z))


func _make_tree_mesh(snowy: bool) -> ArrayMesh:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.16
	trunk.bottom_radius = 0.24
	trunk.height = 1.8
	trunk.radial_segments = 5
	trunk.rings = 1
	var cone_a := CylinderMesh.new()
	cone_a.top_radius = 0.0
	cone_a.bottom_radius = 1.5
	cone_a.height = 3.2
	cone_a.radial_segments = 6
	cone_a.rings = 1
	var cone_b := CylinderMesh.new()
	cone_b.top_radius = 0.0
	cone_b.bottom_radius = 1.05
	cone_b.height = 2.6
	cone_b.radial_segments = 6
	cone_b.rings = 1
	var result := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(trunk, 0, Transform3D(Basis(), Vector3(0, 0.9, 0)))
	st.commit(result)
	result.surface_set_material(0, _mats["trunk"])
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(cone_a, 0, Transform3D(Basis(), Vector3(0, 1.4 + 1.6, 0)))
	st.append_from(cone_b, 0, Transform3D(Basis(), Vector3(0, 3.4 + 1.3, 0)))
	st.commit(result)
	result.surface_set_material(1, _mats["crown_snow" if snowy else "crown"])
	return result


func _multimesh(n: String, mesh: Mesh, xf: Array[Transform3D]) -> void:
	if xf.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = n
	mmi.multimesh = mm
	_gen.add_child(mmi)
	_mm_by_name[n] = mm


# =====================================================================
# Umfahrbare Leitpfosten / Hütchen, nachgebende Bäume / Masten / Schilder
# =====================================================================

## Leichter RigidBody auf dem Props-Layer: liegt mit der Welt in Kontakt,
## bremst das Auto nicht (Auto-Mask = world). Treffer werden per Abstand zum
## Auto erkannt und mit einem Abflug-Impuls beantwortet.
func _add_knockable(root: Node3D, n: String, mesh: Mesh, shape: Shape3D, pos: Vector3, _radius: float) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.name = n
	rb.collision_layer = PROP_LAYER
	rb.collision_mask = 1 | PROP_LAYER
	rb.mass = 1.8
	rb.linear_damp = 0.05
	rb.angular_damp = 0.1
	rb.can_sleep = true
	rb.sleeping = true
	rb.freeze = def.get("slope", false)   # auf der Steigung kippten sie sonst von allein um
	rb.position = pos
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	rb.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	rb.add_child(cs)
	root.add_child(rb)
	knockables.append(rb)
	_knock_start[rb] = rb.transform
	return rb


func _tex_cone() -> ImageTexture:
	var img := Image.create(4, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.95, 0.42, 0.08))
	for y in [5, 6, 9, 10]:
		for x in 4:
			img.set_pixel(x, y, Color(0.96, 0.96, 0.94))
	return _img_tex(img)


## Orange Verkehrshütchen an der Abzweig-Einmündung und vor der Haarnadel.
func _build_cones() -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.03
	mesh.bottom_radius = 0.2
	mesh.height = 0.55
	mesh.radial_segments = 8
	mesh.rings = 1
	mesh.material = _mat(_tex_cone())
	var shape := CylinderShape3D.new()
	shape.radius = 0.14
	shape.height = 0.55
	var root := Node3D.new()
	root.name = "Cones"
	_gen.add_child(root)
	var spots: Array[Vector3] = []
	# Abzweig: Reihe vor dem Absperrband auf der gesperrten Straße
	for k in _stubs.size():
		_use_stub(k)
		var right := Vector3(-_stub_forward.z, 0.0, _stub_forward.x)
		var lat := -(SNOW_HALF_WIDTH + SHOULDER)
		while lat <= SNOW_HALF_WIDTH + SHOULDER:
			spots.append(stub_points[0] + _stub_forward * 16.0 + right * lat)
			lat += 1.6
	_use_stub(0)
	# Haarnadel-Einfahrt: Außenseite (rechts)
	var hd := segment_start[int(def.cones)] - 26.0
	while hd <= segment_start[int(def.cones)] - 2.0:
		var i := _index_at(hd)
		spots.append(_point_at(hd) + _right_at(i) * (half_widths[i] + SHOULDER + 0.75))
		hd += 4.0
	for p in spots:
		if not _free_spot(p, 1.2):
			continue
		p.y = terrain_height_at(p.x, p.z)
		_add_knockable(root, "Huetchen", mesh, shape, p + Vector3.UP * 0.28, 0.2)
		obstacle_positions.append(p)
		_reserved.append(p)


func _bend_record(foot: Vector3, parts: Array, node: Node3D, fx_color: Color) -> Dictionary:
	return {"pos": foot, "parts": parts, "node": node, "color": fx_color,
		"tilt": Vector2.ZERO, "wob_dir": Vector2.ZERO, "wob_amp": 0.0, "t": 0.0, "cool": 0.0}


func _finalize_bendables() -> void:
	for rec in _bendables:
		var mms := []
		for part: Array in rec.parts:
			var mm: MultiMesh = _mm_by_name.get(part[0])
			if mm != null:
				mms.append([mm, int(part[1]), part[2]])   # Basis selbst gemerkt (Headless liefert keine Instanzdaten)
		rec["mms"] = mms
		if rec.node != null:
			rec["node_base"] = (rec.node as Node3D).transform


func _apply_bend(rec: Dictionary, tilt_deg: Vector2) -> void:
	var b := Basis()
	var ang := deg_to_rad(tilt_deg.length())
	if ang > 0.0001:
		var lean := Vector3(tilt_deg.x, 0.0, tilt_deg.y).normalized()
		b = Basis(Vector3.UP.cross(lean).normalized(), ang)
	var pivot: Vector3 = rec.pos
	var around := Transform3D(b, pivot - b * pivot)
	rec["bend_basis"] = b   ## zuletzt angewendete Neigung (für Tests/Debug)
	for e: Array in rec.mms:
		(e[0] as MultiMesh).set_instance_transform(e[1], around * (e[2] as Transform3D))
	if rec.node != null:
		var nb: Transform3D = rec.node_base
		(rec.node as Node3D).transform = Transform3D(b * nb.basis, nb.origin)


## Treffer: Neigung weg vom Auto (3–15° je nach Tempo, Summe max. 20°) plus Nachwippen.
func bend_hit(rec: Dictionary, away: Vector2, impact_speed: float) -> void:
	if impact_speed < 2.0 or float(rec.cool) > 0.0:
		return
	var add := lerpf(3.0, 15.0, clampf((impact_speed - 2.0) / 18.0, 0.0, 1.0))
	var tilt: Vector2 = rec.tilt + away * add
	if tilt.length() > 20.0:
		tilt = tilt.normalized() * 20.0
	rec.tilt = tilt
	rec.wob_dir = away
	rec.wob_amp = add * 0.8 + 3.0
	rec.t = 0.0
	rec.cool = 0.4
	if not _active_bend.has(rec):
		_active_bend.append(rec)
	var top: Vector3 = rec.pos + Vector3.UP * (3.0 if rec.parts.size() == 1 and rec.node == null else 2.0)
	_spawn_particles(top, rec.color)


func _spawn_particles(at: Vector3, color: Color) -> void:
	var cp := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.12, 0.12)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = color
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	quad.material = m
	cp.mesh = quad
	cp.amount = 18
	cp.lifetime = 1.0
	cp.one_shot = true
	cp.explosiveness = 0.9
	cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	cp.emission_sphere_radius = 1.0
	cp.direction = Vector3.UP
	cp.spread = 70.0
	cp.initial_velocity_min = 1.0
	cp.initial_velocity_max = 3.0
	cp.gravity = Vector3(0, -6, 0)
	cp.position = at
	_gen.add_child(cp)
	cp.emitting = true
	get_tree().create_timer(2.0).timeout.connect(cp.queue_free)


func _launch(rb: RigidBody3D, car_pos: Vector3, car_vel: Vector3, car_right: Vector3) -> void:
	if float(_knock_cool.get(rb, 0.0)) > 0.0:
		return
	_knock_cool[rb] = 0.3
	var rel := to_local(rb.global_position) - car_pos
	var side := signf(rel.dot(car_right))
	if side == 0.0:
		side = 1.0
	var sp := car_vel.length()
	var v: Vector3
	if sp < 2.0:
		v = Vector3(rel.x, 0.0, rel.z).normalized() * 2.5 + Vector3.UP * 2.0
	else:
		v = car_vel * _rng.randf_range(0.7, 1.0) + car_right * side * _rng.randf_range(1.0, 3.0) \
			+ Vector3.UP * _rng.randf_range(3.0, 6.0)
	rb.freeze = false
	rb.sleeping = false
	rb.linear_velocity = global_basis * v
	rb.angular_velocity = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized() \
		* _rng.randf_range(6.0, 14.0)


## Alles wieder aufstellen (Neustart der Etappe / reset_car).
func reset_props() -> void:
	for rb in knockables:
		if not is_instance_valid(rb):
			continue
		var t: Transform3D = _knock_start[rb]
		rb.linear_velocity = Vector3.ZERO
		rb.angular_velocity = Vector3.ZERO
		rb.transform = t
		var gt := rb.global_transform
		PhysicsServer3D.body_set_state(rb.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, gt)
		PhysicsServer3D.body_set_state(rb.get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, Vector3.ZERO)
		PhysicsServer3D.body_set_state(rb.get_rid(), PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, Vector3.ZERO)
		rb.sleeping = true
		rb.freeze = def.get("slope", false)
	_knock_cool.clear()
	for rec in _bendables:
		if rec.tilt == Vector2.ZERO and not _active_bend.has(rec):
			continue
		rec.tilt = Vector2.ZERO
		rec.wob_amp = 0.0
		rec.cool = 0.0
		_apply_bend(rec, Vector2.ZERO)
	_active_bend.clear()


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _connect_runtime() -> void:
	if _car == null or not is_instance_valid(_car):
		_car = get_tree().get_first_node_in_group("player_car") as Node3D
		_car_has_signal = false
		if _car != null:
			_car_prev = to_local(_car.global_position)
			_car_vel = Vector3.ZERO
			if _car.has_signal("collided"):
				_car.connect("collided", _on_car_collided)
				_car_has_signal = true
	if _timer_node == null or not is_instance_valid(_timer_node):
		_timer_node = get_tree().get_first_node_in_group("stage_timer")
		if _timer_node != null and _timer_node.has_signal("run_reset") \
				and not _timer_node.is_connected("run_reset", reset_props):
			_timer_node.connect("run_reset", reset_props)


func _on_car_collided(body: Node, point: Vector3, _normal: Vector3, impact_speed: float) -> void:
	if body is RigidBody3D and _knock_start.has(body):
		var cx := global_transform.affine_inverse() * _car.global_transform
		_launch(body, cx.origin, _car_vel, cx.basis.x.normalized())
		return
	if body == null or not body.has_meta("bendable"):
		return
	var lp := to_local(point)
	var best: Dictionary = {}
	var bd := 3.0
	for rec in _bendables:
		var dd := Vector2(lp.x - rec.pos.x, lp.z - rec.pos.z).length()
		if dd < bd:
			bd = dd
			best = rec
	if best.is_empty():
		return
	var car_p := to_local(_car.global_position)
	var away := Vector2(best.pos.x - car_p.x, best.pos.z - car_p.z).normalized()
	bend_hit(best, away, impact_speed)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_connect_runtime()
	for rb in _knock_cool.keys():
		_knock_cool[rb] = float(_knock_cool[rb]) - delta
	# Nachwippen
	for k in range(_active_bend.size() - 1, -1, -1):
		var rec: Dictionary = _active_bend[k]
		rec.t = float(rec.t) + delta
		rec.cool = float(rec.cool) - delta
		var t: float = rec.t
		var wob := float(rec.wob_amp) * exp(-5.0 * t) * sin(TAU * 2.4 * t)
		_apply_bend(rec, rec.tilt + rec.wob_dir * wob)
		if t > 1.2:
			_apply_bend(rec, rec.tilt)
			rec.cool = 0.0
			_active_bend.remove_at(k)
	if _car == null:
		return
	if lap > 0.0:
		_lap_hint = 0.0 if _timer_node and _timer_node.state == StageTimer.State.READY else project_distance(_car.global_position)
	for rec in _flags:
		if float(rec.cool) <= 0.0:
			var off := _flat(rec.pos - to_local(_car.global_position))
			if off.length() < 1.6:
				bend_hit(rec, off.normalized(), _car_vel.length())
	var cx := global_transform.affine_inverse() * _car.global_transform
	var cp := cx.origin
	_car_vel = (cp - _car_prev) / maxf(delta, 0.0001)
	if _car_vel.length() > 120.0:
		_car_vel = Vector3.ZERO   # Teleport (Reset)
	_car_prev = cp
	var inv := cx.affine_inverse()
	var right := cx.basis.x.normalized()
	# Pfosten/Hütchen: Treffer, wenn sie in der Karosserie-Box stecken
	for rb in knockables:
		var pp := to_local(rb.global_position)
		if pp.distance_squared_to(cp) > 36.0:
			continue
		var lp := inv * pp
		if absf(lp.x) < 1.1 and absf(lp.z) < 2.3 and lp.y > -1.0 and lp.y < 1.6:
			_launch(rb, cp, _car_vel, right)
	# Ohne collided-Signal: Bäume/Masten/Schilder ebenfalls per Abstand erkennen
	if not _car_has_signal:
		for rec in _bendables:
			var fp: Vector3 = rec.pos
			if Vector2(fp.x - cp.x, fp.z - cp.z).length_squared() > 16.0:
				continue
			var lp := inv * (fp + Vector3.UP * 1.0)
			if absf(lp.x) < 1.25 and absf(lp.z) < 2.4:
				var away := Vector2(fp.x - cp.x, fp.z - cp.z).normalized()
				var spd := maxf(0.0, _car_vel.dot(Vector3(away.x, 0.0, away.y)))
				bend_hit(rec, away, spd)

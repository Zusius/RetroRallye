extends SceneTree
## Misst alle Strecken der Karriere für die Zeitjagd und schreibt scripts/track/time_trial_data.gd sowie die
## Liste für server/server.py (--server gibt sie aus). Neu laufen lassen, wenn sich dort Strecken ändern:
##   godot --headless --path . -s res://tools/zeitjagd_daten.gd

const OUT := "res://scripts/track/time_trial_data.gd"


func _initialize() -> void:
	var career: GDScript = load("res://scripts/core/career.gd")
	var kit: GDScript = load("res://scripts/car/car_kit.gd")
	var stages: GDScript = load("res://scripts/track/stages.gd")
	var drift: GDScript = load("res://scripts/track/drift_tracks.gd")
	var out := FileAccess.open(OUT, FileAccess.WRITE)
	out.store_string("extends RefCounted\n## Strecken der Karriere in der Zeitjagd: Kennung -> [Länge bis zum Ziel in m, {Wetter: beste Reifen}].\n"
		+ "## Erzeugt von tools/zeitjagd_daten.gd, nicht von Hand ändern.\n\nconst STAGES := {\n")
	var server := PackedStringArray()
	for id: String in career.RALLIES:
		for leg: Array in career.RALLIES[id].legs:
			var weather := []
			var length := 0.0
			for cond: String in ([leg[1], leg[2]] if leg[1] != leg[2] and career.PAR.has(leg[0] + ":" + leg[2]) else [leg[1]]):
				var t := _measure(stages, leg[0], cond)
				length = t.finish_dist
				weather.append("\"%s\": \"%s\"" % [cond, _tires(kit, t)])
				t.free()
			out.store_string("\t\"%s\": [%d, {%s}],\n" % [leg[0], roundi(length), ", ".join(weather)])
			server.append("%s %d %s" % [leg[0], roundi(length), " ".join(weather.map(func(w: String) -> String: return w.get_slice("\"", 1)))])
	out.store_string("}\n")
	if "--server" in OS.get_cmdline_user_args():
		for s in server:
			print(s)
		for id: String in drift.LIST:
			print("%s %d" % [id, roundi(_lap(drift, id) * drift.LAPS)])
	print(server.size(), " Strecken")
	quit()


## Nur die Mittellinie, ohne Landschaft
func _measure(stages: GDScript, id: String, cond: String) -> Node3D:
	var t: Node3D = load("res://scripts/track/track_builder.gd").new()
	t.stage_id = id
	t.condition = cond
	t.def = stages.get_def(id)
	t.layout = t.def.layout
	t.snowy = cond in ["winter", "sturm"] or cond in stages.NORTH
	t.junction_segment = t.def.junction
	t._rng = RandomNumberGenerator.new()
	t._rng.seed = int(t.def.seed)
	t._noise = FastNoiseLite.new()
	t._gen = Node3D.new()
	t.add_child(t._gen)
	t._compute_centerline()
	return t


func _lap(drift: GDScript, id: String) -> float:
	return float(drift.data(id).lap)


## Die Sorte, die über die ganze Strecke am meisten Grip bringt
func _tires(kit: GDScript, t: Node3D) -> String:
	var best := ""
	var most := -INF
	for sort: String in kit.TIRES:
		var sum := 0.0
		var d := 0.0
		while d < t.finish_dist:
			sum += log(float(kit.TIRES[sort].grip.get(t.road_at(d), 1.0)))
			d += 5.0
		if sum > most:
			most = sum
			best = sort
	return best

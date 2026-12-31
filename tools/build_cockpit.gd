extends SceneTree
## Baut die Innenräume für die Sicht vom Fahrersitz (scenes/car/cockpit_<raum>.scn). Nach Änderungen:
##   godot --headless --path . -s res://tools/build_cockpit.gd
## Gebaut werden alle Räume, oder nur einzelne:   … -- [ordner=C:/…] raum=dachs raum=luchs_b
## Ein neuer Raum braucht einen Eintrag in ROOMS (scripts/car/car_look.gd) und ein Bild (tools/cockpit_bilder.gd).
## Die Räume stehen in tools/cockpits/<auto>.gd, der gemeinsame Baukasten in kit.gd. "Mängel" muss leer sein (siehe flaws()).

const CARS := ["falke", "wiesel", "dachs", "elch", "luchs", "kranich", "skorpion", "d36"]


func _initialize() -> void:
	var bad := 0
	var folder := "res://scenes/car"
	var only: Array[String] = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("ordner="):
			folder = a.trim_prefix("ordner=")
		elif a.begins_with("raum="):
			only.append(a.trim_prefix("raum="))
	for car: String in CARS:
		var script := load("res://tools/cockpits/%s.gd" % car) as GDScript
		var rooms: Dictionary = script.new().rooms()
		for room: String in rooms:
			if not only.is_empty() and not room in only:
				continue
			var kit: RefCounted = script.new()   # frischer Baukasten je Raum
			var path := "%s/cockpit_%s.scn" % [folder, room]
			var err := ResourceSaver.save(kit.build(Callable(kit, (rooms[room] as Callable).get_method())), path, ResourceSaver.FLAG_COMPRESS)
			print(path, ", Speichern: ", error_string(err), ", Mängel: ", kit.flaws())
			bad += int(err != OK)
	quit(bad)

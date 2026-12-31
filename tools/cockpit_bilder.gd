extends SceneTree
## Vorschaubilder der Innenräume für die Garage (assets/cockpits/<raum>.png), im Spiel vom Fahrersitz aus aufgenommen.
## Nach Änderungen an den Räumen neu machen, mit Fenster:
##   godot --path . -s res://tools/cockpit_bilder.gd [-- raum=falke_a]

const SIZE := Vector2i(214, 120)


func _initialize() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 720)
	var only: Array[String] = []
	for a in OS.get_cmdline_user_args():
		only.append(a.trim_prefix("raum="))
	var look: GDScript = load("res://scripts/car/car_look.gd")
	var stages: GDScript = load("res://scripts/track/stages.gd")
	stages.current = "talrunde"
	stages.condition = "sommer"
	DirAccess.make_dir_recursive_absolute("res://assets/cockpits")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.start_in_menu = false
	root.add_child(main)
	for i in 12:
		await physics_frame
	var track: Node3D = get_first_node_in_group("track")
	var car: RigidBody3D = get_first_node_in_group("player_car")
	var cam: Camera3D = get_first_node_in_group("chase_camera")
	car.use_player_input = false
	main.checkpoints.set_physics_process(false)
	main._menu.settings.music.drive = "eurobeat"
	main._music.place = "drive"
	for model: String in look.ROOMS:
		for pick: String in look.ROOMS[model]:
			var room: String = look.ROOMS[model][pick]
			if not only.is_empty() and not room in only:
				continue
			cam.set_mode(0)
			car.set_kit({"car": model, "look": {"room": pick}})
			car.reset_to(main._settled(track.global_transform * track.transform_at(700.0).translated_local(Vector3.UP * main.reset_height)))
			for i in 20:
				await physics_frame
			cam.set_mode(2)
			car.linear_velocity = -car.global_basis.z * 24
			car.input_throttle = 0.4
			for i in 90:
				await physics_frame
				if i > 45 and car.in_cockpit() and car._cockpit._off <= 0.0:
					break
			for layer in root.find_children("*", "CanvasLayer", true, false):
				layer.visible = false
			paused = true
			for i in 4:
				await process_frame
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
			im.save_png("res://assets/cockpits/%s.png" % room)
			print("Bild ", room)
			paused = false
	quit()

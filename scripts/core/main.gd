extends Node
## Wurzel des Spiels: setzt das Auto beim Start auf den SpawnPoint
## und behandelt die Action "reset_car".


func _ready() -> void:
	var haptics: Node = preload("res://scripts/core/haptics.gd").new()
	haptics.name = "Haptics"
	add_child(haptics)
	_reset_car_to_spawn()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("reset_car"):
		_reset_car_to_spawn()
		get_viewport().set_input_as_handled()


func _reset_car_to_spawn() -> void:
	var car := get_tree().get_first_node_in_group("player_car") as Car
	var spawn := get_tree().get_first_node_in_group("spawn_point") as Node3D
	if car == null or spawn == null:
		push_warning("Main: Auto oder SpawnPoint nicht gefunden.")
		return
	car.reset_to(spawn.global_transform)
	get_tree().call_group("stage_timer", "reset_run")
	get_tree().call_group("chase_camera", "snap")

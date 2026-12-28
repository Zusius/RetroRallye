extends Camera3D
## PLATZHALTER - schaut das Auto (Gruppe "player_car") von hinten-oben an.
## Wird vom Kamera/HUD-Agent ersetzt.

@export var distance: float = 6.0
@export var height: float = 2.5

var _target: Node3D


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_target):
		_target = get_tree().get_first_node_in_group("player_car") as Node3D
		if _target == null:
			return
	# Auto faehrt in -Z (Godot-Konvention), also liegt "hinten" bei +Z.
	var back := _target.global_transform.basis.z
	back.y = 0.0
	if back.length_squared() < 0.0001:
		back = Vector3.BACK
	back = back.normalized()
	global_position = _target.global_position + back * distance + Vector3.UP * height
	look_at(_target.global_position + Vector3.UP * 0.5, Vector3.UP)

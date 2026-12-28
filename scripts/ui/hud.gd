extends Control
## PLATZHALTER - zeigt die Geschwindigkeit des Autos an.
## Wird vom Kamera/HUD-Agent ersetzt.

@onready var _speed_label: Label = $SpeedLabel

var _car: Car


func _process(_delta: float) -> void:
	if not is_instance_valid(_car):
		_car = get_tree().get_first_node_in_group("player_car") as Car
		if _car == null:
			return
	_speed_label.text = "%d km/h" % roundi(_car.speed_kmh)

class_name Car
extends RigidBody3D
## PLATZHALTER - wird vom Auto-Agent durch das echte Fahrmodell ersetzt.
## Oeffentliche Schnittstelle siehe docs/CONTRACTS.md (nicht umbenennen).

## Aktuelle Geschwindigkeit in km/h (wird vom HUD gelesen).
var speed_kmh: float = 0.0
## Untergrund unter dem Auto: "gravel", "mud" oder "snow".
var current_surface: String = "gravel"


func _physics_process(_delta: float) -> void:
	speed_kmh = linear_velocity.length() * 3.6


## Setzt das Auto auf die Transform t und nullt alle Geschwindigkeiten.
func reset_to(t: Transform3D) -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = t
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, t)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, Vector3.ZERO)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, Vector3.ZERO)
	speed_kmh = 0.0

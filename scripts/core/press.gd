extends Node
## Pressefotograf der Karriere: beobachtet eine Etappe und knipst Einschläge, Sprünge und Drifts von
## außen. Je Art bleibt das stärkste Bild der Rallye in Career.moments; daraus macht newspaper.gd
## die Schlagzeile. Jedes Foto ist ein einzelnes kleines Bild aus einer eigenen Kamera.

const Career := preload("res://scripts/core/career.gd")
const Stages := preload("res://scripts/track/stages.gd")

const SIZE := Vector2i(300, 208)
const KINDS := ["crash", "jump", "drift", "finish"]
const BEAMS := 2                     ## Ebene der Lichtstrahlen, siehe light_beams.gd
const PAUSE := 1.2                   ## s zwischen zwei Fotos
const CRASH_MIN := 7.0               ## m/s
const AIR_MIN := 0.4                 ## s in der Luft bis zum Foto
const DRIFT_MIN := 28.0              ## Grad
const DRIFT_TIME := 0.35
## Art des getroffenen Körpers (track_builder.gd) -> was in der Zeitung steht
const THINGS := {"Trees": "tree", "HayBales": "hay", "Guardrail": "rail", "Signs": "sign", "Masts": "sign", "Building": "house",
	"Boulders": "rock", "Rocks": "rock", "Fence": "fence", "Crates": "crate", "Container": "box", "Crane": "sign", "Boat": "boat", "Hut": "hut",
	"Tunnel": "tunnel", "Bridge": "fence", "Logs": "logs", "Mast": "sign",
	"IceHut": "icehut", "SnowWall": "snow", "IceWall": "ice",
	"Palm": "palm", "Tent": "tent", "Truck": "truck", "ClayHouse": "clay", "Stall": "stall", "Column": "ruin", "RuinWall": "ruin", "Sphinx": "sphinx",
	"Plane": "plane", "Wreck": "wreck", "Pond": "pond", "Needle": "rock", "RockArch": "rock"}

var _car: RigidBody3D
var _track: Node3D
var _timer: StageTimer
var _shots := {}                     ## Art -> {view, cam, score, what, taken}
var _air := 0.0
var _drift := 0.0
var _wait := 0.0


func setup(car: RigidBody3D, track: Node3D, timer: StageTimer) -> void:
	_car = car
	_track = track
	_timer = timer
	_car.collided.connect(_on_collided)
	for kind: String in KINDS:
		var vp := SubViewport.new()
		vp.size = SIZE
		vp.world_3d = car.get_world_3d()
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(vp)
		var cam := Camera3D.new()
		cam.fov = 33.0
		cam.cull_mask &= ~BEAMS   # Lichtkegel überstrahlen das Bild
		cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		vp.add_child(cam)
		cam.make_current()
		_shots[kind] = {"view": vp, "cam": cam, "score": float(Career.moments.get(kind, {}).get("score", 0.0)), "what": "", "taken": false}


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_car) or _timer.state != StageTimer.State.RUNNING:
		return
	_wait = maxf(0.0, _wait - delta)
	var v := _car.linear_velocity.length()
	_air = 0.0 if _car.is_grounded else _air + delta
	if _air >= AIR_MIN and _air - delta < AIR_MIN:
		_shoot("jump", v)
	var slip := absf(_car.slip_angle_deg)
	_drift = _drift + delta if _car.is_grounded and slip > DRIFT_MIN and slip < 100.0 and v > 13.0 else 0.0
	if _drift >= DRIFT_TIME:
		_shoot("drift", slip * v, 1.15)


func _on_collided(body: Node, _point: Vector3, _normal: Vector3, speed: float) -> void:
	if _timer.state != StageTimer.State.RUNNING or speed < CRASH_MIN or not body is StaticBody3D:
		return
	var what: String = THINGS.get(body.get_meta("thing", ""), "")
	if what != "":
		_shoot("crash", speed, 1.0, what, true)


## better = um so viel muss das Bild stärker sein als das bisherige
func _shoot(kind: String, score: float, better := 1.0, what := "", now := false) -> void:
	var s: Dictionary = _shots[kind]
	if score <= float(s.score) * better or (_wait > 0.0 and not now):
		return
	s.score = score
	s.what = what
	s.taken = true
	_wait = PAUSE
	(s.cam as Camera3D).global_transform = _best_view(0.6 if kind == "jump" else 1.25)
	(s.view as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE


## Etappe vorbei: Zielfoto, dazu alles merken, was bisher das Stärkste war. Die Bilder kommen
## zwei Bilder später nach, dann ist auch das Zielfoto fertig.
func finish() -> void:
	_shots.finish.score = 0.0   # das Zielfoto ist immer das neueste
	_shoot("finish", 1.0, 1.0, "", true)
	var fresh := []
	for kind: String in KINDS:
		var s: Dictionary = _shots[kind]
		if s.taken:
			Career.moments[kind] = {"score": s.score, "what": s.what, "image": null}
			fresh.append(kind)
	await get_tree().process_frame
	await get_tree().process_frame
	for kind: String in fresh:
		var img := (_shots[kind].view as SubViewport).get_texture().get_image()
		if img and Career.moments.has(kind):
			Career.moments[kind].image = img


## Schräg von vorn, wenn dort freie Sicht ist, sonst von der Seite oder von hinten
## low = Höhe der Kamera über dem Boden; hohes Gras reicht bis etwa 1 m.
func _best_view(low: float) -> Transform3D:
	var at := _car.global_position
	var fwd := _car.linear_velocity if _car.linear_velocity.length() > 3.0 else -_car.global_basis.z
	fwd = Vector3(fwd.x, 0, fwd.z).normalized()
	var right := fwd.cross(Vector3.UP)
	var trees: Array[Vector2] = []       # die Kronen haben keinen Körper, deshalb eigens prüfen
	for t: Vector3 in _track.tree_positions:
		var g: Vector3 = _track.to_global(t)
		if absf(g.x - at.x) < 11.0 and absf(g.z - at.z) < 11.0:
			trees.append(Vector2(g.x, g.z))
	var view := at - fwd * 6.0 + Vector3.UP * 1.6
	for q: Vector2 in [Vector2(5.6, 3.0), Vector2(5.6, -3.0), Vector2(1.5, 6.2), Vector2(1.5, -6.2), Vector2(-4.5, 4.2), Vector2(-4.5, -4.2)]:
		var p := at + fwd * q.x + right * q.y
		var l := _track.to_local(p)
		p.y = maxf(_track.to_global(Vector3(l.x, _track.terrain_height_at(l.x, l.z), l.z)).y + low, at.y - 0.6)
		if p.y - at.y > 2.5:
			continue   # Böschung im Weg
		if _clear(p, at, trees):
			view = p
			break
	return Transform3D(Basis.IDENTITY, view).looking_at(at + Vector3.UP * 0.15)


## Freier Blick auf Mitte, Bug und Heck, und keine Baumkrone davor
func _clear(from: Vector3, at: Vector3, trees: Array[Vector2]) -> bool:
	var a := Vector2(from.x, from.z)
	var b := Vector2(at.x, at.z).lerp(a, 0.25)
	for t in trees:
		if Geometry2D.get_closest_point_to_segment(t, a, b).distance_to(t) < 2.2:
			return false
	var space := _car.get_world_3d().direct_space_state
	for k: float in [0.0, -1.6, 1.6]:
		var ray := PhysicsRayQueryParameters3D.create(from, at + _car.global_basis.z * k + Vector3.UP * 0.2, 0xFFFFFFFF, [_car.get_rid()])
		ray.hit_from_inside = true
		if not space.intersect_ray(ray).is_empty():
			return false
	return true

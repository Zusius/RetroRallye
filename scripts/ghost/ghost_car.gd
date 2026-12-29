extends Node3D
## Optik des Ghost-Autos: reine Kopie der Auto-Meshes, ohne Physik, Kollision,
## Gruppen und Skripte. Wird von ghost_system.gd erzeugt und pro Physik-Tick gestellt.
##
## Aufbau: car.tscn wird instanziiert (nicht in den Baum gehaengt, _ready des Autos
## laeuft also nie). Daraus wird der Knoten "Visual" herausgeloest bzw. - in der
## aelteren Variante - alle Kinder des Car-Roots ausser Kollision/Physik. Im
## herausgeloesten Teil bleiben nur Node3D/MeshInstance3D; alles andere (Lichter,
## Partikel, Audio, Areas, Kollision) wird verworfen. Der Car-Root wird freigegeben.

const TINT := Color(0.42, 0.68, 1.0)
const TINT_MIX := 0.75

## Grund-Deckkraft.
var base_alpha: float = 0.55
## Unter dieser Kameradistanz (m) beginnt das Ausblenden.
var fade_near_start: float = 6.0
## Ab dieser Kameradistanz (m) ist der Ghost unsichtbar.
var fade_near_end: float = 1.5

var _materials: Array[StandardMaterial3D] = []
var _bases: Array[Color] = []           # Farbe des echten Autos je Material
var _steer_nodes: Array[Node3D] = []    # FL, FR
var _spin_front: Array[Node3D] = []
var _spin_rear: Array[Node3D] = []
var _alpha_scale: float = 1.0           # Ein-/Ausblenden von aussen (Ziel, Taste G)
var _current_alpha: float = -1.0


## Baut die Optik aus einer Auto-Szene. Gibt false zurueck, wenn nichts Brauchbares drin ist.
func build_from_scene(ps: PackedScene) -> bool:
	if ps == null:
		return false
	var src := ps.instantiate()
	var parts: Array[Node] = []
	var visual := src.get_node_or_null("Visual")
	if visual:
		parts.append(visual)
	else:
		for c in src.get_children():
			if c is CollisionObject3D or c is CollisionShape3D or c is CollisionPolygon3D:
				continue
			if c is Node3D:
				parts.append(c)
	for p in parts:
		src.remove_child(p)
		_sanitize(p)
		if is_instance_valid(p):
			add_child(p)
	src.free()
	_collect()
	return _materials.size() > 0


## Setzt Pose aus einem Sample (Welt-Transform + Radwerte).
func apply_pose(xf: Transform3D, steer: float, spin_f: float, spin_r: float) -> void:
	global_transform = xf
	for s in _steer_nodes:
		s.rotation.y = steer
	for s in _spin_front:
		s.rotation.x = spin_f
	for s in _spin_rear:
		s.rotation.x = spin_r


func set_tint(tint: Color) -> void:
	for i in _materials.size():
		# Leicht aufhellen, damit dunkle Teile (Reifen) nicht schwarz bleiben.
		var c := _bases[i].lerp(tint, TINT_MIX).lerp(Color.WHITE, 0.1)
		_materials[i].emission = c * 0.35
		c.a = maxf(_current_alpha, 0.0) if _current_alpha >= 0.0 else base_alpha
		_materials[i].albedo_color = c


func set_alpha_scale(a: float) -> void:
	_alpha_scale = clampf(a, 0.0, 1.0)


func update_fade(cam: Camera3D) -> void:
	var near := 1.0
	if cam:
		var d := cam.global_position.distance_to(global_position)
		near = clampf((d - fade_near_end) / maxf(fade_near_start - fade_near_end, 0.01), 0.0, 1.0)
	var a := base_alpha * near * _alpha_scale
	if absf(a - _current_alpha) < 0.004:
		return
	_current_alpha = a
	visible = a > 0.01
	for m in _materials:
		m.albedo_color.a = a


func current_alpha() -> float:
	return maxf(_current_alpha, 0.0)


# --- intern -----------------------------------------------------------------

## Entfernt alles ausser Node3D/MeshInstance3D, Skripte und Gruppen.
func _sanitize(n: Node) -> void:
	for c in n.get_children():
		var keep := (c is MeshInstance3D) or (c.get_class() == "Node3D")
		if not keep:
			n.remove_child(c)
			c.free()
		else:
			_sanitize(c)
	n.set_script(null)
	for g in n.get_groups():
		n.remove_from_group(g)
	n.owner = null


func _collect() -> void:
	var cache := {}
	for mi in _all_meshes(self):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var base := Color(0.8, 0.8, 0.8)
		var src: Material = mi.material_override
		if src == null and mi.mesh and mi.mesh.get_surface_count() > 0:
			src = mi.get_active_material(0)
		if src is BaseMaterial3D:
			base = (src as BaseMaterial3D).albedo_color
		var key := base.to_html(false)
		var m: StandardMaterial3D = cache.get(key)
		if m == null:
			m = StandardMaterial3D.new()
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			m.cull_mode = BaseMaterial3D.CULL_BACK
			# Eigenleuchten: bleibt auch im Schatten als blauer Ghost erkennbar.
			m.emission_enabled = true
			m.roughness = 1.0
			cache[key] = m
			_materials.append(m)
			_bases.append(base)
		mi.material_override = m
	var wheels := find_child("Wheels", true, false)
	if wheels:
		for wn in ["FL", "FR", "RL", "RR"]:
			var w := wheels.get_node_or_null(wn)
			if w == null:
				continue
			var steer := w.get_node_or_null("Steer") as Node3D
			var spin := w.get_node_or_null("Steer/Spin") as Node3D
			if steer and wn.begins_with("F"):
				_steer_nodes.append(steer)
			if spin:
				(_spin_front if wn.begins_with("F") else _spin_rear).append(spin)
	set_tint(TINT)


func _all_meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for c in n.get_children():
		if c is MeshInstance3D:
			out.append(c)
		out.append_array(_all_meshes(c))
	return out

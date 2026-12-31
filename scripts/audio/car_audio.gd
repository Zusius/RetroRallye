class_name CarAudio
extends Node
## Fahrzeugsound des Spielerautos: Motor + Turbo + Fehlzündungen (Bus "Engine"),
## Reifen/Untergrund (Bus "Surface"), Einschläge/Schrammen (Bus "Impacts").
## Alles wird zur Laufzeit synthetisiert (AudioStreamGenerator), keine Dateien.
##
## Findet das Auto über die Gruppe "player_car" (auch wenn es später kommt oder
## ersetzt wird) und liest dessen öffentliche Werte defensiv.
##
## Wiedergabe bewusst nicht-positional (AudioStreamPlayer statt 3D): die Kamera
## hängt immer am Auto, ein 3D-Player brächte nur Panning-/Dämpfungssprünge beim
## Kamerawechsel und hinge vom Listener im SubViewport ab. Deshalb muss der Knoten
## auch nicht am Auto hängen – er kann irgendwo unter Main liegen.
##
## F6 schaltet den Motorsound stumm/an (nur zum Testen).

const BUS_ENGINE := "Engine"
const BUS_SURFACE := "Surface"
const BUS_IMPACTS := "Impacts"

@export var enabled := true:
	set(v):
		enabled = v
		_apply_enabled()
@export_range(-60.0, 12.0, 0.5) var engine_volume_db := 0.0:
	set(v):
		engine_volume_db = v
		_apply_volumes()
@export_range(-60.0, 12.0, 0.5) var surface_volume_db := 0.0:
	set(v):
		surface_volume_db = v
		_apply_volumes()
@export_range(-60.0, 12.0, 0.5) var impact_volume_db := 0.0:
	set(v):
		impact_volume_db = v
		_apply_volumes()
## Abtastrate der Synthese (22050 spart CPU, klingt passend retro).
@export var mix_rate := 22050.0
## Größe des Generator-Puffers (s). Muss den längsten Frame-Ruckler überbrücken.
@export var buffer_length := 0.2
## Ziel-Vorlauf (s): so viel wird gepuffert, mehr nicht (Latenz).
@export var target_latency := 0.06
## Mindestgeschwindigkeit eines collided-Treffers für einen Crash-Sound (m/s).
@export var crash_min_impact := 2.0
## impact_speed, ab dem der Crash voll laut ist (m/s).
@export var crash_full_impact := 16.0
## Motor und Untergrund so weit absenken, solange der Beifahrer funkt (dB, 0 = aus).
@export_range(-24.0, 0.0, 0.5) var codriver_duck_db := 0.0
## Ab diesem Spitzenpegel auf dem Bus "CoDriver" gilt der Beifahrer als sprechend (dBFS).
@export var codriver_duck_threshold_db := -50.0
## Zweiter Treffer am selben Körper innerhalb dieser Zeit = Schrammen (s).
@export var scrape_window := 0.45

## Gemessene Synthesezeit des letzten Frames (µs) und gleitender Mittelwert.
var synth_usec := 0
var synth_usec_avg := 0.0
var engine_muted := false

var state := CarAudioState.new()
var engine := EngineSynth.new()
var surface := SurfaceSynth.new()
var impacts := ImpactSynth.new()

var _car: Node = null
var _players := {}                  # name -> AudioStreamPlayer
var _playbacks := {}                # name -> AudioStreamGeneratorPlayback
var _buf_total := {}
var _pending_dt := {}
var _last_hit_body: Object = null
var _last_hit_time := -10.0
var _scrape_hold := 0.0
var _time := 0.0
var _duck := 0.0


var _dead := 0.0                   ## dB, abgestorbener Motor


func _ready() -> void:
	add_to_group("car_audio")
	_players["engine"] = _make_player("Engine", BUS_ENGINE)
	_players["surface"] = _make_player("Surface", BUS_SURFACE)
	_players["impacts"] = _make_player("Impacts", BUS_IMPACTS)
	_apply_volumes()
	_apply_enabled()


func _exit_tree() -> void:
	# Playbacks freigeben, sonst hält der AudioServer sie beim Beenden fest.
	for k in _players:
		var p := _players[k] as AudioStreamPlayer
		p.stop()
		p.stream = null
	_playbacks.clear()


func _make_player(node_name: String, bus: String) -> AudioStreamPlayer:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = mix_rate
	gen.buffer_length = buffer_length
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.stream = gen
	p.bus = bus if AudioServer.get_bus_index(bus) >= 0 else &"Master"
	add_child(p)
	return p


func _apply_volumes() -> void:
	if _players.is_empty():
		return
	_players["engine"].volume_db = engine_volume_db + _duck + _dead
	_players["surface"].volume_db = surface_volume_db + _duck
	_players["impacts"].volume_db = impact_volume_db


func _apply_enabled() -> void:
	if _players.is_empty():
		return
	for k in _players:
		var p: AudioStreamPlayer = _players[k]
		var on: bool = enabled and not (k == "engine" and engine_muted)
		if on and not p.playing:
			p.play()
			_playbacks[k] = p.get_stream_playback()
			_buf_total[k] = 0
		elif not on and p.playing:
			p.stop()
			_playbacks.erase(k)


func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.keycode == KEY_F6:
		engine_muted = not engine_muted
		_apply_enabled()


func _find_car() -> void:
	if is_instance_valid(_car) and _car.is_inside_tree():
		return
	_car = get_tree().get_first_node_in_group("player_car")
	if _car == null:
		return
	if _car.has_signal("collided") and not _car.is_connected("collided", _on_collided):
		_car.connect("collided", _on_collided)


func _on_collided(body: Node, _point: Vector3, _normal: Vector3, impact_speed: float) -> void:
	var same := body == _last_hit_body and _time - _last_hit_time < scrape_window
	_last_hit_body = body
	_last_hit_time = _time
	if same:
		_scrape_hold = 0.3
	var light := body is RigidBody3D
	if impact_speed >= crash_min_impact and (not same or impact_speed > crash_min_impact * 3.0):
		var s := clampf((impact_speed - crash_min_impact) / (crash_full_impact - crash_min_impact), 0.0, 1.0)
		impacts.crash(0.25 + 0.75 * s, light)


func _process(delta: float) -> void:
	_time += delta
	_find_car()
	if not enabled:
		return
	if _car:
		state.read_from(_car)
	else:
		state.speed_kmh = 0.0
		state.throttle = 0.0
	_update_duck(delta)
	var dead := move_toward(_dead, -60.0 if _car and _car.engine_dead else 0.0, 32.0 * delta)
	if dead != _dead:   # Totalschaden: Der Motor stirbt ab
		_dead = 0.0 if dead > _dead else dead
		_apply_volumes()
	_scrape_hold = maxf(_scrape_hold - delta, 0.0)
	state.scrape = 1.0 if _scrape_hold > 0.0 else 0.0

	var t0 := Time.get_ticks_usec()
	_fill("engine", engine, delta)
	_fill("surface", surface, delta)
	_fill("impacts", impacts, delta)
	synth_usec = Time.get_ticks_usec() - t0
	synth_usec_avg = lerpf(synth_usec_avg, float(synth_usec), 0.05)


## Ducking: Motor/Untergrund leiser, solange auf dem Bus "CoDriver" Signal liegt.
func _update_duck(delta: float) -> void:
	var target := 0.0
	var cd := AudioServer.get_bus_index(&"CoDriver")
	if cd >= 0 and codriver_duck_db < 0.0:
		var pk := maxf(AudioServer.get_bus_peak_volume_left_db(cd, 0), AudioServer.get_bus_peak_volume_right_db(cd, 0))
		if pk > codriver_duck_threshold_db:
			target = codriver_duck_db
	var k := SynthUtil.smooth_k(0.06 if target < _duck else 0.4, delta)
	var nd := _duck + (target - _duck) * k
	if absf(nd - _duck) > 0.01 or (target == 0.0 and _duck != 0.0 and absf(nd) < 0.01):
		_duck = nd if absf(nd) >= 0.01 else 0.0
		_apply_volumes()


func _fill(key: String, synth: RefCounted, delta: float) -> void:
	var pb: AudioStreamGeneratorPlayback = _playbacks.get(key)
	if pb == null:
		return
	var avail := pb.get_frames_available()
	_buf_total[key] = maxi(int(_buf_total.get(key, 0)), avail)
	var queued: int = int(_buf_total[key]) - avail
	var n := clampi(int(target_latency * mix_rate) - queued, 0, avail)
	_pending_dt[key] = float(_pending_dt.get(key, 0.0)) + delta
	if n <= 0:
		return
	pb.push_buffer(synth.call("render", state, _pending_dt[key], n))
	_pending_dt[key] = 0.0

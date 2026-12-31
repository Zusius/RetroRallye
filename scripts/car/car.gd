class_name Car
extends RigidBody3D
## Falke B8 - Sim-Arcade-Fahrmodell (Group-B-Allrad, ~1100 kg).
##
## Aufbau: RigidBody3D mit 4 Raycast-Raedern. Pro Rad Feder + Daempfer
## (Kraft am Federbein), Stabilisator je Achse. Reifenkraefte am Kontaktpunkt:
## Querkraft aus Schraeglaufwinkel ueber eine Grip-Kurve (Anstieg, Peak, Abfall),
## Laengskraft aus Antrieb/Bremse, beides ueber einen Reibungskreis begrenzt,
## Grip skaliert mit Radlast. Gewichtsverlagerung entsteht dadurch von selbst.
## Oeffentliche Schnittstelle siehe docs/CONTRACTS.md (nicht umbenennen).

## Karosserie trifft einen Nicht-Boden-Koerper (Baum, Mast, Pylone ...). Raeder (Raycasts) und
## Boden-Koerper mit metadata "surface" loesen nichts aus. impact_speed = Relativgeschwindigkeit
## entlang der Kontaktnormalen (m/s) unmittelbar vor dem Kontakt. Nur wenn impact_speed >
## collision_min_impact, hoechstens einmal pro Koerper pro collision_cooldown Sekunden.
## point/normal in Weltkoordinaten.
signal collided(body: Node, point: Vector3, normal: Vector3, impact_speed: float)
## Schaden hat sich geaendert (Treffer, harte Landung, Reparatur). damage = das Dictionary unten.
signal damage_changed(damage: Dictionary)

const WHEEL_NAMES: Array[String] = ["FL", "FR", "RL", "RR"]
const MS_TO_KMH := 3.6
const Kit := preload("res://scripts/car/car_kit.gd")
const Look := preload("res://scripts/car/car_look.gd")
const Cockpit := preload("res://scripts/car/cockpit.gd")
const LightBeams := preload("res://scripts/car/light_beams.gd")

# ---------------------------------------------------------------------------
# Oeffentliche API (Contract)
# ---------------------------------------------------------------------------
## Aktuelle Geschwindigkeit in km/h (wird vom HUD gelesen).
var speed_kmh: float = 0.0
## Untergrund unter dem Auto, Schluessel aus `surfaces` (Mehrheit der Raeder, bei Gleichstand Vorderraeder).
var current_surface: String = "gravel"

# Ergaenzte oeffentliche Werte (nur lesen)
## Motordrehzahl (U/min, geglaettet).
var rpm: float = 1000.0
## Drehzahl am Begrenzer (U/min) = redline_rpm.
var max_rpm: float = 7500.0
## Aktueller Gang: -1 = Rueckwaerts, 1..n = Vorwaerts.
var gear: int = 1
## true, wenn das Auto deutlich quer steht (|Schwimmwinkel| > drift_threshold_deg bei Tempo).
var is_drifting: bool = false
## Schwimmwinkel der Karosserie in Grad (Fahrtrichtung vs. Nase), + = Auto rutscht nach rechts weg.
var slip_angle_deg: float = 0.0
## Mindestens 2 Raeder haben Bodenkontakt.
var is_grounded: bool = false
## Anzahl Raeder mit Bodenkontakt (0..4).
var wheels_on_ground: int = 0
## Ladedruck 0..1 (fuer Sound/HUD).
var boost: float = 0.0
## Schaden je Bereich 0..1 (GDD 4.4). Bleibt bei reset_to() erhalten; repair_all()/repair() setzen zurueck.
var damage := {"steering": 0.0, "engine": 0.0, "suspension": 0.0, "body": 0.0}
## true waehrend eines Zuendaussetzers (Motorschaden >= 0.5, fuer Sound/Fehlzuendungs-Effekte).
var is_misfiring: bool = false
var turn := 0.0                     ## Wetterwechsel (weather.gd): 0 = Untergrund wie am Start, 1 = ganz umgeschlagen
var turn_to := {}                   ## Untergrund vorher -> nachher
var _turned := {}                   ## gemischte Werte für _turned_step
var _turned_step := -1
var _base_surface := "gravel"       ## current_surface ohne Wetterwechsel
var engine_dead := false            ## Totalschaden (Hardcore): Motor aus, das Auto rollt nur noch

# Eingabe. Bei use_player_input = false koennen KI/Tests die input_*-Werte direkt setzen.
## Wenn false, werden die Input-Actions nicht gelesen; input_* werden von aussen gesetzt.
var use_player_input: bool = true
## Lenkung -1 (links) .. +1 (rechts), nach Glaettung.
var input_steer: float = 0.0
## Gas 0..1.
var input_throttle: float = 0.0
## Bremse / Rueckwaerts 0..1.
var input_brake: float = 0.0
## Handbremse 0..1.
var input_handbrake: float = 0.0
var brake_limit := false            ## Fußbremse an der Haftgrenze, mehr geht auf diesem Boden nicht (triggers.gd)

# ---------------------------------------------------------------------------
# Tuning
# ---------------------------------------------------------------------------
@export_group("Fahrhilfen")
## Stärkste Hilfen seit dem Start (Lenkung, Traktion): Wer sie unterwegs abschaltet, behält das H.
var assists_used := Vector2.ZERO
## Lenkhilfe: daempft Uebersteuern und zieht leicht in Fahrtrichtung (0 = aus, 1 = stark).
@export_range(0.0, 1.0, 0.05) var steering_assist: float = 0.15
## Traktionskontrolle: begrenzt Radschlupf beim Beschleunigen (0 = aus, 1 = stark).
@export_range(0.0, 1.0, 0.05) var traction_control: float = 0.3
## Gegendrehmoment der Lenkhilfe gegen ueberschiessende Gierrate (N*m pro rad/s bei assist = 1).
@export var assist_yaw_damping: float = 12000.0
## Lenkhilfe: Moment, das die Nase ab assist_slip_threshold_deg zur Fahrtrichtung zieht (N*m bei assist = 1).
@export var assist_align_torque: float = 9000.0
## Ab diesem Schwimmwinkel greift die Lenkhilfe (Grad); darunter darf das Auto frei rotieren.
@export var assist_slip_threshold_deg: float = 30.0
## Automatisches Gegenlenken der Lenkhilfe (Anteil des Schwimmwinkels bei assist = 1).
@export var assist_countersteer: float = 0.6
## Ziel-Schlupfgrenze der Traktionskontrolle (Anteil des verfuegbaren Grips).
@export var tc_grip_target: float = 0.85
## Traktionskontrolle oberhalb von tc_cut_from: nimmt Gas weg, wenn das Heck kommt
## (tc_cut_max bei Stufe 1 und tc_cut_full_deg Schwimmwinkel). Darunter unverändert.
@export var tc_cut_from: float = 0.3
@export var tc_cut_max: float = 0.85
@export var tc_cut_start_deg: float = 8.0
@export var tc_cut_full_deg: float = 26.0

@export_group("Fahrwerk")
## Federweg (m) zwischen Aufnahmepunkt und Radmitte bei voll ausgefedertem Rad.
@export var suspension_rest_length: float = 0.35
@export var wheel_radius: float = 0.33
## Federrate pro Rad (N/m).
@export var spring_stiffness: float = 50000.0
## Daempfung beim Einfedern (N*s/m).
@export var damping_compression: float = 3800.0
## Daempfung beim Ausfedern (N*s/m).
@export var damping_rebound: float = 5200.0
## Stabilisator vorne / hinten (N/m Federwegdifferenz).
@export var anti_roll_front: float = 24000.0
@export var anti_roll_rear: float = 19000.0
## Ab dieser Einfederung (m) setzt der progressive Endanschlag ein.
@export var bump_stop_start: float = 0.22
## Endanschlag: Kraft = k * (Einfederung - Start)^2 (N/m^2).
@export var bump_stop_stiffness: float = 3000000.0
## Zusaetzliche Daempfung im Endanschlag beim Einfedern (N*s/m).
@export var bump_stop_damping: float = 15000.0
## Obergrenze der Federbeinkraft pro Rad (N); verhindert Katapulte, wenn das Auto im Boden steckt.
@export var max_suspension_force: float = 90000.0
## Raycast beginnt so weit ueber dem Federbein, damit er auch bei tief eingetauchtem Auto trifft (m).
@export var ray_start_offset: float = 0.4
## Begrenzung der Radlast fuer den Grip (Vielfaches der statischen Last), z. B. bei harten Landungen.
@export var max_load_factor: float = 2.5
## Schwerpunkt relativ zum Ursprung (tief = stabiler).
@export var center_of_mass_offset: Vector3 = Vector3(0.0, -0.25, 0.05)
## Traegheitsmoment (Nick, Gier, Roll). Vector3.ZERO = automatisch aus Kollisionsform.
@export var custom_inertia: Vector3 = Vector3(1400.0, 1650.0, 450.0)
## Reifenkraefte werden um diesen Wert ueber dem Kontaktpunkt angesetzt (weniger Wanken/Nicken).
@export var tire_force_height: float = 0.0

@export_group("Reifen")
## Globaler Grip-Multiplikator auf alle Untergruende.
@export var tire_grip: float = 1.0
## Grip-Faktor Vorderachse (hoeher = mehr Biss beim Einlenken).
@export var front_grip_factor: float = 1.05
## Grip-Faktor Hinterachse (niedriger = Heck kommt eher).
@export var rear_grip_factor: float = 1.03
## Grip-Abfall nach dem Peak: Breite in Vielfachen des Peak-Schraeglaufs.
@export var tire_falloff_width: float = 3.0
## Unterhalb dieses Tempos (m/s) wird der Schraeglaufwinkel stabilisiert (kein Zittern im Stand).
@export var slip_min_speed: float = 3.0
## Laengsgrip bei durchdrehenden / blockierten Raedern (Gleitreibung).
@export var sliding_grip_factor: float = 0.9
## Restquergrip wenn Laengskraft den Reibungskreis voll nutzt.
@export var min_lateral_share: float = 0.45
## Quergrip-Faktor bei durchdrehenden Raedern.
@export var wheelspin_lateral_factor: float = 0.9
## Power-Slide (Untergrund-Wert power_slide) wirkt ab start, voll ab full und laesst
## ab end wieder nach, damit das Auto sich nicht dreht (Schwimmwinkel in Grad).
@export var power_slide_start_deg: float = 8.0
@export var power_slide_full_deg: float = 18.0
@export var power_slide_end_deg: float = 32.0
## Beruhigt den Driftwinkel im Power-Slide (N*m pro rad/s Winkelaenderung); haelt ihn nicht fest.
@export var power_slide_damping: float = 3000.0
## Ab dieser Gasstellung wirkt der Power-Slide voll.
@export_range(0.1, 1.0) var power_slide_full_throttle: float = 0.55
## Voller Gegenlenk-Ausschlag im Power-Slide = Schwimmwinkel + dieser Wert (Grad);
## kleiner = zu viel Gegenlenken reisst den Drift nicht mehr ab.
@export var power_slide_countersteer_deg: float = -4.0
## Quer mit Gas: Der Antrieb zieht das Auto zur Nase hin um die Kurve (m/s² bei Grip 1).
## slide_push beschleunigt entlang der Nase, slide_turn dreht nur die Flugrichtung mit.
@export var slide_push: float = 0.7
@export var slide_turn: float = 7.5
## Quer stehende Räder bringen weniger Antrieb auf die Straße: Anteil, der bei langsamer Fahrt
## (unter slide_slow_kmh) und bei schneller (über slide_fast_kmh) fehlt. slide_push und der Schub
## danach wachsen im selben Bereich an, sonst schießt das Auto aus engen Kehren.
@export_range(0.0, 0.8) var slide_loss_slow: float = 0.65
@export_range(0.0, 0.8) var slide_loss_fast: float = 0.15
@export var slide_slow_kmh: float = 45.0
@export var slide_fast_kmh: float = 100.0
## Schub am Kurvenausgang: Quer mit Gas hält den Turbo unter Druck. Danach gibt es so viel mehr
## Drehmoment, je Sekunde Drift drift_kick_gain Sekunden lang, höchstens drift_kick_max.
@export var drift_kick_torque: float = 0.13
@export var drift_kick_gain: float = 0.7
@export var drift_kick_max: float = 1.8
## Lastempfindlichkeit: 0 = Grip proportional zur Last, hoeher = mehr Last bringt weniger Zusatzgrip.
@export_range(0.0, 0.5) var load_sensitivity: float = 0.08
## Nasse Reifen nach dem Durchfahren von Wasser: so viel Grip fehlt (Anteil) ...
@export_range(0.0, 0.6) var wet_tire_loss: float = 0.2
## ... und ueber so viele Meter trocknen sie wieder. Im Regen steckt das schon im Untergrund.
@export var wet_tire_dry_length: float = 45.0
## Wechselt der Untergrund auf der Fahrbahn, gleicht sich der Grip jedes Rads
## ueber diese Strecke an (m). Neben der Strecke gilt er sofort.
@export var surface_blend_length: float = 12.0
## Untergruende: grip (Reibwert), peak_slip (Grad, vorne), peak_slip_rear (Grad, hinten;
## kleiner = Heck kommt frueher), tail (Grip weit nach dem Peak, hoeher = Drift haltbarer),
## rolling (Rollwiderstand), drag (geschwindigkeitsabh. Zusatzbremsung, Matsch),
## power_slide (so viel Quergrip verliert das Heck im Drift bei Vollgas),
## brake (Anteil des Grips für die Fußbremse, sonst brake_grip_limit).
@export var surfaces: Dictionary = {
	"gravel": {"grip": 1.33, "peak_slip": 6.5, "peak_slip_rear": 6.0, "tail": 0.88, "rolling": 0.015, "drag": 0.0, "power_slide": 0.32},
	"mud": {"grip": 1.02, "peak_slip": 8.5, "peak_slip_rear": 8.0, "tail": 0.9, "rolling": 0.04, "drag": 0.003},
	"snow": {"grip": 1.04, "brake": 0.95, "peak_slip": 6.5, "peak_slip_rear": 5.0, "tail": 0.88, "tail_rear": 0.78, "rolling": 0.02, "drag": 0.0},
	"asphalt": {"grip": 1.5, "peak_slip": 6.0, "peak_slip_rear": 5.5, "tail": 0.86, "rolling": 0.012, "drag": 0.0, "power_slide": 0.32},
	"asphalt_wet": {"grip": 1.1, "peak_slip": 6.0, "peak_slip_rear": 5.5, "tail": 0.86, "rolling": 0.014, "drag": 0.0, "power_slide": 0.32},
	"gravel_wet": {"grip": 1.12, "peak_slip": 7.0, "peak_slip_rear": 6.5, "tail": 0.88, "rolling": 0.02, "drag": 0.001, "power_slide": 0.32},
	"snow_storm": {"grip": 0.96, "brake": 0.95, "peak_slip": 6.5, "peak_slip_rear": 5.0, "tail": 0.88, "tail_rear": 0.78, "rolling": 0.025, "drag": 0.001},
	"snow_deep": {"grip": 0.75, "brake": 0.95, "peak_slip": 7.0, "peak_slip_rear": 5.5, "tail": 0.9, "tail_rear": 0.8, "rolling": 0.05, "drag": 0.004},
	"gravel_snow": {"grip": 1.08, "peak_slip": 7.0, "peak_slip_rear": 6.5, "tail": 0.88, "rolling": 0.02, "drag": 0.001, "power_slide": 0.32},
	"mud_snow": {"grip": 0.9, "peak_slip": 8.5, "peak_slip_rear": 8.0, "tail": 0.9, "rolling": 0.045, "drag": 0.004},
	"mud_wet": {"grip": 0.88, "peak_slip": 8.5, "peak_slip_rear": 8.0, "tail": 0.9, "rolling": 0.045, "drag": 0.004},
	# Küste. Nasser Sand ist fester als trockener, nasse Bohlen sind glatt.
	"sand": {"grip": 1.06, "peak_slip": 8.0, "peak_slip_rear": 7.5, "tail": 0.92, "rolling": 0.035, "drag": 0.003, "power_slide": 0.30},
	"sand_wet": {"grip": 1.10, "peak_slip": 7.5, "peak_slip_rear": 7.0, "tail": 0.9, "rolling": 0.03, "drag": 0.002, "power_slide": 0.32},
	"cobble": {"grip": 1.34, "peak_slip": 6.0, "peak_slip_rear": 5.5, "tail": 0.86, "rolling": 0.014, "drag": 0.0, "power_slide": 0.32},
	"cobble_wet": {"grip": 1.06, "peak_slip": 6.5, "peak_slip_rear": 6.0, "tail": 0.88, "rolling": 0.016, "drag": 0.0, "power_slide": 0.32},
	"planks": {"grip": 1.20, "peak_slip": 6.0, "peak_slip_rear": 5.5, "tail": 0.85, "rolling": 0.016, "drag": 0.0, "power_slide": 0.30},
	"planks_wet": {"grip": 0.97, "peak_slip": 6.5, "peak_slip_rear": 6.0, "tail": 0.88, "rolling": 0.018, "drag": 0.0, "power_slide": 0.30},
	# Norden. Blankes Eis ist nur mit Spikes gut zu fahren, dann fast wie Schnee. Lava-Asche rollt wie feiner Schotter.
	"ice": {"grip": 0.80, "brake": 0.95, "peak_slip": 6.0, "peak_slip_rear": 5.0, "tail": 0.90, "tail_rear": 0.82, "rolling": 0.010, "drag": 0.0},
	"ash": {"grip": 1.22, "peak_slip": 7.0, "peak_slip_rear": 6.5, "tail": 0.90, "rolling": 0.022, "drag": 0.001, "power_slide": 0.32},
	# Wüste. Piste ist festgefahrener Sand, Salz glatt und schnell; im Tiefsand gräbt sich das Auto ein.
	"piste": {"grip": 1.24, "peak_slip": 7.0, "peak_slip_rear": 6.5, "tail": 0.89, "rolling": 0.018, "drag": 0.0005, "power_slide": 0.32},
	"fels": {"grip": 1.36, "peak_slip": 6.0, "peak_slip_rear": 5.5, "tail": 0.87, "rolling": 0.016, "drag": 0.0, "power_slide": 0.32},
	"salz": {"grip": 1.20, "peak_slip": 6.5, "peak_slip_rear": 6.0, "tail": 0.88, "rolling": 0.011, "drag": 0.0, "power_slide": 0.32},
	"tiefsand": {"grip": 0.96, "peak_slip": 9.0, "peak_slip_rear": 8.5, "tail": 0.93, "rolling": 0.05, "drag": 0.0045, "power_slide": 0.28},
}

@export_group("Lenkung")
## Maximaler Radeinschlag bei niedrigem Tempo (Grad).
@export var max_steer_low_deg: float = 40.0
## Maximaler Radeinschlag bei hohem Tempo (Grad).
@export var max_steer_high_deg: float = 9.5
## Tempo, ab dem max_steer_high gilt (km/h).
@export var steer_high_speed_kmh: float = 135.0
## Beim Gegenlenken darf der Einschlag bis Schwimmwinkel + Rand gehen (Grad).
@export var countersteer_margin_deg: float = 6.0
## Drift-Auto: Bei langsamer Fahrt schlagen die Vorderräder höchstens so viele Grad weiter ein, als die engste mögliche Kurve
## braucht. Sonst rutschen sie bei vollem Stick nur noch, und mehr Lenken lenkt weniger. 0 = aus.
@export var steer_slip_limit_deg: float = 0.0
## Drift-Auto: so viel mehr Grip haben die Hinterräder bei langsamer Fahrt (Anteil), damit das Heck nicht von allein kommt.
@export var slow_rear_grip: float = 0.0
## So viel davon nimmt Gas wieder weg (Anteil bei Vollgas): Wer quer will, gibt Gas.
@export_range(0.0, 1.0) var slow_grip_throttle: float = 0.8
## Drift-Auto: Bei langsamer Fahrt ist der Driftwinkel so viel stärker gedämpft (Vielfaches von power_slide_damping).
@export var slow_slide_damping: float = 0.0
## Bis zu diesem Tempo gelten beide ganz, ab dem zweiten nicht mehr (km/h).
@export var slow_kmh := Vector2(55.0, 85.0)
## Tastatur: Einlenk-Geschwindigkeit (Eingabe pro Sekunde).
@export var key_steer_speed: float = 3.0
## Tastatur: Rueckstell-Geschwindigkeit.
@export var key_steer_return: float = 5.0
## Tastatur: Einlenk-Geschwindigkeit bei hohem Tempo (Faktor).
@export var key_steer_high_speed_factor: float = 0.5
## Gamepad: Glaettung (1/s, hoeher = direkter).
@export var pad_steer_smoothing: float = 60.0
## Gamepad: Kennlinie (1 = linear, >1 = feiner um die Mitte).
@export var pad_steer_exponent: float = 1.15
## Tastatur: Pedal-Anlaufgeschwindigkeit (pro Sekunde).
@export var key_pedal_speed: float = 6.0

@export_group("Motor")
## Spitzendrehmoment (N*m).
@export var max_torque: float = 500.0
@export var idle_rpm: float = 1000.0
## Drehzahl beim Anfahren (Kupplung schleift).
@export var launch_rpm: float = 4500.0
@export var redline_rpm: float = 7500.0
## Drehmomentkurve: Punkte (U/min, Anteil am Spitzenmoment), linear interpoliert.
@export var torque_curve: PackedVector2Array = PackedVector2Array([
	Vector2(1000, 0.5), Vector2(3000, 0.7), Vector2(4500, 0.95),
	Vector2(5500, 1.0), Vector2(6500, 1.0), Vector2(7500, 0.82)])
## Anteil des Drehmoments, der vom Turbo kommt.
@export_range(0.0, 1.0) var turbo_share: float = 0.4
## Turbo setzt zwischen diesen Drehzahlen ein.
@export var turbo_start_rpm: float = 2800.0
@export var turbo_full_rpm: float = 4300.0
## Turbo-Aufbau/-Abbau pro Sekunde.
@export var turbo_spool_rate: float = 2.2
@export var turbo_dump_rate: float = 6.0
## Motorbremse (N*m bei Nenndrehzahl).
@export var engine_brake_torque: float = 70.0

@export_group("Antrieb")
## Gangübersetzungen (1..n).
@export var gear_ratios: PackedFloat32Array = PackedFloat32Array([3.0, 2.42, 1.96, 1.58, 1.28])
@export var reverse_ratio: float = 3.2
## Hoechstgeschwindigkeit rueckwaerts (km/h).
@export var reverse_max_kmh: float = 30.0
@export var final_drive: float = 4.0
@export var drivetrain_efficiency: float = 0.9
## Anteil der Antriebskraft auf der Vorderachse (0.35 = 35/65, leicht hecklastig).
@export_range(0.0, 1.0) var front_drive_share: float = 0.35
@export var shift_up_rpm: float = 7100.0
@export var shift_down_rpm: float = 3800.0
## Zugkraftunterbrechung beim Hochschalten (s).
@export var shift_time: float = 0.15

@export_group("Bremsen")
## Gesamtbremskraft (N).
@export var max_brake_force: float = 10500.0
## Anteil vorne.
@export_range(0.0, 1.0) var brake_bias_front: float = 0.6
## Pedalkennlinie: Bremswirkung = Eingabe^Exponent (feiner dosierbar am Trigger).
@export var brake_pedal_exponent: float = 1.7
## ABS-artige Begrenzung der Fussbremse auf diesen Anteil des Laengsgrips pro Rad (1 = aus).
@export_range(0.5, 1.0) var brake_grip_limit: float = 0.82
## Kurven-ABS: Bei vollem Lenkeinschlag nutzen Fuss- und Motorbremse zusammen nur
## diesen Anteil, der Rest bleibt den Raedern zum Lenken.
@export_range(0.2, 1.0) var brake_grip_limit_steering: float = 0.4
## Handbremskraft hinten gesamt (N); blockiert die Hinterraeder normalerweise.
@export var handbrake_force: float = 6500.0
## Haltekraft im Stand ohne Gas (verhindert Wegrollen/Kriechen), Anteil der Radlast pro m/s.
@export var standstill_hold: float = 0.6
## Quergrip hinten bei voll gezogener Handbremse (Faktor).
@export var handbrake_lateral_factor: float = 0.85

@export_group("Aerodynamik")
## Luftwiderstand F = c * v^2.
@export var drag_coefficient: float = 0.5
## Abtrieb F = c * v^2 (grosser Heckfluegel).
@export var downforce_coefficient: float = 1.0

@export_group("Stabilitaet bei Tempo")
## Ab diesem Tempo (km/h) beginnt die Hochgeschwindigkeits-Stabilisierung ...
@export var hs_stability_start_kmh: float = 90.0
## ... und wirkt ab hier voll (km/h).
@export var hs_stability_full_kmh: float = 150.0
## Gierdaempfung gegen ueberschiessende Gierrate bei Tempo (N*m pro rad/s); unabhaengig von der Lenkhilfe.
@export var hs_yaw_damping: float = 9000.0
## Zusaetzlicher Hinterachs-Grip bei Tempo (Anteil, ab hs_rear_grip_start_kmh bis +50 km/h eingeblendet).
@export var hs_rear_grip_bonus: float = 0.06
@export var hs_rear_grip_start_kmh: float = 110.0

@export_group("Schaden")
## Schadensmodell an/aus.
@export var damage_enabled := true
## Multiplikator auf alle Schadenszuwaechse.
@export var damage_scale := 1.0
## Unterhalb dieser Aufprallgeschwindigkeit (m/s) kein Schaden.
@export var damage_min_impact: float = 3.0
## Schaden = ((v - min) / damage_impact_range) ^ damage_exponent je Treffer (60 km/h frontal ~ 0.46).
@export var damage_impact_range: float = 25.0
@export var damage_exponent: float = 1.3
## Karosserie schlaegt auf den Boden (Ueberschlag): Schaden erst ab dieser Geschwindigkeit (m/s).
@export var ground_damage_min_impact: float = 6.0
## Harte Landung: Einfedergeschwindigkeit im Endanschlag (m/s), ab der die Federung leidet.
@export var landing_damage_speed: float = 5.0
## Harte Landung: Einfedergeschwindigkeit fuer vollen Schaden ueber dem Schwellwert (m/s).
@export var landing_damage_range: float = 10.0
## Lenkung: Schiefstand bei Schaden 1.0 (Grad, im Stand; bei Tempo anteilig wie der Lenkeinschlag)
## und Verlust an maximalem Einschlag.
@export var steering_pull_max_deg: float = 5.0
@export var steering_lock_loss: float = 0.15
## Motor: Leistungsverlust bei 1.0, Aussetzer ab engine_misfire_start.
@export var engine_power_loss: float = 0.35
@export var engine_misfire_start: float = 0.5
## So viel empfindlicher ist der Motor bei Treffern (getunte Motoren, siehe car_kit.gd).
@export var engine_fragility: float = 1.0
## Klang: über 1 dreht der Motor hörbar heller (kleiner Motor), ändert nichts am Fahren.
@export var engine_tone: float = 1.0
## Federung: Daempfungsverlust bei 1.0, Absacken der betroffenen Ecke (m), Unruhe (N).
@export var suspension_damping_loss: float = 0.4
@export var suspension_sag_max: float = 0.12
@export var suspension_noise_force: float = 700.0
## Federung: Grip-Verlust bei 1.0 (unruhige Radlast).
@export var suspension_grip_loss: float = 0.1

@export_group("Kollision")
## Reibung der Karosserie an Hindernissen (Baeume, Masten, Leitplanken). Boden bleibt reibungsfrei.
@export var obstacle_friction: float = 0.25
## Mindest-Aufprallgeschwindigkeit (m/s) fuer das Signal collided.
@export var collision_min_impact: float = 1.0
## Mindestabstand (s) zwischen zwei Signalen fuer denselben Koerper.
@export var collision_cooldown: float = 0.2
## Baum, Mast, Schild: Wer dagegen steht und Gas gibt, rutscht mit diesem Tempo (m/s) daran vorbei ...
@export var pole_slip_speed: float = 1.6
## ... solange er langsamer ist als das (km/h).
@export var pole_slip_max_kmh: float = 25.0
## So lange (s) nach einem Treffer gibt es an derselben Stelle keinen neuen Schaden,
## außer man rammt sie mit mehr als pole_rehit_speed (m/s).
@export var pole_rehit_time: float = 4.0
@export var pole_rehit_speed: float = 8.0
## Feste Hindernisse (Wand, Leitplanke, Baum): maximale Abprallgeschwindigkeit weg vom Hindernis (m/s) ...
@export var obstacle_max_separation: float = 0.5
## ... bzw. dieser Anteil der Aufprallgeschwindigkeit entlang der Normalen, falls groesser (Restitution) ...
@export var obstacle_restitution: float = 0.1
## ... aber nie mehr als das (m/s), auch bei harten Treffern auf Kanten.
@export var obstacle_max_separation_cap: float = 1.5
## Maximale Aenderung der Gierrate pro Physik-Tick durch Hindernis-Kontakt (rad/s); verhindert Gier-Kicks.
@export var obstacle_max_yaw_kick: float = 0.15
## Kontakt darf die Nase nur bis parallel zum Hindernis drehen, nicht davon weg (Grad Toleranz).
## Sonst summieren sich die Tick-Kicks am Planken-Kontakt zum Wegdrehen auf.
@export var obstacle_align_margin_deg: float = 2.0
## Maximale Aenderung der Nick-/Rollrate pro Tick durch Hindernis-Kontakt (rad/s).
@export var obstacle_max_tilt_kick: float = 0.5
## Dasselbe bei seitlichen Treffern (Baum, Heuballen, Planke): kaum Kippen, das Auto bleibt auf den Raedern.
@export var obstacle_side_tilt_kick: float = 0.06
## Schaden an weichen Hindernissen (Metadatum "soft", Heuballen) als Anteil.
@export_range(0.0, 1.0) var soft_damage_factor: float = 0.3
## Schaden bei Treffern an der Fahrzeugseite als Anteil (frontal bleibt voll).
@export_range(0.0, 1.0) var side_damage_factor: float = 0.55
## Rueckwaerts: so lange muss die Bremse im Stand gehalten werden (s).
@export var reverse_delay: float = 0.3
## Rueckwaerts nur unterhalb dieses Gesamttempos (km/h).
@export var reverse_engage_kmh: float = 2.0

@export_group("Diverses")
## Arcade-Hilfe in der Luft: daempft Nick- und Rollrate (1/s), damit das Auto nach Kuppen
## nicht auf die Nase faellt. Gieren bleibt frei.
@export var air_stabilization: float = 1.5
## Ab diesem Schwimmwinkel gilt das Auto als driftend (Grad).
@export var drift_threshold_deg: float = 12.0
## Mindesttempo fuer is_drifting (km/h).
@export var drift_min_speed_kmh: float = 20.0


class Wheel:
	var name: String
	var index: int
	var front: bool
	var left: bool
	var mount: Vector3          # lokale Position des Federbein-Aufnahmepunkts
	var steer_node: Node3D      # bewegt sich in Y (Einfedern), dreht um Y (Lenken)
	var spin_node: Node3D       # dreht um X (Rollen)
	var grounded: bool = false
	var compression: float = 0.0
	var spring_force: float = 0.0
	var load: float = 0.0
	var contact: Vector3 = Vector3.ZERO
	var normal: Vector3 = Vector3.UP
	var surface: String = "gravel"
	var params: Dictionary = {}       # Reifenwerte des Untergrunds, im Uebergang gemischt
	var blend_from: Dictionary = {}   # Werte beim Verlassen des alten Untergrunds, leer = kein Uebergang
	var blend: float = 0.0
	var on_road: bool = false
	var in_water: bool = false
	var wet: float = 0.0        # 1 = eben durchs Wasser, 0 = trocken
	var spin_angle: float = 0.0
	var spinning: bool = false
	var fresh: bool = true      # erster Bodenkontakt nach Spawn/Teleport: keine Einfedergeschwindigkeit
	var long_speed: float = 0.0


var _wheels: Array[Wheel] = []
var _static_load: float = 2700.0
var _wheelbase: float = 2.55
var _pole_time := -10.0            # letzter Kontakt mit Baum, Mast oder Schild
var _pole_front := false            # Baum steht vor bzw. hinter der Stoßstange, nicht an der Flanke
var _pole_side := 0.0              # wohin das Auto daran vorbeirutscht (+1 = nach rechts)
var _hit_pos := Vector3.INF        # Stelle und Zeit des letzten Treffers mit Schaden
var _hit_time := -100.0
## Restzeit des Schubs nach einem Drift (s) und der Aufbau dafür.
var drift_kick := 0.0
var _drift_charge := 0.0
var _obstacle_time: float = -10.0   # letzter Kontakt mit einem festen Hindernis
var _track: Node = null            # fuer water_at()
var _slide_power: float = 0.0      # 0..1, Power-Slide im letzten Tick
var _prev_beta: float = 0.0        # Schwimmwinkel im letzten Tick (rad)
var _steer_angle: float = 0.0      # Radeinschlag (rad), + = rechts
var _reversing: bool = false
var _reverse_timer: float = 0.0
var _shift_timer: float = 0.0
var _keyboard_mode: bool = true
var _prev_lin_vel := Vector3.ZERO
var _prev_ang_vel := Vector3.ZERO
## Giermoment der eigenen Kraefte (Reifen, Hilfen) im laufenden Tick -> Kontaktanteil der Gieraenderung
var _ext_yaw_torque := 0.0
var _contacts_prev := {}          # instance_id -> true (Kontakte im letzten Tick)
var _last_emit := {}              # instance_id -> Zeit des letzten Signals
var _phys_time := 0.0
var _pending_collisions: Array = []
var _pending_ground_hits: Array = []
## Nach Spawn/Teleport: so lange keine Lande-/Aufschlagschaeden und keine collided-Signale (s).
const RESET_GRACE_TIME := 0.3
var _reset_grace: float = RESET_GRACE_TIME
# Schaden intern
var _corner_damage: Array[float] = [0.0, 0.0, 0.0, 0.0]   # FL, FR, RL, RR (Federung je Ecke)
var _steer_pull_dir: float = 0.0                          # -1 zieht links, +1 rechts
var _misfire_timer: float = 0.0
var _landing_cooldown: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _body_parts := {}             # Name -> {"node": MeshInstance3D, "xform": Transform3D}
var _dents := {}                  # Name -> {"off": Vector3, "rot": Vector3}
var _lamps_out: Array[String] = []
var _lamp_off_mat: StandardMaterial3D
var _crack_node: MeshInstance3D
var _smoke: CPUParticles3D
var _smoke_level: int = 0
## Karriere: Auto, Tuning, Reifen und Lack; leer = Falke im Serienzustand. Setzen mit set_kit().
var kit := {}
var _model := "falke"
var _cockpit: Node3D             ## Innenraum, nur solange man vom Fahrersitz aus fährt
var _stock := {}                  # Serienwerte aller Felder, die ein Kit ändern kann
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = center_of_mass_offset
	for p: String in Kit.TOUCHED:
		var v: Variant = get(p)
		_stock[p] = v.duplicate(true) if v is Dictionary else v
	if custom_inertia != Vector3.ZERO:
		inertia = custom_inertia
	can_sleep = false
	max_rpm = redline_rpm
	rpm = idle_rpm
	_static_load = mass * 9.8 / 4.0
	_setup_wheels()
	_setup_damage_visuals()
	_reset_grace = RESET_GRACE_TIME


## Auto der Karriere umbauen, {} = Falke im Serienzustand. Der Schaden bleibt, wie er ist;
## bei einem anderen Modell danach set_damage_state() aufrufen.
func set_kit(k: Dictionary) -> void:
	set_cockpit(false)   # die Kamera schaltet ihn im nächsten Tick neu ein
	kit = k
	var model: String = k.get("car", "falke")
	if model != _model:
		_set_model(model)
	var v := Kit.values(_stock, k)
	for p: String in v:
		set(p, v[p])
	_turned_step = -1
	inertia = custom_inertia
	center_of_mass = center_of_mass_offset
	max_rpm = redline_rpm
	_static_load = mass * 9.8 / 4.0
	_repaint()


func _set_model(model: String) -> void:
	_model = model
	var lit := _lights != null
	if lit:
		set_lights(false)
	var old := get_node("Visual")
	old.name = "OldVisual"
	old.queue_free()
	remove_child(old)
	var visual := (load(Kit.CARS[model].scene) as PackedScene).instantiate()
	visual.name = "Visual"
	add_child(visual)
	# Stoßkörper im selben Verhältnis größer oder kleiner wie die Karosserie
	var shape_of: Dictionary = Kit.CARS[model].shape
	var hull := (load("res://scenes/car/car.tscn") as PackedScene).instantiate()
	var pts := ((hull.get_node("ChassisShape") as CollisionShape3D).shape as ConvexPolygonShape3D).points
	hull.free()
	for i in pts.size():
		pts[i] = pts[i] * shape_of.hull + shape_of.get("lift", Vector3.ZERO)
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	($ChassisShape as CollisionShape3D).shape = shape
	var cabin := BoxShape3D.new()
	cabin.size = shape_of.cabin[0]
	($CabinShape as CollisionShape3D).shape = cabin
	($CabinShape as Node3D).position = shape_of.cabin[1]
	_wheels.clear()
	_setup_wheels()
	_body_parts.clear()
	_dents.clear()
	_lamps_out.clear()
	_smoke_level = 0
	_setup_damage_visuals()
	_update_damage_visuals()
	if lit:
		set_lights(true, _light_strength)


## So viel höher als beim Falken sitzen Kameras und Licht
func eye_lift() -> float:
	return float(Kit.CARS[_model].shape.get("eye", 0.0))


## Radeinschlag (rad), + = rechts
func steer_angle() -> float:
	return _steer_angle


## Auge des Fahrers, Blickwinkel und Farben, leer = man sitzt nicht im Innenraum
func cockpit_room() -> Dictionary:
	return _cockpit.room if in_cockpit() else {}


func in_cockpit() -> bool:
	return is_instance_valid(_cockpit)


## Innenraum ein- und aushängen. Dach, Scheiben, Spiegel und Türleisten wechseln dazu auf eine Ebene, die die Kamera auf dem
## Fahrersitz auslässt (chase_camera.gd); für alle anderen Kameras sieht das Auto aus wie immer.
func set_cockpit(on: bool) -> void:
	on = on and Cockpit.has_room(_model)
	if on == in_cockpit():
		return
	var body := get_node("Visual/Body")
	for n in body.get_children():
		var mi := n as MeshInstance3D
		if mi == null or mi.name == "HullOpen":
			continue
		var c := mi.position + mi.get_aabb().get_center()
		if mi.name == "Hull" or ((c.y > 0.2 or absf(c.x) > 0.7) and c.z > -0.9 and c.z < 1.45):
			mi.layers = Cockpit.OUTSIDE if on else 1
			if mi.name != "Hull":   # der Innenraum wirft den Schatten selbst, so fällt Licht durch die Scheiben
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if not on:
		_cockpit.queue_free()
		_cockpit = null
		if body.has_node("HullOpen"):
			body.get_node("HullOpen").free()
		return
	body.add_child(_open_hull(body.get_node("Hull")))
	_cockpit = Cockpit.new()
	add_child(_cockpit)
	_cockpit.setup(self, _model, kit.get("look", {}))


## Karosserie ohne Seitenwände und das Blech unter dem Dachaufbau, das sonst quer durch den Innenraum liefe
func _open_hull(hull: MeshInstance3D) -> MeshInstance3D:
	var arr := hull.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	for t in range(0, v.size(), 3):
		var z := (v[t].z + v[t + 1].z + v[t + 2].z) / 3.0
		if n[t].y > 0.5 and z > -0.86 and z < 1.45:
			continue
		if absf(n[t].x) > 0.5 and maxf(v[t].z, maxf(v[t + 1].z, v[t + 2].z)) > -0.6:   # Seitenwände: innen sind die Türverkleidungen
			continue
		for i in 3:
			vs.append(v[t + i])
			ns.append(n[t + i])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = vs
	out[Mesh.ARRAY_NORMAL] = ns
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	var mi := MeshInstance3D.new()
	mi.name = "HullOpen"
	mi.mesh = m
	mi.material_override = hull.get_active_material(0)
	mi.layers = Cockpit.LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _repaint() -> void:
	if not kit.is_empty():
		Look.apply(get_node("Visual"), _model, kit.get("look", {}))
		_sync_extras()
		for l in _lamps_out:
			_break_lamp(l)
	elif _body_parts.has("Hull") and (_body_parts["Hull"]["node"] as MeshInstance3D).material_override != null:
		_set_model(_model)   # frisches Modell: Lack und ausgeblendete Teile sind wieder wie gebaut
	_update_lights()   # die Strahlen kommen aus den Lampen, die jetzt am Auto sind


func _setup_wheels() -> void:
	for n in WHEEL_NAMES:
		var node := get_node("Visual/Wheels/" + n) as Node3D
		var w := Wheel.new()
		w.name = n
		w.index = _wheels.size()
		w.front = n.begins_with("F")
		w.left = n.ends_with("L")
		w.mount = node.position
		w.steer_node = node.get_node("Steer") as Node3D
		w.spin_node = node.get_node("Steer/Spin") as Node3D
		_wheels.append(w)
	_wheelbase = absf(_wheels[0].mount.z - _wheels[2].mount.z)


func _input(event: InputEvent) -> void:
	# Eingabegeraet erkennen: Tastatur -> Lenkung mit Rate-Limit, Gamepad -> direkt.
	if event is InputEventKey:
		_keyboard_mode = true
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) > 0.25:
			_keyboard_mode = false
	elif event is InputEventJoypadButton:
		_keyboard_mode = false


## Zuletzt mit der Tastatur gesteuert?
func is_on_keyboard() -> bool:
	return _keyboard_mode


func _physics_process(delta: float) -> void:
	_reset_grace = maxf(_reset_grace - delta, 0.0)
	_emit_pending_collisions()
	_ext_yaw_torque = 0.0
	if use_player_input:
		_read_player_input(delta)
	max_rpm = redline_rpm

	var b := global_transform.basis
	var up := b.y
	var fwd_body := -b.z
	var com_global := global_position + b * center_of_mass
	var vel := linear_velocity
	var local_v := b.inverse() * vel
	var fwd_speed := -local_v.z
	var planar_speed := Vector2(local_v.x, local_v.z).length()
	speed_kmh = vel.length() * MS_TO_KMH

	# Schwimmwinkel
	var beta := 0.0
	if planar_speed > 1.0:
		beta = atan2(local_v.x, fwd_speed)
	slip_angle_deg = rad_to_deg(beta)
	is_drifting = absf(slip_angle_deg) > drift_threshold_deg and speed_kmh > drift_min_speed_kmh \
			and absf(slip_angle_deg) < 150.0
	_update_drift_kick(delta)

	# --- Lenkung -----------------------------------------------------------
	var speed_t := clampf(absf(fwd_speed) * MS_TO_KMH / steer_high_speed_kmh, 0.0, 1.0)
	var max_angle := lerpf(max_steer_low_deg, max_steer_high_deg, speed_t)
	var beta_fwd_deg := 0.0
	if fwd_speed > 2.0:
		beta_fwd_deg = clampf(slip_angle_deg, -90.0, 90.0)
		# Gegenlenken (in Richtung des Rutschens) darf ueber das Tempo-Limit hinaus.
		if input_steer != 0.0 and signf(input_steer) == signf(beta_fwd_deg):
			max_angle = maxf(max_angle, minf(absf(beta_fwd_deg) + lerpf(countersteer_margin_deg, power_slide_countersteer_deg, _slide_power), max_steer_low_deg))
	max_angle = _limit_front_slip(max_angle, fwd_speed)
	max_angle *= 1.0 - steering_lock_loss * float(damage["steering"])
	var steer_deg := input_steer * max_angle
	var driver_steer_rad := deg_to_rad(steer_deg)
	if fwd_speed > 3.0:
		var cs_weight := smoothstep(assist_slip_threshold_deg * 0.5, assist_slip_threshold_deg, absf(beta_fwd_deg))
		steer_deg += steering_assist * (1.0 - input_handbrake) * assist_countersteer * cs_weight * beta_fwd_deg
	# Lenkungsschaden: Auto zieht zur getroffenen Seite (schiefes Rad)
	var pull := _steer_pull_dir if _steer_pull_dir != 0.0 else 1.0
	# (skaliert wie der tempoabhaengige Einschlag: bei Tempo wirkt dasselbe Offset sonst viel zu stark)
	var pull_scale := lerpf(max_steer_low_deg, max_steer_high_deg, speed_t) / max_steer_low_deg
	steer_deg += steering_pull_max_deg * float(damage["steering"]) * pull * pull_scale
	steer_deg = clampf(steer_deg, -max_steer_low_deg, max_steer_low_deg)
	_steer_angle = deg_to_rad(steer_deg)

	# --- Rueckwaerts-Logik -------------------------------------------------
	# Rueckwaerts nur aus dem (fast) Stand: Gesamttempo < reverse_engage_kmh, Bremse dort
	# reverse_delay lang gehalten, kein Gas, keine Handbremse. Vorher bremst die Bremse nur.
	# (Frueher reichte eine kleine Vorwaertskomponente -> im Drift quer zog die Bremse rueckwaerts.)
	if not _reversing:
		if vel.length() * MS_TO_KMH < reverse_engage_kmh and input_brake > 0.2 \
				and input_throttle < 0.1 and input_handbrake < 0.1:
			_reverse_timer += delta
			if _reverse_timer >= reverse_delay:
				_reversing = true
		else:
			_reverse_timer = 0.0
	elif input_throttle > 0.1 or input_handbrake > 0.5 or fwd_speed > 1.5:
		_reversing = false
		_reverse_timer = 0.0
	var drive_input := input_throttle
	var brake_input := pow(clampf(input_brake, 0.0, 1.0), brake_pedal_exponent)
	if _reversing:
		drive_input = input_brake
		brake_input = pow(clampf(input_throttle, 0.0, 1.0), brake_pedal_exponent)

	# --- Motor + Getriebe --------------------------------------------------
	var drive_force := _update_drivetrain(delta, fwd_speed, drive_input)

	if not is_instance_valid(_track):
		_track = get_tree().get_first_node_in_group("track")
		if _track != null and not _track.has_method("water_at"):
			_track = null

	# --- Raeder: Raycasts --------------------------------------------------
	var space := get_world_3d().direct_space_state
	var ray_len := suspension_rest_length + wheel_radius
	var counts := {}
	wheels_on_ground = 0
	for i in 4:
		_landing_cooldown[i] = maxf(_landing_cooldown[i] - delta, 0.0)
	for w in _wheels:
		var from := global_transform * w.mount
		var origin := from + up * ray_start_offset
		var q := PhysicsRayQueryParameters3D.create(origin, from - up * ray_len, 1, [get_rid()])
		var hit := space.intersect_ray(q)
		var prev := w.compression
		if hit.is_empty():
			w.grounded = false
			w.fresh = false     # Rad haengt frei: Federweg 0 ist ab jetzt der korrekte Vortick-Wert
			w.compression = 0.0
			w.spring_force = 0.0
			continue
		w.grounded = true
		wheels_on_ground += 1
		w.contact = hit.position
		w.normal = hit.normal
		var dist := origin.distance_to(hit.position) - ray_start_offset
		w.compression = clampf(ray_len - dist, 0.0, ray_len + ray_start_offset)
		var comp_vel := (w.compression - prev) / delta
		if w.fresh:
			# Erster Kontakt nach Teleport: Vortick-Wert gehoert zur alten Position
			comp_vel = 0.0
			w.fresh = false
		var susp_dmg := float(damage["suspension"])
		var damping := (damping_compression if comp_vel > 0.0 else damping_rebound) * (1.0 - suspension_damping_loss * susp_dmg)
		# Beschaedigte Ecke sackt ab (kuerzere Feder) und arbeitet unruhig
		var sag := suspension_sag_max * _corner_sag_weight(w.index) * susp_dmg
		var f_susp := spring_stiffness * (minf(w.compression, ray_len) - sag) + damping * comp_vel
		if susp_dmg > 0.0:
			f_susp += _rng.randf_range(-1.0, 1.0) * suspension_noise_force * susp_dmg * clampf(planar_speed / 15.0, 0.0, 1.0)
		# Progressiver Endanschlag: faengt harte Landungen ab, bevor die Karosserie aufsetzt
		var over := minf(w.compression, ray_len) - bump_stop_start
		if over > 0.0:
			f_susp += bump_stop_stiffness * over * over + bump_stop_damping * maxf(comp_vel, 0.0)
			# Harte Landung: Durchschlag in den Endanschlag beschaedigt die Federung dieser Ecke
			# (nicht, wenn gerade ein Hindernis das Auto einfedert: das ist keine Landung)
			if comp_vel > landing_damage_speed and _phys_time - _obstacle_time > 0.3 and _landing_cooldown[w.index] <= 0.0 and _reset_grace <= 0.0:
				_landing_cooldown[w.index] = 0.4
				_damage_landing(w.index, comp_vel)
		w.spring_force = clampf(f_susp, 0.0, max_suspension_force)
		var col: Object = hit.collider
		var old_surface := w.surface
		w.surface = str(col.get_meta("surface", "gravel")) if col != null else "gravel"
		if not surfaces.has(w.surface):
			w.surface = "gravel"
		_blend_surface(w, old_surface, col != null and col.has_meta("road"), planar_speed * delta)
		w.in_water = _track != null and _track.water_at(w.contact)
		if w.in_water and not w.surface.ends_with("_wet"):
			w.wet = 1.0
		else:
			w.wet = maxf(w.wet - planar_speed * delta / wet_tire_dry_length, 0.0)
		counts[w.surface] = int(counts.get(w.surface, 0)) + 1
	is_grounded = wheels_on_ground >= 2
	_update_current_surface(counts)

	# Stabilisatoren -> Radlasten
	for axle in [[0, 1, anti_roll_front], [2, 3, anti_roll_rear]]:
		var wl: Wheel = _wheels[axle[0]]
		var wr: Wheel = _wheels[axle[1]]
		var arb := (wl.compression - wr.compression) * float(axle[2])
		if not (wl.grounded and wr.grounded):
			arb = 0.0
		wl.load = maxf(wl.spring_force + arb, 0.0) if wl.grounded else 0.0
		wr.load = maxf(wr.spring_force - arb, 0.0) if wr.grounded else 0.0

	# --- Kraefte pro Rad ---------------------------------------------------
	var hb := input_handbrake
	var drift_power := smoothstep(0.0, power_slide_full_throttle, drive_input) * smoothstep(power_slide_start_deg, power_slide_full_deg, absf(beta_fwd_deg)) \
			* (1.0 - smoothstep(power_slide_end_deg, power_slide_end_deg + 15.0, absf(beta_fwd_deg)))
	var tc_keep := 1.0
	if traction_control > tc_cut_from and drive_force > 0.0:
		tc_keep -= tc_cut_max * inverse_lerp(tc_cut_from, 1.0, traction_control) * (1.0 - hb) \
				* smoothstep(tc_cut_start_deg, tc_cut_full_deg, absf(beta_fwd_deg))
		drift_power *= tc_keep
	brake_limit = false
	for w in _wheels:
		if not w.grounded:
			w.spinning = false
			continue
		var from := global_transform * w.mount
		# Federung am Federbein
		apply_force(up * w.load, from - global_position)

		var n := w.normal
		var wheel_fwd := fwd_body
		if w.front:
			wheel_fwd = fwd_body.rotated(up, -_steer_angle)
		wheel_fwd = (wheel_fwd - n * wheel_fwd.dot(n)).normalized()
		var wheel_side := wheel_fwd.cross(n)
		var pv := vel + angular_velocity.cross(w.contact - com_global)
		var vx := pv.dot(wheel_fwd)
		var vy := pv.dot(wheel_side)
		w.long_speed = vx

		var surf: Dictionary = w.params
		var mu := float(surf.get("grip", 1.0)) * tire_grip * (front_grip_factor if w.front else rear_grip_factor) \
				* (1.0 - suspension_grip_loss * float(damage["suspension"])) * (1.0 - wet_tire_loss * w.wet)
		if not w.front:
			mu *= 1.0 + hs_rear_grip_bonus * smoothstep(hs_rear_grip_start_kmh, hs_rear_grip_start_kmh + 50.0, speed_kmh)
			mu *= 1.0 + slow_rear_grip * _slowness() * (1.0 - slow_grip_throttle * smoothstep(0.35, 0.85, drive_input))
		var fz := minf(w.load, _static_load * max_load_factor)
		# Lastempfindlichkeit: Grip waechst etwas weniger als linear mit der Last
		var load_ratio := fz / _static_load
		var fmax := maxf(mu * fz * (1.0 - load_sensitivity * (load_ratio - 1.0)), 0.0)
		var low_speed := clampf(absf(vx) / 0.5, 0.0, 1.0)

		# Laengskraft
		var axle_share := front_drive_share if w.front else (1.0 - front_drive_share)
		var drive := drive_force * axle_share * 0.5
		if not w.front:
			drive *= (1.0 - hb)
		drive *= tc_keep
		if traction_control > 0.0 and absf(drive) > fmax * tc_grip_target:
			drive = lerpf(drive, signf(drive) * fmax * tc_grip_target, traction_control)
		var fx := drive
		var brake := brake_input * max_brake_force * (brake_bias_front if w.front else 1.0 - brake_bias_front) * 0.5
		# Fussbremse blockiert nicht: auf einen Teil des Laengsgrips begrenzt (Handbremse ausgenommen)
		var brake_steer := smoothstep(0.05, 0.8, absf(input_steer))
		var brake_max := fmax * lerpf(float(surf.get("brake", brake_grip_limit)), brake_grip_limit_steering, brake_steer)
		if drive * vx < 0.0:
			brake_max -= absf(drive) * brake_steer   # Motorbremse zaehlt mit
		brake_limit = brake_limit or brake > maxf(brake_max, 0.0) and brake > 0.0
		brake = clampf(brake, 0.0, maxf(brake_max, 0.0))
		if not w.front and hb > 0.0:
			brake += hb * handbrake_force * 0.5
		# Bremse darf das Rad nur zum Stehen bringen, nie umkehren
		brake = minf(brake * low_speed, absf(vx) * mass * 0.25 / delta)
		fx -= signf(vx) * brake
		fx -= signf(vx) * fz * float(surf.get("rolling", 0.015)) * clampf(absf(vx) / 0.1, 0.0, 1.0)
		if drive_input < 0.05 and planar_speed < 1.5:
			fx -= vx * fz * standstill_hold
		fx -= vx * float(surf.get("drag", 0.0)) * fz

		# Reibungskreis
		w.spinning = false
		if absf(fx) > fmax:
			fx = signf(fx) * fmax * sliding_grip_factor
			w.spinning = true
		var long_use := clampf(absf(fx) / maxf(fmax, 1.0), 0.0, 1.0)
		var lat_cap := fmax * maxf(sqrt(1.0 - long_use * long_use), min_lateral_share)
		if w.spinning:
			lat_cap *= wheelspin_lateral_factor
		if not w.front and hb > 0.0:
			lat_cap *= lerpf(1.0, handbrake_lateral_factor, hb)
		if not w.front:
			# Power-Slide: Mit Gas bleibt das Heck im Drift draussen, Gas weg faengt es ein
			lat_cap *= 1.0 - float(surf.get("power_slide", 0.0)) * drift_power

		# Querkraft aus Schraeglaufwinkel
		var alpha := rad_to_deg(atan2(absf(vy), maxf(absf(vx), slip_min_speed)))
		var peak := float(surf.get("peak_slip", 8.0))
		if not w.front:
			peak = float(surf.get("peak_slip_rear", peak))
		var tail := float(surf.get("tail", 0.8))
		if not w.front:
			tail = float(surf.get("tail_rear", tail))
		var fy := -signf(vy) * lat_cap * _grip_curve(alpha, peak, tail)

		var f := wheel_fwd * fx + wheel_side * fy
		apply_force(f, w.contact + up * tire_force_height - global_position)
		_ext_yaw_torque += (w.contact + up * tire_force_height - com_global).cross(f).dot(up)

	# --- Aerodynamik -------------------------------------------------------
	apply_central_force(-vel * vel.length() * drag_coefficient)
	if wheels_on_ground > 0:
		apply_central_force(-up * downforce_coefficient * fwd_speed * fwd_speed)

	# --- In der Luft: Nicken/Rollen daempfen --------------------------------
	if wheels_on_ground == 0 and air_stabilization > 0.0:
		var lw := b.inverse() * angular_velocity
		var inert := custom_inertia if custom_inertia != Vector3.ZERO else Vector3(1400.0, 1800.0, 450.0)
		var t_air := b * Vector3(-lw.x * inert.x, 0.0, -lw.z * inert.z) * air_stabilization
		apply_torque(t_air)
		_ext_yaw_torque += t_air.dot(up)

	# --- Stabilitaet bei Tempo: ueberschiessende Gierrate daempfen ---------
	# Physikalisch gedacht als Heckfluegel/Aero-Stabilitaet, wirkt daher auch ohne Lenkhilfe.
	var hs := smoothstep(hs_stability_start_kmh, hs_stability_full_kmh, speed_kmh) * (1.0 - input_handbrake)
	if hs > 0.0 and hs_yaw_damping > 0.0 and fwd_speed > 3.0 and is_grounded:
		var yr := angular_velocity.dot(up)
		var want := -fwd_speed * tan(driver_steer_rad) / _wheelbase
		var mu_hs := _surface_grip() * tire_grip
		var cap := mu_hs * 9.8 / maxf(planar_speed, 1.0)
		want = clampf(want, -cap, cap)
		var over_yaw := yr - want
		if absf(yr) > absf(want) and signf(over_yaw) == signf(yr):
			apply_torque(-up * over_yaw * hs_yaw_damping * hs)
			_ext_yaw_torque -= over_yaw * hs_yaw_damping * hs

	# --- Power-Slide: Driftwinkel beruhigen ---------------------------------
	var beta_rate := wrapf(beta - _prev_beta, -PI, PI) / delta
	_prev_beta = beta
	var slide := float(_wheels[2].params.get("power_slide", 0.0))
	_slide_power = drift_power if slide > 0.0 and is_grounded else 0.0
	if _slide_power > 0.0:
		var t_slide := -clampf(beta_rate, -3.0, 3.0) * power_slide_damping * (1.0 + slow_slide_damping * _slowness()) * drift_power
		apply_torque(up * t_slide)
		_ext_yaw_torque += t_slide

	# --- Quer mit Gas: um die Kurve ziehen statt geradeaus rutschen ---------
	if is_grounded and not _reversing and planar_speed > 5.0 and drive_input > 0.0:
		var a := absf(beta_fwd_deg)
		var pull_w := drive_input * smoothstep(6.0, 16.0, a) * (1.0 - smoothstep(50.0, 75.0, a)) \
				* (1.0 - 0.7 * input_handbrake) * tc_keep * _surface_grip() * tire_grip * mass
		var nose := (fwd_body - Vector3.UP * fwd_body.y).normalized()
		var way := Vector3(vel.x, 0.0, vel.z).normalized()
		var across := (nose - way * nose.dot(way)).normalized()
		apply_central_force((nose * slide_push * _slide_speed() + across * slide_turn) * pull_w)

	# --- Lenkhilfe: Uebersteuern daempfen ----------------------------------
	# Mit gezogener Handbremse will der Fahrer das Heck bewusst rumwerfen -> Hilfe aus.
	var assist := steering_assist * (1.0 - input_handbrake)
	if assist > 0.0 and fwd_speed > 3.0 and is_grounded:
		var yaw_rate := angular_velocity.dot(up)
		var desired := -fwd_speed * tan(driver_steer_rad) / _wheelbase
		# Mehr als der Grip hergibt, ist nicht "gewollt": Soll-Gierrate auf mu*g/v begrenzen
		var mu_now := _surface_grip() * tire_grip
		var yaw_cap := mu_now * 9.8 / maxf(planar_speed, 1.0) * 1.15
		desired = clampf(desired, -yaw_cap, yaw_cap)
		var excess := yaw_rate - desired
		var slip_weight := smoothstep(assist_slip_threshold_deg - 10.0, assist_slip_threshold_deg + 10.0, absf(beta_fwd_deg))
		if slip_weight > 0.0 and absf(yaw_rate) > absf(desired) and signf(excess) == signf(yaw_rate):
			apply_torque(-up * excess * assist_yaw_damping * assist * slip_weight)
			_ext_yaw_torque -= excess * assist_yaw_damping * assist * slip_weight
		# Grosse Schwimmwinkel sanft zurueckholen (nicht komplett verhindern)
		var over := smoothstep(assist_slip_threshold_deg, assist_slip_threshold_deg + 30.0, absf(beta_fwd_deg))
		if over > 0.0:
			apply_torque(up * -signf(beta_fwd_deg) * over * assist_align_torque * assist)
			_ext_yaw_torque -= signf(beta_fwd_deg) * over * assist_align_torque * assist

	_update_wheel_visuals(delta)


## Größter sinnvoller Einschlag beim langsamen Einlenken: So weit rollen die Vorderräder in der engsten Kurve, die der Grip
## bei diesem Tempo hergibt, plus steer_slip_limit_deg. Mehr Einschlag würde nur schieben. Im Drift gilt das nicht.
func _limit_front_slip(max_angle: float, fwd_speed: float) -> float:
	if steer_slip_limit_deg <= 0.0:
		return max_angle
	var v := maxf(fwd_speed, 1.0)
	var tight := rad_to_deg(atan(_wheelbase * _surface_grip() * tire_grip * 9.8 * 0.8 / (v * v)))   # etwas Tempo geht beim Lenken verloren
	var w := smoothstep(2.0, 4.0, fwd_speed) * _slowness() * (1.0 - smoothstep(10.0, 18.0, absf(slip_angle_deg)))
	return lerpf(max_angle, minf(max_angle, tight + steer_slip_limit_deg), w)


## 1 = langsam, 0 = schnell, für die Hilfen des Drift-Autos (slow_…)
func _slowness() -> float:
	return 1.0 - smoothstep(slow_kmh.x, slow_kmh.y, speed_kmh)


## 0 = langsame Kehre, 1 = schneller Drift
func _slide_speed() -> float:
	return smoothstep(slide_slow_kmh, slide_fast_kmh, speed_kmh)


## Baut den Schub auf, solange das Auto mit Gas sauber quer steht, und gibt ihn danach frei.
func _update_drift_kick(delta: float) -> void:
	if is_drifting and is_grounded and absf(slip_angle_deg) < 75.0:
		_drift_charge += input_throttle * _slide_speed() * delta
		return
	drift_kick = maxf(drift_kick - delta, 0.0)
	if not is_drifting and _drift_charge > 0.0:
		if _drift_charge > 0.5:
			drift_kick = maxf(drift_kick, minf(_drift_charge * drift_kick_gain, drift_kick_max))
		_drift_charge = 0.0


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	_phys_time += state.step
	var com := state.transform.origin + state.center_of_mass
	var now := {}
	var hard_normals: Array[Vector3] = []
	var hard_impacts: Array[float] = []
	for i in state.get_contact_count():
		var col := state.get_contact_collider_object(i)
		if col == null:
			continue
		var id := col.get_instance_id()
		var p := state.get_contact_local_position(i)
		var nrm := state.get_contact_local_normal(i)
		var col_vel := state.get_contact_collider_velocity_at_position(i)
		# Geschwindigkeit vor dem Kontakt (der Solver hat ihn beim Melden schon aufgeloest)
		var v_prev := _prev_lin_vel + _prev_ang_vel.cross(p - com)
		var impact := absf((v_prev - col_vel).dot(nrm))
		if col.has_meta("surface"):
			# Boden: kein Signal, keine Reibung; nur heftiges Aufschlagen (Ueberschlag) gibt Schaden
			if _reset_grace <= 0.0 and impact > ground_damage_min_impact and _phys_time - float(_last_emit.get(id, -1.0e9)) >= 0.4:
				_last_emit[id] = _phys_time
				_pending_ground_hits.append([p, impact])
			continue
		var is_new := not _contacts_prev.has(id)
		now[id] = true
		# Feste Hindernisse merken (umfahrbare RigidBodys wie Pylonen bleiben frei)
		if col is StaticBody3D:
			var n_in := nrm
			if n_in.dot(com - p) < 0.0:
				n_in = -n_in   # Normale zeigt vom Hindernis zum Auto
			hard_normals.append(n_in)
			hard_impacts.append(impact)
			if col.has_meta("bendable"):
				_touch_pole(state, p)

		# Reibung an Hindernissen (Karosserie-Material selbst ist reibungsfrei -> Boden gleitet)
		if obstacle_friction > 0.0 and _phys_time - _pole_time > 0.0:
			var v_now := state.linear_velocity + state.angular_velocity.cross(p - com) - col_vel
			var v_t := v_now - nrm * v_now.dot(nrm)
			var vt_len := v_t.length()
			if vt_len > 0.05:
				var m_eff := mass
				if col is RigidBody3D:
					var m_other := (col as RigidBody3D).mass
					m_eff = mass * m_other / (mass + m_other)
				var jn := state.get_contact_impulse(i).length()
				if jn <= 0.0 and is_new:
					jn = m_eff * impact
				var jt := minf(obstacle_friction * jn, m_eff * vt_len * 0.5)
				if jt > 0.0:
					state.apply_impulse(-v_t / vt_len * jt, p - state.transform.origin)

		# Neuer Kontakt oder harter Nachschlag; pro Koerper hoechstens alle collision_cooldown s
		if _reset_grace <= 0.0 and impact > collision_min_impact and _phys_time - float(_last_emit.get(id, -1.0e9)) >= collision_cooldown:
			_last_emit[id] = _phys_time
			if col is Node:
				_pending_collisions.append([col, p, nrm, impact])
	if not hard_normals.is_empty():
		_obstacle_time = _phys_time
		_soften_obstacle_contact(state, hard_normals, hard_impacts)
	if _phys_time - _pole_time < 0.1:
		_slip_past_pole(state)
	_contacts_prev = now
	_prev_lin_vel = state.linear_velocity
	_prev_ang_vel = state.angular_velocity


## Merkt sich, auf welcher Seite der Baum im Weg steht. Trifft er die Mitte, entscheidet die Lenkung.
func _touch_pole(state: PhysicsDirectBodyState3D, p: Vector3) -> void:
	var lp := state.transform.affine_inverse() * p
	var x := lp.x
	_pole_front = absf(lp.z) > 1.4
	if _phys_time - _pole_time > 0.5 or _pole_side == 0.0:
		_pole_side = -signf(x)
	if absf(x) < 0.45 and absf(input_steer) > 0.3:
		_pole_side = signf(input_steer)
	_pole_time = _phys_time


## Langsam am Baum mit Gas oder rückwärts: seitlich daran vorbeirutschen statt hängen bleiben.
func _slip_past_pole(state: PhysicsDirectBodyState3D) -> void:
	var push := maxf(input_throttle, input_brake if _reversing else 0.0)
	if push < 0.2 or state.linear_velocity.length() * MS_TO_KMH > pole_slip_max_kmh:
		return
	var right := state.transform.basis.x
	right = (right - Vector3.UP * right.y).normalized() * _pole_side
	var v := state.linear_velocity.dot(right)
	if v < pole_slip_speed * push:
		state.linear_velocity += right * minf(pole_slip_speed * push - v, 40.0 * state.step)
	if _pole_front:   # die Nase schwenkt mit vom Baum weg
		var turn := -_pole_side * (-1.0 if _reversing else 1.0) * 0.6 * push
		var w := state.angular_velocity.y
		if (turn - w) * signf(turn) > 0.0:
			state.angular_velocity.y = move_toward(w, turn, 12.0 * state.step)


## Derselbe Baum noch einmal beim Rangieren: kein neuer Schaden.
func _is_rehit(p: Vector3, impact: float) -> bool:
	var again := _phys_time - _hit_time < pole_rehit_time and p.distance_to(_hit_pos) < 3.0 and impact < pole_rehit_speed
	if not again and impact > damage_min_impact:
		_hit_pos = p
		_hit_time = _phys_time
	return again


## Unelastischer Kontakt mit festen Hindernissen: Abprallen begrenzen und Dreh-Kicks
## (Eindring-Korrektur an Kanten/Stufen) deckeln -> Auto gleitet an Wand/Leitplanke entlang.
func _soften_obstacle_contact(state: PhysicsDirectBodyState3D, normals: Array[Vector3], impacts: Array[float]) -> void:
	var lv := state.linear_velocity
	for k in normals.size():
		var n := normals[k]
		var limit := clampf(obstacle_restitution * impacts[k], obstacle_max_separation, maxf(obstacle_max_separation_cap, obstacle_max_separation))
		var v_sep := lv.dot(n)
		if v_sep > limit:
			lv -= n * (v_sep - limit)
	# Seitlicher Treffer: das Hindernis schiebt nur waagerecht, drueckt also weder nach unten
	# noch hebt es an. Nur wer obenauf liegt (Normale zeigt hoch), wird getragen.
	var steep := false
	for nn in normals:
		steep = steep or nn.y > 0.6
	if not steep:
		var free := 9.8 * state.step + 0.15
		lv.y = clampf(lv.y, _prev_lin_vel.y - free, _prev_lin_vel.y + free)
	state.linear_velocity = lv
	var up := state.transform.basis.y
	var dw := state.angular_velocity - _prev_ang_vel
	var d_yaw := dw.dot(up)
	var d_tilt := dw - up * d_yaw
	# Gieraenderung aufteilen: eigene Kraefte (Reifen/Hilfen) bleiben, nur der Kontaktanteil wird gedeckelt
	var i_yaw := custom_inertia.y if custom_inertia != Vector3.ZERO else 1800.0
	var own := _ext_yaw_torque * state.step / i_yaw
	var from_contact := clampf(d_yaw - own, -obstacle_max_yaw_kick, obstacle_max_yaw_kick)
	# Insgesamt: Kontakt richtet das Auto hoechstens parallel zum Hindernis aus. Dreht die Nase
	# schon (fast) parallel oder weg, wird weiteres Wegdrehen durch den Kontakt verworfen.
	var n_avg := Vector3.ZERO
	for nn in normals:
		n_avg += nn - up * nn.dot(up)
	if n_avg.length_squared() > 1.0e-6:
		n_avg = n_avg.normalized()
		var fw := -state.transform.basis.z
		fw = fw - up * fw.dot(up)
		var vel_h := state.linear_velocity - up * state.linear_velocity.dot(up)
		if vel_h.dot(fw) < 0.0:
			fw = -fw   # rueckwaerts an der Wand: Fahrtrichtung zaehlt
		if fw.length_squared() > 1.0e-6:
			fw = fw.normalized()
			var turning_away := up.cross(fw).dot(n_avg) * from_contact
			if turning_away > 0.0 and fw.dot(n_avg) > -sin(deg_to_rad(obstacle_align_margin_deg)):
				from_contact = 0.0
	d_tilt = d_tilt.limit_length(obstacle_max_tilt_kick if steep else obstacle_side_tilt_kick)
	state.angular_velocity = _prev_ang_vel + up * (own + from_contact) + d_tilt


func _emit_pending_collisions() -> void:
	if not _pending_ground_hits.is_empty():
		var gl := _pending_ground_hits
		_pending_ground_hits = []
		for g in gl:
			_damage_from_impact(to_local(g[0]), float(g[1]) - (ground_damage_min_impact - damage_min_impact))
	if _pending_collisions.is_empty():
		return
	var list := _pending_collisions
	_pending_collisions = []
	for c in list:
		if is_instance_valid(c[0]):
			if not _is_rehit(c[1], float(c[3])):
				_damage_from_impact(to_local(c[1]), float(c[3]), soft_damage_factor if (c[0] as Node).has_meta("soft") else 1.0)
			if c[0] is StaticBody3D and float(c[3]) > 2.0:
				_drift_charge = 0.0   # angeeckt: kein Schub
			collided.emit(c[0], c[1], c[2], c[3])


# ---------------------------------------------------------------------------
# Schaden
# ---------------------------------------------------------------------------
## Repariert alles (Werte und Optik). Main ruft das beim Neustart der Etappe.
func repair_all() -> void:
	engine_dead = false
	for k in damage:
		damage[k] = 0.0
	for i in 4:
		_corner_damage[i] = 0.0
	_steer_pull_dir = 0.0
	_misfire_timer = 0.0
	is_misfiring = false
	_restore_body_visuals()
	_update_damage_visuals()
	damage_changed.emit(damage)


## Kompletter Schaden samt Dellen als JSON-taugliche Werte (Rallye: Uebernahme in die naechste Etappe).
func set_assists(steering: float, traction: float) -> void:
	steering_assist = steering
	traction_control = traction
	assists_used = assists_used.max(Vector2(steering, traction))


## An der Startlinie: ab hier zählt, welche Hilfen an sind.
func reset_assists_used() -> void:
	assists_used = Vector2(steering_assist, traction_control)


func get_damage_state() -> Dictionary:
	var dents := {}
	for n: String in _dents:
		var o: Vector3 = _dents[n]["off"]
		var r: Vector3 = _dents[n]["rot"]
		dents[n] = [o.x, o.y, o.z, r.x, r.y, r.z]
	return {"damage": damage.duplicate(), "corners": Array(_corner_damage), "pull": _steer_pull_dir,
		"dents": dents, "lamps": Array(_lamps_out)}


## Gegenstueck zu get_damage_state(); {} = heiles Auto.
func set_damage_state(s: Dictionary) -> void:
	repair_all()
	if s.is_empty():
		return
	for k in damage:
		damage[k] = clampf(float(s.get("damage", {}).get(k, 0.0)), 0.0, 1.0)
	var corners: Array = s.get("corners", [])
	for i in mini(4, corners.size()):
		_corner_damage[i] = clampf(float(corners[i]), 0.0, 1.0)
	_steer_pull_dir = clampf(float(s.get("pull", 0.0)), -1.0, 1.0)
	var dents: Dictionary = s.get("dents", {})
	for n: String in dents:
		var v: Array = dents[n]
		if v.size() != 6 or not (_body_parts.has(n) or _DENT_GROUPS.has(n)) or _in_group(n):
			continue
		var off := Vector3(v[0], v[1], v[2])
		var rot := Vector3(v[3], v[4], v[5])
		_dents[n] = {"off": off, "rot": rot}
		_place_dent(n)
	for l: String in s.get("lamps", []):
		if _body_parts.has(l):
			_lamps_out.append(l)
			_break_lamp(l)
	_update_damage_visuals()
	damage_changed.emit(damage)


## Repariert einen Bereich: "steering", "engine", "suspension" oder "body" (Service-Halt).
func repair(part: String) -> void:
	if not damage.has(part):
		push_warning("Car.repair: unbekannter Bereich '%s'" % part)
		return
	damage[part] = 0.0
	match part:
		"steering":
			_steer_pull_dir = 0.0
		"suspension":
			for i in 4:
				_corner_damage[i] = 0.0
		"engine":
			_misfire_timer = 0.0
			is_misfiring = false
		"body":
			_restore_body_visuals()
	_update_damage_visuals()
	damage_changed.emit(damage)


## Schaden direkt zufuegen (Tests, Skripte, spaeter z. B. Wasserdurchfahrt).
## side: -1 = linke Seite, +1 = rechte Seite (Zugrichtung der Lenkung bzw. betroffene Vorderecke).
func apply_damage(part: String, amount: float, side: float = 0.0) -> void:
	if not damage.has(part) or amount <= 0.0:
		return
	match part:
		"steering":
			_add_steering(amount, side if side != 0.0 else 1.0)
		"suspension":
			var c := 0 if side <= 0.0 else 1
			_corner_damage[c] = minf(_corner_damage[c] + amount, 1.0)
			damage["suspension"] = minf(maxf(float(damage["suspension"]), _corner_damage[c]), 1.0)
		_:
			damage[part] = minf(float(damage[part]) + amount, 1.0)
	_update_damage_visuals()
	damage_changed.emit(damage)


func _impact_severity(v: float) -> float:
	if v <= damage_min_impact:
		return 0.0
	var t := clampf((v - damage_min_impact) / maxf(damage_impact_range, 0.1), 0.0, 1.0)
	return pow(t, damage_exponent) * damage_scale


## Treffer an der Karosserie: Zone aus Kontaktpunkt (Fahrzeugkoordinaten, -Z = vorne).
func _damage_from_impact(local_p: Vector3, impact: float, factor := 1.0) -> void:
	if not damage_enabled:
		return
	var sev := _impact_severity(impact) * factor
	if absf(local_p.z) < 1.5 and absf(local_p.x) > 0.6:
		sev *= side_damage_factor
	if sev <= 0.0:
		return
	var x := local_p.x
	var z := local_p.z
	var side := signf(x) if absf(x) > 0.1 else 0.0
	if z < -1.0:
		if absf(x) < 0.45:
			# vorne mittig: Motor + etwas Lenkung
			damage["engine"] = minf(float(damage["engine"]) + sev * engine_fragility, 1.0)
			_add_steering(sev * 0.4, side)
		else:
			# vorne links/rechts: Lenkung + etwas Federung der Ecke
			_add_steering(sev, side)
			_add_corner(0 if x < 0.0 else 1, sev * 0.3)
	elif z > 1.2:
		# hinten: Federung hinten
		if absf(x) < 0.45:
			_add_corner(2, sev * 0.5)
			_add_corner(3, sev * 0.5)
		else:
			_add_corner(2 if x < 0.0 else 3, sev)
	else:
		# Seite: Federung der naechsten Ecke, vordere Haelfte auch Lenkung
		var front := z < 0.0
		_add_corner((0 if x < 0.0 else 1) if front else (2 if x < 0.0 else 3), sev)
		if front:
			_add_steering(sev * 0.5, side)
	damage["body"] = minf(float(damage["body"]) + maxf(sev * 0.6, 0.02), 1.0)
	_dent_body(local_p, sev)
	_update_damage_visuals()
	damage_changed.emit(damage)


func _damage_landing(corner: int, comp_vel: float) -> void:
	if not damage_enabled:
		return
	var t := clampf((comp_vel - landing_damage_speed) / maxf(landing_damage_range, 0.1), 0.0, 1.0)
	var sev := pow(t, damage_exponent) * damage_scale
	if sev <= 0.001:
		return
	_add_corner(corner, sev)
	damage["body"] = minf(float(damage["body"]) + sev * 0.15, 1.0)
	_update_damage_visuals()
	damage_changed.emit(damage)


func _add_steering(amount: float, side: float) -> void:
	var old := float(damage["steering"])
	var dir := side if side != 0.0 else (_steer_pull_dir if _steer_pull_dir != 0.0 else 1.0)
	_steer_pull_dir = clampf((_steer_pull_dir * old + dir * amount) / maxf(old + amount, 0.001), -1.0, 1.0)
	if absf(_steer_pull_dir) < 0.05:
		_steer_pull_dir = dir
	damage["steering"] = minf(old + amount, 1.0)


func _add_corner(c: int, amount: float) -> void:
	_corner_damage[c] = minf(_corner_damage[c] + amount, 1.0)
	var m := 0.0
	for v in _corner_damage:
		m = maxf(m, v)
	damage["suspension"] = minf(maxf(float(damage["suspension"]), m), 1.0)


## Anteil der Ecke am Absacken (staerkste Ecke = 1). Ohne Eckenwerte (z. B. direkt gesetzt): vorne links.
func _corner_sag_weight(i: int) -> float:
	var m := 0.0
	for v in _corner_damage:
		m = maxf(m, v)
	if m <= 0.0:
		return 1.0 if i == 0 else 0.0
	return _corner_damage[i] / m


# --- Schadens-Optik ----------------------------------------------------------
## Tragende Teile und flache Aufkleber: verbeulen nicht, sonst entstehen Loecher
## bzw. verschwinden die Aufkleber im Blech.
const _DENT_SKIP := ["Hull", "Underbody", "Cabin", "WindowsL", "WindowsR", "Windshield", "RearWindow",
	"WindshieldCrack", "Wipers", "RoofVent", "RoofVentSlot", "RoofStripe", "HoodStripe", "HoodSeam",
	"HoodVentL", "HoodVentR", "HoodScoop", "HoodBulge", "RoofRails", "RearDoorL", "RearDoorR", "RearHandleL", "RearHandleR", "EngineCover", "EngineBlock", "Trumpets", "Cage", "Buttress", "SideStripeL", "SideStripeR", "DoorSeamL", "DoorSeamR", "DoorPanelL",
	"DoorPanelR", "NumberL", "NumberR", "DoorHandleL", "DoorHandleR"]
## Was zusammen verschraubt ist, verrutscht auch zusammen: Name -> [Drehpunkt, größter Versatz nach
## innen, größte Schräglage, Teile]. Der Versatz bleibt klein, sonst verschwinden die Teile im Blech.
const _DENT_GROUPS := {
	"@front": [Vector3(0, -0.06, -1.0), 0.012, 0.11, ["Grille", "GrilleSlats", "HeadRingL", "HeadRingR", "HeadlightL", "HeadlightR", "IndicatorL", "IndicatorR",
		"LightPod", "PodHousing", "PodLamp1", "PodLamp2", "PodLamp3", "PodLamp4"]],
	"@bumper": [Vector3(0, -0.25, -1.0), 0.02, 0.15, ["BumperFront", "BumperStrip", "Intake", "Splitter"]],
	"@tail": [Vector3(0, -0.05, 1.0), 0.012, 0.09, ["RearPanel", "TaillightL", "TaillightR", "ReverseLightL", "ReverseLightR", "Plate",
		"BumperRear", "BumperRearStrip", "Diffuser", "Exhaust"]],
	"@wing": [Vector3(0, 0.3, 1.0), 0.05, 0.16, ["Wing", "WingPostL", "WingPostR", "WingEndL", "WingEndR"]],
}
const _POD_LAMPS := ["PodLamp1", "PodLamp2", "PodLamp3", "PodLamp4"]


func _setup_damage_visuals() -> void:
	var body := get_node_or_null("Visual/Body")
	if body == null:
		return
	for c in body.get_children():
		if c is MeshInstance3D:
			_body_parts[c.name] = {"node": c, "xform": (c as Node3D).transform}
	_crack_node = body.get_node_or_null("WindshieldCrack") as MeshInstance3D
	if _crack_node:
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mat.albedo_texture = _make_crack_texture()
		_crack_node.material_override = mat
		_crack_node.visible = false
	_smoke = body.get_node_or_null("Smoke") as CPUParticles3D
	_lamp_off_mat = StandardMaterial3D.new()
	_lamp_off_mat.albedo_color = Color(0.12, 0.11, 0.1)
	_lamp_off_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST


## Pixel-Riss: Zufallspfade von einem Einschlagpunkt aus, 48x24 Pixel.
func _make_crack_texture() -> ImageTexture:
	var img := Image.create(48, 24, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 8086
	var cx := 30
	var cy := 9
	for arm in 7:
		var px := float(cx)
		var py := float(cy)
		var ang := TAU * float(arm) / 7.0 + rng.randf_range(-0.3, 0.3)
		for stp in rng.randi_range(8, 20):
			ang += rng.randf_range(-0.5, 0.5)
			px += cos(ang)
			py += sin(ang) * 0.7
			var ix := int(round(px))
			var iy := int(round(py))
			if ix < 0 or iy < 0 or ix >= 48 or iy >= 24:
				break
			img.set_pixel(ix, iy, Color(0.92, 0.95, 1.0, 0.95))
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			img.set_pixel(cx + dx, cy + dy, Color(1, 1, 1, 0.9))
	return ImageTexture.create_from_image(img)


## Dellen: Teile nahe am Treffpunkt werden nach innen verschoben und leicht verdreht.
func _dent_body(local_p: Vector3, sev: float) -> void:
	var inward := Vector3(-local_p.x, 0.0, -local_p.z).normalized()
	for n in _body_parts:
		if n in _DENT_SKIP or _in_group(n) or String(n)[1] == "_":   # X_… sind flache oder fest verschraubte Anbauteile
			continue
		var rec: Dictionary = _body_parts[n]
		var origin: Vector3 = (rec["xform"] as Transform3D).origin
		var d := Vector3(origin.x, local_p.y, origin.z).distance_to(local_p)
		if d > 1.2:
			continue
		var f := (1.0 - d / 1.2) * sev
		var dent: Dictionary = _dents.get(n, {"off": Vector3.ZERO, "rot": Vector3.ZERO})
		var off: Vector3 = dent["off"] + inward * 0.12 * f + Vector3(0, -0.03 * f, 0)
		if off.length() > 0.18:
			off = off.normalized() * 0.18
		var rot: Vector3 = dent["rot"] + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * 0.14 * f
		rot = rot.clamp(Vector3(-0.3, -0.3, -0.3), Vector3(0.3, 0.3, 0.3))
		_dents[n] = {"off": off, "rot": rot}
		_place_dent(n)
	for g: String in _DENT_GROUPS:
		var def: Array = _DENT_GROUPS[g]
		var at := _group_pivot(g)
		var d := Vector3(clampf(local_p.x, -0.7, 0.7), at.y, at.z).distance_to(Vector3(local_p.x, at.y, local_p.z))
		if d > 1.0:
			continue
		var f := (1.0 - d) * sev
		var dent: Dictionary = _dents.get(g, {"off": Vector3.ZERO, "rot": Vector3.ZERO})
		var off: Vector3 = dent["off"] + Vector3(-signf(local_p.x) * 0.03, -0.04, -signf(at.z) * 0.02) * f
		off = off.clamp(Vector3(-0.03, -0.035, -def[1]), Vector3(0.03, 0.0, def[1]))
		# Die getroffene Seite hängt; mittig getroffen entscheidet der Zufall
		var side := clampf(local_p.x * 2.0, -1.0, 1.0) + _rng.randf_range(-0.5, 0.5)
		var rot: Vector3 = dent["rot"] + Vector3(0, 0, -side * 0.16 * f)
		rot.z = clampf(rot.z, -def[2], def[2])
		_dents[g] = {"off": off, "rot": rot}
		_place_dent(g)
	# Vorne erwischt: eine Lampe im Pod faellt aus (hoechstens zwei)
	if local_p.z < -1.0 and sev > 0.12 and _lamps_out.size() < 2 and float(damage["body"]) >= 0.2:
		var best := ""
		var best_d := INF
		for ln in _POD_LAMPS:
			if ln in _lamps_out or not _body_parts.has(ln):
				continue
			var lx: float = (_body_parts[ln]["xform"] as Transform3D).origin.x
			if absf(lx - local_p.x) < best_d:
				best_d = absf(lx - local_p.x)
				best = ln
		if best != "":
			_lamps_out.append(best)
			_break_lamp(best)


static func _in_group(n: String) -> bool:
	return _group_of(n) != ""


## Anbauteile (car_look.gd) hängen an derselben Gruppe wie das, woran sie geschraubt sind
static func _group_of(n: String) -> String:
	if n.begins_with("L_sechs") or n.begins_with("L_abgeklebt"):
		return "@front"
	if n.begins_with("W_doppel"):
		return "@wing"
	for g: String in _DENT_GROUPS:
		if n in _DENT_GROUPS[g][3]:
			return g
	return ""


## Nach Look.apply(): neue Anbauteile kennenlernen, entfernte vergessen, Beulen wieder anlegen
func _sync_extras() -> void:
	for n: String in _body_parts.keys():
		var node: Variant = _body_parts[n]["node"]
		if not is_instance_valid(node) or (node as Node).get_parent() == null:
			_body_parts.erase(n)
	for c in get_node("Visual/Body").get_children():
		if c is MeshInstance3D and not _body_parts.has(c.name):
			_body_parts[c.name] = {"node": c, "xform": (c as Node3D).transform}
	for n: String in _dents:
		_place_dent(n)


## l = PodLamp1 bis 4; trifft auch die Lampe gleicher Nummer am Dachbalken und die abgeklebten
func _break_lamp(l: String) -> void:
	for n: String in _body_parts:
		if n == l or (n.begins_with("L_") and n.ends_with("_lamp" + l.right(1))):
			(_body_parts[n]["node"] as MeshInstance3D).material_override = _lamp_off_mat


## Drehpunkt einer Gruppe; vorn und hinten sitzt er dort, wo ihre Teile sitzen (je Modell anders)
func _group_pivot(g: String) -> Vector3:
	var at: Vector3 = _DENT_GROUPS[g][0]
	var first: String = _DENT_GROUPS[g][3][0]
	if _body_parts.has(first):
		at.z = (_body_parts[first]["xform"] as Transform3D).origin.z
	return at


## Teil oder Gruppe nach _dents hinstellen
func _place_dent(n: String) -> void:
	var move := Basis.from_euler(_dents[n]["rot"])
	var off: Vector3 = _dents[n]["off"]
	if _body_parts.has(n):
		var base: Transform3D = _body_parts[n]["xform"]
		(_body_parts[n]["node"] as Node3D).transform = Transform3D(base.basis * move, base.origin + off)
		return
	var pivot := _group_pivot(n)
	for part: String in _body_parts:
		if _group_of(part) == n:
			var base: Transform3D = _body_parts[part]["xform"]
			(_body_parts[part]["node"] as Node3D).transform = Transform3D(move * base.basis, pivot + off + move * (base.origin - pivot))


func _restore_body_visuals() -> void:
	for n in _body_parts:
		var rec: Dictionary = _body_parts[n]
		(rec["node"] as Node3D).transform = rec["xform"]
		(rec["node"] as MeshInstance3D).material_override = null if n != "WindshieldCrack" else (rec["node"] as MeshInstance3D).material_override
	_dents.clear()
	_lamps_out.clear()
	if not kit.is_empty():
		_repaint()


## Scheinwerfer für Regen, Nebel und Sturm. Kaputte Zusatzlampen kosten Licht.
const LIGHT_ENERGY := 7.0
var _lights: Node3D
var _light_strength := 1.0
var _beams: Array[SpotLight3D] = []
var _rays: LightBeams


func lights_on() -> bool:
	return _lights != null


func set_lights(on: bool, strength := 1.0) -> void:
	_light_strength = strength
	if on == (_lights != null):
		return
	if not on:
		_lights.queue_free()
		_lights = null
		_beams.clear()
		return
	_lights = Node3D.new()
	_lights.name = "Lights"
	$Visual.add_child(_lights)
	# Fernlicht schmal und weit, Zusatzlampen breit auf den Straßenrand
	for e: Array in [[Vector3(-0.45, 0.05, -2.0), 19.0, 110.0, 1.0], [Vector3(0.45, 0.05, -2.0), 19.0, 110.0, 1.0],
			[Vector3(0.0, 0.3, -1.95), 70.0, 45.0, 0.85]]:
		var s := SpotLight3D.new()
		s.position = e[0] * Vector3(1.0, 1.0, float(Kit.CARS[_model].shape.nose)) + Vector3.UP * eye_lift()
		s.rotation_degrees = Vector3(0.5 if float(e[3]) == 1.0 else -4.0, -4.0 * signf(s.position.x), 0.0)
		s.spot_angle = e[1]
		s.spot_range = e[2]
		s.spot_attenuation = 0.35
		s.spot_angle_attenuation = 0.8 if float(e[3]) == 1.0 else 3.2   # die breiten laufen am Rand weich aus
		s.light_color = Color(1.0, 0.90, 0.68)
		s.light_specular = 0.3
		s.set_meta("share", e[3])
		_lights.add_child(s)
		_beams.append(s)
	var tail := OmniLight3D.new()
	tail.position = Vector3(0.0, -0.1, 3.1)
	tail.omni_range = 3.0
	tail.light_energy = 0.25
	tail.light_color = Color(1.0, 0.12, 0.08)
	_lights.add_child(tail)
	_rays = LightBeams.new()
	_lights.add_child(_rays)
	_update_lights()


func _update_lights() -> void:
	for s in _beams:
		s.light_energy = LIGHT_ENERGY * _light_strength * float(s.get_meta("share")) * (1.0 - 0.2 * _lamps_out.size())
	if is_instance_valid(_rays):
		_rays.refresh(get_node("Visual/Body"), _lamp_off_mat)


func _update_damage_visuals() -> void:
	_update_lights()
	if _crack_node:
		_crack_node.visible = float(damage["body"]) >= 0.5
	if _smoke:
		var e := float(damage["engine"])
		var level := 2 if e >= 0.8 else (1 if e >= 0.5 else 0)
		if level != _smoke_level:
			_smoke_level = level
			match level:
				0:
					_smoke.emitting = false
				1:
					_smoke.amount = 14
					_smoke.color = Color(0.78, 0.78, 0.76, 0.75)
					_smoke.emitting = true
				2:
					_smoke.amount = 32
					_smoke.color = Color(0.16, 0.15, 0.15, 0.9)
					_smoke.emitting = true


## Setzt das Auto auf die Transform t und nullt alle Geschwindigkeiten.
## Schaden bleibt erhalten (Zurücksetzen auf die Strecke); Neustart ruft repair_all().
func reset_to(t: Transform3D) -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = t
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, t)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, Vector3.ZERO)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, Vector3.ZERO)
	reset_physics_interpolation()
	speed_kmh = 0.0
	gear = 1
	rpm = idle_rpm
	boost = 0.0
	is_drifting = false
	slip_angle_deg = 0.0
	_prev_beta = 0.0
	_slide_power = 0.0
	_reversing = false
	_reverse_timer = 0.0
	_shift_timer = 0.0
	drift_kick = 0.0
	_drift_charge = 0.0
	_pole_time = -10.0
	_hit_time = -100.0
	_prev_lin_vel = Vector3.ZERO
	_prev_ang_vel = Vector3.ZERO
	_contacts_prev = {}
	# Teleport ist kein Aufprall: Kontakte/Ereignisse verwerfen, Lande-/Aufschlagschaden kurz sperren
	_pending_collisions.clear()
	_pending_ground_hits.clear()
	_reset_grace = RESET_GRACE_TIME
	for i in 4:
		_landing_cooldown[i] = RESET_GRACE_TIME
	for w in _wheels:
		w.compression = 0.0
		w.grounded = false
		w.fresh = true
		w.on_road = false
		w.blend_from = {}
		w.in_water = false
		w.wet = 0.0


# ---------------------------------------------------------------------------
# Intern
# ---------------------------------------------------------------------------
func _read_player_input(delta: float) -> void:
	var steer_raw := Input.get_axis("steer_left", "steer_right")
	var thr_raw := Input.get_action_strength("throttle")
	var brk_raw := Input.get_action_strength("brake")
	var hb_raw := Input.get_action_strength("handbrake")
	if _keyboard_mode:
		var speed_t := clampf(speed_kmh / steer_high_speed_kmh, 0.0, 1.0)
		var rate := key_steer_speed * lerpf(1.0, key_steer_high_speed_factor, speed_t)
		if steer_raw == 0.0 or signf(steer_raw) != signf(input_steer):
			rate = key_steer_return
		input_steer = move_toward(input_steer, steer_raw, rate * delta)
		input_throttle = move_toward(input_throttle, thr_raw, key_pedal_speed * delta)
		input_brake = move_toward(input_brake, brk_raw, key_pedal_speed * delta)
	else:
		var shaped := signf(steer_raw) * pow(absf(steer_raw), pad_steer_exponent)
		input_steer = lerpf(input_steer, shaped, 1.0 - exp(-pad_steer_smoothing * delta))
		input_throttle = thr_raw
		input_brake = brk_raw
	input_handbrake = hb_raw


## Totalschaden: Motor aus, dunkler Qualm
func kill_engine() -> void:
	engine_dead = true
	damage["engine"] = 1.0
	_update_damage_visuals()


func _update_drivetrain(delta: float, fwd_speed: float, drive_input: float) -> float:
	if engine_dead:
		boost = 0.0
		rpm = lerpf(rpm, 0.0, 1.0 - exp(-2.5 * delta))
		return 0.0
	var n_gears := gear_ratios.size()
	if _reversing:
		gear = -1
	elif gear < 1:
		gear = 1
	var ratio := reverse_ratio if gear == -1 else gear_ratios[gear - 1]
	var to_rpm := ratio * final_drive * 60.0 / TAU / wheel_radius
	var wheel_rpm := absf(fwd_speed) * to_rpm

	# Automatik
	_shift_timer = maxf(_shift_timer - delta, 0.0)
	if gear > 0 and _shift_timer <= 0.0:
		if wheel_rpm > shift_up_rpm and gear < n_gears:
			gear += 1
			_shift_timer = shift_time
		elif gear > 1 and wheel_rpm < shift_down_rpm:
			var lower_rpm := wheel_rpm * gear_ratios[gear - 2] / gear_ratios[gear - 1]
			if lower_rpm < shift_up_rpm * 0.95:
				gear -= 1
				_shift_timer = shift_time * 0.4
		ratio = gear_ratios[gear - 1]
		to_rpm = ratio * final_drive * 60.0 / TAU / wheel_radius
		wheel_rpm = absf(fwd_speed) * to_rpm

	var clutch_rpm := idle_rpm + drive_input * (launch_rpm - idle_rpm)
	var engine_rpm := maxf(wheel_rpm, clutch_rpm)

	var boost_target := drive_input * smoothstep(turbo_start_rpm, turbo_full_rpm, engine_rpm)
	var eng_dmg := float(damage["engine"])
	var rate := turbo_spool_rate * (1.0 - 0.5 * eng_dmg) if boost_target > boost else turbo_dump_rate
	boost = move_toward(boost, boost_target, rate * delta)

	var torque := max_torque * _sample_torque(engine_rpm) * lerpf(1.0 - turbo_share, 1.0, boost) * drive_input
	if drift_kick > 0.0:
		torque *= 1.0 + drift_kick_torque
	if is_grounded and not _reversing:
		torque *= 1.0 - lerpf(slide_loss_slow, slide_loss_fast, _slide_speed()) * smoothstep(8.0, 20.0, absf(slip_angle_deg))
	# Motorschaden: weniger Leistung, unter Last kurze Zuendaussetzer
	torque *= 1.0 - engine_power_loss * eng_dmg
	is_misfiring = false
	if eng_dmg >= engine_misfire_start and drive_input > 0.3:
		if _misfire_timer > 0.0:
			_misfire_timer -= delta
			is_misfiring = true
		elif _rng.randf() < (eng_dmg - engine_misfire_start + 0.1) * 3.0 * delta:
			_misfire_timer = _rng.randf_range(0.06, 0.18)
	else:
		_misfire_timer = 0.0
	if is_misfiring:
		torque *= 0.15
	# Begrenzer weich
	torque *= 1.0 - smoothstep(redline_rpm - 200.0, redline_rpm, wheel_rpm)
	if _shift_timer > 0.0:
		torque = 0.0
	if _reversing:
		torque *= 1.0 - smoothstep(reverse_max_kmh * 0.7, reverse_max_kmh, absf(fwd_speed) * MS_TO_KMH)
	var force := torque * ratio * final_drive * drivetrain_efficiency / wheel_radius
	if _reversing:
		force = -force
	if drive_input < 0.05 and absf(fwd_speed) > 0.5:
		force -= signf(fwd_speed) * engine_brake_torque * ratio * final_drive / wheel_radius \
				* clampf(wheel_rpm / redline_rpm, 0.0, 1.0)

	# Anzeige-Drehzahl: bei durchdrehenden Raedern hochjubeln
	var spin_flare := 0.0
	for w in _wheels:
		if w.spinning:
			spin_flare += 400.0
	var target_rpm := minf(engine_rpm + spin_flare * drive_input, redline_rpm)
	rpm = lerpf(rpm, target_rpm, 1.0 - exp(-12.0 * delta))
	return force


func _sample_torque(engine_rpm: float) -> float:
	var c := torque_curve
	if c.is_empty():
		return 1.0
	if engine_rpm <= c[0].x:
		return c[0].y
	for i in range(1, c.size()):
		if engine_rpm <= c[i].x:
			var t := (engine_rpm - c[i - 1].x) / maxf(c[i].x - c[i - 1].x, 1.0)
			return lerpf(c[i - 1].y, c[i].y, t)
	return c[c.size() - 1].y


## Normierte Seitenkraft (0..1) ueber Schraeglaufwinkel: Anstieg bis Peak, dann sanfter Abfall auf tail.
func _grip_curve(alpha_deg: float, peak_deg: float, tail: float) -> float:
	var a := alpha_deg / maxf(peak_deg, 0.1)
	if a <= 1.0:
		return sin(a * PI * 0.5)
	var t := clampf((a - 1.0) / maxf(tire_falloff_width, 0.01), 0.0, 1.0)
	return lerpf(1.0, tail, smoothstep(0.0, 1.0, t))


func _blend_surface(w: Wheel, old_surface: String, road: bool, moved: float) -> void:
	var target := _surface_now(w.surface)
	if not (road and w.on_road):
		w.blend_from = {}
	elif w.surface != old_surface:
		w.blend_from = w.params
		w.blend = 0.0
	w.on_road = road
	if not w.blend_from.is_empty():
		w.blend += moved / maxf(surface_blend_length, 0.01)
		if w.blend >= 1.0:
			w.blend_from = {}
	if w.blend_from.is_empty():
		w.params = target
		return
	var k := smoothstep(0.0, 1.0, w.blend)
	var mixed := {}
	for key: String in ["grip", "brake", "rolling", "drag", "peak_slip", "tail", "peak_slip_rear", "tail_rear", "power_slide"]:
		mixed[key] = lerpf(_surface_value(w.blend_from, key), _surface_value(target, key), k)
	w.params = mixed


## Werte eines Untergrunds, beim Wetterwechsel zwischen vorher und nachher gemischt
func _surface_now(s: String) -> Dictionary:
	if turn <= 0.0 or not turn_to.has(s):
		return surfaces[s]
	if turn >= 1.0:
		return surfaces[turn_to[s]]
	var step := int(turn * 60.0)
	if step != _turned_step:
		_turned_step = step
		_turned.clear()
	if not _turned.has(s):
		var mixed := {}
		for key: String in ["grip", "brake", "rolling", "drag", "peak_slip", "tail", "peak_slip_rear", "tail_rear", "power_slide"]:
			mixed[key] = lerpf(_surface_value(surfaces[s], key), _surface_value(surfaces[turn_to[s]], key), turn)
		_turned[s] = mixed
	return _turned[s]


func _surface_value(s: Dictionary, key: String) -> float:
	match key:
		"grip": return float(s.get(key, 1.0))
		"brake": return float(s.get(key, brake_grip_limit))
		"rolling": return float(s.get(key, 0.015))
		"drag", "power_slide": return float(s.get(key, 0.0))
		"peak_slip": return float(s.get(key, 8.0))
		"tail": return float(s.get(key, 0.8))
		"peak_slip_rear": return float(s.get(key, s.get("peak_slip", 8.0)))
	return float(s.get(key, s.get("tail", 0.8)))


## Grip fuers ganze Auto: im Uebergang der Schnitt der Raeder am Boden.
func _surface_grip() -> float:
	var sum := 0.0
	var n := 0
	var blending := false
	for w in _wheels:
		if w.grounded:
			sum += float(w.params.get("grip", 1.0))
			n += 1
			blending = blending or not w.blend_from.is_empty()
	if blending:
		return sum / n
	return float(_surface_now(_base_surface).get("grip", 1.0))


func _update_current_surface(counts: Dictionary) -> void:
	if counts.is_empty():
		return
	var best := ""
	var best_n := 0
	var tie := false
	for s in counts:
		var c: int = counts[s]
		if c > best_n:
			best = s
			best_n = c
			tie = false
		elif c == best_n:
			tie = true
	if tie:
		# Gleichstand -> Vorderraeder entscheiden
		for w in _wheels:
			if w.front and w.grounded:
				best = w.surface
				break
	_base_surface = best
	current_surface = turn_to.get(best, best) if turn > 0.5 else best


func _update_wheel_visuals(delta: float) -> void:
	for w in _wheels:
		if w.steer_node == null:
			continue
		w.steer_node.position.y = -(suspension_rest_length - minf(w.compression, bump_stop_start + 0.1))
		if w.front:
			w.steer_node.rotation.y = -_steer_angle
		var omega := w.long_speed / wheel_radius
		if w.spinning and input_throttle > 0.1:
			omega += 25.0 * signf(w.long_speed + 0.01) * input_throttle
		if not w.front and input_handbrake > 0.5:
			omega = 0.0
		if not w.grounded:
			omega *= 0.98
		w.spin_angle = wrapf(w.spin_angle - omega * delta, -TAU, TAU)
		w.spin_node.rotation.x = w.spin_angle

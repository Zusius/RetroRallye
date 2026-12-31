extends Node
## Musik im Menü und beim Fahren: vier Playlists mit je drei Stücken. Hängt an der Wurzel des Baums und
## läuft deshalb beim Wechsel der Etappe weiter. Menü und Fahrt haben je einen eigenen Spieler: Beim
## Wechsel wird überblendet, danach geht es dort weiter, wo man aufgehört hat.
## Die Stücke entstehen in tools/music (songs.cpp), welche Playlist läuft, steht in settings.gd.

const Settings := preload("res://scripts/core/settings.gd")
const NODE_NAME := "Music"
const DIR := "res://assets/audio/music/"
const FADE := 0.5              ## Überblenden zwischen Menü und Fahrt (s)
const PAUSE_GAIN := 0.45       ## in der Pause leiser
const NOTICE := 3.5            ## so lange steht der Titel im HUD (s)
const LISTS := {
	"nachtfahrt": {"name": "NACHTFAHRT", "text": "SYNTHWAVE FÜR LANGE NÄCHTE", "color": Color("4cc9ff"),
		"songs": [["nebellicht", "NEBELLICHT"], ["letzte_tankstelle", "LETZTE TANKSTELLE"], ["mitternachtspass", "MITTERNACHTSPASS"]]},
	"pixel": {"name": "PIXEL", "text": "WIE AUS DER ALTEN KONSOLE", "color": Color("5fd35a"),
		"songs": [["spielhalle", "SPIELHALLE"], ["bonusrunde", "BONUSRUNDE"], ["neuer_rekord", "NEUER REKORD"]]},
	"eurobeat": {"name": "EUROBEAT", "text": "SCHNELL, BUNT, VOLLER BOOST", "color": Color("ffc81e"),
		"songs": [["sutututu", "SUTUTUTU"], ["herz_aus_boost", "HERZ AUS BOOST"], ["funkenflug", "FUNKENFLUG"]]},
	"vollgas": {"name": "VOLLGAS", "text": "EUROBEAT MIT HARTEN GITARREN", "color": Color("e8291c"),
		"songs": [["handbremse", "HANDBREMSE"], ["voller_einschlag", "VOLLER EINSCHLAG"], ["schottergewitter", "SCHOTTERGEWITTER"]]},
}

## Ein Spieler mit seiner Playlist. `want` ist das Stück, das als nächstes anfangen soll ("" = keins).
class Deck:
	var player: AudioStreamPlayer
	var list := ""
	var at := 0
	var want := ""
	var gain := 0.0

var settings: Settings          ## setzt main.gd nach jedem Laden der Szene neu
var place := "menu"             ## "menu" oder "drive"
var preview := ""               ## Seite MUSIK: dieser Platz ist zu hören, egal wo man ist
var notice_t := 0.0             ## Restzeit der Anzeige im HUD
var _decks := {}
var _was := ""                  ## Platz im letzten Bild


static func of(tree: SceneTree) -> Node:
	var n := tree.root.get_node_or_null(NODE_NAME)
	if n == null and tree.has_meta(NODE_NAME):
		n = tree.get_meta(NODE_NAME)   # angelegt, aber noch nicht im Baum
	if n == null:
		n = (load("res://scripts/audio/music.gd") as GDScript).new()
		n.name = NODE_NAME
		n.process_mode = Node.PROCESS_MODE_ALWAYS
		tree.set_meta(NODE_NAME, n)
		tree.root.add_child.call_deferred(n)
	return n


func _init() -> void:
	for key: String in Settings.MUSIC_PLACES:
		var d := Deck.new()
		d.player = AudioStreamPlayer.new()
		d.player.bus = &"Music"
		d.player.volume_linear = 0.0
		d.player.finished.connect(func() -> void: _play(d, d.at + 1))
		add_child(d.player)
		_decks[key] = d


func _exit_tree() -> void:
	for d: Deck in _decks.values():
		d.player.stop()
		d.player.stream = null
	get_tree().remove_meta(NODE_NAME)


## Der Platz, der gerade zu hören ist
func active() -> String:
	return preview if preview != "" else place


func _process(delta: float) -> void:
	notice_t = maxf(0.0, notice_t - delta)
	if settings == null:
		return
	if place != _was:
		_was = place
		if place == "drive" and settings.music.drive != "":   # auch wenn das Lied nur weiterläuft
			notice_t = NOTICE
	for key: String in _decks:
		var d: Deck = _decks[key]
		var chosen: String = settings.music[key]
		if d.list != chosen:
			d.list = chosen
			d.want = ""
			if chosen != "":
				_play(d, randi() % LISTS[chosen].songs.size())
		var on: bool = key == active() and d.list != ""
		var goal := 0.0
		if on and d.want == "":
			goal = PAUSE_GAIN if place == "drive" and get_tree().paused and preview == "" else 1.0
		d.gain = move_toward(d.gain, goal, delta / FADE)
		if on and d.want != "" and (d.gain == 0.0 or not d.player.playing):
			_start_wanted(d, key)
		d.player.volume_linear = d.gain * d.gain   # klingt gleichmäßiger als eine gerade Blende
		d.player.stream_paused = d.gain == 0.0


## Stück vormerken; es fängt an, sobald das alte ausgeblendet ist
func _play(d: Deck, index: int) -> void:
	if d.list == "":
		return
	var songs: Array = LISTS[d.list].songs
	d.at = posmod(index, songs.size())
	d.want = "%s%s_%s.ogg" % [DIR, d.list, songs[d.at][0]]


## Im Hintergrund laden, damit es beim Fahren nicht ruckelt. Erst hier, sonst lädt schnelles Durchschalten alles.
func _start_wanted(d: Deck, key: String) -> void:
	var path := d.want
	match ResourceLoader.load_threaded_get_status(path):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		ResourceLoader.THREAD_LOAD_LOADED:
			d.player.stream = ResourceLoader.load_threaded_get(path) as AudioStream
		_:
			if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path) == OK:
				return
			d.player.stream = null
	d.want = ""
	if d.player.stream == null:
		push_warning("Musik: %s fehlt." % path)
		return
	d.gain = 1.0
	d.player.stream_paused = false
	d.player.play()
	if key == "drive":
		notice_t = NOTICE


## Nächste Playlist für diesen Platz, zwischen der letzten und der ersten liegt AUS
func step_list(key: String, dir: int) -> void:
	var all: Array = Settings.PLAYLISTS
	settings.music[key] = all[posmod(all.find(settings.music[key]) + dir, all.size())]
	if key == "drive":
		notice_t = NOTICE


func step_song(key: String, dir: int) -> void:
	var d: Deck = _decks[key]
	if d.list == "":
		notice_t = NOTICE if key == "drive" else 0.0
		return
	_play(d, d.at + dir)
	if key == "drive":
		notice_t = NOTICE


func list_name(key: String) -> String:
	return LISTS[settings.music[key]].name if settings.music[key] != "" else "AUS"


## Laufendes Stück dieses Platzes, leer = keins
func title(key: String) -> String:
	var d: Deck = _decks[key]
	return LISTS[d.list].songs[d.at][1] if d.list != "" and d.list == settings.music[key] else ""


func song_index(key: String) -> int:
	return _decks[key].at

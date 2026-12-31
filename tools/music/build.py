"""Baut die Musik neu: songs.cpp übersetzen, Stücke berechnen, als Ogg Vorbis nach assets/audio/music legen.

    python tools/music/build.py <Pfad zu godot> [Nummern 0..11]

Braucht g++ und Godot, sonst nichts. Godots Videoschreiber (--write-movie) verpackt den Ton als Vorbis;
aus dem Ogg-Video wird dann nur die Tonspur übernommen."""
import os, struct, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "assets", "audio", "music")
PROJECT = """config_version=5
[application]
config/name="enc"
run/main_scene="res://m.tscn"
[display]
window/size/viewport_width=64
window/size/viewport_height=64
[audio]
driver/mix_rate=44100
[editor]
movie_writer/mix_rate=44100
movie_writer/speaker_mode=0
movie_writer/video_quality=0.0
movie_writer/ogv/audio_quality=0.4
[rendering]
renderer/rendering_method="gl_compatibility"
"""
SCRIPT = """extends Node
func _ready():
	var pl := AudioStreamPlayer.new()
	pl.stream = AudioStreamWAV.load_from_file(OS.get_environment("WAV"))
	add_child(pl)
	pl.finished.connect(get_tree().quit)
	pl.play()
"""
SCENE = """[gd_scene format=3]
[ext_resource type="Script" path="res://m.gd" id="1"]
[node name="M" type="Node"]
script = ExtResource("1")
"""


def sound_only(ogv):
    """Seiten des Vorbis-Stroms unverändert übernehmen"""
    data, pos, pages, serial = open(ogv, "rb").read(), 0, [], None
    while pos < len(data):
        n = data[pos + 26]
        size = 27 + n + sum(data[pos + 27:pos + 27 + n])
        ser = struct.unpack("<I", data[pos + 14:pos + 18])[0]
        if data[pos + 27 + n:pos + 34 + n] == b"\x01vorbis":
            serial = ser
        if ser == serial:
            pages.append(data[pos:pos + size])
        pos += size
    return b"".join(pages)


def one(godot, tmp, exe, i):
    d = os.path.join(tmp, str(i))
    os.makedirs(d)
    subprocess.run([exe, str(i), d], check=True, stdout=subprocess.DEVNULL)
    wav = next(f for f in os.listdir(d) if f.endswith(".wav"))
    for name, text in (("project.godot", PROJECT), ("m.gd", SCRIPT), ("m.tscn", SCENE)):
        open(os.path.join(d, name), "w", encoding="utf8").write(text)
    subprocess.run([godot, "--path", d, "--disable-vsync", "--write-movie", "v.ogv"], check=True, stdout=subprocess.DEVNULL,
                   stderr=subprocess.DEVNULL, env=dict(os.environ, WAV=os.path.join(d, wav).replace("\\", "/")))
    ogg = sound_only(os.path.join(d, "v.ogv"))
    open(os.path.join(OUT, wav[:-4] + ".ogg"), "wb").write(ogg)
    print("%s: %d KB" % (wav[:-4], len(ogg) // 1024))


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
        exe = os.path.join(tmp, "songs.exe")
        subprocess.run(["g++", "-O2", "-std=c++17", "-static", "-o", exe, os.path.join(HERE, "songs.cpp")], check=True)
        todo = [int(a) for a in sys.argv[2:]] or range(12)
        with ThreadPoolExecutor(4) as pool:
            list(pool.map(lambda i: one(sys.argv[1], tmp, exe, i), todo))

"""Baut GroupP-Radio.exe (AUX im Autoradio unter Windows). Braucht g++ und windres (MinGW-w64), Aufruf:
    python tools/radio/build.py
Die fertige Datei liegt neben diesem Skript und gehört beim Veröffentlichen in den Ordner von GroupP.exe."""
import pathlib
import subprocess

HERE = pathlib.Path(__file__).parent
OUT = "GroupP-Radio.exe"


def run(*args: str) -> None:
    subprocess.run(args, cwd=HERE, check=True)


run("windres", "--codepage=65001", "radio.rc", "radio.o")
run("g++", "-std=c++17", "-Os", "-s", "-static", "-mwindows", "-fno-exceptions", "-fno-rtti", "-ffunction-sections", "-fno-ident",
    "-Wall", "-Wextra", "-Wl,--gc-sections,--no-insert-timestamp", "radio.cpp", "radio.o", "-o", OUT, "-lruntimeobject", "-lole32")
(HERE / "radio.o").unlink()
print(OUT, (HERE / OUT).stat().st_size, "Bytes")

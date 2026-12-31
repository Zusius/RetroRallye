"""Baut GroupP-Trigger.exe (Trigger des PS5-Controllers unter Windows). Braucht g++ und windres (MinGW-w64), Aufruf:
    python tools/trigger/build.py [--probe ORDNER]
Die fertige Datei liegt neben diesem Skript und gehört beim Veröffentlichen in den Ordner von GroupP.exe.
--probe baut zum Testen eine Fassung, die alle gefundenen Eingabegeräte und die empfangenen Bytes ausgibt."""
import pathlib
import subprocess
import sys

HERE = pathlib.Path(__file__).parent
OUT = "GroupP-Trigger.exe"
probe = sys.argv[1:2] == ["--probe"]
target = pathlib.Path(sys.argv[2]).resolve() / OUT if probe else HERE / OUT


def run(*args: str) -> None:
    subprocess.run(args, cwd=HERE, check=True)


run("windres", "--codepage=65001", "trigger.rc", "trigger.o")
run("g++", "-std=c++17", "-Os", "-s", "-static", "-mwindows", "-fno-exceptions", "-fno-rtti", "-ffunction-sections", "-fno-ident",
    "-Wall", "-Wextra", "-Wl,--gc-sections,--no-insert-timestamp", *(["-DPROBE"] if probe else []), "trigger.cpp", "trigger.o",
    "-o", str(target), "-lhid", "-lsetupapi")
(HERE / "trigger.o").unlink()
print(OUT, target.stat().st_size, "Bytes")

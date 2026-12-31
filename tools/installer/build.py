"""Baut export/GroupP-Setup.exe aus dem fertigen Ordner export/GroupP. Braucht Inno Setup 6.7 oder neuer, Aufruf:
    python tools/installer/build.py
Die Version steht in project.godot und noch einmal in export_presets.cfg; passen sie nicht zusammen, bricht es ab.
Für Tests: --ziel ORDNER, --quelle ORDNER und --daten ORDNER (statt des echten Spielstands beim Deinstallieren)."""
import argparse
import hashlib
import os
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
PLACES = [os.environ.get("LOCALAPPDATA", "") + r"\Programs", os.environ.get("ProgramFiles(x86)", ""), os.environ.get("ProgramFiles", "")]

args = argparse.ArgumentParser()
args.add_argument("--quelle", default=str(ROOT / "export" / "GroupP"))
args.add_argument("--ziel", default=str(ROOT / "export"))
args.add_argument("--daten")
args.add_argument("--version")
a = args.parse_args()

version = a.version or re.search(r'^config/version="(.+)"', (ROOT / "project.godot").read_text(encoding="utf-8"), re.M)[1]
major, minor, test = re.fullmatch(r"(\d+)\.(\d+)(?:-test(\d+))?", version).groups()
file_version = f"{major}.{minor}.{test or 0}.0"
if not a.version and f'application/file_version="{file_version}"' not in (ROOT / "export_presets.cfg").read_text(encoding="utf-8"):
    sys.exit(f"export_presets.cfg hat nicht die Version {file_version}")
iscc = next((p for p in (pathlib.Path(d) / "Inno Setup 6" / "ISCC.exe" for d in PLACES if d) if p.exists()), None)
if not iscc:
    sys.exit("Inno Setup 6 fehlt: https://jrsoftware.org/isinfo.php")
defines = {"Version": version, "FileVersion": file_version, "Label": f"Testversion {test}" if test else f"Version {version}",
           "Quelle": a.quelle, "Ziel": a.ziel}
if a.daten:
    defines["Daten"] = a.daten
subprocess.run([str(iscc), "/Qp", *(f"/D{k}={v}" for k, v in defines.items()), str(ROOT / "tools" / "installer" / "groupp.iss")], check=True)
out = pathlib.Path(a.ziel) / "GroupP-Setup.exe"
print(out, out.stat().st_size, "Bytes, sha256", hashlib.sha256(out.read_bytes()).hexdigest())

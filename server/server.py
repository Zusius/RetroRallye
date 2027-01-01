"""Online-Bestenliste für Group P. Nur Standardbibliothek, eine SQLite-Datei.

Start:   python server.py            (Umgebung: PORT, HOST, DB, TRUST_PROXY)
Pflege:  python server.py --delete NAME
         python server.py --password NAME   (Passwort vergessen: zeigt ein neues an, meldet alle PCs ab)

Gespeichert werden Name, Zeiten, Ghosts sowie Hashes von Passwort und Schlüssel. Der Schlüssel hält
einen PC angemeldet. Code und /v1/recover sind der alte Weg der Testversion 2, vor den Passwörtern.
IP-Adressen liegen nur kurz im Arbeitsspeicher (Bremse gegen Missbrauch), nie auf der Platte.
"""
import datetime as dt
import gzip
import hashlib
import hmac
import ipaddress
import json
import math
import os
import re
import secrets
import sqlite3
import sys
import threading
import time
import unicodedata
import zlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlsplit

MAX_BODY = 600_000            # gepackt
MAX_JSON = 2_500_000          # entpackt, reicht für rund 18 Minuten Fahrt
MAX_PLAYERS = 5000
MAX_NEW_PER_DAY = 300         # neue Namen am Tag, über alle Adressen
UNUSED_DAYS = 30              # Namen ohne eine einzige Zeit werden danach wieder frei
MAX_CONNECTIONS = 40
BODY_SECONDS = 20             # so lange darf eine Anfrage höchstens zum Hochladen brauchen
GHOSTS_PER_STAGE = 10
NAME_RE = re.compile(r"[A-Z0-9ÄÖÜ](?:[A-Z0-9ÄÖÜ \-]{0,9}[A-Z0-9ÄÖÜ\-])")
KEY_RE = re.compile(r"[A-Za-z0-9_\-]{40,80}")
CODE_CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"   # ohne O/0 und I/1
CODE_LEN = 12
PASSWORD_MIN, PASSWORD_MAX = 8, 64

# Strecken und ihre Länge in Metern
STAGES = {"forstweg": 2970, "talrunde": 3165, "moorpfad": 2935, "seestrasse": 3020,
          "passstrasse": 3305, "talfahrt": 2905, "test_track": 1710}
CONDITIONS = ("sommer", "regen", "nebel", "sturm", "gewitter", "einbruch")  # Winter hat keinen Zusatz
# Strecken der Karriere in der Zeitjagd: Länge und das Wetter, das es dort gibt (aus tools/zeitjagd_daten.gd)
CAREER = {
    "k_hirschwald": (5185, "sommer regen"), "k_kaltenmoor": (5005, "regen sommer"),
    "k_adlerstieg": (5080, "sommer regen"), "k_fuchsbau": (4800, "sommer regen"),
    "k_dachsgraben": (4770, "nebel sommer"), "k_eichenhain": (5210, "sommer regen"),
    "k_muehlbach": (4960, "sommer regen"), "k_wehrbruecke": (5075, "regen sommer"),
    "k_steinmuehle": (4825, "sommer regen"), "k_hochwald": (4765, "sommer regen"),
    "k_hirschkehren": (5230, "sommer regen"), "k_gratweg": (5255, "nebel sommer"),
    "k_uferstrasse": (4950, "regen sommer"), "k_weihergrund": (4740, "sommer regen"),
    "k_talblick": (4975, "regen sommer"), "k_kornfeld": (4755, "sommer regen"),
    "k_muehlgrund": (5130, "sommer regen"), "k_lerchenhang": (5055, "sommer regen"),
    "k_teufelsgraben": (4890, "regen sommer"), "k_schlossberg": (5020, "sommer regen"),
    "k_heimatring": (4980, "sommer regen"), "k_kapstrasse": (4680, "wind sommer"), "k_windgrat": (4705, "wind regen"),
    "k_moewenfels": (4630, "sommer wind"), "k_steilufer": (4660, "sommer regen"),
    "k_abbruchkante": (4700, "regen sommer"), "k_schafweide": (4670, "wind sommer"), "k_fischmarkt": (4665, "nacht"),
    "k_containerkai": (4670, "nacht"), "k_werftstrasse": (4650, "nacht"), "k_nebelpfad": (5150, "nebel regen"),
    "k_irrlicht": (5290, "nebel sommer"), "k_torfstich": (5220, "regen nebel"), "k_badestrand": (4675, "sommer wind"),
    "k_wellenweg": (4635, "wind sommer"), "k_promenade": (4655, "sommer regen"),
    "k_wanderduene": (4855, "sommer wind"), "k_sandkuhle": (4720, "wind sommer"),
    "k_strandhafer": (4685, "sommer regen"), "k_kuestenweg": (4710, "wind regen"), "k_dammflut": (4875, "regen wind"),
    "k_hafenrunde": (4515, "nacht"), "k_sonnenalm": (4945, "sommer regen"), "k_kuhglocke": (4920, "regen sommer"),
    "k_heuweg": (4975, "sommer wind"), "k_talabtrieb": (4980, "nebel sommer"), "k_uferpfad": (4920, "sommer regen"),
    "k_staumauer": (4945, "wind sommer"), "k_wildbach": (4905, "regen nebel"), "k_druckstollen": (4905, "nacht"),
    "k_schotterwerk": (4800, "sommer wind"), "k_adlerhorst": (4895, "wind regen"),
    "k_sprengplatz": (4840, "regen sommer"), "k_geroellhalde": (4850, "nebel regen"),
    "k_wolfsklamm": (4955, "sommer regen"), "k_felsentor": (4970, "regen sommer"),
    "k_teufelsbruecke": (4800, "nebel sommer"), "k_tropfstein": (4770, "nacht"),
    "k_sonnenjoch": (5055, "sommer wind"), "k_talwaerts": (4935, "regen sommer"),
    "k_wetterjoch": (4860, "nebel winter"), "k_eisjoch": (4875, "winter"), "k_lawinenhang": (4900, "winter nebel"),
    "k_almrausch": (4900, "sommer regen"), "k_steinschlag": (4805, "wind regen"),
    "k_hoellental": (4955, "regen nebel"), "k_koenigspass": (4965, "winter"), "k_talsperre": (4905, "nacht"),
    "k_anglerpfad": (4915, "klar winter"), "k_dorfstrasse": (5180, "abend klar"),
    "k_fichtenweg": (4840, "winter klar"), "k_rentierpfad": (4900, "klar wehen"), "k_eisloch": (4800, "klar abend"),
    "k_polarnacht": (4950, "polar"), "k_sternsee": (5100, "polar"), "k_mondeis": (4935, "abend polar"),
    "k_feuernacht": (4780, "polar"), "k_nordlicht": (4865, "polar"), "k_blankeis": (5115, "klar winter"),
    "k_spiegelsee": (4880, "winter klar"), "k_gletschertor": (4940, "klar abend"), "k_eiskante": (4910, "wehen klar"),
    "k_tausendseen": (5155, "abend polar"), "k_schneewand": (4750, "wehen winter"), "k_weissewand": (4670, "wehen"),
    "k_feuerberg": (4970, "abend winter"), "k_aschepfad": (4780, "winter wehen"),
    "k_sturmgrat": (5080, "wehen winter"), "k_polarkreis": (5190, "klar winter"), "k_packeis": (4830, "winter wehen"),
    "k_eishoehle": (5055, "klar wehen"), "k_dampfquelle": (4725, "abend winter"), "k_eisrunde": (5132, "polar"),
    "k_feuereis": (4875, "wehen"), "k_palmengarten": (5115, "hitze abendrot"),
    "k_kamelpfad": (5065, "hitze sandsturm"), "k_lehmgassen": (5025, "abendrot hitze"),
    "k_datteltal": (4960, "hitze abendrot"), "k_brunnenweg": (4810, "sandsturm hitze"),
    "k_nachtbasar": (4885, "sternnacht"), "k_rotstein": (5015, "hitze abendrot"),
    "k_geierschlucht": (4900, "abendrot hitze"), "k_steinmeer": (4670, "sandsturm hitze"),
    "k_felsnadel": (5160, "hitze sandsturm"), "k_schlangenpass": (4680, "sternnacht"),
    "k_rotestor": (4975, "abendrot hitze"), "k_salzkruste": (5425, "hitze abendrot"),
    "k_weissesmeer": (5360, "hitze sandsturm"), "k_luftspiegel": (5210, "hitze"),
    "k_salzstrasse": (5100, "abendrot sternnacht"), "k_flirrgrund": (5195, "sandsturm hitze"),
    "k_horizont": (5000, "abendrot hitze"), "k_gelbewand": (5120, "sandsturm hitze"),
    "k_sphinx": (4935, "hitze sandsturm"), "k_sandteufel": (5045, "sandsturm abendrot"),
    "k_saeulengang": (4660, "abendrot sandsturm"), "k_duenenkamm": (5260, "hitze sandsturm"),
    "k_stadtimsand": (5075, "sandsturm"), "k_aufbruch": (4830, "hitze abendrot"),
    "k_rotewand": (4920, "abendrot hitze"), "k_weisseebene": (5395, "hitze sandsturm"),
    "k_duenental": (5185, "hitze sandsturm"), "k_oasennacht": (4945, "sternnacht"),
    "k_koenigsgrab": (4690, "sandsturm hitze"), "k_durchquerung": (8975, "hitze"),
    "k_wuestennacht": (4925, "nachtsturm"),
}
# Drift-Modus: Meter über alle Runden. Hier zählen Punkte, je mehr desto besser. In der Datenbank stehen sie mit Minus
# davor bei time_ms: So sortiert, begrenzt und löscht dieselbe Tabelle alles, ohne Umbau.
DRIFT = {"d_ring": 2794, "d_hafen": 2300, "d_kirsch": 2601}
DRIFT_POINTS = 120            # mehr Punkte je Meter gibt das Spiel nicht her
RALLIES = ("rallye_1", "rallye_1_hart")   # hart = dieselben Etappen mit Hardcore-Regeln, eigene Liste
RALLY_LEGS = ("forstweg", "moorpfad", "seestrasse", "talrunde", "talfahrt", "passstrasse")
DAILY_RE = re.compile(r"daily1_(\d{4})(\d\d)(\d\d)")
DAILY_MIN = 2500

TICK_RATE = 120
SAMPLE_TICKS = 4
MAX_STEP = 3.0                # m je Ghost-Bild (30 Hz), das sind 324 km/h
MAX_MEAN_SPEED = 45.0         # m/s im Schnitt
RESET_PENALTY_MS = 5000


class Refused(Exception):
    def __init__(self, status, error):
        super().__init__(error)
        self.status, self.error = status, error


def digest(s):
    return hashlib.sha256(s.encode()).hexdigest()


def clean_name(v):
    if not isinstance(v, str) or not NAME_RE.fullmatch(v):
        raise Refused(400, "bad_name")
    return v


def clean_code(v):
    if not isinstance(v, str) or len(v) > 40:
        raise Refused(400, "bad_code")
    return v.upper().replace("-", "").replace(" ", "")


def clean_key(v):
    if not isinstance(v, str) or not KEY_RE.fullmatch(v):
        raise Refused(400, "bad_key")
    return v


def clean_password(v):
    """Groß und klein ist egal: Das Buchstabenfeld am Controller kennt nur große."""
    v = unicodedata.normalize("NFKC", v).upper() if isinstance(v, str) and len(v) <= PASSWORD_MAX else ""
    if not PASSWORD_MIN <= len(v) or not v.isprintable():
        raise Refused(400, "bad_password")
    return v


hashing = threading.Lock()   # scrypt braucht 16 MB, deshalb einer nach dem anderen


def scrypt(password, salt):
    with hashing:
        return hashlib.scrypt(password.encode(), salt=salt, n=2 ** 14, r=8, p=1, dklen=32)


def seal(password):
    salt = secrets.token_bytes(16)
    return salt.hex() + "$" + scrypt(password, salt).hex()


def opens(password, sealed):
    salt, _, want = sealed.partition("$")
    return hmac.compare_digest(scrypt(password, bytes.fromhex(salt)).hex(), want)


NOBODY = "00" * 16 + "$" + "00" * 32   # unbekannter Name: genauso lange rechnen, damit man nichts merkt


def new_code():
    return "".join(secrets.choice(CODE_CHARS) for _ in range(CODE_LEN))


def number(v):
    """Endliche Zahl in vernünftiger Größe. Der Vergleich zuerst: isfinite() scheitert an riesigen ganzen Zahlen."""
    return isinstance(v, (int, float)) and not isinstance(v, bool) and -1e12 < v < 1e12 and math.isfinite(v)


def whole(v, low, high):
    """Ganze Zahl; JSON aus Godot schreibt sie manchmal als 5000.0."""
    if not number(v) or v != int(v) or not low <= v <= high:
        raise Refused(400, "bad_run")
    return int(v)


def stage_length(stage, today=None):
    """Länge einer bekannten Strecke. today gesetzt = es soll eingereicht werden."""
    if not isinstance(stage, str) or len(stage) > 40:
        raise Refused(400, "bad_stage")
    if stage in RALLIES:
        return sum(STAGES[s] for s in RALLY_LEGS)
    if stage in DRIFT:
        return DRIFT[stage]
    m = DAILY_RE.fullmatch(stage)
    if m:
        try:
            day = dt.date(*map(int, m.groups()))
        except ValueError:
            raise Refused(400, "bad_stage") from None
        if today and abs((day - today).days) > 1:
            raise Refused(400, "day_over")
        return DAILY_MIN
    if stage.startswith("k_"):
        name, extra, cond = stage[2:].partition("_")
        length, weather = CAREER.get("k_" + name, (0, ""))
        if (cond if extra else "winter") not in weather.split() or cond == "winter":   # Winter hat keinen Zusatz
            raise Refused(400, "bad_stage")
        return length
    base, _, cond = stage.rpartition("_")
    name = base if cond in CONDITIONS else stage
    if name not in STAGES:
        raise Refused(400, "bad_stage")
    return STAGES[name]


def check_ghost(ghost, driven_ms, penalty_ms, length):
    """Passen Zeit, Strafen und Spur zusammen? Gibt die Spur gepackt zurück."""
    if not isinstance(ghost, dict) or not isinstance(ghost.get("samples"), list):
        raise Refused(400, "bad_ghost")
    ticks = whole(ghost.get("ticks"), 1, TICK_RATE * 3600)
    samples = ghost["samples"]
    if abs(ticks * 1000 / TICK_RATE - driven_ms) > 20 or abs(len(samples) - (ticks // SAMPLE_TICKS + 1)) > 2:
        raise Refused(400, "ghost_mismatch")
    path, jumps, prev, rows = 0.0, 0, None, []
    for s in samples:
        if not isinstance(s, list) or len(s) != 10:
            raise Refused(400, "bad_ghost")
        for v in s:
            if not number(v) or abs(v) > 1e6:
                raise Refused(400, "bad_ghost")
        if prev is not None:
            step = math.dist(prev, s[:3])
            if step > MAX_STEP:
                jumps += 1
            else:
                path += step
        prev = s[:3]
        rows.append(s)
    if jumps * RESET_PENALTY_MS > penalty_ms or path < length * 0.75:
        raise Refused(400, "ghost_mismatch")
    return gzip.compress(json.dumps({"ticks": ticks, "sample_ticks": SAMPLE_TICKS, "samples": rows},
                                    separators=(",", ":")).encode(), 6)


def check_rally(run, total_ms):
    legs, service = run.get("legs"), run.get("service_ms")
    if not isinstance(legs, list) or len(legs) != len(RALLY_LEGS) or not isinstance(service, list) or len(service) > 2:
        raise Refused(400, "bad_run")
    total = sum(whole(s, 0, 3_600_000) for s in service)
    for leg, stage in zip(legs, RALLY_LEGS):
        if not isinstance(leg, dict):
            raise Refused(400, "bad_run")
        ms = whole(leg.get("ms"), 1, 3_600_000)
        if ms < STAGES[stage] / MAX_MEAN_SPEED * 1000:
            raise Refused(400, "too_fast")
        total += ms
    if total != total_ms:
        raise Refused(400, "bad_run")


def check_drift(run, length):
    """Punkte eines Drift-Laufs, soweit sie überhaupt möglich sind"""
    points = whole(run.get("points"), 1, length * DRIFT_POINTS)
    whole(run.get("time_ms"), int(length / MAX_MEAN_SPEED * 1000), 6 * 3_600_000)
    return points


def value(stage, stored):
    """Was die Spieler sehen: Zeit in ms, beim Driften Punkte"""
    return {"points": -stored} if stage in DRIFT else {"time_ms": stored}


class Limiter:
    """Höchstens n Treffer je Fenster und Schlüssel, nur im Arbeitsspeicher."""

    def __init__(self):
        self.hits, self.lock, self.swept = {}, threading.Lock(), 0.0

    def check(self, kind, who, n, window):
        now = time.monotonic()
        with self.lock:
            if now - self.swept > 60:
                self.hits = {k: v for k, v in self.hits.items() if v[1] > now}
                self.swept = now
            count, until = self.hits.get((kind, who), (0, now + window))
            if until <= now:
                count, until = 0, now + window
            self.hits[(kind, who)] = (count + 1, until)
            if count >= n:
                raise Refused(429, "slow_down")


class Store:
    def __init__(self, path):
        self.lock = threading.RLock()
        self.db = sqlite3.connect(path, check_same_thread=False)
        self.db.executescript("""
            PRAGMA journal_mode = WAL;
            PRAGMA foreign_keys = ON;
            PRAGMA secure_delete = ON;
            CREATE TABLE IF NOT EXISTS players (
                id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE, code TEXT NOT NULL UNIQUE, created TEXT NOT NULL);
            CREATE TABLE IF NOT EXISTS keys (
                hash TEXT PRIMARY KEY, player INTEGER NOT NULL REFERENCES players ON DELETE CASCADE);
            CREATE TABLE IF NOT EXISTS runs (
                stage TEXT NOT NULL, player INTEGER NOT NULL REFERENCES players ON DELETE CASCADE,
                time_ms INTEGER NOT NULL, penalty_ms INTEGER NOT NULL, assisted INTEGER NOT NULL,
                created TEXT NOT NULL, ghost BLOB, PRIMARY KEY (stage, player));
            CREATE INDEX IF NOT EXISTS runs_order ON runs (stage, time_ms, created);
        """)
        if "password" not in [c[1] for c in self.db.execute("PRAGMA table_info(players)")]:
            with self.db:
                self.db.execute("ALTER TABLE players ADD COLUMN password TEXT")   # leer = Konto aus Testversion 2

    def _add_key(self, player, key):
        self.db.execute("INSERT OR IGNORE INTO keys VALUES (?, ?)", (digest(key), player))
        # Höchstens fünf PCs je Name, der älteste fliegt raus
        self.db.execute("DELETE FROM keys WHERE player = ? AND rowid NOT IN "
                        "(SELECT rowid FROM keys WHERE player = ? ORDER BY rowid DESC LIMIT 5)", (player, player))

    def register(self, name, key, password=None):
        """Den Schlüssel erzeugt das Spiel. Geht die Antwort verloren, meldet es sich mit demselben
        noch einmal an und bekommt seinen Namen statt "vergeben". Ohne Passwort (Testversion 2) gibt es einen Code."""
        code = new_code()
        sealed = seal(password) if password else None
        out = {"name": name, "password": True} if password else {"name": name, "code": code}
        with self.lock, self.db:
            mine = self.db.execute("SELECT id, name FROM players JOIN keys ON player = id WHERE hash = ?", (digest(key),)).fetchone()
            if mine:
                try:
                    self.db.execute("UPDATE players SET name = ?, code = ?, password = coalesce(?, password) WHERE id = ?",
                                    (name, digest(code), sealed, mine[0]))
                except sqlite3.IntegrityError:
                    raise Refused(409, "name_taken") from None
                return out
            unused = (dt.datetime.now(dt.timezone.utc) - dt.timedelta(days=UNUSED_DAYS)).isoformat(timespec="milliseconds")
            self.db.execute("DELETE FROM players WHERE created < ? AND id NOT IN (SELECT player FROM runs)", (unused,))
            if self.db.execute("SELECT count(*) FROM players").fetchone()[0] >= MAX_PLAYERS:
                raise Refused(503, "full")
            try:
                cur = self.db.execute("INSERT INTO players (name, code, created, password) VALUES (?, ?, ?, ?)",
                                      (name, digest(code), now_iso(), sealed))
            except sqlite3.IntegrityError:
                raise Refused(409, "name_taken") from None
            self._add_key(cur.lastrowid, key)
            return out

    def login(self, name, password, key):
        with self.lock:
            row = self.db.execute("SELECT id, password, code FROM players WHERE name = ?", (name,)).fetchone()
        # Gerechnet wird außerhalb der Sperre, die anderen sollen nicht warten
        good = opens(password, row[1] if row and row[1] else NOBODY)
        if row and not row[1]:
            good = hmac.compare_digest(digest(clean_code(password)), row[2])   # Testversion 2: der Code gilt als Passwort
        if not good:
            raise Refused(403, "bad_login")
        with self.lock, self.db:
            now = self.db.execute("SELECT password, code FROM players WHERE id = ?", (row[0],)).fetchone()
            if now != row[1:]:
                raise Refused(403, "bad_login")   # gerade eben geändert oder gelöscht
            if self.db.execute("SELECT 1 FROM keys WHERE hash = ? AND player <> ?", (digest(key), row[0])).fetchone():
                raise Refused(400, "bad_key")
            self._add_key(row[0], key)
        return {"name": name, "password": bool(row[1])}

    def set_password(self, player, password, key):
        """Meldet alle anderen PCs ab; ein Code aus Testversion 2 gilt danach nicht mehr."""
        sealed = seal(password)
        with self.lock, self.db:
            self.db.execute("UPDATE players SET password = ?, code = ? WHERE id = ?", (sealed, digest(new_code()), player))
            self.db.execute("DELETE FROM keys WHERE player = ? AND hash <> ?", (player, digest(key)))
        return {"password": True}

    def logout(self, key):
        with self.lock, self.db:
            self.db.execute("DELETE FROM keys WHERE hash = ?", (digest(key),))
        return {"ok": True}

    def recover(self, code, key):
        with self.lock, self.db:
            row = self.db.execute("SELECT id, name FROM players WHERE code = ?", (digest(code),)).fetchone()
            if not row:
                raise Refused(404, "bad_code")
            if self.db.execute("SELECT 1 FROM keys WHERE hash = ? AND player <> ?", (digest(key), row[0])).fetchone():
                raise Refused(400, "bad_key")
            self._add_key(row[0], key)
            return {"name": row[1]}

    def player(self, key):
        with self.lock:
            row = self.db.execute("SELECT player FROM keys WHERE hash = ?", (digest(key),)).fetchone() if key else None
        if not row:
            raise Refused(401, "bad_key")
        return row[0]

    def name(self, player):
        with self.lock:
            row = self.db.execute("SELECT name FROM players WHERE id = ?", (player,)).fetchone()
        return row[0] if row else ""

    def rename(self, player, name):
        with self.lock, self.db:
            try:
                self.db.execute("UPDATE players SET name = ? WHERE id = ?", (name, player))
            except sqlite3.IntegrityError:
                raise Refused(409, "name_taken") from None
        return {"name": name}

    def delete(self, player):
        with self.lock, self.db:
            self.db.execute("DELETE FROM players WHERE id = ?", (player,))
        return {"deleted": True}

    def submit(self, player, stage, time_ms, penalty_ms, assisted, ghost):
        with self.lock, self.db:
            old = self.db.execute("SELECT time_ms FROM runs WHERE stage = ? AND player = ?", (stage, player)).fetchone()
            if not old or time_ms < old[0]:
                self.db.execute("INSERT OR REPLACE INTO runs VALUES (?, ?, ?, ?, ?, ?, ?)",
                                (stage, player, time_ms, penalty_ms, int(assisted), now_iso(), ghost))
                # Ghosts nur für die Besten, bei Tagesstrecken nur solange sie laufen
                self.db.execute("UPDATE runs SET ghost = NULL WHERE stage = ? AND ghost IS NOT NULL AND player NOT IN "
                                "(SELECT player FROM runs WHERE stage = ? ORDER BY time_ms, created LIMIT ?)",
                                (stage, stage, GHOSTS_PER_STAGE))
                limit = "daily1_" + (utc_today() - dt.timedelta(days=2)).strftime("%Y%m%d")
                self.db.execute("UPDATE runs SET ghost = NULL WHERE stage >= 'daily1_' AND stage < ? AND ghost IS NOT NULL", (limit,))
            return self._standing(player, stage)

    def _standing(self, player, stage):
        total = self.db.execute("SELECT count(*) FROM runs WHERE stage = ?", (stage,)).fetchone()[0]
        me = self.db.execute("SELECT time_ms, created FROM runs WHERE stage = ? AND player = ?", (stage, player)).fetchone()
        place = None
        if me:
            place = 1 + self.db.execute("SELECT count(*) FROM runs WHERE stage = ? AND (time_ms < ? OR time_ms = ? AND created < ?)",
                                        (stage, me[0], me[0], me[1])).fetchone()[0]
        return {"place": place, "total": total, **(value(stage, me[0]) if me else {"time_ms": None})}

    def ghost(self, stage, name):
        """Die Spur, gepackt wie gespeichert. Nur die Besten je Strecke haben eine."""
        with self.lock:
            row = self.db.execute("SELECT ghost FROM runs JOIN players ON players.id = player WHERE stage = ? AND name = ?",
                                  (stage, name)).fetchone()
        if not row or not row[0]:
            raise Refused(404, "no_ghost")
        return row[0]

    def board(self, stage, player):
        with self.lock:
            rows = self.db.execute("SELECT name, time_ms, penalty_ms, assisted, runs.created, player FROM runs "
                                   "JOIN players ON players.id = player WHERE stage = ? ORDER BY time_ms, runs.created LIMIT 10",
                                   (stage,)).fetchall()
            out = {"stage": stage, "entries": [
                {"name": r[0], **value(stage, r[1]), "penalty_ms": r[2], "assisted": bool(r[3]), "date": r[4], "me": r[5] == player}
                for r in rows]}
            out.update(self._standing(player, stage))
        return out


def utc_today():
    return dt.datetime.now(dt.timezone.utc).date()


def now_iso():
    return dt.datetime.now(dt.timezone.utc).isoformat(timespec="milliseconds")


class Handler(BaseHTTPRequestHandler):
    server_version, sys_version = "GroupP", ""
    protocol_version = "HTTP/1.0"   # nach jeder Antwort auflegen: ruhende Verbindungen sollen keinen Platz belegen
    timeout = 5                     # s ohne ein einziges Byte
    store: Store
    limiter: Limiter
    trust_proxy = False
    heavy = threading.Lock()   # nur ein Lauf wird gleichzeitig entpackt und geprüft, das deckelt den Speicher

    def log_message(self, *_):
        pass   # keine IP-Adressen in Protokollen

    def ip(self):
        ip = self.client_address[0]
        if self.trust_proxy:
            # Den letzten Eintrag hat der eigene Proxy angehängt, alles davor kann erfunden sein
            ip = self.headers.get("X-Forwarded-For", "").split(",")[-1].strip() or ip
        try:
            addr = ipaddress.ip_address(ip)
        except ValueError:
            return ip[:60]
        # Ein IPv6-Anschluss hat unzählige Adressen, gezählt wird deshalb das /64-Netz
        return str(addr) if addr.version == 4 else str(ipaddress.ip_network((addr, 64), strict=False))

    def read_raw(self):
        try:
            size = int(self.headers.get("Content-Length", ""))
        except ValueError:
            raise Refused(411, "no_length") from None
        if not 0 <= size <= MAX_BODY:
            raise Refused(413, "too_big")
        raw, until = bytearray(), time.monotonic() + BODY_SECONDS
        while len(raw) < size:
            part = self.rfile.read1(min(65536, size - len(raw)))
            if not part or time.monotonic() > until:
                raise TimeoutError
            raw += part
        raw = bytes(raw)
        self.unread = False
        return raw

    def body(self, raw=None):
        raw = self.read_raw() if raw is None else raw
        try:
            if self.headers.get("Content-Encoding") == "gzip":
                d = zlib.decompressobj(31)
                raw = d.decompress(raw, MAX_JSON)
                if d.unconsumed_tail or not d.eof:
                    raise Refused(413, "too_big")
            data = json.loads(raw)
        except (ValueError, zlib.error, RecursionError):
            raise Refused(400, "bad_json") from None
        if not isinstance(data, dict):
            raise Refused(400, "bad_json")
        return data

    def key(self):
        kind, _, key = self.headers.get("Authorization", "").partition(" ")
        return key if kind == "Bearer" and len(key) < 100 else ""

    @staticmethod
    def not_the_name(password, name):
        if password == name:
            raise Refused(400, "bad_password")

    def route(self):
        url = urlsplit(self.path)
        what = (self.command, url.path)
        ip = self.ip()
        self.limiter.check("all", ip, 240, 60)
        if what == ("GET", "/v1/health"):
            return {"ok": True}
        if what == ("GET", "/v1/board"):
            stage = parse_qs(url.query).get("stage", [""])[0]
            stage_length(stage)
            return self.store.board(stage, self.store.player(self.key()) if self.key() else -1)
        if what == ("GET", "/v1/ghost"):
            player = self.store.player(self.key())
            self.limiter.check("ghosts", player, 300, 3600)
            query = parse_qs(url.query)
            stage = query.get("stage", [""])[0]
            stage_length(stage)
            return self.store.ghost(stage, clean_name(query.get("name", [""])[0]))
        if what == ("POST", "/v1/register"):
            data = self.body()
            name, key = clean_name(data.get("name")), clean_key(data.get("key"))
            password = clean_password(data["password"]) if "password" in data else None
            self.not_the_name(password, name)
            self.limiter.check("register", ip, 20, 3600)
            self.limiter.check("register_day", ip, 40, 86400)
            self.limiter.check("register_all", "", MAX_NEW_PER_DAY, 86400)
            return self.store.register(name, key, password)
        if what == ("POST", "/v1/login"):
            data = self.body()
            name, password, key = clean_name(data.get("name")), clean_password(data.get("password")), clean_key(data.get("key"))
            self.limiter.check("login", ip, 20, 3600)
            self.limiter.check("login_name", name, 40, 3600)
            return self.store.login(name, password, key)
        if what == ("POST", "/v1/password"):
            player = self.store.player(self.key())
            self.limiter.check("password", player, 10, 3600)
            password = clean_password(self.body().get("password"))
            self.not_the_name(password, self.store.name(player))
            return self.store.set_password(player, password, self.key())
        if what == ("POST", "/v1/logout"):
            self.body()
            self.store.player(self.key())
            return self.store.logout(self.key())
        if what == ("POST", "/v1/recover"):
            data = self.body()
            code, key = clean_code(data.get("code")), clean_key(data.get("key"))
            self.limiter.check("recover", ip, 10, 3600)
            return self.store.recover(code, key)
        if what == ("POST", "/v1/name"):
            player = self.store.player(self.key())
            self.limiter.check("name", player, 10, 3600)
            return self.store.rename(player, clean_name(self.body().get("name")))
        if what == ("POST", "/v1/delete"):
            self.body()
            return self.store.delete(self.store.player(self.key()))
        if what == ("POST", "/v1/runs"):
            player = self.store.player(self.key())
            self.limiter.check("runs", player, 120, 3600)
            raw = self.read_raw()   # langsame Leitungen warten hier, nicht in der Sperre
            with self.heavy:
                return self.submit(player, self.body(raw))
        raise Refused(404, "not_found")

    def submit(self, player, run):
        stage = run.get("stage")
        length = stage_length(stage, utc_today())
        assisted = run.get("assisted") is not False
        if stage in DRIFT:
            return self.store.submit(player, stage, -check_drift(run, length), 0, assisted, None)
        time_ms = whole(run.get("time_ms"), 1, 6 * 3_600_000)
        penalty_ms = whole(run.get("penalty_ms"), 0, time_ms - 1)
        ghost = None
        if stage in RALLIES:
            check_rally(run, time_ms)
        else:
            if time_ms - penalty_ms < length / MAX_MEAN_SPEED * 1000:
                raise Refused(400, "too_fast")
            ghost = check_ghost(run.get("ghost"), time_ms - penalty_ms, penalty_ms, length)
        return self.store.submit(player, stage, time_ms, penalty_ms, assisted, ghost)

    def handle_any(self):
        self.unread = self.command == "POST"
        try:
            status, out = 200, self.route()
        except Refused as e:
            status, out = e.status, {"error": e.error}
        except (TimeoutError, ConnectionError):
            self.close_connection = True
            return
        except Exception as e:  # nie Interna nach außen geben
            print("Fehler:", type(e).__name__, e, file=sys.stderr, flush=True)
            status, out = 500, {"error": "server"}
        packed = isinstance(out, bytes)   # Ghosts liegen schon als gzip in der Datenbank
        data = out if packed else json.dumps(out, ensure_ascii=False).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        if packed:
            self.send_header("Content-Encoding", "gzip")
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        if self.unread:   # Rest der Anfrage ungelesen: Verbindung nicht weiterverwenden
            self.send_header("Connection", "close")
            self.close_connection = True
        self.end_headers()
        self.wfile.write(data)

    do_GET = do_POST = handle_any


class Server(ThreadingHTTPServer):
    daemon_threads = True
    request_queue_size = 64

    def __init__(self, *args):
        self.slots = threading.BoundedSemaphore(MAX_CONNECTIONS)
        super().__init__(*args)

    def process_request(self, request, client_address):
        if not self.slots.acquire(timeout=5):
            self.shutdown_request(request)
            return
        try:
            super().process_request(request, client_address)
        except RuntimeError:   # kein Thread mehr frei
            self.slots.release()
            self.shutdown_request(request)

    def process_request_thread(self, request, client_address):
        try:
            super().process_request_thread(request, client_address)
        finally:
            self.slots.release()

    def handle_error(self, request, client_address):
        pass


def make_server(host, port, db, trust_proxy=False):
    handler = type("Bound", (Handler,), {"store": Store(db), "limiter": Limiter(), "trust_proxy": trust_proxy})
    return Server((host, port), handler)


if __name__ == "__main__":
    db_path = os.environ.get("DB", "bestenliste.db")
    if sys.argv[1:2] == ["--delete"]:
        s = Store(db_path)
        with s.db:
            print("Gelöscht:", s.db.execute("DELETE FROM players WHERE name = ?", (sys.argv[2].upper(),)).rowcount)
        sys.exit()
    if sys.argv[1:2] == ["--password"]:
        s, new = Store(db_path), new_code()
        with s.db:
            who = sys.argv[2].upper()
            n = s.db.execute("UPDATE players SET password = ?, code = ? WHERE name = ?", (seal(new), digest(new_code()), who)).rowcount
            # Vielleicht war jemand Fremdes angemeldet: Danach gilt nur noch das neue Passwort
            s.db.execute("DELETE FROM keys WHERE player = (SELECT id FROM players WHERE name = ?)", (who,))
        print("Neues Passwort: " + new if n else "Den Namen gibt es nicht.")
        sys.exit()
    srv = make_server(os.environ.get("HOST", "127.0.0.1"), int(os.environ.get("PORT", "8787")), db_path,
                      os.environ.get("TRUST_PROXY") == "1")
    print("Bestenliste läuft auf Port", srv.server_address[1], flush=True)
    srv.serve_forever()

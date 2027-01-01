"""python server/test_server.py"""
import datetime as dt
import gzip
import http.client
import json
import os
import secrets
import socket
import sqlite3
import subprocess
import sys
import tempfile
import threading
import time
import tracemalloc
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import server as S  # noqa: E402


K = "k" * 43


def ghost(ms, length=3000, jumps=0):
    ticks = round(ms * 120 / 1000)
    n = ticks // 4 + 1
    rows, x = [], 0.0
    for i in range(n):
        rows.append([x, 0.0, 0.0, 0, 0, 0, 1, 0, 0, 0])
        x += length / (n - 1)
        if jumps and i % (n // (jumps + 1)) == 0 and i:
            x -= 10
            jumps -= 1
    return {"ticks": ticks, "samples": rows}


def run(ms=140000, pen=0, stage="forstweg", **kw):
    out = {"stage": stage, "time_ms": ms, "penalty_ms": pen, "assisted": True, "ghost": ghost(ms - pen)}
    out.update(kw)
    return out


class Case(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.db = os.path.join(self.dir.name, "t.db")
        self.srv = S.make_server("127.0.0.1", 0, self.db)
        threading.Thread(target=self.srv.serve_forever, args=(0.02,), daemon=True).start()

    def tearDown(self):
        self.srv.shutdown()
        self.srv.server_close()
        self.store.db.close()
        self.dir.cleanup()

    @property
    def store(self):
        return self.srv.RequestHandlerClass.store

    def raw(self, method, path, body=None, headers=None):
        c = http.client.HTTPConnection("127.0.0.1", self.srv.server_address[1], timeout=60)
        c.request(method, path, body, headers or {})
        r = c.getresponse()
        out = r.status, json.loads(r.read())
        c.close()
        return out

    def post(self, path, data, key="", packed=True):
        body = json.dumps(data).encode()
        h = {"Authorization": "Bearer " + key} if key else {}
        if packed:
            body, h["Content-Encoding"] = gzip.compress(body), "gzip"
        return self.raw("POST", path, body, h)

    def join(self, name):
        key = secrets.token_urlsafe(32)
        status, out = self.post("/v1/register", {"name": name, "key": key})
        self.assertEqual(status, 200, out)
        return {**out, "key": key}

    def test_lost_answer(self):
        a = self.join("ANNA")
        self.join("BEN")
        status, again = self.post("/v1/register", {"name": "ANNA", "key": a["key"]})
        self.assertEqual(status, 200)
        self.assertEqual(self.post("/v1/recover", {"code": a["code"], "key": K})[0], 404)   # alter Code gilt nicht mehr
        self.assertEqual(self.post("/v1/recover", {"code": again["code"], "key": K}), (200, {"name": "ANNA"}))
        self.assertEqual(self.post("/v1/register", {"name": "BEN", "key": a["key"]})[0], 409)
        self.assertEqual(self.post("/v1/register", {"name": "CARO", "key": "kurz"})[0], 400)
        self.assertEqual(self.store.db.execute("SELECT count(*) FROM players").fetchone()[0], 2)

    def test_name_belongs_to_first(self):
        a = self.join("JÖRG R")
        self.assertEqual(len(a["code"]), 12)
        self.assertEqual(self.post("/v1/register", {"name": "JÖRG R", "key": K}), (409, {"error": "name_taken"}))
        for bad in ["", " A", "A ", "ab", "A" * 12, "A<B", "X\n", None, 5, "A"]:
            self.assertEqual(self.post("/v1/register", {"name": bad, "key": K})[1], {"error": "bad_name"}, bad)

    def test_recover_and_rename(self):
        a, b = self.join("ANNA"), self.join("BEN")
        code = a["code"].lower()
        out = self.post("/v1/recover", {"code": code[:4] + "-" + code[4:8] + "-" + code[8:], "key": K})[1]
        self.assertEqual(out["name"], "ANNA")
        self.assertEqual(self.post("/v1/recover", {"code": code, "key": b["key"]})[0], 400)
        out["key"] = K
        self.assertEqual(self.post("/v1/name", {"name": "BEN"}, out["key"])[0], 409)
        self.assertEqual(self.post("/v1/name", {"name": "CARO"}, a["key"]), (200, {"name": "CARO"}))
        self.assertEqual(self.post("/v1/recover", {"code": "AAAABBBBCCCC", "key": K})[0], 404)
        self.assertEqual(self.post("/v1/name", {"name": "X1"}, "falsch")[0], 401)
        self.assertTrue(b["key"])

    def test_password(self):
        k = [secrets.token_hex(32) for _ in range(6)]
        new = lambda name, pw, key: self.post("/v1/register", {"name": name, "key": key, "password": pw})  # noqa: E731
        login = lambda name, pw, key: self.post("/v1/login", {"name": name, "key": key, "password": pw})  # noqa: E731
        self.assertEqual(new("ANNA", "Schöne Kurve!", k[0]), (200, {"name": "ANNA", "password": True}))
        self.assertEqual(new("ANNA", "Schöne Kurve!", k[0])[0], 200)     # Antwort verloren, noch mal
        self.assertEqual(new("ANNA", "etwas anderes", k[1])[0], 409)
        for bad in ["", "kurz123", None, 5, "x" * 65, "zeile\numbruch", ["a"] * 9]:
            self.assertEqual(new("BEN", bad, k[1]), (400, {"error": "bad_password"}), bad)
        self.assertEqual(new("BEN SCHMIDT"[:11], "ben schmidt", k[1])[1], {"error": "bad_password"})
        self.assertEqual(new("BEN", "ben-ben-ben", k[1])[0], 200)
        self.assertEqual(login("ANNA", "SCHÖNE KURVE!", k[2]), (200, {"name": "ANNA", "password": True}))
        for name, pw in [("ANNA", "falsch falsch"), ("BEN", "schöne kurve!"), ("NIEMAND", "schöne kurve!")]:
            self.assertEqual(login(name, pw, k[3]), (403, {"error": "bad_login"}))
        self.assertEqual(login("ANNA", "schöne kurve!", k[1])[0], 400)   # Schlüssel gehört Ben
        self.assertEqual(self.post("/v1/runs", run(), k[2])[0], 200)     # beide PCs gelten
        self.assertEqual(self.post("/v1/name", {"name": "ANNE"}, k[0])[0], 200)
        # Ändern meldet die anderen PCs ab, Abmelden nur den eigenen
        self.assertEqual(self.post("/v1/password", {"password": "anne"}, k[0])[0], 400)
        self.assertEqual(self.post("/v1/password", {"password": "neues passwort"}, "x" * 43)[0], 401)
        self.assertEqual(self.post("/v1/password", {"password": "neues passwort"}, k[0])[0], 200)
        self.assertEqual(self.post("/v1/runs", run(), k[2])[0], 401)
        self.assertEqual([login("ANNE", "schöne kurve!", k[4])[0], login("ANNE", "Neues Passwort", k[4])[0]], [403, 200])
        self.assertEqual(self.post("/v1/logout", {}, k[0])[0], 200)
        self.assertEqual([self.post("/v1/name", {"name": "ANNE"}, x)[0] for x in (k[0], k[4])], [401, 200])

    def test_old_account_gets_password(self):
        a = self.join("ANNA")
        code = a["code"][:4] + "-" + a["code"][4:].lower()
        login = lambda pw: self.post("/v1/login", {"name": "ANNA", "key": secrets.token_hex(32), "password": pw})  # noqa: E731
        self.assertEqual(login(code), (200, {"name": "ANNA", "password": False}))
        self.assertEqual(login("AAAABBBBCCCC")[0], 403)
        self.assertEqual(self.post("/v1/password", {"password": "kurvenkönig"}, a["key"]), (200, {"password": True}))
        self.assertEqual([login(code)[0], login("Kurvenkönig")[0]], [403, 200])
        self.assertEqual(self.post("/v1/recover", {"code": a["code"], "key": K})[0], 404)

    def test_old_database(self):
        """Datei aus der Zeit vor den Passwörtern: Namen und Zeiten bleiben."""
        path = os.path.join(self.dir.name, "alt.db")
        db = sqlite3.connect(path)
        db.executescript("""
            CREATE TABLE players (id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE, code TEXT NOT NULL UNIQUE, created TEXT NOT NULL);
            CREATE TABLE keys (hash TEXT PRIMARY KEY, player INTEGER NOT NULL REFERENCES players ON DELETE CASCADE);
            CREATE TABLE runs (stage TEXT NOT NULL, player INTEGER NOT NULL REFERENCES players ON DELETE CASCADE,
                time_ms INTEGER NOT NULL, penalty_ms INTEGER NOT NULL, assisted INTEGER NOT NULL,
                created TEXT NOT NULL, ghost BLOB, PRIMARY KEY (stage, player));""")
        db.execute("INSERT INTO players VALUES (1, 'ALT', ?, '2026-12-29')", (S.digest("ABCDEFGHJKLM"),))
        db.execute("INSERT INTO keys VALUES (?, 1)", (S.digest(K),))
        db.execute("INSERT INTO runs VALUES ('forstweg', 1, 140000, 0, 1, '2026-12-29', NULL)")
        db.commit()
        db.close()
        for _ in range(2):   # auch der zweite Start muss klappen
            s = S.Store(path)
            self.assertEqual(s.board("forstweg", s.player(K))["place"], 1)
            s.db.close()
        env = {**os.environ, "DB": path, "PYTHONIOENCODING": "utf-8"}
        cli = lambda *a: subprocess.run([sys.executable, "-B", S.__file__, *a], env=env, capture_output=True, encoding="utf-8").stdout  # noqa: E731
        self.assertIn("nicht", cli("--password", "KEINER"))
        s = S.Store(path)
        self.assertEqual(s.login("ALT", cli("--password", "alt").split()[-1], "y" * 43), {"name": "ALT", "password": True})
        for old in (lambda: s.player(K), lambda: s.recover("ABCDEFGHJKLM", "z" * 43)):   # alter PC und alter Code sind raus
            self.assertRaises(S.Refused, old)
        self.assertEqual(s.board("forstweg", s.player("y" * 43))["place"], 1)
        s.db.close()

    def test_guessing_is_slow(self):
        self.srv.RequestHandlerClass.trust_proxy = True
        self.join("ANNA")
        guess = lambda ip: self.raw("POST", "/v1/login", json.dumps({"name": "ANNA", "key": K, "password": "geraten123"}),  # noqa: E731
                                    {"X-Forwarded-For": ip})[0]
        self.assertEqual([guess("10.0.0.1") for _ in range(21)], [403] * 20 + [429])
        self.assertEqual([guess("10.0.1.%d" % i) for i in range(21)], [403] * 20 + [429])   # viele Adressen, ein Name

    def test_secrets_not_in_file(self):
        a = self.join("ANNA")
        self.post("/v1/password", {"password": "geheimes wort"}, a["key"])
        self.store.db.execute("PRAGMA wal_checkpoint(TRUNCATE)")
        with open(self.db, "rb") as f:
            data = f.read()
        self.assertIn(b"ANNA", data)
        self.assertNotIn(a["key"].encode(), data)
        self.assertNotIn(a["code"].encode(), data)
        self.assertNotIn(b"GEHEIMES", data.upper())

    def test_board_keeps_best(self):
        a, b = self.join("ANNA"), self.join("BEN")
        self.assertEqual(self.post("/v1/runs", run(150000), a["key"]), (200, {"place": 1, "total": 1, "time_ms": 150000}))
        self.assertEqual(self.post("/v1/runs", run(145000, 5000, assisted=False), b["key"])[1]["place"], 1)
        self.assertEqual(self.post("/v1/runs", run(160000), a["key"])[1], {"place": 2, "total": 2, "time_ms": 150000})
        out = self.raw("GET", "/v1/board?stage=forstweg", headers={"Authorization": "Bearer " + a["key"]})[1]
        self.assertEqual([(e["name"], e["time_ms"], e["penalty_ms"], e["assisted"], e["me"]) for e in out["entries"]],
                         [("BEN", 145000, 5000, False, False), ("ANNA", 150000, 0, True, True)])
        self.assertEqual((out["place"], out["total"]), (2, 2))
        self.assertIsNone(self.raw("GET", "/v1/board?stage=forstweg")[1]["place"])
        self.assertEqual(self.raw("GET", "/v1/board?stage=forstweg_regen")[1]["entries"], [])

    def test_cheats(self):
        k = self.join("ANNA")["key"]
        g = ghost(140000)
        nan = json.loads(json.dumps(g))
        nan["samples"][5][0] = float("nan")
        cases = {
            "zu schnell": run(40000), "Zeit passt nicht": run(140000, ghost=ghost(150000)),
            "ohne Ghost": run(ghost=None), "steht": run(ghost=ghost(140000, 10)),
            "Sprung ohne Strafe": run(ghost=ghost(140000, 3000, 2)), "NaN": run(ghost=nan),
            "Strafe negativ": run(pen=0, penalty_ms=-5000), "Strecke": run(stage="mond"), "Text": run(time_ms="5"),
            "riesige Zahl": run(time_ms=int("9" * 400)), "riesige Ticks": run(ghost={**g, "ticks": int("9" * 400)}),
            "riesige Position": run(ghost={**g, "samples": [[int("9" * 400)] + r[1:] for r in g["samples"]]}),
            "bool": run(time_ms=True), "Winter doppelt": run(stage="forstweg_winter"),
            "Liste": run(ghost={"ticks": 16800, "samples": [1] * 4201}),
        }
        for what, r in cases.items():
            self.assertEqual(self.post("/v1/runs", r, k)[0], 400, what)
        self.assertEqual(self.post("/v1/runs", run())[0], 401)
        self.assertEqual(self.raw("GET", "/v1/board?stage=forstweg")[1]["total"], 0)
        self.assertEqual(self.post("/v1/runs", run(150000, 10000, ghost=ghost(140000, 3000, 2)), k)[0], 200)

    def test_daily_only_today(self):
        k = self.join("ANNA")["key"]
        day = lambda n: "daily1_" + (S.utc_today() + dt.timedelta(days=n)).strftime("%Y%m%d")  # noqa: E731
        self.assertEqual([self.post("/v1/runs", run(stage=day(n)), k)[0] for n in (-2, -1, 0, 1, 2)], [400, 200, 200, 200, 400])
        self.assertEqual(self.raw("GET", "/v1/board?stage=" + day(-30))[0], 200)
        self.assertEqual(self.raw("GET", "/v1/board?stage=daily1_20261399")[0], 400)

    def test_career_stages(self):
        k = self.join("ANNA")["key"]
        r = lambda stage, ms=200000, length=5200: run(ms, stage=stage, ghost=ghost(ms, length))  # noqa: E731
        good = ["k_hirschwald_sommer", "k_hirschwald_regen", "k_eisjoch", "k_blankeis_klar", "k_blankeis", "k_wuestennacht_nachtsturm"]
        self.assertEqual([self.post("/v1/runs", r(s), k)[0] for s in good], [200] * len(good))
        for bad in ["k_hirschwald", "k_hirschwald_winter", "k_eisjoch_winter", "k_eisjoch_", "k_eisjoch__", "k_hirschwald_sommer_", "k_hirschwald_sommer_regen", "k_probe_sommer", "k_", "k__", "k_mond_sommer"]:
            self.assertEqual(self.post("/v1/runs", r(bad), k), (400, {"error": "bad_stage"}), bad)
            self.assertEqual(self.raw("GET", "/v1/board?stage=" + bad)[0], 400, bad)
        self.assertEqual(self.post("/v1/runs", r("k_kaltenmoor_regen", 100000), k)[1], {"error": "too_fast"})
        self.assertEqual(self.post("/v1/runs", r("k_kaltenmoor_regen", length=3000), k)[1], {"error": "ghost_mismatch"})
        self.assertEqual(len(S.CAREER), 126)
        self.assertTrue(all(1700 < v[0] < 9100 and 1 <= len(v[1].split()) <= 2 for v in S.CAREER.values()))

    def test_drift(self):
        a, b, c = self.join("ANNA"), self.join("BEN"), self.join("CARO")
        r = lambda points, **kw: {"stage": "d_kirsch", "points": points, "time_ms": 150000, "assisted": False, **kw}  # noqa: E731
        self.assertEqual(self.post("/v1/runs", r(41000), a["key"]), (200, {"place": 1, "total": 1, "points": 41000}))
        self.assertEqual(self.post("/v1/runs", r(52000.0), b["key"])[1]["place"], 1)
        self.assertEqual(self.post("/v1/runs", r(30000), a["key"])[1], {"place": 2, "total": 2, "points": 41000})   # weniger zählt nicht
        out = self.raw("GET", "/v1/board?stage=d_kirsch", headers={"Authorization": "Bearer " + a["key"]})[1]
        self.assertEqual([(e["name"], e["points"], e["me"]) for e in out["entries"]], [("BEN", 52000, False), ("ANNA", 41000, True)])
        self.assertNotIn("time_ms", out["entries"][0])
        self.assertEqual((out["place"], out["points"]), (2, 41000))
        for what, bad in {"zu viel": r(10_000_000), "null": r(0), "minus": r(-5), "Text": r("9"), "ohne": {"stage": "d_kirsch", "time_ms": 150000},
                          "zu schnell": r(100, time_ms=5000), "Zeit statt Punkten": run(stage="d_kirsch")}.items():
            self.assertEqual(self.post("/v1/runs", bad, c["key"])[0], 400, what)
        self.assertIsNone(self.raw("GET", "/v1/board?stage=d_ring", headers={"Authorization": "Bearer " + c["key"]})[1]["place"])
        self.assertEqual(self.raw("GET", "/v1/ghost?stage=d_kirsch&name=BEN", headers={"Authorization": "Bearer " + a["key"]})[0], 404)
        self.assertEqual(self.post("/v1/runs", r(5000, stage="d_mond"), c["key"])[0], 400)

    def test_rally(self):
        k = self.join("ANNA")["key"]
        legs = [{"ms": 140000, "penalty_ms": 0}] * 6
        r = {"stage": "rallye_1", "time_ms": 850000, "penalty_ms": 10000, "assisted": False, "legs": legs, "service_ms": [10000, 0]}
        self.assertEqual(self.post("/v1/runs", r, k)[0], 200)
        self.assertEqual(self.post("/v1/runs", {**r, "time_ms": 800000}, k)[0], 400)
        self.assertEqual(self.post("/v1/runs", {**r, "time_ms": 710001, "legs": [{"ms": 1}] + legs[1:]}, k)[0], 400)

    def test_hardcore_rally(self):
        k = self.join("ANNA")["key"]
        r = {"stage": "rallye_1_hart", "time_ms": 840000, "penalty_ms": 0, "assisted": False, "legs": [{"ms": 140000}] * 6, "service_ms": [0]}
        self.assertEqual(self.post("/v1/runs", r, k)[0], 200)
        self.assertEqual(len(self.raw("GET", "/v1/board?stage=rallye_1_hart")[1]["entries"]), 1)
        self.assertEqual(self.raw("GET", "/v1/board?stage=rallye_1")[1]["entries"], [])   # zwei getrennte Listen
        self.assertEqual(self.post("/v1/runs", {**r, "stage": "rallye_2_hart"}, k)[0], 400)

    def test_changing_weather(self):
        k = self.join("ANNA")["key"]
        for stage in ("forstweg_gewitter", "test_track_einbruch"):
            self.assertEqual(self.post("/v1/runs", run(stage=stage), k)[0], 200, stage)
        for stage in ("k_hirschwald_gewitter", "zufall_48210_gewitter", "gewitter"):
            self.assertEqual(self.post("/v1/runs", run(stage=stage), k)[0], 400, stage)

    def test_ghosts_limited(self):
        for i in range(12):
            k = self.join("P%d" % (10 + i))["key"]
            self.post("/v1/runs", run(150000 - i * 1000), k)
        q = "SELECT count(*), min(time_ms), max(time_ms) FROM runs WHERE ghost IS NOT NULL"
        self.assertEqual(self.store.db.execute(q).fetchone(), (10, 139000, 148000))

    def test_fetch_ghost(self):
        a, b = self.join("JÖRG R"), self.join("BEN")
        self.post("/v1/runs", run(140000), a["key"])

        def fetch(query, key):
            c = http.client.HTTPConnection("127.0.0.1", self.srv.server_address[1], timeout=60)
            c.request("GET", "/v1/ghost?" + query, headers={"Authorization": "Bearer " + key} if key else {})
            r = c.getresponse()
            raw = r.read()
            c.close()
            return r.status, json.loads(gzip.decompress(raw) if r.getheader("Content-Encoding") == "gzip" else raw)

        status, out = fetch("stage=forstweg&name=J%C3%96RG%20R", b["key"])
        self.assertEqual((status, out["ticks"], len(out["samples"])), (200, 16800, 4201))
        self.assertEqual(out["samples"], ghost(140000)["samples"])
        self.assertEqual(fetch("stage=forstweg&name=BEN", b["key"]), (404, {"error": "no_ghost"}))
        self.assertEqual(fetch("stage=talrunde&name=J%C3%96RG%20R", b["key"])[0], 404)
        self.assertEqual(fetch("stage=mond&name=BEN", b["key"])[0], 400)
        self.assertEqual(fetch("stage=forstweg&name=%27--", b["key"])[0], 400)
        self.assertEqual(fetch("stage=forstweg", b["key"])[0], 400)
        self.assertEqual(fetch("stage=forstweg&name=J%C3%96RG%20R", "")[0], 401)   # nur für Angemeldete

    def test_delete(self):
        a = self.join("ANNA")
        self.post("/v1/runs", run(), a["key"])
        self.assertEqual(self.post("/v1/delete", {}, a["key"])[0], 200)
        self.assertEqual(self.post("/v1/runs", run(), a["key"])[0], 401)
        self.assertEqual([self.store.db.execute("SELECT count(*) FROM " + t).fetchone()[0] for t in ("players", "keys", "runs")], [0, 0, 0])
        self.join("ANNA")

    def test_garbage(self):
        k = self.join("ANNA")["key"]
        h = {"Authorization": "Bearer " + k}
        self.assertEqual(self.raw("POST", "/v1/runs", b"{", h)[0], 400)
        self.assertEqual(self.raw("POST", "/v1/runs", b"[" * 100000, h)[0], 400)
        self.assertEqual(self.raw("POST", "/v1/runs", b"[]", h)[0], 400)
        self.assertEqual(self.raw("POST", "/v1/runs", b"xx", {**h, "Content-Encoding": "gzip"})[0], 400)
        bomb = gzip.compress(b" " * 50_000_000)
        self.assertEqual(self.raw("POST", "/v1/runs", bomb, {**h, "Content-Encoding": "gzip"})[0], 413)
        c = http.client.HTTPConnection("127.0.0.1", self.srv.server_address[1], timeout=60)
        c.putrequest("POST", "/v1/runs")
        c.putheader("Content-Length", "99999999")
        c.putheader("Authorization", "Bearer " + k)
        c.endheaders()
        self.assertEqual(c.getresponse().status, 413)
        c.close()
        self.assertEqual(self.raw("GET", "/etc/passwd")[0], 404)
        self.assertEqual(self.raw("GET", "/v1/board?stage=%27%20OR%201=1")[0], 400)

    def test_limits(self):
        codes = [self.post("/v1/recover", {"code": "AAAABBBBCCC%d" % (i % 10), "key": K})[0] for i in range(12)]
        self.assertEqual(codes, [404] * 10 + [429] * 2)
        self.assertIn(429, [self.raw("GET", "/v1/health")[0] for _ in range(260)])

    def test_stalled_clients_do_not_block(self):
        socks = [socket.create_connection(("127.0.0.1", self.srv.server_address[1])) for _ in range(20)]
        self.assertEqual(self.raw("GET", "/v1/health"), (200, {"ok": True}))
        for s in socks:
            s.close()

    def test_memory_with_many_uploads(self):
        k = self.join("ANNA")["key"]
        r = run(1_000_000, stage="passstrasse", ghost=ghost(1_000_000, 20000))   # fast 17 Minuten, sehr großer Lauf
        body, h = gzip.compress(json.dumps(r).encode()), {"Authorization": "Bearer " + k, "Content-Encoding": "gzip"}
        out = []
        ts = [threading.Thread(target=lambda: out.append(self.raw("POST", "/v1/runs", body, h)[0])) for _ in range(6)]
        tracemalloc.start()
        [t.start() for t in ts]
        [t.join() for t in ts]
        peak = tracemalloc.get_traced_memory()[1]
        tracemalloc.stop()
        self.assertEqual(out, [200] * 6)
        self.assertLess(peak, 60_000_000)
        print("Spitze bei 6 großen Uploads: %.0f MB" % (peak / 1e6))

    def test_idle_connections_expire(self):
        socks = [socket.create_connection(("127.0.0.1", self.srv.server_address[1])) for _ in range(S.MAX_CONNECTIONS + 10)]
        start = time.monotonic()
        self.assertEqual(self.raw("GET", "/v1/health")[0], 200)
        self.assertLess(time.monotonic() - start, 9)
        for s in socks:
            s.close()

    def test_answers_hang_up(self):
        c = socket.create_connection(("127.0.0.1", self.srv.server_address[1]), timeout=3)
        c.sendall(b"GET /v1/health HTTP/1.1\r\nHost: x\r\nConnection: keep-alive\r\n\r\n")
        data = b""
        while part := c.recv(4096):
            data += part
        self.assertIn(b'{"ok": true}', data)
        c.close()

    def test_unused_names_become_free(self):
        a, b, c = self.join("ALT LEER"), self.join("ALT ZEIT"), self.join("NEU LEER")
        self.post("/v1/runs", run(), b["key"])
        with self.store.db:
            self.store.db.execute("UPDATE players SET created = '2020-01-01T00:00:00.000+00:00' WHERE name LIKE 'ALT%'")
        self.join("ALT LEER")
        self.assertEqual(self.post("/v1/register", {"name": "ALT ZEIT", "key": K})[0], 409)
        self.assertEqual([self.post("/v1/name", {"name": "X%d" % i}, p["key"])[0] for i, p in enumerate((a, b, c))], [401, 200, 200])

    def test_flood_of_names(self):
        self.srv.RequestHandlerClass.trust_proxy = True
        reg = lambda i, ip: self.raw("POST", "/v1/register", json.dumps({"name": "N%d" % i, "key": secrets.token_hex(32)}),  # noqa: E731
                                     {"X-Forwarded-For": "1.2.3.4, " + ip})[0]
        self.assertEqual([reg(i, "2001:db8:1:2::%x" % (i + 1)) for i in range(21)], [200] * 20 + [429])   # ein Anschluss, viele Adressen
        out = [reg(100 + i, "10.0.%d.%d" % (i // 200, i % 200)) for i in range(S.MAX_NEW_PER_DAY)]
        self.assertEqual((out.count(200), out[-1]), (S.MAX_NEW_PER_DAY - 20, 429))

    def test_same_name_at_once(self):
        out = []
        ts = [threading.Thread(target=lambda: out.append(self.post("/v1/register", {"name": "ANNA", "key": secrets.token_urlsafe(32)})[0])) for _ in range(10)]
        [t.start() for t in ts]
        [t.join() for t in ts]
        self.assertEqual(sorted(out), [200] + [409] * 9)


if __name__ == "__main__":
    unittest.main()

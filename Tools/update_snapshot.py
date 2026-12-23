#!/usr/bin/env python3
"""Ververst de meegeleverde momentopname van radio-browser.info."""
import json
import pathlib
import urllib.request

URL = "https://de1.api.radio-browser.info/json/stations/bycountrycodeexact/BE?hidebroken=true"
FIELDS = ["stationuuid", "name", "url", "url_resolved", "homepage", "favicon", "tags", "language", "codec", "clickcount"]
OUT = pathlib.Path(__file__).resolve().parent.parent / "Packages/RadioCore/Sources/RadioCore/Resources/snapshot.json"

request = urllib.request.Request(URL, headers={"User-Agent": "RadioBelgie/1.0"})
with urllib.request.urlopen(request, timeout=60) as response:
    stations = json.load(response)
if len(stations) < 100:
    raise SystemExit(f"Verdacht weinig zenders ({len(stations)}), niets aangepast")
stations.sort(key=lambda s: s["stationuuid"])
rows = [json.dumps({k: s[k] for k in FIELDS}, ensure_ascii=False, separators=(",", ":")) for s in stations]
OUT.write_text("[\n" + ",\n".join(rows) + "\n]\n", encoding="utf-8")
print(f"{len(rows)} zenders bewaard")

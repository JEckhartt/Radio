#!/usr/bin/env python3
"""Controleert of elke stream in curated.json audio levert en elk logo een afbeelding is."""
import json
import pathlib
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

FILE = pathlib.Path(__file__).resolve().parent.parent / "Packages/RadioCore/Sources/RadioCore/Resources/curated.json"


def check(job):
    station, url, expected = job
    for _ in range(2):
        result = subprocess.run(
            ["curl", "-sSL", "-m", "8", "-o", "/dev/null", "-w", "%{http_code} %{content_type} %{size_download}", url],
            capture_output=True, text=True)
        code, *kind, size = result.stdout.split(" ")
        if code == "200" and expected in " ".join(kind) and int(size) > (10_000 if expected == "audio" else 500):
            return True, station, url, ""
    return False, station, url, result.stdout


stations = json.loads(FILE.read_text(encoding="utf-8"))
jobs = [(s["id"], u, "audio") for s in stations for u in s["streams"]]
jobs += [(s["id"], s["artwork"], "image") for s in stations]
with ThreadPoolExecutor(16) as pool:
    results = list(pool.map(check, jobs))
bad = [r for r in results if not r[0]]
for _, station, url, info in bad:
    print(f"KAPOT {station}: {url} ({info})")
print(f"{len(results) - len(bad)}/{len(results)} streams en logo's in orde")
sys.exit(bool(bad))

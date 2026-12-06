#!/usr/bin/env python3
"""ci_polyhaven_select.py -- Referenzpanoramen fuer die erweiterte Evaluation holen.

Waehlt aus ALLEN HDRIs auf Poly Haven (CC0) deterministisch N Stueck aus
(sortiert nach ID, gleichmaessige Schrittweite -- keine Handauswahl) und laedt
fuer Teil i von k die Tonemapped-JPGs (MD5-geprueft). Laeuft in GitHub Actions,
weil Poly Haven aus der Cloud-Umgebung nicht erreichbar ist.

  python scripts/ci_polyhaven_select.py --n 60 --part 0 --parts 6 --out panos/
"""
import argparse
import hashlib
import json
import urllib.request
from pathlib import Path

API = "https://api.polyhaven.com"


def get(url, timeout=120):
    req = urllib.request.Request(url, headers={"User-Agent": "For3Dsuite-eval"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.read()


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--n", type=int, default=60)
    ap.add_argument("--part", type=int, default=0)
    ap.add_argument("--parts", type=int, default=1)
    ap.add_argument("--out", default="panos")
    a = ap.parse_args()

    assets = json.loads(get(API + "/assets?type=hdris"))
    ids = sorted(assets)
    step = len(ids) / a.n
    chosen = [ids[int(i * step)] for i in range(a.n)]
    mine = chosen[a.part::a.parts]
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    meta = {}
    for aid in mine:
        tm = json.loads(get(f"{API}/files/{aid}"))["tonemapped"]
        data = get(tm["url"], timeout=600)
        if hashlib.md5(data).hexdigest() != tm["md5"]:
            raise SystemExit(f"MD5-Fehler bei {aid}")
        (out / f"{aid}.jpg").write_bytes(data)
        meta[aid] = {"kategorien": assets[aid].get("categories", []),
                     "name": assets[aid].get("name", ""), "lizenz": "CC0"}
        print(f"{aid}: {len(data)/1e6:.1f} MB", flush=True)
    (out / "auswahl.json").write_text(json.dumps(
        {"gesamt_auf_polyhaven": len(ids), "n": a.n, "alle_gewaehlt": chosen,
         "dieser_teil": meta}, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()

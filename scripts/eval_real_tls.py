#!/usr/bin/env python3
"""eval_real_tls.py -- Vergleich auf ECHTEN Scannerbildern (ohne Referenzpanorama).

Fuer jede E57-Datei (Leica BLK360, Renon / ICOS IT-Ren, CC BY 4.0) werden die
eingebetteten Kamerabilder extrahiert und auf drei Wegen in die Panoramaflaeche
gebracht:

  e57     mit den im E57 gespeicherten Kameraposen (posen-basierter Zweig)
  hugin   Registrierung ohne Pose ueber Kontrollpunkte (Hugin)
  opencv  Registrierung ohne Pose ueber den OpenCV-Stitcher

Gemessen wird jeweils der Nahtversatz in den Ueberlappungen benachbarter Bilder
(eval_seams.py): dort zeigen zwei Bilder dieselbe Blickrichtung; ihre lokale
Verschiebung ist der Registrierungsfehler plus Parallaxe. Dafuer braucht es kein
Referenzpanorama -- das Mass ist auf echten Daten anwendbar.

  python scripts/eval_real_tls.py <ordner_mit_e57> --out ergebnisse_tls.csv
"""
import argparse
import csv
import json
import subprocess
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent


def run(args):
    p = subprocess.run([sys.executable] + [str(a) for a in args],
                       capture_output=True, text=True, encoding="utf-8", errors="replace")
    if p.returncode != 0:
        raise RuntimeError(" | ".join((p.stderr + p.stdout).strip().splitlines()[-3:])[-300:])
    return p.stdout


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("e57dir")
    ap.add_argument("--out", default="ergebnisse_tls.csv")
    ap.add_argument("--work", default="work_tls")
    ap.add_argument("--width", type=int, default=4096)
    ap.add_argument("--fov", type=float, default=90.0, help="Bildfeld der Scannerkameras")
    a = ap.parse_args()

    work = Path(a.work)
    work.mkdir(parents=True, exist_ok=True)
    rows = []
    files = sorted(Path(a.e57dir).glob("*.e57"))
    print(f"{len(files)} E57-Dateien")
    for k, f in enumerate(files, 1):
        sid = f.stem.replace(" ", "_")
        d = work / sid
        print(f"[{k}/{len(files)}] {f.name}", flush=True)
        try:
            run([HERE / "e57_extract_images.py", f, d])
        except RuntimeError as e:
            rows.append({"setup": sid, "zweig": "-", "status": "fehler", "fehler": str(e)})
            continue
        poses = sorted(d.glob("*_poses.json"))[0]
        n_img = len([p for p in d.iterdir() if p.suffix.lower() in (".jpg", ".png")])
        # Gegenprobe des posen-basierten Zweigs gegen die Punktwolke desselben Scans
        try:
            run([HERE / "eval_tls_cloud.py", f, poses, d, work / sid, "--w", "2048"])
            c = json.loads((work / f"{sid}_cloud.json").read_text(encoding="utf-8"))
            dz = c.get("nahtversatz") or {}
            rows.append({"setup": sid, "zweig": "e57_vs_wolke", "status": "ok",
                         "bilder": n_img, "psnr_db": c["psnr_db"], "ssim": c["ssim"],
                         "abdeckung_pct": c["abdeckung_pct"],
                         "median_px": dz.get("median_px", ""), "p95_px": dz.get("p95_px", ""),
                         "ueber1px_pct": dz.get("anteil_ueber_1px_pct", "")})
            print(f"    wolke   PSNR {c['psnr_db']:.2f}  SSIM {c['ssim']:.3f}  "
                  f"Versatz {dz.get('median_px', '-')} px", flush=True)
        except RuntimeError as e:
            rows.append({"setup": sid, "zweig": "e57_vs_wolke", "status": "fehler",
                         "fehler": str(e)})
            print(f"    wolke   FEHLGESCHLAGEN: {str(e)[-150:]}", flush=True)
        for zw in ("e57", "hugin", "opencv"):
            js = work / f"{sid}_{zw}.json"
            extra = {}
            t0 = time.time()
            try:
                if zw == "e57":
                    run([HERE / "eval_seams.py", d, "--poses", poses, "--sx", "1",
                         "--sy", "-1", "--width", a.width, "--json", js])
                elif zw == "hugin":
                    run([HERE / "eval_seams.py", d, "--lens", "0", "--fov", a.fov,
                         "--width", a.width, "--json", js])
                else:
                    oj = work / f"{sid}_opencv.jpg"
                    run([HERE / "stitch_opencv.py", d, oj, "--width", "1024",
                         "--regres", "2.0"])
                    info = json.loads(Path(str(oj) + ".json").read_text(encoding="utf-8"))
                    extra["registriert"] = f'{info["registriert"]}/{info["bilder"]}'
                    run([HERE / "eval_seams.py", d, "--poses",
                         oj.with_suffix(".opencv") / "poses.json", "--sx", "-1",
                         "--sy", "1", "--fwd", "+z", "--width", a.width, "--json", js])
                r = json.loads(js.read_text(encoding="utf-8"))
                rows.append({"setup": sid, "zweig": zw, "status": "ok", "bilder": n_img,
                             "paare": r["bildpaare_mit_ueberlappung"],
                             "bloecke": r["messbloecke"], "median_px": r["median_px"],
                             "p95_px": r["p95_px"], "median_deg": r["median_deg"],
                             "ueber1px_pct": r["anteil_ueber_1px_pct"],
                             "sekunden": round(time.time() - t0, 1), **extra})
                print(f"    {zw:7} Median {r['median_px']:.2f} px  p95 {r['p95_px']:.2f} px  "
                      f">1px {r['anteil_ueber_1px_pct']:.1f}%", flush=True)
            except RuntimeError as e:
                rows.append({"setup": sid, "zweig": zw, "status": "fehler", "bilder": n_img,
                             "fehler": str(e), **extra})
                print(f"    {zw:7} FEHLGESCHLAGEN: {str(e)[-120:]}", flush=True)

    fields = ["setup", "zweig", "status", "bilder", "registriert", "paare", "bloecke",
              "median_px", "p95_px", "median_deg", "ueber1px_pct", "psnr_db", "ssim",
              "abdeckung_pct", "sekunden", "fehler"]
    with open(a.out, "w", newline="", encoding="utf-8") as fh:
        w = csv.DictWriter(fh, fieldnames=fields, extrasaction="ignore")
        w.writeheader()
        w.writerows(rows)
    print(f"-> {a.out}")


if __name__ == "__main__":
    main()

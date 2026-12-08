#!/usr/bin/env python3
"""eval_tls_cloud.py -- Panorama aus E57-Posen gegen die Punktwolke desselben Scans.

Echte Scannerbilder haben kein Referenzpanorama, und die sechs Kameras eines
Leica BLK360 ueberlappen sich kaum -- ein Nahtversatz laesst sich dort nicht
messen. Unabhaengige Geometrie liefert aber der Scan selbst: die farbige
Punktwolke im selben Koordinatensystem. Jeder Punkt wird vom Kameraursprung
aus in die Panoramaflaeche projiziert (Z-Puffer: naechster Punkt gewinnt) --
mit exakt derselben Abbildung wie reproject_pano.py. Liegen Posen und
Konvention richtig, decken sich beide Bilder ohne jede Ausrichtung.

Gemessen wird mit eval_pano.py (ohne Yaw-Ausgleich): PSNR/SSIM und der lokale
Versatz (Phasenkorrelation, 64-px-Bloecke), nur wo beide Bilder Inhalt haben.

  python scripts/eval_tls_cloud.py scan.e57 poses.json bilderordner out_prefix --w 2048
"""
import argparse
import json
import subprocess
import sys
from pathlib import Path

import cv2
import numpy as np

HERE = Path(__file__).resolve().parent


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("e57")
    ap.add_argument("poses")
    ap.add_argument("imgdir")
    ap.add_argument("out", help="Praefix fuer die Ausgabedateien")
    ap.add_argument("--w", type=int, default=2048)
    ap.add_argument("--rmin", type=float, default=0.5, help="Mindestabstand [m]")
    a = ap.parse_args()

    import pye57
    W, H = a.w, a.w // 2
    poses = json.loads(Path(a.poses).read_text(encoding="utf-8"))
    cams = [e for e in poses if e.get("representation") == "pinholeRepresentation"]
    t = np.array(cams[0]["pose"]["translation_xyz"], float)

    e = pye57.E57(a.e57)
    d = e.read_scan(0, ignore_missing_fields=True, colors=True)
    P = np.stack([d["cartesianX"], d["cartesianY"], d["cartesianZ"]], 1).astype(np.float64)
    C = np.stack([d["colorRed"], d["colorGreen"], d["colorBlue"]], 1).astype(np.uint8)
    v = P - t
    r = np.linalg.norm(v, axis=1)
    keep = r > a.rmin
    v, r, C = v[keep], r[keep], C[keep]
    lon = np.arctan2(v[:, 1], v[:, 0])
    lat = np.arcsin(np.clip(v[:, 2] / r, -1, 1))
    # identisch zu reproject_pano.py: lon = (x+0.5)/W*2pi - pi, lat = pi/2 - (y+0.5)/H*pi
    col = np.clip(np.floor((lon + np.pi) / (2 * np.pi) * W), 0, W - 1).astype(np.int64)
    row = np.clip(np.floor((np.pi / 2 - lat) / np.pi * H), 0, H - 1).astype(np.int64)
    idx = row * W + col
    order = np.lexsort((r, idx))             # je Pixel der naechste Punkt zuerst
    idx_s = idx[order]
    first = np.r_[True, idx_s[1:] != idx_s[:-1]]
    sel = order[first]
    img = np.zeros((H * W, 3), np.uint8)
    img[idx[sel]] = C[sel]
    img = img.reshape(H, W, 3)
    filled = (img.max(2) > 0).astype(np.uint8)
    # kleine Luecken zwischen den Punkten schliessen (nur 3x3), grosse bleiben Loch
    clo = cv2.morphologyEx(img, cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8))
    img = np.where(filled[..., None] > 0, img, clo)
    cloud_png = Path(a.out + "_cloud.png")
    cv2.imwrite(str(cloud_png), cv2.cvtColor(img, cv2.COLOR_RGB2BGR))

    pano = Path(a.out + "_e57.png")
    p = subprocess.run([sys.executable, str(HERE / "reproject_pano.py"), a.poses, a.imgdir,
                        str(pano), "--w", str(W), "--sx", "1", "--sy", "-1"],
                       capture_output=True, text=True)
    if p.returncode != 0:
        sys.exit("Rendern fehlgeschlagen: " + (p.stderr or p.stdout)[-300:])
    js = Path(a.out + "_cloud.json")
    p = subprocess.run([sys.executable, str(HERE / "eval_pano.py"), str(cloud_png), str(pano),
                        "--no-align", "--json", str(js), "--label", "e57_vs_wolke"],
                       capture_output=True, text=True)
    print(p.stdout.strip().splitlines()[-1] if p.stdout.strip() else p.stderr[-300:])
    res = json.loads(js.read_text(encoding="utf-8"))
    res.update({"punkte": int(keep.sum()), "kameraursprung": t.tolist(),
                "wolke_pixelanteil_pct": round(100 * float(filled.mean()), 1)})
    js.write_text(json.dumps(res, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()

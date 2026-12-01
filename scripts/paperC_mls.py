#!/usr/bin/env python3
"""paperC_mls.py -- Mobile Laufwege (handgefuehrtes/getragenes Laserscanning) in HELIOS++ (Paper C).

Dieselben Szenen wie fuer TLS (paperC_scene.py). Statt fester Standpunkte bewegt sich ein
Velodyne VLP-16 (16 Kanaele, +/-15 Grad, 10 Hz, 3 cm Messgenauigkeit, HELIOS-Standardmodell)
auf 1,5 m Hoehe mit 1 m/s entlang eines Laufwegs (Plattform simple_linearpath, ideale
Trajektorie ohne SLAM-Drift). Laufmuster im 40 x 40 m Kernplot:

  line     eine Linie durch die Plotmitte (40 m)
  loop     Quadrat 10 m innerhalb des Plotrands (80 m)
  serp20   Serpentine mit 20 m Linienabstand (x = 10, 30; 100 m)
  serp10   Serpentine mit 10 m Linienabstand (x = 5, 15, 25, 35; 190 m)

Je Laufweg: HELIOS rechnen (Leg fuer Leg), Brusthoehenband packen, dann je Kernstamm
geometrisch sichtbarer Bogen aus Trajektorienpunkten alle 0,5 m (wie paperC_eval.visibility),
Punktzahl, BHD je Verfahren und Unsicherheit u.

  python scripts/paperC_mls.py data/paperC/S1b --patterns line,loop,serp20,serp10 \
      --out Paper_ODT/Forst_Benchmark_Paper/results/mls_S1b.csv
"""
import argparse
import csv
import shutil
import subprocess
import sys
import time
from pathlib import Path

import numpy as np
import pandas as pd

REPO = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPO / "scripts"))
import dbh_methods as dm                                   # noqa: E402
import paperC_uncert as pu                                 # noqa: E402
from arc_error_mc_real import m_hough, m_robust            # noqa: E402
from paperC_eval import visibility                         # noqa: E402
from paperC_pack import pack                               # noqa: E402

PYHELIOS = Path(sys.executable).parent.parent / "lib" / f"python{sys.version_info.major}.{sys.version_info.minor}" / "site-packages" / "pyhelios"
HEIGHT, SPEED = 1.5, 1.0


def waypoints(pattern, L=40.0):
    if pattern == "line":
        return [(0.0, L / 2), (L, L / 2)]
    if pattern == "loop":
        a, b = 10.0, L - 10.0
        return [(a, a), (b, a), (b, b), (a, b), (a, a)]
    xs = {"serp20": [10.0, 30.0], "serp10": [5.0, 15.0, 25.0, 35.0]}[pattern]
    out = []
    for k, x in enumerate(xs):
        ys = (0.0, L) if k % 2 == 0 else (L, 0.0)
        out += [(x, ys[0]), (x, ys[1])]
    return out


def survey_xml(sc, wps):
    legs = "".join(
        f'    <leg><platformSettings x="{x:.3f}" y="{y:.3f}" z="{HEIGHT}" onGround="false" movePerSec_m="{SPEED}" />'
        f'<scannerSettings template="mls" /></leg>\n' for x, y in wps)
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<document>
  <scannerSettings id="mls" active="true" pulseFreq_hz="18750" scanFreq_hz="10"
    headRotatePerSec_deg="3600" headRotateStart_deg="0" headRotateStop_deg="0" />
  <survey name="mls" scene="scene.xml#plot" platform="data/platforms.xml#simple_linearpath" scanner="data/scanners_tls.xml#vlp16">
{legs}  </survey>
</document>
"""


def simulate(sc, pattern):
    dest = sc / "mls" / f"{pattern}.npz"
    if dest.exists():
        return dest
    dest.parent.mkdir(exist_ok=True)
    xml = sc / f"survey_mls_{pattern}.xml"
    xml.write_text(survey_xml(sc, waypoints(pattern)))
    out = sc / f"out_mls_{pattern}"
    t0 = time.time()
    subprocess.run([sys.executable, str(REPO / "scripts" / "helios_run.py"), str(xml), str(out),
                    "--assets", str(PYHELIOS), "--assets", str(sc)], check=True, stdout=subprocess.DEVNULL)
    parts = []
    for k, f in enumerate(sorted(out.rglob("leg*_points.xyz"))):
        tmp = sc / "mls" / f"{pattern}_{k}.npz"
        pack(f, tmp)
        parts.append(np.load(tmp)); tmp.unlink()
    np.savez_compressed(dest, **{c: np.concatenate([p[c] for p in parts]) for c in ("x", "y", "z", "obj")})
    shutil.rmtree(out); xml.unlink()
    print(f"{sc.name} {pattern}: {time.time() - t0:.0f} s", flush=True)
    return dest


def trajectory_samples(wps, step=0.5):
    pts = []
    for (x0, y0), (x1, y1) in zip(wps[:-1], wps[1:]):
        n = max(1, int(np.hypot(x1 - x0, y1 - y0) / step))
        t = np.arange(n) / n
        pts += list(zip(x0 + t * (x1 - x0), y0 + t * (y1 - y0)))
    pts.append(wps[-1])
    return pd.DataFrame({"leg": np.arange(len(pts)), "x": [p[0] for p in pts], "y": [p[1] for p in pts]})


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("scene"); ap.add_argument("--out", required=True)
    ap.add_argument("--patterns", default="line,loop,serp20,serp10")
    a = ap.parse_args()
    sc = Path(a.scene)
    truth = pd.read_csv(sc / "truth.csv")
    stems = truth[(truth.kind == "stem") & (truth.core == 1)].set_index("id")
    rows = []
    for pat in a.patterns.split(","):
        z = np.load(simulate(sc, pat))
        wps = waypoints(pat)
        samp = trajectory_samples(wps)
        core_ids, vis = visibility(truth, samp)
        V = np.any(np.stack([vis[l] for l in samp.leg]), axis=0)          # (Staemme, 360)
        vrow = {sid: k for k, sid in enumerate(core_ids)}
        m = np.isin(z["obj"], stems.index.values)
        X, Y, Z, O = z["x"][m], z["y"][m], z["z"][m], z["obj"][m]
        order = np.argsort(O, kind="stable"); X, Y, Z, O = X[order], Y[order], Z[order], O[order]
        lo, hi = np.searchsorted(O, stems.index.values, "left"), np.searchsorted(O, stems.index.values, "right")
        for (sid, t), i0, i1 in zip(stems.iterrows(), lo, hi):
            x, y, zz = X[i0:i1].astype(float), Y[i0:i1].astype(float), Z[i0:i1].astype(float)
            bh = np.abs(zz - 1.3) <= .05
            ang = np.degrees(np.arctan2(y[bh] - t.y, x[bh] - t.x))
            sec = int(np.count_nonzero(np.histogram(ang, bins=16, range=(-180, 180))[0]))
            row = {"pattern": pat, "stem": sid, "dbh_true_cm": t.dbh_true_cm,
                   "dist_min_m": round(float(np.min(np.hypot(samp.x - t.x, samp.y - t.y))), 2),
                   "n_bh": int(bh.sum()), "arc_deg": sec * 22.5, "arc_geo_deg": int(V[vrow[sid]].sum())}
            pts = np.stack([x, y, zz], 1); sl = pts[np.abs(zz - 1.3) <= .25]
            est = {}
            if len(sl) >= 12:
                est = {"kreisfit": dm.m_kreisfit(sl)[0], "geofit": dm.m_geofit(sl), "ransac": dm.m_ransac(sl)[0],
                       "zylinder": dm.m_zylinder(pts[(zz >= 1.0) & (zz <= 1.6)])[0], "hough": m_hough(sl),
                       "robust": m_robust(sl)}
                for mm, rob in (("geou", False), ("geourob", True)):
                    e_, u_, sp_, uc_ = pu.estimate_with_u(sl, robust=rob)
                    est[mm] = None if e_ is None else round(e_, 1)
                    est[mm + "_u"] = None if u_ is None else round(u_, 2)
                    est[mm + "_uc"] = None if uc_ is None else round(uc_, 3)
                    est[mm + "_span"] = None if sp_ is None else round(sp_, 1)
            for k in ("kreisfit", "geofit", "ransac", "zylinder", "hough", "robust", "geou", "geou_u", "geou_uc", "geou_span",
                      "geourob", "geourob_u", "geourob_uc", "geourob_span"):
                v = est.get(k)
                row[f"{k}_cm"] = "" if v is None else v
            rows.append(row)
        print(f"{sc.name} {pat}: ausgewertet", flush=True)
    out = Path(a.out); out.parent.mkdir(parents=True, exist_ok=True)
    with open(out, "w", newline="") as fh:
        w = csv.DictWriter(fh, fieldnames=list(rows[0].keys())); w.writeheader(); w.writerows(rows)
    print(f"-> {out}: {len(rows)} Zeilen")


if __name__ == "__main__":
    main()

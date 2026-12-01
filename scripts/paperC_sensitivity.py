#!/usr/bin/env python3
"""paperC_sensitivity.py -- Empfindlichkeit von RANSAC und Hough auf ihre Einstellungen (Paper C).

Monte Carlo wie arc_error_mc_real.py (gleiche Stoerungsmodelle, sigma 5 mm), aber je
Verfahren mehrere Einstellungen:
  RANSAC: Inliertoleranz 6 / 12 / 24 mm, Mindestbogen der Inlier 0 / 90 Grad, 400 / 2000 Iterationen
  Hough:  grobes Raster 1,0 / 0,5 cm, normalisierte / unnormalisierte Akkumulatoren
Kennzahl je Zelle: RMSE, Bias, Ausfall, Anteil |Fehler| <= 2 cm.

  python scripts/paperC_sensitivity.py --out Paper_ODT/Forst_Benchmark_Paper/results/sensitivity_mc.csv
"""
import argparse
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np
import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parent))
import dbh_methods as dm                                   # noqa: E402
from arc_error_mc_real import m_hough, sample              # noqa: E402

SCEN = ["ideal", "unrund", "ausr15", "komb"]
ARCS = [90, 135, 180, 225, 270, 360]
VARIANTS = {
    "ransac_tol6": lambda sl: dm.m_ransac(sl, tol=.006)[0],
    "ransac_tol12": lambda sl: dm.m_ransac(sl, tol=.012)[0],          # Standard im Paper
    "ransac_tol24": lambda sl: dm.m_ransac(sl, tol=.024)[0],
    "ransac_noarc": lambda sl: dm.m_ransac(sl, min_arc=0.0)[0],
    "ransac_it2000": lambda sl: dm.m_ransac(sl, iters=2000)[0],
    "hough_1cm_norm": lambda sl: m_hough(sl),                        # Standard im Paper
    "hough_05cm_norm": lambda sl: m_hough(sl, px1=.005),
    "hough_1cm_raw": lambda sl: m_hough(sl, normalize=False),
}


def cell(a):
    scen, th, n, d, reps, seed = a
    rng = np.random.default_rng(seed)
    err = {v: [] for v in VARIANTS}
    for _ in range(reps):
        pts, true = sample(rng, scen, d / 200, th, n, .005)
        sl = pts[np.abs(pts[:, 2] - 1.3) <= .25]
        for v, f in VARIANTS.items():
            e = f(sl)
            err[v].append(np.nan if e is None else e - true)
    rows = []
    for v, e in err.items():
        e = np.array(e, float); ok = ~np.isnan(e)
        rows.append({"scenario": scen, "arc_deg": th, "n_pts": n, "dbh_cm": d, "variant": v,
                     "fail_rate": round(1 - ok.mean(), 3),
                     "rmse_cm": round(float(np.sqrt(np.mean(e[ok] ** 2))), 3) if ok.any() else "",
                     "bias_cm": round(float(e[ok].mean()), 3) if ok.any() else "",
                     "within2_pct": round(100 * float(np.mean(np.abs(np.nan_to_num(e, nan=99)) <= 2)), 1)})
    return rows


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("--reps", type=int, default=50)
    ap.add_argument("--jobs", type=int, default=2)
    ap.add_argument("--seed", type=int, default=20261201)
    a = ap.parse_args()
    cells = [(s, th, n, d, a.reps, a.seed + k) for k, (s, th, n, d) in enumerate(
        (s, th, n, d) for s in SCEN for th in ARCS for n in (200, 1000) for d in (20, 40))]
    with Pool(a.jobs) as p:
        rows = sum(p.map(cell, cells), [])
    pd.DataFrame(rows).to_csv(a.out, index=False)
    print("->", a.out, len(rows))


if __name__ == "__main__":
    main()

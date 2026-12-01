#!/usr/bin/env python3
"""paperC_uncert_mc.py -- Monte Carlo fuer die Unsicherheit u je Stamm (Paper C).

Szenarien wie arc_error_mc_real.py (ideal, unrund, 5 % / 15 % Ausreisser, kombiniert),
Boegen 45-360 Grad, N 200/1000, BHD 20/40 cm, sigma 5 mm. Je Fall: geometrischer Fit auf
allen Punkten (geou) und auf den RANSAC-Inliern (geourob), mit u, Schranken-Term u_c und
ueberdecktem Bogen.

  python scripts/paperC_uncert_mc.py --out Paper_ODT/Forst_Benchmark_Paper/results/uncert_mc.csv
"""
import argparse
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np
import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parent))
import paperC_uncert as pu                                 # noqa: E402
from arc_error_mc_real import sample                       # noqa: E402

SCEN = ["ideal", "unrund", "ausr5", "ausr15", "komb"]


def cell(a):
    scen, th, n, d, reps, seed = a
    rng = np.random.default_rng(seed)
    out = []
    for rep in range(reps):
        pts, true = sample(rng, scen, d / 200, th, n, .005)
        sl = pts[np.abs(pts[:, 2] - 1.3) <= .25]
        row = {"scenario": scen, "arc_deg": th, "n_pts": n, "dbh_cm": d, "rep": rep, "true_cm": round(true, 3)}
        for m, rob in (("geou", False), ("geourob", True)):
            e, u, sp, uc = pu.estimate_with_u(sl, robust=rob)
            row.update({f"{m}_cm": e, f"{m}_u_cm": u, f"{m}_uc_cm": uc, f"{m}_span_cm": sp})
        out.append(row)
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("--reps", type=int, default=50)
    ap.add_argument("--jobs", type=int, default=2)
    ap.add_argument("--seed", type=int, default=777000)
    a = ap.parse_args()
    cells = [(s, th, n, d, a.reps, a.seed + k) for k, (s, th, n, d) in enumerate(
        (s, th, n, d) for s in SCEN for th in np.arange(45, 361, 22.5) for n in (200, 1000) for d in (20, 40))]
    with Pool(a.jobs) as p:
        rows = sum(p.map(cell, cells), [])
    pd.DataFrame(rows).round(4).to_csv(a.out, index=False)
    print("->", a.out, len(rows))


if __name__ == "__main__":
    main()

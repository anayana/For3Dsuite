#!/usr/bin/env python3
"""paperC_real.py -- BHD-Fehler vs. Bogen an ECHTEN Stammquerschnitten (Paper C, Abschn. 3.4).

Eingabe: Brusthoehenband einer gelabelten Plotwolke (ext_band.py; SegmentedForests:
Klasse 3 = Stamm). Vorgehen:
  1. Stammpunkte (Klasse --stem-class) im Band 1,05-1,55 m ueber Grund nach XY clustern.
  2. Nur Staemme mit >= 330 Grad belegter Rundum-Abdeckung (1-Grad-Klassen ueber
     den Kasa-Mittelpunkt) und >= 300 Punkten gelten als Referenz; Referenz-BHD =
     Median von Kasa, geometrischem, RANSAC- und Zylinderfit (mind. 3 gueltig) auf ALLEN Punkten (es gibt keinen Feld-BHD).
  3. Abdeckung kuenstlich reduzieren: nur ein zusammenhaengender Bogen theta bleibt
     (zufaellige Lage, 10 Wiederholungen); dazu optional die NICHT-Stamm-Punkte des
     Bandes im Umkreis (Aeste, Strauch) als reale Ausreisser (--with-clutter).
  4. Verfahren wie in arc_error_mc_real.py; Fehler gegen den Referenz-BHD.

  python scripts/paperC_real.py extdata/segforests/plot_06_band.npz --out Paper_ODT/Forst_Benchmark_Paper/results/real_plot06.csv
"""
import argparse
import csv
import sys
from pathlib import Path

import numpy as np

REPO = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPO / "scripts"))
import dbh_methods as dm                                   # noqa: E402
from arc_error_mc_real import m_hough, m_robust            # noqa: E402
from validate_detection_gt import cluster_xy               # noqa: E402

ARCS = [45, 67.5, 90, 112.5, 135, 157.5, 180, 202.5, 225, 270, 315, 360]
METHODS = ["kreisfit", "geofit", "ransac", "zylinder", "hough", "robust"]


UMETHODS = {"geou": False, "geourob": True}   # geometrischer Fit + Unsicherheit u (paperC_uncert); rob = auf RANSAC-Inliern


def estimate(pts, methods=None):
    """BHD je Verfahren; methods = Teilmenge von METHODS (Neuberechnung einzelner Spalten).
    Fuer geou/geourob kommt zusaetzlich <m>_u (Unsicherheit des BHD in cm) zurueck."""
    methods = methods or METHODS
    sl = pts[np.abs(pts[:, 2] - 1.3) <= .25]
    if len(sl) < 12:
        return {k: None for m in methods for k in ([m, m + "_u", m + "_uc", m + "_span"] if m in UMETHODS else [m])}
    out = {}
    for m in [m for m in methods if m in UMETHODS]:
        import paperC_uncert as pu
        e, u, sp, uc = pu.estimate_with_u(sl, robust=UMETHODS[m])
        out[m] = None if e is None else round(e, 1)
        out[m + "_u"] = None if u is None else round(u, 2)
        out[m + "_uc"] = None if uc is None else round(uc, 3)
        out[m + "_span"] = None if sp is None else round(sp, 1)
    methods = [m for m in methods if m not in UMETHODS]
    f = {"kreisfit": lambda: dm.m_kreisfit(sl)[0], "geofit": lambda: dm.m_geofit(sl), "ransac": lambda: dm.m_ransac(sl)[0],
         "zylinder": lambda: dm.m_zylinder(pts[(pts[:, 2] >= 1.0) & (pts[:, 2] <= 1.6)])[0],
         "hough": lambda: m_hough(sl), "robust": lambda: m_robust(sl),
         # Empfindlichkeit (paperC_sensitivity.py): andere Einstellungen
         "hough_raw": lambda: m_hough(sl, normalize=False), "ransac6": lambda: dm.m_ransac(sl, tol=.006)[0],
         "ransac24": lambda: dm.m_ransac(sl, tol=.024)[0]}
    out.update({m: f[m]() for m in methods})
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("band"); ap.add_argument("--out", required=True)
    ap.add_argument("--stem-class", type=int, default=3)
    ap.add_argument("--reps", type=int, default=10)
    ap.add_argument("--with-clutter", action="store_true")
    ap.add_argument("--seed", type=int, default=11)
    ap.add_argument("--methods", help="nur diese Verfahren rechnen (kommagetrennt); Referenz bleibt aus allen")
    a = ap.parse_args()
    meth = a.methods.split(",") if a.methods else METHODS
    rng = np.random.default_rng(a.seed)
    d = np.load(a.band)
    P = np.stack([d["x"], d["y"], d["hag"]], 1).astype(np.float64)
    cls = d["cls"]
    stem = P[(cls == a.stem_class) & (P[:, 2] >= 1.0) & (P[:, 2] <= 1.6)]
    other = P[(cls != a.stem_class) & (P[:, 2] >= 1.0) & (P[:, 2] <= 1.6)]
    comps = cluster_xy(stem, cell=.05, min_pts=300)
    rows, nref = [], 0
    for ci, idx in enumerate(comps):
        S = stem[idx]
        fit = dm.fit_circle(S[:, 0], S[:, 1])
        if fit is None or not (dm.R_MIN <= fit[2] <= dm.R_MAX):
            continue
        cx, cy = fit[0], fit[1]
        ang = np.degrees(np.arctan2(S[:, 1] - cy, S[:, 0] - cx))
        cov = np.count_nonzero(np.histogram(ang, bins=360, range=(-180, 180))[0])
        if cov < 330:
            continue
        # Referenz nur aus den vier Kleinste-Quadrate-Verfahren (unabhaengig von Hough/Huber)
        full = {m: v for m, v in estimate(S, ["kreisfit", "geofit", "ransac", "zylinder"]).items() if v is not None}
        if len(full) < 3:
            continue
        ref = float(np.median(list(full.values())))
        nref += 1
        near = other[np.hypot(other[:, 0] - cx, other[:, 1] - cy) < fit[2] + .3] if a.with_clutter else other[:0]
        for th in ARCS:
            for rep in range(a.reps):
                mid = rng.uniform(-180, 180)
                dlt = (ang - mid + 180) % 360 - 180
                keep = np.abs(dlt) <= th / 2
                if a.with_clutter and len(near):
                    an = np.degrees(np.arctan2(near[:, 1] - cy, near[:, 0] - cx))
                    kn = np.abs((an - mid + 180) % 360 - 180) <= th / 2
                    X = np.vstack([S[keep], near[kn]])
                else:
                    X = S[keep]
                est = estimate(X, meth)
                row = {"stem": ci, "ref_dbh_cm": round(ref, 2), "arc_deg": th, "rep": rep, "n_pts": int(keep.sum())}
                for m, v in est.items():
                    row[f"{m}_cm"] = "" if v is None else v
                rows.append(row)
    out = Path(a.out); out.parent.mkdir(parents=True, exist_ok=True)
    with open(out, "w", newline="") as fh:
        w = csv.DictWriter(fh, fieldnames=list(rows[0].keys())); w.writeheader(); w.writerows(rows)
    print(f"-> {out}: {nref} Referenzstaemme, {len(rows)} Faelle")


if __name__ == "__main__":
    main()

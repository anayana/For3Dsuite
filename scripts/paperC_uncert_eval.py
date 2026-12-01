#!/usr/bin/env python3
"""paperC_uncert_eval.py -- Unsicherheit u je Stamm pruefen (Paper C).

Datensaetze: Monte Carlo (results/uncert_mc.csv), SegmentedForests mit/ohne Umgebungspunkte und
LAUT (results/uncert_real/), HELIOS++ und mobile Laufwege (results/helios_u_*.csv, mls_*.csv).
Je Datensatz und Variante (geou: geometrischer Fit auf allen Punkten; geourob: auf RANSAC-Inliern):
  - Abdeckung |Fehler| <= u und <= 2u fuer u aus dem Monte Carlo (k = 1, eps0 = 0,094) und fuer
    die an SegmentedForests (sauber) kalibrierte Form (k = 4, eps0 = 0,25)
  - Trennschaerfe fuer Fehler > 2 cm (AUC) von u und vom Bogen
  - Bogenregel (>= 202,5 Grad) allein und zusammen mit u <= 2 cm: Annahmeanteil, Anteil <= 2 cm

  python scripts/paperC_uncert_eval.py -> results/uncert_summary.csv
"""
import glob
import sys
from pathlib import Path

import numpy as np
import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parent))
import paperC_uncert as pu                                 # noqa: E402

RES = Path(__file__).resolve().parents[1] / "Paper_ODT" / "Forst_Benchmark_Paper" / "results"
EPS = np.vectorize(pu.eps_shape)
FORMS = {"MC": (1.0, pu.EPS0), "calibrated": (pu.K_REAL, pu.EPS0_REAL)}


def u_of(d, m, k, e0):
    return np.hypot(k * d[f"{m}_uc_cm"], d[f"{m}_cm"] * e0 / pu.EPS0 * EPS(d[f"{m}_span_cm"].fillna(0)))


def auc(score, bad):
    r = pd.Series(score).rank().values
    n1, n0 = bad.sum(), (~bad).sum()
    return (r[bad].sum() - n1 * (n1 + 1) / 2) / (n1 * n0) if n1 and n0 else np.nan


def datasets():
    out = {}
    def cat(pat):
        fs = sorted(glob.glob(str(RES / pat)))
        return pd.concat([pd.read_csv(f) for f in fs]) if fs else None
    mc = cat("uncert_mc.csv")
    if mc is not None:
        for s in ("ideal", "unrund", "ausr15", "komb"):
            d = mc[mc.scenario == s].assign(ref=lambda x: x.true_cm); out[f"MC {s}"] = d
    for k, pat in (("SegmentedForests, stem points", "uncert_real/sf_clean_*.csv"),
                   ("SegmentedForests, with surroundings", "uncert_real/sf_clutter_*.csv")):
        d = cat(pat)
        if d is not None:
            out[k] = d.assign(ref=d.ref_dbh_cm)
    d = cat("uncert_real/laut_*.csv")
    if d is not None:
        d = d[d.kind == "reduced"]
        out["LAUT (field DBH)"] = d.assign(ref=d.dbh_field_cm, arc_deg=d.arc5_deg)
    d = cat("helios_u_S*.csv")
    if d is not None:
        out["HELIOS++ TLS"] = d.assign(ref=d.dbh_true_cm, arc_deg=d.arc_geo_deg)
    fs = [f for f in sorted(glob.glob(str(RES / "mls_S*.csv"))) if "_ast" not in f]     # ohne Aeste wie TLS
    d = pd.concat([pd.read_csv(f) for f in fs]) if fs else None
    if d is not None and "geou_uc_cm" in d:
        out["HELIOS++ mobile"] = d.assign(ref=d.dbh_true_cm, arc_deg=d.arc_geo_deg)
    return out


def main():
    rows = []
    for name, d in datasets().items():
        for m in ("geou", "geourob"):
            ok = d[f"{m}_cm"].notna() & d[f"{m}_uc_cm"].notna()
            D = d[ok].copy()
            if not len(D):
                continue
            D["e"] = (D[f"{m}_cm"] - D.ref).abs()
            r = {"dataset": name, "variant": m, "n": len(D), "valid_pct": 100 * ok.mean()}
            for lab, (k, e0) in FORMS.items():
                u = u_of(D, m, k, e0)
                r[f"cov1_{lab}_pct"] = 100 * (D.e <= u).mean()
                r[f"cov2_{lab}_pct"] = 100 * (D.e <= 2 * u).mean()
            u = u_of(D, m, *FORMS["calibrated"])
            bad = (D.e > 2).values
            r["auc_u"] = auc(u.values, bad)
            if "arc_deg" in D:
                r["auc_arc"] = auc(-D.arc_deg.values + np.random.default_rng(0).uniform(0, 1e-3, len(D)), bad)
                a = D.arc_deg >= 202.5
                c = a & (u <= 2)
                r.update({"arc_rule_acc_pct": 100 * a.mean(), "arc_rule_within2_pct": 100 * (D.e[a] <= 2).mean(),
                          "arc_u_rule_acc_pct": 100 * c.mean(), "arc_u_rule_within2_pct": 100 * (D.e[c] <= 2).mean()})
            rows.append(r)
    R = pd.DataFrame(rows).round(3)
    R.to_csv(RES / "uncert_summary.csv", index=False)
    pd.set_option("display.width", 250)
    print(R.round(1).to_string())


if __name__ == "__main__":
    main()

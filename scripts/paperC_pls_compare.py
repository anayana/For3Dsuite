#!/usr/bin/env python3
"""paperC_pls_compare.py -- echte mobile (PLS, ZEB Horizon) gegen statische (TLS) Daten auf denselben
LAUT-Baeumen, Fehler gegen den Feld-BHD (Paper C).

Eingaben: results/laut/plot_*.csv (TLS, sechs Verfahren), results/uncert_real/laut_*.csv (TLS, geou/
geourob), results/laut_pls/plot_*.csv (PLS, alle Verfahren und geou/geourob; paperC_laut.py --sensor pls).
Verglichen werden nur Baeume, die in beiden Wolken beobachtet sind (kind = observed).

  python scripts/paperC_pls_compare.py -> results/pls_vs_tls.csv, results/pls_vs_tls_arc.csv
"""
import glob
import sys
from pathlib import Path

import numpy as np
import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parent))
import paperC_uncert as pu                                 # noqa: E402

RES = Path(__file__).resolve().parents[1] / "Paper_ODT" / "Forst_Benchmark_Paper" / "results"
METH = ["kreisfit", "geofit", "ransac", "zylinder", "hough", "robust", "geou", "geourob"]
KEY = ["plot", "tree"]


def cat(pat):
    return pd.concat([pd.read_csv(f) for f in sorted(glob.glob(str(RES / pat)))])


def u_cal(d, m):
    return [pu.combine(c, sp, e, pu.K_REAL, pu.EPS0_REAL) if pd.notna(c) and pd.notna(e) else np.nan
            for c, sp, e in zip(d[f"{m}_uc_cm"], d[f"{m}_span_cm"].fillna(0), d[f"{m}_cm"])]


def main():
    tls = cat("laut/plot_*.csv")
    tu = cat("uncert_real/laut_*.csv")
    tu_obs = tu[tu.kind == "observed"][KEY + [c for c in tu if c.startswith("geou")]]
    tls_obs = tls[tls.kind == "observed"].merge(tu_obs, on=KEY, how="left")
    pls = cat("laut_pls/plot_*.csv")
    pls_obs = pls[pls.kind == "observed"]
    both = tls_obs.merge(pls_obs, on=KEY, suffixes=("_tls", "_pls"))
    both = both[(both.n_pts_tls >= 20) & (both.n_pts_pls >= 20)]
    rows = []
    for s in ("tls", "pls"):
        d = both
        r = {"sensor": s, "trees": len(d), "plots": d["plot"].nunique(),
             "arc_median": d[f"arc5_deg_{s}"].median(), "arc_ge180_pct": 100 * (d[f"arc5_deg_{s}"] >= 180).mean(),
             "arc_ge270_pct": 100 * (d[f"arc5_deg_{s}"] >= 270).mean(),
             "sector_rule_pct": 100 * (d[f"arc_sec_deg_{s}"] >= 202.5).mean(),
             "pts_median": d[f"n_pts_{s}"].median()}
        for m in METH:
            c = f"{m}_cm_{s}"
            if c not in d:
                continue
            e = d[c] - d.dbh_field_cm_tls
            r[f"{m}_within2_pct"] = 100 * (e.abs() <= 2).mean()
            r[f"{m}_rmse_cm"] = float(np.sqrt(np.nanmean(e ** 2)))
            r[f"{m}_bias_cm"] = float(np.nanmean(e))
            r[f"{m}_fail_pct"] = 100 * d[c].isna().mean()
        for m in ("geou", "geourob"):
            if f"{m}_uc_cm_{s}" in d:
                dd = d.rename(columns=lambda x: x[:-4] if x.endswith("_" + s) else x)
                u = pd.Series(u_cal(dd, m), index=d.index)
                e = (d[f"{m}_cm_{s}"] - d.dbh_field_cm_tls).abs()
                ok = e.notna() & u.notna()
                r[f"{m}_cov2u_pct"] = 100 * (e[ok] <= 2 * u[ok]).mean()
                acc = ok & (u <= 2)
                r[f"{m}_u2_acc_pct"] = 100 * acc.mean()
                r[f"{m}_u2_within2_pct"] = 100 * (e[acc] <= 2).mean()
        rows.append(r)
    R = pd.DataFrame(rows).round(2)
    R.to_csv(RES / "pls_vs_tls.csv", index=False)
    # gleiche Baeume, kuenstlich reduzierter Bogen: ist die Schwelle sensorunabhaengig?
    red = {"tls": tls[tls.kind == "reduced"], "pls": pls[pls.kind == "reduced"]}
    common = red["tls"][KEY].drop_duplicates().merge(red["pls"][KEY].drop_duplicates(), on=KEY)   # in beiden >= 330 Grad
    arc = []
    for s, d in red.items():
        d = d.merge(common, on=KEY)
        for th, g in d.groupby("arc5_deg"):
            r = {"sensor": s, "arc_deg": th, "n": len(g)}
            for m in ("kreisfit", "geofit", "ransac", "robust"):
                r[f"{m}_within2_pct"] = 100 * ((g[f"{m}_cm"] - g.dbh_field_cm).abs() <= 2).mean()
            arc.append(r)
    A = pd.DataFrame(arc).round(1)
    A.to_csv(RES / "pls_vs_tls_arc.csv", index=False)
    pd.set_option("display.width", 250)
    print(R.T.to_string())
    print(A.to_string())


if __name__ == "__main__":
    main()

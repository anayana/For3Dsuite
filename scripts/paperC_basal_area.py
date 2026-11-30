#!/usr/bin/env python3
"""paperC_basal_area.py -- Grundflaeche je Flaeche (m2/ha) aus geschaetzten BHD (Paper C).

HELIOS (S1a-S1c, S1b-B mit Aesten): wahre Grundflaeche der Kernstaemme gegen
  (a) alle Schaetzungen (fehlgeschlagene Fits fehlen),
  (b) nur Staemme, die die 3DFin-Sektorregel erfuellen (>= 9/16 Sektoren, arc_deg >= 202.5).
Echte Plots (3DFin, reduzierte Abdeckung): Grundflaeche der akzeptierten 3DFin-BHD gegen die
3DFin-Referenz der vollen Wolke.
Relativer Fehler in %, Mittel ueber Wiederholungen (Zufallsanordnung: 10 Ziehungen).

  python scripts/paperC_basal_area.py  -> results/basal_area_helios.csv, results/basal_area_fin.csv
"""
from pathlib import Path

import numpy as np
import pandas as pd

RES = Path(__file__).resolve().parents[1] / "Paper_ODT" / "Forst_Benchmark_Paper" / "results"
G = lambda d_cm: np.pi / 4 * (np.asarray(d_cm, float) / 100) ** 2


def helios():
    rows = []
    for sc in ("S1a", "S1b", "S1c", "S1b_ast"):              # S1b_ast = S1b-B (Aeste in Brusthoehe)
        h = pd.read_csv(RES / f"helios_{sc}.csv")
        for (lay, n, rep), g in h.groupby(["layout", "n_scans", "rep"]):
            true = G(g.dbh_true_cm).sum()
            acc = g.arc_deg >= 202.5
            r = {"scene": sc, "layout": lay, "n_scans": n, "rep": rep, "accepted_pct": 100 * acc.mean()}
            for m in ("kreisfit", "ransac"):
                d = g[f"{m}_cm"].fillna(0)
                r[f"{m}_all_pct"] = 100 * (G(d).sum() / true - 1)
                r[f"{m}_rule_pct"] = 100 * (G(d.where(acc, 0)).sum() / true - 1)
            rows.append(r)
    R = pd.DataFrame(rows)
    R.to_csv(RES / "basal_area_helios.csv", index=False)
    return R.groupby(["scene", "layout", "n_scans"]).mean(numeric_only=True).drop(columns="rep").round(1)


def fin():
    rows = []
    for f in sorted((RES / "fin_real").glob("fin_*.csv")):
        d = pd.read_csv(f)
        d = d[d.stem >= 0]
        for (lay, n), g in d.groupby(["layout", "n_scans"]):
            true = G(g.ref_dbh_cm).sum()
            est = pd.to_numeric(g.fin_dbh_cm, errors="coerce").fillna(0)
            rows.append({"plot": f.stem, "layout": lay, "n_scans": n, "stems": len(g),
                         "accepted_pct": 100 * (est > 0).mean(), "ba_pct": 100 * (G(est).sum() / true - 1)})
    R = pd.DataFrame(rows)
    R.to_csv(RES / "basal_area_fin.csv", index=False)
    # gepoolt ueber alle Plots (Zahlen im Text)
    d = pd.concat([pd.read_csv(f) for f in sorted((RES / "fin_real").glob("fin_*.csv"))])
    d = d[d.stem >= 0].assign(est=lambda x: pd.to_numeric(x.fin_dbh_cm, errors="coerce").fillna(0))
    for (lay, n), g in d.groupby(["layout", "n_scans"]):
        acc = g.est > 0
        print(f"gepoolt {lay} {n}: akzeptiert {100 * acc.mean():.0f} %, Grundflaeche "
              f"{100 * (G(g.est).sum() / G(g.ref_dbh_cm).sum() - 1):+.0f} %, Fehler akzeptierte "
              f"{100 * (G(g.est[acc]).sum() / G(g.ref_dbh_cm[acc]).sum() - 1):+.1f} %, Anteil Referenz-G "
              f"{100 * G(g.ref_dbh_cm[acc]).sum() / G(g.ref_dbh_cm).sum():.0f} %")
    return R.groupby(["layout", "n_scans"])[["accepted_pct", "ba_pct"]].describe(percentiles=[.5]).round(1)


if __name__ == "__main__":
    pd.set_option("display.width", 250)
    print(helios().to_string())
    print(fin().to_string())

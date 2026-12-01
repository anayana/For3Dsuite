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

import sys

import numpy as np
import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parent))
import paperC_uncert as pu                                 # noqa: E402

RES = Path(__file__).resolve().parents[1] / "Paper_ODT" / "Forst_Benchmark_Paper" / "results"
G = lambda d_cm: np.pi / 4 * (np.asarray(d_cm, float) / 100) ** 2


U_MAX = 2.0      # Annahmeregel ueber die (kalibrierte) Unsicherheit: u <= 2 cm (paperC_uncert)


def imputed(d, acc):
    """Grundflaeche mit Mittelwert-Imputation: abgelehnte Staemme erhalten die mittlere
    Grundflaeche der angenommenen desselben Plots."""
    g = G(d.where(acc, 0))
    return g.sum() + (~acc).sum() * (G(d[acc]).mean() if acc.any() else 0.0)


def shrunk(d, u, acc_any):
    """Schrumpfschaetzer: BHD zum Plotmittel der Schaetzungen hin gezogen, Gewicht
    w = tau^2 / (tau^2 + u^2), tau^2 = Streuung der BHD mit u <= U_MAX (Empirical Bayes)."""
    ok = d.notna() & u.notna()
    good = ok & (u <= U_MAX)
    if good.sum() < 3:
        return np.nan
    mu, tau2 = d[good].mean(), d[good].var()
    w = tau2 / (tau2 + u.where(ok, np.inf) ** 2)
    est = (w * d.fillna(mu) + (1 - w) * mu).where(ok, mu)
    return G(est).sum()


def helios():
    rows = []
    for sc in ("S1a", "S1b", "S1c", "S1b_ast"):              # S1b_ast = S1b-B (Aeste in Brusthoehe)
        h = pd.read_csv(RES / f"helios_{sc}.csv")
        fu = RES / f"helios_u_{sc}.csv"                     # Neuberechnung mit Unsicherheit u (nur S1b)
        if fu.exists():
            hu = pd.read_csv(fu)
            h = hu[[c for c in hu if c.startswith("geou") or c in ("layout", "n_scans", "rep", "stem")]].merge(
                h, on=["layout", "n_scans", "rep", "stem"])
        for (lay, n, rep), g in h.groupby(["layout", "n_scans", "rep"]):
            true = G(g.dbh_true_cm).sum()
            acc = g.arc_deg >= 202.5
            r = {"scene": sc, "layout": lay, "n_scans": n, "rep": rep, "accepted_pct": 100 * acc.mean()}
            for m in ("kreisfit", "ransac"):
                d = g[f"{m}_cm"].fillna(0)
                r[f"{m}_all_pct"] = 100 * (G(d).sum() / true - 1)
                r[f"{m}_rule_pct"] = 100 * (G(d.where(acc, 0)).sum() / true - 1)
                r[f"{m}_rule_imp_pct"] = 100 * (imputed(d, acc & (d > 0)) / true - 1)
            for m in ("geou", "geourob"):                     # Unsicherheit u je Stamm (falls gerechnet)
                if f"{m}_u_cm" not in g:
                    continue
                d = g[f"{m}_cm"]
                u = pd.Series([pu.combine(c, sp, e, pu.K_REAL, pu.EPS0_REAL) if pd.notna(c) and pd.notna(e) else np.nan
                               for c, sp, e in zip(g[f"{m}_uc_cm"], g[f"{m}_span_cm"].fillna(0), d)], index=g.index)
                ua = d.notna() & (u <= U_MAX)
                r[f"{m}_uacc_pct"] = 100 * ua.mean()
                r[f"{m}_all_pct"] = 100 * (G(d.fillna(0)).sum() / true - 1)
                r[f"{m}_urule_pct"] = 100 * (G(d.where(ua, 0)).sum() / true - 1)
                r[f"{m}_urule_imp_pct"] = 100 * (imputed(d.fillna(0), ua) / true - 1)
                r[f"{m}_shrink_pct"] = 100 * (shrunk(d, u, ua) / true - 1)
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
            acc = est > 0
            rej = (g.detected == 1) & ~acc                    # detektiert, aber ohne BHD
            imp = G(est).sum() + rej.sum() * (G(est[acc]).mean() if acc.any() else 0.0)
            rows.append({"plot": f.stem, "layout": lay, "n_scans": n, "stems": len(g),
                         "accepted_pct": 100 * acc.mean(), "detected_pct": 100 * (g.detected == 1).mean(),
                         "ba_pct": 100 * (G(est).sum() / true - 1), "ba_imp_pct": 100 * (imp / true - 1)})
    R = pd.DataFrame(rows)
    R.to_csv(RES / "basal_area_fin.csv", index=False)
    # gepoolt ueber alle Plots (Zahlen im Text)
    d = pd.concat([pd.read_csv(f).assign(plot_file=f.stem) for f in sorted((RES / "fin_real").glob("fin_*.csv"))])
    d = d[d.stem >= 0].assign(est=lambda x: pd.to_numeric(x.fin_dbh_cm, errors="coerce").fillna(0))
    for (lay, n), g in d.groupby(["layout", "n_scans"]):
        acc = g.est > 0
        print(f"gepoolt {lay} {n}: akzeptiert {100 * acc.mean():.0f} %, Grundflaeche "
              f"{100 * (G(g.est).sum() / G(g.ref_dbh_cm).sum() - 1):+.0f} %, Fehler akzeptierte "
              f"{100 * (G(g.est[acc]).sum() / G(g.ref_dbh_cm[acc]).sum() - 1):+.1f} %, Anteil Referenz-G "
              f"{100 * G(g.ref_dbh_cm[acc]).sum() / G(g.ref_dbh_cm).sum():.0f} %")
    for (lay, n), g in d.groupby(["layout", "n_scans"]):
        tot = G(g.ref_dbh_cm).sum(); imp = 0.0
        for _, gg in g.groupby("plot_file"):
            a = gg.est > 0; r = (gg.detected == 1) & ~a
            imp += G(gg.est[a]).sum() + (r.sum() * G(gg.est[a]).mean() if a.any() else 0.0)
        print(f"gepoolt {lay} {n}: mit Mittelwert-Imputation der detektierten, abgelehnten Staemme "
              f"{100 * (imp / tot - 1):+.0f} %")
    return R.groupby(["layout", "n_scans"])[["accepted_pct", "ba_pct", "ba_imp_pct"]].describe(percentiles=[.5]).round(1)


if __name__ == "__main__":
    pd.set_option("display.width", 250)
    print(helios().to_string())
    print(fin().to_string())

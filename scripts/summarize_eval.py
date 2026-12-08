#!/usr/bin/env python3
"""summarize_eval.py -- Tabelle fuer Paper A aus eval_polyhaven/ergebnisse.csv.

'brauchbar' = Panorama geschrieben, deckt >= 95 % der Sphaere ab und keine
Kamera liegt nach der Eichung mehr als 5 Grad daneben.
"""
import csv
import statistics as st
import sys
from pathlib import Path

f = Path(sys.argv[1] if len(sys.argv) > 1 else
         "Paper_ODT/Panorama_Pipeline_Paper/eval_polyhaven/ergebnisse.csv")
rows = list(csv.DictReader(f.open(encoding="utf-8")))
scenes = sorted({r["szene"] for r in rows})
print(f"{len(scenes)} Szenen")
num = lambda r, k: float(r[k]) if r.get(k) not in ("", None) else None  # noqa: E731
for z in ("stitching", "hugin_pinhole", "opencv", "reprojektion"):
    R = [r for r in rows if r["zweig"] == z]
    ok = [r for r in R if r["status"] == "ok"]
    use = [r for r in ok if num(r, "abdeckung_pct") >= 95
           and (num(r, "fehlregistriert") or 0) == 0]
    def agg(sel, k):
        v = [num(r, k) for r in sel if num(r, k) is not None]
        if not v:
            return "-"
        return f"{st.median(v):.3g} [{st.quantiles(v, n=4)[0]:.3g}-{st.quantiles(v, n=4)[2]:.3g}]" if len(v) > 3 else f"{st.median(v):.3g}"
    nfehl = sum(1 for r in ok if (num(r, "fehlregistriert") or 0) > 0)
    print(f"\n{z}: abgeschlossen {len(ok)}/{len(R)}, brauchbar {len(use)}/{len(R)}, "
          f"mit Fehlregistrierung {nfehl}")
    for lab, sel in (("alle abgeschlossenen", ok), ("brauchbare", use)):
        print(f"  {lab:22} PSNR {agg(sel,'psnr_db')}  SSIM {agg(sel,'ssim')}  "
              f"Abd {agg(sel,'abdeckung_pct')}  Versatz {agg(sel,'versatz_median_px')}  "
              f"Rot {agg(sel,'rotfehler_grad')}  s {agg(sel,'sekunden')}")

# Code and results for: "How much of the stem must a terrestrial laser scanner see?"

Author: Angel Naya. Licence of the code: GPL-3.0-or-later (LICENSE).
Result tables: CC BY 4.0.

## Contents
- `scripts/` – all computations:
  - Monte Carlo: `arc_error_mc.py` (ideal grid), `arc_error_mc_real.py` (perturbations, all six estimators)
  - Estimators: `dbh_methods.py` (+ `inventory_from_cloud.py`, `validate_detection_gt.py` for helpers)
  - HELIOS++ 2.2.2: `paperC_scene.py` (scenes, `--branches` for S1b-B), `paperC_run.py` + `helios_run.py` + `paperC_pack.py` (simulation), `paperC_eval.py` (evaluation)
  - Real data: `paperC_real.py` (SegmentedForests), `paperC_laut.py` (LAUT), `paperC_3dfin_real.py` (3DFin with reduced coverage)
  - `paperC_bootstrap.py`, `paperC_basal_area.py` (plot-level basal area, imputation and shrinkage, Table 3), `paperC_figures.py` (Figures 1–9 from the result tables)
  - Per-stem uncertainty: `paperC_uncert.py` (method), `paperC_uncert_mc.py` (Monte Carlo), `paperC_uncert_eval.py` (calibration and tests, Table 4)
  - Mobile laser scanning along walking paths: `paperC_mls.py`
  - Real hand-held (PLS) versus TLS scans of the LAUT plots: `paperC_laut.py --sensor pls`, `paperC_pls_compare.py` (Table 6)
  - Sensitivity of RANSAC and Hough settings: `paperC_sensitivity.py`
  - Breast-height band extraction from the original point clouds: `ext_band.py`
- `results/` – all result tables behind the paper.
- `figures/` – Figures 1–9 as in the paper (PDF and PNG).
- `workflows/` – CI workflows used for the 3DFin and Hough runs and for downloading the open data
  (with `ci_fetch_one.py`, `zenodo_zip_pick.py`; `paperC_merge_recompute.py` merges their results).

## Third-party data (not included; cite and download from the original sources)
- SegmentedForests: Laino et al. (2026), doi:10.5281/zenodo.17396681 (MIT)
- LAUT: Gollob et al. (2020), doi:10.5281/zenodo.3698956 (CC BY 4.0)

Software: Python 3.12/3.13, NumPy, SciPy, pandas, scikit-image 0.26, HELIOS++ 2.2.2 (conda-forge),
3DFin 0.6.0 with dendromatics 0.7.0.

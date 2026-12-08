# Online Resource 1

**How much of the stem must a terrestrial laser scanner see? Diameter error as a function of circumferential coverage, and what it means for scan design**

## S1 Sensitivity to estimator settings

### S1.1 Methods

To check that the comparison does not hinge on default settings, RANSAC was rerun with inlier tolerances
of 6 and 24 mm, without the 90° arc constraint and with 2000 iterations, and the Hough transform with a
0.5 cm coarse raster and with unnormalised accumulators, in the Monte Carlo scenarios (ideal,
non-circular, 15 % outliers, combined; 50 replicates per cell; `scripts/paperC_sensitivity.py`) and on
the SegmentedForests stems.

### S1.2 Results

RANSAC was insensitive to its settings. Averaged over arcs, scenarios and diameters in the Monte Carlo
experiment, the share within 2 cm changed by at most one percentage point without the arc constraint or
with 2000 iterations; a tolerance of 6 mm raised it for round stems (95 % instead of 87 % in the ideal
case) but not for non-circular ones (75–76 % for all tolerances), and 24 mm changed it by at most two
points. On the SegmentedForests stems, 24 mm performed slightly better than 12 mm (79 % versus 75 % at
270° and 91 % versus 87 % at full coverage), confirming that the 12 mm tolerance excludes valid points
on rough bark; 6 mm performed slightly worse. Hough, in contrast, depended strongly on the accumulator
normalisation: without normalisation it reached 87–88 % within 2 cm in the ideal and outlier scenarios
instead of 64–67 %, and on the SegmentedForests stems 67 % instead of 17 % at 270°, while a finer coarse
raster did not help. Even unnormalised, Hough remained the weakest estimator on real stems (72 % at full
coverage versus 87 % for RANSAC), so that the ranking of the estimators does not depend on these choices,
but the absolute values reported for Hough should be read as those of the scikit-image default.


## Supplementary figures

![**Fig. S1** Effect of branches at breast height: share of stems within ±2 cm versus geometrically visible arc in (a) stand S1b and (b) the same stand with branches crossing the 1.05–1.55 m band (S1b-B); stem and branch points are segmented together, as after a real stem segmentation. Dotted line: 202.5°.](figures/fig3_branches.png){width=16cm}

![**Fig. S2** Occupied 22.5° sectors (3DFin rule) versus geometrically visible arc in the HELIOS++ simulations; boxes show quartiles, whiskers 1.5 IQR. Dashed lines: 202.5° sector rule and 180° visible arc.](figures/fig4_sector_vs_geometric.png){width=16cm}

## Supplementary tables

**Table S1.** Coverage thresholds (°) in the Monte Carlo experiment: smallest arc from which RMSE ≤ 2 cm,
|bias| ≤ 1 cm and failure ≤ 10 % hold for all larger arcs, at σ = 5 mm. Ranges span DBH 20 and 40 cm
and N = 200 and 1000 points. "never": threshold not reached at any arc up to 360°; *: reached only
for DBH 20 cm.

| Scenario | Kasa | Geometric | RANSAC | Cylinder | Huber | Hough |
|---|---|---|---|---|---|---|
| Ideal | 112.5–135 | 45–67.5 | 112.5–135 | 112.5–135 | 45–67.5 | 180–225 |
| Non-circular | 135–202.5 | 90–202.5 | 135–202.5 | 135–202.5 | 90–202.5 | 202.5* |
| 5 % outliers | never | never | 112.5–135 | never | 135–270 | 180–225 |
| 15 % outliers | never | never | 112.5–135 | never | 157.5–270 | 202.5–247.5 |
| 5 mm offset | 135 | 45–67.5 | 112.5–135 | 135 | 45–67.5 | 180–202.5 |
| 10 mm offset | 135 | 45–67.5 | 112.5–135 | 135 | 45–67.5 | 180–360 |
| Combined | never | never | 135–180 | never | 180–225 | 202.5* |

**Table S2.** Relative error (%) of plot basal area in the HELIOS++ stands for the Kasa fit, using all
estimates ("all") or only stems that pass the 3DFin sector rule ("rule"; share of accepted stems in %
in brackets). Stems without an (accepted) diameter contribute zero. Random: mean of 10 draws.

| Configuration | S1a all | S1a rule | S1b all | S1b rule | S1c all | S1c rule |
|----------------|--------|-----------|--------|-----------|--------|-----------|
| Grid, 1 | −11.1 | −90.8 (11) | −2.1 | −91.4 (10) | −31.7 | −90.7 (10) |
| Grid, 2 | −0.4 | −63.2 (38) | −8.2 | −63.7 (32) | −2.9 | −68.8 (30) |
| Grid, 3 | +1.5 | −37.6 (64) | −2.9 | −41.5 (55) | +4.0 | −33.9 (60) |
| Grid, 4 | +2.1 | −5.7 (91) | +1.5 | −15.5 (79) | +2.4 | −12.8 (83) |
| Grid, 6 | +1.9 | −2.6 (96) | +1.3 | −2.8 (95) | +2.5 | −2.0 (94) |
| Grid, 9 | +0.5 | +0.5 (100) | +0.5 | +0.5 (100) | +2.4 | +2.0 (99) |
| Clustered, 4 | +2.7 | −21.0 (70) | −0.7 | −29.9 (65) | +6.9 | −51.3 (49) |
| Clustered, 6 | +2.0 | −0.9 (95) | −1.0 | −16.1 (79) | −1.2 | −19.0 (79) |
| Random, 4 | +1.9 | −9.6 (89) | +0.1 | −17.0 (81) | +0.3 | −21.2 (76) |
| Random, 6 | +1.6 | −0.7 (97) | +0.8 | −6.1 (93) | +0.9 | −10.0 (88) |

**Table S3.** Per-stem uncertainty $u$ of the geometric fit (all values in %, except AUC). ±2u:
share of DBH errors within $\pm 2u$ for the Monte Carlo parameters (MC; $k = 1$, $\varepsilon_0 = 0.094$)
and after calibration on the SegmentedForests stem points (cal.; $k = 4$, $\varepsilon_0 = 0.25$). AUC: area under
the ROC curve for separating errors above 2 cm by $u$ and by the visible arc. Rule: visible (or retained)
arc ≥ 202.5°; acc.: accepted share of all cases; ≤ 2 cm: share of accepted stems within 2 cm.

| Dataset | ±2u (MC) | ±2u (cal.) | AUC u | AUC arc | Rule: acc. / ≤ 2 cm | Rule + u ≤ 2 cm: acc. / ≤ 2 cm |
|------------------------------|--------|--------|------|------|------------|------------|
| MC non-circular | 94 | 100 | 0.90 | 0.88 | 53 / 98 | 42 / 100 |
| MC combined | 48 | 96 | 0.84 | 0.82 | 53 / 72 | 14 / 88 |
| SegmentedForests, stem points | 58 | 87 | 0.77 | 0.83 | 49 / 81 | 33 / 93 |
| SegmentedForests, with surroundings | 40 | 75 | 0.82 | 0.73 | 46 / 53 | 20 / 91 |
| LAUT, field DBH | 34 | 79 | 0.79 | 0.56 | 58 / 36 | 19 / 67 |
| HELIOS++ TLS (S1b) | 79 | 100 | 0.89 | 0.81 | 58 / 94 | 41 / 100 |
| HELIOS++ mobile (S1b, S1c) | 42 | 95 | 0.95 | 0.87 | 100 / 98 | 94 / 99 |

**Table S4.** Field time per plot for static TLS and hand-held mobile or personal laser scanning in
studies that used both systems on the same plots (values as reported). Ratio: TLS time divided by mobile
time.

| Study | Plots | TLS setup | TLS time | Mobile setup | Mobile time | Ratio |
|--------------|------------|----------------|--------|----------------|-----------|-------|
| Bauwens et al. (2016) | 10 inventory plots | 5 scans with spheres (FARO) | 1 h 15 min | ZEB1, walked path | 24 min | 3.1 |
| Gollob et al. (2020a, c) | 20 plots, 20 m radius | 4 scans with 9 spheres (FARO Focus) | 49.6 min | ZEB Horizon, loop and two crossings | 7.3–15.5 min (mean 11.0) | 4.5 |
| Ryding et al. (2015) | 10 m × 10 m subplots | 3 scans, two operators (FARO Focus 3D) | 30 min | ZEB1, one person | < 5 min | ≥ 6 |

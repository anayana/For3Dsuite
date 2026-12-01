---
title: "How much of the stem must a terrestrial laser scanner see? Diameter error as a function of circumferential coverage, and what it means for scan design"
---

Angel Naya^a^

^a^ Independent Researcher, Berlin, Germany

Corresponding author: Angel Naya, Berlin, Germany. E-mail: angel.naya@posteo.de

## Abstract[^abbr]

[^abbr]: Abbreviations: CDRC, cumulative degree of ring closure; DBH, diameter at breast height; MLS, mobile laser scanning; PLS, personal laser scanning; RANSAC, random sample consensus; RMSE, root mean square error; SLAM, simultaneous localization and mapping; TLS, terrestrial laser scanning.

Diameters at breast height (DBH) from terrestrial laser scanning (TLS) are fitted to the visible part of
each stem, and software such as 3DFin accepts a diameter only if 9 of 16 angular sectors (202.5°) contain
points, yet the required coverage has not been quantified. We combined a Monte Carlo experiment with six
estimators, HELIOS++ simulations of three stands scanned from static positions and along walking paths,
and two open real datasets. For clean stem points, least-squares fits needed about 200° of visible arc in
simulation and 225° on real bark for 80 % of stems within 2 cm; thick and non-circular stems needed more,
and with branch points only random sample consensus (RANSAC) fits succeeded at any coverage. On twelve
real plots, 88 % of the diameters accepted by 3DFin were within 2 cm, but only half the stems received
one with four to six spread positions, so that basal area was 38–47 % too low; imputing detected but
rejected stems reduced the deficit to 4–9 %. A per-stem uncertainty derived from the point geometry,
calibrated on one real dataset and tested on another, removed most large errors among accepted stems
when combined with the sector rule and, used as a weight, kept simulated basal area within 1 %. A single
40 m walking path gave every simulated stem at least 216° of visible arc, which six static positions
did not achieve for all stems; on 1 828 real trees, hand-held scans covered 99 % of the trees on at least
270° (TLS: 51 %), but their noisier points needed more arc for the same accuracy. Coverage rules must be stated
per estimator, segmentation quality and sensor, and rejected stems must enter plot totals.

**Keywords:** Terrestrial laser scanning; Diameter at breast height; Occlusion; Circle fitting; Virtual laser scanning; Scan design

## 1. Introduction

Terrestrial laser scanning (TLS) records forest plots with millimetre detail, from which stem positions
and diameters at breast height (DBH) can be derived automatically (Liang et al., 2016; Calders et al.,
2020). An international benchmark showed large differences in accuracy between algorithms and forest
conditions (Liang et al., 2018), and the use of TLS in national forest inventories is still being
evaluated (Holvoet et al., 2025). The main limitation is occlusion: stems, branches and understorey hide
part of each stem from each scan position, depending on stand density, diameter distribution and scanner
placement (Abegg et al., 2017). No tree was scanned around its whole cross-section in single-scan mode
and 42 % in multi-scan mode in a comparison across forest types (Bauwens et al., 2016). Mobile laser
scanning (MLS), including hand-held personal laser scanning (PLS), records the stand along a trajectory
and reduces occlusion (Bauwens et al., 2016; Gollob et al., 2020c; Hyyppä et al., 2020), but its
coverage still depends on the walking path (Del Perugia et al., 2019; Kuželka, 2025). In all
ground-based point clouds, the diameter is estimated from the part of the circumference that was
recorded.

A diameter fitted to a partial arc is poorly constrained. Algebraic circle fits are biased towards small
radii on short, noisy arcs (Kåsa, 1976; Al-Sharadqah and Chernov, 2009), and the fitting method affects
diameter estimates (Pueschel et al., 2013; Olofsson et al., 2014). Processing software reacts with
coverage rules: 3DFin (Laino et al., 2024) divides the cross-section into 16 angular sectors and accepts
a diameter only if at least nine contain points, i.e. 202.5° of the circumference. Previous work has
addressed coverage mainly in terms of visibility and detection (Abegg et al., 2017; Gollob et al., 2019;
Ritter et al., 2020). Li et al. (2021) introduced the cumulative degree of ring closure (CDRC), the union
of the visible angular sectors of a stem, and noted that accurate DBH estimation requires a CDRC above
about 200°, based on one least-squares estimator, idealised segmentation and simulated stems. How the
required coverage depends on the estimator, on non-circular stems and on branch points, whether it holds
for real bark and field-measured DBH, what a coverage rule costs at plot level, and how static and mobile
scanning compare has not been quantified.

This study asks: (i) how does the DBH error of common estimators depend on the visible arc under
non-circularity, outliers, branches and registration offsets; (ii) does a sector rule such as that of
3DFin correspond to a meaningful threshold, and what does it cost in completeness and plot basal area;
(iii) can an uncertainty derived from the points of each stem complement the rule and help rejected
stems enter plot totals; and (iv) which static scan designs and mobile walking paths achieve the
required coverage? We combine a Monte Carlo experiment, virtual laser scanning of simulated stands with
HELIOS++ (Winiwarter et al., 2022) from static positions and along walking paths, and two open real
datasets, including a run of 3DFin on twelve real plots with reduced coverage.

## 2. Methods

### 2.1 Estimators

All estimators operate on the points $(x_i, y_i)$, $i = 1, \dots, N$, of one stem in the band
1.05–1.55 m above ground (the cylinder fit uses 1.0–1.6 m); the height coordinate is ignored except by
the cylinder fit. The DBH is reported as twice the fitted radius. Six estimators that are common in
TLS processing or represent distinct statistical principles were compared.

*Kasa fit.* The algebraic circle fit of Kåsa (1976) writes the circle as
$x^2 + y^2 + Dx + Ey + F = 0$ and minimises the algebraic residuals

$$\min_{D,E,F} \sum_{i=1}^{N} \left(x_i^2 + y_i^2 + D x_i + E y_i + F\right)^2, \qquad (1)$$

which is a linear least-squares problem with centre $(a, b) = (-D/2, -E/2)$ and radius
$r = \sqrt{a^2 + b^2 - F}$. It is fast and needs no start value, but its implicit weighting of the
residuals biases the radius towards small values when the points cover only a short, noisy arc
(Al-Sharadqah and Chernov, 2009; Chernov, 2010).

*Geometric fit.* The geometric fit minimises the orthogonal distances of the points to the circle,

$$\min_{a,b,r} \sum_{i=1}^{N} \left(\sqrt{(x_i - a)^2 + (y_i - b)^2} - r\right)^2, \qquad (2)$$

solved iteratively from the Kasa solution with the centre bounded to ±0.3 m around the start and the
radius to 4–75 cm; a solution on a bound is treated as a failure.

*RANSAC.* Circle hypotheses are formed from three randomly drawn points (400 iterations), and points
within 12 mm of a hypothesis count as inliers (Fischler and Bolles, 1981). A hypothesis is admitted only
if its inliers span at least 90° around its centre, which prevents small circles through dense clusters
of points on a short arc from winning; the final estimate is a Kasa fit to the inliers of the best
admitted hypothesis.

*Cylinder fit.* The axis direction is optimised (Nelder–Mead, tilt limited to 15°) so that the circle
fitted in the plane normal to the axis has minimal residual spread; this removes the elliptical
distortion that a tilted stem produces in a horizontal slice. A solution at the tilt limit is treated as
a failure.

*Huber-robust fit.* The geometric objective (2) is replaced by the Huber loss of the orthogonal
residuals $e_i$,

$$\rho(e) = \begin{cases} e^2/2, & |e| \le c \\ c\,(|e| - c/2), & |e| > c \end{cases} \qquad (3)$$

with $c = 1$ cm, so that residuals larger than the scale enter linearly instead of quadratically; start
values and bounds as for the geometric fit.

*Hough transform.* The circle Hough transform of scikit-image (`hough_circle` with normalised
accumulators; van der Walt et al., 2014) is applied to a binary raster of the points, coarse-to-fine:
first on a 1 cm raster over radii of 4–75 cm, with the accumulator extended beyond the image so that
centres of short arcs may lie outside the point extent, then on a 2.5 mm raster within ±1.5 cm of the
coarse radius. The strongest accumulator cell is taken.

No parameter of any estimator was tuned to the data. Their sensitivity to the settings of RANSAC and Hough is reported in Supplementary
Section S1. Implementations: `dbh_methods.py` and
`arc_error_mc_real.py` (Naya, 2026; see Data availability). For comparison with inventory software, the 3DFin
acceptance rule is evaluated as the number of occupied 22.5° sectors around the stem centre in a 10 cm
slice at 1.3 m.

### 2.2 Monte Carlo experiment

A stem of DBH 20 or 40 cm is observed on one contiguous arc θ ∈ {45, 67.5, …, 360°} with N = 200 or
1000 points uniformly distributed over the arc and a 0.6 m height band, radial Gaussian noise σ = 5 mm
(2 and 10 mm in the ideal case). Seven scenarios: *ideal*; *non-circular* (elliptical cross-section,
axis ratio U(0.85, 1), random orientation; true DBH = perimeter/π, tape definition); *5 % / 15 %
outliers* (points 2–30 cm outside the surface, as from twigs, foliage or understorey in front of the
stem); *5 / 10 mm registration offset* (the second half of arcs > 90° shifted, mimicking a second scan
position); *combined* (non-circular + 5 % outliers + 5 mm offset). 100 replicates per cell (300 for the
ideal grid). As a reference for the best achievable precision, the Cramér–Rao lower bound for
the radius is computed for the ideal model. With the residual derivatives
$\mathbf{g}_i = (-\cos\varphi_i, -\sin\varphi_i, -1)$ with respect to $(a, b, r)$ at the point angles
$\varphi_i$ spread uniformly over the arc, the Fisher information is

$$\mathbf{J} = \sigma^{-2} \sum_{i=1}^{N} \mathbf{g}_i^{\mathsf T} \mathbf{g}_i, \qquad
\mathrm{SD}(\hat r) \ge \sqrt{\left(\mathbf{J}^{-1}\right)_{33}}. \qquad (4)$$

The bound grows rapidly as the arc shortens, because the centre and the radius become nearly
interchangeable on a short arc. Code: `scripts/arc_error_mc.py`, `scripts/arc_error_mc_real.py`.

### 2.3 HELIOS++ simulation

Three 40 × 40 m core plots with a 10 m buffer were generated (`scripts/paperC_scene.py`): S1a
400 stems ha⁻¹ (DBH drawn from 38 ± 11 cm), S1b 800 ha⁻¹ (30 ± 9 cm), S1c 1200 ha⁻¹ (24 ± 7 cm); random positions
with a minimum gap of 10 cm. Stems are 4 m elliptical cylinders (axis ratio U(0.85, 1), 32 segments,
rings every 0.25 m with ±3 mm bark roughness); crowns were omitted because only the breast-height
cross-section is analysed. Scans were simulated with HELIOS++ 2.2.2 (Winiwarter et al., 2022)
using the RIEGL VZ-400 model (5 mm range accuracy, 0.3 mrad divergence), tripod height 1.5 m,
0.06° angular resolution, vertical field −30° to +5°. Each scene has a pool of 40 positions
(5 × 5 grid at 8 m spacing plus 15 random); each position is simulated once and the configurations
are assembled offline: n ∈ {1, 2, 3, 4, 6, 9} positions as (a) a spread grid subset (greedy max–min
from the centre), (b) 10 random draws from the pool, (c) the n positions closest to the plot centre
("clustered"). Stem points are assigned by the HELIOS object identifier, i.e. segmentation
is perfect, isolating coverage and fitting from detection.

The stems of S1a–S1c carry no branches. To test the effect of branches at breast height, a
fourth scene S1b-B repeats S1b with identical stems, positions and scan pool and adds branches as thin tapered cylinders
(Poisson(6) per stem, attachment height 0.5–3.0 m, inclination −10° to +50°, length 0.3–2.0 m, base
diameter 1.5–5 cm). Branches belong to the stem object, so their points enter the stem point set as they
would after a real stem segmentation; in the core plot 88 % of the stems have at least one branch
crossing the 1.05–1.55 m band (median 2).

Occupied-sector counts and fine angular bins both depend on point density. As a density-independent
measure of coverage we therefore compute the geometrically visible arc: for 360 points on the true elliptical perimeter at
1.3 m, a point counts as visible from a position if it faces it (cosine of incidence > 0.1) and the line
of sight does not intersect another stem; the union over the positions of a configuration gives the
visible arc (`scripts/paperC_eval.py`). Formally, with $v_k(\psi) \in \{0, 1\}$ indicating whether the
perimeter point at angle $\psi$ is visible from position $k$, the visible arc of a configuration $K$ is

$$\theta_{\mathrm{vis}} = \frac{360^\circ}{360} \sum_{j=1}^{360} \max_{k \in K} v_k(\psi_j). \qquad (5)$$ This is the CDRC of Li et al. (2021), here evaluated on the
true elliptical perimeter.

### 2.4 Real point clouds

Two open datasets were used. SegmentedForests (Laino et al., 2026; MIT licence) provides TLS point
clouds of 14 plots with point-wise semantic labels; 12 plots were used (plot 08 was omitted because of
its size, plot 09 could not be downloaded). Stem points (class 3) at 1.0–1.6 m above ground were
clustered into stems, and 458 stems with at least 330° observed coverage (1° bins) and at least 300
points served as references. As no field DBH is available, the reference DBH of each stem is the median
of the Kasa, geometric, RANSAC and cylinder estimates on all of its points (at least three valid).
LAUT (Gollob et al., 2020a, b; CC BY 4.0) contains TLS scans (Faro Focus3D X330) of 17 Austrian
inventory plots with field-measured DBH (1 908 trees, median 15.6 cm) and tree positions. Here all
points within DBH/2 + 25 cm of the field position were taken as the stem's points, i.e. without any
segmentation; field positions and fitted centres agree to 6 cm (median). Breast-height bands were
extracted with `ext_band.py`.

In both datasets, coverage was reduced artificially for well-covered stems by retaining one contiguous
arc at random orientation (12 arcs from 45° to 360° for SegmentedForests; 7 arcs from 90° to 360° for
the 460 LAUT trees with at least 330° observed coverage; 5 repetitions each), and the six estimators
were applied to the retained points. For SegmentedForests this was done with the stem points only and,
in a second variant, with all non-stem points within 30 cm of the stem surface added, as from branches
and understorey.

### 2.5 3DFin on real plots with reduced coverage

To test the complete pipeline rather than isolated circle fits, 3DFin 0.6.0 (Laino et al., 2024) was run
on the complete SegmentedForests plot clouds (12 plots, 2 cm voxel thinning) with the dataset authors'
3DFin settings (`paperC_3dfin_real.py`). The run
on the full multi-scan cloud defines the reference: stems with an accepted DBH. Reduced coverage was
then produced by virtual scan positions (1, 2, 3, 4 and 6 positions spread on a grid by greedy max–min,
and 4 clustered near the plot centre) and a stem-occlusion model: a point is kept if it lies on the
facing side of its own stem and the line of sight from at least one position does not cross another
stem (all full-cloud detections act as occluders). Branches and foliage do not occlude in this model,
so coverage is, if anything, overestimated in 3DFin's favour. 3DFin was rerun with the same settings on
each reduced cloud; per reference stem we record the geometric visible arc (as in Section 2.3),
detection (a 3DFin stem within 0.5 m), acceptance (non-zero DBH) and the DBH difference to the
full-coverage 3DFin value.

### 2.6 Metrics

For each estimator and class of visible arc, the error of a DBH estimate is
$e = \widehat{\mathrm{DBH}} - \mathrm{DBH}_{\mathrm{ref}}$, where the reference is the true perimeter-based
DBH in the simulations, the full-coverage estimate on SegmentedForests and the field measurement on
LAUT. Bias and root mean square error (RMSE) are computed over all successful estimates,

$$\mathrm{bias} = \frac{1}{n} \sum e_j, \qquad \mathrm{RMSE} = \sqrt{\frac{1}{n} \sum e_j^2}, \qquad (6)$$

and the failure rate is the share of cases in which an estimator returned no value. The share of stems
within ±2 cm counts failures as outside, so that an estimator cannot improve its score by refusing
difficult stems. The 2 cm level corresponds to the DBH accuracy of 1–2 cm that the international TLS
benchmark found achievable (Liang et al., 2018).

In the Monte Carlo experiment, a *coverage threshold* is the smallest arc from which RMSE ≤ 2 cm,
|bias| ≤ 1 cm and failure ≤ 10 % hold for all larger arcs. For the share within 2 cm we additionally
report the smallest arc class from which at least 80 % of the stems are within 2 cm. Because the same
stem appears in many scan configurations and arc reductions, cases are not independent; 95 %
confidence intervals for the shares and for the 80 % point were therefore obtained by a cluster
bootstrap that resamples stems with replacement and keeps all cases of a drawn stem together
(B = 300; `scripts/paperC_bootstrap.py`).

To assess the consequences at plot level, the basal area of the core stems,

$$G = \frac{\pi}{4} \sum_i \mathrm{DBH}_i^2, \qquad (7)$$

was computed for each HELIOS++ configuration, including the stand with branches (S1b-B), (a) from all
successful Kasa and RANSAC estimates and (b) from
the estimates of stems that pass the 3DFin sector rule; stems without an (accepted) diameter contribute
zero, as they would in an inventory that relies on these diameters. The relative difference to the true
basal area is averaged over the repetitions of a configuration (`scripts/paperC_basal_area.py`). On the
real plots the same comparison uses the diameters accepted by 3DFin under reduced coverage and the
full-coverage 3DFin reference.

### 2.7 Per-stem uncertainty from the point geometry

A coverage rule judges a stem by the angle it was seen from, not by how well its points describe a
circle. As an alternative we derive an uncertainty $u$ of each DBH estimate from the points
themselves (`scripts/paperC_uncert.py`). The points of the 1.05–1.55 m band are fitted with the
geometric fit (eq. 2), grouped into 5° classes of their angle $\varphi$ around the fitted centre, and
each occupied class $k$ contributes its mean angle $\bar\varphi_k$ and mean residual $\bar e_k$.
Using classes instead of single points prevents $u$ from shrinking with the number of points, because
residuals on real stems are spatially correlated. With
$s^2 = \overline{\bar e_k^{\,2}} + \hat\sigma^2/\bar n$ (systematic misfit plus point noise
$\hat\sigma^2$ divided by the mean class occupancy $\bar n$), the bound of eq. (4) evaluated over the
classes gives $u_c = 2\sqrt{(\mathbf{J}^{-1})_{33}}$ with
$\mathbf{J} = s^{-2}\sum_k \mathbf{g}_k^{\mathsf T}\mathbf{g}_k$. Because a partial view of a
non-circular stem is fitted well by a wrong circle, the bias from non-circularity cannot be seen in the
residuals; it is added as a shape term that depends on the arc $\theta$ spanned by the points
(360° minus the largest angular gap):

$$u = \sqrt{(k\,u_c)^2 + \left(\widehat{\mathrm{DBH}}\;\varepsilon(\theta)\right)^2}, \qquad
\varepsilon(\theta) = \varepsilon_0 \left[1 - \frac{\max(\theta - 90^\circ, 0)}{240^\circ}\right]_+^{1.5}. \qquad (8)$$

The form of $\varepsilon(\theta)$ and $\varepsilon_0 = 0.094$ ($k = 1$) were derived from the
non-circular Monte Carlo scenario. Because real cross-sections deviate more from a circle, $k$ and
$\varepsilon_0$ were also calibrated on the SegmentedForests stem points (target: 68 % of errors within
$u$ and 95 % within $2u$), giving $k = 4$ and $\varepsilon_0 = 0.25$, and then tested without change on
LAUT, on the HELIOS++ stand S1b and on the mobile simulations. A robust variant computes the same
quantities on the RANSAC inliers. We report the share of errors within $u$ and $2u$, the ability of $u$
and of the visible arc to separate errors above 2 cm (area under the ROC curve, AUC), and the accuracy
of the diameters that pass the sector rule alone or together with $u \le 2$ cm.

### 2.8 Filling the gaps at plot level

Rejected stems can be treated in three ways when basal area is summed (eq. 7): they are left out, they
receive the mean basal area of the accepted stems of the same plot (mean imputation), or every estimate is
kept but shrunk towards the plot mean according to its uncertainty,
$\widetilde{\mathrm{DBH}}_i = w_i\,\widehat{\mathrm{DBH}}_i + (1 - w_i)\,\mu$ with
$w_i = \tau^2/(\tau^2 + u_i^2)$, where $\mu$ and $\tau^2$ are the mean and variance of the estimates with
$u \le 2$ cm (an empirical Bayes estimator). The three treatments were compared on the HELIOS++ stands (shrinkage on
S1b, for which $u$ was computed) and, for mean imputation, on the real 3DFin plots, where only stems detected by 3DFin can be imputed.

### 2.9 Mobile laser scanning

To extend the analysis to mobile systems, the HELIOS++ stands S1b, S1c and S1b-B were scanned along
walking paths with the
Velodyne VLP-16 model of HELIOS++ (16 channels between −15° and +15°, 10 Hz rotation, 18.75 kHz per
channel, 3 cm range accuracy) mounted 1.5 m above ground and moving at 1 m s⁻¹ along an ideal trajectory
without drift (`scripts/paperC_mls.py`). Four patterns were simulated in the 40 × 40 m core plot: one
line through the centre (40 m), a square loop 10 m inside the plot edge (80 m), and serpentines with
20 m (100 m) and 10 m (190 m) line spacing. The visible arc of each stem was computed as in eq. (5) from
trajectory points every 0.5 m, and all estimators and $u$ were applied as for TLS.

As a test with real data, LAUT also provides hand-held personal laser scanning (PLS) clouds of the same
plots, recorded with a GeoSLAM ZEB Horizon (based on the Velodyne VLP-16) along a loop around the plot
and two crossings (Gollob et al., 2020a, c). They were processed exactly like the LAUT TLS data
(Section 2.4) and compared with them on the trees observed in both clouds (`scripts/paperC_pls_compare.py`).

## 3. Results

### 3.1 Monte Carlo

Under the ideal model all least-squares estimators approach the Cramér–Rao bound for arcs ≥ 135°.
On short arcs the Kasa, RANSAC and cylinder fits are biased low (DBH 40 cm, N = 200: −2.4 cm at 90°,
−7.1 cm at 67.5°), whereas the geometric fit stays unbiased (RMSE 0.8 cm at 90°); coverage thresholds
of the least-squares and RANSAC fits are 45–135° at σ ≤ 5 mm and up to 180° at σ = 10 mm, depending on
estimator and N (Fig. 1a); Hough needs 180–225°.

![**Figure 1.** Monte Carlo experiment: RMSE of DBH versus visible arc for six estimators (DBH 40 cm, 200
points, σ = 5 mm). (a) ideal circle, (b) non-circular cross-section (axis ratio 0.85–1), (c) 15 %
outliers, (d) combined perturbations. Dashed line: 2 cm; dotted line: 202.5° (3DFin sector rule).](figures/fig1_mc_rmse_vs_arc.png){width=16cm}

Non-circularity shifts the thresholds of the least-squares, RANSAC and Huber fits to 157.5–202.5° for
DBH 40 cm and to 90–135° for DBH 20 cm: a partial view of an ellipse yields a systematically wrong circle, an error
that grows with diameter (Fig. 1b). Registration offsets of 5–10 mm set an RMSE floor of 0.2–0.5 cm
at full coverage but barely change thresholds.

Table 1 summarises the coverage thresholds of all estimators and scenarios. Outliers dominate everything
else (Fig. 1c). With 5–15 % outliers, Kasa, geometric and cylinder fits
never meet the threshold, even at 360° (RMSE 1.6–8.6 cm). RANSAC meets it from 112.5–135°, the
Huber-robust fit only from 135–270° (it fails on short arcs because its Kasa starting value is already
biased), Hough from 180–247.5°. Hough tolerates outliers but not non-circularity: for DBH 40 cm it
never meets the threshold on elliptical stems (RMSE at full coverage 4.7 cm with 200 points, 2.0 cm with
1000), and below 135° it fails in 29–100 % of cases. In the combined scenario only RANSAC (135–180°) and the Huber fit
(180–225°) reach the threshold for both diameters; Hough only for DBH 20 cm (202.5°).

| Scenario | Kasa | Geometric | RANSAC | Cylinder | Huber | Hough |
|---|---|---|---|---|---|---|
| Ideal | 112.5–135 | 45–67.5 | 112.5–135 | 112.5–135 | 45–67.5 | 180–225 |
| Non-circular | 135–202.5 | 90–202.5 | 135–202.5 | 135–202.5 | 90–202.5 | 202.5* |
| 5 % outliers | never | never | 112.5–135 | never | 135–270 | 180–225 |
| 15 % outliers | never | never | 112.5–135 | never | 157.5–270 | 202.5–247.5 |
| 5 mm offset | 135 | 45–67.5 | 112.5–135 | 135 | 45–67.5 | 180–202.5 |
| 10 mm offset | 135 | 45–67.5 | 112.5–135 | 135 | 45–67.5 | 180–360 |
| Combined | never | never | 135–180 | never | 180–225 | 202.5* |

**Table 1.** Coverage thresholds (°) in the Monte Carlo experiment: smallest arc from which RMSE ≤ 2 cm,
|bias| ≤ 1 cm and failure ≤ 10 % hold for all larger arcs, at σ = 5 mm. Ranges span DBH 20 and 40 cm
and N = 200 and 1000 points. "never": threshold not reached at any arc up to 360°; *: reached only
for DBH 20 cm.

### 3.2 HELIOS++: error versus visible arc

Pooled over the three stands (26 712 cases; 56, 130 and 185 core stems), the RMSE of Kasa, cylinder and
RANSAC falls from 9–17 cm below 90° to 1.6–1.7 cm at 180–225° and 0.5–0.8 cm beyond 315°; Hough remains
worst throughout (13.7 cm at 180–225°, 2.1 cm beyond 315°; Fig. 2a). The share of stems within 2 cm rises from 45–46 % at 90–135° (RANSAC 56 %) to 82 % at
180–225°, 93 % at 225–270° and 98–99 % beyond 270° for the Kasa and cylinder fits; RANSAC stays
slightly lower beyond 225° (89–94 %) (Fig. 2b). Thicker stems need more coverage:
at 180–225° RMSE is 2.0 cm in S1a (mean DBH 37 cm) versus 1.5–1.7 cm in S1b and S1c, consistent
with the non-circularity effect in the Monte Carlo experiment (Section 3.1). A single scan position sees at most 172° of a
stem (median 164°).

![**Figure 2.** HELIOS++ simulations, three stands pooled (26 712 stem × configuration cases). (a) RMSE of
DBH and (b) share of stems within ±2 cm (failures counted as outside) versus geometrically visible
arc.](figures/fig2_helios_error_vs_arc.png){width=16cm}

With the same stems and scan positions as S1b but branches crossing the breast-height band
(S1b-B), the least-squares fits collapse: at 225–270° visible arc only 11 % (Kasa), 10 %
(geometric), 9 % (cylinder) and 26 % (Huber) of stems are within 2 cm, and at most 19–43 % beyond
270°; the median error above 180° is +15 to +42 cm because branch points pull the circle outwards.
RANSAC is practically unaffected (71 %, 79 % and 89 % at 135–180°, 180–225° and 225–270°, versus
73 %, 80 % and 90 % without branches). Hough degrades (43 % instead of 70 % at 225–270°; Fig. 3).

![**Figure 3.** Effect of branches at breast height: share of stems within ±2 cm versus geometrically
visible arc in (a) stand S1b and (b) the same stand with branches crossing the 1.05–1.55 m band
(S1b-B); stem and branch points are segmented together, as after a real stem segmentation. Dotted
line: 202.5°.](figures/fig3_branches.png){width=16cm}

Table 2 lists the 80 % points for all datasets. The cluster bootstrap places the 80 % point of the Kasa, cylinder
and RANSAC fits in the 180–225° class for the pooled HELIOS stands (95 % CI: 180–225° to 225–270°),
of the geometric and Huber fits one class higher, and of Hough in the 270–315° class. With branches,
RANSAC reaches 80 % in the 225–270° class (CI 180–225° to 225–270°), Hough only beyond 315°, and the
least-squares and Huber fits never.

| Dataset | Kasa | Geometric | RANSAC | Cylinder | Huber | Hough |
|---|---|---|---|---|---|---|
| HELIOS, three stands (371 stems) | 180–225 (180–225 to 225–270) | 225–270 (180–225 to 225–270) | 180–225 (180–225 to 225–270) | 180–225 (180–225 to 225–270) | 225–270 (180–225 to 225–270) | 270–315 (270–315) |
| HELIOS, branches (130 stems) | – | – | 225–270 (180–225 to 225–270) | – | – | 315–360 (315–360) |
| SegmentedForests, stem points (458 stems) | 225 (225–270) | 270 (270–315) | 315 (315) | 270 (270) | 315 (270–315) | – |
| SegmentedForests, with surroundings (458 stems) | – | – | 360 (315–360) | – | – | – |
| LAUT, field DBH (460 trees) | – | – | – | – | – | – |

**Table 2.** Smallest visible arc (°) from which at least 80 % of the stems are within ±2 cm, with 95 %
cluster-bootstrap confidence interval in brackets. HELIOS values are classes of geometrically visible
arc; real-data values are retained arcs. "–": 80 % not reached at any arc.

### 3.3 Stem diameter, distance and point density

Larger stems needed more visible arc for the same accuracy. At 180–225°, 89 % of the 78 stems below
20 cm DBH were within 2 cm with the Kasa fit, compared with 85 %, 75 % and 70 % for 20–30, 30–40 and
≥ 40 cm (RMSE 1.2, 1.6, 1.8 and 2.3 cm); stems of 40 cm or more reached 80 % only beyond 270° (79.9 % at
225–270°), stems below 20 cm already at 135–180°. This follows from non-circularity, which raised the
Monte Carlo thresholds of 40 cm stems far more than those of 20 cm stems (Table 1). The visible arc
decreased with distance to the nearest scan position (median 284°, 259°, 210° and 168° for < 5, 5–10,
10–15 and > 15 m), and the number of points in the breast-height slice even more steeply (median 1 903 to
51). At a given arc, however, the share within 2 cm varied only between 79 % and 87 % across distance
classes and between 80 % and 83 % across point counts at 180–225°: the error is controlled by the visible
arc rather than by point density or range.

### 3.4 Sector rule and scan design

The 3DFin rule of ≥ 9/16 sectors corresponds to a median geometric arc of 190° at exactly nine sectors
(Fig. 4); 7.2 % of accepted stems have less than 180° visible. Used as an acceptance filter, the rule
separates stems with 92 % (Kasa) of estimates within 2 cm from those with 53 % — it sits close to the
arc at which errors become small in these simulations.

![**Figure 4.** Occupied 22.5° sectors (3DFin rule) versus geometrically visible arc in the HELIOS++
simulations; boxes show quartiles, whiskers 1.5 IQR. Dashed lines: 202.5° sector rule and 180°
visible arc.](figures/fig4_sector_vs_geometric.png){width=16cm}

Coverage depends more on the spread than on the number of positions (Fig. 5). Four grid positions
bring 89 %, 82 % and 80 % of stems above 180° in the three stands; six bring 96–98 %. Four positions
clustered near the centre reach 89 %, 71 % and 56 %, i.e. the penalty of clustering grows with stand
density. Random placement performs close to the grid.

![**Figure 5.** Share of stems with ≥ 180° visible arc versus number of scan positions for grid, random
(mean of 10 draws) and clustered placement in stands of 400, 800 and 1200 stems ha⁻¹.](figures/fig5_design_coverage.png){width=16cm}

### 3.5 Real point clouds

The real multi-scan clouds themselves do not guarantee full coverage. Of the 1 908 LAUT trees, the
observed coverage around the fitted centre (5° classes) had a median of 265°; 82 % of the trees were
covered on at least 180° and 24 % on at least 330°, so that only about a quarter of the trees could serve
for the arc reduction.

With stem points only (SegmentedForests, Fig. 6a), the Kasa fit reaches 56 % of stems within 2 cm at
180°, 72 % at 202.5°, 82 % at 225° and 91 % at 270°; its RMSE falls from 6.1 cm at 135° to 2.9 cm at
202.5° and 1.5 cm at 270°, with a negative bias on short arcs (−4.4 cm at 135°, −1.0 cm at 202.5°)
as predicted by the Monte Carlo experiment. On these thinner stems (median DBH 16 cm), real bark
shifts the 80 % point from about 180° (HELIOS) to about 225°. RANSAC with a 12 mm inlier tolerance
is weaker on clean real stems (87 % at 360°), because rough bark excludes valid points. Hough reaches
only 58 % even at 360°.

![**Figure 6.** Real point clouds, share of stems within ±2 cm versus retained arc. (a) SegmentedForests,
stem points only (458 stems, reference: fit on full coverage); (b) the same stems with surrounding
points within 30 cm; (c) LAUT, 460 well-covered trees against field DBH, with surrounding points within
25 cm.](figures/fig6_real_data.png){width=16cm}

When branches, understorey and unlabelled points within 30 cm (SegmentedForests) or 25 cm (LAUT)
remain (Fig. 6b, c), the least-squares fits saturate: at full coverage only
55 % (Kasa) and 64 % (geometric) of SegmentedForests stems are within 2 cm, and 35–38 % of LAUT trees
against field DBH. RANSAC rises with coverage to 84 % (SegmentedForests) and 62 % (LAUT) and is the
best estimator from 112.5° on, reproducing the outlier scenario of the Monte Carlo experiment (Section 3.1) on real data. The
lower LAUT values include field-measurement error and the absence of any segmentation. Bootstrap 80 % points
(95 % CI) on SegmentedForests: Kasa 225° (225–270°), cylinder 270° (270°), geometric 270° (270–315°),
RANSAC and Huber 315° (270–315° for Huber); with surrounding points only RANSAC at 360° (315–360°);
on LAUT no estimator reaches 80 % at any arc.

### 3.6 3DFin on real plots with reduced coverage

The full-cloud runs gave 296 reference stems in 12 plots (median DBH 23.6 cm). Under reduced coverage
3DFin still detects most stems (66 % with one position, 83–96 % with two to six), but accepts a DBH for
far fewer: 10 % with one position, 24 %, 36 %, 49 % and 54 % with two, three, four and six spread
positions, and 36 % with four clustered positions, which behave like three spread ones (Fig. 7). The
median visible arc of the reference stems was 166° with one position, 168° with two, 209° with three,
247° with four and 283° with six spread positions, and the share of stems with at least 180° rose from
0 % to 43 %, 68 %, 80 % and 93 %; four clustered positions gave a median of 193° and 75 % of stems above
180°. By
visible arc, acceptance rises from 16 % at 135–180° and 36 % at 180–225° to 52–56 % at 225–315° and
76 % beyond 315°. The accepted diameters are accurate: 88 % lie within 2 cm of the full-coverage value
(66 % at 135–180°, 78 % at 180–225°, 95 % at 225–270°, ≥ 96 % beyond), and 14 % of the accepted
diameters come from stems with less than 180° visible. On real plots the sector rule thus acts as
intended — it filters poorly covered stems — but at the price of completeness: with four spread
positions half of the reference stems receive no DBH.

![**Figure 7.** 3DFin on twelve SegmentedForests plots with simulated reduced coverage (1–6 virtual scan
positions): share of the 296 reference stems detected and with an accepted DBH, and share of accepted
diameters within ±2 cm of the full-coverage 3DFin value, by geometrically visible arc (classes with
fewer than ten accepted diameters omitted). Dotted line: 202.5°.](figures/fig7_3dfin_real.png){width=16cm}

### 3.7 Plot-level basal area

Table 3 shows how the stem-level results propagate to the basal area of the plot. When all estimates are
used, the basal area from Kasa fits is within 2.5 % of the true value with four or more grid positions in
all three stands (RANSAC within 2.4 %): errors of single diameters largely cancel in the sum. A single
position underestimates basal area by 2 %, 11 % and 32 % in S1b, S1a and S1c, because stems without a
usable fit are missing and short arcs bias the Kasa fit. If only diameters that pass the 3DFin sector
rule are kept, the picture changes: with one position 10–11 % of the stems pass and basal area is 91 %
too low; with four grid positions 79–91 % pass and basal area is 6–16 % too low; six grid positions
reduce the deficit to 2–3 %. Clustering costs most in the dense stand, where four clustered positions
underestimate basal area by 51 % (S1a 21 %, S1b 30 %).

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

**Table 3.** Relative error (%) of plot basal area in the HELIOS++ stands for the Kasa fit, using all
estimates ("all") or only stems that pass the 3DFin sector rule ("rule"; share of accepted stems in %
in brackets). Stems without an (accepted) diameter contribute zero. Random: mean of 10 draws.

With branches crossing the breast-height band (S1b-B), retaining all estimates no longer gives an
accurate total. Because branch points pull the fitted circles outwards, the basal area from Kasa fits
is 360–560 % too high in every configuration. RANSAC limits the error, but still overestimates basal
area by 12 % and 23 % with four and six grid positions and by 2–7 % with four or six random or clustered
positions.

On the twelve real plots, the basal area of the stems accepted by 3DFin was within 2.5 % of their
full-coverage value in every configuration, but these stems carried only 11 %, 47 %, 59 % and 62 % of the
reference basal area with one, three, four and six spread positions (52 % with four clustered positions).
Plot basal area from accepted diameters alone was therefore 89 %, 54 %, 41 % and 38 % too low, and 47 %
too low with four clustered positions. Accepted stems were thicker than rejected ones on average: with
four spread positions, 49 % of the stems carried 59 % of the basal area.

### 3.8 Per-stem uncertainty

In the Monte Carlo experiment, $u$ with the parameters derived there covered the errors as intended for
clean stems: 94 % of the errors of non-circular stems lay within $\pm 2u$ (100 % for circular stems,
where $u$ is conservative). With outliers, $u$ of the plain geometric fit was far too small (15 % within
$2u$ at 15 % outliers), whereas the robust variant on the RANSAC inliers covered 98 %. On real stems the
Monte Carlo form of $u$ was too optimistic: only 58 % (SegmentedForests), 34 % (LAUT) and 42 % (mobile
simulation) of the errors lay within $2u$, because real cross-sections and real noise deviate more from a
circle than the simulated ellipses. After calibration on the SegmentedForests stem points ($k = 4$,
$\varepsilon_0 = 0.25$), 87 % of their errors lay within $2u$; on the independent data the share was
79 % on LAUT with field-measured DBH, 75 % on SegmentedForests with surrounding points, 95 % in the mobile
simulation and 99.9 % in the HELIOS++ stand S1b, where $u$ is conservative (Table 4, Fig. 8a).

![**Figure 8.** Per-stem uncertainty $u$ of the geometric fit. (a) Share of DBH errors within $\pm 2u$
for $u$ with the parameters from the Monte Carlo experiment and after calibration on the
SegmentedForests stem points; dashed line: nominal 95 %. (b) Share of accepted stems within 2 cm for the
sector or arc rule (≥ 202.5°) alone and combined with $u \le 2$ cm. MC non-circ.: Monte Carlo,
non-circular stems; SF: SegmentedForests; surr.: surrounding points within 30 cm left
in.](figures/fig8_uncertainty.png){width=16cm}

| Dataset | ±2u (MC) | ±2u (cal.) | AUC u | AUC arc | Rule: acc. / ≤ 2 cm | Rule + u ≤ 2 cm: acc. / ≤ 2 cm |
|------------------------------|--------|--------|------|------|------------|------------|
| MC non-circular | 94 | 100 | 0.90 | 0.88 | 53 / 98 | 42 / 100 |
| MC combined | 48 | 96 | 0.84 | 0.82 | 53 / 72 | 14 / 88 |
| SegmentedForests, stem points | 58 | 87 | 0.77 | 0.83 | 49 / 81 | 33 / 93 |
| SegmentedForests, with surroundings | 40 | 75 | 0.82 | 0.73 | 46 / 53 | 20 / 91 |
| LAUT, field DBH | 34 | 79 | 0.79 | 0.56 | 58 / 36 | 19 / 67 |
| HELIOS++ TLS (S1b) | 79 | 100 | 0.89 | 0.81 | 58 / 94 | 41 / 100 |
| HELIOS++ mobile (S1b, S1c) | 42 | 95 | 0.95 | 0.87 | 100 / 98 | 94 / 99 |

**Table 4.** Per-stem uncertainty $u$ of the geometric fit (all values in %, except AUC). ±2u:
share of DBH errors within $\pm 2u$ for the Monte Carlo parameters (MC; $k = 1$, $\varepsilon_0 = 0.094$)
and after calibration on the SegmentedForests stem points (cal.; $k = 4$, $\varepsilon_0 = 0.25$). AUC: area under
the ROC curve for separating errors above 2 cm by $u$ and by the visible arc. Rule: visible (or retained)
arc ≥ 202.5°; acc.: accepted share of all cases; ≤ 2 cm: share of accepted stems within 2 cm.

As a quality measure, $u$ separated errors above 2 cm slightly less well than the visible arc on clean
stem points (AUC 0.77 versus 0.84) but better where surrounding points remained (0.82 versus 0.73) and
where the points were not segmented at all (LAUT: 0.79 versus 0.56). Its main value lies in combination with the sector rule. Among the stems that passed the
rule, additionally requiring $u \le 2$ cm raised the share within 2 cm from 81 % to 93 % on the
SegmentedForests stem points, from 53 % to 91 % when surrounding points were left in, from 36 % to 67 %
on LAUT and from 94 % to 99.7 % in the HELIOS++ stand, at the cost of a lower acceptance (33 %, 20 %,
20 % and 41 % of all cases instead of 49 %, 46 %, 58 % and 58 %). The uncertainty therefore flags the
accepted stems (Fig. 8b) whose points do not describe a circle well, which an angular criterion cannot detect.

### 3.9 Filling the gaps at plot level

Mean imputation recovers most of the basal area lost by rejecting stems but overestimates it, because
the accepted stems are thicker on average: in the HELIOS++ stands it gave +4 % to +7 % with four grid
positions and +1 % to +5 % with six (Kasa fit, S1a–S1c), compared with −6 % to −16 % and −2 % to −3 %
when rejected stems were left out. Shrinking every estimate towards the plot mean according to its
uncertainty removed this bias in the stand S1b: the basal area was within 1 % of the truth with four or
six grid positions (+0.7 %) and with four or six random positions (−1.5 % and +0.1 %), and −3 % with three
grid positions; with clustered positions it remained 4–6 % too low. With one or two positions too few
stems had $u \le 2$ cm for the estimator to work. On the twelve real plots, mean imputation of the stems
that 3DFin detected but rejected reduced the basal-area deficit from −41 % to −6 % with four spread
positions, from −38 % to −9 % with six and from −47 % to −4 % with four clustered positions (per plot,
median −1 %, −8 % and −2 %); the remaining deficit stems from stems that 3DFin did not detect at all
(7 % and 4 % of the reference stems with four and six spread positions).

### 3.10 Mobile laser scanning

Walking paths gave far more coverage than static positions (Fig. 9a). Even a single 40 m line through
the plot centre left no core stem of S1b and S1c with less than 220° of visible arc (median 278°), and
the 80 m loop none with less than 216°; the serpentines with 20 m and 10 m spacing raised the median to
343° and 360° and the share above 270° to 93 % and 98 %. For comparison, four and six static grid
positions brought 39 % and 66 % of the same stems above 270°, and with fewer than six positions some stems
were not seen at all. With this coverage the geometric fit, RANSAC and the Huber fit placed 90 % (line),
96–97 % (loop) and 99 % (serpentines) of the stems within 2 cm (Fig. 9b; geometric fit RMSE 0.6–0.9 cm).
The Kasa fit, in contrast, reached only 64–65 % with the line and the loop: with the 3 cm range noise of
the sensor it underestimated DBH by 1.2–1.6 cm on average despite more than 200° of visible arc, and only
the denser serpentines (94–97 %) brought it close to the other estimators. The cylinder fit behaved like
the Kasa fit, and Hough failed (5–18 %). The 3DFin sector count, evaluated in its 10 cm slice, rejected a
third of the stems along the single line although every stem had more than 200° visible: the sixteen
channels of the sensor, 2° apart, missed the 10 cm slice on 28 % of the stems. With branches crossing the breast-height
band (S1b-B), more coverage did not help the least-squares fits: the Kasa, geometric and cylinder fits
placed only 7–18 % of the stems within 2 cm along any pattern, whereas RANSAC reached 83 % (line), 92 %
(loop), 95 % and 98 % (serpentines), reproducing the static results (Section 3.2).

![**Figure 9.** Simulated mobile laser scanning (VLP-16, 1.5 m, 1 m s⁻¹) along four walking patterns in
the stands S1b and S1c. (a) Geometrically visible arc of the core stems (box: quartiles, line: median;
dotted line: 202.5°). (b) Share of stems within 2 cm per estimator. Path length below the pattern name;
Serp.: serpentine with the given line spacing.](figures/fig9_mobile.png){width=16cm}

The real hand-held data confirmed the coverage result (Table 6). On the 1 828 trees of 17 LAUT plots
observed in both clouds, the median observed arc was 360° with PLS and 270° with TLS, and 99 % versus
51 % of the trees were covered on at least 270°. Accuracy against field DBH, however, was not better:
without stem segmentation, RANSAC placed 59 % (PLS) and 54 % (TLS) of the trees within 2 cm, the Kasa fit
21 % and 31 %. When the arc was reduced artificially on the 455 trees with at least 330° in both clouds,
the noisier PLS points needed more arc for the same accuracy (RANSAC within 2 cm: 36 % versus 52 % at
202.5°, 51 % versus 58 % at 270°) and reached the TLS level only at full coverage (61 % versus 62 %). The
uncertainty calibrated on TLS data did not transfer: only 36 % of the PLS errors lay within $\pm 2u$.

| | TLS | PLS |
|------------------------------|--------|--------|
| Median observed arc (°) | 270 | 360 |
| Trees with ≥ 270° (%) | 51 | 99 |
| Trees passing the sector rule (%) | 92 | 100 |
| Within 2 cm, Kasa (%) | 31 | 21 |
| Within 2 cm, geometric (%) | 29 | 28 |
| Within 2 cm, RANSAC (%) | 54 | 59 |
| RANSAC within 2 cm at 202.5° / 270° / 360° retained arc (%) | 52 / 58 / 62 | 36 / 51 / 61 |

**Table 6.** Real hand-held (PLS, ZEB Horizon) versus static (TLS) scans of the same 1 828 trees on 17
LAUT plots, against field-measured DBH; stem points not segmented (all points within DBH/2 + 25 cm).

## 4. Discussion

### 4.1 Coverage thresholds

The coverage needed for a reliable DBH is not a single number. Under ideal conditions least-squares fits
reached an RMSE of 2 cm with less than half of the circumference visible, non-circularity raised the
requirement to 157.5–202.5° for 40 cm stems, and outliers prevented least-squares fits from reaching it
at any coverage (Fig. 1). For clean stem points the simulations confirm the guideline of Li et al. (2021)
of about 200°, but on real stems with rough bark the 80 % point shifted to 225°, and the negative short-arc
bias of the Kasa fit on real stems matches both the Monte Carlo experiment (Section 3.1) and the negative
DBH bias reported by Bauwens et al. (2016). Thick stems need more coverage than thin ones (Section 3.3),
because the same relative non-circularity displaces the fitted circle by more centimetres, so that a fixed
angular rule is too strict for thin and too lenient for thick stems. At a given arc, distance and point
count changed the share within 2 cm by only a few percentage points; once a few dozen points describe the
arc, more points do not compensate for missing circumference. The simulated RMSE of 1.6–1.7 cm at
180–225° and the real RMSE of 2.9 cm at 202.5° lie within the range reported for ground-based scanning
(Liang et al., 2014; Olofsson et al., 2014; Bauwens et al., 2016), which suggests that much of the spread
between studies reflects how much of each stem was seen and how its points were isolated.

### 4.2 Segmentation decides before coverage

When branch points entered the breast-height band, or surrounding points were left in the real data,
least-squares fits failed at any coverage, whereas RANSAC with an arc constraint kept its accuracy
(Figs. 3 and 6), in line with earlier findings on the influence of the fitting method (Pueschel et al.,
2013; Olofsson et al., 2014). The same held at plot level: with branch points, retaining all estimates
multiplied the simulated basal area of least-squares fits and inflated that of RANSAC by up to 23 %. A
coverage threshold is therefore meaningful only together with a statement of how stem points were
separated from branches and understorey and which estimator was applied.

### 4.3 Acceptance rules, uncertainty and plot totals

The sector rule of 3DFin acted as intended on real plots: it sits close to the arc at which errors
become small, and 88 % of the accepted diameters were within 2 cm. Its cost is completeness. With four or
six spread positions about half of the reference stems received no diameter, and because these are mostly
the thinner, less visible stems, basal area from accepted diameters alone was 38–47 % too low, although
the accepted diameters themselves were accurate. For plot totals the question is therefore less whether a
stem passes a rule than how its diameter enters the sum. Mean imputation of detected but rejected stems
removed most of the deficit on the real plots (−4 to −9 %), but overestimated basal area by up to 7 % in
the simulations because accepted stems are thicker on average. Weighting every estimate by its
uncertainty avoided this bias and kept simulated basal area within 1 % of the truth with four or six
spread positions. The per-stem uncertainty also addresses a weakness of angular rules, which cannot tell
whether the points of a well-covered stem describe a circle: combined with the rule it removed most large
errors among accepted stems, particularly where surrounding points had entered the slice. Its
theoretical form, however, was too optimistic on real stems, and after calibration it covered 79 % rather
than 95 % of the errors on independent data; it is better used as a ranking and weight than as a
confidence interval.

### 4.4 Static versus mobile scanning

For static scanning, spreading positions mattered more than adding them (Section 3.4), in agreement with
Abegg et al. (2017): a single position never saw more than 172° of a stem, four grid positions brought
80–89 % of the stems above 180°, and six brought 96–98 %. Walking paths changed the picture. A single
40 m line gave every simulated stem at least 216° of visible arc, a coverage that six static positions did
not reach for all stems (Section 3.10), and the real hand-held data were covered almost completely. The
required arc, however, is not independent of the sensor: on the same real trees the noisier hand-held
points needed more arc than TLS for the same accuracy and matched it only at full coverage, as the
Monte Carlo experiment predicts for higher noise (Section 3.1). Mobile scanning compensates for this by
recording nearly the whole circumference. Published comparisons on the same plots report three to six times shorter
field times for hand-held scanning (Table 5; Ryding et al., 2015; Bauwens et al., 2016; Gollob et al.,
2020a, c), whereas processing is not necessarily faster (Bauwens et al., 2016). With mobile data the
estimator and the acceptance rule become the limiting factors: with 3 cm range noise the Kasa fit
underestimated DBH by 1–2 cm despite ample coverage, and a sector rule evaluated in a thin slice rejected
a third of the stems because the few laser channels missed the slice. On the real plots, where stem points were
not segmented, neither system reached more than 59 % within 2 cm, which underlines that segmentation,
not coverage, limits mobile data. Rules, estimators and uncertainty models should therefore be
calibrated for the sensor rather than transferred from TLS.

| Study | Plots | TLS setup | TLS time | Mobile setup | Mobile time | Ratio |
|--------------|------------|----------------|--------|----------------|-----------|-------|
| Bauwens et al. (2016) | 10 inventory plots | 5 scans with spheres (FARO) | 1 h 15 min | ZEB1, walked path | 24 min | 3.1 |
| Gollob et al. (2020a, c) | 20 plots, 20 m radius | 4 scans with 9 spheres (FARO Focus) | 49.6 min | ZEB Horizon, loop and two crossings | 7.3–15.5 min (mean 11.0) | 4.5 |
| Ryding et al. (2015) | 10 m × 10 m subplots | 3 scans, two operators (FARO Focus 3D) | 30 min | ZEB1, one person | < 5 min | ≥ 6 |

**Table 5.** Field time per plot for static TLS and hand-held mobile or personal laser scanning in
studies that used both systems on the same plots (values as reported). Ratio: TLS time divided by mobile
time.

### 4.5 Recommendations and limitations

Five recommendations follow. (1) Choose the estimator with the segmentation in mind: least-squares fits
only for clean stem points, robust arc-constrained fits otherwise. (2) Plan and report coverage as the
visible arc per stem rather than as point density or number of positions. (3) For least-squares fits of
well-segmented stems, aim at 200–225° of visible arc, more for thick or irregular stems; spread static
positions over the plot, or use walking paths. (4) Report the share of rejected stems and let rejected
stems enter plot totals through imputation or uncertainty weighting. (5) Report a per-stem uncertainty
with each diameter.

The simulated scenes had perfect segmentation, no crowns, flat terrain, simple branches in one stand and
one scanner model per mode; the mobile trajectories were ideal, without SLAM drift, which would add a
registration error like the offsets of the Monte Carlo experiment. On SegmentedForests the reference DBH
is itself a fit, and reduced coverage on real data was produced by removing points. The uncertainty was
calibrated on one real dataset, and the uncertainty-weighted estimator was tested on one simulated stand.
The estimator ranking did not depend on their settings (Supplementary Section S1), but the absolute
values for Hough are those of the scikit-image default. Future work should test the mobile results with
real trajectories and several sensors and calibrate the per-stem uncertainty on more real datasets.

## 5. Conclusions

The DBH error of ground-based laser scanning is controlled by the visible part of the stem circumference,
not by point density. With clean stem points, least-squares fits need about 200° (simulation) to 225°
(real bark) of visible arc, more for thick stems, and 3DFin's 202.5° rule sits in this range; without
clean segmentation no coverage rescues least-squares fits, and robust arc-constrained estimators are
needed. Coverage rules keep accepted diameters accurate but leave many stems without a diameter, so that
plot basal area from accepted stems alone is far too low; rejected stems must be reported and enter plot
totals through imputation or, better, an uncertainty-weighted estimate. A per-stem uncertainty from the
point geometry flags poorly fitted stems that an angular rule accepts, but needs calibration on real
stems. Static scan positions should be spread rather than added; walking paths reach the required
coverage far more easily and faster, although noisier mobile points need more arc, so that for mobile data the estimator and the acceptance rule,
matched to the sensor, matter more than coverage itself.

## CRediT authorship contribution statement

**Angel Naya:** Conceptualization, Methodology, Software, Formal analysis, Investigation, Data curation, Visualization, Writing – original draft, Writing – review & editing.

## Declaration of competing interest

The author declares no known competing financial interests or personal relationships that could have appeared to influence the work reported in this paper.

## Declaration of generative AI and AI-assisted technologies in the manuscript preparation process

During the preparation of this work the author used Claude (Anthropic) in order to assist with programming, data analysis and drafting of the text. After using this tool, the author reviewed and edited the content as needed and takes full responsibility for the content of the published article.

## Data availability

All result tables underlying the figures and numbers are included in the Zenodo archive (Naya, 2026); simulated scenes are reproducible from the scripts and seeds. The real point clouds are third-party open data and are not redistributed: SegmentedForests (Laino et al., 2026; MIT), LAUT (Gollob et al., 2020b; CC BY 4.0). All scripts used for this study (Monte Carlo, HELIOS++ scenes and evaluation, real-data analyses, 3DFin experiment, bootstrap, basal area, per-stem uncertainty, mobile simulation, sensitivity analysis and figures) are archived on Zenodo (https://doi.org/10.5281/zenodo.24721586; GPL-3.0-or-later). Third-party software: HELIOS++ 2.2.2 (conda-forge), 3DFin 0.6.0 with dendromatics 0.7.0, scikit-image 0.26, NumPy, SciPy, pandas.

## Funding

This research did not receive any specific grant from funding agencies in the public, commercial, or not-for-profit sectors.

## Acknowledgements

The author thanks the creators of the open datasets SegmentedForests and LAUT for publishing their data under open licences, and the developers of
HELIOS++, 3DFin and scikit-image.

## References

- Abegg, M., Kükenbrink, D., Zell, J., Schaepman, M.E., Morsdorf, F., 2017. Terrestrial laser scanning for forest
  inventories—tree diameter distribution and scanner location impact on occlusion. Forests 8 (6), 184.
  https://doi.org/10.3390/f8060184
- Al-Sharadqah, A., Chernov, N., 2009. Error analysis for circle fitting algorithms. Electronic Journal of
  Statistics 3, 886–911. https://doi.org/10.1214/09-EJS419
- Bauwens, S., Bartholomeus, H., Calders, K., Lejeune, P., 2016. Forest inventory with terrestrial LiDAR: a comparison
  of static and hand-held mobile laser scanning. Forests 7 (6), 127. https://doi.org/10.3390/f7060127
- Calders, K., Adams, J., Armston, J., Bartholomeus, H., Bauwens, S., Bentley, L.P., et al., 2020. Terrestrial laser
  scanning in forest ecology: expanding the horizon. Remote Sensing of Environment 251, 112102.
  https://doi.org/10.1016/j.rse.2020.112102
- Chernov, N., 2010. Circular and Linear Regression: Fitting Circles and Lines by Least Squares. CRC Press.
- Del Perugia, B., Giannetti, F., Chirici, G., Travaglini, D., 2019. Influence of scan density on the estimation of
  single-tree attributes by hand-held mobile laser scanning. Forests 10 (3), 277. https://doi.org/10.3390/f10030277
- Fischler, M.A., Bolles, R.C., 1981. Random sample consensus: a paradigm for model fitting with applications to
  image analysis and automated cartography. Communications of the ACM 24 (6), 381–395.
- Gollob, C., Ritter, T., Nothdurft, A., 2020a. Comparison of 3D point clouds obtained by terrestrial laser
  scanning and personal laser scanning on forest inventory sample plots. Data 5 (4), 103.
  https://doi.org/10.3390/data5040103
- [dataset] Gollob, C., Ritter, T., Nothdurft, A., 2020b. LAUT – Terrestrial and personal laser scanner data from Austrian
  forest inventory plots. Zenodo. https://doi.org/10.5281/zenodo.3698956
- Gollob, C., Ritter, T., Nothdurft, A., 2020c. Forest inventory with long range and high-speed personal laser
  scanning (PLS) and simultaneous localization and mapping (SLAM) technology. Remote Sensing 12 (9), 1509.
  https://doi.org/10.3390/rs12091509
- Gollob, C., Ritter, T., Wassermann, C., Nothdurft, A., 2019. Influence of scanner position and plot size on the
  accuracy of tree detection and diameter estimation using terrestrial laser scanning on forest inventory
  plots. Remote Sensing 11 (13), 1602. https://doi.org/10.3390/rs11131602
- Holvoet, J., Eichhorn, M.P., Giannetti, F., Kükenbrink, D., Liang, X., Mokroš, M., et al., 2025. Terrestrial and
  mobile laser scanning for national forest inventories: from theory to implementation. Remote Sensing of
  Environment 329, 114947. https://doi.org/10.1016/j.rse.2025.114947
- Hyyppä, E., Yu, X., Kaartinen, H., Hakala, T., Kukko, A., Vastaranta, M., Hyyppä, J., 2020. Comparison of backpack,
  handheld, under-canopy UAV, and above-canopy UAV laser scanning for field reference data collection in
  boreal forests. Remote Sensing 12 (20), 3327. https://doi.org/10.3390/rs12203327
- Kuželka, K., 2025. Trajectory design for handheld mobile laser scanning in complex natural forests: a
  simulation approach. ISPRS Journal of Photogrammetry and Remote Sensing 230, 524–546.
  https://doi.org/10.1016/j.isprsjprs.2025.09.025
- Kåsa, I., 1976. A circle fitting procedure and its error analysis. IEEE Transactions on Instrumentation and
  Measurement IM-25 (1), 8–14. https://doi.org/10.1109/TIM.1976.6312298
- Laino, D., Cabo, C., Ordóñez, C., Bolanos, R., Janvier, R., Giulioni, F., Herrmann, M., Hudak, A., Parsons, R.,
  Santín, C., 2026. SegmentedForests: a labelled dataset of terrestrial LiDAR point clouds for semantic
  segmentation of forests. Forestry 99 (2). https://doi.org/10.1093/forestry/cpaf062
- Laino, D., Cabo, C., Prendes, C., Janvier, R., Ordóñez, C., Nikonovas, T., Doerr, S., Santín, C., 2024. 3DFin:
  a software for automated 3D forest inventories from terrestrial point clouds. Forestry 97 (4), 479–496.
  https://doi.org/10.1093/forestry/cpae020
- Li, L., Mu, X., Soma, M., Wan, P., Qi, J., Hu, R., Zhang, W., Tong, Y., Yan, G., 2021. An iterative-mode scan
  design of terrestrial laser scanning in forests for minimizing occlusion effects. IEEE Transactions on
  Geoscience and Remote Sensing 59 (4), 3547–3566. https://doi.org/10.1109/TGRS.2020.3018643
- Liang, X., Hyyppä, J., Kaartinen, H., et al., 2018. International benchmarking of terrestrial laser scanning
  approaches for forest inventories. ISPRS Journal of Photogrammetry and Remote Sensing 144, 137–179.
  https://doi.org/10.1016/j.isprsjprs.2018.06.021
- Liang, X., Kankare, V., Hyyppä, J., Wang, Y., Kukko, A., Haggrén, H., et al., 2016. Terrestrial laser scanning in
  forest inventories. ISPRS Journal of Photogrammetry and Remote Sensing 115, 63–77.
  https://doi.org/10.1016/j.isprsjprs.2016.01.006
- Liang, X., Kukko, A., Kaartinen, H., Hyyppä, J., Yu, X., Jaakkola, A., Wang, Y., 2014. Possibilities of a personal
  laser scanning system for forest mapping and ecosystem services. Sensors 14 (1), 1228–1248.
  https://doi.org/10.3390/s140101228
- [dataset] Naya, A., 2026. Code and results for: How much of the stem must a terrestrial laser scanner see? Diameter error as a function of circumferential coverage. Zenodo, v5. https://doi.org/10.5281/zenodo.24721586
- Olofsson, K., Holmgren, J., Olsson, H., 2014. Tree stem and height measurements using terrestrial laser scanning
  and the RANSAC algorithm. Remote Sensing 6 (5), 4323–4344. https://doi.org/10.3390/rs6054323
- Pueschel, P., Newnham, G., Rock, G., Udelhoven, T., Werner, W., Hill, J., 2013. The influence of scan mode and
  circle fitting on tree stem detection, stem diameter and volume extraction from terrestrial laser scans.
  ISPRS Journal of Photogrammetry and Remote Sensing 77, 44–56. https://doi.org/10.1016/j.isprsjprs.2012.12.001
- Ritter, T., Gollob, C., Nothdurft, A., 2020. Towards an optimization of sample plot size and scanner position
  layout for terrestrial laser scanning in multi-scan mode. Forests 11 (10), 1099. https://doi.org/10.3390/f11101099
- Ryding, J., Williams, E., Smith, M.J., Eichhorn, M.P., 2015. Assessing handheld mobile laser scanners for forest
  surveys. Remote Sensing 7 (1), 1095–1111. https://doi.org/10.3390/rs70101095
- Winiwarter, L., Esmorís Pena, A.M., Weiser, H., Anders, K., Martínez Sánchez, J., Searle, M., Höfle, B., 2022.
  Virtual laser scanning with HELIOS++: a novel take on ray tracing-based simulation of topographic
  full-waveform 3D laser scanning. Remote Sensing of Environment 269, 112772. https://doi.org/10.1016/j.rse.2021.112772
- van der Walt, S., Schönberger, J.L., Nunez-Iglesias, J., Boulogne, F., Warner, J.D., Yager, N., Gouillart, E.,
  Yu, T., the scikit-image contributors, 2014. scikit-image: image processing in Python. PeerJ 2, e453.
  https://doi.org/10.7717/peerj.453

# Supplementary material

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

% An open, containerised pipeline turning multi-image captures — from consumer 360° cameras to terrestrial laser scanners — into web-navigable 3D scenes
%
%

**Author:** Angel Naya, Independent Researcher, Berlin, Germany\
**Corresponding author:** Angel Naya, angel.naya@posteo.de

## Abstract

Walkable 360° panoramas are widely used for documentation and outreach, but producing
them usually relies on proprietary, cloud-bound tools. We present an open-source,
containerised processing chain with a browser-based interface that turns multi-image
captures into walkable web scenes. It handles two input classes that are normally
treated separately: captures without known pose, which are stitched, and the RGB
images of terrestrial laser scanners (TLS), whose poses are stored in the E57 file
and which are reprojected directly. On sixty automatically selected CC0 reference
panoramas, pose-based reprojection yields a usable panorama in every case (median
30.7 dB PSNR, 0.93 SSIM), whereas Hugin and OpenCV fail on the scanner-like camera
layout: zenith and nadir frames are misplaced or dropped in nearly every run. On
20 real TLS setups neither stitcher registers the images at all, while the
reprojected panoramas agree with the scanner's own coloured point cloud to
0.26 px. Software and evaluation code are openly available.

**Keywords:** panorama stitching; 360° imaging; image reprojection; image quality
assessment; terrestrial laser scanning; open-source software

## 1. Introduction

Interactive 360° panoramas and 3D point clouds are used to document and
communicate spatial states in forest and environmental monitoring, surveying,
cultural heritage, and teaching. Two obstacles recur. First, the common routes are
either proprietary and cloud-bound (camera apps with vendor hosting) or
fragmented: a stitching tool, a web viewer, and a server must be wired together by
hand, and there is no reproducible path from raw captures to a published, walkable
scene. Second, a valuable data source is routinely left unused: terrestrial laser
scanners (TLS) record RGB images whose camera poses are stored alongside the
geometry in the E57 exchange format (Huber, 2011), yet these images serve mainly to colourise
the point cloud or, as panoramic reflectance images, to register scans (Houshiar et al., 2015; Kang et al., 2009) — not
as navigable panoramas in their own right.

We address both with one open-source tool. Its contribution is not an individual
component — panorama stitching (Brown and Lowe, 2007; Szeliski, 2006) and web panorama viewers (Petroff, 2019) are established
— but their integration into **one automated, containerised, GUI-driven chain**,
and specifically the **unification of the two input classes**: captures whose pose
must be estimated are stitched; captures whose pose is known are reprojected
directly to the equirectangular domain, which is faster and free of stitching
failure modes. Scenes can carry georeferenced markers, for example tree-inventory
data derived from the same point cloud, and are served fully self-hosted, without
a cloud dependency. The same chain thus covers the device spectrum from consumer
360° cameras to survey-grade TLS.

We evaluate the two routes against two widely used open stitchers, Hugin and OpenCV,
on sixty CC0 panoramas selected by a fixed rule, on 20 real TLS setups with an
independent geometric reference (the scanner's own point cloud), and on a real
hand-held capture. The evaluation shows that for TLS camera layouts the stored poses
are not an optimisation but a precondition: without them the images cannot be
registered at all. From a photogrammetric point of view the comparison is one of
exterior orientation: feature-based stitching re-estimates the orientation of every
image from overlap, whereas the scanner has already determined it in its own
calibration and registration; we quantify what is lost when this information is
discarded, and verify the stored orientation independently against the scan's
point cloud.

## 2. Software design

### 2.1 Software architecture

![**Figure 1.** Two input classes, one chain. The input class is determined from
the data (`detect_input_class`), not declared by the user: an `.e57` container
carries pose and is reprojected; a single 2:1 image is taken over as is; several
images without pose are stitched. For TLS input, the point cloud is added to the
scene; inventory data derived from it with the repository scripts can be attached
as georeferenced markers (dashed).
](figures/fig1_architektur.svg){width=100%}

The system is packaged as Docker services orchestrated by Compose: a
processing/API service (Python, FastAPI, job queue), an S3-compatible object store
(Garage), a reverse proxy with automatic TLS (Caddy), and the browser-based studio
GUI. A single command brings up the stack.

At upload, the input class is determined automatically (`detect_input_class`): an
`.e57` file triggers reprojection; a single image with a 2:1 aspect ratio is
accepted as a finished equirectangular panorama; several images trigger stitching.
A single image with another aspect ratio is rejected rather than guessed.

### 2.2 Functionality

- **Stitching branch** (pose unknown): Hugin/Panotools with automatic control-point
  detection (`cpfind`, `cpclean`), optimisation (`autooptimiser`), and seam
  blending (`nona`, `enblend`); no manual control points.
- **Reprojection branch** (pose known): the per-image poses from the E57 file are
  used to resample the RGB images into a seamless equirectangular panorama
  (bilinear sampling).
- **Point cloud**: the E57 point cloud is converted into web-ready levels of detail.
- **Viewing**: panorama viewer (Pannellum; Petroff, 2019) and point-cloud viewer (three.js);
  for very large clouds, dedicated streaming renderers such as Potree (Schütz, 2016) remain
  the reference.
- **Markers**: placed by clicking into the panorama in the studio GUI, or imported
  from point-cloud analyses.
- **Publishing**: self-hosted (Caddy + Garage) or as a static export.

## 3. Application and evaluation

### 3.1 Scanner RGB → walkable scene with inventory markers

A Leica BLK360 scan of the Renon forest plot (ICOS station IT-Ren, E57; Chang et al., 2025) with
six pinhole images and poses per setup is reprojected to a seamless
equirectangular panorama; the co-registered point cloud is added, and
tree-inventory markers computed with the repository scripts (stem position, DBH,
height, crown metrics, growth projection) are placed in the walkable scene. One
acquisition thus yields both a visual record and a data carrier.

The markers are only as reliable as the scan geometry behind them. For plot-wide
TLS clouds the inventory scripts use 3DFin (Laino et al., 2024) as stem detector. On two manually
labelled plots of the SegmentedForests dataset (Laino et al., 2026) it reaches 98.5 % recall /
95.7 % precision (plot_06, 68 stems) and 94.5 % / 100 % (plot_07, 128 stems). This
accuracy depends on circumferential stem coverage: 3DFin accepts a diameter only if
the stem cross-section at breast height is covered in at least 9 of 16 sectors
(≈ 202°). The labelled plots offer a median arc of 280–360°; on the Renon stand,
merged from four nearby scan positions, the median is 180°, and 3DFin declines a
diameter for 29 of 37 detected stems — correct behaviour, since the data do not
support one. A systematic comparison of detectors as a function of coverage is
beyond the scope of this paper; per-method results are documented in the
repository (`scripts/BENCH_DETECTION.md`).

### 3.2 Panorama quality against CC0 ground truth

**Design.** Sixty reference panoramas were drawn from all 1001 HDRIs on Poly Haven
(CC0, tonemapped JPEG) by a fixed rule — identifiers sorted, every 16.7th taken —
without manual selection (44 outdoor, 16 indoor scenes). From each we render
synthetic captures with exactly known pose and rebuild a 2048×1024 panorama in four
ways (Table 1):

- **Hugin, fisheye** — six 180° circular-fisheye frames at 60° spacing, pose
  withheld, stitched with the chain's default Hugin pipeline (Hugin 2023.0:
  `cpfind --multirow`, `cpclean`, `autooptimiser -a -m -l -s`, `nona`, `enblend`);
- **Hugin, pinhole** and **OpenCV, pinhole** — the *same* eight 90° pinhole frames
  that the reprojection branch uses (six around the horizon, zenith, nadir), pose
  withheld; registered with Hugin (as above) or with the OpenCV stitcher (feature
  matching, bundle adjustment, wave correction; Bradski, 2000);
- **Reprojection** — the same eight frames with their known pose.

To compare *registration* rather than blending, the pinhole panoramas of Hugin and
OpenCV are rendered with the estimated poses through the same equirectangular
renderer as the reprojection branch. A stitcher cannot know the absolute
orientation, so its result is aligned to the reference by one global rotation,
estimated for every method in the same way as the robust chordal mean of
R~true~R~est~^T^ over the cameras (cameras off by more
than 5° are excluded from the mean and counted as misregistered). The registration
itself never sees the true poses. A run is **completed** if a panorama is written
and **usable** if it also covers at least 95 % of the sphere with no misregistered
camera. Quality is measured against the original (PSNR, SSIM; Wang et al., 2004),
together with the median local displacement (seam offset, below) and the median
camera rotation error.

**Table 1.** Sixty CC0 panoramas, four reconstruction routes. Medians over the completed runs, for PSNR
with interquartile range.

| Route | Compl. | Usable | Misreg. | PSNR (dB) | SSIM | Cov. (%) | Seam (px) | Rot. (°) | Time (s) |
|--------------|-------|-------|-------|----------------|------|------|------|------|------|
| Hugin fisheye | 57 | 11 | 46 | 16.6 [13.7–19.0] | 0.57 | 77.8 | 4.35 | – ¹ | 7.2 |
| Hugin pinhole | 44 | 1 | 43 | 21.0 [19.9–23.9] | 0.86 | 48.8 | 0.13 | 0.023 | 10.1 |
| OpenCV pinhole | 56 | 0 | 13 | 22.2 [18.7–25.2] | 0.70 | 48.6 | 1.02 | 0.21 | 1.8 |
| **Reprojection** | **60** | **60** | **0** | **30.7 [29.1–32.7]** | **0.93** | **99.7** | **0.11** | **0** | **1.4** |

Compl. = completed runs; Misreg. = runs with at least one misregistered camera;
Cov. = coverage of the sphere; Seam = median seam offset; Rot. = median camera
rotation error; Time = runtime per scene. Reprojection uses the known poses.

¹ In 46 of 57 completed fisheye runs the registration collapsed (median error 90°);
over the 11 usable runs the median rotation error is 0.044°, PSNR 26.1 dB
[24.4–28.7], SSIM 0.88 and seam offset 0.14 px.

The pose-based route reconstructs all sixty scenes and is the most accurate on every
measure. The stitching routes fail in characteristic ways. With fisheye frames,
Hugin's automatic pipeline completes 57 runs but places the frames correctly in only
11; in the inspected failures all six frames end up at nearly the same orientation.
With the scanner-like pinhole layout both stitchers register the horizontal ring
well (median rotation error 0.02° for Hugin, 0.2° for OpenCV), but not the zenith and
nadir frames, which overlap the ring only in their corners: Hugin leaves at least one
of them misplaced in 43 of 44 completed runs, OpenCV drops them from the panorama
(median coverage 49 %). This layout — four to six side cameras plus zenith and
nadir, each about 90° wide — is the one used by TLS instruments (Section 3.3), so
the result shows why stored poses are not merely faster but necessary there.

**Seam offset** is the local displacement measured by block-wise phase
correlation (Kuglin and Hines, 1975) with 64-px blocks, 50 % overlap, and
low-structure blocks discarded. It separates correct from failed reconstructions
more sharply than PSNR or SSIM (0.11–0.14 px for correct ones versus 4.35 px median
for the fisheye runs, most of which failed).

The synthetic captures share one nodal point and simulate no sensor noise,
exposure differences, or lens distortion; they measure the geometry of the chain,
not camera image quality. Absolute PSNR is limited by the resolution chain and is
meaningful only in the comparison of the routes. The OpenCV and Hugin pinhole
results use the stitchers' registration only; their own blending was not evaluated.

### 3.3 Real scanner images: stitching versus stored poses

The synthetic layout of Section 3.2 is taken from a real instrument. Every setup of
the Renon campaign (Leica BLK360, ICOS station IT-Ren; Chang et al., 2025) stores six
2048×2048 pinhole images of about 90° field of view — four around the horizon, one
to the zenith, one to the nadir — together with their poses. We streamed the first
20 setups of the public archive and processed each one three ways: with the stored
poses (reprojection branch), and without poses through Hugin and through the OpenCV
stitcher, configured as in Section 3.2.

**Stitching.** Neither stitcher registers a single setup. Hugin finds no control
points between the images (`autooptimiser` reports no control points in 20 of 20 setups); OpenCV aborts with too few matches (20 of 20 setups).
The images barely overlap — which also means that the reference-free seam offset of
Section 3.4 cannot be measured on them.

**Stored poses.** As an independent geometric reference we use the scan itself:
each point of the coloured point cloud is projected from the camera origin into the
panorama canvas with exactly the mapping of the renderer (nearest point per pixel),
and the result is compared with the reprojected panorama, without any alignment
(Fig. 2). Over 19 setups (the twentieth contains an unreadable image file) the median local displacement between the two is
**0.26 px** at 2048 px width (0.046°; per-setup medians 0.24–0.30 px), and
SSIM is 0.76 (per-setup range 0.68–0.78). The geometric agreement is therefore at the sub-pixel level. PSNR
(12.9 dB) is low because point colours and image pixels differ photometrically
(exposure, colour processing, gaps between points), not geometrically; it is
reported for completeness only.

![**Figure 2.** Renon setup 001 (Leica BLK360; data: Chang et al., 2025, CC BY 4.0).
(a) Panorama reprojected from the six scanner images with the poses stored in the
E57 file. (b) The coloured point cloud of the same scan, projected from the camera
origin with the same mapping; black: no point. Both coincide without alignment;
neither Hugin nor OpenCV could register the six images.](../figures/fig2_tls_cloud.png){width=100%}

### 3.4 Real captures: the cost of parallax

To quantify how far the synthetic setting is from reality, `eval_seams.py`
measures seam offset **without a reference panorama**: `nona` remaps each capture
separately into the panorama canvas, and where two source images overlap they show
the same viewing direction — with perfect registration and rotation about the
nodal point they would be identical there. Their local displacement is the error.

The real capture is **PASSTA LunchRoom** (Meneghetti et al., 2015): 72 photographs from a rotating
Canon EOS 70D with supplied calibration. As a control, synthetic captures with
identical geometry are rendered from a CC0 panorama (18 positions, 93.6°
rectilinear, same stitching chain, same canvas width), so that the real captures
differ only by genuine parallax, sensor noise, and exposure differences:

| | synthetic (parallax-free) | real (rotating camera) |
|---|--:|--:|
| seam offset, median | **0.07 px** | **3.95 px** |
| p95 | 0.18 px | 24.78 px |
| maximum | 0.48 px | 29.99 px |
| blocks above 1 px | 0.0 % | 67.5 % |

The median is ~56× higher and the 95th percentile ~140×. The synthetic stitching
figures are therefore upper bounds of real stitching quality, and the advantage of
reprojection measured in Section 3.2 is a lower bound. PASSTA LunchRoom is an
indoor scene with nearby objects, where parallax is strongest; outdoor scenes with
mostly distant objects will fare better. The reprojection branch is unaffected: it
has no overlap seams, because every viewing direction comes from exactly one
camera. For an automatic quality flag this means that a threshold derived from
synthetic data (e.g. > 1 px) does not transfer to real captures and has to be
calibrated on real data.

### 3.5 Runtime per input class

Measured end to end through the running containerised service (upload, queue,
processing, publication), with the input type not declared:

| Input class | captures | input | upload | processing | **total** |
|---|--:|--:|--:|--:|--:|
| Consumer 360° (finished equirect) | 1 | 2.5 MB | 0.2 s | 2.0 s | **2.2 s** |
| DSLR/fisheye (stitching) | 18 | 6.9 MB | 0.4 s | 69.3 s | **69.7 s** |
| TLS scan (E57, reprojection) | 1 | 177.9 MB | 4.8 s | 27.7 s | **32.5 s** |

Medians of two runs each on a consumer CPU; the input class was detected
correctly in all runs, and no manual intervention was needed. The 178 MB scan
finishes in 32 s, the 6.9 MB of individual frames take 70 s: cost comes from
registration, not from data volume — precisely what pose-based reprojection
avoids.

## 4. Discussion

The tool makes reproducible, self-hosted 360°/3D documentation available without
vendor lock-in, from consumer cameras to TLS, through one GUI. Its central technical
point is the treatment of TLS images. Their camera layout — a handful of ~90° views
around the horizon plus zenith and nadir — leaves almost no overlap, which is what
feature-based stitching needs. In the synthetic comparison both open stitchers
registered the horizontal ring accurately but misplaced or dropped the polar frames
in nearly every run; on the real BLK360 images they found nothing to match at all.
The poses stored in the E57 file remove this problem entirely: the reprojected
panoramas are complete, five to seven times faster to compute than with Hugin, and coincide with
the scanner's point cloud at the sub-pixel level.

Three limitations apply. First, the stitchers were run with their default automatic
settings, as a non-expert user would; expert tuning, manual control points, or rig
templates can rescue individual scenes, but not the missing overlap of TLS images.
Second, the synthetic captures are parallax-free; Section 3.4 shows that real
hand-held captures are considerably harder for stitching, so the gap measured here is
a lower bound. Third, only one TLS instrument and campaign were available as open
data with embedded images; other scanners use different camera layouts.

For forest and environmental monitoring, one acquisition yields a walkable panorama,
the point cloud, and inventory markers in the same scene, which supports
communication and revisiting of plots. Seam offset provides a candidate quality
signal for automated batch processing, subject to calibration on real captures.

## 5. Conclusions

We presented an open-source, containerised, GUI-driven chain that converts
multi-image captures — with or without known pose — into walkable web scenes,
self-hostable end to end. On sixty CC0 reference panoramas, pose-based reprojection
was usable in all cases and the most accurate route, while Hugin and OpenCV failed on
the polar frames of the scanner-like layout; on 20 real TLS setups neither stitcher
could register the images, and the reprojected panoramas matched the scanner's point
cloud to 0.26 px. Future work: calibrate the seam-offset quality flag on real
captures and integrate it into the GUI; extend the TLS comparison to other
instruments as open data become available; and run a usability study with non-expert
users (System Usability Scale; Brooke, 1996; Sauro and Lewis, 2016).

## Software availability

For3Dsuite (Angel Naya, 2026) is free software under the GNU General Public License
v3.0 or later. It runs on a consumer PC without GPU (runtimes in Section 3.5) and
requires Docker and Docker Compose; it is written in Python and JavaScript (about
2 MB of source code). The source code, container recipe, evaluation scripts and
per-scene results are archived on Zenodo: https://doi.org/10.5281/zenodo.23323560.

## Data availability statement

All data used in this work are third-party open data. Terrestrial laser scans:
Renon / ICOS IT-Ren, campaign CP2 (Leica BLK360, E57; CC BY 4.0; Chang et al., 2025),
first 20 setups of the public archive, and SegmentedForests (MIT; Laino et al., 2026).
Reference panoramas: sixty Poly Haven HDRIs (CC0, https://polyhaven.com), selected by
a fixed rule; the list of identifiers is part of the archived evaluation results.
Real multi-image capture: PASSTA LunchRoom (CC BY 4.0; Meneghetti et al., 2015).
Source code, container recipe, evaluation scripts and per-scene results
(GPL-3.0-or-later) are archived on Zenodo (see Software availability).

## Conflict of interest statement

The author declares no conflict of interest.

## Funding

This research received no specific grant from any funding agency in the public,
commercial or not-for-profit sectors.

## Use of generative AI

During the preparation of this work the author used Claude (Anthropic) to assist with
programming, data analysis and drafting of the text. The author reviewed and edited
all content and takes full responsibility for the publication.

## Author contributions

Angel Naya: conceptualisation, methodology, software, validation, formal analysis,
data curation, visualisation, writing (original draft, review and editing).

## Acknowledgements

The author thanks the providers of the open datasets used here: Chang et al. and
the ICOS ecosystem station IT-Ren for the Renon laser scans, the authors of
SegmentedForests and PASSTA, and the Poly Haven contributors.

## References

Brooke, J. (1996). SUS: a "quick and dirty" usability scale. In: *Usability
Evaluation in Industry*, Taylor & Francis, 189–194.

Bradski, G. (2000). The OpenCV library. *Dr. Dobb's Journal of Software Tools* 25(11),
120–125.

Brown, M., Lowe, D. G. (2007). Automatic panoramic image stitching using
invariant features. *International Journal of Computer Vision* 74(1), 59–73.
https://doi.org/10.1007/s11263-006-0002-3

Chang, M., Candotti, A., von Ellenrieder, K., Tomelleri, E., Camurri, M.
(2025). Data for: "A multi-platform LiDAR dataset for standardized forest
inventory measurement at long term ecological monitoring sites" [Dataset].
Zenodo. https://doi.org/10.5281/zenodo.17186174

Houshiar, H., Elseberg, J., Borrmann, D., Nüchter, A. (2015). A study of
projections for key point based registration of panoramic terrestrial 3D laser
scan. *Geo-spatial Information Science* 18(1), 11–31.
https://doi.org/10.1080/10095020.2015.1017913

Huber, D. (2011). The ASTM E57 file format for 3D imaging data exchange.
*Proc. SPIE* 7864, Three-Dimensional Imaging, Interaction, and Measurement,
78640A. https://doi.org/10.1117/12.876555

Kang, Z., Li, J., Zhang, L., Zhao, Q., Zlatanova, S. (2009). Automatic registration of terrestrial laser scanning
point clouds using panoramic reflectance images. *Sensors* 9(4), 2621–2646.
https://doi.org/10.3390/s90402621

Kuglin, C. D., Hines, D. C. (1975). The phase correlation image alignment
method. *Proc. IEEE Int. Conf. on Cybernetics and Society*, 163–165.

Laino, D., Cabo, C., Prendes, C., Janvier, R., Ordóñez, C., Nikonovas, T., Doerr, S.,
Santín, C. (2024). 3DFin: a software for
automated 3D forest inventories from terrestrial point clouds. *Forestry* 97(4),
479–496. https://doi.org/10.1093/forestry/cpae020

Laino, D., Cabo, C., Ordóñez, C., Bolanos, R., Janvier, R., Giulioni, F., Herrmann, M.,
Hudak, A., Parsons, R., Santín, C. (2026). SegmentedForests: a labelled
dataset of terrestrial LiDAR point clouds for semantic segmentation of forests.
*Forestry* 99(2). https://doi.org/10.1093/forestry/cpaf062 · Data:
https://doi.org/10.5281/zenodo.17396681

Meneghetti, G., Danelljan, M., Felsberg, M. (2015). Image alignment for
panorama stitching in sparsely structured environments [Dataset]. Zenodo.
CC BY 4.0. https://doi.org/10.5281/zenodo.19663081

Petroff, M. A. (2019). Pannellum: a lightweight web-based panorama viewer.
*Journal of Open Source Software* 4(40), 1628.
https://doi.org/10.21105/joss.01628

Sauro, J., Lewis, J. R. (2016). *Quantifying the User Experience: Practical
Statistics for User Research*, 2nd ed., Morgan Kaufmann.

Schütz, M. (2016). *Potree: Rendering large point clouds in web browsers.*
Diploma thesis, TU Wien.

Szeliski, R. (2006). Image alignment and stitching: a tutorial. *Foundations
and Trends in Computer Graphics and Vision* 2(1), 1–104.
https://doi.org/10.1561/0600000009

Wang, Z., Bovik, A. C., Sheikh, H. R., Simoncelli, E. P. (2004). Image quality
assessment: from error visibility to structural similarity. *IEEE Transactions on
Image Processing* 13(4), 600–612. https://doi.org/10.1109/TIP.2003.819861

*Software used, with the versions that produced the reported figures:*
Hugin/Panotools 2024.0.1 in the service (Section 3.5) and 2023.0 in the evaluation (Sections 3.2–3.3; GPL-2.0), Pannellum 2.5.6 (MIT), three.js r160 (MIT),
Caddy 2 (Apache-2.0), Garage 1.0.1 (AGPL-3.0), FastAPI (MIT), NumPy 1.26.4,
Pillow 12.3.0, OpenCV (opencv-python-headless from PyPI, December 2026; Apache-2.0), pye57 (MIT), laspy 2.5.4, 3DFin/dendromatics, TreeGrOSS (GPL-3.0,
isolated as a separate process).

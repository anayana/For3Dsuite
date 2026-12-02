Angel Naya\
Independent Researcher, Berlin, Germany\
angel.naya@posteo.de

To the Editors of *Journal of Visual Communication and Image Representation*

Dear Editors,

please consider the manuscript **"An open, containerized pipeline turning
multi-image captures — from consumer 360° cameras to terrestrial laser scanners —
into web-navigable 3D scenes"** for publication as a research article in *Journal of Visual Communication and
Image Representation*.

The manuscript presents For3Dsuite, an open-source (GPL-3.0-or-later),
containerized processing chain with a browser-based interface that turns
multi-image captures into walkable web scenes. It handles two input classes that
are usually treated separately: captures without known pose, which are stitched,
and the RGB images of terrestrial laser scanners, whose poses are stored in the
E57 file and which are reprojected directly. In a ground-truth evaluation on
eleven CC0 reference panoramas, the pose-based branch outperforms stitching on
every measure, yields a usable panorama for all scenes, and is about seven times
faster; a reference-free measurement on real captures quantifies how strongly
parallax degrades stitching.

The work fits the scope of the journal: it compares two ways of forming 360° panoramic
image representations (feature-based stitching versus pose-based reprojection of
laser-scanner imagery), evaluates them with image-quality measures (PSNR, SSIM, seam
offset), and delivers the results as interactive web visualizations. It is
fully reproducible: the source code is archived on Zenodo (details in the section "Code availability"), and all data
used are third-party open data.

The manuscript has not been published and is not under consideration elsewhere.
The author declares no competing interests.

Sincerely,\
Angel Naya

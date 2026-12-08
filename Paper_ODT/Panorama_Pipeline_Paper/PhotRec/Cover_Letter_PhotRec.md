Angel Naya
Independent Researcher, Berlin, Germany
angel.naya@posteo.de

To the Editors of *The Photogrammetric Record*

**Submission of an original research paper: "An open, containerised pipeline turning
multi-image captures — from consumer 360° cameras to terrestrial laser scanners — into
web-navigable 3D scenes"**

Dear Editors,

I submit the above manuscript for consideration in *The Photogrammetric Record*.

Terrestrial laser scanners record RGB images together with their exterior orientation
in the E57 file, yet these images are rarely used as panoramas in their own right. The
paper asks whether this stored orientation is needed, or whether standard
feature-based stitching recovers it. The answer is clear:

- On sixty CC0 reference panoramas with a scanner-like camera layout, the open
  stitchers Hugin and OpenCV register the horizontal ring of images but misplace or
  drop the zenith and nadir frames in nearly every run; reprojection with the known
  orientation is usable in all sixty cases.
- On 20 real setups of a Leica BLK360 campaign (open data), neither stitcher registers
  a single setup, whereas the panoramas reprojected with the stored orientation agree
  with the scanner's own coloured point cloud to 0.26 px (0.046°) without any
  alignment.

The work is implemented in an open-source, self-hostable processing chain; software,
evaluation scripts and all per-scene results are archived on Zenodo, and all data are
openly licensed. I believe the topic — image orientation, laser scanning and
panoramic imaging — fits the scope of the journal.

The manuscript has not been published and is not under consideration elsewhere. There
are no conflicts of interest and no funding to declare. I wish to publish under the
standard (subscription) model.

Yours sincerely,
Angel Naya

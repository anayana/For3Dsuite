#!/usr/bin/env python3
"""Abbildung 2 fuer Paper A: E57-Panorama ueber der Punktwolke desselben Scans."""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

src = Path(sys.argv[1] if len(sys.argv) > 1 else
           "Paper_ODT/Panorama_Pipeline_Paper/eval_tls/beispiel")
out = Path(sys.argv[2] if len(sys.argv) > 2 else
           "Paper_ODT/Panorama_Pipeline_Paper/figures/fig2_tls_cloud.png")
a = Image.open(next(src.glob("*_e57.png"))).convert("RGB")
b = Image.open(next(src.glob("*_cloud.png"))).convert("RGB")
W = 1800
H = W // 2
crop = int(H * 0.80)            # unteres Fuenftel (Nadir, ohne Bild) weglassen
a = a.resize((W, H)).crop((0, 0, W, crop))
b = b.resize((W, H)).crop((0, 0, W, crop))
pad = 50
fig = Image.new("RGB", (W, 2 * crop + 2 * pad), "white")
fig.paste(a, (0, pad))
fig.paste(b, (0, 2 * pad + crop))
d = ImageDraw.Draw(fig)
try:
    f = ImageFont.truetype("DejaVuSans.ttf", 30)
except OSError:
    f = ImageFont.load_default()
d.text((8, 8), "(a) Panorama reprojected from the six scanner images with the E57 poses", fill="black", font=f)
d.text((8, crop + pad + 8), "(b) Coloured point cloud of the same scan, projected from the camera origin",
       fill="black", font=f)
out.parent.mkdir(parents=True, exist_ok=True)
fig.save(out, optimize=True)
print(out, fig.size)

#!/usr/bin/env python3
"""stitch_opencv.py -- Zweites Stitching-Verfahren fuer den Vergleich: OpenCV.

Registriert einen Bildsatz OHNE bekannte Pose mit dem OpenCV-Stitcher
(Merkmale, Paarabgleich, Buendelausgleich, Horizontkorrektur) und gibt die
geschaetzten Kameras als poses.json im Format von reproject_pano.py aus. Das
Panorama wird dann mit DEMSELBEN Equirect-Renderer erzeugt wie im
posen-basierten Zweig. Der Vergleich misst damit genau den Unterschied
"geschaetzte Pose" gegen "bekannte Pose" -- Ueberblendung und Abtastung sind
identisch.

OpenCV-Konvention: Kamera x rechts, y unten, z vorwaerts; R bildet
Kamerastrahlen in die Welt ab (Strahl = R K^-1 [u v 1]); nach der
Horizontkorrektur zeigt Welt-y nach unten. reproject_pano.py erwartet eine
Welt mit z oben; die Achsen werden entsprechend umgesetzt.

  python scripts/stitch_opencv.py <bilderverzeichnis> <out.jpg> --width 2048
"""
import argparse
import json
import math
import subprocess
import sys
import time
from pathlib import Path

import cv2
import numpy as np

HERE = Path(__file__).resolve().parent
# OpenCV-Welt (x rechts, y unten, z vorwaerts) -> Renderer-Welt (z oben).
# Die Renderer-Welt ist gegenueber einem ueblichen Equirect-Panorama gespiegelt
# (Laengengrad waechst nach links; pano_to_views.py gleicht das mit sx=-1 aus).
# Dieselbe Spiegelung hier: Welt-Spiegel M und Kamera-Spiegel F heben sich in
# der Determinante auf (R bleibt eine echte Drehung), gerendert mit --sx -1.
M = np.array([[0, 0, 1], [1, 0, 0], [0, -1, 0]], float)
F = np.diag([-1.0, 1.0, 1.0])


def R_to_quat(R):
    """Rotationsmatrix -> Quaternion (w, x, y, z)."""
    t = np.trace(R)
    if t > 0:
        s = math.sqrt(t + 1.0) * 2
        return [0.25 * s, (R[2, 1] - R[1, 2]) / s, (R[0, 2] - R[2, 0]) / s,
                (R[1, 0] - R[0, 1]) / s]
    i = int(np.argmax(np.diag(R)))
    if i == 0:
        s = math.sqrt(1.0 + R[0, 0] - R[1, 1] - R[2, 2]) * 2
        return [(R[2, 1] - R[1, 2]) / s, 0.25 * s, (R[0, 1] + R[1, 0]) / s,
                (R[0, 2] + R[2, 0]) / s]
    if i == 1:
        s = math.sqrt(1.0 + R[1, 1] - R[0, 0] - R[2, 2]) * 2
        return [(R[0, 2] - R[2, 0]) / s, (R[0, 1] + R[1, 0]) / s, 0.25 * s,
                (R[1, 2] + R[2, 1]) / s]
    s = math.sqrt(1.0 + R[2, 2] - R[0, 0] - R[1, 1]) * 2
    return [(R[1, 0] - R[0, 1]) / s, (R[0, 2] + R[2, 0]) / s,
            (R[1, 2] + R[2, 1]) / s, 0.25 * s]


def quat_to_R(q):
    w, x, y, z = q
    return np.array([
        [1 - 2*(y*y+z*z), 2*(x*y-z*w),     2*(x*z+y*w)],
        [2*(x*y+z*w),     1 - 2*(x*x+z*z), 2*(y*z-x*w)],
        [2*(x*z-y*w),     2*(y*z+x*w),     1 - 2*(x*x+y*y)]])


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("imgdir")
    ap.add_argument("out")
    ap.add_argument("--width", type=int, default=2048)
    ap.add_argument("--regres", type=float, default=0.6,
                    help="Registrierungsaufloesung in Megapixel (OpenCV-Standard 0.6)")
    ap.add_argument("--gauge", help="NUR fuer die Auswertung: poses.json mit den wahren "
                    "Posen (pano_to_views.py). Damit wird die beliebige Gesamtdrehung "
                    "der Schaetzung (Eichfreiheit) per Mittelung festgelegt und der "
                    "Winkelfehler je Kamera berichtet; die Registrierung selbst sieht "
                    "die wahren Posen nie.")
    ap.add_argument("--conf", type=float, default=0.6,
                    help="Panorama-Konfidenzschwelle (OpenCV-Standard 1.0)")
    args = ap.parse_args()

    files = sorted(p for p in Path(args.imgdir).iterdir()
                   if p.suffix.lower() in (".jpg", ".jpeg", ".png"))
    imgs = [cv2.imread(str(p)) for p in files]
    if len(imgs) < 2:
        sys.exit("zu wenige Bilder")
    t0 = time.time()
    st = cv2.Stitcher_create(cv2.Stitcher_PANORAMA)
    st.setRegistrationResol(args.regres)
    st.setPanoConfidenceThresh(args.conf)
    st.setWaveCorrection(True)
    status = st.estimateTransform(imgs)
    if status != cv2.Stitcher_OK:
        sys.exit(f"OpenCV-Registrierung fehlgeschlagen (Status {status})")
    used = list(st.component())
    cams = st.cameras()
    dt_reg = time.time() - t0

    out = Path(args.out)
    tmp = out.with_suffix(".opencv")
    tmp.mkdir(parents=True, exist_ok=True)
    poses = []
    for idx, cam in zip(used, cams):
        h, w = imgs[idx].shape[:2]
        ws = min(1.0, math.sqrt(args.regres * 1e6 / (w * h)))
        f = float(cam.focal) / ws
        R = M @ np.asarray(cam.R, float) @ F
        poses.append({
            "file": files[idx].name, "width": w, "height": h,
            "representation": "pinholeRepresentation",
            "pinhole": {"focalLength": f, "pixelWidth": 1.0,
                        "principalPointX": w / 2, "principalPointY": h / 2},
            "pose": {"quaternion_wxyz": R_to_quat(R), "translation_xyz": [0, 0, 0]},
        })
    rot_err = None
    if args.gauge:
        gt = {e["file"]: e for e in json.loads(Path(args.gauge).read_text(encoding="utf-8"))
              if "file" in e}
        # wahre Pose in dieselbe Kamerakonvention bringen (pano_to_views: sx=sy=-1, -z)
        Rg = {f: quat_to_R(e["pose"]["quaternion_wxyz"]) @ np.diag([1.0, -1.0, -1.0])
              for f, e in gt.items()}
        Re = {e["file"]: quat_to_R(e["pose"]["quaternion_wxyz"]) for e in poses}
        S = sum(Rg[f] @ Re[f].T for f in Re)
        U, _, Vt = np.linalg.svd(S)
        A = U @ np.diag([1, 1, np.linalg.det(U @ Vt)]) @ Vt
        errs = []
        for e in poses:
            R = A @ Re[e["file"]]
            e["pose"]["quaternion_wxyz"] = R_to_quat(R)
            c = (np.trace(R.T @ Rg[e["file"]]) - 1) / 2
            errs.append(math.degrees(math.acos(max(-1.0, min(1.0, c)))))
        rot_err = round(float(np.mean(errs)), 3)
    (tmp / "poses.json").write_text(json.dumps(poses, indent=1), encoding="utf-8")
    t1 = time.time()
    p = subprocess.run([sys.executable, str(HERE / "reproject_pano.py"),
                        str(tmp / "poses.json"), str(args.imgdir), str(out),
                        "--w", str(args.width), "--sx", "-1", "--sy", "1", "--fwd", "+z"],
                       capture_output=True, text=True)
    if p.returncode != 0:
        sys.exit("Rendern fehlgeschlagen: " + (p.stderr or p.stdout)[-400:])
    info = {"verfahren": "opencv", "bilder": len(files), "registriert": len(used),
            "registrierung_s": round(dt_reg, 1),
            "rotfehler_mittel_grad": rot_err, "render_s": round(time.time() - t1, 1)}
    Path(str(out) + ".json").write_text(json.dumps(info), encoding="utf-8")
    print(json.dumps(info))


if __name__ == "__main__":
    main()

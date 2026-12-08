#!/usr/bin/env python3
"""stitch_hugin.py -- Bildsatz -> Equirect-Panorama ueber die Hugin-Kommandozeile.

Der Stitching-Zweig der Pipeline (Paper-Konzept 3.1/4): Aufnahmen OHNE bekannte
Pose werden ueber Kontrollpunkte registriert. Bewusst wird hier NICHTS aus der
bekannten Geometrie verraten -- ausser dem Bildfeld und dem Objektivtyp, die ein
Anwender auch aus dem Datenblatt seines Objektivs kennt. Alles andere (Yaw, Pitch,
Roll, Verzeichnung) schaetzt Hugin selbst. Nur so misst der Vergleich gegen den
posen-basierten Zweig etwas Sinnvolles.

Ablauf (Hugin 2024, alle Schritte ohne GUI):
  pto_gen        Projekt anlegen, Objektivtyp + FOV setzen
  cpfind         Kontrollpunkte suchen (--multirow fuer Ringaufnahmen)
  cpclean        Ausreisser unter den Kontrollpunkten entfernen
  autooptimiser  Position, Objektiv und Photometrie ausgleichen
  pano_modify    Ausgabeprojektion equirektangular, Leinwand + FOV festlegen
  nona/enblend   Remappen und ueberblenden

  python scripts/stitch_hugin.py <bilderverzeichnis> <out.jpg> \\
      --fov 180 --lens 2 --width 2048
"""
import argparse
import json
import math
import os
import shutil
import subprocess
import time
from pathlib import Path

HUGIN_DEFAULT = r"C:\Program Files\Hugin\bin"
# Hugin-Objektivtypen: 0 rectilinear, 1 zylindrisch, 2 Kreis-Fisheye,
# 3 Vollformat-Fisheye, 4 equirektangular
LENS_NAMES = {0: "rectilinear", 1: "zylindrisch", 2: "Kreis-Fisheye",
              3: "Vollformat-Fisheye", 4: "equirektangular"}


def tool(bindir, name):
    exe = Path(bindir) / (name + (".exe" if os.name == "nt" else ""))
    if not exe.is_file():
        raise SystemExit(f"Hugin-Werkzeug fehlt: {exe}")
    return str(exe)


def run(cmd, cwd, log):
    t0 = time.time()
    p = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True,
                       encoding="utf-8", errors="replace")
    dt = time.time() - t0
    log.append({"schritt": Path(cmd[0]).stem, "sekunden": round(dt, 1),
                "code": p.returncode})
    print(f"  {Path(cmd[0]).stem:14} {dt:6.1f}s  (exit {p.returncode})", flush=True)
    if p.returncode != 0:
        tail = (p.stderr or p.stdout or "").strip().splitlines()[-6:]
        raise SystemExit(f"{Path(cmd[0]).stem} fehlgeschlagen:\n  "
                         + "\n  ".join(tail))
    return p


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("imgdir")
    ap.add_argument("out")
    ap.add_argument("--fov", type=float, default=180.0, help="Bildfeld der Aufnahmen")
    ap.add_argument("--lens", type=int, default=2, choices=sorted(LENS_NAMES),
                    help="Hugin-Objektivtyp der EINGANGSbilder")
    ap.add_argument("--width", type=int, default=2048, help="Panoramabreite")
    ap.add_argument("--hugin-bin", default=os.environ.get("HUGIN_BIN", HUGIN_DEFAULT))
    ap.add_argument("--keep", action="store_true", help="Arbeitsdateien behalten")
    ap.add_argument("--gauge", help="NUR fuer die Auswertung: poses.json mit den wahren "
                    "Posen (pano_to_views.py); legt die Gesamtdrehung fest (gauge.py) "
                    "und berichtet den Winkelfehler je Kamera")
    args = ap.parse_args()

    src = Path(args.imgdir).resolve()
    imgs = sorted(p.name for p in src.glob("*.jpg"))
    if len(imgs) < 2:
        raise SystemExit(f"Mindestens zwei Bilder noetig, gefunden: {len(imgs)}")
    work = src / "_hugin"
    if work.exists():
        shutil.rmtree(work)
    work.mkdir()
    for n in imgs:
        shutil.copy2(src / n, work / n)

    T = lambda n: tool(args.hugin_bin, n)      # noqa: E731
    log, t0 = [], time.time()
    print(f"Stitching {len(imgs)} Bilder ({LENS_NAMES[args.lens]}, FOV {args.fov:g}°)")

    run([T("pto_gen"), "-o", "p.pto", "-p", str(args.lens), "-f", str(args.fov)]
        + imgs, work, log)
    run([T("cpfind"), "--multirow", "-o", "p.pto", "p.pto"], work, log)
    run([T("cpclean"), "-o", "p.pto", "p.pto"], work, log)
    run([T("autooptimiser"), "-a", "-m", "-l", "-s", "-o", "p.pto", "p.pto"], work, log)
    run([T("pano_modify"), "-p", "2", "--fov=360x180",
         f"--canvas={args.width}x{args.width // 2}", "-o", "p.pto", "p.pto"], work, log)
    run([T("nona"), "-m", "TIFF_m", "-o", "rem", "p.pto"], work, log)

    tiles = sorted(str(p.name) for p in work.glob("rem*.tif"))
    if not tiles:
        raise SystemExit("nona hat keine Kacheln geschrieben")
    # enblend bricht bei sehr grosser Ueberlappung (180°-Fisheyes) mit
    # "excessive image overlap detected" ab -- ein Schutz der Nahtsuche, KEIN
    # Registrierungsfehler. Dann mit Hugins eigenem Blender verdandi mischen.
    blender = "enblend"
    try:
        run([T("enblend"), "-o", "pano.tif"] + tiles, work, log)
    except SystemExit as e:
        if "excessive image overlap" not in str(e):
            raise
        blender = "verdandi"
        run([T("verdandi"), "-o", "pano.tif"] + tiles, work, log)

    from PIL import Image
    import numpy as np
    Image.MAX_IMAGE_PIXELS = None
    im = Image.open(work / "pano.tif").convert("RGB")
    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    pto = (work / "p.pto").read_text(errors="replace").splitlines()
    rot_err = n_fehl = None
    import re
    ypr = []
    for r in pto:
        if r.startswith("i "):
            v = dict(re.findall(r"\s([yprv])(-?[0-9.eE+-]+)(?=\s|$)", r))
            ypr.append({k: float(v[k]) for k in v})
    if args.gauge:
        import sys
        sys.path.insert(0, str(Path(__file__).resolve().parent))
        import gauge
        from pano_to_views import look_at, R_to_quat
        gt = {e["file"]: e for e in json.loads(Path(args.gauge).read_text(encoding="utf-8"))
              if "file" in e}
        Rt = [look_at(gt[n]["yaw_deg"], gt[n]["pitch_deg"]) for n in imgs]
        Re = [gauge.hugin_R(a.get("y", 0), a.get("p", 0), a.get("r", 0)) for a in ypr]
        A, errs = gauge.fit(Rt, Re)
        rot_err = round(float(np.median(errs)), 3)
        n_fehl = sum(e > 5.0 for e in errs)
        if args.lens == 0:
            # Pinhole: mit Hugins geschaetzten Posen durch DENSELBEN Renderer wie
            # der posen-basierte Zweig und OpenCV -- gleiche Abtastung, gleiche
            # Ueberblendung; verglichen wird nur die Registrierung.
            v0 = ypr[0].get("v", args.fov)
            poses = []
            for n, a, R in zip(imgs, ypr, Re):
                w, h = Image.open(src / n).size
                fov = a.get("v") or v0
                f = (w / 2) / math.tan(math.radians(fov) / 2)
                poses.append({"file": n, "width": w, "height": h,
                              "representation": "pinholeRepresentation",
                              "pinhole": {"focalLength": f, "pixelWidth": 1.0,
                                          "principalPointX": w / 2, "principalPointY": h / 2},
                              "pose": {"quaternion_wxyz": R_to_quat(A @ R),
                                       "translation_xyz": [0, 0, 0]}})
            (work / "poses_est.json").write_text(json.dumps(poses), encoding="utf-8")
            p = subprocess.run([sys.executable, str(Path(__file__).resolve().parent /
                                "reproject_pano.py"), str(work / "poses_est.json"), str(src),
                                str(out), "--w", str(args.width), "--sx", "-1", "--sy", "-1"],
                               capture_output=True, text=True)
            if p.returncode != 0:
                raise SystemExit("Rendern fehlgeschlagen: " + (p.stderr or p.stdout)[-300:])
            im = Image.open(out).convert("RGB")
        else:
            im = Image.fromarray(gauge.rotate_equirect(np.asarray(im), A))
    im.save(out, quality=92)

    # Wie viele Kontrollpunkte hat Hugin gefunden? Das ist die Kennzahl dafuer,
    # wie gut sich die Aufnahmen ueberhaupt registrieren liessen.
    n_cp = sum(1 for r in pto if r.startswith("c "))
    total = time.time() - t0
    meta = {"bilder": len(imgs), "objektiv": LENS_NAMES[args.lens], "fov_deg": args.fov,
            "kontrollpunkte": n_cp, "sekunden_gesamt": round(total, 1),
            "blender": blender,
            "rotfehler_median_grad": rot_err,
            "fehlregistriert": n_fehl,
            "schritte": log, "ausgabe": [im.width, im.height]}
    Path(str(out) + ".json").write_text(json.dumps(meta, ensure_ascii=False, indent=2),
                                        encoding="utf-8")
    print(f"-> {out}  {im.width}x{im.height}  {n_cp} Kontrollpunkte, "
          f"{total:.0f}s gesamt")
    if not args.keep:
        shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    main()

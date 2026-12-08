"""gauge.py -- Gesamtdrehung (Eichfreiheit) einer Posen-Schaetzung festlegen.

Nur fuer die AUSWERTUNG: Ein Stitcher kennt die absolute Orientierung nicht; sein
Panorama ist gegenueber der Referenz um eine beliebige Drehung versetzt. Damit
alle Verfahren gleich behandelt werden, wird diese Drehung fuer jedes Verfahren
gleich bestimmt -- als Mittel ueber die Kameras (Projektion von
sum R_wahr R_geschaetzt^T auf SO(3)) -- und das Panorama damit zurueckgedreht.
Die Registrierung selbst sieht die wahren Posen nie. Berichtet wird zusaetzlich
der mittlere Winkelfehler je Kamera nach dieser Ausrichtung.

Winkel wie in Hugin bzw. pano_to_views.py: Yaw nach rechts positiv, Pitch nach
oben positiv, Roll um die Blickachse; Equirect-Spalte <-> Yaw, Zeile <-> Pitch.
"""
import math

import numpy as np

ROLL_SIGN = 1.0   # an einem Testsatz gegen die wahren Posen bestimmt


def hugin_R(yaw, pitch, roll=0.0):
    """Kameradrehung im Format von pano_to_views.py (Spalten right, up, -fwd)
    aus Hugins Yaw/Pitch/Roll [Grad]. Explizit zusammengesetzt statt look_at():
    look_at() verliert an den Polen den Yaw (Ersatz-Referenzachse), Hugin
    beschreibt Zenit-/Nadirbilder aber gerade ueber Yaw + Roll."""
    from pano_to_views import look_at
    y, p, r = (math.radians(v) for v in (yaw, pitch, ROLL_SIGN * roll))
    cy, sy, cp, sp, cr, sr = (math.cos(y), math.sin(y), math.cos(-p), math.sin(-p),
                              math.cos(r), math.sin(r))
    Rz = np.array([[cy, -sy, 0], [sy, cy, 0], [0, 0, 1]])
    Ry = np.array([[cp, 0, sp], [0, 1, 0], [-sp, 0, cp]])
    Rc = np.array([[cr, -sr, 0], [sr, cr, 0], [0, 0, 1]])
    return Rz @ Ry @ look_at(0.0, 0.0) @ Rc


def _angle(A, B):
    c = (np.trace(A.T @ B) - 1) / 2
    return math.degrees(math.acos(max(-1.0, min(1.0, c))))


def fit(R_true, R_est, thresh=5.0):
    """Drehung A mit A @ R_est ~ R_true + Winkelfehler je Kamera [Grad].

    Robust: Kameras, die nach der Ausrichtung mehr als `thresh` Grad danebenliegen
    (Fehlregistrierung, z. B. ein merkmalsarmes Himmelsbild, das Hugin an der
    Startposition liegen laesst), werden aus der Mittelung genommen und neu
    gemittelt. Ihre Fehler bleiben im Bericht.
    """
    idx = list(range(len(R_est)))
    while True:
        S = sum(R_true[i] @ R_est[i].T for i in idx)
        U, _, Vt = np.linalg.svd(S)
        A = U @ np.diag([1, 1, np.linalg.det(U @ Vt)]) @ Vt
        errs = [_angle(A @ e, t) for t, e in zip(R_true, R_est)]
        worst = max(idx, key=lambda i: errs[i])
        if errs[worst] <= thresh or len(idx) <= 2:
            return A, errs
        idx.remove(worst)      # schlechteste Kamera raus, neu mitteln


def rotate_equirect(img, A):
    """Equirect-Bild so umrechnen, dass Richtung e der Schaetzung bei A e liegt."""
    import cv2
    H, W = img.shape[:2]
    yaw = ((np.arange(W) + 0.5) / W - 0.5) * 2 * np.pi
    pit = (0.5 - (np.arange(H) + 0.5) / H) * np.pi
    Y, P = np.meshgrid(yaw, pit)
    d = np.stack([np.cos(P) * np.cos(Y), np.cos(P) * np.sin(Y), np.sin(P)], -1)
    e = d @ A            # = (A^T d) fuer jeden Strahl
    ys = np.arctan2(e[..., 1], e[..., 0])
    ps = np.arcsin(np.clip(e[..., 2], -1, 1))
    mx = ((ys / (2 * np.pi) + 0.5) * W - 0.5).astype(np.float32)
    my = ((0.5 - ps / np.pi) * H - 0.5).astype(np.float32)
    return cv2.remap(img, mx, my, cv2.INTER_LINEAR, borderMode=cv2.BORDER_WRAP)

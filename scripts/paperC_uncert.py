#!/usr/bin/env python3
"""paperC_uncert.py -- Unsicherheit des BHD je Stamm aus der Lage seiner Punkte (Paper C).

Idee: Die Cramer-Rao-Schranke des Radius haengt von der Winkelverteilung der Punkte um
das Zentrum und von der Streuung der Residuen ab. Fuer echte Staemme sind die Residuen
nicht unabhaengig (Unrundheit, Rinde, Ausreisser erzeugen zusammenhaengende Abweichungen),
deshalb wird die Schranke nicht aus den Einzelpunkten, sondern aus Winkelklassen gebildet:

  1. geometrischer Kreisfit (Startwert Kasa) -> Zentrum (a, b), Radius r
  2. Punkte in 5-Grad-Klassen um (a, b); je belegter Klasse k: Mittelwinkel phi_k,
     mittleres Residuum rbar_k
  3. s^2 = mittleres rbar_k^2 (Formabweichung) + sigma^2 / mittlere Klassenbelegung
  4. J = s^-2 * sum_k g_k^T g_k,  g_k = (-cos phi_k, -sin phi_k, -1)
  5. u_DBH = 2 * sqrt((J^-1)_33)

u steigt, wenn der Bogen kurz ist (Zentrum und Radius kaum trennbar) und wenn die Punkte
systematisch vom Kreis abweichen; es faellt nicht kuenstlich mit der Punktzahl, weil je
Winkelklasse nur ein Wert eingeht. Ein Kalibrierfaktor wird im Monte Carlo bestimmt
(--calibrate) und auf HELIOS++ und echten Daten unabhaengig geprueft.
"""
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import dbh_methods as dm                                   # noqa: E402

BIN_DEG = 5.0
K_CAL = 1.0          # Faktor auf den Schranken-Term (Monte Carlo, ideal: Verhaeltnis 0,77 -> 1 = vorsichtig)
EPS0 = 0.094         # Formterm: relativer BHD-Fehler kurzer Boegen bei Achsverhaeltnis U(0.85, 1) (Monte Carlo)
# Empirisch an SegmentedForests (saubere Stammpunkte) kalibriert, an LAUT unabhaengig geprueft
# (paperC_uncert_eval.py): echte Querschnitte weichen staerker vom Kreis ab als im Monte Carlo.
K_REAL, EPS0_REAL = 4.0, 0.25


def span_deg(phi):
    """Vom Punktsatz ueberdeckter Bogen = 360 - groesste Winkelluecke (Grad)."""
    a = np.sort(np.degrees(phi) % 360)
    if len(a) < 2:
        return 0.0
    gaps = np.diff(np.r_[a, a[0] + 360])
    return float(360 - gaps.max())


def eps_shape(theta):
    """Relativer Formfehler in Abhaengigkeit vom Bogen (Monte Carlo, unrunde Staemme):
    EPS0 bis 90 Grad, darueber (1 - (theta - 90)/240)^1.5, ab 330 Grad null."""
    if theta <= 90:
        return EPS0
    return EPS0 * max(0.0, 1 - (theta - 90) / 240) ** 1.5


def geo_fit(px, py):
    """Geometrischer Kreisfit wie dm.m_geofit, aber mit Zentrum; None bei Fehlschlag."""
    from scipy.optimize import least_squares
    st = dm.fit_circle(px, py)
    if st is None:
        return None
    cx0, cy0, r0 = st[0], st[1], min(max(st[2], dm.R_MIN), dm.R_MAX)
    lo, hi = [cx0 - .3, cy0 - .3, dm.R_MIN], [cx0 + .3, cy0 + .3, dm.R_MAX]
    try:
        res = least_squares(lambda q: np.hypot(px - q[0], py - q[1]) - q[2], [cx0, cy0, r0],
                            bounds=(lo, hi), max_nfev=300)
    except Exception:
        return None
    a, b, r = res.x
    if min(abs(r - dm.R_MIN), abs(r - dm.R_MAX)) < 1e-4:
        return None
    return float(a), float(b), float(r)


def u_dbh(sl, k=None, centre=None, shape=True, parts=False):
    """Unsicherheit (cm) des BHD fuer die Punkte sl (x, y[, z]); None, wenn nicht bestimmbar.
    centre = (a, b, r) eines bereits vorhandenen Fits, sonst geometrischer Fit.
    shape = Formterm (Unrundheit, aus dem ueberdeckten Bogen) hinzufuegen."""
    if len(sl) < 12:
        return None
    px, py = sl[:, 0], sl[:, 1]
    f = centre or geo_fit(px, py)
    if f is None:
        return None
    a, b, r = f
    phi = np.arctan2(py - b, px - a)
    res = np.hypot(px - a, py - b) - r
    kb = np.floor((np.degrees(phi) + 180) / BIN_DEG).astype(int)
    occ = np.unique(kb)
    if len(occ) < 3:
        return None
    ph = np.array([np.arctan2(np.sin(phi[kb == j]).mean(), np.cos(phi[kb == j]).mean()) for j in occ])
    rb = np.array([res[kb == j].mean() for j in occ])
    nb = np.array([(kb == j).sum() for j in occ])
    sig2 = float(np.mean([res[kb == j].var() for j in occ if (kb == j).sum() > 1] or [0.0]))
    s2 = float(np.mean(rb ** 2)) + sig2 / nb.mean()
    s2 = max(s2, 1e-8)
    G = np.stack([-np.cos(ph), -np.sin(ph), -np.ones_like(ph)], 1)
    J = G.T @ G / s2
    try:
        v = np.linalg.inv(J)[2, 2]
    except np.linalg.LinAlgError:
        return None
    if not np.isfinite(v) or v <= 0:
        return None
    u = 200 * math.sqrt(v) * (K_CAL if k is None else k)
    if parts:
        return u, span_deg(phi), 200 * r
    if shape:
        u = math.hypot(u, 200 * r * eps_shape(span_deg(phi)))
    return u


def combine(u_c, span, dbh, k=None, eps0=None):
    """Gesamtunsicherheit aus Schranken-Term u_c, ueberdecktem Bogen und BHD (fuer Kalibrierung)."""
    k = K_CAL if k is None else k
    e = (EPS0 if eps0 is None else eps0) / EPS0 * eps_shape(span)
    return math.hypot(k * u_c, dbh * e)


def ransac_inliers(sl, tol=0.012, iters=400, seed=0, min_arc=90.0):
    """Inlier-Maske wie dm.m_ransac (gleiche Ziehungen, gleiche Bedingungen); None ohne Konsens."""
    n = len(sl)
    if n < 12:
        return None
    rng = np.random.default_rng(seed)
    px, py = sl[:, 0], sl[:, 1]
    best = (0, None)
    for _ in range(iters):
        i, j, k = rng.choice(n, 3, replace=False)
        ax, ay, bx, by, cx_, cy_ = px[i], py[i], px[j], py[j], px[k], py[k]
        d = 2 * (ax * (by - cy_) + bx * (cy_ - ay) + cx_ * (ay - by))
        if abs(d) < 1e-9:
            continue
        ux = ((ax**2 + ay**2) * (by - cy_) + (bx**2 + by**2) * (cy_ - ay) + (cx_**2 + cy_**2) * (ay - by)) / d
        uy = ((ax**2 + ay**2) * (cx_ - bx) + (bx**2 + by**2) * (ax - cx_) + (cx_**2 + cy_**2) * (bx - ax)) / d
        r = math.hypot(ax - ux, ay - uy)
        if not (dm.R_MIN <= r <= dm.R_MAX):
            continue
        inl = np.abs(np.hypot(px - ux, py - uy) - r) <= tol
        cnt = int(inl.sum())
        if cnt > best[0] and dm.arc_deg(px[inl], py[inl], ux, uy) >= min_arc:
            best = (cnt, inl)
    if best[1] is None or best[0] < 10:
        return None
    return best[1]


def estimate_with_u(sl, robust=False):
    """(BHD_cm, u_cm, Bogen_deg, u_Schranke_cm) fuer den geometrischen Fit; robust=True: auf den RANSAC-Inliern."""
    if robust:
        m = ransac_inliers(sl)
        if m is None:
            return None, None, None, None
        sl = sl[m]
    f = geo_fit(sl[:, 0], sl[:, 1])
    if f is None:
        return None, None, None, None
    p = u_dbh(sl, centre=f, k=1.0, parts=True)
    if p is None:
        return 200 * f[2], None, None, None
    u_c, span, dbh = p
    return dbh, combine(u_c, span, dbh), span, u_c

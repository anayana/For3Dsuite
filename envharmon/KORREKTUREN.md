# Welche Korrekturen envharmon anwendet

Grundsätze:
- **Rohwerte werden nie überschrieben.** Jede Reihe trägt Rohwert, korrigierten Wert, Flag und Unsicherheit.
- **Flags je Wert:** 0 in Ordnung · 1 verdächtig · 2 fehlerhaft (entfernt) · 3 korrigiert · 4 gefüllt (Interpolation) · 5 gefüllt (Modell/Nachbar) · 9 fehlt.
- **Automatisch korrigiert wird nur, was eindeutig ist.** Zweifelsfälle werden markiert (Flag 1) und kommen in den Prüfbericht.
- **Jeder Schritt steht im Protokoll** (Methode in Klartext, Einstellungen, Anzahl betroffener Werte, wer, wann, Softwareversion) und in den Metadaten (ISO 19115 Herkunft, W3C PROV).
- **Fachliche Entscheidungen** zu markierten Werten (bestätigen, verwerfen, ersetzen) nur mit Name und Begründung; sie stehen im Protokoll wie automatische Schritte.

Stand: ✔ im Paket · ◐ teilweise · ○ geplant oder mit vorhandenem freiem Werkzeug

## A Einlesen und Format

| Fehler | Korrektur | Stand |
|---|---|---|
| gemischte Datumsformate, Excel-Seriennummern | Erkennung mehrerer Formate, Umrechnung nach UTC | ✔ |
| Sommer-/Winterzeit, doppelte Stunde im Oktober | Zeitzone je Datensatz; doppelte Stunde wird aufgelöst | ✔ |
| Uhr des Loggers läuft falsch | lineare Korrektur zwischen Abgleichzeitpunkten | ✔ |
| Dezimalkomma, Tausenderpunkt, Einheiten im Feld, „k.A.“, -999 | Zahlen einheitlich lesen, Fehlwertcodes → fehlend | ✔ |
| unterschiedliche Einheiten (mm/cm, °F, km/h, hPa) | Umrechnung über Spaltennamen-Alias mit Einheit | ✔ |
| Kommafehler (Faktor 10/100/1000) | Sprung im gleitenden Median erkennen, markieren | ✔ |
| unterschiedliche Spaltennamen, Umlaute | Vereinheitlichung über Schema mit Aliasen | ✔ |
| Baumarten- und andere Codes uneinheitlich | Codeliste (z. B. „Bu“, „RBu“ → *Fagus sylvatica*) | ✔ |
| doppelte Zeilen/Zeitstempel, Lücken im Zeitraster | regelmäßiges Raster, Doppelte gemittelt, Lücken = fehlend | ✔ |

## B Plausibilität (markieren oder entfernen)

| Prüfung | Methode | Stand |
|---|---|---|
| Grenzwerte | fester Bereich je Größe (z. B. −35…42 °C) | ✔ |
| Ausreißer | Hampel-Filter, Streuung aus zweiten Differenzen | ✔ |
| | mit Nachbarstation: nur, wenn der Nachbar nicht denselben Ausschlag zeigt (echte Fronten und Schauer bleiben) | ✔ |
| Sprünge | größte plausible Änderung je Zeitschritt | ✔ |
| hängender Sensor | gleicher Wert über n Schritte (Ausnahme z. B. 0 mm Regen) | ✔ |
| Klimatologie | extreme Quantile je Kalendermonat | ✔ |
| räumliche Nachbarn | robuste Regression auf Nachbarstation, Residuen prüfen | ✔ |
| innere Logik | Regeln, z. B. rel. Feuchte ≤ 100, Tmin ≤ Tmax, h/d-Verhältnis | ✔ |

## C Sensoralterung und Drift

| Fehler | Korrektur | Stand |
|---|---|---|
| Drift, belegt durch Kalibrierung/Wartung | Versatz zwischen Prüfterminen linear oder per Spline | ✔ |
| Drift ohne Kalibrierprotokoll | Differenz zur Nachbarstation glätten (LOESS) | ✔ |
| Empfindlichkeitsverlust (Strahlung, PAR) | Faktor statt Versatz gegen Referenz | ○ |

## D Brüche (Inhomogenitäten)

| Fehler | Korrektur | Stand |
|---|---|---|
| Sensorwechsel, Umsetzen, neue Hütte | Erkennung mit SNHT und Pettitt (binäre Segmentierung) gegen Referenz | ✔ |
| | Anpassung an das jüngste Segment: Mittelwert oder Quantile | ✔ |
| | Stationsgeschichte (Metadaten) hat Vorrang vor Statistik | ◐ (Bruchdaten können vorgegeben werden) |
| Brüche in einem ganzen Messnetz | `homogenize_network()`: Referenz aus den 5 am besten korrelierten Nachbarn, SNHT auf Jahresmittel und Sommer-minus-Winter zugleich, Bruchmonat verfeinert, bis zu 3 Runden | ✔ |
| | Anpassung mit gemeinsamem ANOVA-Modell des Netzes (Caussinus & Mestre 2004, Korrekturkern von HOMER), je Kalendermonat, harmonisch geglättet | ✔ |
| | einzelne Ausreißer gegen die Referenz ersetzt | ✔ |
| | climatol (Guijarro, GPL) als zweites Verfahren: `method = "climatol"` | ✔ |
| | HOMER selbst | ✗ (Programm nicht beziehbar, Lizenz nicht prüfbar, interaktiv) |
| Prüfung der Verfahren | Benchmark MULTITEST (Format COST HOME) mit bekannten, eingebauten Brüchen: `run_benchmark()`, `inst/scripts/benchmark.R` | ✔ |
| | echte DWD-Daten um den Hainich: eingebaute Fehler und Lücken in Stundenwerten, Brüche gegen Stationsgeschichte: `inst/scripts/echtdaten_dwd.R` | ✔ |

## E Lücken füllen

| Lückenlänge | Methode | Stand |
|---|---|---|
| bis 3 Schritte | linear oder Spline; Unsicherheit aus Probelücken gleicher Länge im Umfeld | ✔ |
| bis 24 h | mittlerer Tagesgang des Umfelds | ✔ |
| bis 30 Tage | Regression auf Nachbarstation im gleitenden Fenster (erfasst auch nichtlineare, jahreszeitliche Beziehungen), mit Unsicherheit | ✔ |
| länger | bleibt leer | ✔ |
| Extrapolation über Reihenende | nur auf Wunsch, immer als Modellwert markiert | ✔ |
| Eddy-Kovarianz-Flüsse | u*-Filter, MDS-Füllung mit REddyProc | ○ |

## F Variablenspezifisch

| Größe | Korrektur | Stand |
|---|---|---|
| Niederschlag | Windfehler und Benetzungsverlust (Richter-Verfahren) | ○ |
| Lufttemperatur | Strahlungsfehler ungelüfteter Hütten | ○ |
| Bodenfeuchte | standortspezifische Kalibrierung, Temperaturkorrektur | ○ |
| Dendrometer | Temperaturgang, Sprünge nach Wartung | ○ |
| Saftfluss | Nullliniendrift (nächtliche Basislinie) | ○ |

## G Raumdaten

| Fehler | Korrektur | Stand |
|---|---|---|
| unbekanntes Koordinatensystem | Erkennung WGS84, Gauß-Krüger 4 (DHDN), UTM 32 | ✔ |
| Rechts-/Hochwert vertauscht, Grad-Minuten-Sekunden | Erkennung und Umrechnung | ✔ |
| alle Daten in ETRS89/UTM 32 | Transformation mit sf/PROJ (DHDN mit BETA2007-Gitter, wenn installiert) | ✔ |
| defekte Geometrien, Feldnamen | reparieren, vereinheitlichen | ✔ |
| Raster auf verschiedenen Gittern | auf Referenzgitter umrechnen | ✔ |
| Höhen DHHN92 → DHHN2016, Laserscan-Kampagnen | Höhenbezug angleichen | ○ |

## H Fernerkundung

| Fehler | Korrektur | Stand |
|---|---|---|
| Landsat 5/7/8/9 und Sentinel-2 nicht vergleichbar | Kreuzkalibrierung (RMA-Regression) | ✔ |
| Wolken, Schatten, Gelände | Masken und Topografiekorrektur mit FORCE | ○ |

## I Inventur und Felddaten

| Fehler | Korrektur | Stand |
|---|---|---|
| BHD in mm statt cm, Höhe unplausibel | Einheit über Alias, Grenzwerte, h/d-Regel | ✔ |
| doppelter Baum in einer Aufnahme | Schlüsselprüfung | ✔ |
| negativer Zuwachs zwischen Aufnahmen | markieren, nicht ändern | ○ |
| Baumnummer über Aufnahmen hinweg | Verknüpfung über Lage und Art | ○ |

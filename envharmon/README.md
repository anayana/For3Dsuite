# envharmon – Langzeit-Umweltdaten prüfen, korrigieren, vereinheitlichen

R-Paket für die Daten des Nationalparks Hainich (Klima, Sensoren, Inventur, Geodaten, Fernerkundung).
Freie Software (GPL ≥ 3), nur freie Abhängigkeiten.

Was es tut:
1. **Altdaten harmonisieren** – alle Datensätze nach einer Konfiguration einlesen, prüfen, korrigieren, Lücken füllen, katalogisieren.
2. **Neue Daten prüfen** – Excel-Vorlagen, Prüf-App im Browser und automatische Prüfung im Eingangsordner (z. B. Nextcloud).
3. **Nachvollziehbar bleiben** – Rohwerte bleiben erhalten; jeder Wert hat ein Flag, jeder Schritt steht im Protokoll, mit Metadaten nach ISO 19115 und W3C PROV.
4. **Schnell verstehbar** – zu jedem Datensatz ein interaktiver Steckbrief mit Statistik und Grafiken, dazu eine Gesamtübersicht.

Welche Korrekturen angewandt werden: [KORREKTUREN.md](KORREKTUREN.md).

## Installation

```r
install.packages(c("yaml", "readxl", "openxlsx", "sf", "terra", "shiny"))
install.packages("envharmon", repos = NULL, type = "source")   # Ordner envharmon
```

## 1 Altdaten harmonisieren (Skript)

Konfiguration anlegen (Vorlage: `inst/config/beispiel.yaml`): je Datensatz Datei und Schema, optional Nachbarstation, Kalibrierprotokoll und fachliche Entscheidungen. Auch Vektor- (`typ: vektor`) und Rasterdaten (`typ: raster`).

```sh
Rscript inst/scripts/harmonisieren.R meine_konfiguration.yaml
```

Ergebnis im Ausgabeordner:

```
daten/        <name>_harmonisiert.csv (Wert, Rohwert, Flag, Unsicherheit), <name>_protokoll.csv
berichte/     Prüfbericht (HTML, CSV)
metadaten/    <name>_iso19139.xml, <name>_prov.json, <name>_versionen.csv
versionen/    frühere Fassungen
steckbriefe/  <name>.html (+ lib/ mit plotly.js und Leaflet)
katalog.csv, katalog_json/, index.html
```

## Änderungs-Metadaten

| Ebene | Inhalt | Datei |
|---|---|---|
| je Wert | Rohwert, korrigierter Wert, Flag 0–9, Unsicherheit | `daten/<name>_harmonisiert.csv` |
| je Schritt | was (Methode, Klartext), wie (Einstellungen), wie viele Werte, wer (automatisch oder Person mit Begründung), wann, Softwareversion | `daten/<name>_protokoll.csv` |
| je Datensatz | Beschreibung, Zeitraum, Gebiet, Lizenz, Herkunft (alle Verarbeitungsschritte und Quelldateien mit Prüfsumme) nach ISO 19115/19139 – passt für INSPIRE und Geoportal | `metadaten/<name>_iso19139.xml` |
| maschinenlesbar | Eingaben, Ausgaben, Verarbeitung, beteiligte Personen und Software nach W3C PROV | `metadaten/<name>_prov.json` |
| je Version | neue Version nur bei geänderten Daten, mit Liste der Änderungen; alte Fassung bleibt | `metadaten/<name>_versionen.csv`, `versionen/` |

**Fachliche Entscheidungen** (z. B. „Ausreißer am 02.11.2020 ist echt“) stehen in einer Tabelle mit den Spalten `variable, von, bis, aktion (bestaetigen | verwerfen | ersetzen), wert, person, begruendung`. Ohne Name und Begründung wird nichts übernommen.

## Steckbrief je Datensatz

Eine HTML-Seite, läuft ohne Server (Nextcloud, Laufwerk, Geoportal-Link). Enthält Kopf mit Qualitätsampel, Variablen mit Statistik, „Was wurde geändert“, Stationsgeschichte, Versionen, Karte und interaktive Grafiken:

| Datenart | Grafiken |
|---|---|
| Zeitreihen | Verlauf mit Zoom (Rohdaten/korrigiert), Datenverfügbarkeit je Jahr und Monat, Jahresgang, Jahreswerte mit Trend, Herkunft der Werte je Jahr |
| Inventur, Felddaten | Verteilungen, Klassen (z. B. Baumarten), Streudiagramm und Gruppenvergleich laut Schema, Karte der Punkte |
| Vektordaten | Karte, Geometrieprüfung, Attributstatistik |
| Rasterdaten | Kennwerte, Histogramm, Vorschau, Ausdehnung auf der Karte |

![Steckbrief Zeitreihe](abbildungen/steckbrief_zeitreihe.png)

Die Seite enthält nur zusammengefasste Werte, nie die vollständigen Daten. `index.html` zeigt alle Datensätze mit Suche, Themenfilter, Zeitleiste und Karte. Kartengrund: OpenStreetMap, änderbar mit `kartengrund:` in der Konfiguration (z. B. Dienst des Landes).

## 2 Neue Daten einheitlich erfassen

| Weg | Wofür | Wie |
|---|---|---|
| Excel-Vorlage | Feldaufnahmen | `write_template("baumdaten", "vorlage.xlsx")` – mit Auswahllisten und Grenzwerten |
| Prüf-App | Datei vor dem Abgeben prüfen | `envharmon::run_app()` – Datei hochladen, Bericht und bereinigte CSV herunterladen |
| Eingangsordner | automatische Annahme auf dem Server | `inst/scripts/eingang_pruefen.R` per cron; gültige Dateien → Zentralablage mit Metadaten, Steckbrief und Katalog, fehlerhafte → Ordner „Abgelehnt“ mit Bericht |

Schemas (was eine Datei enthalten muss) liegen als YAML in `inst/schemas/`: `klimastation`, `baumdaten`, `standorte`. Neue Datenarten = neue YAML-Datei, kein Programmieren.

## 3 Funktionen (Auswahl)

| Bereich | Funktionen |
|---|---|
| Einlesen | `read_any`, `parse_time`, `parse_number`, `clean_names`, `convert_units`, `harmonize_codes` |
| Prüfen | `validate_table`, `validate_file`, `write_report`, `qc_range`, `qc_spike`, `qc_step`, `qc_persistence`, `qc_climatology`, `qc_neighbors`, `qc_consistency` |
| Korrigieren | `correct_drift`, `estimate_drift`, `detect_breaks`, `adjust_breaks`, `fill_gaps`, `regularize`, `correct_clock_drift` |
| Raum | `fix_coordinates`, `harmonize_vector`, `harmonize_raster`, `fit_cross_calibration` |
| Ablauf | `harmonize_series`, `harmonize_table`, `harmonize_records`, `process_inbox` |
| Dokumentation | `document_dataset`, `read_decisions`, `apply_decisions`, `compare_versions`, `write_iso_metadata`, `write_provenance`, `write_profile`, `write_overview`, `catalog_entry`, `catalog_add`, `log_entry` |

## Demo: künstliche Station mit bekannten Fehlern

`Rscript inst/scripts/demo.R ausgabe/` – 3 Jahre Stundenwerte mit 25 Ausreißern, einem 85-°C-Wert, hängendem Sensor (31 h), Drift (+1,2 K), Sensorwechsel (1 K Versatz), Lücken (3 h, 18 h, 9 Tage), Dezimalkomma, -999, Winterzeit.

| | Rohdaten | mit Kalibrierprotokoll | nur Nachbarstation |
|---|---|---|---|
| RMSE gesamt (K) | 0,84 | 0,04 | 0,15 |
| mittlerer Fehler in der Driftphase (K) | −0,39 | 0,00 | −0,03 |
| RMSE gefüllte Lücken (K) | – | 0,37 | 0,37 |
| fehlerhafte Rohwerte erkannt und ersetzt | – | 57 von 57 | 57 von 57 |

Die Kalibrierwerte der Demo sind fehlerfrei; in der Praxis liegt ihre Unsicherheit bei etwa 0,1 K.

![Vorher/Nachher](abbildungen/demo_vorher_nachher.png)

## Veröffentlichung

- **Software:** Paket mit Zenodo-DOI archivieren; Artikel in *The R Journal* (kostenlos, frei zugänglich) oder *Environmental Modelling & Software* (Abo-Weg, ohne Gebühr). Im Artikeltext nur die Zenodo-DOI nennen.
- **Daten:** harmonisierter 28-Jahres-Datensatz mit DOI (Zenodo oder REFODAT), beschrieben im selben Artikel.
- **Neu daran:** nicht die Einzelmethoden, sondern die durchgehende, schemagesteuerte Kette vom Eingangsordner bis zum Katalog mit Flags und Protokoll – angewandt auf 28 Jahre Nationalparkdaten. Für den Artikel nötig: Prüfung an echten Daten (z. B. Vergleich mit DWD-Stationen) und Vergleich mit etablierten Homogenisierungsverfahren.

## Tests

`R CMD check` ohne Fehler und Warnungen; Tests in `tests/testthat` (auch unter C-Locale für cron).

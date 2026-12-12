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
| Messnetz | `homogenize_network` (eigenes Verfahren oder climatol), `homogenize_climatol`, `read_home` |
| Benchmark | `run_benchmark`, `benchmark_metrics`, `true_breaks`, `break_scores` |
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

## Homogenisierung im Messnetz und Benchmark

`homogenize_network()` sucht und korrigiert Brüche gemeinsam für alle Stationen eines Netzes, wahlweise mit

- **eigenem Verfahren** (`method = "envharmon"`): Referenz aus den 5 am besten korrelierten Nachbarn; Bruchsuche mit SNHT auf Jahresmittel und Sommer-minus-Winter zugleich; Bruchmonat verfeinert; bis zu 3 Runden. Korrektur mit einem gemeinsamen ANOVA-Modell des ganzen Netzes (Caussinus & Mestre 2004; das ist der Korrekturkern von HOMER), je Kalendermonat und geglättet. Danach werden einzelne Ausreißer gegen die Referenz ersetzt.
- **climatol** (`method = "climatol"`, Guijarro, CRAN, GPL ≥ 3): envharmon schreibt die Eingabedateien, ruft `climatol::homogen()` auf und liest die homogenisierten Reihen und Brüche zurück. Alles landet mit Flags, Protokoll und Ereignissen in den Metadaten.

Eingabe ist eine Matrix mit Monatswerten oder eine Liste von Zeitreihen beliebiger Auflösung. Bei Tages- oder Stundenwerten gilt die Monatskorrektur für jeden Wert des Monats.

**HOMER** ist nicht eingebunden. Das Programm war über keine erreichbare Quelle zu bekommen, seine Lizenz ließ sich nicht prüfen, und es arbeitet interaktiv. Sein Korrekturkern (ANOVA) steckt im eigenen Verfahren.

### Prüfung mit bekannten, eingebauten Brüchen

Die Originaldaten des HOME-Benchmarks (Venema et al. 2012) waren von hier aus nicht abrufbar: Der Server der Uni Bonn und homogenisation.org sind nicht erreichbar. Geprüft wurde deshalb mit dem Nachfolge-Benchmark **MULTITEST TEMP12**: Domonkos, Guijarro, Brunet, Venema, Sigró, Zenodo-Datensatz 4421765, Lizenz CC-BY-4.0. Er nutzt dasselbe Dateiformat wie HOME.

Der Benchmark umfasst 12 Datensätze mit Monatstemperaturen, 6 synthetische und 6 Surrogat-Datensätze. Jeder enthält:

- die wahren Reihen;
- Reihen mit eingebauten Brüchen, jahreszeitlich wechselnden Inhomogenitäten, Ausreißern und Lücken;
- die Ergebnisse von 9 etablierten Verfahren.

Die Netze 1–10 von U1, Y1 und U5 dienten zur Wahl der Einstellungen. Bewertet wurde auf anderen Netzen: Netze 11–30 aller 12 Datensätze, zusammen 240 Netze. Die Maße stammen von Venema et al. (2012): zentrierter RMSE der Monats- und Jahreswerte sowie Trendfehler der Stationen und des Netzmittels. Kleiner ist besser.

| Verfahren | CRMSE Monat (K) | CRMSE Jahr (K) | Trendfehler Station (K/100 a) | Trendfehler Netzmittel (K/100 a) | Brüche gefunden | Fehlalarme |
|---|---|---|---|---|---|---|
| unbearbeitet | 0,65 | 0,55 | 1,42 | 0,54 | – | – |
| ACMANT v4 | 0,29 | 0,20 | 0,43 | 0,35 | – | – |
| Climatol-2 (veröffentlicht) | 0,35 | 0,23 | 0,54 | 0,47 | – | – |
| **climatol 4.5 über envharmon** | 0,37 | 0,24 | 0,51 | 0,41 | 39 % | 15 % |
| **envharmon (eigenes Verfahren)** | 0,37 | 0,28 | 0,55 | 0,50 | 37 % | 38 % |
| PHA | 0,43 | 0,29 | 0,72 | 0,42 | – | – |
| RHtests | 0,43 | 0,28 | 0,60 | 0,56 | – | – |

Die Tabelle zeigt eine Auswahl. Alle 11 Verfahren stehen in `abbildungen/benchmark_verfahren.csv`, die Werte je Datensatz in `benchmark_datensaetze.csv`, die Werte je Netz in `benchmark_netze.csv`. Bruchtreffer zählen bei höchstens 12 Monaten Abstand und nur für eingebaute Brüche ab 0,2 K. Für die veröffentlichten Ergebnisse gibt es keine Bruchlisten.

**Ergebnis:**

- Die climatol-Anbindung arbeitet richtig. Sie liegt nahe an den veröffentlichten Climatol-2-Ergebnissen, beim Trend sogar etwas besser. Sie ist das empfohlene Standardverfahren für die Messnetze.
- Das eigene Verfahren halbiert den Fehler der Rohdaten. Bei Monatswerten ist es so gut wie climatol und besser als PHA, RHtests und MASH. Bei Jahreswerten und beim Netzmittel ist es schwächer und hat mehr Fehlalarme.
- Das eigene Verfahren ist etwa 50-mal schneller (1 s statt 67 s je Netz) und eignet sich zur schnellen Vorprüfung.
- Kein frei verfügbares Verfahren erreicht ACMANT v4.

![Benchmark](abbildungen/benchmark.png)

Selbst nachrechnen: `Base_MULTITEST_TEMP12.zip` von Zenodo laden (Datensatz 4421765) und entpacken. Dann ausführen:

`Rscript inst/scripts/benchmark.R Base_MULTITEST_TEMP12 ergebnis 11:30 4`

Mit 4 Kernen dauert das etwa 75 Minuten, fast ausschließlich für climatol.

Benchmarkdaten: Domonkos P., Guijarro J. A., Brunet M., Venema V., Sigró J. (2020): Benchmark dataset of MULTITEST – TEMP12. Zenodo, CC-BY-4.0.

## Veröffentlichung

- **Software:** Paket mit Zenodo-DOI archivieren; Artikel in *The R Journal* (kostenlos, frei zugänglich) oder *Environmental Modelling & Software* (Abo-Weg, ohne Gebühr). Im Artikeltext nur die Zenodo-DOI nennen.
- **Daten:** harmonisierter 28-Jahres-Datensatz mit DOI (Zenodo oder REFODAT), beschrieben im selben Artikel.
- **Neu daran:** nicht die Einzelmethoden, sondern die durchgehende, schemagesteuerte Kette vom Eingangsordner bis zum Katalog mit Flags und Protokoll – angewandt auf 28 Jahre Nationalparkdaten. Vergleich mit etablierten Homogenisierungsverfahren: erledigt (Benchmark oben). Für den Artikel noch nötig: Prüfung an echten Daten, z. B. Vergleich mit DWD-Stationen.

## Tests

`R CMD check` ohne Fehler und Warnungen; Tests in `tests/testthat` (auch unter C-Locale für cron).

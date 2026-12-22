# Übergabe envharmon – Datenharmonisierung NP Hainich

Stand: 22.12.2026

## Zweck, Kontext und feste Regeln

Das R-Paket **envharmon** harmonisiert 28 Jahre Umweltmessdaten des Nationalparks Hainich: Qualitätsprüfung, Lückenfüllung, Driftkorrektur und Homogenisierung mit vollständiger Herkunftsdokumentation. Es ist gegen einen Benchmark mit bekannten Brüchen und an echten DWD-Daten geprüft. Der nächste große Schritt ist die Anwendung auf die echten NP-Daten.

Nutzer: Geodatenmanagement im NP Hainich. Er diktiert, Namen kommen oft falsch an („Heinrich“, „Hainig“ = Hainich). Arbeitet oft am Handy.

### Feste Regeln aus CLAUDE.md (wörtlich, gelten immer)

- Deutsch, kurz, konkret. Keine langen Optionslisten. Konkrete Klick-Anleitungen (was, wo).
- Nicht nach Erlaubnis fragen – machen. Keine Rückfragen, wenn eine sinnvolle Wahl möglich ist.
- Diktierte Nachrichten genau lesen, nichts umdeuten.
- Links: nur Links schicken, die geprüft funktionieren. Ist ein Link nicht prüfbar, das ausdrücklich sagen. Einen Link, der beim Nutzer nicht funktioniert hat, nie wieder schicken und keine Adressen raten.
- Veröffentlichung nur ohne Kosten (Abo-Weg, keine Open-Access-Gebühr).
- GPU nur über RunPod, nur Community Cloud, ≤ 0,30 $/h (RTX 4090 bis 0,34 $/h). Kein Google (kein Colab, kein Kaggle).
- Pods erst nach dem Sichern der Ergebnisse löschen, dann sofort. Keine Downloads auf RunPod außer Zenodo.
- Nur offene Daten und freie Software (FOSS).
- Petra-, Dr-Johnson- und Stump-Daten nicht öffentlich teilen.
- `platform/dev/export_static.py` nur mit `--html-only`.
- Papers: keine GitHub-Links im Text; Code nur über Zenodo.
- Paper B (Journal of Cultural Heritage): eingereicht 06.11.2026, CULHER-D-26-02461, Details in `Paper_ODT/Heritage_Toolkit_Paper/PLAN.md`.

### Gelernte Vorlieben

- PRs ohne Rückfrage anlegen und mergen.
- Nüchtern: keine Neon-, Flacker- oder „KI-typischen“ Grafiken.
- Bei unklaren Aufgaben erst das Konzept, dann Code (Nutzer: „Hör auf. Zuerst konzeptionell“).
- Daten bleiben in Thüringen. E-Mail-Adresse des Nutzers nie nach außen geben.

## Repository, Branch, PRs, Pfade

Alles liegt gemergt auf `main` im Repo **anayana/For3Dsuite**, Ordner `envharmon/`. Version 0.1.0, Lizenz GPL (≥ 3).

- Arbeits-Branch dieser Sitzung: `ccr-b2d48bc2-t8hhs5`. Eine neue Sitzung bekommt eigene Branch-Vorgaben; nach jedem Merge den Branch neu von `origin/main` starten.
- PRs ohne Rückfrage erstellen und mergen, nur über `gh api` (REST), siehe Technische Hinweise.

| PR | Inhalt |
| --- | --- |
| #48 | Prüfung an echten DWD-Daten, Ausreißertest mit Nachbarabgleich, Unsicherheit der Interpolation, `inject_errors` |
| #47 | Netz-Homogenisierung (eigenes Verfahren und climatol), Benchmark mit bekannten Brüchen |
| #46 | Änderungs-Metadaten (ISO 19115, W3C PROV), interaktive Steckbriefe und Übersichtsseite |
| #45 | Grundpaket: Einlesen, Prüfen, Korrigieren, Harmonisieren |

### Wichtige Pfade in `envharmon/`

| Pfad | Inhalt |
| --- | --- |
| `R/` | Paketcode, eine Datei je Thema (`qc.R`, `gapfill.R`, `network.R`, `benchmark.R`, `dwd.R`, `provenance.R`, `profile.R` …) |
| `inst/scripts/` | Aufrufskripte: `harmonisieren.R`, `eingang_pruefen.R`, `demo.R`, `benchmark.R`, `echtdaten_dwd.R` |
| `inst/schemas/` | Eingangsschemata `klimastation.yaml`, `baumdaten.yaml`, `standorte.yaml` |
| `inst/config/beispiel.yaml` | Beispiel-Konfiguration |
| `inst/app/app.R` | Shiny-Oberfläche (`run_app()`) |
| `inst/lib/` | Plotly und Leaflet lokal, damit Steckbriefe offline laufen |
| `abbildungen/` | Ergebnis-CSVs und PNGs von Benchmark, Demo und DWD-Test |
| `README.md` | Anleitung und Prüfergebnisse |
| `KORREKTUREN.md` | Tabelle aller Korrekturverfahren mit Quelle und Prüfstand |
| `tests/testthat/` | Tests, u. a. `test-network.R` |

## Paketaufbau und Funktionen

Rohwerte werden nie überschrieben: Jeder Wert trägt ein Flag, jede Änderung landet im Verarbeitungsprotokoll mit Verfahren, Parametern, Person und Softwareversion.

Flags: 0 ok · 1 verdächtig · 2 falsch · 3 korrigiert · 4 interpoliert · 5 modelliert · 9 fehlt.

| Schritt | Funktionen |
| --- | --- |
| Einlesen | `read_any`, `parse_time`, `parse_number`, `parse_dms`, `standardize_columns`, `clean_names`, `convert_units`, `read_dwd`, `read_home` |
| Eingang prüfen | `validate_file`, `validate_table`, `read_schema`, `list_schemas`, `write_template`, `process_inbox` |
| Qualitätsprüfung | `qc_range`, `qc_spike` (mit Nachbarabgleich `ref`), `qc_step`, `qc_persistence`, `qc_climatology`, `qc_consistency`, `qc_neighbors`, `detect_scale_errors` |
| Korrektur | `estimate_drift`, `correct_drift`, `correct_clock_drift`, `cross_calibrate`, `fit_cross_calibration`, `fix_coordinates`, `harmonize_codes`, `tree_species_map` |
| Lücken | `fill_gaps` (Interpolation mit empirischer Unsicherheit, Tagesgang, Regression auf Nachbarn), `regularize` |
| Brüche (Einzelreihe) | `snht_test`, `pettitt_test`, `detect_breaks`, `adjust_breaks` |
| Brüche (Netz) | `homogenize_network` (Verfahren „envharmon“ oder „climatol“), `homogenize_climatol` |
| Gesamtablauf | `harmonize_series`, `harmonize_table`, `harmonize_records`, `harmonize_vector`, `harmonize_raster` |
| Expertenentscheid | `read_decisions`, `apply_decisions` |
| Dokumentation | `eh_log`, `log_entry`, `add_log`, `method_text`, `write_provenance` (W3C PROV), `write_iso_metadata` (ISO 19115/19139), `document_dataset`, `write_report`, `compare_versions`, `catalog_add`, `catalog_entry` |
| Steckbriefe | `write_profile` (interaktive Seite je Datensatz), `write_overview` (ganzer Katalog), `run_app` (Shiny) |
| Prüfung | `make_demo_station`, `inject_errors`, `benchmark_metrics`, `true_breaks`, `break_scores`, `run_benchmark`, `dwd_station_events`, `breaks_vs_events` |

### Netz-Homogenisierung `homogenize_network`

- **Eigenes Verfahren „envharmon“:** Referenz = mit r² gewichtetes Mittel der 5 am besten korrelierten Nachbarn (auf ersten Differenzen der Jahresanomalien, min. r = 0,3).
- Bivariater SNHT auf Jahresmittel und Sommer−Winter der Differenz Station−Referenz, binäre Segmentierung, kritische Werte per Simulation (zwischengespeichert, fester Seed).
- Bruchmonat wird an Monatsdifferenzen verfeinert; bis zu 3 Runden.
- Anpassung per gemeinsamer Zwei-Faktor-ANOVA (Caussinus & Mestre 2004) je Kalendermonat, mit einer Harmonischen geglättet. Ausreißer > 5 MAD gegen die Referenz werden ersetzt.
- Voreinstellungen: `alpha = 0.01`, `nref = 5`, `min_years = 3`, `rounds = 3`, `seasonal = TRUE`, `outliers = TRUE`.
- **Verfahren „climatol“:** ruft `climatol::homogen` (4.5.0, GPL ≥ 3) über temporäre .dat/.est-Dateien auf.
- Eingabe: Matrix mit Monatswerten oder Liste von `eh_series`. Ausgabe: `values`, `breaks` (Station, Zeit, Sprung), `changed`, `filled`, `method`, `settings`, `log`.

## Benchmark mit eingebauten Brüchen, climatol, HOMER

climatol ist am genauesten und wird als Standard empfohlen; das eigene Verfahren ist fast gleich gut bei Monatswerten und 55-mal schneller, also gut für eine schnelle Vorprüfung.

**Daten:** Die HOME-Originaldaten (Venema et al. 2012) sind aus der Cloud nicht erreichbar (Bonner FTP, homogenisation.org und web.archive.org gesperrt oder ohne DNS). Verwendet wurde stattdessen [MULTITEST TEMP12 auf Zenodo](https://zenodo.org/records/4421765) (CC BY 4.0; Domonkos, Guijarro, Brunet, Venema, Sigró): gleiches HOME-Format, Datensätze U1–U6 und Y1–Y6, mit sauberen Wahrheitsreihen und den Ergebnissen veröffentlichter Verfahren. Ordnername ist `Cl2`, nicht „CL2“ wie im Readme.

**Aufbau:** Netze 1–10 von U1, Y1 und U5 zum Einstellen, Netze 11–30 aller 12 Datensätze (240 Netze) zur Bewertung. Maße nach Venema 2012: zentrierter RMSE (CRMSE) der Monats-, Jahres- und Netzmittelwerte, Trendfehler in K/100 a. Brüche aus Roh − Wahrheit abgeleitet; Trefferquote (POD) und Fehlalarme (FAR) mit ± 12 Monaten Toleranz.

| Verfahren | CRMSE Monat (K) | CRMSE Jahr (K) | Trendfehler Station | CRMSE Netz (K) | Trendfehler Netz | Brüche |
| --- | --- | --- | --- | --- | --- | --- |
| Rohdaten | 0,652 | 0,553 | 1,422 | 0,210 | 0,540 | – |
| AC4 (veröffentlicht) | 0,290 | 0,196 | 0,428 | 0,124 | 0,354 | – |
| Cl2 (veröffentlicht) | 0,347 | 0,234 | 0,541 | 0,158 | 0,465 | – |
| climatol über envharmon | 0,372 | 0,242 | 0,513 | 0,145 | 0,411 | POD 0,39, FAR 0,15 |
| envharmon | 0,374 | 0,283 | 0,553 | 0,177 | 0,497 | POD 0,37, FAR 0,38 |
| PHA (veröffentlicht) | 0,434 | 0,289 | 0,724 | 0,148 | 0,415 | – |
| RHT (veröffentlicht) | 0,430 | 0,283 | 0,603 | 0,226 | 0,560 | – |

Trendfehler in K/100 a. Rechenzeit je Netz: envharmon 1,2 s, climatol 67 s; voller Lauf etwa 75 min auf 4 Kernen. Ergebnisse: `abbildungen/benchmark_*.csv` und `benchmark.png`.

**Schwäche von envharmon:** viele Fehlalarme (FAR 0,38) und schwächere Jahres- und Netzwerte als climatol.

**HOMER:** nicht eingebunden. Keine Quelle erreichbar, Lizenz nicht prüfbar, interaktives Verfahren. Sein Korrekturkern (gemeinsame ANOVA nach Caussinus & Mestre) ist in envharmon nachgebaut.

## Prüfung an echten DWD-Daten

An echten Stationsdaten aus Thüringen und Umgebung entfernt envharmon eingebaute Fehler fast vollständig. Mit Kalibrierprotokoll sinkt der RMSE von 0,82 auf 0,07 K, nur mit Nachbarstation auf 0,32 K.

Quelle: DWD Climate Data Center (opendata.dwd.de, Lizenz DL-DE/BY-2.0). Skript: `inst/scripts/echtdaten_dwd.R`, Ergebnisse in `abbildungen/echtdaten_*.csv` und `echtdaten_brueche.png`.

### Teil A: Stundenwerte mit eingebauten Fehlern

Untersucht wurden 10 Stationen (05335, 00896, 01297, 02925, 04763, 01270, 05424, 02171, 03231, 01691) von 2021 bis 2023, je 3 Zufallsläufe. `inject_errors` baut pro Lauf diese Fehler ein:

- 25 Spitzen von 8–15 K und ein Wert von 85 °C;
- 31 h hängender Sensor;
- Drift von +1,2 K und ein Versatz von −1 K;
- Lücken von 3 h, 18 h und 9 d.

Als Nachbar dient die am besten korrelierte Station mit mindestens 90 % Überlappung.

| Größe | Roh | mit Kalibrierprotokoll | nur Nachbar |
| --- | --- | --- | --- |
| RMSE (K) | 0,82 | 0,07 | 0,32 |
| Driftfehler (K) | −0,39 | 0,00 | −0,10 |

Weitere Ergebnisse:

- **Fehler gefunden:** 99,6 % der Spitzen entfernt, der 85-°C-Wert in 100 % der Fälle entfernt, der hängende Sensor in 100 % erkannt.
- **Fehlalarme:** 1,0 % der Werte markiert, 0,04 % ersetzt. Vor dem Nachbarabgleich im Spitzentest waren es 1,7 % und 0,10 %.

### Teil A2: Zufällige Lücken

Untersucht wurden 60 Lücken × 3 Läufe × 10 Stationen.

| Lückenlänge | gefüllt | RMSE (K) | Abdeckung 95-%-Band |
| --- | --- | --- | --- |
| 3 h | 100 % | 0,82 | 93 % |
| 18 h | 97 % | 1,20 | 94 % |
| 9 d | 99 % | 1,22 | 92 % |

Ohne Nachbarn füllt das Tagesgang-Verfahren 18-h-Lücken nur mit 2,07 K. Mit Regression auf einen Nachbarn sind es 1,14 K.

### Teil B: Monatswerte 1951–2025 gegen Stationsgeschichte

Von 20 Stationen wurden 19 ausgewertet (mindestens 50 % Abdeckung). Die Stationsgeschichte enthält 82 dokumentierte Ereignisse: Verlegungen, Gerätewechsel und Änderungen der Geberhöhe.

| Verfahren | gefundene Brüche | davon nahe Ereignis | Zufallserwartung | Ereignisse getroffen |
| --- | --- | --- | --- | --- |
| climatol | 36 | 58 % | 12 % | 35 % |
| envharmon | 61 | 26 % | 10 % | 27 % |

- **Trends:** Der mittlere Stationstrend liegt bei 0,33 K je Jahrzehnt (roh), 0,30 (envharmon) und 0,31 (climatol).
- **Streuung der Stationstrends:** 0,076 roh, 0,050 mit envharmon, 0,009 mit climatol.
- **Regionale Erwärmung:** etwa 0,3 K je Jahrzehnt, rund 2,2 K seit 1951.
- **Meiningen:** Der Rohtrend liegt bei 0,60 K je Jahrzehnt. Beide Verfahren finden 1991/92 einen Sprung von etwa 0,4 K, den die Stationsgeschichte nicht erklärt.

### Verbesserungen aus dem Test (in PR #48)

- `qc_spike` gleicht jetzt mit dem Nachbarn ab: Ein Ausreißer zählt nur, wenn der Nachbar ihn nicht zeigt.
- `fill_interp` gibt eine empirische Unsicherheit `u` aus. Sie wird aus Schein-Lücken gleicher Länge innerhalb von ±7 Tagen geschätzt.
- Die Kennzahl für den 85-°C-Wert war zuerst „behoben (< 1 K)“. Das war zu streng, sie heißt jetzt „entfernt“.
- Feste Lückenpositionen ergaben Scheinergebnisse, deshalb gibt es den eigenen Test mit Zufallslücken (A2).
- Sondershausen ist stündlich nur zu 19,5 % vollständig und wurde durch Weimar-Schöndorf ersetzt. Seitdem gilt die Überlappungsregel bei der Nachbarwahl.

## Technische Hinweise für die nächste Sitzung

Der Container ist flüchtig: R und alle heruntergeladenen Daten (MULTITEST, DWD-Zips) müssen in jeder neuen Sitzung neu installiert bzw. geladen werden.

### Einrichten

1. R ≥ 4.1 per apt installieren (Ubuntu-Spiegel sind erlaubt).
2. Pakete von `cloud.r-project.org` in eine eigene Bibliothek im Scratchpad installieren: `yaml`, `MASS`, `jsonlite`, `testthat`, für den Vergleich `climatol` (4.5.0); optional `readxl`, `openxlsx`, `sf`, `terra`, `shiny`, `xml2`.
3. Prüfen: `R CMD build envharmon` und `R CMD check --no-manual`. Der Stand vor PR #47 und #48 war jeweils „Status: OK“.
4. Tests laufen unter den Locales C und C.UTF-8. Der climatol-Test läuft nur mit `NOT_CRAN=true`.

### Skripte in `inst/scripts/`

| Skript | Aufruf |
| --- | --- |
| `harmonisieren.R` | `Rscript harmonisieren.R konfiguration.yaml` |
| `eingang_pruefen.R` | `Rscript eingang_pruefen.R <Eingang> <Zentral> <Abgelehnt> [Schemaordner]` (für Cron alle 15 min) |
| `demo.R` | `Rscript demo.R [Ausgabeordner]` |
| `benchmark.R` | `Rscript benchmark.R <MULTITEST-Ordner> <Ausgabe> [Netze] [Kerne] [Verfahren]`, z. B. `11:30 4 envharmon,climatol` |
| `echtdaten_dwd.R` | `Rscript echtdaten_dwd.R <Datenordner> <Ausgabe> [laden]`; mit `laden` holt es die Zips von opendata.dwd.de |

### Netz und Daten

- Erlaubte Quellen: `zenodo.org` (MULTITEST, Record 4421765), `opendata.dwd.de` (DWD CDC), `cloud.r-project.org`, Ubuntu-Spiegel.
- DWD-Monatsdaten liegen in `produkt_klima_monat` (Spalte MO\_TT), Stundenwerte in TT\_TU mit MESS\_DATUM als YYYYMMDDHH in UTC. Metadaten für Lage und Geräte kommen aus `Metadaten_Geographie` und `Metadaten_Geraete_Lufttemperatur` im Zip.
- HOME-Originaldaten und HOMER sind nicht erreichbar; nicht erneut suchen.

### GitHub

- GraphQL ist gesperrt, also funktionieren `gh pr`, `gh repo` usw. nicht. Nur `gh api` (REST) verwenden, z. B. `gh api repos/anayana/For3Dsuite/pulls -f title=… -f head=<branch> -f base=main` und `gh api -X PUT repos/anayana/For3Dsuite/pulls/<n>/merge`.
- Branch nach jedem Merge neu von `origin/main` starten: `git checkout -B <branch> origin/main`.

### Fallstricke

- **Kein Nicht-ASCII im R-Code** unter `R/`: Umlaute als `\u00fc`, `\u00f6`, `\u00e4` schreiben, sonst warnt R CMD check. Das Write-Werkzeug wandelt `\u`-Escapes in echte Zeichen um; danach per `sed` zurückwandeln.
- **climatol:** Es schreibt „Read N items“ auf stderr und ruft selbst `sink()` auf. Im Wrapper wird deshalb die Message-Ausgabe auf `nullfile()` umgeleitet und über `sink.number()` zurückgesetzt, nicht per `capture.output`. Ohne Spaltennamen in der Matrix setzt der Wrapper Standardnamen.
- **Zufallszahlen:** Der SNHT-Cache nutzt einen festen Seed und stellt `.Random.seed` danach wieder her (R CMD check ohne NOTE).

## Offene Punkte und nächste Schritte

Als Nächstes muss das Paket auf die echten NP-Hainich-Daten angewendet werden. Dafür braucht die neue Sitzung Zugriff auf diese Daten; sie liegen nicht im Repo und bleiben in Thüringen.

- [ ] Echte NP-Daten (28 Jahre) einlesen, prüfen und harmonisieren. Dazu je Datenart eine Konfiguration nach `inst/config/beispiel.yaml` anlegen.
- [ ] Fehlalarme und Randbrüche des envharmon-Verfahrens verringern (FAR 0,38 gegenüber 0,15 bei climatol).
- [ ] Lückenfüllung mit mehreren Referenzstationen statt nur einer.
- [ ] Fachliche Prüfung des Sprungs in Meiningen 1991/92 (etwa 0,4 K, ohne Eintrag in der Stationsgeschichte).
- [ ] Englische Dokumentation und Vignette.
- [ ] Code bei Zenodo archivieren (DOI). Papers verweisen nur auf Zenodo, nie auf GitHub.
- [ ] Ein Jahr Betrieb mit dem Eingangsprüfer (`eingang_pruefen.R`) im Alltag.
- [ ] Optional: CRAN-Einreichung, INSPIRE-Validator für die ISO-Metadaten, FAIR-Bewertung mit F-UJI.

Für eine Veröffentlichung gilt: nur Abo-Weg ohne Gebühr. Die Benchmark-Ergebnisse und der DWD-Test bilden dafür den Methodenteil.

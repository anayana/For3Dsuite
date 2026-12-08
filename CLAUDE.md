# Feste Regeln des Nutzers (gelten in jeder Sitzung, für immer)

## Kommunikation
- Deutsch, kurz, konkret. Keine langen Optionslisten. Konkrete Klick-Anleitungen (was, wo).
- Nicht nach Erlaubnis fragen – machen. Keine Rückfragen, wenn eine sinnvolle Wahl möglich ist.
- Diktierte Nachrichten genau lesen, nichts umdeuten.
- **Links: nur Links schicken, die geprüft funktionieren.** Ist ein Link nicht prüfbar (Seite in der
  Cloud gesperrt), das ausdrücklich sagen. Einen Link, der beim Nutzer nicht funktioniert hat, nie
  wieder schicken und keine Adressen raten.
- Der Nutzer arbeitet oft am Handy.
- **Keine Journal-Fassungen/Anschreiben auf eigene Faust.** Journal wählt der Nutzer; erst danach anpassen.
- **Klick-Anleitungen nur nach dem, was wirklich auf dem Bildschirm steht.** Keine Knöpfe nennen,
  die es dort vielleicht nicht gibt (z. B. „Add file“ in einem leeren GitHub-Repo). Lage genau
  beschreiben (Kasten, Farbe, Zeile). Wenn nicht sicher bekannt ist, was zu sehen ist: um ein
  Bildschirmfoto bitten statt raten.

## Kosten und Rechenzeit
- Veröffentlichung nur ohne Kosten (Abo-Weg, kein Open-Access-Gebühr).
- GPU nur über RunPod, nur Community Cloud, nur günstig (≤ 0,30 $/h; RTX 4090 bis 0,34 $/h erlaubt).
  Kein Google (kein Colab, kein Kaggle).
- Pods sofort löschen, wenn fertig – aber erst NACH dem Sichern der Ergebnisse (Splats ins Repo,
  Logs gelesen). Ergebnisse immer sichern, bevor ein Pod gelöscht wird.
- Keine Downloads auf RunPod außer Zenodo.

## Daten und Software
- Nur offene Daten und freie Software (FOSS).
- Petra-, Dr-Johnson- und Stump-Daten nicht öffentlich teilen.
- `platform/dev/export_static.py` nur mit `--html-only`.
- Papers: keine GitHub-Links im Text; Code nur über Zenodo.

## Paper B (Journal of Cultural Heritage)
- Eingereicht 06.11.2026, Manuskript-Nr. CULHER-D-26-02461. Details: `Paper_ODT/Heritage_Toolkit_Paper/PLAN.md`.

## Paper A (Panorama-Pipeline)
- Eingereicht 30.11.2026, 22:16, Research Paper, Abo-Weg (keine Gebühr), Preprint auf SSRN: ja.
  Manuskript-Nr. **CAGEO-D-26-02346**. Dateien: `Paper_ODT/Panorama_Pipeline_Paper/`.
  Status: Editorial Manager https://www.editorialmanager.com/cageo/ (Link beim Nutzer geprüft).
- **Abgelehnt** (Desk Reject, bis 02.12.2026). Transfer-Vorschläge von Elsevier kosten alle Gebühr,
  außer *Geodata and AI* (0 $ bis 31.12.2026, aber noch kein Impact Factor). Nächstes Ziel (vom Nutzer gewählt, 02.12.2026):
  *Journal of Visual Communication and Image Representation* (Elsevier, Hybrid, Abo-Weg kostenlos).
  Dateien: `Paper_ODT/Panorama_Pipeline_Paper/JVCIR/`.
- **Eingereicht bei JVCIR am 04.12.2026** (Abo-Weg, Daten: Zenodo). Status „Submitted“.
  Übersicht: https://submit.editorialmanager.com/JVCI (Link beim Nutzer geprüft). Manuskript-Nr. **JVCI-26-4439**.
- **Abgelehnt** (Desk Reject, 06.12.2026): „does not meet the scientific standard“ / „required quality standards“.
- Neue journalneutrale Fassung **v2** (08.12.2026): `Paper_ODT/Panorama_Pipeline_Paper/v2/` mit erweiterter
  Evaluation (60 Poly-Haven-Szenen, Hugin/OpenCV-Vergleich, 20 echte Renon-TLS-Setups gegen Punktwolke).
  Noch kein Journal gewählt. Zenodo v1.1: Tag-Push aus der Cloud gesperrt (403) → Release legt der Nutzer
  auf GitHub an (Ziel-Zweig `claude/for3dsuite-medien-marker-1ihant`); danach neue DOI in „Code availability“ eintragen.
- Ziel für v2 (vom Nutzer gewählt, 08.12.2026): *The Photogrammetric Record* (Wiley, Hybrid, Abo-Weg).
  Dateien: `Paper_ODT/Panorama_Pipeline_Paper/PhotRec/`. Wiley-Seiten aus Cloud und Actions gesperrt (Bot-Sperre);
  Vorgaben nur aus Websuche (Abstract ≤ 200 Wörter, Free Format, DOIs, UK-Englisch, alle Autoren im Literaturverzeichnis).
- JOSS frühestens ab 10.01.2027 (6 Monate öffentliche Historie nötig).

## Paper C (TLS-Stammabdeckung, Forst_Benchmark_Paper)
- Forestry: Desk Reject (12.11.2026). **Eingereicht beim ISPRS Journal of Photogrammetry and Remote Sensing
  am 04.12.2026** (Elsevier Editorial Manager, Abo-Weg). Dateien: `Paper_ODT/Forst_Benchmark_Paper/ISPRS/`.
  Code/Daten: Zenodo doi:10.5281/zenodo.24721586 (v5). Manuskript-Nr. **PHOTO-D-26-04866**.
- **Abgelehnt** (Desk Reject, 08.12.2026) mit Transfer-Angebot zu *Geomatica* (Elsevier) – Geomatica ist
  reines Open Access mit 865 $ Gebühr (DOAJ) → widerspricht der Kostenregel. Frist Transfer: 06.01.2027.
- Nächstes Ziel (vom Nutzer gewählt, 08.12.2026): *European Journal of Forest Research* (Springer, Hybrid, Abo-Weg).
  Dateien: `Paper_ODT/Forst_Benchmark_Paper/EJFR/` (Manuskript, Online Resource 1, Anschreiben). Ersatz danach: CroJFE oder iForest (beide ohne Gebühr).

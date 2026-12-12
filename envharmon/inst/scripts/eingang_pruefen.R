# Pruefroutine fuer neue Dateien im Eingangsordner (z. B. Nextcloud).
#
# Regelmaessig ausfuehren, etwa alle 15 Minuten per cron:
#   */15 * * * * Rscript /pfad/eingang_pruefen.R /daten/Eingang /daten/Zentral /daten/Abgelehnt
#
# Liegt der Ordner in Nextcloud und wird direkt im Dateisystem geaendert,
# danach den Dateiindex auffrischen:  occ files:scan --path="/<nutzer>/files/Daten"

library(envharmon)
args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 3) stop("Aufruf: Rscript eingang_pruefen.R <Eingang> <Zentral> <Abgelehnt> [Schemaordner]")
schema_dir <- if (length(args) >= 4) args[4] else system.file("schemas", package = "envharmon")
res <- process_inbox(args[1], args[2], args[3], schema_dir)
if (nrow(res)) {
  print(res)
  log <- file.path(args[2], "eingang_protokoll.csv")
  res$zeit <- format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
  utils::write.table(res, log, sep = ",", row.names = FALSE, col.names = !file.exists(log), append = file.exists(log), fileEncoding = "UTF-8")
}

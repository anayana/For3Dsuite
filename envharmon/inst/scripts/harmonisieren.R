# Alle Altdaten nach einer Konfiguration harmonisieren und dokumentieren.
#
# Aufruf:  Rscript harmonisieren.R konfiguration.yaml
#
# Je Datensatz: lesen, nach Schema pruefen, Zeit, Einheiten, Namen und
# Koordinaten vereinheitlichen, Qualitaetskontrolle, fachliche
# Entscheidungen, Drift- und Bruchkorrektur, Luecken fuellen. Danach
# entstehen im Ausgabeordner:
#   daten/        harmonisierte Daten und Aenderungsprotokoll
#   berichte/     Pruefbericht
#   metadaten/    ISO-19139-XML mit Herkunft, PROV-JSON, Versionsliste
#   versionen/    fruehere Versionen
#   steckbriefe/  interaktiver Steckbrief je Datensatz
#   katalog.csv, index.html (Gesamtuebersicht)
# Rohdaten bleiben unveraendert.

library(envharmon)
invisible(Sys.setlocale("LC_CTYPE", "C.UTF-8"))

args <- commandArgs(trailingOnly = TRUE)
cfg_file <- if (length(args)) args[1] else system.file("config", "beispiel.yaml", package = "envharmon")
cfg <- yaml::read_yaml(cfg_file)
base <- dirname(normalizePath(cfg_file))
p <- function(x) if (is.null(x)) NULL else if (grepl("^(/|[A-Za-z]:)", x)) x else file.path(base, x)

out_dir <- p(cfg$ausgabe)
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
schema_dir <- if (is.null(cfg$schemas)) system.file("schemas", package = "envharmon") else p(cfg$schemas)
if (!is.null(cfg$kartengrund)) options(envharmon.tiles = cfg$kartengrund)
defaults <- if (is.null(cfg$metadaten)) list() else cfg$metadaten

read_ref <- function(r, schema) {
  d <- attr(validate_table(read_any(p(r$datei)), schema), "data")
  data.frame(time = d[[schema$time$column]], value = d[[r$variable]])
}

for (ds in cfg$datensaetze) {
  message("== ", ds$name)
  started <- Sys.time()
  meta <- utils::modifyList(defaults, if (is.null(ds$meta)) list() else ds$meta)
  typ <- if (is.null(ds$typ)) "tabelle" else ds$typ
  inputs <- c(rohdaten = p(ds$datei))
  if (typ == "vektor") {
    data <- harmonize_vector(p(ds$datei))
    document_dataset(data, ds$name, NULL, out_dir, inputs = inputs, meta = meta, started = started)
    next
  }
  if (typ == "raster") {
    data <- harmonize_raster(p(ds$datei), res = if (is.null(ds$aufloesung)) 10 else ds$aufloesung,
                             method = if (is.null(ds$methode)) "bilinear" else ds$methode)
    log <- log_entry("*", "raster", "raster_project", terra::ncell(data),
                     sprintf("EPSG:25832, Aufl\u00f6sung %s m, Methode %s", terra::res(data)[1], if (is.null(ds$methode)) "bilinear" else ds$methode))
    document_dataset(data, ds$name, NULL, out_dir, inputs = inputs, meta = meta, log = log, started = started)
    next
  }
  schema <- read_schema(file.path(schema_dir, paste0(ds$schema, ".yaml")))
  raw <- read_any(p(ds$datei))
  if (is.null(schema$time$column)) {
    data <- harmonize_records(raw, schema)
  } else {
    refs <- list(); cal <- list()
    for (r in ds$nachbarn) { refs[[r$variable]] <- read_ref(r, schema); inputs[paste0("nachbarstation_", r$variable)] <- p(r$datei) }
    for (k in ds$kalibrierung) {
      kt <- read_any(p(k$datei))
      cal[[k$variable]] <- data.frame(time = parse_time(kt[[1]], tz = "UTC"), offset = parse_number(kt[[2]]))
      inputs[paste0("kalibrierung_", k$variable)] <- p(k$datei)
    }
    dec <- NULL
    if (!is.null(ds$entscheidungen)) { dec <- read_decisions(p(ds$entscheidungen)); inputs["entscheidungen"] <- p(ds$entscheidungen) }
    data <- harmonize_table(raw, schema, refs = refs, cal = cal, decisions = dec)
  }
  document_dataset(data, ds$name, schema, out_dir, inputs = inputs, meta = meta, started = started)
}
message("Fertig. \u00dcbersicht: ", file.path(out_dir, "index.html"))

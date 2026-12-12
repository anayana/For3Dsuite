# Alle Altdaten nach einer Konfiguration harmonisieren.
#
# Aufruf:  Rscript harmonisieren.R konfiguration.yaml
#
# Fuer jeden Datensatz der Konfiguration: lesen, nach Schema pruefen,
# Zeit, Einheiten und Spaltennamen vereinheitlichen, Qualitaetskontrolle,
# Drift- und Bruchkorrektur (wenn Kalibrierung oder Nachbarstation
# angegeben), Luecken fuellen, Ergebnis mit Flags, Protokoll, Pruefbericht,
# Kontrollgrafik und Katalogeintrag schreiben. Rohdaten bleiben unveraendert.

library(envharmon)

args <- commandArgs(trailingOnly = TRUE)
cfg_file <- if (length(args)) args[1] else system.file("config", "beispiel.yaml", package = "envharmon")
cfg <- yaml::read_yaml(cfg_file)
base <- dirname(normalizePath(cfg_file))
p <- function(x) if (is.null(x)) NULL else if (grepl("^(/|[A-Za-z]:)", x)) x else file.path(base, x)

out_dir <- p(cfg$ausgabe)
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
catalog <- file.path(out_dir, "katalog.csv")
schema_dir <- if (is.null(cfg$schemas)) system.file("schemas", package = "envharmon") else p(cfg$schemas)

read_ref <- function(r, schema) {
  d <- attr(validate_table(read_any(p(r$datei)), schema), "data")
  data.frame(time = d[[schema$time$column]], value = d[[r$variable]])
}

for (ds in cfg$datensaetze) {
  message("== ", ds$name)
  schema <- read_schema(file.path(schema_dir, paste0(ds$schema, ".yaml")))
  raw <- read_any(p(ds$datei))
  stem <- file.path(out_dir, ds$name)
  if (is.null(schema$time$column)) {
    rep <- validate_table(raw, schema)
    write_report(rep, paste0(stem, "_bericht"), paste("Pr\u00fcfbericht", ds$name))
    data <- attr(rep, "data")
    if (!is.null(schema$coordinates)) data <- fix_coordinates(data, schema$coordinates$x, schema$coordinates$y)
    utils::write.csv(data, paste0(stem, "_harmonisiert.csv"), row.names = FALSE, fileEncoding = "UTF-8", na = "")
    catalog_add(catalog_entry(data, schema, paste0(stem, "_harmonisiert.csv"), ds$meta), catalog)
    next
  }
  refs <- list(); cal <- list()
  for (r in ds$nachbarn) refs[[r$variable]] <- read_ref(r, schema)
  for (k in ds$kalibrierung) {
    kt <- read_any(p(k$datei))
    cal[[k$variable]] <- data.frame(time = parse_time(kt[[1]], tz = "UTC"), offset = parse_number(kt[[2]]))
  }
  res <- harmonize_table(raw, schema, refs = refs, cal = cal)
  write_report(attr(res, "report"), paste0(stem, "_bericht"), paste("Pr\u00fcfbericht", ds$name))
  w <- res; w$time <- format(w$time, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
  utils::write.csv(w, paste0(stem, "_harmonisiert.csv"), row.names = FALSE, fileEncoding = "UTF-8", na = "")
  utils::write.csv(attr(res, "log"), paste0(stem, "_protokoll.csv"), row.names = FALSE, fileEncoding = "UTF-8")
  vars <- sub("_flag$", "", grep("_flag$", names(res), value = TRUE))
  grDevices::png(paste0(stem, "_kontrolle.png"), width = 1600, height = 450 * length(vars), res = 120)
  graphics::par(mfrow = c(length(vars), 1), mar = c(3, 4, 2, 1))
  for (v in vars) {
    graphics::plot(res$time, res[[paste0(v, "_raw")]], type = "l", col = "grey70", xlab = "", ylab = v, main = v)
    graphics::lines(res$time, res[[v]], col = "#2f6b4f")
    f <- res[[paste0(v, "_flag")]]
    graphics::points(res$time[f == 2], res[[paste0(v, "_raw")]][f == 2], col = "#b42318", pch = 4, cex = 0.6)
    graphics::points(res$time[f %in% 4:5], res[[v]][f %in% 4:5], col = "#2c5f8a", pch = 16, cex = 0.3)
  }
  grDevices::dev.off()
  catalog_add(catalog_entry(res, schema, paste0(stem, "_harmonisiert.csv"), ds$meta), catalog)
}
message("Fertig. Katalog: ", catalog)

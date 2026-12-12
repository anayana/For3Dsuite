#' Describe a dataset for the central catalogue
#'
#' Collects what a catalogue needs: identifier, file and checksum, number
#' of rows, variables with units, time span, bounding box and reference
#' system, quality summary, licence and source. Field names follow
#' DataCite where possible, so entries can later be sent to Zenodo.
#'
#' @param data data frame (harmonised) or `eh_series`
#' @param schema schema list or name (optional)
#' @param file path of the stored file (for checksum and size)
#' @param meta list with further fields: `id` (stable identifier, default
#'   derived from the checksum), `title`, `creator`, `license`, `source`,
#'   `station`, `description`, `keywords`
#' @return one-row data frame
#' @export
catalog_entry <- function(data, schema = NULL, file = NULL, meta = list()) {
  if (!is.null(schema) && !is.list(schema)) schema <- read_schema(schema)
  tcols <- names(data)[vapply(data, inherits, logical(1), "POSIXct")]
  t <- if (length(tcols)) data[[tcols[1]]] else NULL
  vars <- setdiff(names(data), c(tcols, grep("_(flag|raw|unc)$", names(data), value = TRUE)))
  unit <- function(v) { u <- schema$columns[[v]]$unit; if (is.null(u)) "" else paste0(" [", unit_label(u), "]") }
  vlist <- paste0(vars, vapply(vars, unit, ""), collapse = "; ")
  flags <- unlist(data[grep("_flag$|^flag$", names(data))])
  qc <- if (length(flags)) {
    tab <- table(factor(flag_label(flags), levels = names(eh_flags)))
    paste(sprintf("%s=%.1f%%", names(tab), 100 * as.numeric(tab) / sum(tab))[tab > 0], collapse = ", ")
  } else "not quality controlled"
  bbox <- crs <- ""
  co <- schema$coordinates
  if (!is.null(co) && all(c(co$x, co$y) %in% names(data))) {
    x <- suppressWarnings(as.numeric(data[[co$x]])); y <- suppressWarnings(as.numeric(data[[co$y]]))
    if (any(is.finite(x))) bbox <- paste(signif(c(min(x, na.rm = TRUE), min(y, na.rm = TRUE), max(x, na.rm = TRUE), max(y, na.rm = TRUE)), 10), collapse = ",")
    crs <- if (is.null(co$crs)) "" else paste0("EPSG:", co$crs)
  }
  md5 <- if (!is.null(file) && file.exists(file)) unname(tools::md5sum(file)) else ""
  g <- function(k, d = "") if (is.null(meta[[k]])) d else paste(meta[[k]], collapse = "; ")
  data.frame(
    id = if (!is.null(meta$id)) meta$id else paste0("HAI-", substr(if (nzchar(md5)) md5 else digest_df(data), 1, 10)),
    title = g("title", if (is.null(schema$title)) "" else schema$title),
    schema = if (is.null(schema$name)) "" else schema$name,
    description = g("description"), creator = g("creator"), station = g("station"),
    variables = vlist, rows = nrow(data),
    time_start = if (is.null(t)) "" else format(min(t, na.rm = TRUE), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
    time_end = if (is.null(t)) "" else format(max(t, na.rm = TRUE), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
    bbox = bbox, crs = crs, quality = qc,
    license = g("license", "CC-BY-4.0"), source = g("source"), keywords = g("keywords"),
    file = if (is.null(file)) "" else basename(file), md5 = md5,
    size_bytes = if (!is.null(file) && file.exists(file)) file.info(file)$size else NA,
    created = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
    software = paste0("envharmon ", utils::packageVersion("envharmon")),
    stringsAsFactors = FALSE)
}

digest_df <- function(d) {
  f <- tempfile(); on.exit(unlink(f))
  utils::write.csv(utils::head(d, 1000), f, row.names = FALSE)
  unname(tools::md5sum(f))
}

#' Add or update an entry in the catalogue
#'
#' The catalogue is a CSV file (one row per dataset, updated by `id`);
#' every entry is also written as JSON next to it for machine use.
#'
#' @param entry result of [catalog_entry()]
#' @param catalog path of the catalogue CSV
#' @return the updated catalogue, invisibly
#' @export
catalog_add <- function(entry, catalog) {
  cat <- if (file.exists(catalog)) utils::read.csv(catalog, colClasses = "character", fileEncoding = "UTF-8") else NULL
  entry[] <- lapply(entry, as.character)
  if (!is.null(cat)) {
    cat <- cat[cat$id != entry$id, , drop = FALSE]
    miss <- setdiff(names(entry), names(cat)); for (m in miss) cat[[m]] <- ""
    cat <- rbind(cat[names(entry)], entry)
  } else cat <- entry
  utils::write.csv(cat, catalog, row.names = FALSE, fileEncoding = "UTF-8")
  jdir <- file.path(dirname(catalog), "katalog_json"); dir.create(jdir, showWarnings = FALSE)
  writeLines(to_json(entry), file.path(jdir, paste0(entry$id, ".json")), useBytes = TRUE)
  invisible(cat)
}

to_json <- function(row) {
  esc <- function(s) { s <- gsub("\\\\", "\\\\\\\\", s); s <- gsub("\"", "\\\\\"", s); gsub("\n", "\\\\n", s) }
  paste0("{\n", paste0("  \"", names(row), "\": \"", esc(unlist(row)), "\"", collapse = ",\n"), "\n}")
}

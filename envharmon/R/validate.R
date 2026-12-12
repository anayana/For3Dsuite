#' Read CSV or Excel files robustly
#'
#' Detects separator (`;`, `,`, tab), encoding (UTF-8 or Latin-1) and reads
#' everything as text, so that numbers, dates and codes can be parsed and
#' checked afterwards. Excel files need the package readxl.
#'
#' @param path file path
#' @param sheet sheet for Excel files
#' @return data frame of character columns
#' @export
read_any <- function(path, sheet = 1) {
  ext <- tolower(tools::file_ext(path))
  if (ext %in% c("xlsx", "xls", "xlsm")) {
    if (!requireNamespace("readxl", quietly = TRUE)) stop("package readxl is needed for Excel files")
    df <- readxl::read_excel(path, sheet = sheet, col_types = "text", .name_repair = "minimal")
    return(as.data.frame(df, stringsAsFactors = FALSE))
  }
  raw <- readBin(path, "raw", file.info(path)$size)
  enc <- if (validUTF8(rawToChar(raw[seq_len(min(length(raw), 200000))]))) "UTF-8" else "latin1"
  lines <- readLines(path, n = 20, encoding = enc, warn = FALSE)
  lines <- lines[nzchar(trimws(lines))]
  cnt <- vapply(c(";", ",", "\t", "|"), function(sp) {
    k <- lengths(regmatches(lines, gregexpr(sp, lines, fixed = TRUE)))
    if (all(k == 0)) 0 else stats::median(k) * (sd0(k) == 0)
  }, numeric(1))
  sep <- names(which.max(cnt))
  if (max(cnt) == 0) sep <- ","
  utils::read.table(path, sep = sep, header = TRUE, colClasses = "character", quote = "\"",
                    fileEncoding = enc, check.names = FALSE, na.strings = character(),
                    comment.char = "", strip.white = TRUE, fill = TRUE, blank.lines.skip = TRUE)
}

sd0 <- function(k) if (length(k) < 2) 0 else stats::sd(k)

#' Validate a table against a schema
#'
#' Checks column names (with aliases), required columns and values, types,
#' hard and soft limits, allowed values, patterns, unique keys, time order,
#' coordinates inside the area and consistency rules.
#'
#' @param df data frame (as read by [read_any()])
#' @param schema schema list or name
#' @return data frame of findings (`row`, `column`, `check`, `severity`,
#'   `message`, `value`); the parsed table is in `attr(, "data")`
#' @export
validate_table <- function(df, schema) {
  if (!is.list(schema)) schema <- read_schema(schema)
  df <- standardize_columns(df, schema)
  map <- attr(df, "mapping")
  rep <- list()
  add <- function(row, column, check, severity, message, value = NA_character_) {
    rep[[length(rep) + 1]] <<- data.frame(row = row, column = column, check = check, severity = severity,
                                         message = message, value = as.character(value), stringsAsFactors = FALSE)
  }
  cols <- schema$columns
  for (nm in names(cols)) if (isTRUE(cols[[nm]]$required) && !(nm %in% names(df)))
    add(NA, nm, "column", "error", "Pflichtspalte fehlt")
  extra <- setdiff(names(df), names(cols))
  for (e in extra) add(NA, e, "column", "warning", "Spalte ist im Schema nicht beschrieben")
  out <- df
  for (nm in intersect(names(cols), names(df))) {
    col <- cols[[nm]]; x <- df[[nm]]
    empty <- is.na(x) | trimws(as.character(x)) == ""
    if (isTRUE(col$required)) for (i in which(empty)) add(i, nm, "missing", "error", "Pflichtwert fehlt")
    if (col$type %in% c("numeric", "integer")) {
      v <- parse_number(x)
      bad <- which(!empty & is.na(v) & !(tolower(trimws(x)) %in% c("na", "k.a.", "n.a.", "-")))
      for (i in bad) add(i, nm, "type", "error", "keine Zahl", x[i])
      uf <- map$unit_from[match(nm, map$standard)]
      if (!is.na(uf) && !is.null(col$unit)) {
        v <- convert_units(v, uf, col$unit)
        add(NA, nm, "unit", "info", sprintf("umgerechnet von %s nach %s", uf, col$unit))
      }
      if (col$type == "integer") for (i in which(!is.na(v) & abs(v - round(v)) > 1e-9)) add(i, nm, "type", "error", "keine ganze Zahl", x[i])
      if (!is.null(col$min)) for (i in which(v < col$min)) add(i, nm, "range", "error", paste("kleiner als", col$min), x[i])
      if (!is.null(col$max)) for (i in which(v > col$max)) add(i, nm, "range", "error", paste("gr\u00f6\u00dfer als", col$max), x[i])
      lo <- if (is.null(col$min)) -Inf else col$min; hi <- if (is.null(col$max)) Inf else col$max
      if (!is.null(col$warn_min)) for (i in which(v < col$warn_min & v >= lo)) add(i, nm, "range", "warning", paste("ungew\u00f6hnlich klein (<", col$warn_min, ")"), x[i])
      if (!is.null(col$warn_max)) for (i in which(v > col$warn_max & v <= hi)) add(i, nm, "range", "warning", paste("ungew\u00f6hnlich gro\u00df (>", col$warn_max, ")"), x[i])
      out[[nm]] <- v
    } else if (col$type %in% c("datetime", "date")) {
      tz <- if (!is.null(col$tz)) col$tz else if (!is.null(schema$time$tz)) schema$time$tz else "Etc/GMT-1"
      v <- parse_time(x, tz = tz)
      for (i in which(!empty & is.na(v))) add(i, nm, "type", "error", "Datum/Zeit nicht lesbar", x[i])
      if (!is.null(col$min)) for (i in which(v < parse_time(col$min, tz = "UTC"))) add(i, nm, "range", "error", paste("vor", col$min), x[i])
      if (!is.null(col$max)) for (i in which(v > parse_time(col$max, tz = "UTC"))) add(i, nm, "range", "error", paste("nach", col$max), x[i])
      out[[nm]] <- v
    } else {
      v <- trimws(as.character(x)); v[empty] <- NA
      if (!is.null(col$map)) {
        h <- harmonize_codes(v, if (identical(col$map, "tree_species")) tree_species_map() else unlist(col$map))
        for (u in h$unknown) add(which(v == u)[1], nm, "code", "error", "unbekannter Wert", u)
        v <- ifelse(is.na(h$value), v, h$value)
      } else if (!is.null(col$allowed)) {
        for (i in which(!is.na(v) & !(v %in% unlist(col$allowed)))) add(i, nm, "code", "error", "nicht erlaubter Wert", v[i])
      }
      if (!is.null(col$pattern)) for (i in which(!is.na(v) & !grepl(col$pattern, v))) add(i, nm, "pattern", "error", paste("passt nicht zum Muster", col$pattern), v[i])
      out[[nm]] <- v
    }
  }
  if (!is.null(schema$key) && all(unlist(schema$key) %in% names(out))) {
    k <- do.call(paste, c(out[unlist(schema$key)], sep = "\r"))
    for (i in which(duplicated(k))) add(i, paste(unlist(schema$key), collapse = "+"), "key", "error", "doppelter Schl\u00fcssel")
  }
  tcol <- schema$time$column
  if (!is.null(tcol) && tcol %in% names(out) && inherits(out[[tcol]], "POSIXct")) {
    t <- as.numeric(out[[tcol]])
    for (i in which(duplicated(t) & !is.na(t))) add(i, tcol, "time", "warning", "doppelter Zeitstempel", format(out[[tcol]][i]))
    back <- which(diff(t) < 0) + 1
    for (i in back) add(i, tcol, "time", "warning", "Zeit l\u00e4uft r\u00fcckw\u00e4rts (Sommerzeit? Sortierung?)", format(out[[tcol]][i]))
  }
  co <- schema$coordinates
  if (!is.null(co) && all(c(co$x, co$y) %in% names(out)) && !is.null(co$bbox)) {
    bb <- unlist(co$bbox)
    x <- out[[co$x]]; y <- out[[co$y]]
    outside <- which(!is.na(x) & !is.na(y) & (x < bb[1] | x > bb[3] | y < bb[2] | y > bb[4]))
    swapped <- outside[!is.na(y[outside]) & y[outside] >= bb[1] & y[outside] <= bb[3] & x[outside] >= bb[2] & x[outside] <= bb[4]]
    for (i in setdiff(outside, swapped)) add(i, paste(co$x, co$y, sep = "/"), "coordinates", "error", "au\u00dferhalb des Gebiets", paste(x[i], y[i]))
    for (i in swapped) add(i, paste(co$x, co$y, sep = "/"), "coordinates", "error", "Rechts- und Hochwert vertauscht?", paste(x[i], y[i]))
  }
  if (!is.null(schema$rules)) {
    for (r in schema$rules) {
      rule <- if (is.list(r)) r$rule else r
      sev <- if (is.list(r) && !is.null(r$severity)) r$severity else "warning"
      v <- qc_consistency(out, rule)
      for (i in v$row) add(i, NA, "rule", sev, paste("Regel verletzt:", rule))
    }
  }
  res <- if (length(rep)) do.call(rbind, rep) else data.frame(row = integer(), column = character(), check = character(),
                                                             severity = character(), message = character(), value = character())
  res <- res[order(match(res$severity, c("error", "warning", "info")), res$row), ]
  rownames(res) <- NULL
  attr(res, "data") <- out
  attr(res, "mapping") <- map
  attr(res, "schema") <- schema$name
  class(res) <- c("eh_report", "data.frame")
  res
}

#' @export
print.eh_report <- function(x, ...) {
  n <- table(factor(x$severity, levels = c("error", "warning", "info")))
  cat("<eh_report> schema:", attr(x, "schema"), "|", n[["error"]], "errors,", n[["warning"]], "warnings,", n[["info"]], "notes\n")
  if (nrow(x)) print(utils::head(as.data.frame(x), 20))
  invisible(x)
}

#' Is a validation report free of errors?
#' @param report result of [validate_table()]
#' @return logical
#' @export
is_valid <- function(report) !any(report$severity == "error")

#' Validate a file
#' @param path CSV or Excel file
#' @param schema schema list or name
#' @param sheet sheet for Excel files
#' @return validation report
#' @export
validate_file <- function(path, schema, sheet = 1) {
  rep <- validate_table(read_any(path, sheet), schema)
  attr(rep, "file") <- path
  rep
}

#' Write a validation report as HTML and CSV
#' @param report result of [validate_table()]
#' @param file path without extension
#' @param title title of the HTML page (default "Pruefbericht")
#' @return paths written
#' @export
write_report <- function(report, file, title = NULL) {
  if (is.null(title)) title <- "Pr\u00fcfbericht"
  csv <- paste0(file, ".csv"); html <- paste0(file, ".html")
  utils::write.csv(as.data.frame(report), csv, row.names = FALSE, fileEncoding = "UTF-8")
  n <- table(factor(report$severity, levels = c("error", "warning", "info")))
  lab <- c(error = "Fehler", warning = "Warnung", info = "Hinweis")
  esc <- function(z) { z <- as.character(z); z[is.na(z)] <- ""; gsub("<", "&lt;", gsub("&", "&amp;", z, fixed = TRUE), fixed = TRUE) }
  rows <- if (nrow(report)) paste0("<tr class='", report$severity, "'><td>", esc(report$row), "</td><td>", esc(report$column), "</td><td>",
                                   lab[report$severity], "</td><td>", esc(report$message), "</td><td>", esc(report$value), "</td></tr>", collapse = "\n") else ""
  status <- if (n[["error"]] == 0) "<p class='ok'>Keine Fehler. Die Datei kann \u00fcbernommen werden.</p>" else
    sprintf("<p class='bad'>%d Fehler. Bitte korrigieren und erneut hochladen.</p>", n[["error"]])
  page <- sprintf("<!doctype html><html lang='de'><head><meta charset='utf-8'><title>%s</title><style>
body{font-family:Arial,sans-serif;margin:24px;color:#1f2933}table{border-collapse:collapse;width:100%%}td,th{border-bottom:1px solid #d9e2ec;padding:6px 8px;text-align:left;font-size:14px}
th{background:#f3f5f7}.error td:nth-child(3){color:#b42318;font-weight:bold}.warning td:nth-child(3){color:#b54708}.info td:nth-child(3){color:#2c5f8a}.ok{color:#2f6b4f;font-weight:bold}.bad{color:#b42318;font-weight:bold}
</style></head><body><h1>%s</h1><p>Datei: %s<br>Schema: %s<br>Gepr\u00fcft: %s</p>%s<p>%d Fehler, %d Warnungen, %d Hinweise</p>
<table><tr><th>Zeile</th><th>Spalte</th><th>Art</th><th>Meldung</th><th>Wert</th></tr>%s</table></body></html>",
    esc(title), esc(title), esc(if (is.null(attr(report, "file"))) "" else basename(attr(report, "file"))), esc(attr(report, "schema")),
    format(Sys.time(), "%d.%m.%Y %H:%M"), status, n[["error"]], n[["warning"]], n[["info"]], rows)
  writeLines(page, html, useBytes = TRUE)
  c(html = html, csv = csv)
}

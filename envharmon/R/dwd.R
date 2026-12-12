#' Read a station file of the DWD Climate Data Center
#'
#' Reads the data file (`produkt_*.txt`) of a zip archive as published
#' by the Deutscher Wetterdienst on its open data server (Climate Data
#' Center, licence: Datenlizenz Deutschland - Namensnennung 2.0), e.g.
#' hourly air temperature (`stundenwerte_TU_*`) or monthly climate values
#' (`monatswerte_KL_*`). Times are UTC as delivered.
#'
#' @param zipfile path of the zip archive
#' @return data frame with `station` (character), `time` (POSIXct, UTC;
#'   start of the interval) and the numeric value and quality columns in
#'   lower case; `-999` becomes `NA`. Attribute `position`: name, lat, lon
#'   and height of the current station site.
#' @export
read_dwd <- function(zipfile) {
  files <- utils::unzip(zipfile, list = TRUE)$Name
  f <- grep("^produkt_", files, value = TRUE)[1]
  if (is.na(f)) stop("no 'produkt_' file in ", zipfile)
  con <- unz(zipfile, f)
  d <- utils::read.table(con, sep = ";", header = TRUE, strip.white = TRUE, stringsAsFactors = FALSE,
                         na.strings = c("-999", "-999.0", "-999.00"), colClasses = "character")
  names(d) <- tolower(names(d))
  d$eor <- NULL
  tcol <- intersect(c("mess_datum_beginn", "mess_datum"), names(d))[1]
  tt <- d[[tcol]]
  fmt <- c(`8` = "%Y%m%d", `10` = "%Y%m%d%H", `12` = "%Y%m%d%H%M")[as.character(nchar(tt[1]))]
  time <- as.POSIXct(tt, format = fmt, tz = "UTC")
  drop <- c("stations_id", "mess_datum", "mess_datum_beginn", "mess_datum_ende")
  vals <- lapply(d[setdiff(names(d), drop)], function(v) suppressWarnings(as.numeric(v)))
  out <- data.frame(station = sprintf("%05d", as.integer(d$stations_id)), time = time, vals, stringsAsFactors = FALSE)
  out <- out[order(out$time), , drop = FALSE]
  g <- grep("^Metadaten_Geographie_", files, value = TRUE)[1]
  if (!is.na(g)) {
    txt <- iconv(readLines(unz(zipfile, g), warn = FALSE), "latin1", "UTF-8")
    txt <- txt[grepl("^\\s*[0-9]+;", txt)]
    p <- strsplit(trimws(txt[length(txt)]), ";")[[1]]
    if (length(p) >= 7) attr(out, "position") <- list(name = trimws(p[7]), lat = as.numeric(p[3]), lon = as.numeric(p[4]),
                                                    alt = as.numeric(p[2]))
  }
  out
}

#' Station history from DWD metadata
#'
#' Reads the metadata files inside a DWD Climate Data Center archive and
#' lists the documented changes that can cause breaks: relocations
#' (position moved by at least `min_move` metres or height changed by at
#' least `min_height` metres) and changes of the instrument type or of
#' the sensor height for one element.
#'
#' @param zipfile path of the zip archive
#' @param element name of the element in the instrument file, e.g.
#'   `"Lufttemperatur"`
#' @param min_move minimum horizontal move in metres
#' @param min_height minimum change of station height in metres
#' @return data frame with `station`, `time`, `type` (`Verlegung`,
#'   `Geraetewechsel`, `Geberhoehe`) and `details`
#' @export
dwd_station_events <- function(zipfile, element = "Lufttemperatur", min_move = 50, min_height = 2) {
  files <- utils::unzip(zipfile, list = TRUE)$Name
  rd <- function(pattern) {
    f <- grep(pattern, files, value = TRUE)[1]
    if (is.na(f)) return(NULL)
    txt <- readLines(unz(zipfile, f), encoding = "latin1", warn = FALSE)
    txt <- iconv(txt, "latin1", "UTF-8")
    txt <- txt[grepl(";", txt) & !grepl("^generiert|^Legende", txt)]
    d <- utils::read.table(text = txt, sep = ";", header = TRUE, quote = "", strip.white = TRUE,
                           stringsAsFactors = FALSE, comment.char = "", fill = TRUE)
    names(d) <- tolower(gsub("[^A-Za-z]", "", names(d)))
    d
  }
  ev <- list()
  g <- rd("^Metadaten_Geographie_")
  if (!is.null(g) && nrow(g) > 1) {
    g <- g[order(g$vondatum), ]
    for (i in 2:nrow(g)) {
      dy <- (g$geogrbreite[i] - g$geogrbreite[i - 1]) * 111195
      dx <- (g$geogrlaenge[i] - g$geogrlaenge[i - 1]) * 111195 * cos(g$geogrbreite[i] * pi / 180)
      dist <- sqrt(dx^2 + dy^2); dh <- g$stationshoehe[i] - g$stationshoehe[i - 1]
      if (is.finite(dist) && (dist >= min_move || abs(dh) >= min_height)) {
        ev[[length(ev) + 1]] <- data.frame(station = sprintf("%05d", as.integer(g$stationsid[i])),
                                           time = as.POSIXct(as.character(g$vondatum[i]), format = "%Y%m%d", tz = "UTC"),
                                           type = "Verlegung", details = sprintf("%.0f m, %+.0f m H\u00f6he", dist, dh),
                                           stringsAsFactors = FALSE)
      }
    }
  }
  k <- rd(paste0("^Metadaten_Geraete_", element, "_[0-9]+\\.txt$"))
  if (!is.null(k) && nrow(k) > 1) {
    k <- k[order(k$vondatum), ]
    typ <- k$geraetetypname; hg <- k$geberhoeheuebergrundm
    for (i in 2:nrow(k)) {
      chg <- c(if (!identical(typ[i], typ[i - 1])) "Geraetewechsel",
               if (is.finite(hg[i]) && is.finite(hg[i - 1]) && hg[i] != hg[i - 1]) "Geberhoehe")
      for (ty in chg) {
        ev[[length(ev) + 1]] <- data.frame(station = sprintf("%05d", as.integer(k$stationsid[i])),
                                           time = as.POSIXct(as.character(k$vondatum[i]), format = "%Y%m%d", tz = "UTC"),
                                           type = ty,
                                           details = if (ty == "Geraetewechsel") paste(typ[i - 1], "->", typ[i]) else paste(hg[i - 1], "->", hg[i], "m"),
                                           stringsAsFactors = FALSE)
      }
    }
  }
  if (!length(ev)) return(data.frame(station = character(), time = as.POSIXct(character(), tz = "UTC"),
                                     type = character(), details = character(), stringsAsFactors = FALSE))
  out <- do.call(rbind, ev)
  out[order(out$time), , drop = FALSE]
}

#' Compare detected breaks with the station history
#'
#' Counts how many detected breaks lie within `tol` months of a documented
#' change of the same station and compares this with the share expected by
#' chance (the share of the station's months that lie within `tol` months
#' of a documented change).
#'
#' @param breaks data frame with `station` and `time` (detected breaks)
#' @param events data frame with `station` and `time` (documented changes)
#' @param time POSIXct of all months considered
#' @param tol tolerance in months
#' @return one-row data frame: number of breaks, breaks with a documented
#'   change nearby, observed share, share expected by chance, and the
#'   share of documented changes with a detected break nearby
#' @export
breaks_vs_events <- function(breaks, events, time, tol = 12) {
  near <- function(a, b) length(b) > 0 && min(abs(as.numeric(difftime(b, a, units = "days")))) / 30.44 <= tol
  hit <- vapply(seq_len(nrow(breaks)), function(i) near(breaks$time[i], events$time[events$station == breaks$station[i]]), TRUE)
  chance <- vapply(seq_len(nrow(breaks)), function(i) {
    e <- events$time[events$station == breaks$station[i]]
    if (!length(e)) return(0)
    mean(vapply(time, function(t) near(t, e), TRUE))
  }, 0)
  found <- vapply(seq_len(nrow(events)), function(i) near(events$time[i], breaks$time[breaks$station == events$station[i]]), TRUE)
  data.frame(breaks = nrow(breaks), with_event = sum(hit), share = if (nrow(breaks)) mean(hit) else NA_real_,
             chance = if (nrow(breaks)) mean(chance) else NA_real_, events = nrow(events),
             events_found = if (nrow(events)) mean(found) else NA_real_)
}

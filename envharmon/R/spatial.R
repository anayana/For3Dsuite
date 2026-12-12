#' Recognise and harmonise coordinates
#'
#' Guesses the reference system from the value ranges (WGS84 degrees,
#' Gauss-Krueger zone 4 / DHDN, UTM zone 32 / ETRS89 with or without the
#' zone prefix 32), detects swapped x and y, parses degree-minute-second
#' text and transforms everything to the target system. Needs the package
#' sf for the transformation.
#'
#' @param df data frame
#' @param x,y column names
#' @param crs known EPSG code of the input, `NULL` to guess per row
#' @param target target EPSG code (default 25832, ETRS89 / UTM zone 32N)
#' @return data frame with the new columns `x_<target>`, `y_<target>` and
#'   `coord_note` (what was done)
#' @export
fix_coordinates <- function(df, x, y, crs = NULL, target = 25832) {
  X <- df[[x]]; Y <- df[[y]]
  if (is.character(X)) X <- ifelse(grepl("[\u00b0'\"NSEWnsew]|^[0-9]+ [0-9]+", X), parse_dms(X), parse_number(X))
  if (is.character(Y)) Y <- ifelse(grepl("[\u00b0'\"NSEWnsew]|^[0-9]+ [0-9]+", Y), parse_dms(Y), parse_number(Y))
  note <- rep("", length(X))
  guess <- if (!is.null(crs)) rep(crs, length(X)) else guess_crs(X, Y)
  sw <- !is.na(guess) & guess < 0
  if (any(sw)) { tmp <- X[sw]; X[sw] <- Y[sw]; Y[sw] <- tmp; guess[sw] <- -guess[sw]; note[sw] <- "x/y vertauscht; " }
  pre <- !is.na(guess) & guess == 25832 & X > 3.2e7
  X[pre] <- X[pre] - 3.2e7; note[pre] <- paste0(note[pre], "Zonenvorsatz 32 entfernt; ")
  outx <- outy <- rep(NA_real_, length(X))
  for (g in unique(guess[!is.na(guess)])) {
    i <- which(guess == g & !is.na(X) & !is.na(Y))
    if (g == target) { outx[i] <- X[i]; outy[i] <- Y[i]; next }
    if (!requireNamespace("sf", quietly = TRUE)) { note[i] <- paste0(note[i], "Transformation braucht das Paket sf; "); next }
    p <- sf::st_transform(sf::st_as_sf(data.frame(X = X[i], Y = Y[i]), coords = c("X", "Y"), crs = g), target)
    cc <- sf::st_coordinates(p)
    outx[i] <- cc[, 1]; outy[i] <- cc[, 2]
    note[i] <- paste0(note[i], sprintf("EPSG:%s -> EPSG:%s; ", g, target))
  }
  note[is.na(guess) & !(is.na(X) | is.na(Y))] <- "Bezugssystem nicht erkannt; "
  df[[paste0("x_", target)]] <- outx
  df[[paste0("y_", target)]] <- outy
  df$coord_note <- sub("; $", "", note)
  df
}

# EPSG code from value ranges; negative code means x and y are swapped
guess_crs <- function(X, Y) {
  g <- rep(NA_real_, length(X))
  isgeo <- function(a, b) a >= 5 & a <= 16 & b >= 47 & b <= 56
  isgk4 <- function(a, b) a >= 4.2e6 & a < 4.8e6 & b >= 5.2e6 & b <= 6.2e6
  isutm <- function(a, b) ((a >= 2.0e5 & a <= 9.0e5) | (a >= 3.22e7 & a <= 3.29e7)) & b >= 5.2e6 & b <= 6.2e6
  g[isgeo(X, Y)] <- 4326; g[isgeo(Y, X)] <- -4326
  g[isgk4(X, Y)] <- 31468; g[isgk4(Y, X)] <- -31468
  g[isutm(X, Y)] <- 25832; g[isutm(Y, X)] <- -25832
  g
}

#' Harmonise vector data
#'
#' Reads a file or takes an sf object, repairs geometries, transforms to
#' the target system and cleans column names. Needs sf.
#'
#' @param x path or sf object
#' @param target EPSG code
#' @return sf object; attribute `notes` lists what was done
#' @export
harmonize_vector <- function(x, target = 25832) {
  if (!requireNamespace("sf", quietly = TRUE)) stop("package sf is needed")
  v <- if (inherits(x, "sf")) x else sf::st_read(x, quiet = TRUE)
  notes <- character(); log <- empty_log()
  bad <- !sf::st_is_valid(v); bad[is.na(bad)] <- TRUE
  if (any(bad)) {
    v <- sf::st_make_valid(v); notes <- c(notes, sprintf("%d Geometrien repariert", sum(bad)))
    log <- rbind(log, log_row("*", "geometry", "geometry_repair", sum(bad), "sf::st_make_valid"))
  }
  if (is.na(sf::st_crs(v))) {
    notes <- c(notes, "kein Bezugssystem angegeben, bitte pr\u00fcfen")
    log <- rbind(log, log_row("*", "crs", "crs_missing", nrow(v), "kein Bezugssystem angegeben"))
  } else if (!isTRUE(sf::st_crs(v)$epsg %in% target)) {
    from <- sf::st_crs(v)$input
    notes <- c(notes, sprintf("transformiert von %s nach EPSG:%s", from, target)); v <- sf::st_transform(v, target)
    log <- rbind(log, log_row("*", "crs", "transform", nrow(v), sprintf("von %s nach EPSG:%s (sf/PROJ)", from, target)))
  }
  geom <- attr(v, "sf_column")
  nm <- names(v); keep <- nm != geom
  new <- clean_names(nm[keep])
  if (any(new != nm[keep])) log <- rbind(log, log_row("*", "names", "clean_names", sum(new != nm[keep]),
                                                      paste(sprintf("%s -> %s", nm[keep][new != nm[keep]], new[new != nm[keep]]), collapse = "; ")))
  names(v)[keep] <- new
  attr(v, "notes") <- notes
  attr(v, "log") <- log
  v
}

#' Harmonise raster data
#'
#' Projects a raster onto a common grid (template or resolution in the
#' target system). Use `"near"` for classes and counts, `"bilinear"` for
#' continuous values. Needs the package terra.
#'
#' @param x path or SpatRaster
#' @param template optional SpatRaster defining the common grid
#' @param res resolution in metres when no template is given
#' @param target EPSG code
#' @param method resampling method
#' @return SpatRaster (the processing steps can be logged with [log_entry()])
#' @export
harmonize_raster <- function(x, template = NULL, res = 10, target = 25832, method = "bilinear") {
  if (!requireNamespace("terra", quietly = TRUE)) stop("package terra is needed")
  r <- if (inherits(x, "SpatRaster")) x else terra::rast(x)
  if (is.null(template)) {
    e <- terra::project(terra::ext(r), terra::crs(r), paste0("EPSG:", target))
    e <- terra::ext(floor(e[1] / res) * res, ceiling(e[2] / res) * res, floor(e[3] / res) * res, ceiling(e[4] / res) * res)
    template <- terra::rast(e, resolution = res, crs = paste0("EPSG:", target))
  }
  terra::project(r, template, method = method)
}

#' Harmonise a table of records (inventory, field data, station list)
#'
#' Validates the table against its schema (names, units, numbers, dates,
#' codes, keys, rules) and converts coordinates to ETRS89/UTM 32 if the
#' schema names coordinate columns. The validation report and a processing
#' log are attached as attributes, ready for [document_dataset()].
#'
#' @param df data frame as read by [read_any()]
#' @param schema schema list or name
#' @return data frame with attributes `report` and `log`
#' @export
harmonize_records <- function(df, schema) {
  if (!is.list(schema)) schema <- read_schema(schema)
  rep <- validate_table(df, schema)
  d <- attr(rep, "data")
  log <- validation_log(rep, schema)
  co <- schema$coordinates
  if (!is.null(co) && all(c(co$x, co$y) %in% names(d)) && requireNamespace("sf", quietly = TRUE)) {
    d <- fix_coordinates(d, co$x, co$y, crs = co$crs)
    notes <- d$coord_note[!is.na(d$coord_note) & nzchar(d$coord_note)]
    log <- rbind(log, log_row("*", "coordinates", "coordinates", sum(!is.na(d$x_25832)),
                              if (length(notes)) paste(names(table(notes)), table(notes), sep = ": ", collapse = "; ") else "EPSG:25832"))
  }
  attr(d, "report") <- rep
  attr(d, "log") <- log
  d
}

#' Create an entry for the processing log
#'
#' For steps done outside the package functions (e.g. raster processing or
#' a manual correction), so that they appear in the log, the profile and
#' the metadata like all other steps.
#'
#' @param variable variable or `"*"` for the whole dataset
#' @param step processing step
#' @param method method name (see [method_text()])
#' @param n number of affected values
#' @param details parameters or reason
#' @param actor "automatisch" or the person responsible
#' @return one-row data frame
#' @export
log_entry <- function(variable, step, method, n, details = "", actor = "automatisch") log_row(variable, step, method, n, details, actor)

validation_log <- function(rep, schema) {
  d <- attr(rep, "data"); m <- attr(rep, "mapping")
  log <- rbind(empty_log(), log_row("*", "validate", "validate", nrow(d),
                                    sprintf("Schema %s; %d Fehler, %d Warnungen", schema$name, sum(rep$severity == "error"), sum(rep$severity == "warning"))))
  if (!is.null(m) && nrow(m) && !is.null(m$unit_from)) {
    u <- m[!is.na(m$unit_from) & nzchar(m$unit_from), , drop = FALSE]
    for (i in seq_len(nrow(u))) log <- rbind(log, log_row(u$standard[i], "units", "unit_conversion", sum(!is.na(d[[u$standard[i]]])),
                                                          sprintf("Spalte %s: %s -> %s", u$original[i], u$unit_from[i], schema$columns[[u$standard[i]]]$unit)))
  }
  log
}

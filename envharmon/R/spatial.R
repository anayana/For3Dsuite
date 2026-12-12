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
  notes <- character()
  bad <- !sf::st_is_valid(v); bad[is.na(bad)] <- TRUE
  if (any(bad)) { v <- sf::st_make_valid(v); notes <- c(notes, sprintf("%d Geometrien repariert", sum(bad))) }
  if (is.na(sf::st_crs(v))) notes <- c(notes, "kein Bezugssystem angegeben, bitte pr\u00fcfen")
  else if (sf::st_crs(v)$epsg %in% target) NULL
  else { notes <- c(notes, sprintf("transformiert von %s nach EPSG:%s", sf::st_crs(v)$input, target)); v <- sf::st_transform(v, target) }
  geom <- attr(v, "sf_column")
  nm <- names(v); keep <- nm != geom
  names(v)[keep] <- clean_names(nm[keep])
  attr(v, "notes") <- notes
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
#' @return SpatRaster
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

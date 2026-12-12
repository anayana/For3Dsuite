#' Convert units
#'
#' Supported: temperature (degC, degF, K), length (mm, cm, dm, m),
#' pressure (Pa, hPa, mbar, kPa), speed (m/s, km/h, kn), fraction
#' (fraction, %), radiation (W/m2, kW/m2), mass (g, kg, t).
#'
#' @param x numeric
#' @param from,to unit strings
#' @return numeric
#' @examples
#' convert_units(c(32, 212), "degF", "degC")
#' @export
convert_units <- function(x, from, to) {
  from <- norm_unit(from); to <- norm_unit(to)
  if (identical(from, to)) return(x)
  if (all(c(from, to) %in% c("degC", "degF", "K"))) {
    c_ <- switch(from, degC = x, degF = (x - 32) * 5 / 9, K = x - 273.15)
    return(switch(to, degC = c_, degF = c_ * 9 / 5 + 32, K = c_ + 273.15))
  }
  f <- unit_table()
  if (!(from %in% f$unit) || !(to %in% f$unit)) stop("unknown unit: ", from, " or ", to)
  a <- f[f$unit == from, ]; b <- f[f$unit == to, ]
  if (a$dim != b$dim) stop("incompatible units: ", from, " -> ", to)
  x * a$factor / b$factor
}

norm_unit <- function(u) {
  u <- gsub("[[:space:]]", "", as.character(u), useBytes = TRUE)
  from <- c("\u00b0C", "C", "grad_c", "\u00b0F", "F", "W/m\u00b2", "Wm-2", "kW/m\u00b2", "ms-1", "percent", "pct", "Prozent")
  to <- c("degC", "degC", "degC", "degF", "degF", "W/m2", "W/m2", "kW/m2", "m/s", "%", "%", "%")
  i <- match(byte_key(u), byte_key(from))
  ifelse(is.na(i), u, to[i])
}

unit_table <- function() {
  data.frame(
    unit = c("mm", "cm", "dm", "m", "Pa", "hPa", "mbar", "kPa", "m/s", "km/h", "kn", "fraction", "%", "W/m2", "kW/m2", "g", "kg", "t"),
    factor = c(1e-3, 1e-2, 0.1, 1, 1, 100, 100, 1000, 1, 1 / 3.6, 0.514444, 1, 0.01, 1, 1000, 1e-3, 1, 1000),
    dim = c("L", "L", "L", "L", "P", "P", "P", "P", "V", "V", "V", "F", "F", "R", "R", "M", "M", "M"),
    stringsAsFactors = FALSE)
}

#' Detect scale errors (factor 10, 100, 1000)
#'
#' Compares rolling medians of absolute values before and after each
#' position and reports segments whose level differs by a power of ten,
#' a typical sign of changed units or logger settings.
#'
#' @param s an `eh_series`
#' @param window number of values on each side
#' @param tol tolerance on the log10 ratio
#' @return data frame with start index, end index and factor
#' @export
detect_scale_errors <- function(s, window = 48, tol = 0.15) {
  x <- abs(s$value)
  n <- length(x)
  if (n < 4 * window) return(data.frame(start = integer(), end = integer(), factor = numeric()))
  lvl <- stats::runmed(ifelse(is.na(x), stats::median(x, na.rm = TRUE), x), 2 * (window %/% 2) + 1)
  ref <- stats::median(lvl, na.rm = TRUE)
  r <- log10(pmax(lvl, 1e-9) / max(ref, 1e-9))
  k <- round(r)
  bad <- k != 0 & abs(r - k) < tol & ref > 0
  if (!any(bad)) return(data.frame(start = integer(), end = integer(), factor = numeric()))
  rl <- rle(ifelse(bad, k, 0))
  ends <- cumsum(rl$lengths); starts <- ends - rl$lengths + 1
  sel <- rl$values != 0 & rl$lengths >= window
  data.frame(start = starts[sel], end = ends[sel], factor = 10^rl$values[sel])
}

# compare strings by their bytes, independent of locale and encoding marks
byte_key <- function(x) {
  vapply(as.character(x), function(z) if (is.na(z)) NA_character_ else paste(charToRaw(z), collapse = ""),
         "", USE.NAMES = FALSE)
}

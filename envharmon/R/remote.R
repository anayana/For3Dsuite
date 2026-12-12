#' Fit a cross-calibration between two sensors
#'
#' For values of the same targets measured by two sensors (e.g. Landsat 7
#' and Landsat 8 on near-simultaneous dates, an old and a new climate
#' sensor in parallel operation). Both carry errors, so reduced major axis
#' regression is used instead of ordinary least squares.
#'
#' @param from values of the sensor to be adjusted
#' @param to values of the reference sensor
#' @return list with intercept `a`, slope `b`, `r`, `n` and `rmse`
#' @export
fit_cross_calibration <- function(from, to) {
  ok <- is.finite(from) & is.finite(to)
  x <- from[ok]; y <- to[ok]
  r <- stats::cor(x, y)
  b <- sign(r) * stats::sd(y) / stats::sd(x)
  a <- mean(y) - b * mean(x)
  list(a = a, b = b, r = r, n = sum(ok), rmse = sqrt(mean((y - (a + b * x))^2)))
}

#' Apply a cross-calibration
#' @param x values of the sensor to be adjusted
#' @param cal result of [fit_cross_calibration()] or a list with `a` and `b`
#' @return adjusted values
#' @export
cross_calibrate <- function(x, cal) cal$a + cal$b * x

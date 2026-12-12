#' Correct sensor drift from calibration checks
#'
#' The offset (sensor minus reference) measured at calibration checks is
#' interpolated over time and subtracted. Outside the checks the nearest
#' offset is held constant; no extrapolation of the trend.
#'
#' @param s an `eh_series`
#' @param cal_time POSIXct times of the checks
#' @param cal_offset measured offsets (sensor minus reference) in the unit of `s`
#' @param method `"linear"` or `"spline"` (natural spline between checks)
#' @return corrected series; the applied offset is stored in `attr(s, "drift")`
#' @export
correct_drift <- function(s, cal_time, cal_offset, method = c("linear", "spline")) {
  method <- match.arg(method)
  tc <- as.numeric(cal_time); t <- as.numeric(s$time)
  if (method == "linear" || length(tc) < 3) {
    off <- stats::approx(tc, cal_offset, xout = t, rule = 2)$y
  } else {
    f <- stats::splinefun(tc, cal_offset, method = "natural")
    off <- f(pmin(pmax(t, min(tc)), max(tc)))
  }
  apply_offset(s, off, "drift", paste0("calibration_", method), sprintf("%d checks", length(tc)))
}

#' Estimate and remove slow drift against a reference series
#'
#' The difference to a trusted reference (neighbour station, reference
#' sensor) is averaged per day and smoothed with LOESS. The change of this
#' smooth relative to the anchor period is removed; constant local
#' differences between the sites are kept.
#'
#' @param s an `eh_series`
#' @param ref numeric reference aligned with `s$time`
#' @param span LOESS span (share of the record)
#' @param anchor `"end"` (latest calibration is trusted), `"start"` or a POSIXct time
#' @return corrected series; the estimated drift is stored in `attr(s, "drift")`
#' @export
estimate_drift <- function(s, ref, span = 0.5, anchor = "end") {
  d <- s$value - ref
  day <- as.Date(s$time)
  dm <- tapply(d, day, mean, na.rm = TRUE)
  dd <- as.Date(names(dm)); dm <- as.numeric(dm)
  ok <- is.finite(dm)
  if (sum(ok) < 30) return(add_log(s, "drift", "reference_loess", 0, "too few overlapping days"))
  x <- as.numeric(dd[ok])
  fit <- stats::loess(dm[ok] ~ x, span = span, degree = 1)
  sm <- stats::predict(fit, data.frame(x = as.numeric(day)))
  sm[is.na(sm)] <- stats::approx(x, stats::predict(fit), xout = as.numeric(day[is.na(sm)]), rule = 2)$y
  a <- if (identical(anchor, "end")) max(x) else if (identical(anchor, "start")) min(x) else as.numeric(as.Date(anchor))
  base <- stats::predict(fit, data.frame(x = a))
  if (is.na(base)) base <- stats::approx(x, stats::predict(fit), xout = a, rule = 2)$y
  apply_offset(s, sm - base, "drift", "reference_loess", sprintf("span=%s anchor=%s", span, format(as.Date(a, origin = "1970-01-01"))))
}

apply_offset <- function(s, off, step, method, details) {
  ch <- !is.na(s$value) & abs(off) > 1e-12
  s$value <- s$value - off
  s$flag[ch & s$flag == 0L] <- 3L
  attr(s, "drift") <- off
  add_log(s, step, method, sum(ch), sprintf("%s; offset %.3g to %.3g", details, min(off, na.rm = TRUE), max(off, na.rm = TRUE)))
}

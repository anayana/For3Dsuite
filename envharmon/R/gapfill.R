#' Fill gaps
#'
#' Strategy by gap length:
#' \itemize{
#'   \item up to `max_interp` steps: linear interpolation or spline (flag 4)
#'   \item up to `max_diurnal`: mean diurnal cycle of the surrounding days,
#'     matched to the values at both gap edges (flag 5)
#'   \item up to `max_regression`: regression on a reference series
#'     (neighbour station, tower), fitted in a window around the gap (flag 5)
#' }
#' Longer gaps stay empty. Values before the first or after the last
#' observation are only filled by regression and only if `extrapolate = TRUE`.
#' The column `unc` holds the standard error of filled values where it can
#' be estimated.
#'
#' @param s an `eh_series` on a regular time grid (see [regularize()])
#' @param method `"auto"`, `"linear"`, `"spline"`, `"diurnal"` or `"regression"`
#' @param ref optional reference values aligned with `s$time`
#' @param max_interp longest gap for interpolation (time steps)
#' @param max_diurnal longest gap for the diurnal method (time steps)
#' @param max_regression longest gap for regression (time steps)
#' @param window_days days on each side used for the diurnal cycle and regression
#' @param min_r2 minimum R squared of the regression
#' @param extrapolate fill leading and trailing gaps by regression
#' @return series with filled values
#' @export
fill_gaps <- function(s, method = c("auto", "linear", "spline", "diurnal", "regression"), ref = NULL,
                      max_interp = 3, max_diurnal = 24, max_regression = 24 * 30,
                      window_days = 7, min_r2 = 0.7, extrapolate = FALSE) {
  method <- match.arg(method)
  dt <- time_step(s$time)
  gaps <- find_gaps(s$value)
  if (!nrow(gaps)) return(add_log(s, "gapfill", method, 0, "no gaps"))
  counts <- c(linear = 0, spline = 0, diurnal = 0, regression = 0)
  for (g in seq_len(nrow(gaps))) {
    a <- gaps$start[g]; b <- gaps$end[g]; len <- b - a + 1
    inner <- a > 1 && b < nrow(s)
    m <- method
    if (m == "auto") {
      m <- if (inner && len <= max_interp) "linear"
           else if (!is.null(ref) && len <= max_regression) "regression"
           else if (inner && len <= max_diurnal) "diurnal"
           else "none"
    }
    if (m %in% c("linear", "spline", "diurnal") && !inner) next
    if (m %in% c("linear", "spline") && len > max_interp) next
    if (m == "diurnal" && len > max_diurnal) next
    if (m == "regression" && (is.null(ref) || len > max_regression || (!inner && !extrapolate))) next
    idx <- a:b
    r <- switch(m,
      linear = fill_interp(s, idx, "linear"),
      spline = fill_interp(s, idx, "spline"),
      diurnal = fill_diurnal(s, idx, dt, window_days),
      regression = fill_regression(s, idx, ref, dt, window_days, min_r2),
      none = NULL)
    if (is.null(r)) next
    ok <- !is.na(r$v)
    if (!any(ok)) next
    s$value[idx[ok]] <- r$v[ok]
    s$flag[idx[ok]] <- if (m %in% c("linear", "spline")) 4L else 5L
    s$unc[idx[ok]] <- r$u
    counts[m] <- counts[m] + sum(ok)
  }
  for (k in names(counts)[counts > 0]) s <- add_log(s, "gapfill", k, counts[[k]],
    sprintf("max_interp=%d max_diurnal=%d max_regression=%d window=%dd", max_interp, max_diurnal, max_regression, window_days))
  if (all(counts == 0)) s <- add_log(s, "gapfill", method, 0, "no gap could be filled")
  s
}

find_gaps <- function(x) {
  r <- rle(is.na(x))
  ends <- cumsum(r$lengths); starts <- ends - r$lengths + 1
  data.frame(start = starts[r$values], end = ends[r$values])
}

fill_interp <- function(s, idx, how, window_days = 7) {
  ok <- which(!is.na(s$value))
  t <- as.numeric(s$time)
  if (how == "linear") {
    v <- stats::approx(t[ok], s$value[ok], xout = t[idx])$y
  } else {
    w <- ok[ok >= min(idx) - 12 & ok <= max(idx) + 12]
    if (length(w) < 4) return(NULL)
    v <- stats::splinefun(t[w], s$value[w], method = "fmm")(t[idx])
  }
  n_win <- round(window_days * 86400 / time_step(s$time))
  list(v = v, u = interp_unc(s$value, length(idx), idx, n_win))
}

# Uncertainty of interpolation: the same gap length is cut out at many
# places around the gap, interpolated and compared with the observed values.
interp_unc <- function(x, L, idx, n_win) {
  lo <- max(2, idx[1] - n_win); hi <- min(length(x) - L, idx[length(idx)] + n_win)
  if (hi <= lo) return(NA_real_)
  st <- seq(lo, hi, by = max(1, L))
  w <- seq_len(L) / (L + 1)
  err <- unlist(lapply(st, function(j) {
    k <- j:(j + L - 1); a <- x[j - 1]; b <- x[j + L]
    if (anyNA(c(a, b, x[k]))) return(NULL)
    a + (b - a) * w - x[k]
  }))
  if (length(err) < 10) NA_real_ else sqrt(mean(err^2))
}

fill_diurnal <- function(s, idx, dt, window_days) {
  t <- as.numeric(s$time)
  tod <- round((t %% 86400) / dt)
  win <- which(abs(t - t[idx[1]]) <= window_days * 86400 | abs(t - t[idx[length(idx)]]) <= window_days * 86400)
  win <- win[!is.na(s$value[win])]
  if (length(win) < 86400 / dt) return(NULL)
  prof <- tapply(s$value[win], tod[win], mean)
  p <- as.numeric(prof[as.character(tod[idx])])
  a <- idx[1] - 1; b <- idx[length(idx)] + 1
  ea <- s$value[a] - as.numeric(prof[as.character(tod[a])])
  eb <- s$value[b] - as.numeric(prof[as.character(tod[b])])
  if (anyNA(c(ea, eb))) return(NULL)
  w <- (seq_along(idx)) / (length(idx) + 1)
  res <- s$value[win] - as.numeric(prof[as.character(tod[win])])
  list(v = p + ea + (eb - ea) * w, u = stats::sd(res, na.rm = TRUE))
}

fill_regression <- function(s, idx, ref, dt, window_days, min_r2) {
  t <- as.numeric(s$time)
  w <- which(t >= t[idx[1]] - window_days * 86400 & t <= t[idx[length(idx)]] + window_days * 86400)
  d <- data.frame(y = s$value[w], x = ref[w])
  d <- d[stats::complete.cases(d), ]
  if (nrow(d) < 24) return(NULL)
  fit <- stats::lm(y ~ x, data = d)
  if (summary(fit)$r.squared < min_r2) return(NULL)
  v <- stats::predict(fit, data.frame(x = ref[idx]))
  list(v = as.numeric(v), u = summary(fit)$sigma)
}

#' Put a series on a regular time grid
#'
#' Times are rounded to the grid, duplicates averaged, missing time steps
#' inserted as missing values.
#'
#' @param s an `eh_series`
#' @param by step in seconds or a string like `"10 min"`, `"1 hour"`
#' @return regular series
#' @export
regularize <- function(s, by = NULL) {
  step <- if (is.null(by)) time_step(s$time) else parse_step(by)
  t <- round(as.numeric(s$time) / step) * step
  ok <- !is.na(t)
  agg_v <- tapply(s$value[ok], t[ok], function(z) if (all(is.na(z))) NA_real_ else mean(z, na.rm = TRUE))
  agg_r <- tapply(s$raw[ok], t[ok], function(z) if (all(is.na(z))) NA_real_ else mean(z, na.rm = TRUE))
  agg_f <- tapply(s$flag[ok], t[ok], max)
  dup <- sum(table(t[ok]) > 1)
  grid <- seq(min(t[ok]), max(t[ok]), by = step)
  key <- as.character(grid)
  a <- attr(s, "eh")
  out <- data.frame(time = as.POSIXct(grid, origin = "1970-01-01", tz = "UTC"),
                    value = as.numeric(agg_v[key]), raw = as.numeric(agg_r[key]),
                    flag = as.integer(agg_f[key]), unc = 0)
  out$flag[is.na(out$flag)] <- 9L
  out$flag[is.na(out$value) & out$flag %in% c(0L, 1L, 3L)] <- 9L
  out$unc[is.na(out$value)] <- NA
  attr(out, "eh") <- a
  class(out) <- c("eh_series", "data.frame")
  add_log(out, "time", "regularize", length(grid) - sum(ok) + dup,
          sprintf("step=%ss, %d duplicate times merged, %d missing steps inserted", step, dup, length(grid) - length(agg_v)))
}

parse_step <- function(by) {
  if (is.numeric(by)) return(by)
  m <- regmatches(by, regexec("^\\s*([0-9.]+)\\s*([a-z]+)", tolower(by)))[[1]]
  n <- as.numeric(m[2]); u <- m[3]
  n * switch(substr(u, 1, 3), sec = 1, s = 1, min = 60, hou = 3600, h = 3600, std = 3600, day = 86400, d = 86400, tag = 86400,
             stop("unknown step: ", by))
}

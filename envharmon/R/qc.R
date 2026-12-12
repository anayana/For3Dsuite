#' Quality control tests
#'
#' All tests take an `eh_series` and return it with updated flags and log.
#' Hard limits remove values (flag 2), soft tests only mark them (flag 1).
#'
#' @name qc
#' @param s an `eh_series`
NULL

#' @describeIn qc physical limits; values outside are removed
#' @param min,max limits
#' @export
qc_range <- function(s, min = -Inf, max = Inf) {
  idx <- s$value < min | s$value > max
  idx[is.na(idx)] <- FALSE
  set_bad(s, idx, "qc", "range", sprintf("min=%s max=%s", min, max))
}

#' @describeIn qc isolated spikes (Hampel filter: rolling median and MAD);
#'   beyond `2 * nmad` values are removed, beyond `nmad` marked. With a
#'   reference series (neighbour) a spike counts only if the neighbour does
#'   not show the same short excursion at the same time (real weather
#'   events such as fronts or showers are kept).
#' @param width window length in values (odd)
#' @param nmad threshold in robust standard deviations
#' @param scale_width window length for the robust spread (longer than `width`)
#' @param ref optional reference values aligned with `s$time`
#' @export
qc_spike <- function(s, width = 7, nmad = 6, scale_width = 30 * width, ref = NULL) {
  x <- s$value
  ok <- !is.na(x)
  if (sum(ok) < width) return(add_log(s, "qc", "spike", 0, "too few values"))
  xi <- stats::approx(which(ok), x[ok], xout = seq_along(x), rule = 2)$y
  k <- 2 * (width %/% 2) + 1
  med <- stats::runmed(xi, k, endrule = "median")
  dev <- abs(xi - med)
  # local noise level from second differences (zero on smooth or monotone
  # stretches would make the classic Hampel spread collapse)
  d2 <- abs(c(0, diff(xi, differences = 2), 0)) / sqrt(6)
  k2 <- min(2 * (scale_width %/% 2) + 1, 2 * ((length(xi) - 1) %/% 2) + 1)
  mad <- stats::runmed(d2, k2, endrule = "median") * 1.4826
  floor_mad <- stats::quantile(mad[mad > 0], 0.05, na.rm = TRUE)
  if (!is.finite(floor_mad)) floor_mad <- stats::sd(xi) / 10
  mad <- pmax(mad, floor_mad)
  z <- dev / mad
  z[!ok] <- 0
  det <- sprintf("width=%d nmad=%s", k, 2 * nmad)
  if (!is.null(ref) && sum(is.finite(ref)) >= width) {
    rok <- is.finite(ref)
    ri <- stats::approx(which(rok), ref[rok], xout = seq_along(ref), rule = 2)$y
    dref <- ri - stats::runmed(ri, k, endrule = "median")
    zc <- abs((xi - med) - dref) / mad
    zc[!rok] <- Inf
    z <- pmin(z, zc)
    det <- paste(det, "neighbour-confirmed")
  }
  s <- set_bad(s, z > 2 * nmad, "qc", "spike_bad", det)
  set_suspect(s, z > nmad, "qc", "spike_suspect", sub(paste0("nmad=", 2 * nmad), paste0("nmad=", nmad), det))
}

#' @describeIn qc jumps between consecutive values larger than `max_step`
#' @param max_step largest plausible change per time step
#' @export
qc_step <- function(s, max_step) {
  d <- c(0, abs(diff(s$value)))
  set_suspect(s, !is.na(d) & d > max_step, "qc", "step", sprintf("max_step=%s", max_step))
}

#' @describeIn qc constant values over at least `n` time steps are marked,
#'   from `n_bad` on removed (stuck sensor); values listed in `ignore`
#'   (e.g. 0 for precipitation or night-time radiation) may repeat
#' @param n minimum run length for marking
#' @param n_bad minimum run length for removal
#' @param ignore values that may legitimately repeat
#' @export
qc_persistence <- function(s, n = 6, n_bad = 4 * n, ignore = NULL) {
  x <- s$value
  key <- ifelse(is.na(x), NA, round(x, 6))
  r <- rle(ifelse(is.na(key), -Inf, key))
  valid <- is.finite(r$values) & !(r$values %in% ignore)
  s <- set_bad(s, rep(valid & r$lengths >= n_bad, r$lengths), "qc", "persistence_bad", sprintf("n_bad=%d", n_bad))
  set_suspect(s, rep(valid & r$lengths >= n, r$lengths), "qc", "persistence", sprintf("n=%d", n))
}

#' @describeIn qc values outside the monthly climatological range of the
#'   series itself (quantiles widened by a share of the interquartile range)
#' @param probs quantiles
#' @param widen share of the IQR added on both sides
#' @export
qc_climatology <- function(s, probs = c(0.0005, 0.9995), widen = 0.25) {
  m <- as.integer(format(s$time, "%m", tz = "UTC"))
  idx <- rep(FALSE, nrow(s))
  for (mm in unique(m)) {
    i <- which(m == mm & !is.na(s$value))
    if (length(i) < 50) next
    q <- stats::quantile(s$value[i], c(probs, 0.25, 0.75), names = FALSE)
    w <- widen * (q[4] - q[3])
    idx[i] <- s$value[i] < q[1] - w | s$value[i] > q[2] + w
  }
  set_suspect(s, idx, "qc", "climatology", sprintf("probs=%s widen=%s", paste(probs, collapse = "/"), widen))
}

#' @describeIn qc spatial consistency: robust regression on neighbouring
#'   stations; large residuals are marked
#' @param ref numeric vector or data frame of neighbour values aligned with `s$time`
#' @export
qc_neighbors <- function(s, ref, nmad = 5) {
  ref <- as.data.frame(ref)
  names(ref) <- paste0("r", seq_along(ref))
  d <- cbind(y = s$value, ref)
  ok <- stats::complete.cases(d)
  if (sum(ok) < 30) return(add_log(s, "qc", "neighbors", 0, "too few overlapping values"))
  fit <- MASS::rlm(y ~ ., data = d[ok, , drop = FALSE], maxit = 50)
  res <- rep(NA_real_, nrow(d))
  res[ok] <- stats::residuals(fit)
  sc <- fit$s
  idx <- !is.na(res) & abs(res) > nmad * sc
  set_suspect(s, idx, "qc", "neighbors", sprintf("rlm on %d neighbours, nmad=%s, scale=%.3g", ncol(ref), nmad, sc))
}

#' Check consistency rules between variables of a table
#'
#' @param df data frame
#' @param rules character vector of R expressions that must be `TRUE`,
#'   e.g. `"tmin <= tmax"`
#' @return data frame with row and violated rule
#' @export
qc_consistency <- function(df, rules) {
  out <- lapply(rules, function(r) {
    v <- tryCatch(eval(parse(text = r)[[1]], df, baseenv()), error = function(e) rep(NA, nrow(df)))
    bad <- which(!is.na(v) & !v)
    if (length(bad)) data.frame(row = bad, rule = r, stringsAsFactors = FALSE) else NULL
  })
  res <- do.call(rbind, out)
  if (is.null(res)) data.frame(row = integer(), rule = character()) else res
}

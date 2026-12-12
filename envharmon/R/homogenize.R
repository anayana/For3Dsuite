#' Standard normal homogeneity test (SNHT, Alexandersson 1986)
#'
#' @param x numeric series (e.g. monthly differences to a reference)
#' @param nsim number of simulations for the p-value
#' @return list with position `k` (last value before the break), statistic `T0` and `p`
#' @export
snht_test <- function(x, nsim = 499) {
  x <- x[is.finite(x)]
  n <- length(x)
  if (n < 10) return(list(k = NA_integer_, T0 = NA_real_, p = NA_real_))
  stat <- function(v) {
    z <- (v - mean(v)) / stats::sd(v)
    cs <- cumsum(z); k <- seq_len(n - 1)
    Tk <- k * (cs[k] / k)^2 + (n - k) * ((cs[n] - cs[k]) / (n - k))^2
    c(max(Tk), which.max(Tk))
  }
  o <- stat(x)
  sims <- replicate(nsim, stat(stats::rnorm(n))[1])
  list(k = as.integer(o[2]), T0 = o[1], p = (sum(sims >= o[1]) + 1) / (nsim + 1))
}

#' Pettitt change point test
#'
#' @param x numeric series
#' @return list with position `k`, statistic `K` and approximate `p`
#' @export
pettitt_test <- function(x) {
  x <- x[is.finite(x)]
  n <- length(x)
  if (n < 10) return(list(k = NA_integer_, K = NA_real_, p = NA_real_))
  r <- rank(x)
  U <- 2 * cumsum(r) - seq_len(n) * (n + 1)
  U <- U[-n]
  K <- max(abs(U))
  list(k = which.max(abs(U)), K = K, p = min(1, 2 * exp(-6 * K^2 / (n^3 + n^2))))
}

#' Detect breaks (inhomogeneities) in a series
#'
#' Works on monthly means of the difference to a reference series when one
#' is given (relative homogenisation, preferred), otherwise on monthly
#' anomalies of the series itself. Several breaks are found by binary
#' segmentation.
#'
#' @param s an `eh_series`
#' @param ref optional reference values aligned with `s$time`
#' @param test `"snht"` or `"pettitt"`
#' @param alpha significance level
#' @param min_seg minimum segment length in months
#' @param max_breaks maximum number of breaks
#' @param min_cover minimum share of valid values for a month to count
#' @return data frame with break time (first time of the new segment), statistic, p and shift
#' @export
detect_breaks <- function(s, ref = NULL, test = c("snht", "pettitt"), alpha = 0.05,
                          min_seg = 12, max_breaks = 5, min_cover = 0.7) {
  test <- match.arg(test)
  mon <- monthly_series(s, ref, min_cover)
  y <- mon$y
  found <- list()
  segs <- list(seq_along(y))
  while (length(found) < max_breaks && length(segs)) {
    seg <- segs[[1]]; segs <- segs[-1]
    v <- y[seg]; ok <- is.finite(v)
    if (sum(ok) < 2 * min_seg) next
    idx <- seg[ok]
    r <- if (test == "snht") snht_test(y[idx]) else pettitt_test(y[idx])
    if (is.na(r$p) || r$p > alpha) next
    k <- r$k
    if (k < min_seg || (length(idx) - k) < min_seg) next
    pos <- idx[k]
    shift <- mean(y[idx[(k + 1):length(idx)]]) - mean(y[idx[1:k]])
    found[[length(found) + 1]] <- data.frame(month = mon$month[pos + 1], stat = if (test == "snht") r$T0 else r$K, p = r$p, shift = shift)
    segs <- c(segs, list(seg[seg <= pos]), list(seg[seg > pos]))
  }
  if (!length(found)) return(data.frame(time = as.POSIXct(character(), tz = "UTC"), stat = numeric(), p = numeric(), shift = numeric()))
  b <- do.call(rbind, found)
  b <- b[order(b$month), ]
  data.frame(time = as.POSIXct(paste0(b$month, "-01"), tz = "UTC"), stat = b$stat, p = b$p, shift = b$shift)
}

monthly_series <- function(s, ref, min_cover) {
  v <- if (is.null(ref)) s$value else s$value - ref
  m <- format(s$time, "%Y-%m", tz = "UTC")
  cover <- tapply(!is.na(v), m, mean)
  y <- tapply(v, m, mean, na.rm = TRUE)
  y[cover < min_cover] <- NA
  months <- names(y); y <- as.numeric(y)
  if (is.null(ref)) {
    mm <- substr(months, 6, 7)
    clim <- tapply(y, mm, mean, na.rm = TRUE)
    y <- y - clim[mm]
  }
  list(month = months, y = as.numeric(y))
}

#' Adjust breaks
#'
#' Earlier segments are adjusted to the latest one (the current sensor and
#' site are taken as reference). With a reference series the shift comes
#' from the difference series; `"quantile"` adjusts by deciles of that
#' difference and keeps changes in the distribution.
#'
#' @param s an `eh_series`
#' @param breaks times of breaks, e.g. `detect_breaks(s, ref)$time`
#' @param ref optional reference aligned with `s$time`
#' @param method `"mean"` or `"quantile"`
#' @return adjusted series
#' @export
adjust_breaks <- function(s, breaks, ref = NULL, method = c("mean", "quantile")) {
  method <- match.arg(method)
  if (!length(breaks)) return(add_log(s, "homogenisation", "adjust", 0, "no breaks"))
  b <- sort(as.numeric(breaks))
  seg <- findInterval(as.numeric(s$time), b) + 1
  last <- max(seg)
  d <- if (is.null(ref)) s$value else s$value - ref
  ia <- seg == last & is.finite(d)
  n <- 0
  for (g in seq_len(last - 1)) {
    i <- seg == g
    ig <- i & is.finite(d)
    if (sum(ig) < 10 || sum(ia) < 10) next
    if (method == "mean" || is.null(ref)) {
      sh <- mean(d[ig]) - mean(d[ia])
      adj <- rep(sh, sum(i))
    } else {
      pr <- seq(0.05, 0.95, by = 0.1)
      qs <- stats::quantile(d[ig], pr, names = FALSE); qa <- stats::quantile(d[ia], pr, names = FALSE)
      adj <- stats::approx(qs, qs - qa, xout = d[i], rule = 2, ties = mean)$y
      adj[is.na(adj)] <- mean(d[ig]) - mean(d[ia])
    }
    ch <- i & !is.na(s$value)
    s$value[i] <- s$value[i] - adj
    s$flag[ch & s$flag == 0L] <- 3L
    n <- n + sum(ch)
  }
  add_log(s, "homogenisation", paste0("adjust_", method), n,
          paste("breaks:", paste(format(as.POSIXct(b, origin = "1970-01-01", tz = "UTC"), "%Y-%m-%d"), collapse = ", ")))
}

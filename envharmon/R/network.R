#' Read monthly series in the HOME benchmark format
#'
#' One file per station; each line holds a year and twelve monthly values,
#' missing values are `-999.9`. This is the format of the COST HOME
#' benchmark (Venema et al. 2012) and of the MULTITEST benchmark
#' (Domonkos et al., Zenodo record 4421765).
#'
#' @param files file paths, one per station
#' @param missing missing value code
#' @return list with `time` (POSIXct, first day of month, UTC) and
#'   `values` (matrix, rows = months, columns = stations)
#' @export
read_home <- function(files, missing = -999.9) {
  rd <- lapply(files, function(f) {
    m <- as.matrix(utils::read.table(f))
    if (ncol(m) != 13) stop("not in HOME format (year + 12 values): ", f)
    m
  })
  y0 <- min(vapply(rd, function(m) min(m[, 1]), 0))
  y1 <- max(vapply(rd, function(m) max(m[, 1]), 0))
  yrs <- y0:y1
  V <- matrix(NA_real_, 12 * length(yrs), length(files))
  for (j in seq_along(rd)) {
    m <- rd[[j]]
    idx <- rep(m[, 1] - y0, each = 12) * 12 + rep(1:12, nrow(m))
    v <- as.vector(t(m[, -1]))
    v[!is.finite(v) | abs(v - missing) < 0.05] <- NA
    V[idx, j] <- v
  }
  colnames(V) <- sub("\\.txt$", "", basename(files))
  time <- as.POSIXct(sprintf("%d-%02d-01", rep(yrs, each = 12), rep(1:12, length(yrs))), tz = "UTC")
  list(time = time, values = V)
}

#' Homogenise a station network (relative homogenisation)
#'
#' Breaks are searched in the difference of each station to a reference
#' built from its best correlated neighbours, so that the common climate
#' signal cancels out. Two methods are available:
#'
#' \describe{
#'   \item{`"envharmon"`}{built-in, fully automatic. Reference: weighted
#'   mean (weights r^2) of the `nref` neighbours with the highest
#'   correlation of the first differences of annual anomalies. Detection:
#'   binary segmentation with a bivariate SNHT on the annual mean and the
#'   summer-minus-winter difference of the station-minus-reference series
#'   (critical values by simulation), break month refined on the monthly
#'   differences, repeated in `rounds` with the network adjusted so far.
#'   Adjustment: joint two-factor ANOVA model of the whole network
#'   (climate signal per time step + one level per station segment, after
#'   Caussinus and Mestre 2004, as used in HOMER), separately per calendar
#'   month and smoothed by one harmonic (`seasonal = TRUE`). Optionally,
#'   single outliers against the reference are replaced afterwards.}
#'   \item{`"climatol"`}{calls [climatol::homogen()] (Guijarro, GPL >= 3,
#'   package `climatol` must be installed) on the monthly values and
#'   reads back homogenised series, breaks and filled values. Needs station
#'   coordinates.}
#' }
#'
#' @param x matrix of monthly values (rows = months, columns = stations,
#'   column names = station codes) or a named list of `eh_series` of the
#'   same variable (any time step; break detection uses monthly means, the
#'   monthly adjustments are applied to every value of the month)
#' @param time POSIXct of the rows when `x` is a matrix
#' @param method `"envharmon"` or `"climatol"`
#' @param coords data frame with one row per station and columns `lon`,
#'   `lat`, `alt` (required for `"climatol"`)
#' @param alpha significance level of the break test
#' @param nref number of reference stations
#' @param min_years minimum segment length in years
#' @param rounds maximum number of detection rounds
#' @param seasonal adjust per calendar month (smoothed) instead of one
#'   value per segment
#' @param outliers replace single outliers against the reference
#' @param ... further arguments for [climatol::homogen()]
#' @return For a matrix: list with `values` (homogenised matrix), `breaks`
#'   (station, time, shift), `changed` (logical matrix of adjusted
#'   values), `filled` (logical matrix of values filled by the method),
#'   `method` and `log`. For a list of series: the list of `eh_series`
#'   with the adjustments applied (flag 3, filled months are not
#'   invented at sub-monthly resolution), one log entry and one event per
#'   break each, and the break table as attribute `"breaks"`.
#' @references
#' Venema, V. et al. (2012) Benchmarking homogenization algorithms for
#' monthly data. Climate of the Past 8, 89-115.
#'
#' Caussinus, H. and Mestre, O. (2004) Detection and correction of
#' artificial shifts in climate series. Journal of the Royal Statistical
#' Society C 53, 405-425.
#'
#' Mestre, O. et al. (2013) HOMER: a homogenization software - methods
#' and applications. Idojaras 117, 47-67.
#'
#' Guijarro, J. A. (2018) Homogenization of climatic series with
#' Climatol. Version 3.1.1.
#' @export
homogenize_network <- function(x, time = NULL, method = c("envharmon", "climatol"), coords = NULL,
                               alpha = 0.01, nref = 5, min_years = 3, rounds = 3,
                               seasonal = TRUE, outliers = TRUE, ...) {
  method <- match.arg(method)
  is_list <- is.list(x) && !is.data.frame(x) && all(vapply(x, inherits, TRUE, "eh_series"))
  if (is_list) {
    mm <- series_to_monthly(x)
    M <- mm$values; time <- mm$time
  } else {
    M <- as.matrix(x)
    if (is.null(time) || length(time) != nrow(M)) stop("'time' must give the month of each row of 'x'")
    time <- as.POSIXct(time, tz = "UTC")
  }
  if (is.null(colnames(M))) colnames(M) <- sprintf("S%02d", seq_len(ncol(M)))
  if (ncol(M) < 3) stop("a network needs at least 3 stations")
  res <- if (method == "envharmon") {
    network_core(M, time, alpha = alpha, nref = nref, min_years = min_years, rounds = rounds,
                 seasonal = seasonal, outliers = outliers)
  } else {
    homogenize_climatol(M, time, coords, ...)
  }
  res$log <- network_log(res, colnames(M))
  if (!is_list) return(res)
  apply_network(x, res, mm)
}

## ---- built-in method -------------------------------------------------------

network_core <- function(M, time, alpha = 0.05, nref = 5, min_years = 3, rounds = 3,
                         seasonal = TRUE, outliers = TRUE, min_r = 0.3) {
  nt <- nrow(M); ns <- ncol(M)
  mon <- as.integer(format(time, "%m", tz = "UTC"))
  yr <- as.integer(format(time, "%Y", tz = "UTC"))
  clim <- apply(M, 2, function(v) tapply(v, factor(mon, 1:12), mean, na.rm = TRUE))
  clim[!is.finite(clim)] <- 0
  A <- M - clim[mon, , drop = FALSE]
  fy <- factor(yr)
  brk <- replicate(ns, integer(), simplify = FALSE)
  adj <- matrix(0, nt, ns)
  for (r in seq_len(rounds)) {
    W <- A - adj
    R <- network_cor(W, fy)
    new <- 0L
    for (j in seq_len(ns)) {
      dm <- W[, j] - reference(W, R, j, nref, min_r)
      if (sum(is.finite(dm)) < 24 * min_years) next
      found <- binseg_snht(detection_matrix(dm, fy, mon), alpha, min_years)
      for (k in found) {
        pos <- refine_month(dm, yr, as.integer(levels(fy)[k]), brk[[j]])
        if (length(brk[[j]]) && min(abs(brk[[j]] - pos)) < 12 * min_years) next
        brk[[j]] <- sort(c(brk[[j]], pos)); new <- new + 1L
      }
    }
    if (new == 0L) break
    adj <- anova_adjust(A, brk, mon, seasonal)
  }
  H <- M - adj
  out <- matrix(FALSE, nt, ns)
  if (outliers) {
    W <- A - adj
    R <- network_cor(W, fy)
    for (j in seq_len(ns)) {
      res <- W[, j] - reference(W, R, j, nref, min_r)
      if (sum(is.finite(res)) < 36) next
      res <- res - stats::ave(res, mon, FUN = function(v) stats::median(v, na.rm = TRUE))
      s <- stats::mad(res, na.rm = TRUE)
      if (!is.finite(s) || s == 0) next
      o <- is.finite(res) & abs(res) > 5 * s
      H[o, j] <- H[o, j] - res[o]
      out[, j] <- o
    }
  }
  breaks <- break_table(brk, colnames(M), time, adj)
  list(values = H, breaks = breaks, changed = (adj != 0 & is.finite(M)) | out, filled = out,
       outliers = out, method = "network_anova",
       settings = sprintf("alpha=%s, nref=%d, min_years=%d, rounds=%d, seasonal=%s, outliers=%s",
                          alpha, nref, min_years, rounds, seasonal, outliers))
}

network_cor <- function(W, fy) {
  Y <- apply(W, 2, function(v) annual_mean(v, fy))
  R <- suppressWarnings(stats::cor(diff(Y), use = "pairwise.complete.obs"))
  diag(R) <- NA
  R
}

annual_mean <- function(v, fy, min_months = 10) {
  n <- tapply(is.finite(v), fy, sum)
  m <- tapply(v, fy, mean, na.rm = TRUE)
  m[n < min_months] <- NA
  as.numeric(m)
}

reference <- function(W, R, j, nref, min_r) {
  r <- R[j, ]
  nb <- order(-r, na.last = NA)
  nb <- nb[r[nb] > min_r]
  nb <- utils::head(nb, nref)
  if (!length(nb)) return(rep(NA_real_, nrow(W)))
  X <- W[, nb, drop = FALSE]
  w <- matrix(r[nb]^2, nrow(X), ncol(X), byrow = TRUE)
  w[!is.finite(X)] <- 0
  sw <- rowSums(w)
  out <- rowSums(ifelse(is.finite(X), X, 0) * w) / sw
  out[sw == 0] <- NA
  out
}

detection_matrix <- function(dm, fy, mon) {
  summer <- mon %in% 4:9
  a <- annual_mean(dm, fy)
  s <- annual_mean(ifelse(summer, dm, NA), fy, 5) - annual_mean(ifelse(summer, NA, dm), fy, 5)
  cbind(a, s)
}

snht_stat <- function(Z, min_len) {
  n <- nrow(Z)
  k <- min_len:(n - min_len)
  Tk <- 0
  for (c in seq_len(ncol(Z))) {
    z <- Z[, c]
    sz <- stats::sd(z)
    if (!is.finite(sz) || sz == 0) next
    z <- (z - mean(z)) / sz
    cs <- cumsum(z)
    Tk <- Tk + k * (cs[k] / k)^2 + (n - k) * ((cs[n] - cs[k]) / (n - k))^2
  }
  Tk
}

eh_cache <- new.env(parent = emptyenv())

snht_crit <- function(n, p, alpha, min_len, nsim = 2000) {
  key <- paste(n, p, alpha, min_len)
  if (!is.null(eh_cache[[key]])) return(eh_cache[[key]])
  seed <- if (exists(".Random.seed", envir = globalenv())) get(".Random.seed", envir = globalenv()) else NULL
  on.exit(if (!is.null(seed)) assign(".Random.seed", seed, envir = globalenv()))
  set.seed(n * 1000 + min_len)
  sims <- replicate(nsim, max(snht_stat(matrix(stats::rnorm(n * p), n, p), min_len)))
  eh_cache[[key]] <- as.numeric(stats::quantile(sims, 1 - alpha))
  eh_cache[[key]]
}

binseg_snht <- function(Y, alpha, min_len) {
  Y <- as.matrix(Y)
  ok <- rowSums(!is.finite(Y)) == 0
  out <- integer()
  segs <- list(which(ok))
  while (length(segs)) {
    idx <- segs[[1]]; segs <- segs[-1]
    n <- length(idx)
    if (n < 2 * min_len + 1) next
    Tk <- snht_stat(Y[idx, , drop = FALSE], min_len)
    if (!length(Tk) || all(Tk == 0)) next
    i <- which.max(Tk)
    if (Tk[i] < snht_crit(n, ncol(Y), alpha, min_len)) next
    kk <- (min_len:(n - min_len))[i]
    out <- c(out, idx[kk + 1])
    segs <- c(segs, list(idx[seq_len(kk)]), list(idx[(kk + 1):n]))
  }
  sort(out)
}

refine_month <- function(dm, yr, year, existing, span = 60) {
  nt <- length(dm)
  p0 <- which(yr == year)[1]
  lo <- max(c(1, existing[existing < p0]), p0 - span)
  hi <- min(c(nt + 1, existing[existing > p0]), p0 + span) - 1
  cand <- which(yr %in% c(year - 1, year))
  cand <- cand[cand > lo + 11 & cand <= hi - 11]
  if (!length(cand)) return(p0)
  seg <- lo:hi
  v <- dm[seg]
  v <- v - stats::ave(v, (seg - 1) %% 12, FUN = function(z) mean(z, na.rm = TRUE))
  ok <- is.finite(v)
  score <- vapply(cand, function(p) {
    a <- v[seg < p & ok]; b <- v[seg >= p & ok]
    if (length(a) < 6 || length(b) < 6) return(-Inf)
    length(a) * mean(a)^2 + length(b) * mean(b)^2
  }, 0)
  if (all(!is.finite(score))) return(p0)
  cand[which.max(score)]
}

anova_adjust <- function(A, brk, mon, seasonal, iter = 50, tol = 1e-4) {
  nt <- nrow(A); ns <- ncol(A)
  S <- vapply(seq_len(ns), function(j) findInterval(seq_len(nt), brk[[j]]) + 1L, integer(nt))
  S <- matrix(S, nt, ns)
  fit <- function(rows) {
    Ar <- A[rows, , drop = FALSE]; Sr <- S[rows, , drop = FALSE]
    B <- matrix(0, length(rows), ns)
    beta <- vector("list", ns)
    for (it in seq_len(iter)) {
      mu <- rowMeans(Ar - B, na.rm = TRUE)
      mu[!is.finite(mu)] <- NA
      B_old <- B
      for (j in seq_len(ns)) {
        b <- tapply(Ar[, j] - mu, factor(Sr[, j], seq_len(max(S[, j]))), mean, na.rm = TRUE)
        b[!is.finite(b)] <- NA
        beta[[j]] <- as.numeric(b)
        bj <- beta[[j]][Sr[, j]]; bj[is.na(bj)] <- 0
        B[, j] <- bj
      }
      if (max(abs(B - B_old)) < tol) break
    }
    beta
  }
  adj <- matrix(0, nt, ns)
  if (!seasonal) {
    beta <- fit(seq_len(nt))
    for (j in seq_len(ns)) {
      b <- beta[[j]]; last <- length(b)
      d <- b - b[last]; d[!is.finite(d)] <- 0
      adj[, j] <- d[S[, j]]
    }
    return(adj)
  }
  bm <- lapply(1:12, function(m) fit(which(mon == m)))
  for (j in seq_len(ns)) {
    nseg <- max(S[, j])
    if (nseg < 2) next
    D <- vapply(1:12, function(m) {
      b <- bm[[m]][[j]]
      length(b) <- nseg
      b - b[nseg]
    }, numeric(nseg))
    D <- matrix(D, nseg, 12)
    D <- t(apply(D, 1, harmonic_smooth))
    D[!is.finite(D)] <- 0
    adj[, j] <- D[cbind(S[, j], mon)]
  }
  adj
}

harmonic_smooth <- function(b) {
  m <- 1:12
  ok <- is.finite(b)
  if (sum(ok) < 6) return(rep(if (any(ok)) mean(b[ok]) else 0, 12))
  X <- cbind(1, sin(2 * pi * m / 12), cos(2 * pi * m / 12))
  as.numeric(X %*% stats::lm.fit(X[ok, , drop = FALSE], b[ok])$coefficients)
}

break_table <- function(brk, codes, time, adj) {
  rows <- lapply(seq_along(brk), function(j) {
    if (!length(brk[[j]])) return(NULL)
    sh <- vapply(brk[[j]], function(p) {
      a <- adj[max(1, p - 12):(p - 1), j]; b <- adj[p:min(nrow(adj), p + 11), j]
      mean(a) - mean(b)
    }, 0)
    data.frame(station = codes[j], time = time[brk[[j]]], shift = -sh, stringsAsFactors = FALSE)
  })
  rows <- rows[!vapply(rows, is.null, TRUE)]
  if (!length(rows)) return(data.frame(station = character(), time = as.POSIXct(character(), tz = "UTC"),
                                       shift = numeric(), stringsAsFactors = FALSE))
  do.call(rbind, rows)
}

## ---- climatol ---------------------------------------------------------------

#' Homogenise a network with climatol
#'
#' Writes the climatol input files (`.dat`, `.est`) to a working folder,
#' runs [climatol::homogen()] and reads back the homogenised series of the
#' original stations (latest fragment, reconstructed over the whole
#' period), the breaks and which values were filled. Usually called
#' through [homogenize_network()] with `method = "climatol"`.
#'
#' @param M matrix of monthly values (rows = months, columns = stations)
#' @param time POSIXct of the rows
#' @param coords data frame with `lon`, `lat`, `alt` per station
#' @param varcli short variable name used in the climatol file names
#' @param dir working folder; a temporary one when `NULL`. All climatol
#'   outputs (log, break and outlier lists) stay there.
#' @param ... further arguments for [climatol::homogen()], e.g. `std`,
#'   `inht`, `dz.max`
#' @return list as described in [homogenize_network()]
#' @export
homogenize_climatol <- function(M, time, coords, varcli = "tm", dir = NULL, ...) {
  if (!requireNamespace("climatol", quietly = TRUE)) stop("package 'climatol' is needed: install.packages(\"climatol\")")
  if (is.null(coords)) stop("climatol needs station coordinates (lon, lat, alt)")
  coords <- as.data.frame(coords)
  names(coords) <- tolower(names(coords))
  if (!all(c("lon", "lat") %in% names(coords))) stop("coords needs columns lon and lat (and alt)")
  if (is.null(coords$alt)) coords$alt <- 0
  if (nrow(coords) != ncol(M)) stop("one row of coords per station needed")
  M <- as.matrix(M)
  if (is.null(colnames(M))) colnames(M) <- sprintf("S%02d", seq_len(ncol(M)))
  codes <- make.names(colnames(M), unique = TRUE)
  yr <- as.integer(format(time, "%Y", tz = "UTC")); mon <- as.integer(format(time, "%m", tz = "UTC"))
  y0 <- min(yr); y1 <- max(yr)
  idx <- (yr - y0) * 12 + mon
  G <- matrix(NA_real_, 12 * (y1 - y0 + 1), ncol(M))
  G[idx, ] <- M
  if (is.null(dir)) dir <- tempfile("climatol")
  dir.create(dir, showWarnings = FALSE, recursive = TRUE)
  base <- sprintf("%s_%d-%d", varcli, y0, y1)
  utils::write.table(data.frame(coords$lon, coords$lat, coords$alt, codes, codes),
                     file.path(dir, paste0(base, ".est")), row.names = FALSE, col.names = FALSE)
  write(as.vector(G), file.path(dir, paste0(base, ".dat")), ncolumns = 12)
  old <- setwd(dir); on.exit(setwd(old), add = TRUE)
  args <- utils::modifyList(list(varcli = varcli, anyi = y0, anyf = y1, graphics = FALSE, verb = FALSE), list(...))
  zz <- file(nullfile(), open = "w")
  sink(zz, type = "message")
  n_out <- sink.number()
  ok <- tryCatch({
    suppressMessages(suppressWarnings(do.call(climatol::homogen, args)))
    TRUE
  }, error = function(e) e, finally = {
    while (sink.number() > n_out) sink()
    if (sink.number(type = "message") != 2L) sink(type = "message")
    close(zz)
  })
  if (!isTRUE(ok)) stop("climatol::homogen failed: ", conditionMessage(ok))
  e <- new.env()
  load(paste0(base, ".rda"), envir = e)
  H <- e$dah[idx, seq_len(e$nei), drop = FALSE]
  colnames(H) <- colnames(M)
  bf <- paste0(base, "_brk.csv")
  b <- if (file.exists(bf)) utils::read.csv(bf, stringsAsFactors = FALSE) else data.frame()
  if (nrow(b)) {
    j <- match(b$Code, codes)
    bt <- as.POSIXct(substr(b$Date, 1, 10), tz = "UTC")
    adj <- H - M
    sh <- vapply(seq_len(nrow(b)), function(i) {
      p <- which(time >= bt[i])[1]
      if (is.na(p) || p < 2) return(NA_real_)
      a <- adj[max(1, p - 12):(p - 1), j[i]]; c <- adj[p:min(nrow(adj), p + 11), j[i]]
      mean(c, na.rm = TRUE) - mean(a, na.rm = TRUE)
    }, 0)
    breaks <- data.frame(station = colnames(M)[j], time = bt, shift = sh, stat = b$SNHT, stringsAsFactors = FALSE)
  } else {
    breaks <- data.frame(station = character(), time = as.POSIXct(character(), tz = "UTC"),
                         shift = numeric(), stat = numeric(), stringsAsFactors = FALSE)
  }
  filled <- is.na(M) & is.finite(H)
  changed <- is.finite(M) & is.finite(H) & abs(H - M) > 1e-9
  list(values = H, breaks = breaks, changed = changed, filled = filled, method = "climatol",
       settings = paste0("climatol ", utils::packageVersion("climatol"),
                         if (length(list(...))) paste0(", ", paste(names(list(...)), unlist(list(...)), sep = "=", collapse = ", "))),
       dir = dir)
}

## ---- log and series -----------------------------------------------------------

network_log <- function(res, codes) {
  rows <- lapply(codes, function(cd) {
    j <- match(cd, codes)
    b <- res$breaks[res$breaks$station == cd, , drop = FALSE]
    det <- if (nrow(b)) paste0("Br\u00fcche: ", paste(format(b$time, "%Y-%m"), sprintf("(%+.2f)", b$shift), collapse = ", ")) else "keine Br\u00fcche"
    rbind(log_row(cd, "homogenisation", res$method, sum(res$changed[, j] & !res$filled[, j]),
                  paste0(det, "; ", res$settings)),
          if (any(res$filled[, j])) log_row(cd, "homogenisation", paste0(res$method, "_fill"), sum(res$filled[, j]), res$settings))
  })
  do.call(rbind, rows)
}

series_to_monthly <- function(x) {
  months <- lapply(x, function(s) format(s$time, "%Y-%m", tz = "UTC"))
  all_m <- sort(unique(unlist(months)))
  r <- range(as.Date(paste0(all_m, "-01")))
  grid <- format(seq(r[1], r[2], by = "month"), "%Y-%m")
  V <- vapply(seq_along(x), function(i) {
    v <- x[[i]]$value; m <- months[[i]]
    cover <- tapply(!is.na(v), m, mean)
    mm <- tapply(v, m, mean, na.rm = TRUE)
    mm[cover < 0.7] <- NA
    out <- rep(NA_real_, length(grid)); out[match(names(mm), grid)] <- mm
    out
  }, numeric(length(grid)))
  V <- matrix(V, length(grid))
  colnames(V) <- if (is.null(names(x))) vapply(x, function(s) attr(s, "eh")$name, "") else names(x)
  list(values = V, time = as.POSIXct(paste0(grid, "-01"), tz = "UTC"), grid = grid, months = months)
}

apply_network <- function(x, res, mm) {
  adj <- res$values - mm$values
  for (i in seq_along(x)) {
    s <- x[[i]]
    k <- match(mm$months[[i]], mm$grid)
    a <- adj[k, i]
    a[!is.finite(a)] <- 0
    ch <- is.finite(s$value) & abs(a) > 1e-9
    s$value[ch] <- s$value[ch] + a[ch]
    s$flag[ch & s$flag == 0L] <- 3L
    lg <- res$log[res$log$variable == colnames(mm$values)[i], , drop = FALSE]
    if (nrow(lg)) {
      lg$n[1] <- sum(ch)
      lg$variable <- attr(s, "eh")$name
      attr(s, "eh")$log <- rbind(attr(s, "eh")$log, lg[1, , drop = FALSE])
    }
    b <- res$breaks[res$breaks$station == colnames(mm$values)[i], , drop = FALSE]
    for (r in seq_len(nrow(b))) s <- add_event(s, b$time[r], sprintf("Bruch (Netz, %+.2f)", b$shift[r]))
    x[[i]] <- s
  }
  attr(x, "breaks") <- res$breaks
  x
}

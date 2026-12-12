#' Scores of a homogenisation against the known truth
#'
#' Error measures of the COST HOME benchmark (Venema et al. 2012): centred
#' root mean square error (CRMSE) of the monthly and annual station
#' series and of the annual network mean, and the error of the linear
#' trend (K per 100 years) of the station series and of the network mean.
#' Only months with a value in the inhomogeneous data are compared, so
#' that filling gaps neither helps nor hurts a method.
#'
#' @param homog matrix of homogenised monthly values (months x stations)
#' @param truth matrix of the true (clean) values
#' @param time POSIXct of the rows
#' @param raw matrix of the inhomogeneous input (defines which months count)
#' @return list with `station` (one row per station) and `network` (one row)
#' @export
benchmark_metrics <- function(homog, truth, time, raw = NULL) {
  homog <- as.matrix(homog); truth <- as.matrix(truth)
  ok <- is.finite(homog) & is.finite(truth)
  if (!is.null(raw)) ok <- ok & is.finite(as.matrix(raw))
  fy <- factor(format(time, "%Y", tz = "UTC"))
  yrs <- as.numeric(levels(fy))
  E <- ifelse(ok, homog - truth, NA)
  EA <- apply(E, 2, function(e) annual_mean(e, fy))
  HA <- apply(ifelse(ok, homog, NA), 2, function(v) annual_mean(v, fy))
  TA <- apply(ifelse(ok, truth, NA), 2, function(v) annual_mean(v, fy))
  EA <- matrix(EA, length(yrs)); HA <- matrix(HA, length(yrs)); TA <- matrix(TA, length(yrs))
  crmse <- function(e) { e <- e[is.finite(e)]; if (length(e) < 2) NA_real_ else sqrt(mean((e - mean(e))^2)) }
  slope <- function(y) { ok <- is.finite(y); if (sum(ok) < 5) NA_real_ else 100 * stats::coef(stats::lm.fit(cbind(1, yrs[ok]), y[ok]))[2] }
  st <- data.frame(station = if (is.null(colnames(homog))) seq_len(ncol(homog)) else colnames(homog),
                   crmse_month = apply(E, 2, function(e) crmse(e - stats::ave(e, as.integer(format(time, "%m", tz = "UTC")), FUN = function(z) mean(z, na.rm = TRUE)))),
                   crmse_year = apply(EA, 2, crmse),
                   trend_error = vapply(seq_len(ncol(HA)), function(j) slope(HA[, j]) - slope(TA[, j]), 0),
                   stringsAsFactors = FALSE)
  net <- rowMeans(EA, na.rm = TRUE); net[!is.finite(net)] <- NA
  list(station = st,
       network = data.frame(crmse_month = mean(st$crmse_month, na.rm = TRUE),
                            crmse_year = mean(st$crmse_year, na.rm = TRUE),
                            trend_error = mean(abs(st$trend_error), na.rm = TRUE),
                            crmse_net = crmse(net), trend_error_net = slope(net)))
}

#' Inserted breaks of a benchmark network
#'
#' The inhomogeneity of a station is the difference between the
#' inhomogeneous and the clean series. Inside a homogeneous segment it
#' repeats from year to year (it may have a seasonal cycle), so a break
#' shows as a change of the value against the same month of the year
#' before that lasts for most of the following twelve months. Single
#' outliers and slow drifts are not counted as breaks.
#'
#' @param raw,truth matrices (months x stations)
#' @param time POSIXct of the rows
#' @param min_size minimum mean absolute change (K) over the twelve months
#' @return data frame with station, time and size of each break
#' @export
true_breaks <- function(raw, truth, time, min_size = 0.2) {
  D <- as.matrix(raw) - as.matrix(truth)
  nt <- nrow(D)
  rows <- lapply(seq_len(ncol(D)), function(j) {
    d <- D[, j]
    d12 <- c(rep(NA, 12), d[13:nt] - d[1:(nt - 12)])
    big <- is.finite(d12) & abs(d12) >= 0.15
    pos <- integer(); size <- numeric(); t <- 13
    while (t <= nt - 11) {
      w <- t:(t + 11)
      if (big[t] && sum(big[w]) >= 6 && mean(abs(d12[w]), na.rm = TRUE) >= min_size) {
        pos <- c(pos, t); size <- c(size, mean(d12[w], na.rm = TRUE)); t <- t + 12
      } else t <- t + 1
    }
    if (!length(pos)) return(NULL)
    data.frame(station = if (is.null(colnames(D))) j else colnames(D)[j], time = time[pos], size = size,
               stringsAsFactors = FALSE)
  })
  rows <- rows[!vapply(rows, is.null, TRUE)]
  if (!length(rows)) return(data.frame(station = character(), time = as.POSIXct(character(), tz = "UTC"), size = numeric()))
  do.call(rbind, rows)
}

#' Hit rate and false alarms of break detection
#'
#' A detected break counts as hit when a true break of the same station
#' lies within `tol` months; each true break can be hit only once.
#'
#' @param found data frame with `station` and `time` (detected breaks)
#' @param truth data frame with `station` and `time` (inserted breaks)
#' @param tol tolerance in months
#' @return one-row data frame: number of true and found breaks, hits,
#'   probability of detection (`pod`) and false alarm ratio (`far`)
#' @export
break_scores <- function(found, truth, tol = 12) {
  hits <- 0L
  for (st in unique(found$station)) {
    f <- sort(found$time[found$station == st]); tr <- truth$time[truth$station == st]
    used <- rep(FALSE, length(tr))
    for (t in seq_along(f)) {
      dm <- abs(as.numeric(difftime(tr, f[t], units = "days"))) / 30.44
      dm[used] <- Inf
      if (length(dm) && min(dm) <= tol) { used[which.min(dm)] <- TRUE; hits <- hits + 1L }
    }
  }
  data.frame(n_true = nrow(truth), n_found = nrow(found), hits = hits,
             pod = if (nrow(truth)) hits / nrow(truth) else NA_real_,
             far = if (nrow(found)) 1 - hits / nrow(found) else NA_real_)
}

#' Run a homogenisation benchmark
#'
#' Reads a benchmark in the folder layout of MULTITEST (Domonkos et al.,
#' Zenodo record 4421765; data in HOME format): one folder per dataset
#' with `CLEAN` (truth, files `CLNnnnss.txt`), `Inhomogeneous`
#' (`Rawnnnss.txt`), `Homogenized/<code>` (results of other methods,
#' `<code>nnnss.txt`) and `coordinates`. For every network the selected
#' methods are run and scored with [benchmark_metrics()] and, where breaks
#' are known, [break_scores()]. The inhomogeneous data (`raw`) and the
#' published results of other methods are scored the same way.
#'
#' @param dir root folder of the benchmark
#' @param datasets dataset folders, e.g. `c("U1", "Y1")`; all when `NULL`
#' @param networks network numbers per dataset, all when `NULL`
#' @param methods methods of [homogenize_network()] to run
#' @param published score the results of other methods found in `Homogenized`
#' @param cores number of parallel processes (not on Windows)
#' @param ... settings for [homogenize_network()]
#' @return data frame with one row per dataset, network and method
#' @export
run_benchmark <- function(dir, datasets = NULL, networks = NULL, methods = c("envharmon", "climatol"),
                          published = TRUE, cores = 1, ...) {
  if (is.null(datasets)) datasets <- sort(basename(list.dirs(dir, recursive = FALSE)))
  datasets <- datasets[dir.exists(file.path(dir, datasets, "CLEAN"))]
  jobs <- do.call(rbind, lapply(datasets, function(ds) {
    nets <- sort(unique(substr(list.files(file.path(dir, ds, "CLEAN"), pattern = "^CLN"), 4, 6)))
    if (!is.null(networks)) nets <- nets[as.integer(nets) %in% networks]
    if (!length(nets)) return(NULL)
    data.frame(dataset = ds, network = nets, stringsAsFactors = FALSE)
  }))
  if (is.null(jobs)) stop("no benchmark data found in ", dir)
  one <- function(i) {
    tryCatch(bench_network(dir, jobs$dataset[i], jobs$network[i], methods, published, ...),
             error = function(e) data.frame(dataset = jobs$dataset[i], network = jobs$network[i],
                                            method = "error", error = conditionMessage(e), stringsAsFactors = FALSE))
  }
  res <- if (cores > 1 && .Platform$OS.type != "windows") {
    parallel::mclapply(seq_len(nrow(jobs)), one, mc.cores = cores)
  } else lapply(seq_len(nrow(jobs)), one)
  cols <- unique(unlist(lapply(res, names)))
  res <- lapply(res, function(r) { for (c in setdiff(cols, names(r))) r[[c]] <- NA; r[cols] })
  do.call(rbind, res)
}

bench_network <- function(dir, ds, net, methods, published, ...) {
  dd <- file.path(dir, ds)
  cln <- sort(list.files(file.path(dd, "CLEAN"), pattern = paste0("^CLN", net, "[0-9]+\\.txt$")))
  st <- substr(cln, 7, 8)
  tr <- read_home(file.path(dd, "CLEAN", cln))
  rw <- read_home(file.path(dd, "Inhomogeneous", paste0("Raw", net, st, ".txt")))
  colnames(tr$values) <- colnames(rw$values) <- st
  time <- rw$time
  truth <- tr$values[match(time, tr$time), , drop = FALSE]
  tb <- true_breaks(rw$values, truth, time)
  row <- function(method, H, found = NULL, secs = NA) {
    m <- benchmark_metrics(H, truth, time, rw$values)$network
    b <- if (is.null(found)) data.frame(n_true = nrow(tb), n_found = NA, hits = NA, pod = NA, far = NA) else break_scores(found, tb)
    cbind(data.frame(dataset = ds, network = net, method = method, stringsAsFactors = FALSE), m, b, seconds = secs)
  }
  out <- list(row("raw", rw$values))
  for (meth in methods) {
    co <- if (meth == "climatol") bench_coords(dd, ds, net, st) else NULL
    t0 <- proc.time()[["elapsed"]]
    h <- homogenize_network(rw$values, time, method = meth, coords = co, ...)
    out[[length(out) + 1]] <- row(meth, h$values, h$breaks, proc.time()[["elapsed"]] - t0)
  }
  if (published) {
    for (code in sort(basename(list.dirs(file.path(dd, "Homogenized"), recursive = FALSE)))) {
      f <- file.path(dd, "Homogenized", code, paste0(code, net, st, ".txt"))
      if (!all(file.exists(f))) next
      h <- read_home(f)
      out[[length(out) + 1]] <- row(code, h$values[match(time, h$time), , drop = FALSE])
    }
  }
  do.call(rbind, out)
}

bench_coords <- function(dd, ds, net, st) {
  f1 <- file.path(dd, "coordinates", paste0("coo", net, ".txt"))
  if (file.exists(f1)) {
    co <- utils::read.table(f1)
    co <- co[match(as.integer(st), co[, 1]), ]
    return(data.frame(lon = co[, 3], lat = co[, 2], alt = co[, 4]))
  }
  f2 <- list.files(file.path(dd, "coordinates"), pattern = "XYZ", full.names = TRUE)
  if (length(f2)) {
    co <- utils::read.table(f2[1], stringsAsFactors = FALSE)
    co <- co[match(paste0("CLN", net, st, ".txt"), co[, 1]), ]
    return(data.frame(lon = co[, 2], lat = co[, 3], alt = co[, 4]))
  }
  stop("no coordinates for network ", net, " in ", dd)
}

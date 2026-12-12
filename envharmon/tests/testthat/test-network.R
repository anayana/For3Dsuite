make_network <- function(ns = 8, years = 1971:2010, seed = 1) {
  set.seed(seed)
  nt <- 12 * length(years)
  time <- as.POSIXct(sprintf("%d-%02d-01", rep(years, each = 12), rep(1:12, length(years))), tz = "UTC")
  m <- rep(1:12, length(years))
  climate <- 8 - 9 * cos(2 * pi * (m - 0.5) / 12) + stats::filter(stats::rnorm(nt, 0, 1.2), 0.3, "recursive")
  truth <- sapply(seq_len(ns), function(j) climate + stats::rnorm(1, 0, 1) + stats::rnorm(nt, 0, 0.25))
  colnames(truth) <- sprintf("S%02d", seq_len(ns))
  raw <- truth
  b1 <- which(time == as.POSIXct("1990-06-01", tz = "UTC")); raw[1:(b1 - 1), 3] <- raw[1:(b1 - 1), 3] + 1
  b2 <- which(time == as.POSIXct("1985-01-01", tz = "UTC")); raw[1:(b2 - 1), 6] <- raw[1:(b2 - 1), 6] - 0.8
  raw[c(30, 200), ns] <- NA
  list(time = time, truth = truth, raw = raw)
}

test_that("HOME format is read with missing values", {
  d <- tempfile(); dir.create(d)
  f <- file.path(d, c("Raw00101.txt", "Raw00102.txt"))
  writeLines(c("2000   1.0   2.0   3.0   4.0   5.0   6.0   7.0   8.0   9.0  10.0  11.0  12.0",
               "2001   1.5 -999.9   3.5   4.5   5.5   6.5   7.5   8.5   9.5  10.5  11.5  12.5"), f[1])
  writeLines("2001   2.0   2.0   2.0   2.0   2.0   2.0   2.0   2.0   2.0   2.0   2.0   2.0", f[2])
  h <- read_home(f)
  expect_equal(dim(h$values), c(24L, 2L))
  expect_true(is.na(h$values[14, 1]))
  expect_true(all(is.na(h$values[1:12, 2])))
  expect_equal(unname(h$values[13, 2]), 2)
  expect_equal(format(h$time[13], "%Y-%m"), "2001-01")
})

test_that("network homogenisation finds inserted breaks and reduces the error", {
  n <- make_network()
  h <- homogenize_network(n$raw, n$time)
  expect_equal(dim(h$values), dim(n$raw))
  near <- function(st, t0) any(h$breaks$station == st & abs(as.numeric(difftime(h$breaks$time, as.POSIXct(t0, tz = "UTC"), units = "days"))) < 400)
  expect_true(near("S03", "1990-06-01"))
  expect_true(near("S06", "1985-01-01"))
  before <- benchmark_metrics(n$raw, n$truth, n$time, n$raw)$network
  after <- benchmark_metrics(h$values, n$truth, n$time, n$raw)$network
  expect_lt(after$crmse_year, before$crmse_year / 2)
  expect_lt(after$trend_error, before$trend_error)
  expect_true(all(is.na(h$values[c(30, 200), 8])))
  expect_true(all(c("variable", "step", "method", "description") %in% names(h$log)))
  expect_true(any(grepl("ANOVA", h$log$description)))
  tb <- true_breaks(n$raw, n$truth, n$time)
  expect_equal(nrow(tb), 2L)
  sc <- break_scores(h$breaks, tb)
  expect_equal(sc$pod, 1)
})

test_that("network homogenisation works on daily eh_series", {
  n <- make_network(ns = 6, years = 1981:2010, seed = 2)
  days <- seq(as.POSIXct("1981-01-01", tz = "UTC"), as.POSIXct("2010-12-31", tz = "UTC"), by = "day")
  k <- match(format(days, "%Y-%m"), format(n$time, "%Y-%m"))
  x <- lapply(seq_len(ncol(n$raw)), function(j) eh_series(days, n$raw[k, j] + stats::rnorm(length(days), 0, 0.5), name = colnames(n$raw)[j], unit = "degC"))
  names(x) <- colnames(n$raw)
  y <- homogenize_network(x)
  expect_true(inherits(y[[3]], "eh_series"))
  expect_true(any(y[[3]]$flag == 3L))
  expect_equal(y[[3]]$raw, x[[3]]$raw)
  expect_true("network_anova" %in% eh_log(y[[3]])$method)
  expect_true(nrow(attr(y, "breaks")) >= 1)
  expect_true(length(attr(y[[3]], "eh")$events) >= 1)
})

test_that("climatol can be called through envharmon", {
  skip_on_cran()
  skip_if_not_installed("climatol")
  n <- make_network(ns = 6, years = 1981:2010, seed = 3)
  co <- data.frame(lon = 10.4 + (1:6) / 20, lat = 51.0 + (1:6) / 30, alt = 300 + 10 * (1:6))
  h <- homogenize_network(n$raw, n$time, method = "climatol", coords = co)
  expect_equal(dim(h$values), dim(n$raw))
  expect_true(all(is.finite(h$values)))
  expect_true(any(h$breaks$station == "S03"))
  expect_true(any(h$log$method == "climatol"))
  after <- benchmark_metrics(h$values, n$truth, n$time, n$raw)$network
  before <- benchmark_metrics(n$raw, n$truth, n$time, n$raw)$network
  expect_lt(after$crmse_year, before$crmse_year)
})

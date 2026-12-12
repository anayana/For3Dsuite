mk <- function(n = 24 * 400, seed = 1) {
  set.seed(seed)
  t <- seq(as.POSIXct("2020-01-01", tz = "UTC"), by = 3600, length.out = n)
  hr <- as.numeric(format(t, "%H")); doy <- as.numeric(format(t, "%j"))
  base <- 8 + 8 * sin(2 * pi * (doy - 110) / 365) + 3 * sin(2 * pi * (hr - 9) / 24) +
    as.numeric(stats::filter(rnorm(n, 0, 0.5), 0.95, method = "recursive"))
  list(t = t, base = base, ref = base + rnorm(n, 0, 0.3))
}

test_that("range, spike and persistence tests catch injected errors", {
  d <- mk(); x <- d$base
  x[c(500, 1500, 2500)] <- x[c(500, 1500, 2500)] + 15
  x[3000] <- 99
  x[4000:4040] <- x[4000]
  s <- eh_series(d$t, x, "ta")
  s <- qc_range(s, -35, 42)
  s <- qc_spike(s)
  s <- qc_persistence(s, 6)
  expect_equal(s$flag[3000], 2L)
  expect_true(all(s$flag[c(500, 1500, 2500)] == 2L))
  expect_true(all(s$flag[4000:4040] == 2L))
  expect_true(mean(s$flag[-c(500, 1500, 2500, 3000, 4000:4040)] == 0L) > 0.99)
  expect_equal(s$raw[3000], 99)
  expect_true(nrow(eh_log(s)) >= 3)
})

test_that("gaps are filled by the right method and flagged", {
  d <- mk(); x <- d$base
  x[100:102] <- NA; x[2000:2020] <- NA; x[5000:5150] <- NA
  s <- fill_gaps(eh_series(d$t, x, "ta"), ref = d$ref, max_interp = 3, max_diurnal = 24, max_regression = 24 * 30)
  expect_true(all(s$flag[100:102] == 4L))
  expect_true(all(s$flag[2000:2020] == 5L) && all(s$flag[5000:5150] == 5L))
  expect_lt(sqrt(mean((s$value[5000:5150] - d$base[5000:5150])^2)), 0.8)
  expect_false(anyNA(s$value))
  s2 <- fill_gaps(eh_series(d$t, x, "ta"), max_interp = 3, max_diurnal = 24)
  expect_true(all(is.na(s2$value[5000:5150])))
})

test_that("drift from calibration checks is removed", {
  d <- mk(); n <- length(d$t)
  drift <- seq(0, 1.5, length.out = n)
  s <- eh_series(d$t, d$base + drift, "ta")
  s <- correct_drift(s, d$t[c(1, n %/% 2, n)], c(0, 0.75, 1.5))
  expect_lt(max(abs(s$value - d$base)), 0.01)
  expect_true(all(s$flag[-1] == 3L))
})

test_that("drift against a reference is estimated", {
  d <- mk(); n <- length(d$t)
  drift <- c(rep(0, n / 2), seq(0, 1, length.out = n / 2))
  s <- estimate_drift(eh_series(d$t, d$base + 1 - drift, "ta"), d$ref, span = 0.3, anchor = "start")
  expect_lt(abs(mean(tail(s$value, 24 * 30) - tail(d$base, 24 * 30)) - 1), 0.15)
})

test_that("a break against a reference is found and adjusted", {
  d <- mk(24 * 365 * 3); n <- length(d$t)
  x <- d$base; k <- round(0.4 * n); x[1:k] <- x[1:k] - 1
  s <- eh_series(d$t, x, "ta")
  b <- detect_breaks(s, d$ref)
  expect_equal(nrow(b), 1)
  expect_lt(abs(as.numeric(difftime(b$time, d$t[k], units = "days"))), 45)
  s <- adjust_breaks(s, b$time, d$ref)
  expect_lt(abs(mean(s$value[1:(k - 800)] - d$base[1:(k - 800)])), 0.1)
  expect_equal(nrow(detect_breaks(eh_series(d$t, d$base, "ta"), d$ref)), 0)
})

test_that("regularize merges duplicates and inserts missing steps", {
  t <- as.POSIXct("2020-01-01", tz = "UTC") + c(0, 3600, 3600, 3 * 3600)
  s <- regularize(eh_series(t, c(1, 2, 4, 5), "x"), "1 hour")
  expect_equal(nrow(s), 4)
  expect_equal(s$value, c(1, 3, NA, 5))
  expect_equal(s$flag[3], 9L)
})

test_that("SNHT and Pettitt locate a step", {
  set.seed(3); x <- c(rnorm(60), rnorm(60, 1.5))
  expect_true(abs(snht_test(x)$k - 60) <= 3)
  expect_lt(snht_test(x)$p, 0.01)
  expect_true(abs(pettitt_test(x)$k - 60) <= 3)
})

test_that("cross-calibration recovers a linear relation", {
  set.seed(4); a <- runif(500, 0, 0.4); b <- 0.01 + 0.95 * a + rnorm(500, 0, 0.002)
  cal <- fit_cross_calibration(a, b)
  expect_equal(cal$b, 0.95, tolerance = 0.02)
  expect_equal(cross_calibrate(0.2, cal), 0.01 + 0.95 * 0.2, tolerance = 0.005)
})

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

test_that("DWD archives and station history are read", {
  d <- tempfile(); dir.create(d)
  writeLines(c("STATIONS_ID;MESS_DATUM;QN_9;TT_TU;RF_TU;eor",
               "      5335;2021010100;    3;   1.5;  90.0;eor",
               "      5335;2021010101;    3;-999;  91.0;eor"), file.path(d, "produkt_tu_stunde_20210101_20210101_05335.txt"))
  writeLines(c("Stations_id;Stationshoehe;Geogr.Breite;Geogr.Laenge;von_datum;bis_datum;Stationsname",
               "  5335;  340.00; 50.8900; 10.5400;19500101;19791231;Waltershausen",
               "  5335;  352.00; 50.8960; 10.5480;19800101;        ;Waltershausen"), file.path(d, "Metadaten_Geographie_05335.txt"))
  writeLines(c("Stations_ID;Stationsname;Geo. Laenge [Grad];Geo. Breite [Grad];Stationshoehe [m];Geberhoehe ueber Grund [m];Von_Datum;Bis_Datum;Geraetetyp Name;Messverfahren;eor;",
               "5335;Waltershausen;10.54;50.89;340;2;19500101;19911231;Psychrometer;konv.;eor;",
               "5335;Waltershausen;10.55;50.90;352;2;19920101;20260101;PT 100 (Luft);elektr.;eor;"),
             file.path(d, "Metadaten_Geraete_Lufttemperatur_05335.txt"))
  skip_if(Sys.which("zip") == "", "zip not available")
  z <- file.path(d, "stundenwerte_TU_05335_test_hist.zip")
  old <- setwd(d); on.exit(setwd(old))
  utils::zip(z, list.files(d, pattern = "txt$"), flags = "-q")
  x <- read_dwd(z)
  expect_equal(x$station[1], "05335")
  expect_equal(format(x$time, "%Y-%m-%d %H"), c("2021-01-01 00", "2021-01-01 01"))
  expect_true(is.na(x$tt_tu[2]))
  expect_equal(attr(x, "position")$alt, 352)
  ev <- dwd_station_events(z)
  expect_setequal(ev$type, c("Verlegung", "Geraetewechsel"))
  months <- seq(as.POSIXct("1970-01-01", tz = "UTC"), as.POSIXct("1999-12-01", tz = "UTC"), by = "month")
  b <- data.frame(station = "05335", time = as.POSIXct(c("1980-06-01", "1975-01-01"), tz = "UTC"))
  sc <- breaks_vs_events(b, ev, months)
  expect_equal(sc$with_event, 1L)
  expect_lt(sc$chance, sc$share)
})

test_that("spikes shared with the neighbour are kept, interpolation has an uncertainty", {
  set.seed(5)
  t <- seq(as.POSIXct("2022-01-01", tz = "UTC"), by = 3600, length.out = 24 * 60)
  base <- 5 + 4 * sin(2 * pi * seq_along(t) / 24) + as.numeric(stats::filter(stats::rnorm(length(t), 0, 0.3), 0.9, "recursive"))
  x <- base + stats::rnorm(length(t), 0, 0.1); ref <- base + stats::rnorm(length(t), 0, 0.1)
  x[500] <- x[500] - 9; ref[500] <- ref[500] - 9      # front at both stations
  x[900] <- x[900] + 12                                 # sensor spike only here
  s0 <- qc_spike(eh_series(t, x))
  s1 <- qc_spike(eh_series(t, x), ref = ref)
  expect_equal(s0$flag[500], 2L)
  expect_equal(s1$flag[500], 0L)
  expect_equal(s1$flag[900], 2L)
  s <- eh_series(t, x); s$value[700:702] <- NA
  f <- fill_gaps(s, "linear")
  expect_true(all(f$flag[700:702] == 4L))
  expect_true(all(is.finite(f$unc[700:702]) & f$unc[700:702] > 0))
})

test_that("errors can be added to a clean series", {
  t <- seq(as.POSIXct("2022-01-01", tz = "UTC"), by = 3600, length.out = 24 * 400)
  v <- 8 + 6 * sin(2 * pi * seq_along(t) / 24)
  e <- inject_errors(t, v, seed = 1)
  expect_equal(nrow(e$raw), length(t))
  expect_equal(e$value[e$index$hot], 85)
  expect_true(all(is.na(e$value[e$index$gap_9d])))
  expect_equal(length(unique(e$value[e$index$stuck])), 1L)
  expect_equal(e$cal$offset[1], -1)
})

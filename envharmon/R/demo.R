#' Synthetic station data with typical errors
#'
#' Creates hourly air temperature for a target station and a neighbour
#' station, then adds the errors that long-term data usually contain:
#' spikes, a stuck sensor, slow sensor drift, a sensor change (break),
#' short and long gaps and summer-time timestamps. Used for examples,
#' tests and to show what the package corrects.
#'
#' @param years number of years
#' @param seed random seed
#' @return list with `truth`, `raw` (as delivered, text columns like a
#'   logger export) and `neighbour` (data frame with `time`, `value`) and
#'   `errors` (description of what was added)
#' @export
make_demo_station <- function(years = 3, seed = 42) {
  set.seed(seed)
  t <- seq(as.POSIXct("2020-01-01 00:00", tz = "UTC"), by = 3600, length.out = years * 8760)
  doy <- as.numeric(format(t, "%j")); hr <- as.numeric(format(t, "%H"))
  weather <- as.numeric(stats::filter(stats::rnorm(length(t), 0, 0.6), 0.97, method = "recursive"))
  base <- 8.5 + 9 * sin(2 * pi * (doy - 110) / 365) + 3.5 * sin(2 * pi * (hr - 9) / 24) + weather
  truth <- base + 0.4
  nb <- base + stats::rnorm(length(t), 0, 0.35)
  x <- truth
  n <- length(x)
  drift_start <- round(0.15 * n); drift_end <- round(0.55 * n)
  drift <- c(rep(0, drift_start), seq(0, 1.2, length.out = drift_end - drift_start), rep(NA, n - drift_end))
  brk <- drift_end + 1
  x[seq_len(drift_end)] <- x[seq_len(drift_end)] + drift[seq_len(drift_end)]
  x[seq_len(drift_end)] <- x[seq_len(drift_end)] - 1.0
  sp <- sample(seq(100, n - 100), 25); x[sp] <- x[sp] + sample(c(-1, 1), 25, TRUE) * stats::runif(25, 8, 15)
  stuck <- round(0.7 * n) + 0:30; x[stuck] <- x[stuck[1]]
  gaps <- c(round(0.3 * n) + 0:2, round(0.62 * n) + 0:17, round(0.8 * n) + 0:(24 * 9))
  x[gaps] <- NA
  x[round(0.4 * n)] <- 85
  local <- format(t, "%d.%m.%Y %H:%M", tz = "Etc/GMT-1")
  raw <- data.frame(Datum_Zeit = local, Lufttemp = format(round(x, 2), decimal.mark = ","), stringsAsFactors = FALSE)
  raw$Lufttemp[is.na(x)] <- "-999"
  list(truth = data.frame(time = t, value = truth), raw = raw,
       neighbour = data.frame(time = t, value = nb),
       errors = data.frame(
         error = c("Ausreisser (25)", "Wert 85 \u00b0C", "h\u00e4ngender Sensor (31 h)", "Sensordrift +1,2 K",
                   "Sensorwechsel (Versatz 1 K)", "L\u00fccken 3 h, 18 h, 9 Tage", "Dezimalkomma, -999 als Fehlwert, Winterzeit"),
         where = c("zuf\u00e4llig", format(t[round(0.4 * n)]), format(t[stuck[1]]), paste(format(t[drift_start]), "bis", format(t[drift_end])),
                   format(t[brk]), paste(format(t[c(gaps[1], round(0.62 * n), round(0.8 * n))]), collapse = ", "), "ganze Datei"),
         stringsAsFactors = FALSE))
}
